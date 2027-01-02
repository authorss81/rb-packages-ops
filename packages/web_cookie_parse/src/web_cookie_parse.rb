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
    export parse_cookie_header, parse_cookie_header_first_wins, serialize_cookie, parse_set_cookie, cookie_attributes, format_set_cookie, get_cookie_value, get_cookie_value_first_wins
    // Bounds checked before any per-character scan so untrusted headers cannot
    // trigger quadratic work or exhaust the interpreter step budget.
    // Security limits are immutable module constants so no in-process caller
    // can rebind caps or policies to bypass DoS/input validation after import.
    constant wcp_max_header_length to 131072
    constant wcp_max_cookie_count to 32768
    constant wcp_max_attribute_count to 1024
    constant wcp_max_name_length to 1024
    constant wcp_max_value_length to 65536
    constant wcp_max_attribute_length to 16384
    constant wcp_max_attribute_name_length to 1024
    // A list of headers is one logical message. The byte budget is shared by
    // every list/record entry so a caller cannot smuggle gigabytes of text
    // through many individually small values. The scan budget bounds loops
    // that only count accepted entries, so junk cannot force a full walk.
    constant wcp_max_total_input_bytes to 1048576
    constant wcp_max_scan_attempts to 4096
    constant wcp_max_raw_nodes to 16384
    constant wcp_attribute_overflow_key to "\u0000wcp_attribute_overflow\u0000"
    // Largest integer that survives an exact round trip through the
    // interpreter's number formatting. Anything above it would be emitted as
    // silently rounded digits, so numeric Max-Age values are rejected instead.
    constant wcp_max_safe_integer to 9007199254740991
    constant wcp_max_max_age_digits to 16
    // Empty attribute records are immutable and extremely common (every cookie
    // without attributes builds one). Sharing a single zero-field record keeps
    // large parsed lists from retaining one fresh runtime type per cookie.
    constant wcp_empty_record to collections.namedtuple([], [])
    constant wcp_cookie_record_names to ["name", "value", "path", "domain", "expires", "max_age", "same_site", "secure", "http_only", "partitioned", "priority", "attributes"]
    // Cookie and attribute names are identifiers on the wire; a control byte
    // inside one is never legal and would smuggle CR/LF into logs or into a
    // reserialised header. Values stay permissive for compatibility.
    to _has_control_byte(value)
        if not is_text(value) then
            give back yes
        end
        if length(value) > wcp_max_total_input_bytes then
            give back yes
        end
        for each wcp_control_byte in bytes.from_text(value)
            if wcp_control_byte < 32 or wcp_control_byte is 127 then
                give back yes
            end
        end
        if _has_forbidden_unicode_control(value) then
            give back yes
        end
        give back no
    end
    // Unicode C1 controls (U+0080-U+009F), soft hyphen, bidi/format controls
    // such as U+200B/U+202E/U+0600/U+1D173, and Unicode line/paragraph
    // separators are not ASCII control bytes but still corrupt logs and
    // downstream text handling. Decode UTF-8 and classify scalar values
    // against the complete format-control range table; malformed sequences
    // fail closed.
    to _is_forbidden_unicode_format_code(code)
        // Complete Unicode format controls plus invisible fillers, variation
        // selectors, tags, and line/paragraph separators historically used for
        // log spoofing. Keep this range table in sync with Unicode.
        // Fast path for common Latin/non-control scalar values below 1536.
        if code < 1536 then
            if code is 173 or code is 847 then
                give back yes
            end
            give back no
        end
        if code is 1564 or (code >= 4447 and code <= 4448) or (code >= 6068 and code <= 6069) or (code >= 6155 and code <= 6158) or code is 12644 or code is 65440 then
            give back yes
        end
        if code >= 1536 and code <= 1541 then
            give back yes
        end
        if code is 1757 or code is 1807 or (code >= 2192 and code <= 2193) or code is 2274 then
            give back yes
        end
        if code >= 8203 and code <= 8207 then
            give back yes
        end
        if code is 8232 or code is 8233 then
            give back yes
        end
        if code >= 8234 and code <= 8238 then
            give back yes
        end
        if code >= 8288 and code <= 8303 then
            give back yes
        end
        if code >= 65024 and code <= 65039 then
            give back yes
        end
        if code is 65279 then
            give back yes
        end
        if code >= 65529 and code <= 65531 then
            give back yes
        end
        if code is 69821 or code is 69837 then
            give back yes
        end
        if code >= 78896 and code <= 78933 then
            give back yes
        end
        if code >= 113824 and code <= 113827 then
            give back yes
        end
        if code >= 119155 and code <= 119162 then
            give back yes
        end
        if code >= 917504 and code <= 917631 then
            give back yes
        end
        if code >= 917760 and code <= 917999 then
            give back yes
        end
        give back no
    end
    to _has_forbidden_unicode_control(value)
        if not is_text(value) then
            give back no
        end
        // Pure ASCII text cannot contain a multi-byte Unicode control.
        if _byte_length(value) is length(value) then
            give back no
        end
        set wcp_fuc_bytes to bytes.from_text(value)
        set wcp_fuc_length to length(wcp_fuc_bytes)
        set wcp_fuc_index to 0
        while wcp_fuc_index < wcp_fuc_length
            set wcp_fuc_b0 to wcp_fuc_bytes[wcp_fuc_index]
            if wcp_fuc_b0 < 128 then
                if wcp_fuc_b0 < 32 or wcp_fuc_b0 is 127 then
                    give back yes
                end
                set wcp_fuc_index to wcp_fuc_index + 1
            else if wcp_fuc_b0 < 194 or wcp_fuc_b0 > 244 then
                // Stray continuation bytes, overlong leads, and out-of-range
                // leads are invalid UTF-8: fail closed.
                give back yes
            else
                set wcp_fuc_n to 2
                if wcp_fuc_b0 >= 240 then
                    set wcp_fuc_n to 4
                else if wcp_fuc_b0 >= 224 then
                    set wcp_fuc_n to 3
                end
                if wcp_fuc_index + wcp_fuc_n > wcp_fuc_length then
                    give back yes
                end
                set wcp_fuc_valid to yes
                set wcp_fuc_j to 1
                while wcp_fuc_j < wcp_fuc_n
                    set wcp_fuc_cont to wcp_fuc_bytes[wcp_fuc_index + wcp_fuc_j]
                    if wcp_fuc_cont < 128 or wcp_fuc_cont > 191 then
                        set wcp_fuc_valid to no
                    end
                    set wcp_fuc_j to wcp_fuc_j + 1
                end
                if wcp_fuc_valid is no then
                    give back yes
                end
                set wcp_fuc_code to -1
                if wcp_fuc_n is 2 then
                    set wcp_fuc_code to (wcp_fuc_b0 - 192) * 64 + (wcp_fuc_bytes[wcp_fuc_index + 1] - 128)
                    if wcp_fuc_code < 128 then
                        set wcp_fuc_valid to no
                    end
                else if wcp_fuc_n is 3 then
                    set wcp_fuc_code to (wcp_fuc_b0 - 224) * 4096 + (wcp_fuc_bytes[wcp_fuc_index + 1] - 128) * 64 + (wcp_fuc_bytes[wcp_fuc_index + 2] - 128)
                    if wcp_fuc_code < 2048 or (wcp_fuc_code >= 55296 and wcp_fuc_code <= 57343) then
                        set wcp_fuc_valid to no
                    end
                else
                    set wcp_fuc_code to (wcp_fuc_b0 - 240) * 262144 + (wcp_fuc_bytes[wcp_fuc_index + 1] - 128) * 4096 + (wcp_fuc_bytes[wcp_fuc_index + 2] - 128) * 64 + (wcp_fuc_bytes[wcp_fuc_index + 3] - 128)
                    if wcp_fuc_code < 65536 or wcp_fuc_code > 1114111 then
                        set wcp_fuc_valid to no
                    end
                end
                if wcp_fuc_valid is no then
                    give back yes
                end
                if (wcp_fuc_code >= 128 and wcp_fuc_code <= 159) or wcp_fuc_code is 8232 or wcp_fuc_code is 8233 or _is_forbidden_unicode_format_code(wcp_fuc_code) then
                    give back yes
                end
                set wcp_fuc_index to wcp_fuc_index + wcp_fuc_n
            end
        end
        give back no
    end
    // True when trim() would erase a raw CR/LF at the edge of a header or
    // segment. Those bytes are line delimiters, never OWS, so accepting the
    // trimmed result would let CRLF-injected headers normalise into valid ones.
    to _has_line_break_byte(value)
        if not is_text(value) then
            give back no
        end
        if text.index_of(value, "\r") is not nothing then
            give back yes
        end
        if text.index_of(value, "\n") is not nothing then
            give back yes
        end
        give back no
    end
    // Reject any edge byte removed by trim() that is not HTTP OWS (SP/HTAB).
    // That includes CR/LF, VT, FF, NUL, and Unicode whitespace trim() strips.
    to _has_trim_removed_line_break(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > wcp_max_total_input_bytes then
            give back yes
        end
        // Fast path: if trim() is a no-op nothing was removed at either edge.
        set wcp_trlb_trimmed to trim(value)
        if wcp_trlb_trimmed is value then
            give back no
        end
        set wcp_trlb_bytes to bytes.from_text(value)
        set wcp_trlb_length to length(wcp_trlb_bytes)
        set wcp_trlb_start to 0
        while wcp_trlb_start < wcp_trlb_length
            set wcp_trlb_byte to wcp_trlb_bytes[wcp_trlb_start]
            if wcp_trlb_byte is 32 or wcp_trlb_byte is 9 then
                set wcp_trlb_start to wcp_trlb_start + 1
            else if wcp_trlb_byte is 10 or wcp_trlb_byte is 11 or wcp_trlb_byte is 12 or wcp_trlb_byte is 13 then
                give back yes
            else
                break
            end
        end
        if wcp_trlb_start >= wcp_trlb_length then
            give back no
        end
        set wcp_trlb_end to wcp_trlb_length - 1
        while wcp_trlb_end >= 0
            set wcp_trlb_byte to wcp_trlb_bytes[wcp_trlb_end]
            if wcp_trlb_byte is 32 or wcp_trlb_byte is 9 then
                set wcp_trlb_end to wcp_trlb_end - 1
            else if wcp_trlb_byte is 10 or wcp_trlb_byte is 11 or wcp_trlb_byte is 12 or wcp_trlb_byte is 13 then
                give back yes
            else
                break
            end
        end
        if wcp_trlb_trimmed is "" then
            give back yes
        end
        set wcp_trlb_index to text.index_of(value, wcp_trlb_trimmed)
        if wcp_trlb_index is nothing then
            give back yes
        end
        set wcp_trlb_prefix to text.slice(value, 0, wcp_trlb_index)
        set wcp_trlb_suffix to text.slice(value, wcp_trlb_index + length(wcp_trlb_trimmed), length(value) - wcp_trlb_index - length(wcp_trlb_trimmed))
        for each wcp_trlb_byte in bytes.from_text(wcp_trlb_prefix)
            if wcp_trlb_byte is not 32 and wcp_trlb_byte is not 9 then
                give back yes
            end
        end
        for each wcp_trlb_byte in bytes.from_text(wcp_trlb_suffix)
            if wcp_trlb_byte is not 32 and wcp_trlb_byte is not 9 then
                give back yes
            end
        end
        give back no
    end
    to _segments_have_edge_line_break(segments)
        if length(segments) > wcp_max_scan_attempts then
            give back yes
        end
        for each wcp_sehb_segment in segments
            if _has_trim_removed_line_break(wcp_sehb_segment) or _has_line_break_byte(wcp_sehb_segment) then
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
        if length(value) > wcp_max_name_length then
            give back no
        end
        set wcp_valid_name_text to trim(value)
        if wcp_valid_name_text is "" or starts_with(wcp_valid_name_text, "$") then
            give back no
        end
        if _has_trim_removed_line_break(value) then
            give back no
        end
        if wcp_valid_name_text is not value then
            if _has_control_byte(value) or _has_unicode_line_separator(value) then
                give back no
            end
        end
        // Tokens are ASCII, so the byte walk below also rejects controls and
        // all Unicode separators without extra full-string scans.
        set wcp_valid_name_bytes to bytes.from_text(wcp_valid_name_text)
        if length(wcp_valid_name_bytes) > wcp_max_name_length then
            give back no
        end
        for each wcp_valid_name_byte in wcp_valid_name_bytes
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
        if length(value) > wcp_max_attribute_name_length then
            give back no
        end
        // Structured keys are already tokenized; only wire segments are trimmed
        // before reaching this predicate. Reject surrounding whitespace here so
        // record keys cannot silently normalise to a different attribute name.
        if value is not trim(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        set wcp_valid_attr_bytes to bytes.from_text(value)
        if length(wcp_valid_attr_bytes) > wcp_max_attribute_name_length then
            give back no
        end
        for each wcp_valid_attr_byte in wcp_valid_attr_bytes
            if not _is_token_byte(wcp_valid_attr_byte) then
                give back no
            end
        end
        give back yes
    end
    // Unicode line/paragraph separators and NEL are not ASCII control bytes
    // but still split log lines and downstream text handling, so every value
    // policy rejects their UTF-8 byte sequences.
    to _has_unicode_line_separator(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > wcp_max_total_input_bytes then
            give back yes
        end
        set wcp_uls_bytes to bytes.from_text(value)
        set wcp_uls_length to length(wcp_uls_bytes)
        set wcp_uls_index to 0
        while wcp_uls_index < wcp_uls_length
            set wcp_uls_byte to wcp_uls_bytes[wcp_uls_index]
            if wcp_uls_byte is 194 and wcp_uls_index + 1 < wcp_uls_length then
                if wcp_uls_bytes[wcp_uls_index + 1] is 133 then
                    give back yes
                end
            end
            if wcp_uls_byte is 226 and wcp_uls_index + 2 < wcp_uls_length then
                if wcp_uls_bytes[wcp_uls_index + 1] is 128 then
                    if wcp_uls_bytes[wcp_uls_index + 2] is 168 or wcp_uls_bytes[wcp_uls_index + 2] is 169 then
                        give back yes
                    end
                end
            end
            set wcp_uls_index to wcp_uls_index + 1
        end
        give back no
    end
    // Control bytes and Unicode line separators are illegal in any structured
    // option text. trim() silently strips CR/LF/VT/FF around enum words, flags,
    // and numeric text, so reject them before normalising to keep structured
    // options consistent with the wire parser's fail-closed policy.
    to _has_forbidden_text_byte(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > wcp_max_total_input_bytes then
            give back yes
        end
        set wcp_hftb_bytes to bytes.from_text(value)
        set wcp_hftb_length to length(wcp_hftb_bytes)
        set wcp_hftb_index to 0
        while wcp_hftb_index < wcp_hftb_length
            set wcp_hftb_byte to wcp_hftb_bytes[wcp_hftb_index]
            if wcp_hftb_byte < 32 or wcp_hftb_byte is 127 then
                give back yes
            end
            if wcp_hftb_byte is 194 and wcp_hftb_index + 1 < wcp_hftb_length then
                if wcp_hftb_bytes[wcp_hftb_index + 1] is 133 then
                    give back yes
                end
            end
            if wcp_hftb_byte is 226 and wcp_hftb_index + 2 < wcp_hftb_length then
                if wcp_hftb_bytes[wcp_hftb_index + 1] is 128 then
                    if wcp_hftb_bytes[wcp_hftb_index + 2] is 168 or wcp_hftb_bytes[wcp_hftb_index + 2] is 169 then
                        give back yes
                    end
                end
            end
            set wcp_hftb_index to wcp_hftb_index + 1
        end
        if _has_forbidden_unicode_control(value) then
            give back yes
        end
        give back no
    end
    // Fast combined name guard: reject ASCII controls/Unicode separators and
    // any non-OWS edge byte that trim() would silently erase.
    to _has_forbidden_name_text(value)
        if not is_text(value) then
            give back no
        end
        set wcp_hfnt_bytes to bytes.from_text(value)
        set wcp_hfnt_length to length(wcp_hfnt_bytes)
        set wcp_hfnt_non_ascii to no
        set wcp_hfnt_index to 0
        while wcp_hfnt_index < wcp_hfnt_length
            set wcp_hfnt_byte to wcp_hfnt_bytes[wcp_hfnt_index]
            if wcp_hfnt_byte < 32 or wcp_hfnt_byte is 127 then
                give back yes
            end
            if wcp_hfnt_byte >= 128 then
                set wcp_hfnt_non_ascii to yes
            end
            set wcp_hfnt_index to wcp_hfnt_index + 1
        end
        if wcp_hfnt_non_ascii then
            if _has_forbidden_text_byte(value) or _has_trim_removed_line_break(value) then
                give back yes
            end
        end
        give back no
    end
    to _is_valid_cookie_value(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > wcp_max_value_length then
            give back no
        end
        if _byte_length(value) > wcp_max_value_length then
            give back no
        end
        if _has_control_byte(value) then
            give back no
        end
        if _has_unicode_line_separator(value) then
            give back no
        end
        if _has_forbidden_unicode_control(value) then
            give back no
        end
        give back yes
    end
    // Structured cookie values are not quoted or escaped on the caller's
    // behalf. Reject bytes that a Set-Cookie wire value cannot carry literally
    // so parse/serialize cannot silently rewrite a caller's value to %, or
    // smuggle separators/quotes/non-ASCII through a structured record.
    to _is_structured_cookie_value(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > wcp_max_value_length then
            give back no
        end
        set wcp_structured_value_bytes to bytes.from_text(value)
        if length(wcp_structured_value_bytes) > wcp_max_value_length then
            give back no
        end
        for each wcp_structured_value_byte in wcp_structured_value_bytes
            if wcp_structured_value_byte < 32 or wcp_structured_value_byte is 127 then
                give back no
            end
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
        if not is_text(value) then
            give back no
        end
        if length(value) > wcp_max_value_length then
            give back no
        end
        set wcp_wire_value_bytes to bytes.from_text(value)
        set wcp_wire_value_length to length(wcp_wire_value_bytes)
        if wcp_wire_value_length > wcp_max_value_length then
            give back no
        end
        set wcp_wire_value_index to 0
        while wcp_wire_value_index < wcp_wire_value_length
            set wcp_wire_value_byte to wcp_wire_value_bytes[wcp_wire_value_index]
            if wcp_wire_value_byte < 32 or wcp_wire_value_byte is 127 then
                give back no
            end
            if wcp_wire_value_byte is 34 or wcp_wire_value_byte is 44 or wcp_wire_value_byte is 59 or wcp_wire_value_byte is 92 then
                give back no
            end
            if wcp_wire_value_byte is 194 and wcp_wire_value_index + 1 < wcp_wire_value_length then
                if wcp_wire_value_bytes[wcp_wire_value_index + 1] is 133 then
                    give back no
                end
            end
            if wcp_wire_value_byte is 226 and wcp_wire_value_index + 2 < wcp_wire_value_length then
                if wcp_wire_value_bytes[wcp_wire_value_index + 1] is 128 then
                    if wcp_wire_value_bytes[wcp_wire_value_index + 2] is 168 or wcp_wire_value_bytes[wcp_wire_value_index + 2] is 169 then
                        give back no
                    end
                end
            end
            set wcp_wire_value_index to wcp_wire_value_index + 1
        end
        if _has_forbidden_unicode_control(value) then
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
        // Every caller compares the result with a cap no larger than the
        // total input budget. Character count is a lower bound on UTF-8 byte
        // count, so reject oversized text before materialising its byte list.
        if length(value) > wcp_max_total_input_bytes then
            give back length(value)
        end
        give back length(bytes.from_text(value))
    end
    to _join_chunks(parts)
        if length(parts) is 0 then
            give back ""
        end
        give back text.join(parts, "")
    end
    // Probe membership via a cached key list instead of catching a
    // missing-field exception. Absent optional fields are the common case on
    // cookie and option records, and exception allocation dominated large
    // parses; callers inside loops reuse their already-computed key list so
    // each record does not allocate keys() once per field probe.
    to _field_with_keys(record, record_keys, key, fallback)
        if not is_record(record) then
            give back fallback
        end
        if not contains(record_keys, key) then
            give back fallback
        end
        give back collections.field(record, key)
    end
    to _field(record, key, fallback)
        if not is_record(record) then
            give back fallback
        end
        give back _field_with_keys(record, keys(record), key, fallback)
    end
    to _has_field_with_keys(record, record_keys, key)
        if not is_record(record) then
            give back no
        end
        give back contains(record_keys, key)
    end
    to _has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back contains(keys(record), key)
    end
    to _first_option_with_keys(options, option_keys, names, fallback)
        if not is_record(options) then
            give back fallback
        end
        for each wcp_option_name in names
            if contains(option_keys, wcp_option_name) then
                set wcp_option_value to collections.field(options, wcp_option_name)
                if wcp_option_value is not nothing then
                    give back wcp_option_value
                end
            end
        end
        give back fallback
    end
    to _first_option(options, names, fallback)
        if not is_record(options) then
            give back fallback
        end
        give back _first_option_with_keys(options, keys(options), names, fallback)
    end
    // Alias fields such as "name"/"key" must not disagree. A record that
    // supplies two different concrete spellings is ambiguous, so fail closed
    // instead of letting iteration or alias order silently choose one.
    to _has_conflicting_alias_with_keys(record, record_keys, names)
        if not is_record(record) then
            give back no
        end
        set wcp_alias_seen to no
        set wcp_alias_value to nothing
        for each wcp_alias_name in names
            if contains(record_keys, wcp_alias_name) then
                set wcp_alias_current to collections.field(record, wcp_alias_name)
                if wcp_alias_current is not nothing then
                    if wcp_alias_seen then
                        if wcp_alias_current is not wcp_alias_value then
                            give back yes
                        end
                    else
                        set wcp_alias_seen to yes
                        set wcp_alias_value to wcp_alias_current
                    end
                end
            end
        end
        give back no
    end
    to _has_conflicting_alias(record, names)
        if not is_record(record) then
            give back no
        end
        give back _has_conflicting_alias_with_keys(record, keys(record), names)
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
    // Budget is an immutable per-call record {nodes, suppress} threaded
    // explicitly through every parser phase and returned with the result.
    // There is no module-global budget state, so interleaved/re-entrant calls
    // cannot reset or corrupt each other's counters.
    to _raw_input_bytes(value, budget)
        if is_text(value) then
            // Character count bounds UTF-8 byte count. Reject before copying
            // the string into a byte list so a multi-megabyte item cannot
            // force a huge allocation before the cumulative budget applies.
            if length(value) > wcp_max_total_input_bytes then
                give back [wcp_max_total_input_bytes + 1, budget]
            end
            give back [_byte_length(value), budget]
        end
        if not is_record(value) and not is_list(value) then
            give back [0, budget]
        end
        if budget.nodes > wcp_max_raw_nodes then
            give back [wcp_max_total_input_bytes + 1, budget]
        end
        set wcp_raw_budget to budget
        // The traversal below is iterative and node-budgeted, so it accounts
        // for every reachable nested node and byte regardless of depth.
        // Shallow scalar records are by far the common shape. Compute their
        // exact byte total without allocating the generic work queue and task
        // pairs; a malformed or oversized record falls through to the bounded
        // traversal below.
        if is_record(value) then
            set wcp_raw_fast_keys to keys(value)
            if length(wcp_raw_fast_keys) is 2 and contains(wcp_raw_fast_keys, "name") and contains(wcp_raw_fast_keys, "value") then
                set wcp_raw_fast_name to collections.field(value, "name")
                set wcp_raw_fast_value to collections.field(value, "value")
                if is_text(wcp_raw_fast_name) and is_text(wcp_raw_fast_value) then
                    // Count the record root and its two scalar values against
                    // the shared per-call node budget, matching the generic
                    // traversal so aliased scalar records cannot bypass it.
                    if not wcp_raw_budget.suppress then
                        if wcp_raw_budget.nodes + 3 > wcp_max_raw_nodes then
                            give back [wcp_max_total_input_bytes + 1, budget]
                        end
                        set wcp_raw_budget to {nodes: wcp_raw_budget.nodes + 3, suppress: wcp_raw_budget.suppress}
                    end
                    set wcp_raw_fast_scalar_total to 9 + _byte_length(wcp_raw_fast_name) + _byte_length(wcp_raw_fast_value)
                    if wcp_raw_fast_scalar_total > wcp_max_total_input_bytes then
                        give back [wcp_max_total_input_bytes + 1, wcp_raw_budget]
                    end
                    give back [wcp_raw_fast_scalar_total, wcp_raw_budget]
                end
            end
            set wcp_raw_flat_total to 0
            set wcp_raw_flat_scalar to yes
            // Include the record root in the node count, and check against
            // the shared budget without mutating it until the fast path is
            // committed so a fallback to the generic traversal does not
            // double-count the same nodes.
            set wcp_raw_flat_nodes to 1
            if not wcp_raw_budget.suppress then
                if wcp_raw_budget.nodes + wcp_raw_flat_nodes > wcp_max_raw_nodes then
                    give back [wcp_max_total_input_bytes + 1, wcp_raw_budget]
                end
            end
            for each wcp_raw_flat_key in keys(value)
                set wcp_raw_flat_nodes to wcp_raw_flat_nodes + 1
                if wcp_raw_flat_nodes > wcp_max_raw_nodes or (not wcp_raw_budget.suppress and wcp_raw_budget.nodes + wcp_raw_flat_nodes > wcp_max_raw_nodes) then
                    give back [wcp_max_total_input_bytes + 1, wcp_raw_budget]
                end
                set wcp_raw_flat_total to wcp_raw_flat_total + _byte_length(_as_text(wcp_raw_flat_key, ""))
                set wcp_raw_flat_item to collections.field(value, wcp_raw_flat_key)
                if is_text(wcp_raw_flat_item) then
                    set wcp_raw_flat_total to wcp_raw_flat_total + _byte_length(wcp_raw_flat_item)
                else if is_record(wcp_raw_flat_item) or is_list(wcp_raw_flat_item) then
                    set wcp_raw_flat_scalar to no
                    break
                else if wcp_raw_flat_item is not nothing then
                    // Scalars still occupy bytes when converted for the wire;
                    // ignoring them let a wide record of numeric fields slip
                    // past the cumulative input budget.
                    set wcp_raw_flat_total to wcp_raw_flat_total + _byte_length(_as_text(wcp_raw_flat_item, ""))
                end
                if wcp_raw_flat_total > wcp_max_total_input_bytes then
                    give back [wcp_raw_flat_total, wcp_raw_budget]
                end
            end
            if wcp_raw_flat_scalar then
                if not wcp_raw_budget.suppress then
                    set wcp_raw_budget to {nodes: wcp_raw_budget.nodes + wcp_raw_flat_nodes, suppress: wcp_raw_budget.suppress}
                end
                give back [wcp_raw_flat_total, wcp_raw_budget]
            end
        end
        set wcp_raw_total to 0
        set wcp_raw_nodes to 0
        set wcp_raw_work to collections.deque([value])
        while length(wcp_raw_work) > 0
            set wcp_raw_popped to collections.pop_right(wcp_raw_work)
            set wcp_raw_work to wcp_raw_popped.deque
            set wcp_raw_item_value to wcp_raw_popped.value
            set wcp_raw_nodes to wcp_raw_nodes + 1
            if not wcp_raw_budget.suppress then
                set wcp_raw_budget to {nodes: wcp_raw_budget.nodes + 1, suppress: wcp_raw_budget.suppress}
            end
            if wcp_raw_nodes > wcp_max_raw_nodes or (not wcp_raw_budget.suppress and wcp_raw_budget.nodes > wcp_max_raw_nodes) then
                give back [wcp_max_total_input_bytes + 1, wcp_raw_budget]
            end
            if is_text(wcp_raw_item_value) then
                set wcp_raw_total to wcp_raw_total + _byte_length(wcp_raw_item_value)
                if wcp_raw_total > wcp_max_total_input_bytes then
                    give back [wcp_raw_total, wcp_raw_budget]
                end
            else if is_record(wcp_raw_item_value) or is_list(wcp_raw_item_value) then
                if is_record(wcp_raw_item_value) then
                    for each wcp_raw_record_key in keys(wcp_raw_item_value)
                        set wcp_raw_total to wcp_raw_total + _byte_length(_as_text(wcp_raw_record_key, ""))
                        set wcp_raw_record_item to collections.field(wcp_raw_item_value, wcp_raw_record_key)
                        set wcp_raw_work to collections.push_right(wcp_raw_work, wcp_raw_record_item)
                        if wcp_raw_nodes + length(wcp_raw_work) > wcp_max_raw_nodes then
                            give back [wcp_max_total_input_bytes + 1, wcp_raw_budget]
                        end
                    end
                    if wcp_raw_total > wcp_max_total_input_bytes then
                        give back [wcp_raw_total, wcp_raw_budget]
                    end
                else if is_list(wcp_raw_item_value) then
                    for each wcp_raw_list_item in wcp_raw_item_value
                        set wcp_raw_work to collections.push_right(wcp_raw_work, wcp_raw_list_item)
                        if wcp_raw_nodes + length(wcp_raw_work) > wcp_max_raw_nodes then
                            give back [wcp_max_total_input_bytes + 1, wcp_raw_budget]
                        end
                    end
                end
            else if wcp_raw_item_value is not nothing then
                // Scalar leaves nested under containers still occupy bytes
                // once coerced to text; count them exactly like the flat-record
                // fast path so a nested record of numbers cannot under-count
                // against the cumulative input budget.
                set wcp_raw_total to wcp_raw_total + _byte_length(_as_text(wcp_raw_item_value, ""))
                if wcp_raw_total > wcp_max_total_input_bytes then
                    give back [wcp_raw_total, wcp_raw_budget]
                end
            end
        end
        give back [wcp_raw_total, wcp_raw_budget]
    end
    to _option_text(value)
        if value is nothing or is_record(value) or is_list(value) then
            give back ""
        end
        if not _is_safe_text_number(value) then
            give back ""
        end
        give back _as_text(value, "")
    end
    // Path/Domain/Expires are recognized options: when the caller supplies one
    // but it is malformed, non-safe, or over the byte/character cap, the
    // serializer must fail closed instead of silently dropping a scope or
    // lifetime attribute. Returns [requested, trimmed_text].
    to _requested_attribute_text(value)
        if _is_absent_option_value(value) then
            give back [no, ""]
        end
        set wcp_rat_text to _option_text(value)
        if wcp_rat_text is "" then
            give back [yes, ""]
        end
        if length(wcp_rat_text) > wcp_max_attribute_length or _byte_length(wcp_rat_text) > wcp_max_attribute_length then
            give back [yes, ""]
        end
        // Reject non-OWS edge bytes (CR/LF/VT/FF, Unicode whitespace) that
        // trim() would silently erase before validation, matching structured
        // attribute parsing. Interior control bytes remain percent-encoded for
        // backwards compatibility with historical serialization behavior.
        if _has_trim_removed_line_break(wcp_rat_text) then
            give back [yes, ""]
        end
        set wcp_rat_trimmed to trim(wcp_rat_text)
        if wcp_rat_trimmed is "" then
            if _has_forbidden_text_byte(wcp_rat_text) then
                give back [yes, ""]
            end
            give back [no, ""]
        end
        if length(wcp_rat_trimmed) > wcp_max_attribute_length or _byte_length(wcp_rat_trimmed) > wcp_max_attribute_length then
            give back [yes, ""]
        end
        if _has_forbidden_text_byte(wcp_rat_trimmed) then
            give back [yes, ""]
        end
        give back [yes, wcp_rat_trimmed]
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
    // Numeric scalars that will be formatted as wire text must be finite and
    // safely representable; otherwise interpreter coercion silently rounds
    // large integers or turns NaN/Infinity into literal "nan"/"inf" words.
    to _is_safe_text_number(value)
        if not is_number(value) then
            give back yes
        end
        if not _is_finite_number(value) then
            give back no
        end
        if value > wcp_max_safe_integer or (0 - value) > wcp_max_safe_integer then
            give back no
        end
        give back yes
    end
    // Numeric flag text accepts only plain decimal spellings; interpreter
    // number coercion also accepts 0x1/1e3-style forms that are not cookie
    // boolean words and must not enable flags.
    to _is_plain_decimal_text(value)
        if not is_text(value) then
            give back no
        end
        set wcp_pdt_bytes to bytes.from_text(value)
        set wcp_pdt_length to length(wcp_pdt_bytes)
        if wcp_pdt_length is 0 then
            give back no
        end
        set wcp_pdt_index to 0
        if wcp_pdt_bytes[0] is 43 or wcp_pdt_bytes[0] is 45 then
            set wcp_pdt_index to 1
        end
        if wcp_pdt_index >= wcp_pdt_length then
            give back no
        end
        set wcp_pdt_before to 0
        set wcp_pdt_after to 0
        set wcp_pdt_dot to no
        while wcp_pdt_index < wcp_pdt_length
            set wcp_pdt_byte to wcp_pdt_bytes[wcp_pdt_index]
            if wcp_pdt_byte is 46 then
                if wcp_pdt_dot then
                    give back no
                end
                set wcp_pdt_dot to yes
            else if wcp_pdt_byte >= 48 and wcp_pdt_byte <= 57 then
                if wcp_pdt_dot then
                    set wcp_pdt_after to wcp_pdt_after + 1
                else
                    set wcp_pdt_before to wcp_pdt_before + 1
                end
            else
                give back no
            end
            set wcp_pdt_index to wcp_pdt_index + 1
        end
        if wcp_pdt_before is 0 then
            give back no
        end
        if wcp_pdt_dot and wcp_pdt_after is 0 then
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
            if not _is_safe_text_number(value) then
                give back no
            end
            if value is 0 then
                give back no
            end
            give back yes
        end
        if is_text(value) then
            if length(value) > wcp_max_attribute_length or _byte_length(value) > wcp_max_attribute_length then
                give back no
            end
            if _has_forbidden_text_byte(value) or _has_trim_removed_line_break(value) then
                give back no
            end
            set wcp_yes_word to lowercase(trim(value))
            if wcp_yes_word is "yes" or wcp_yes_word is "true" or wcp_yes_word is "1" or wcp_yes_word is "on" then
                give back yes
            end
            if wcp_yes_word is "" then
                give back no
            end
            if not _is_plain_decimal_text(wcp_yes_word) then
                give back no
            end
            // Numeric text must agree with numeric flags: any non-zero finite
            // plain decimal is truthy, while zero and malformed/non-finite text
            // are not.
            set wcp_yes_number to nothing
            try
                set wcp_yes_number to to_number(wcp_yes_word)
            catch wcp_yes_problem
                give back no
            end
            if is_number(wcp_yes_number) and _is_safe_text_number(wcp_yes_number) and wcp_yes_number is not 0 then
                give back yes
            end
        end
        give back no
    end
    // Flag-style cookie options (Secure, HttpOnly, Partitioned) may be absent,
    // a boolean, a safe number, or a recognized boolean word. Anything else is
    // rejected so a caller cannot silently lose a requested security flag by
    // passing a malformed value such as "yes!" or a control-byte string.
    to _is_valid_flag_option(value)
        if value is nothing or value is yes or value is no then
            give back yes
        end
        if is_number(value) then
            give back _is_safe_text_number(value)
        end
        if not is_text(value) then
            give back no
        end
        if length(value) > wcp_max_attribute_length or _byte_length(value) > wcp_max_attribute_length then
            give back no
        end
        if _has_forbidden_text_byte(value) or _has_trim_removed_line_break(value) then
            give back no
        end
        set wcp_vfo_word to lowercase(trim(value))
        if wcp_vfo_word is "yes" or wcp_vfo_word is "true" or wcp_vfo_word is "1" or wcp_vfo_word is "on" then
            give back yes
        end
        if wcp_vfo_word is "no" or wcp_vfo_word is "false" or wcp_vfo_word is "0" or wcp_vfo_word is "off" then
            give back yes
        end
        if _is_plain_decimal_text(wcp_vfo_word) then
            set wcp_vfo_number to nothing
            try
                set wcp_vfo_number to to_number(wcp_vfo_word)
            catch wcp_vfo_problem
                give back no
            end
            if is_number(wcp_vfo_number) and _is_safe_text_number(wcp_vfo_number) then
                give back yes
            end
        end
        give back no
    end
    // An option that was not requested at all: missing, explicitly no, or an
    // empty/blank string. These stay omitted rather than failing the cookie.
    // Legacy callers pass OWS-only SP/TAB (for example Domain: "\t") to mean
    // "unset"; those remain omitted. CR, LF, VT, FF, NUL, Unicode separators,
    // and mixed control payloads fail closed in callers instead of being
    // silently erased by trim().
    to _is_ows_only_text(value)
        for each wcp_oows_byte in bytes.from_text(value)
            if wcp_oows_byte is not 32 and wcp_oows_byte is not 9 then
                give back no
            end
        end
        give back yes
    end
    to _is_absent_option_value(value)
        if value is nothing or value is no then
            give back yes
        end
        if is_text(value) then
            // Oversized or control-only text is not "absent"; fail closed in
            // the caller instead of silently omitting a requested attribute.
            if length(value) > wcp_max_attribute_length or _byte_length(value) > wcp_max_attribute_length then
                give back no
            end
            if _has_forbidden_text_byte(value) then
                if not _is_ows_only_text(value) then
                    give back no
                end
                give back yes
            end
            if trim(value) is "" then
                give back yes
            end
        end
        give back no
    end
    to _has_name(names, wanted)
        if not is_list(names) then
            give back no
        end
        give back contains(names, wanted)
    end
    to _entry_map_entries(entry_map)
        set wcp_map_entries to []
        for each wcp_map_pair in entry_map.entries
            append("wcp_map_entries", {key: wcp_map_pair[0], value: wcp_map_pair[1]})
        end
        give back wcp_map_entries
    end
    to _entry_map_record(entry_map)
        if length(entry_map.entries) is 0 then
            give back wcp_empty_record
        end
        set wcp_map_names to []
        set wcp_map_values to []
        for each wcp_map_pair in entry_map.entries
            append("wcp_map_names", wcp_map_pair[0])
            append("wcp_map_values", wcp_map_pair[1])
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
    // RFC 6265 section 5.3: the first occurrence of a Set-Cookie attribute
    // wins and later duplicates are ignored. Callers still count every valid
    // occurrence toward the attribute cap so input cap accounting is stable.
    to _entry_map_has_key(entry_map, key)
        // defaultdict lookup is O(1); attribute values are never nothing, so
        // the default sentinel distinguishes presence without scanning entries.
        give back collections.get(entry_map, key).value is not nothing
    end
    to _put_attribute_first(entry_map, key, value)
        if not _entry_map_has_key(entry_map, key) then
            give back collections.put(entry_map, key, value)
        end
        give back entry_map
    end
    // Unknown extension names keep their historical hyphen-to-underscore
    // spelling when they are alone, but an underscore spelling that collides
    // with it must remain addressable instead of being silently dropped. The
    // escaped form doubles underscores and encodes hyphen/space uniquely.
    to _escape_unknown_attribute_key(source)
        set wcp_euak_chunks to []
        for each wcp_euak_byte in bytes.from_text(source)
            if wcp_euak_byte is 95 then
                append("wcp_euak_chunks", "__")
            else if wcp_euak_byte is 45 then
                append("wcp_euak_chunks", "_h_")
            else if wcp_euak_byte is 32 then
                append("wcp_euak_chunks", "_s_")
            else
                append("wcp_euak_chunks", bytes.text([wcp_euak_byte]))
            end
        end
        give back _join_chunks(wcp_euak_chunks)
    end
    to _put_attribute_pair(entry_map, sources, raw_name, key, value)
        if _is_known_attribute(key) then
            if not _entry_map_has_key(entry_map, key) then
                give back [collections.put(entry_map, key, value), sources]
            end
            give back [entry_map, sources]
        end
        set wcp_uap_source to lowercase(trim(raw_name))
        if not _entry_map_has_key(entry_map, key) then
            set wcp_uap_sources to collections.put(sources, key, wcp_uap_source)
            set wcp_uap_sources to collections.put(wcp_uap_sources, "\u0000wcp_source\u0000" + wcp_uap_source, yes)
            give back [collections.put(entry_map, key, value), wcp_uap_sources]
        end
        set wcp_uap_existing to collections.get(sources, key).value
        if wcp_uap_existing is wcp_uap_source then
            give back [entry_map, sources]
        end
        // The same raw spelling may already be stored under an escaped
        // collision key (X-Foo then X_Foo then X_Foo again). RFC 6265 keeps
        // the first occurrence, so a repeat spelling must not mint x__foo_.
        if collections.get(sources, "\u0000wcp_source\u0000" + wcp_uap_source).value is not nothing then
            give back [entry_map, sources]
        end
        set wcp_uap_candidate to _escape_unknown_attribute_key(wcp_uap_source)
        while _entry_map_has_key(entry_map, wcp_uap_candidate) or wcp_uap_candidate is key
            set wcp_uap_candidate to wcp_uap_candidate + "_"
        end
        // Escaping expands '-'/'_'/' ' and collision suffixes add underscores;
        // drop the candidate when it no longer satisfies the attribute-name
        // token and length contract enforced by parser and serializer.
        if wcp_uap_candidate is "" or _byte_length(wcp_uap_candidate) > wcp_max_attribute_name_length or not _is_valid_attribute_name(wcp_uap_candidate) then
            give back [entry_map, sources]
        end
        set wcp_uap_sources to collections.put(sources, wcp_uap_candidate, wcp_uap_source)
        set wcp_uap_sources to collections.put(wcp_uap_sources, "\u0000wcp_source\u0000" + wcp_uap_source, yes)
        give back [collections.put(entry_map, wcp_uap_candidate, value), wcp_uap_sources]
    end
    to _entries_to_record(entries)
        set wcp_record_names to []
        set wcp_record_values to []
        for each wcp_record_entry in entries
            append("wcp_record_names", wcp_record_entry.key)
            append("wcp_record_values", wcp_record_entry.value)
        end
        give back collections.namedtuple(wcp_record_names, wcp_record_values)
    end
    // Header labels are exactly "Cookie" or "Set-Cookie" (case-insensitive)
    // immediately followed by the colon. Whitespace inside the label field,
    // such as "Cookie : x", is not a valid HTTP header label and must not be
    // silently treated as one. Any CR/LF byte anywhere in the raw header is
    // rejected before splitting.
    to _header_label(header)
        if _has_trim_removed_line_break(header) or _has_line_break_byte(header) then
            give back ""
        end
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
    // A label that trims to Cookie/Set-Cookie but retains internal or trailing
    // whitespace before the colon is a malformed header label. Treating it as
    // unlabeled input would let a second parser disagree about the field name.
    to _header_label_is_malformed(header)
        if not is_text(header) then
            give back no
        end
        if _has_trim_removed_line_break(header) or _has_line_break_byte(header) then
            give back no
        end
        set wcp_hlm_text to trim(header)
        set wcp_hlm_colon to text.index_of(wcp_hlm_text, ":")
        if wcp_hlm_colon is nothing then
            give back no
        end
        set wcp_hlm_raw to text.slice(wcp_hlm_text, 0, wcp_hlm_colon)
        set wcp_hlm_label to lowercase(trim(wcp_hlm_raw))
        if wcp_hlm_label is "cookie" or wcp_hlm_label is "set-cookie" then
            if wcp_hlm_raw is not trim(wcp_hlm_raw) then
                give back yes
            end
        end
        give back no
    end
    // Remove the optional "Cookie:" or "Set-Cookie:" label from a header line.
    to _header_value(header)
        if _has_trim_removed_line_break(header) or _has_line_break_byte(header) then
            give back ""
        end
        set wcp_header_text to trim(header)
        set wcp_header_colon to text.index_of(wcp_header_text, ":")
        if wcp_header_colon is not nothing then
            set wcp_header_raw_label to text.slice(wcp_header_text, 0, wcp_header_colon)
            set wcp_header_label to lowercase(trim(wcp_header_raw_label))
            if wcp_header_label is "cookie" or wcp_header_label is "set-cookie" then
                if wcp_header_raw_label is not trim(wcp_header_raw_label) then
                    give back ""
                end
                set wcp_header_rest to text.slice(wcp_header_text, wcp_header_colon + 1, length(wcp_header_text) - wcp_header_colon - 1)
                if _has_trim_removed_line_break(wcp_header_rest) then
                    give back ""
                end
                give back trim(wcp_header_rest)
            end
        end
        give back wcp_header_text
    end
    // Only validated text reaches this helper; list inputs are handled by
    // _cookie_pairs directly so no unreachable container branch can hide here.
    to _header_text(header)
        if is_text(header) then
            give back header
        end
        give back ""
    end
    // Bound segment materialisation before splitting so a header made of
    // thousands of semicolons cannot bypass the advertised scan cap by
    // allocating and walking an oversized segment list in every phase.
    to _split_segment_count_exceeds_budget(text_value, separator)
        if length(text_value) < wcp_max_scan_attempts then
            give back no
        end
        set wcp_sscb_separator_bytes to bytes.from_text(separator)
        if length(wcp_sscb_separator_bytes) is 0 then
            give back no
        end
        set wcp_sscb_separator_byte to wcp_sscb_separator_bytes[0]
        set wcp_sscb_count to 0
        for each wcp_sscb_byte in bytes.from_text(text_value)
            if wcp_sscb_byte is wcp_sscb_separator_byte then
                set wcp_sscb_count to wcp_sscb_count + 1
                if wcp_sscb_count >= wcp_max_scan_attempts then
                    give back yes
                end
            end
        end
        give back no
    end
    to _split_plain(text_value, separator)
        if _split_segment_count_exceeds_budget(text_value, separator) then
            give back []
        end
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
    // When a quote is left unterminated, the result is marked malformed. The
    // legacy segment list still re-splits only the final segment literally so
    // request-cookie recovery remains compatible, while Set-Cookie attribute
    // callers reject malformed input wholesale instead of promoting bytes from
    // inside the quoted value into real attributes.
    to _split_quoted_result(text_value, separator)
        if _split_segment_count_exceeds_budget(text_value, separator) then
            give back {segments: [], malformed: yes}
        end
        if text.index_of(text_value, "\"") is nothing and text.index_of(text_value, "\\") is nothing then
            give back {segments: _split_plain(text_value, separator), malformed: no}
        end
        set wcp_split_parts to []
        set wcp_split_chunks to []
        set wcp_split_quoted to no
        set wcp_split_escaped to no
        set wcp_split_has_equals to no
        set wcp_split_after_equals to no
        set wcp_split_bytes to bytes.from_text(text_value)
        set wcp_split_length to length(wcp_split_bytes)
        set wcp_split_separator_bytes to bytes.from_text(separator)
        set wcp_split_separator_byte to -1
        if length(wcp_split_separator_bytes) > 0 then
            set wcp_split_separator_byte to wcp_split_separator_bytes[0]
        end
        set wcp_split_index to 0
        while wcp_split_index < wcp_split_length
            set wcp_split_byte to wcp_split_bytes[wcp_split_index]
            if wcp_split_escaped then
                append("wcp_split_chunks", wcp_split_byte)
                set wcp_split_escaped to no
            else if wcp_split_byte is 92 and wcp_split_quoted then
                append("wcp_split_chunks", wcp_split_byte)
                set wcp_split_escaped to yes
                set wcp_split_after_equals to no
            else if wcp_split_byte is 34 then
                if wcp_split_quoted then
                    set wcp_split_quoted to no
                    append("wcp_split_chunks", wcp_split_byte)
                    set wcp_split_after_equals to no
                else if wcp_split_has_equals and wcp_split_after_equals then
                    set wcp_split_quoted to yes
                    append("wcp_split_chunks", wcp_split_byte)
                    set wcp_split_after_equals to no
                else
                    append("wcp_split_chunks", wcp_split_byte)
                    if wcp_split_has_equals then
                        set wcp_split_after_equals to no
                    end
                end
            else if wcp_split_byte is wcp_split_separator_byte and not wcp_split_quoted then
                append("wcp_split_parts", bytes.text(wcp_split_chunks))
                set wcp_split_chunks to []
                set wcp_split_has_equals to no
                set wcp_split_after_equals to no
            else
                append("wcp_split_chunks", wcp_split_byte)
                if wcp_split_byte is 61 and not wcp_split_quoted and not wcp_split_has_equals then
                    set wcp_split_has_equals to yes
                    set wcp_split_after_equals to yes
                else if wcp_split_has_equals then
                    // Only SP/HTAB are OWS after "="; raw CR/LF or other
                    // controls must not be treated as whitespace that opens a
                    // quoted value and hides separators.
                    if wcp_split_byte is not 32 and wcp_split_byte is not 9 then
                        set wcp_split_after_equals to no
                    end
                end
            end
            set wcp_split_index to wcp_split_index + 1
        end
        if wcp_split_quoted then
            for each wcp_split_tail in _split_plain(bytes.text(wcp_split_chunks), separator)
                append("wcp_split_parts", wcp_split_tail)
            end
            give back {segments: wcp_split_parts, malformed: yes}
        end
        append("wcp_split_parts", bytes.text(wcp_split_chunks))
        give back {segments: wcp_split_parts, malformed: no}
    end
    to _split_quoted(text_value, separator)
        give back _split_quoted_result(text_value, separator).segments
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
        set wcp_quote_inner_bytes to bytes.from_text(wcp_quote_inner)
        set wcp_quote_inner_length to length(wcp_quote_inner_bytes)
        set wcp_quote_chunks to []
        set wcp_quote_index to 0
        while wcp_quote_index < wcp_quote_inner_length
            set wcp_quote_byte to wcp_quote_inner_bytes[wcp_quote_index]
            if wcp_quote_byte is 92 then
                if wcp_quote_index + 1 < wcp_quote_inner_length then
                    set wcp_quote_index to wcp_quote_index + 1
                    set wcp_quote_byte to wcp_quote_inner_bytes[wcp_quote_index]
                else
                    // A trailing backslash escapes the closing quote, so the
                    // quoted value is unterminated. Match _split_quoted and
                    // keep the raw text instead of emitting a dangling escape.
                    give back value
                end
            end
            append("wcp_quote_chunks", wcp_quote_byte)
            set wcp_quote_index to wcp_quote_index + 1
        end
        give back bytes.text(wcp_quote_chunks)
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
        if length(wcp_single_text) > wcp_max_header_length then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        if _byte_length(wcp_single_text) > wcp_max_header_length then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        if _has_line_break_byte(wcp_single_text) then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        if _header_label_is_malformed(wcp_single_text) then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        set wcp_single_label to _header_label(wcp_single_text)
        // Request-cookie parsing never accepts a response Set-Cookie line:
        // its attribute name=value segments would otherwise look like cookies
        // and leak Path/Domain/Max-Age into the request cookie map.
        if wcp_single_label is "set-cookie" then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        set wcp_single_cookie_label to no
        if wcp_single_label is "cookie" then
            set wcp_single_cookie_label to yes
        end
        set wcp_single_header to _header_value(wcp_single_text)
        if wcp_single_header is "" then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        if _split_segment_count_exceeds_budget(wcp_single_header, ";") then
            give back {pairs: [], overflow: yes}
        end
        set wcp_single_has_break to _has_line_break_byte(wcp_single_header)
        set wcp_single_count to 0
        set wcp_single_overflow to no
        set wcp_single_scanned to 0
        if wcp_single_label is "set-cookie" then
            set wcp_single_split to _split_quoted_result(wcp_single_header, ";")
            if wcp_single_split.malformed then
                give back {pairs: wcp_single_pairs, overflow: no}
            end
            set wcp_single_segments to wcp_single_split.segments
            if _segments_have_edge_line_break(wcp_single_segments) then
                give back {pairs: wcp_single_pairs, overflow: no}
            end
            if length(wcp_single_segments) > 0 then
                set wcp_single_header to trim(wcp_single_segments[0])
            else
                set wcp_single_header to ""
            end
            // Reuse the first segment from the quoted split instead of
            // splitting the leading cookie pair a second time.
            set wcp_single_scan_segments to [wcp_single_header]
        else if wcp_single_cookie_label then
            set wcp_single_scan_segments to _split_plain(wcp_single_header, ";")
        else
            set wcp_single_scan_segments to _split_quoted(wcp_single_header, ";")
        end
        if _segments_have_edge_line_break(wcp_single_scan_segments) then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        for each wcp_single_segment in wcp_single_scan_segments
            if wcp_single_overflow then
                break
            end
            if wcp_single_scanned >= wcp_max_scan_attempts then
                give back {pairs: [], overflow: yes}
            end
            set wcp_single_scanned to wcp_single_scanned + 1
            set wcp_single_part to trim(wcp_single_segment)
            if wcp_single_has_break and _has_line_break_byte(wcp_single_segment) then
                give back {pairs: wcp_single_pairs, overflow: no}
            end
            if wcp_single_part is not "" then
                set wcp_single_equals to text.index_of(wcp_single_part, "=")
                if wcp_single_equals is not nothing then
                    set wcp_single_raw_name to text.slice(wcp_single_part, 0, wcp_single_equals)
                    set wcp_single_raw_value to text.slice(wcp_single_part, wcp_single_equals + 1, length(wcp_single_part) - wcp_single_equals - 1)
                    set wcp_single_name to trim(wcp_single_raw_name)
                    set wcp_single_value to trim(wcp_single_raw_value)
                    set wcp_single_accept to yes
                    if _has_trim_removed_line_break(wcp_single_raw_name) or _has_trim_removed_line_break(wcp_single_raw_value) then
                        set wcp_single_accept to no
                    end
                    if wcp_single_cookie_label then
                        if _has_quote_or_backslash_byte(wcp_single_value) then
                            set wcp_single_accept to no
                        end
                    else
                        set wcp_single_value to _unquote(wcp_single_value)
                    end
                    if wcp_single_accept and _is_valid_cookie_name(wcp_single_name) and _is_wire_cookie_value(wcp_single_value) then
                        if wcp_single_count < wcp_max_cookie_count then
                            append("wcp_single_pairs", {name: wcp_single_name, value: wcp_single_value})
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
        set wcp_record_pair_keys to keys(record)
        if _has_conflicting_alias_with_keys(record, wcp_record_pair_keys, ["name", "key"]) then
            give back nothing
        end
        set wcp_record_pair_raw_name to _first_option_with_keys(record, wcp_record_pair_keys, ["name", "key"], "")
        if not contains(wcp_record_pair_keys, "value") then
            give back nothing
        end
        set wcp_record_pair_raw_value to collections.field(record, "value")
        if wcp_record_pair_raw_value is nothing then
            give back nothing
        end
        if is_record(wcp_record_pair_raw_name) or is_list(wcp_record_pair_raw_name) or is_record(wcp_record_pair_raw_value) or is_list(wcp_record_pair_raw_value) then
            give back nothing
        end
        if is_text(wcp_record_pair_raw_name) then
            if length(wcp_record_pair_raw_name) > wcp_max_name_length or _byte_length(wcp_record_pair_raw_name) > wcp_max_name_length then
                give back nothing
            end
        end
        if is_text(wcp_record_pair_raw_value) then
            if length(wcp_record_pair_raw_value) > wcp_max_value_length or _byte_length(wcp_record_pair_raw_value) > wcp_max_value_length then
                give back nothing
            end
        end
        if not _is_safe_text_number(wcp_record_pair_raw_name) or not _is_safe_text_number(wcp_record_pair_raw_value) then
            give back nothing
        end
        set wcp_record_pair_raw_name_text to _as_text(wcp_record_pair_raw_name, "")
        set wcp_record_pair_raw_value_text to _as_text(wcp_record_pair_raw_value, "")
        set wcp_record_pair_name to trim(wcp_record_pair_raw_name_text)
        set wcp_record_pair_value to trim(wcp_record_pair_raw_value_text)
        if _has_control_byte(wcp_record_pair_raw_name_text) or _has_unicode_line_separator(wcp_record_pair_raw_name_text) then
            give back nothing
        end
        if _has_control_byte(wcp_record_pair_raw_value_text) or _has_unicode_line_separator(wcp_record_pair_raw_value_text) then
            give back nothing
        end
        if _has_trim_removed_line_break(wcp_record_pair_raw_name_text) or _has_trim_removed_line_break(wcp_record_pair_raw_value_text) then
            give back nothing
        end
        if not _is_valid_cookie_name(wcp_record_pair_name) or not _is_structured_cookie_value(wcp_record_pair_value) then
            give back nothing
        end
        give back {name: wcp_record_pair_name, value: wcp_record_pair_value}
    end
    // Return the raw [{name, value}] entries in header order plus whether the
    // input was rejected fail-closed. Lookup fallbacks must consult rejected so
    // they can never resurrect a cookie from an input this parser discarded.
    to _cookie_pairs_result(header, budget)
        set wcp_pairs to []
        set wcp_pairs_budget to budget
        if not is_text(header) and not is_list(header) then
            give back {pairs: wcp_pairs, rejected: no, budget: wcp_pairs_budget}
        end
        if is_list(header) then
            set wcp_pairs_count to 0
            set wcp_pairs_junk to 0
            set wcp_pairs_bytes to 0
            for each wcp_pairs_header_item in header
                if wcp_pairs_count >= wcp_max_cookie_count then
                    // Cookie-count overflow fails closed instead of returning
                    // a silently truncated cookie set.
                    give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                end
                if wcp_pairs_junk >= wcp_max_scan_attempts or wcp_pairs_bytes > wcp_max_total_input_bytes then
                    give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                end
                if is_text(wcp_pairs_header_item) then
                    // Reject oversized text by character count before any
                    // helper can trim or materialise its bytes.
                    if length(wcp_pairs_header_item) > wcp_max_total_input_bytes then
                        give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                    end
                    if _has_line_break_byte(wcp_pairs_header_item) then
                        give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                    end
                    if text.index_of(wcp_pairs_header_item, ":") is not nothing and _header_label_is_malformed(wcp_pairs_header_item) then
                        give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                    end
                    set wcp_pairs_before to wcp_pairs_count
                    set wcp_pairs_bytes to wcp_pairs_bytes + _byte_length(wcp_pairs_header_item) + 2
                    if wcp_pairs_bytes > wcp_max_total_input_bytes then
                        give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                    end
                    set wcp_pairs_single_result to _single_header_pairs_result(wcp_pairs_header_item)
                    if wcp_pairs_single_result.overflow then
                        give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                    end
                    for each wcp_pairs_header_pair in wcp_pairs_single_result.pairs
                        if wcp_pairs_count < wcp_max_cookie_count then
                            append("wcp_pairs", wcp_pairs_header_pair)
                            set wcp_pairs_count to wcp_pairs_count + 1
                        else
                            give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                        end
                    end
                    if wcp_pairs_count is wcp_pairs_before then
                        set wcp_pairs_junk to wcp_pairs_junk + 1
                    end
                else if is_record(wcp_pairs_header_item) then
                    set wcp_pairs_raw_result to _raw_input_bytes(wcp_pairs_header_item, wcp_pairs_budget)
                    set wcp_pairs_budget to wcp_pairs_raw_result[1]
                    set wcp_pairs_bytes to wcp_pairs_bytes + wcp_pairs_raw_result[0] + 2
                    if wcp_pairs_bytes > wcp_max_total_input_bytes then
                        give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                    end
                    set wcp_pairs_record_pair to _record_cookie_pair(wcp_pairs_header_item)
                    if wcp_pairs_record_pair is nothing then
                        set wcp_pairs_junk to wcp_pairs_junk + 1
                    else if wcp_pairs_count < wcp_max_cookie_count then
                        append("wcp_pairs", wcp_pairs_record_pair)
                        set wcp_pairs_count to wcp_pairs_count + 1
                    else
                        give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
                    end
                else
                    set wcp_pairs_junk to wcp_pairs_junk + 1
                end
            end
            give back {pairs: wcp_pairs, rejected: no, budget: wcp_pairs_budget}
        end
        set wcp_pairs_text_result to _single_header_pairs_result(header)
        if wcp_pairs_text_result.overflow then
            give back {pairs: [], rejected: yes, budget: wcp_pairs_budget}
        end
        give back {pairs: wcp_pairs_text_result.pairs, rejected: no, budget: wcp_pairs_budget}
    end
    to _cookie_pairs(header, budget)
        set wcp_cp_result to _cookie_pairs_result(header, budget)
        give back [wcp_cp_result.pairs, wcp_cp_result.budget]
    end
    // Internal header parser shares the caller's raw-node budget. Public
    // entry points create one fresh budget record; re-entrant phases accumulate
    // against the same single-call cap by threading it explicitly.
    to _parse_cookie_header_internal(header, budget, first_wins)
        set wcp_pch_budget to budget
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
                    // Structured record overflow fails closed instead of
                    // silently returning a truncated cookie map.
                    give back [collections.namedtuple([], []), wcp_pch_budget]
                end
                if wcp_passthrough_scanned >= wcp_max_scan_attempts or wcp_passthrough_bytes > wcp_max_total_input_bytes then
                    give back [collections.namedtuple([], []), wcp_pch_budget]
                end
                set wcp_passthrough_scanned to wcp_passthrough_scanned + 1
                set wcp_passthrough_raw_value to collections.field(header, wcp_passthrough_key)
                set wcp_passthrough_name to _as_text(wcp_passthrough_key, "")
                set wcp_passthrough_value to _as_text(wcp_passthrough_raw_value, "")
                set wcp_passthrough_raw_result to _raw_input_bytes(wcp_passthrough_raw_value, wcp_pch_budget)
                set wcp_pch_budget to wcp_passthrough_raw_result[1]
                set wcp_passthrough_bytes to wcp_passthrough_bytes + _byte_length(wcp_passthrough_name) + wcp_passthrough_raw_result[0]
                if wcp_passthrough_bytes > wcp_max_total_input_bytes then
                    give back [collections.namedtuple([], []), wcp_pch_budget]
                end
                set wcp_passthrough_key_ok to yes
                if not _is_safe_text_number(wcp_passthrough_key) then
                    set wcp_passthrough_key_ok to no
                end
                set wcp_passthrough_value_ok to yes
                if not _is_safe_text_number(wcp_passthrough_raw_value) then
                    set wcp_passthrough_value_ok to no
                end
                if wcp_passthrough_raw_value is not nothing and wcp_passthrough_key_ok and wcp_passthrough_value_ok and not is_record(wcp_passthrough_raw_value) and not is_list(wcp_passthrough_raw_value) and _is_valid_cookie_name(wcp_passthrough_name) and not _has_control_byte(wcp_passthrough_name) and not _has_unicode_line_separator(wcp_passthrough_name) and not _has_trim_removed_line_break(wcp_passthrough_name) and not _has_control_byte(wcp_passthrough_value) and not _has_unicode_line_separator(wcp_passthrough_value) and not _has_trim_removed_line_break(wcp_passthrough_value) and _is_structured_cookie_value(wcp_passthrough_value) and _is_structured_cookie_value(trim(wcp_passthrough_value)) then
                    // Keys that collapse to the same trimmed name must merge
                    // like wire duplicates: first position, last value. Passing
                    // duplicates to namedtuple would raise on untrusted records.
                    if not first_wins or collections.get(wcp_passthrough_map, trim(wcp_passthrough_name)).value is nothing then
                        set wcp_passthrough_map to collections.put(wcp_passthrough_map, trim(wcp_passthrough_name), trim(wcp_passthrough_value))
                    end
                    set wcp_passthrough_count to wcp_passthrough_count + 1
                end
            end
            give back [_entry_map_record(wcp_passthrough_map), wcp_pch_budget]
        end
        set wcp_pch_pairs_result to _cookie_pairs(header, wcp_pch_budget)
        set wcp_pch_budget to wcp_pch_pairs_result[1]
        give back [_cookie_pairs_to_record(wcp_pch_pairs_result[0], first_wins), wcp_pch_budget]
    end
    to _cookie_pairs_to_record(pairs, first_wins)
        set wcp_parse_names to []
        set wcp_parse_ordered_values to []
        for each wcp_parse_pair in pairs
            append("wcp_parse_names", wcp_parse_pair.name)
            append("wcp_parse_ordered_values", wcp_parse_pair.value)
        end
        // The overwhelmingly common case has unique cookie names, and a
        // namedtuple validates that in linear time. Fall back to explicit
        // last-value-wins collapsing only when a duplicate name is present.
        set wcp_parse_fast_tuple to nothing
        set wcp_parse_fast_ok to no
        try
            set wcp_parse_fast_tuple to collections.namedtuple(wcp_parse_names, wcp_parse_ordered_values)
            set wcp_parse_fast_ok to yes
        catch wcp_parse_fast_problem
            set wcp_parse_fast_ok to no
        end
        if wcp_parse_fast_ok then
            give back wcp_parse_fast_tuple
        end
        // Duplicate path: collapse in first-occurrence order with last value
        // using an O(n) name index and value map. First-seen order is preserved
        // while duplicate values overwrite in place without rescanning.
        set wcp_parse_seen_index to collections.defaultdict(nothing)
        set wcp_parse_value_by_name to collections.defaultdict(nothing)
        set wcp_parse_unique_names to []
        set wcp_parse_input_index to 0
        while wcp_parse_input_index < length(wcp_parse_names)
            set wcp_parse_cur_name to wcp_parse_names[wcp_parse_input_index]
            set wcp_parse_cur_value to wcp_parse_ordered_values[wcp_parse_input_index]
            if collections.get(wcp_parse_seen_index, wcp_parse_cur_name).value is nothing then
                set wcp_parse_seen_index to collections.put(wcp_parse_seen_index, wcp_parse_cur_name, length(wcp_parse_unique_names))
                append("wcp_parse_unique_names", wcp_parse_cur_name)
                set wcp_parse_value_by_name to collections.put(wcp_parse_value_by_name, wcp_parse_cur_name, wcp_parse_cur_value)
            else if not first_wins then
                set wcp_parse_value_by_name to collections.put(wcp_parse_value_by_name, wcp_parse_cur_name, wcp_parse_cur_value)
            end
            set wcp_parse_input_index to wcp_parse_input_index + 1
        end
        set wcp_parse_unique_values to []
        for each wcp_parse_unique_name in wcp_parse_unique_names
            append("wcp_parse_unique_values", collections.get(wcp_parse_value_by_name, wcp_parse_unique_name).value)
        end
        give back collections.namedtuple(wcp_parse_unique_names, wcp_parse_unique_values)
    end
    // Parse a Cookie header into a record keyed by cookie name. Later duplicates
    // replace earlier values (see README: this is NOT browser/Go first-match
    // path ordering; use parse_cookie_header_first_wins for auth-sensitive use).
    // Parse a Cookie header into a record keyed by cookie name. The default
    // compatibility policy is last-value-wins (preserving first-seen key
    // position). Browsers send more-specific-path cookies first and Go's
    // Request.Cookie returns the first match, so auth-sensitive callers should
    // use parse_cookie_header_first_wins (or get_cookie_value_first_wins).
    to parse_cookie_header(header)
        set wcp_pch_final to _parse_cookie_header_internal(header, {nodes: 0, suppress: no}, no)
        give back wcp_pch_final[0]
    end
    // Browser/Go-order duplicate policy: first valid value for a name wins.
    to parse_cookie_header_first_wins(header)
        set wcp_pch_fw_final to _parse_cookie_header_internal(header, {nodes: 0, suppress: no}, yes)
        give back wcp_pch_fw_final[0]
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
        if not _is_safe_text_number(candidate_value) then
            give back nothing
        end
        set wcp_vplc_text_value to _as_text(candidate_value, "")
        set wcp_vplc_trimmed_value to trim(wcp_vplc_text_value)
        if _has_control_byte(wcp_vplc_text_value) or _has_unicode_line_separator(wcp_vplc_text_value) or _has_trim_removed_line_break(wcp_vplc_text_value) or not _is_structured_cookie_value(wcp_vplc_text_value) or not _is_structured_cookie_value(wcp_vplc_trimmed_value) then
            give back nothing
        end
        give back wcp_vplc_trimmed_value
    end
    // Lookup fallback for explicit pair lists. It applies the same canonical
    // name/value validation and cumulative scan/byte budgets as the header
    // parser, so a pair the parser rejected can never be read back here.
    to _pair_list_value(items, name, budget, first_wins)
        set wcp_pair_list_result to nothing
        set wcp_pair_list_scanned to 0
        set wcp_pair_list_bytes to 0
        set wcp_pair_list_budget to budget
        for each wcp_pair_list_item in items
            if wcp_pair_list_scanned >= wcp_max_scan_attempts or wcp_pair_list_bytes > wcp_max_total_input_bytes then
                give back [nothing, wcp_pair_list_budget]
            end
            set wcp_pair_list_scanned to wcp_pair_list_scanned + 1
            // Always charge every structured item (and any nested container)
            // against the cumulative raw-byte budget before inspecting it.
            // Node accounting is suppressed here because callers already
            // charged the same pair list through the direct lookup or header
            // parser phase; re-counting nodes would double-charge aliases.
            set wcp_pair_list_raw_result to _raw_input_bytes(wcp_pair_list_item, {nodes: wcp_pair_list_budget.nodes, suppress: yes})
            set wcp_pair_list_bytes to wcp_pair_list_bytes + wcp_pair_list_raw_result[0]
            if wcp_pair_list_bytes > wcp_max_total_input_bytes then
                give back [nothing, wcp_pair_list_budget]
            end
            if is_record(wcp_pair_list_item) then
                set wcp_pair_list_item_keys to keys(wcp_pair_list_item)
                set wcp_pair_list_candidate to nothing
                if not _has_conflicting_alias_with_keys(wcp_pair_list_item, wcp_pair_list_item_keys, ["name", "key"]) then
                    set wcp_pair_list_candidate to _first_option_with_keys(wcp_pair_list_item, wcp_pair_list_item_keys, ["name", "key"], nothing)
                end
                set wcp_pair_list_value to _field_with_keys(wcp_pair_list_item, wcp_pair_list_item_keys, "value", nothing)
                set wcp_pair_list_checked to _valid_pair_list_candidate(wcp_pair_list_candidate, wcp_pair_list_value, name)
                if wcp_pair_list_checked is not nothing then
                    if not first_wins or wcp_pair_list_result is nothing then
                        set wcp_pair_list_result to wcp_pair_list_checked
                    end
                end
            else if is_list(wcp_pair_list_item) then
                if length(wcp_pair_list_item) >= 2 then
                    set wcp_pair_list_candidate to wcp_pair_list_item[0]
                    set wcp_pair_list_value to wcp_pair_list_item[1]
                    set wcp_pair_list_checked to _valid_pair_list_candidate(wcp_pair_list_candidate, wcp_pair_list_value, name)
                    if wcp_pair_list_checked is not nothing then
                        if not first_wins or wcp_pair_list_result is nothing then
                            set wcp_pair_list_result to wcp_pair_list_checked
                        end
                    end
                end
            end
        end
        give back [wcp_pair_list_result, wcp_pair_list_budget]
    end
    // Direct and nested record lookups must reject the same malformed values
    // as wire parsing: control bytes, oversized text, and containers. Scalar
    // values are converted through the same safe-number, _as_text, and trim
    // path as parse_cookie_header so numbers and booleans return text.
    to _validated_lookup_value(value)
        if value is nothing then
            give back nothing
        end
        if is_record(value) or is_list(value) then
            give back nothing
        end
        if not _is_safe_text_number(value) then
            give back nothing
        end
        set wcp_vlv_text to _as_text(value, "")
        set wcp_vlv_trimmed to trim(wcp_vlv_text)
        if _has_control_byte(wcp_vlv_text) or _has_unicode_line_separator(wcp_vlv_text) or _has_trim_removed_line_break(wcp_vlv_text) or not _is_structured_cookie_value(wcp_vlv_text) or not _is_structured_cookie_value(wcp_vlv_trimmed) then
            give back nothing
        end
        give back wcp_vlv_trimmed
    end
    // Record keys are trimmed for lookup exactly like parse_cookie_header trims
    // structured keys. Every key that trims to the requested name participates
    // in order so duplicate trimmed aliases use the same last-valid-value-wins
    // semantics as the parser instead of short-circuiting on an exact key.
    to _record_trimmed_lookup(record, name, budget, first_wins)
        set wcp_rtl_keys to keys(record)
        set wcp_rtl_seen to no
        set wcp_rtl_result to nothing
        set wcp_rtl_scanned to 0
        set wcp_rtl_bytes to 0
        set wcp_rtl_budget to budget
        for each wcp_rtl_key in wcp_rtl_keys
            if wcp_rtl_scanned >= wcp_max_cookie_count or wcp_rtl_bytes > wcp_max_total_input_bytes then
                give back [yes, nothing, wcp_rtl_budget]
            end
            set wcp_rtl_scanned to wcp_rtl_scanned + 1
            set wcp_rtl_key_text to _as_text(wcp_rtl_key, "")
            set wcp_rtl_raw_value to collections.field(record, wcp_rtl_key)
            set wcp_rtl_raw_result to _raw_input_bytes(wcp_rtl_raw_value, wcp_rtl_budget)
            set wcp_rtl_budget to wcp_rtl_raw_result[1]
            set wcp_rtl_bytes to wcp_rtl_bytes + _byte_length(wcp_rtl_key_text) + wcp_rtl_raw_result[0]
            if wcp_rtl_bytes > wcp_max_total_input_bytes then
                give back [yes, nothing, wcp_rtl_budget]
            end
            if _is_safe_text_number(wcp_rtl_key) and _is_valid_cookie_name(wcp_rtl_key_text) and not _has_trim_removed_line_break(wcp_rtl_key_text) and _byte_length(wcp_rtl_key_text) <= wcp_max_name_length and trim(wcp_rtl_key_text) is name then
                set wcp_rtl_seen to yes
                set wcp_rtl_validated to _validated_lookup_value(wcp_rtl_raw_value)
                if wcp_rtl_validated is not nothing then
                    if not first_wins or wcp_rtl_result is nothing then
                        set wcp_rtl_result to wcp_rtl_validated
                    end
                end
            end
        end
        give back [wcp_rtl_seen, wcp_rtl_result, wcp_rtl_budget]
    end
    to _get_cookie_value_entry(source, name, budget, first_wins)
        if not _is_valid_cookie_name(name) then
            give back [nothing, budget]
        end
        set wcp_get_name to trim(name)
        set wcp_get_budget to budget
        if is_text(source) then
            set wcp_get_parsed to _parse_cookie_header_internal(source, wcp_get_budget, first_wins)
            set wcp_get_budget to wcp_get_parsed[1]
            give back [_field(wcp_get_parsed[0], wcp_get_name, nothing), wcp_get_budget]
        end
        if is_list(source) then
            // A list the header parser rejected fail-closed (count/scan/byte
            // overflow) must not be re-scanned by the pair fallback, otherwise
            // auth-style lookups could read back a value the parser discarded.
            set wcp_get_list_result to _cookie_pairs_result(source, wcp_get_budget)
            set wcp_get_budget to wcp_get_list_result.budget
            if wcp_get_list_result.rejected then
                give back [nothing, wcp_get_budget]
            end
            // Reuse the validated pair scan instead of reparsing and charging
            // the shared raw-node budget twice.
            set wcp_get_cookies to _cookie_pairs_to_record(wcp_get_list_result.pairs, first_wins)
            set wcp_get_cookie_value to _field(wcp_get_cookies, wcp_get_name, nothing)
            if wcp_get_cookie_value is not nothing then
                give back [wcp_get_cookie_value, wcp_get_budget]
            end
            set wcp_get_pair_result to _pair_list_value(source, wcp_get_name, wcp_get_budget, first_wins)
            set wcp_get_budget to wcp_get_pair_result[1]
            if wcp_get_pair_result[0] is not nothing then
                give back [wcp_get_pair_result[0], wcp_get_budget]
            end
            give back [nothing, wcp_get_budget]
        end
        if is_record(source) then
            set wcp_get_direct_result to _record_trimmed_lookup(source, wcp_get_name, wcp_get_budget, first_wins)
            set wcp_get_budget to wcp_get_direct_result[2]
            if wcp_get_direct_result[1] is not nothing then
                give back [wcp_get_direct_result[1], wcp_get_budget]
            end
            if wcp_get_direct_result[0] then
                give back [nothing, wcp_get_budget]
            end
            set wcp_get_source_keys to keys(source)
            set wcp_get_nested to _field_with_keys(source, wcp_get_source_keys, "cookies", nothing)
            if is_record(wcp_get_nested) then
                set wcp_get_nested_result to _record_trimmed_lookup(wcp_get_nested, wcp_get_name, wcp_get_budget, first_wins)
                set wcp_get_budget to wcp_get_nested_result[2]
                if wcp_get_nested_result[1] is not nothing then
                    give back [wcp_get_nested_result[1], wcp_get_budget]
                end
                // The nested cookies map is authoritative when it contains a
                // matching key, even if its value was rejected or its partial
                // scan exhausted the budget: never fall through to pairs.
                if wcp_get_nested_result[0] then
                    give back [nothing, wcp_get_budget]
                end
            end
            set wcp_get_pairs to _field_with_keys(source, wcp_get_source_keys, "pairs", nothing)
            if is_list(wcp_get_pairs) then
                set wcp_get_pair_result to _pair_list_value(wcp_get_pairs, wcp_get_name, wcp_get_budget, first_wins)
                set wcp_get_budget to wcp_get_pair_result[1]
                if wcp_get_pair_result[0] is not nothing then
                    give back [wcp_get_pair_result[0], wcp_get_budget]
                end
            end
            give back [nothing, wcp_get_budget]
        end
        give back [nothing, wcp_get_budget]
    end
    to get_cookie_value(source, name)
        set wcp_gcv_result to _get_cookie_value_entry(source, name, {nodes: 0, suppress: no}, no)
        give back wcp_gcv_result[0]
    end
    // First-valid lookup policy: matches browser/Go request header ordering
    // (more specific path cookies are sent first). Prefer this for auth checks.
    to get_cookie_value_first_wins(source, name)
        set wcp_gcv_fw_result to _get_cookie_value_entry(source, name, {nodes: 0, suppress: no}, yes)
        give back wcp_gcv_fw_result[0]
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
            // Percent itself is encoded so "a;b" (a%3Bb) and a literal
            // "a%3Bb" name cannot canonicalise to the same token.
            if _is_token_byte(wcp_enc_token_byte) and wcp_enc_token_byte is not 37 then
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
            if _is_value_byte(wcp_enc_value_byte) and wcp_enc_value_byte is not 37 then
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
            if _is_cookie_octet(wcp_enc_raw_byte) and wcp_enc_raw_byte is not 37 then
                append("wcp_enc_raw_chunks", bytes.text([wcp_enc_raw_byte]))
            else
                append("wcp_enc_raw_chunks", _percent_byte(wcp_enc_raw_byte))
            end
        end
        give back _join_chunks(wcp_enc_raw_chunks)
    end
    // Attribute values may not contain separators (including comma and equals),
    // quotes, backslashes, control bytes, or non-ASCII.
    to _encode_attribute(value)
        set wcp_enc_attr_chunks to []
        for each wcp_enc_attr_byte in bytes.from_text(value)
            if _is_unsafe_byte(wcp_enc_attr_byte) or wcp_enc_attr_byte is 34 or wcp_enc_attr_byte is 37 or wcp_enc_attr_byte is 44 or wcp_enc_attr_byte is 59 or wcp_enc_attr_byte is 61 or wcp_enc_attr_byte is 92 then
                append("wcp_enc_attr_chunks", _percent_byte(wcp_enc_attr_byte))
            else
                append("wcp_enc_attr_chunks", bytes.text([wcp_enc_attr_byte]))
            end
        end
        give back _join_chunks(wcp_enc_attr_chunks)
    end
    // Attribute values keep the header grammar intact: separators, quotes,
    // backslashes, controls, and non-ASCII bytes are never valid attr values.
    to _has_unsafe_attribute_byte(value)
        if not is_text(value) then
            give back yes
        end
        for each wcp_uab_byte in bytes.from_text(value)
            if _is_unsafe_byte(wcp_uab_byte) or wcp_uab_byte is 34 or wcp_uab_byte is 44 or wcp_uab_byte is 59 or wcp_uab_byte is 61 or wcp_uab_byte is 92 then
                give back yes
            end
        end
        give back no
    end
    // Expires carries an HTTP-date: the comma between weekday and date is a
    // required literal separator, while CTLs, semicolons, quotes, backslashes,
    // equals signs, and non-ASCII still cannot appear unescaped.
    to _has_unsafe_expires_byte(value)
        if not is_text(value) then
            give back yes
        end
        for each wcp_ueb_byte in bytes.from_text(value)
            if _is_unsafe_byte(wcp_ueb_byte) or wcp_ueb_byte is 34 or wcp_ueb_byte is 59 or wcp_ueb_byte is 61 or wcp_ueb_byte is 92 then
                give back yes
            end
        end
        give back no
    end
    to _encode_expires(value)
        set wcp_enc_exp_chunks to []
        for each wcp_enc_exp_byte in bytes.from_text(value)
            if _has_unsafe_expires_single(wcp_enc_exp_byte) then
                append("wcp_enc_exp_chunks", _percent_byte(wcp_enc_exp_byte))
            else
                append("wcp_enc_exp_chunks", bytes.text([wcp_enc_exp_byte]))
            end
        end
        give back _join_chunks(wcp_enc_exp_chunks)
    end
    to _has_unsafe_expires_single(byte)
        if _is_unsafe_byte(byte) or byte is 34 or byte is 37 or byte is 59 or byte is 61 or byte is 92 then
            give back yes
        end
        give back no
    end
    to _max_age_text(value)
        if value is nothing then
            give back ""
        end
        // Reject numeric values that cannot be formatted exactly before their
        // digits are rounded (or turned into exponent notation).
        if not _is_safe_text_number(value) then
            give back ""
        end
        if is_text(value) then
            if length(value) > wcp_max_attribute_length then
                give back ""
            end
            if _byte_length(value) > wcp_max_attribute_length then
                give back ""
            end
            if _has_forbidden_text_byte(value) then
                give back ""
            end
            // Reject Unicode whitespace and other non-OWS edge bytes that
            // trim() would silently erase, matching attribute parsing policy.
            if _has_trim_removed_line_break(value) then
                give back ""
            end
        end
        set wcp_age_text to trim(_as_text(value, ""))
        if wcp_age_text is "" or _byte_length(wcp_age_text) > wcp_max_attribute_length then
            give back ""
        end
        set wcp_age_bytes to bytes.from_text(wcp_age_text)
        set wcp_age_length to length(wcp_age_bytes)
        set wcp_age_index to 0
        if wcp_age_bytes[0] is 45 then
            if wcp_age_length is 1 then
                give back ""
            end
            set wcp_age_index to 1
        end
        while wcp_age_index < wcp_age_length
            set wcp_age_byte to wcp_age_bytes[wcp_age_index]
            if wcp_age_byte < 48 or wcp_age_byte > 57 then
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
        // Values reach this helper after _encode_value, which already
        // percent-encodes DQUOTE and backslash; wrapping is therefore literal.
        // Guard future callers so an unencoded quote/backslash fails closed.
        if _has_quote_or_backslash_byte(value) then
            give back ""
        end
        give back "\"" + value + "\""
    end
    to _serialize_value(value, canonical_options)
        set wcp_sv_raw to _canonical_option_lookup_map(canonical_options, ["raw", "unquoted", "no_quote", "noquotes"], no)
        if _is_yes(wcp_sv_raw) then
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
            if length(value) > wcp_max_attribute_length or _byte_length(value) > wcp_max_attribute_length then
                give back ""
            end
            if _has_forbidden_text_byte(value) or _has_trim_removed_line_break(value) then
                give back ""
            end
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
            if length(value) > wcp_max_attribute_length or _byte_length(value) > wcp_max_attribute_length then
                give back ""
            end
            if _has_forbidden_text_byte(value) or _has_trim_removed_line_break(value) then
                give back ""
            end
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
        if length(raw_name) > wcp_max_attribute_name_length then
            give back ""
        end
        if _byte_length(raw_name) > wcp_max_attribute_name_length then
            give back ""
        end
        if _has_forbidden_name_text(raw_name) then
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
        for each wcp_attribute_byte in bytes.from_text(wcp_attribute_word)
            if wcp_attribute_byte is 45 or wcp_attribute_byte is 32 then
                append("wcp_attribute_chunks", 95)
            else
                append("wcp_attribute_chunks", wcp_attribute_byte)
            end
        end
        give back bytes.text(wcp_attribute_chunks)
    end
    to _is_reserved_key(canonical_key)
        if canonical_key is "name" or canonical_key is "key" or canonical_key is "value" or canonical_key is "raw" or canonical_key is "attributes" then
            give back yes
        end
        give back no
    end
    // Canonicalize structured record keys before checking reserved pseudo-field
    // names so NAME/Attributes cannot leak as extension attributes.
    to _is_reserved_record_key(raw_key)
        set wcp_rrk_text to _as_text(raw_key, "")
        give back _is_reserved_key(_attribute_key(wcp_rrk_text))
    end
    // Find the nested attributes container through the same canonical key
    // mapping used for reserved-key detection. Exact lowercase containers
    // keep their historical semantics; case variants are treated as
    // containers when they carry a record/list so they cannot be silently
    // dropped while scalar reserved pseudo-fields remain ignored.
    to _attributes_container_lookup(record, record_keys, budget)
        set wcp_acl_scanned to 0
        set wcp_acl_bytes to 0
        set wcp_acl_budget to budget
        set wcp_acl_found to no
        set wcp_acl_value to nothing
        for each wcp_acl_key in record_keys
            if wcp_acl_scanned >= wcp_max_scan_attempts or wcp_acl_bytes > wcp_max_total_input_bytes then
                give back [no, nothing, yes, wcp_acl_budget]
            end
            set wcp_acl_scanned to wcp_acl_scanned + 1
            // Charge every raw key (bytes and container nodes) before any
            // conversion, trim, or lowercase allocation touches the key text.
            set wcp_acl_raw_result to _raw_input_bytes(wcp_acl_key, wcp_acl_budget)
            set wcp_acl_budget to wcp_acl_raw_result[1]
            set wcp_acl_bytes to wcp_acl_bytes + wcp_acl_raw_result[0]
            if wcp_acl_bytes > wcp_max_total_input_bytes then
                give back [no, nothing, yes, wcp_acl_budget]
            end
            set wcp_acl_key_text to _as_text(wcp_acl_key, "")
            // Cheaply filter to reserved-container-looking keys before the raw
            // key validation pass. A malformed edge key must still reach the
            // validator so Attributes<CR>/<VT>/<space> cannot act as a container.
            if _is_safe_text_number(wcp_acl_key) and lowercase(trim(wcp_acl_key_text)) is "attributes" then
                if _is_valid_attribute_name(wcp_acl_key_text) and not _has_trim_removed_line_break(wcp_acl_key_text) then
                    set wcp_acl_candidate to collections.field(record, wcp_acl_key)
                    set wcp_acl_scalar_candidate to wcp_acl_candidate is not nothing and not is_text(wcp_acl_candidate) and not is_record(wcp_acl_candidate) and not is_list(wcp_acl_candidate)
                    if wcp_acl_scalar_candidate then
                        // A present but malformed scalar attributes container
                        // must fail closed rather than being silently dropped.
                        give back [no, nothing, yes, wcp_acl_budget]
                    end
                    if wcp_acl_key_text is "attributes" or is_record(wcp_acl_candidate) or is_list(wcp_acl_candidate) then
                        if wcp_acl_found then
                            give back [no, nothing, yes, wcp_acl_budget]
                        end
                        set wcp_acl_found to yes
                        set wcp_acl_value to wcp_acl_candidate
                    end
                end
            end
        end
        if wcp_acl_found then
            give back [yes, wcp_acl_value, no, wcp_acl_budget]
        end
        give back [no, nothing, no, wcp_acl_budget]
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
    // omit the cookie pair for cookie_attributes' attribute-only path;
    // parse_set_cookie rejects that shape fail-closed. Any segment containing
    // "=" is a cookie-pair candidate even when its name looks like an attribute,
    // so Set-Cookie: Path=/ or Set-Cookie: Secure=1 keeps its name/value.
    to _is_attribute_segment(segment)
        if _has_trim_removed_line_break(segment) then
            give back no
        end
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
            if length(value) > wcp_max_attribute_length then
                give back nothing
            end
            if _byte_length(value) > wcp_max_attribute_length then
                give back nothing
            end
            if _has_control_byte(value) or _has_unicode_line_separator(value) then
                give back nothing
            end
            if _has_trim_removed_line_break(value) then
                give back nothing
            end
            if key is "expires" then
                if _has_unsafe_expires_byte(value) then
                    give back nothing
                end
            else if not _is_flag_attribute(key) and key is not "max_age" and key is not "same_site" and key is not "priority" then
                if _has_unsafe_attribute_byte(value) then
                    give back nothing
                end
            end
        end
        if not _is_safe_text_number(value) then
            give back nothing
        end
        if value is nothing then
            give back nothing
        end
        if _is_flag_attribute(key) then
            if not _is_valid_flag_option(value) then
                give back nothing
            end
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
            if key is "expires" then
                if _has_unsafe_expires_byte(wcp_norm_attribute_text) then
                    give back nothing
                end
            else if _has_unsafe_attribute_byte(wcp_norm_attribute_text) then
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
    to _attribute_overflow_entries()
        give back [{key: wcp_attribute_overflow_key, value: yes}]
    end
    to _entries_have_attribute_overflow(entries)
        for each wcp_aoh_entry in entries
            if wcp_aoh_entry.key is wcp_attribute_overflow_key then
                give back yes
            end
        end
        give back no
    end
    // Convert an attribute record into entries, dropping invalid values and
    // enforcing the same attribute-count cap as wire parsing. Overflow fails
    // closed with a sentinel so security attributes are never silently dropped.
    to _attribute_entries_from_record(source, canonical, reject_reserved, budget)
        set wcp_rec_map to collections.defaultdict(nothing)
        set wcp_rec_sources to collections.defaultdict(nothing)
        set wcp_rec_count to 0
        set wcp_rec_scanned to 0
        set wcp_rec_bytes to 0
        set wcp_rec_budget to budget
        for each wcp_rec_key in keys(source)
            if wcp_rec_scanned >= wcp_max_scan_attempts or wcp_rec_bytes > wcp_max_total_input_bytes then
                give back [[], wcp_rec_budget]
            end
            set wcp_rec_key_text to _as_text(wcp_rec_key, "")
            set wcp_rec_scanned to wcp_rec_scanned + 1
            set wcp_rec_raw_value to collections.field(source, wcp_rec_key)
            set wcp_rec_raw_result to _raw_input_bytes(wcp_rec_raw_value, wcp_rec_budget)
            set wcp_rec_budget to wcp_rec_raw_result[1]
            set wcp_rec_bytes to wcp_rec_bytes + _byte_length(wcp_rec_key_text) + wcp_rec_raw_result[0]
            if wcp_rec_bytes > wcp_max_total_input_bytes then
                give back [[], wcp_rec_budget]
            end
            set wcp_rec_skip to no
            if reject_reserved and _is_reserved_record_key(wcp_rec_key_text) then
                if _attribute_key(wcp_rec_key_text) is "attributes" and wcp_rec_key_text is not "attributes" then
                    give back [_attribute_overflow_entries(), wcp_rec_budget]
                end
                set wcp_rec_skip to yes
            end
            if not wcp_rec_skip then
                set wcp_rec_attribute_key to _attribute_key(wcp_rec_key_text)
                if wcp_rec_attribute_key is not "" and _is_valid_attribute_name(wcp_rec_key_text) then
                    set wcp_rec_value to _structured_attribute_value(wcp_rec_attribute_key, wcp_rec_raw_value, canonical)
                    if wcp_rec_value is not nothing then
                        if wcp_rec_count >= wcp_max_attribute_count then
                            give back [_attribute_overflow_entries(), wcp_rec_budget]
                        end
                        set wcp_rec_put to _put_attribute_pair(wcp_rec_map, wcp_rec_sources, wcp_rec_key_text, wcp_rec_attribute_key, wcp_rec_value)
                        set wcp_rec_map to wcp_rec_put[0]
                        set wcp_rec_sources to wcp_rec_put[1]
                        set wcp_rec_count to wcp_rec_count + 1
                    end
                end
            end
        end
        give back [_entry_map_entries(wcp_rec_map), wcp_rec_budget]
    end
    // Unlabeled text is ambiguous between a Cookie header and an
    // attribute-only list. Refuse it whenever any segment carries "=" so a
    // request-controlled cookie pair can never be reinterpreted as Set-Cookie
    // attributes (Domain/Path/Secure injection). Bare flag words remain safe.
    to _has_unlabeled_pair_segment(segments)
        if length(segments) > wcp_max_scan_attempts then
            give back yes
        end
        for each wcp_hups_segment in segments
            if _has_trim_removed_line_break(wcp_hups_segment) or _has_line_break_byte(wcp_hups_segment) then
                give back yes
            end
            set wcp_hups_part to trim(wcp_hups_segment)
            if wcp_hups_part is not "" and text.index_of(wcp_hups_part, "=") is not nothing then
                give back yes
            end
        end
        give back no
    end
    to _attribute_entries_from_segments(segments, start)
        if _segments_have_edge_line_break(segments) then
            give back []
        end
        set wcp_attr_map to collections.defaultdict(nothing)
        set wcp_attr_sources to collections.defaultdict(nothing)
        set wcp_attr_count to 0
        set wcp_attr_scanned to 0
        set wcp_attr_segment_length to length(segments)
        set wcp_attr_index to start
        while wcp_attr_index < wcp_attr_segment_length
            if wcp_attr_scanned >= wcp_max_scan_attempts then
                give back []
            end
            set wcp_attr_scanned to wcp_attr_scanned + 1
            if _has_line_break_byte(segments[wcp_attr_index]) then
                give back []
            end
            set wcp_attr_part to trim(segments[wcp_attr_index])
            if wcp_attr_part is not "" then
                set wcp_attr_equals to text.index_of(wcp_attr_part, "=")
                set wcp_attr_segment_valid to yes
                if wcp_attr_equals is nothing then
                    set wcp_attr_name to trim(wcp_attr_part)
                    set wcp_attr_value to yes
                else
                    set wcp_attr_raw_name to text.slice(wcp_attr_part, 0, wcp_attr_equals)
                    set wcp_attr_raw_value to text.slice(wcp_attr_part, wcp_attr_equals + 1, length(wcp_attr_part) - wcp_attr_equals - 1)
                    if _has_forbidden_text_byte(wcp_attr_raw_name) or _has_trim_removed_line_break(wcp_attr_raw_name) or _has_forbidden_text_byte(wcp_attr_raw_value) or _has_trim_removed_line_break(wcp_attr_raw_value) then
                        set wcp_attr_segment_valid to no
                    end
                    set wcp_attr_name to trim(wcp_attr_raw_name)
                    set wcp_attr_value to trim(wcp_attr_raw_value)
                    set wcp_attr_value to _unquote(wcp_attr_value)
                end
                set wcp_attr_key to _attribute_key(wcp_attr_name)
                if wcp_attr_segment_valid and wcp_attr_key is not "" and _is_valid_attribute_name(wcp_attr_name) and not _is_reserved_key(wcp_attr_key) then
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
                    if wcp_attr_keep is yes and is_text(wcp_attr_value) then
                        if wcp_attr_key is "expires" then
                            if _has_unsafe_expires_byte(wcp_attr_value) then
                                set wcp_attr_keep to no
                            end
                        else if not _is_flag_attribute(wcp_attr_key) and wcp_attr_key is not "max_age" and wcp_attr_key is not "same_site" and wcp_attr_key is not "priority" then
                            if _has_unsafe_attribute_byte(wcp_attr_value) then
                                set wcp_attr_keep to no
                            end
                        end
                    end
                    if wcp_attr_keep is yes then
                        if wcp_attr_count >= wcp_max_attribute_count then
                            give back _attribute_overflow_entries()
                        end
                        set wcp_attr_put to _put_attribute_pair(wcp_attr_map, wcp_attr_sources, wcp_attr_name, wcp_attr_key, wcp_attr_value)
                        set wcp_attr_map to wcp_attr_put[0]
                        set wcp_attr_sources to wcp_attr_put[1]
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
    // SameSite=None requires Secure, but parsing must report only observed
    // attributes. Drop SameSite=None when no wire Secure was observed instead
    // of fabricating Secure; serialization adds the Secure companion itself.
    to _attributes_record(entries)
        if _entries_have_attribute_overflow(entries) then
            give back nothing
        end
        if length(entries) is 0 then
            give back wcp_empty_record
        end
        set wcp_ar_map to _entries_to_map(entries)

        set wcp_ar_has_none to no
        set wcp_ar_has_secure to no
        set wcp_ar_has_secure_key to no
        set wcp_ar_has_partitioned to no
        for each wcp_ar_entry in wcp_ar_map.entries
            if wcp_ar_entry[0] is "same_site" and wcp_ar_entry[1] is "None" then
                set wcp_ar_has_none to yes
            end
            if wcp_ar_entry[0] is "partitioned" and _is_yes(wcp_ar_entry[1]) then
                set wcp_ar_has_partitioned to yes
            end
            if wcp_ar_entry[0] is "secure" then
                set wcp_ar_has_secure_key to yes
                if _is_yes(wcp_ar_entry[1]) then
                    set wcp_ar_has_secure to yes
                end
            end
        end
        // RFC 6265bis: Partitioned cookies must be Secure. Parsing paths drop
        // Partitioned when no Secure was observed on the input; SameSite=None
        // without Secure is similarly omitted rather than auto-repaired.
        if wcp_ar_has_partitioned and not wcp_ar_has_secure then
            set wcp_ar_kept_entries to []
            for each wcp_ar_partition_entry in _entry_map_entries(wcp_ar_map)
                if wcp_ar_partition_entry.key is not "partitioned" then
                    append("wcp_ar_kept_entries", wcp_ar_partition_entry)
                end
            end
            set wcp_ar_map to _entries_to_map(wcp_ar_kept_entries)
        end
        if wcp_ar_has_none and not wcp_ar_has_secure then
            set wcp_ar_kept_entries to []
            for each wcp_ar_none_entry in _entry_map_entries(wcp_ar_map)
                if wcp_ar_none_entry.key is not "same_site" then
                    append("wcp_ar_kept_entries", wcp_ar_none_entry)
                end
            end
            set wcp_ar_map to _entries_to_map(wcp_ar_kept_entries)
        end
        give back _entry_map_record(wcp_ar_map)
    end
    to _attributes_public_record(entries)
        set wcp_apr_record to _attributes_record(entries)
        if wcp_apr_record is nothing then
            give back wcp_empty_record
        end
        give back wcp_apr_record
    end
    to _parse_set_cookie_record(name, value, attr_entries)
        if _entries_have_attribute_overflow(attr_entries) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_attributes to _attributes_record(attr_entries)
        if wcp_set_attributes is nothing then
            give back _parse_set_cookie_record("", "", [])
        end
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
        // Read the normalised attributes in one pass. Repeated try/catch field
        // probes for absent attributes are costly on large parsed lists and
        // throw once per missing field, so default first and overwrite only
        // keys that actually exist.
        if wcp_set_attributes is wcp_empty_record then
            give back collections.namedtuple(wcp_cookie_record_names, [name, value, nothing, nothing, nothing, nothing, nothing, no, no, no, nothing, wcp_set_attributes])
        end
        set wcp_set_out_path to nothing
        set wcp_set_out_domain to nothing
        set wcp_set_out_expires to nothing
        set wcp_set_out_max_age to nothing
        set wcp_set_out_same_site to nothing
        set wcp_set_out_secure to no
        set wcp_set_out_http_only to no
        set wcp_set_out_partitioned to no
        set wcp_set_out_priority to nothing
        for each wcp_set_out_key in keys(wcp_set_attributes)
            set wcp_set_out_value to collections.field(wcp_set_attributes, wcp_set_out_key)
            if wcp_set_out_key is "path" then
                set wcp_set_out_path to wcp_set_out_value
            else if wcp_set_out_key is "domain" then
                set wcp_set_out_domain to wcp_set_out_value
            else if wcp_set_out_key is "expires" then
                set wcp_set_out_expires to wcp_set_out_value
            else if wcp_set_out_key is "max_age" then
                set wcp_set_out_max_age to wcp_set_out_value
            else if wcp_set_out_key is "same_site" then
                set wcp_set_out_same_site to wcp_set_out_value
            else if wcp_set_out_key is "secure" then
                set wcp_set_out_secure to _is_yes(wcp_set_out_value)
            else if wcp_set_out_key is "http_only" then
                set wcp_set_out_http_only to _is_yes(wcp_set_out_value)
            else if wcp_set_out_key is "partitioned" then
                set wcp_set_out_partitioned to _is_yes(wcp_set_out_value)
            else if wcp_set_out_key is "priority" then
                set wcp_set_out_priority to wcp_set_out_value
            end
        end
        give back collections.namedtuple(wcp_cookie_record_names, [name, value, wcp_set_out_path, wcp_set_out_domain, wcp_set_out_expires, wcp_set_out_max_age, wcp_set_out_same_site, wcp_set_out_secure, wcp_set_out_http_only, wcp_set_out_partitioned, wcp_set_out_priority, wcp_set_attributes])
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
                append("wcp_fwp_kept", wcp_fwp_entry)
            end
        end
        give back wcp_fwp_kept
    end
    to _parse_set_cookie_text(header)
        if not is_text(header) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_text to header
        if wcp_set_text is "" or length(wcp_set_text) > wcp_max_header_length then
            give back _parse_set_cookie_record("", "", [])
        end
        if _byte_length(wcp_set_text) > wcp_max_header_length then
            give back _parse_set_cookie_record("", "", [])
        end
        if _has_line_break_byte(wcp_set_text) then
            give back _parse_set_cookie_record("", "", [])
        end
        if _header_label_is_malformed(wcp_set_text) then
            give back _parse_set_cookie_record("", "", [])
        end
        if _header_label(wcp_set_text) is "cookie" then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_split to _split_quoted_result(_header_value(wcp_set_text), ";")
        if wcp_set_split.malformed then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_segments to wcp_set_split.segments
        if length(wcp_set_segments) is 0 then
            give back _parse_set_cookie_record("", "", [])
        end
        if _segments_have_edge_line_break(wcp_set_segments) then
            give back _parse_set_cookie_record("", "", [])
        end
        // A labeled Set-Cookie with no cookie pair (only bare attribute
        // segments) has no cookie name and must fail closed with no
        // attributes, matching the documented contract. cookie_attributes
        // keeps its separate intentional attribute-only parsing path.
        if _header_label(wcp_set_text) is "set-cookie" and _is_attribute_segment(wcp_set_segments[0]) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_first to trim(wcp_set_segments[0])
        set wcp_set_equals to text.index_of(wcp_set_first, "=")
        if wcp_set_equals is nothing then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_raw_name to text.slice(wcp_set_first, 0, wcp_set_equals)
        set wcp_set_name to trim(wcp_set_raw_name)
        if _has_control_byte(wcp_set_raw_name) or _has_unicode_line_separator(wcp_set_raw_name) or _has_trim_removed_line_break(wcp_set_raw_name) then
            give back _parse_set_cookie_record("", "", [])
        end
        if not _is_valid_cookie_name(wcp_set_name) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_value_slice to text.slice(wcp_set_first, wcp_set_equals + 1, length(wcp_set_first) - wcp_set_equals - 1)
        if _has_trim_removed_line_break(wcp_set_value_slice) or _has_line_break_byte(wcp_set_value_slice) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_raw_value to trim(wcp_set_value_slice)
        set wcp_set_value to _unquote(wcp_set_raw_value)
        // Validate the unquoted value against the same wire policy used for
        // request cookies: reject separators, commas, quotes and backslashes
        // so a parsed value can never inject delimiters if re-emitted.
        if not _is_wire_cookie_value(wcp_set_value) then
            give back _parse_set_cookie_record("", "", [])
        end
        if starts_with(wcp_set_name, "__Host-") and _segments_have_attribute(wcp_set_segments, 1, "domain") then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_attr_entries to _attribute_entries_from_segments(wcp_set_segments, 1)
        give back _parse_set_cookie_record(wcp_set_name, wcp_set_value, _filter_wire_partitioned(wcp_set_attr_entries))
    end
    to _attribute_entries_from_list(items, canonical, budget)
        set wcp_attr_list_map to collections.defaultdict(nothing)
        set wcp_attr_list_sources to collections.defaultdict(nothing)
        set wcp_attr_list_count to 0
        set wcp_attr_list_scanned to 0
        set wcp_attr_list_bytes to 0
        set wcp_attr_list_budget to budget
        for each wcp_attr_list_item in items
            if wcp_attr_list_scanned >= wcp_max_scan_attempts or wcp_attr_list_bytes > wcp_max_total_input_bytes then
                give back [[], wcp_attr_list_budget]
            end
            set wcp_attr_list_scanned to wcp_attr_list_scanned + 1
            set wcp_attr_list_raw_result to _raw_input_bytes(wcp_attr_list_item, wcp_attr_list_budget)
            set wcp_attr_list_budget to wcp_attr_list_raw_result[1]
            set wcp_attr_list_bytes to wcp_attr_list_bytes + wcp_attr_list_raw_result[0] + 2
            if wcp_attr_list_bytes > wcp_max_total_input_bytes then
                give back [[], wcp_attr_list_budget]
            end
            if is_record(wcp_attr_list_item) then
                set wcp_attr_list_item_keys to keys(wcp_attr_list_item)
                if not _has_conflicting_alias_with_keys(wcp_attr_list_item, wcp_attr_list_item_keys, ["name", "key"]) then
                    set wcp_attr_list_raw_key_value to _first_option_with_keys(wcp_attr_list_item, wcp_attr_list_item_keys, ["name", "key"], nothing)
                    set wcp_attr_list_raw_key to _as_text(wcp_attr_list_raw_key_value, "")
                    set wcp_attr_list_raw_value to _field_with_keys(wcp_attr_list_item, wcp_attr_list_item_keys, "value", yes)
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if _is_safe_text_number(wcp_attr_list_raw_key_value) and wcp_attr_list_key is not "" and _is_valid_attribute_name(wcp_attr_list_raw_key) and not _is_reserved_key(wcp_attr_list_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            if wcp_attr_list_count >= wcp_max_attribute_count then
                                give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                            end
                            set wcp_attr_list_put to _put_attribute_pair(wcp_attr_list_map, wcp_attr_list_sources, wcp_attr_list_raw_key, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_map to wcp_attr_list_put[0]
                            set wcp_attr_list_sources to wcp_attr_list_put[1]
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            else if is_list(wcp_attr_list_item) then
                if length(wcp_attr_list_item) >= 2 then
                    set wcp_attr_list_raw_key to _as_text(wcp_attr_list_item[0], "")
                    set wcp_attr_list_raw_value to wcp_attr_list_item[1]
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if _is_safe_text_number(wcp_attr_list_item[0]) and wcp_attr_list_key is not "" and _is_valid_attribute_name(wcp_attr_list_raw_key) and not _is_reserved_key(wcp_attr_list_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            if wcp_attr_list_count >= wcp_max_attribute_count then
                                give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                            end
                            set wcp_attr_list_put to _put_attribute_pair(wcp_attr_list_map, wcp_attr_list_sources, wcp_attr_list_raw_key, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_map to wcp_attr_list_put[0]
                            set wcp_attr_list_sources to wcp_attr_list_put[1]
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            else if is_text(wcp_attr_list_item) then
                if _has_line_break_byte(wcp_attr_list_item) or _header_label_is_malformed(wcp_attr_list_item) then
                    give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                end
                if length(wcp_attr_list_item) > wcp_max_header_length or _byte_length(wcp_attr_list_item) > wcp_max_header_length then
                    give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                end
                if _header_label(wcp_attr_list_item) is not "cookie" then
                    set wcp_attr_list_text to _header_value(wcp_attr_list_item)
                    if wcp_attr_list_text is not "" then
                        if _split_segment_count_exceeds_budget(wcp_attr_list_text, ";") then
                            give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                        end
                        set wcp_attr_list_split to _split_quoted_result(wcp_attr_list_text, ";")
                        if wcp_attr_list_split.malformed then
                            give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                        end
                        set wcp_attr_list_segments to wcp_attr_list_split.segments
                        set wcp_attr_list_start to 0
                        set wcp_attr_list_accept to yes
                        if _header_label(wcp_attr_list_item) is "set-cookie" then
                            set wcp_attr_list_start to 1
                            if length(wcp_attr_list_segments) > 0 and _is_attribute_segment(wcp_attr_list_segments[0]) then
                                set wcp_attr_list_start to 0
                            end
                        else if _has_unlabeled_pair_segment(wcp_attr_list_segments) then
                            set wcp_attr_list_accept to no
                        end
                        if wcp_attr_list_accept then
                            set wcp_attr_list_segment_entries to _attribute_entries_from_segments(wcp_attr_list_segments, wcp_attr_list_start)
                            if _entries_have_attribute_overflow(wcp_attr_list_segment_entries) then
                                give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                            end
                            for each wcp_attr_list_entry in wcp_attr_list_segment_entries
                                if wcp_attr_list_count >= wcp_max_attribute_count then
                                    give back [_attribute_overflow_entries(), wcp_attr_list_budget]
                                end
                                set wcp_attr_list_put to _put_attribute_pair(wcp_attr_list_map, wcp_attr_list_sources, wcp_attr_list_entry.key, wcp_attr_list_entry.key, wcp_attr_list_entry.value)
                                set wcp_attr_list_map to wcp_attr_list_put[0]
                                set wcp_attr_list_sources to wcp_attr_list_put[1]
                                set wcp_attr_list_count to wcp_attr_list_count + 1
                            end
                        end
                    end
                end
            end
        end
        give back [_entry_map_entries(wcp_attr_list_map), wcp_attr_list_budget]
    end
    to _nested_attribute_entries(source, budget)
        give back _nested_attribute_entries_with_canonical(source, yes, budget)
    end
    to _nested_attribute_entries_with_canonical(source, canonical, budget)
        if is_record(source) then
            give back _attribute_entries_from_record(source, canonical, yes, budget)
        end
        if is_list(source) then
            give back _attribute_entries_from_list(source, canonical, budget)
        end
        if is_text(source) then
            if length(source) > wcp_max_header_length then
                give back [_attribute_overflow_entries(), budget]
            end
            if _byte_length(source) > wcp_max_header_length then
                give back [_attribute_overflow_entries(), budget]
            end
            if _header_label(source) is "cookie" then
                give back [[], budget]
            end
            if _has_line_break_byte(source) or _header_label_is_malformed(source) then
                give back [_attribute_overflow_entries(), budget]
            end
            if _split_segment_count_exceeds_budget(_header_value(source), ";") then
                give back [_attribute_overflow_entries(), budget]
            end
            set wcp_nested_split to _split_quoted_result(_header_value(source), ";")
            if wcp_nested_split.malformed then
                give back [_attribute_overflow_entries(), budget]
            end
            set wcp_nested_segments to wcp_nested_split.segments
            if _segments_have_edge_line_break(wcp_nested_segments) then
                give back [_attribute_overflow_entries(), budget]
            end
            set wcp_nested_start to 0
            if _header_label(source) is "set-cookie" then
                set wcp_nested_start to 1
                if length(wcp_nested_segments) > 0 and _is_attribute_segment(wcp_nested_segments[0]) then
                    set wcp_nested_start to 0
                end
            else if _has_unlabeled_pair_segment(wcp_nested_segments) then
                give back [[], budget]
            end
            give back [_attribute_entries_from_segments(wcp_nested_segments, wcp_nested_start), budget]
        end
        give back [[], budget]
    end
    to _structured_mentions_domain(value)
        set wcp_smd_nodes to 0
        set wcp_smd_bytes to 0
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
                if wcp_smd_depth >= 16 then
                    give back yes
                end
                set wcp_smd_item_keys to keys(wcp_smd_item)
                for each wcp_smd_key in wcp_smd_item_keys
                    set wcp_smd_key_text to _as_text(wcp_smd_key, "")
                    set wcp_smd_bytes to wcp_smd_bytes + _byte_length(wcp_smd_key_text)
                    if wcp_smd_bytes > wcp_max_total_input_bytes then
                        give back yes
                    end
                    if _attribute_key(wcp_smd_key_text) is "domain" then
                        give back yes
                    end
                    set wcp_smd_record_item to collections.field(wcp_smd_item, wcp_smd_key)
                    if is_record(wcp_smd_record_item) or is_list(wcp_smd_record_item) or is_text(wcp_smd_record_item) then
                        set wcp_smd_work to collections.push_right(wcp_smd_work, [wcp_smd_record_item, wcp_smd_depth + 1])
                        if wcp_smd_nodes + length(wcp_smd_work) > wcp_max_raw_nodes then
                            give back yes
                        end
                    end
                end
                if contains(wcp_smd_item_keys, "value") then
                    if contains(wcp_smd_item_keys, "key") then
                        set wcp_smd_key_alias to collections.field(wcp_smd_item, "key")
                        if is_text(wcp_smd_key_alias) and _attribute_key(wcp_smd_key_alias) is "domain" then
                            give back yes
                        end
                    end
                    if contains(wcp_smd_item_keys, "name") then
                        set wcp_smd_name_alias to collections.field(wcp_smd_item, "name")
                        if is_text(wcp_smd_name_alias) and _attribute_key(wcp_smd_name_alias) is "domain" then
                            give back yes
                        end
                    end
                end
            else if is_text(wcp_smd_item) then
                set wcp_smd_bytes to wcp_smd_bytes + _byte_length(wcp_smd_item)
                if wcp_smd_bytes > wcp_max_total_input_bytes then
                    give back yes
                end
                if _split_segment_count_exceeds_budget(wcp_smd_item, ";") then
                    give back yes
                end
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
            else if is_list(wcp_smd_item) then
                if wcp_smd_depth >= 16 then
                    give back yes
                end
                for each wcp_smd_child in wcp_smd_item
                    if is_record(wcp_smd_child) or is_list(wcp_smd_child) or is_text(wcp_smd_child) then
                        set wcp_smd_work to collections.push_right(wcp_smd_work, [wcp_smd_child, wcp_smd_depth + 1])
                        if wcp_smd_nodes + length(wcp_smd_work) > wcp_max_raw_nodes then
                            give back yes
                        end
                    end
                end
            end
        end
        give back no
    end
    // Validate and rebuild a structured cookie record instead of returning or
    // appending the caller's object by reference.
    to _parse_set_cookie_record_input(record, budget)
        set wcp_rec_budget to budget
        if not is_record(record) then
            give back [_parse_set_cookie_text(record), wcp_rec_budget]
        end
        // Common structured shape ({name, value} only): validate in one pass
        // with minimal temporary allocation so large parsed lists stay linear
        // under a tracing collector.
        set wcp_fast_keys to keys(record)
        set wcp_rec_attrs_lookup to _attributes_container_lookup(record, wcp_fast_keys, wcp_rec_budget)
        set wcp_rec_budget to wcp_rec_attrs_lookup[3]
        if wcp_rec_attrs_lookup[2] then
            give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
        end
        if length(wcp_fast_keys) is 2 and contains(wcp_fast_keys, "name") and contains(wcp_fast_keys, "value") then
            set wcp_fast_raw_name to collections.field(record, "name")
            set wcp_fast_raw_value to collections.field(record, "value")
            if is_text(wcp_fast_raw_name) and is_text(wcp_fast_raw_value) then
              if length(wcp_fast_raw_name) <= wcp_max_name_length and _byte_length(wcp_fast_raw_name) <= wcp_max_name_length and not _has_control_byte(wcp_fast_raw_name) and not _has_unicode_line_separator(wcp_fast_raw_name) and not _has_trim_removed_line_break(wcp_fast_raw_name) then
                set wcp_fast_name to trim(wcp_fast_raw_name)
                if wcp_fast_name is not "" and not starts_with(wcp_fast_name, "$") and not starts_with(wcp_fast_name, "__Host-") and not starts_with(wcp_fast_name, "__Secure-") then
                    set wcp_fast_name_ok to yes
                    if _byte_length(wcp_fast_name) > wcp_max_name_length then
                        set wcp_fast_name_ok to no
                    else
                        set wcp_fast_name_bytes to bytes.from_text(wcp_fast_name)
                        for each wcp_fast_nb in wcp_fast_name_bytes
                            if not _is_token_byte(wcp_fast_nb) then
                                set wcp_fast_name_ok to no
                            end
                        end
                    end
                    if wcp_fast_name_ok then
                        set wcp_fast_value_ok to yes
                        if length(wcp_fast_raw_value) > wcp_max_value_length then
                            set wcp_fast_value_ok to no
                        else if _byte_length(wcp_fast_raw_value) > wcp_max_value_length then
                            set wcp_fast_value_ok to no
                        else if _has_control_byte(wcp_fast_raw_value) or _has_unicode_line_separator(wcp_fast_raw_value) or _has_trim_removed_line_break(wcp_fast_raw_value) then
                            set wcp_fast_value_ok to no
                        else
                            set wcp_fast_value to trim(wcp_fast_raw_value)
                            if not _is_structured_cookie_value(wcp_fast_value) then
                                set wcp_fast_value_ok to no
                            end
                        end
                        if wcp_fast_value_ok then
                            give back [collections.namedtuple(wcp_cookie_record_names, [wcp_fast_name, wcp_fast_value, nothing, nothing, nothing, nothing, nothing, no, no, no, nothing, wcp_empty_record]), wcp_rec_budget]
                        end
                    end
                end
              end
            end
        end
        if contains(wcp_fast_keys, "name") or contains(wcp_fast_keys, "key") or contains(wcp_fast_keys, "value") then
            if _has_conflicting_alias_with_keys(record, wcp_fast_keys, ["name", "key"]) then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            if not contains(wcp_fast_keys, "value") then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            set wcp_rec_cookie_raw_name to _first_option_with_keys(record, wcp_fast_keys, ["name", "key"], "")
            set wcp_rec_cookie_raw_value to collections.field(record, "value")
            if wcp_rec_cookie_raw_value is nothing then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            if is_record(wcp_rec_cookie_raw_name) or is_list(wcp_rec_cookie_raw_name) or is_record(wcp_rec_cookie_raw_value) or is_list(wcp_rec_cookie_raw_value) then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            if not _is_safe_text_number(wcp_rec_cookie_raw_name) or not _is_safe_text_number(wcp_rec_cookie_raw_value) then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            set wcp_rec_cookie_raw_name_text to _as_text(wcp_rec_cookie_raw_name, "")
            set wcp_rec_cookie_raw_value_text to _as_text(wcp_rec_cookie_raw_value, "")
            if length(wcp_rec_cookie_raw_name_text) > wcp_max_name_length or _byte_length(wcp_rec_cookie_raw_name_text) > wcp_max_name_length then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            if length(wcp_rec_cookie_raw_value_text) > wcp_max_value_length or _byte_length(wcp_rec_cookie_raw_value_text) > wcp_max_value_length then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            set wcp_rec_cookie_name to trim(wcp_rec_cookie_raw_name_text)
            set wcp_rec_cookie_value to trim(wcp_rec_cookie_raw_value_text)
            if _has_control_byte(wcp_rec_cookie_raw_name_text) or _has_unicode_line_separator(wcp_rec_cookie_raw_name_text) or _has_trim_removed_line_break(wcp_rec_cookie_raw_name_text) then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            if _has_control_byte(wcp_rec_cookie_raw_value_text) or _has_unicode_line_separator(wcp_rec_cookie_raw_value_text) or _has_trim_removed_line_break(wcp_rec_cookie_raw_value_text) then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            if not _is_valid_cookie_name(wcp_rec_cookie_name) or not _is_structured_cookie_value(wcp_rec_cookie_value) then
                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
            end
            if starts_with(wcp_rec_cookie_name, "__Host-") then
                set wcp_rec_host_scanned to 0
                set wcp_rec_host_bytes to 0
                for each wcp_rec_host_key in wcp_fast_keys
                    if wcp_rec_host_scanned >= wcp_max_scan_attempts or wcp_rec_host_bytes > wcp_max_total_input_bytes then
                        give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                    end
                    set wcp_rec_host_key_text to _as_text(wcp_rec_host_key, "")
                    set wcp_rec_host_scanned to wcp_rec_host_scanned + 1
                    set wcp_rec_host_raw_value to collections.field(record, wcp_rec_host_key)
                    set wcp_rec_host_raw_result to _raw_input_bytes(wcp_rec_host_raw_value, wcp_rec_budget)
                    set wcp_rec_budget to wcp_rec_host_raw_result[1]
                    set wcp_rec_host_bytes to wcp_rec_host_bytes + _byte_length(wcp_rec_host_key_text) + wcp_rec_host_raw_result[0]
                    if wcp_rec_host_bytes > wcp_max_total_input_bytes then
                        give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                    end
                    if not _is_reserved_record_key(wcp_rec_host_key_text) then
                        if _attribute_key(wcp_rec_host_key_text) is "domain" then
                            give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                        end
                    end
                end
            end
            set wcp_rec_cookie_map to collections.defaultdict(nothing)
            set wcp_rec_cookie_sources to collections.defaultdict(nothing)
            set wcp_rec_cookie_count to 0
            set wcp_rec_cookie_scanned to 0
            set wcp_rec_cookie_bytes to 0
            for each wcp_rec_cookie_key in wcp_fast_keys
                if wcp_rec_cookie_scanned >= wcp_max_scan_attempts or wcp_rec_cookie_bytes > wcp_max_total_input_bytes then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
                set wcp_rec_cookie_key_text to _as_text(wcp_rec_cookie_key, "")
                set wcp_rec_cookie_scanned to wcp_rec_cookie_scanned + 1
                set wcp_rec_cookie_raw_value to collections.field(record, wcp_rec_cookie_key)
                set wcp_rec_cookie_raw_result to _raw_input_bytes(wcp_rec_cookie_raw_value, wcp_rec_budget)
                set wcp_rec_budget to wcp_rec_cookie_raw_result[1]
                set wcp_rec_cookie_bytes to wcp_rec_cookie_bytes + _byte_length(wcp_rec_cookie_key_text) + wcp_rec_cookie_raw_result[0]
                if wcp_rec_cookie_bytes > wcp_max_total_input_bytes then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
                if _is_safe_text_number(wcp_rec_cookie_key) and not _is_reserved_record_key(wcp_rec_cookie_key_text) then
                    set wcp_rec_cookie_attr_key to _attribute_key(wcp_rec_cookie_key_text)
                    if wcp_rec_cookie_attr_key is not "" and _is_valid_attribute_name(wcp_rec_cookie_key_text) then
                        set wcp_rec_cookie_attr_value to _structured_attribute_value(wcp_rec_cookie_attr_key, wcp_rec_cookie_raw_value, yes)
                        if wcp_rec_cookie_attr_value is not nothing then
                            if wcp_rec_cookie_count >= wcp_max_attribute_count then
                                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                            end
                            set wcp_rec_cookie_put to _put_attribute_pair(wcp_rec_cookie_map, wcp_rec_cookie_sources, wcp_rec_cookie_key_text, wcp_rec_cookie_attr_key, wcp_rec_cookie_attr_value)
                            set wcp_rec_cookie_map to wcp_rec_cookie_put[0]
                            set wcp_rec_cookie_sources to wcp_rec_cookie_put[1]
                            set wcp_rec_cookie_count to wcp_rec_cookie_count + 1
                        end
                    end
                end
            end
            if wcp_rec_attrs_lookup[0] then
                set wcp_rec_cookie_nested to wcp_rec_attrs_lookup[1]
                set wcp_rec_cookie_nested_raw_result to _raw_input_bytes(wcp_rec_cookie_nested, wcp_rec_budget)
                set wcp_rec_budget to wcp_rec_cookie_nested_raw_result[1]
                if wcp_rec_cookie_nested_raw_result[0] + wcp_rec_cookie_bytes > wcp_max_total_input_bytes then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
                set wcp_rec_cookie_nested_result to _nested_attribute_entries(wcp_rec_cookie_nested, wcp_rec_budget)
                set wcp_rec_budget to wcp_rec_cookie_nested_result[1]
                set wcp_rec_cookie_nested_entries to wcp_rec_cookie_nested_result[0]
                if _entries_have_attribute_overflow(wcp_rec_cookie_nested_entries) then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
                for each wcp_rec_cookie_nested_entry in wcp_rec_cookie_nested_entries
                    if wcp_rec_cookie_count >= wcp_max_attribute_count then
                        give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                    end
                    set wcp_rec_cookie_put to _put_attribute_pair(wcp_rec_cookie_map, wcp_rec_cookie_sources, wcp_rec_cookie_nested_entry.key, wcp_rec_cookie_nested_entry.key, wcp_rec_cookie_nested_entry.value)
                    set wcp_rec_cookie_map to wcp_rec_cookie_put[0]
                    set wcp_rec_cookie_sources to wcp_rec_cookie_put[1]
                    set wcp_rec_cookie_count to wcp_rec_cookie_count + 1
                end
            end
            if starts_with(wcp_rec_cookie_name, "__Host-") and wcp_rec_attrs_lookup[0] then
                if _structured_mentions_domain(wcp_rec_attrs_lookup[1]) then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
            end
            give back [_parse_set_cookie_record(wcp_rec_cookie_name, wcp_rec_cookie_value, _entry_map_entries(wcp_rec_cookie_map)), wcp_rec_budget]
        end
        if wcp_rec_attrs_lookup[0] then
            set wcp_rec_nested_attrs to wcp_rec_attrs_lookup[1]
            set wcp_rec_attrs_map to collections.defaultdict(nothing)
            set wcp_rec_attrs_sources to collections.defaultdict(nothing)
            set wcp_rec_attrs_count to 0
            set wcp_rec_attrs_scanned to 0
            set wcp_rec_attrs_bytes to 0
            for each wcp_rec_attrs_key in wcp_fast_keys
                if wcp_rec_attrs_scanned >= wcp_max_scan_attempts or wcp_rec_attrs_bytes > wcp_max_total_input_bytes then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
                set wcp_rec_attrs_key_text to _as_text(wcp_rec_attrs_key, "")
                set wcp_rec_attrs_scanned to wcp_rec_attrs_scanned + 1
                set wcp_rec_attrs_raw_value to collections.field(record, wcp_rec_attrs_key)
                set wcp_rec_attrs_raw_result to _raw_input_bytes(wcp_rec_attrs_raw_value, wcp_rec_budget)
                set wcp_rec_budget to wcp_rec_attrs_raw_result[1]
                set wcp_rec_attrs_bytes to wcp_rec_attrs_bytes + _byte_length(wcp_rec_attrs_key_text) + wcp_rec_attrs_raw_result[0]
                if wcp_rec_attrs_bytes > wcp_max_total_input_bytes then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
                if _is_safe_text_number(wcp_rec_attrs_key) and not _is_reserved_record_key(wcp_rec_attrs_key_text) then
                    set wcp_rec_attrs_norm_key to _attribute_key(wcp_rec_attrs_key_text)
                    if wcp_rec_attrs_norm_key is not "" and _is_valid_attribute_name(wcp_rec_attrs_key_text) then
                        set wcp_rec_attrs_value to _structured_attribute_value(wcp_rec_attrs_norm_key, wcp_rec_attrs_raw_value, yes)
                        if wcp_rec_attrs_value is not nothing then
                            if wcp_rec_attrs_count >= wcp_max_attribute_count then
                                give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                            end
                            set wcp_rec_attrs_put to _put_attribute_pair(wcp_rec_attrs_map, wcp_rec_attrs_sources, wcp_rec_attrs_key_text, wcp_rec_attrs_norm_key, wcp_rec_attrs_value)
                            set wcp_rec_attrs_map to wcp_rec_attrs_put[0]
                            set wcp_rec_attrs_sources to wcp_rec_attrs_put[1]
                            set wcp_rec_attrs_count to wcp_rec_attrs_count + 1
                        end
                    end
                end
            end
            if is_record(wcp_rec_nested_attrs) or is_list(wcp_rec_nested_attrs) or is_text(wcp_rec_nested_attrs) then
                set wcp_rec_nested_attr_result to _nested_attribute_entries(wcp_rec_nested_attrs, wcp_rec_budget)
                set wcp_rec_budget to wcp_rec_nested_attr_result[1]
                set wcp_rec_nested_attr_entries to wcp_rec_nested_attr_result[0]
                if _entries_have_attribute_overflow(wcp_rec_nested_attr_entries) then
                    give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                end
                for each wcp_rec_nested_entry in wcp_rec_nested_attr_entries
                    if wcp_rec_attrs_count >= wcp_max_attribute_count then
                        give back [_parse_set_cookie_record("", "", []), wcp_rec_budget]
                    end
                    set wcp_rec_attrs_put to _put_attribute_pair(wcp_rec_attrs_map, wcp_rec_attrs_sources, wcp_rec_nested_entry.key, wcp_rec_nested_entry.key, wcp_rec_nested_entry.value)
                    set wcp_rec_attrs_map to wcp_rec_attrs_put[0]
                    set wcp_rec_attrs_sources to wcp_rec_attrs_put[1]
                    set wcp_rec_attrs_count to wcp_rec_attrs_count + 1
                end
            end
            give back [_parse_set_cookie_record("", "", _entry_map_entries(wcp_rec_attrs_map)), wcp_rec_budget]
        end
        set wcp_tlae_result to _top_level_attribute_entries(record, wcp_fast_keys, yes, wcp_rec_budget)
        set wcp_rec_budget to wcp_tlae_result[1]
        give back [_parse_set_cookie_record("", "", wcp_tlae_result[0]), wcp_rec_budget]
    end
    // Attribute-only structured records are still cookie-record shaped, so
    // reserved pseudo-fields (name/key/value/raw/attributes) must never leak
    // back out as extension attributes when the record has no explicit
    // attributes container.
    to _top_level_attribute_entries(source, source_keys, canonical, budget)
        set wcp_tlae_map to collections.defaultdict(nothing)
        set wcp_tlae_sources to collections.defaultdict(nothing)
        set wcp_tlae_count to 0
        set wcp_tlae_scanned to 0
        set wcp_tlae_bytes to 0
        set wcp_tlae_budget to budget
        for each wcp_tlae_key in source_keys
            if wcp_tlae_scanned >= wcp_max_scan_attempts or wcp_tlae_bytes > wcp_max_total_input_bytes then
                give back [[], wcp_tlae_budget]
            end
            set wcp_tlae_key_text to _as_text(wcp_tlae_key, "")
            set wcp_tlae_scanned to wcp_tlae_scanned + 1
            set wcp_tlae_raw_value to collections.field(source, wcp_tlae_key)
            set wcp_tlae_raw_result to _raw_input_bytes(wcp_tlae_raw_value, wcp_tlae_budget)
            set wcp_tlae_budget to wcp_tlae_raw_result[1]
            set wcp_tlae_bytes to wcp_tlae_bytes + _byte_length(wcp_tlae_key_text) + wcp_tlae_raw_result[0]
            if wcp_tlae_bytes > wcp_max_total_input_bytes then
                give back [[], wcp_tlae_budget]
            end
            if _is_safe_text_number(wcp_tlae_key) and not _is_reserved_record_key(wcp_tlae_key_text) then
                set wcp_tlae_norm_key to _attribute_key(wcp_tlae_key_text)
                if wcp_tlae_norm_key is not "" and _is_valid_attribute_name(wcp_tlae_key_text) then
                    set wcp_tlae_value to _structured_attribute_value(wcp_tlae_norm_key, wcp_tlae_raw_value, canonical)
                    if wcp_tlae_value is not nothing then
                        if wcp_tlae_count >= wcp_max_attribute_count then
                            give back [_attribute_overflow_entries(), wcp_tlae_budget]
                        end
                        set wcp_tlae_put to _put_attribute_pair(wcp_tlae_map, wcp_tlae_sources, wcp_tlae_key_text, wcp_tlae_norm_key, wcp_tlae_value)
                        set wcp_tlae_map to wcp_tlae_put[0]
                        set wcp_tlae_sources to wcp_tlae_put[1]
                        set wcp_tlae_count to wcp_tlae_count + 1
                    end
                end
            end
        end
        give back [_entry_map_entries(wcp_tlae_map), wcp_tlae_budget]
    end
    // Parse one Set-Cookie value, or a list of them, into cookie records.
    to _parse_set_cookie_entry(header, budget)
        if is_record(header) then
            give back _parse_set_cookie_record_input(header, budget)
        end
        if is_list(header) then
            set wcp_set_list_result to []
            set wcp_set_list_count to 0
            set wcp_set_list_bytes to 0
            set wcp_set_list_junk to 0
            set wcp_set_list_budget to budget
            for each wcp_set_list_item in header
                if wcp_set_list_count >= wcp_max_cookie_count then
                    // Cookie-count overflow fails closed instead of returning
                    // a silently truncated Set-Cookie list.
                    give back [[], wcp_set_list_budget]
                end
                set wcp_set_list_raw_result to _raw_input_bytes(wcp_set_list_item, wcp_set_list_budget)
                set wcp_set_list_budget to wcp_set_list_raw_result[1]
                set wcp_set_list_bytes to wcp_set_list_bytes + wcp_set_list_raw_result[0] + 2
                if wcp_set_list_bytes > wcp_max_total_input_bytes then
                    give back [[], wcp_set_list_budget]
                end
                if is_record(wcp_set_list_item) then
                    // The outer _raw_input_bytes walk already charged every
                    // node of this record against the shared per-call budget;
                    // suppress nested re-charging so each record counts once.
                    set wcp_set_list_suppressed to {nodes: wcp_set_list_budget.nodes, suppress: yes}
                    set wcp_set_list_entry_result to _parse_set_cookie_record_input(wcp_set_list_item, wcp_set_list_suppressed)
                    set wcp_set_list_entry to wcp_set_list_entry_result[0]
                    set wcp_set_list_budget to {nodes: wcp_set_list_entry_result[1].nodes, suppress: wcp_set_list_budget.suppress}
                else
                    if is_text(wcp_set_list_item) then
                        if _has_line_break_byte(wcp_set_list_item) then
                            give back [[], wcp_set_list_budget]
                        end
                        if text.index_of(wcp_set_list_item, ":") is not nothing then
                            if _header_label_is_malformed(wcp_set_list_item) then
                                give back [[], wcp_set_list_budget]
                            end
                        end
                        if length(wcp_set_list_item) >= wcp_max_scan_attempts then
                            if _split_segment_count_exceeds_budget(_header_value(wcp_set_list_item), ";") then
                                give back [[], wcp_set_list_budget]
                            end
                        end
                    end
                    set wcp_set_list_entry to _parse_set_cookie_text(wcp_set_list_item)
                end
                if wcp_set_list_entry.name is "" then
                    set wcp_set_list_junk to wcp_set_list_junk + 1
                    if wcp_set_list_junk >= wcp_max_scan_attempts then
                        give back [[], wcp_set_list_budget]
                    end
                else
                    // append mutates the result list in place; copy-on-push
                    // here would turn the 32,768-cookie cap into quadratic
                    // allocation and CPU work.
                    append("wcp_set_list_result", wcp_set_list_entry)
                end
                set wcp_set_list_count to wcp_set_list_count + 1
            end
            give back [wcp_set_list_result, wcp_set_list_budget]
        end
        give back [_parse_set_cookie_text(header), budget]
    end
    to parse_set_cookie(header)
        set wcp_psc_result to _parse_set_cookie_entry(header, {nodes: 0, suppress: no})
        give back wcp_psc_result[0]
    end
    // Return only the attributes of a Set-Cookie value, or of an attribute list.
    // Labeled Set-Cookie text strips the leading cookie pair and keeps unknown
    // extension attributes. Unlabeled text is treated as an attribute-only
    // string, but unknown name/value pairs are dropped so an unlabeled cookie
    // header cannot inject attacker-controlled fields into the attribute record.
    to _cookie_attributes_entry(source, budget)
        set wcp_attrs_budget to budget
        if source is nothing then
            give back [collections.namedtuple([], []), wcp_attrs_budget]
        end
        if is_text(source) then
            if length(source) > wcp_max_header_length then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            if _byte_length(source) > wcp_max_header_length then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            set wcp_attrs_text_label to _header_label(source)
            if wcp_attrs_text_label is "cookie" or _has_line_break_byte(source) or _header_label_is_malformed(source) then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            if _split_segment_count_exceeds_budget(_header_value(source), ";") then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            set wcp_attrs_split to _split_quoted_result(_header_value(source), ";")
            if wcp_attrs_split.malformed then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            set wcp_attrs_segments to wcp_attrs_split.segments
            if _segments_have_edge_line_break(wcp_attrs_segments) then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            if wcp_attrs_text_label is "set-cookie" then
                set wcp_attrs_start to 1
                if length(wcp_attrs_segments) > 0 and _is_attribute_segment(wcp_attrs_segments[0]) then
                    set wcp_attrs_start to 0
                end
                give back [_attributes_public_record(_attribute_entries_from_segments(wcp_attrs_segments, wcp_attrs_start)), wcp_attrs_budget]
            end
            if _has_unlabeled_pair_segment(wcp_attrs_segments) then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            set wcp_attrs_entries to _attribute_entries_from_segments(wcp_attrs_segments, 0)
            give back [_attributes_public_record(wcp_attrs_entries), wcp_attrs_budget]
        end
        if is_list(source) then
            set wcp_attrs_list_result to _attribute_entries_from_list(source, no, wcp_attrs_budget)
            set wcp_attrs_budget to wcp_attrs_list_result[1]
            give back [_attributes_public_record(wcp_attrs_list_result[0]), wcp_attrs_budget]
        end
        if is_record(source) then
            set wcp_attrs_source_keys to keys(source)
            set wcp_attrs_nested_lookup to _attributes_container_lookup(source, wcp_attrs_source_keys, wcp_attrs_budget)
            set wcp_attrs_budget to wcp_attrs_nested_lookup[3]
            if wcp_attrs_nested_lookup[2] then
                give back [collections.namedtuple([], []), wcp_attrs_budget]
            end
            set wcp_attrs_map to collections.defaultdict(nothing)
            set wcp_attrs_sources to collections.defaultdict(nothing)
            set wcp_attrs_count to 0
            set wcp_attrs_scanned to 0
            set wcp_attrs_bytes to 0
            for each wcp_attrs_key in wcp_attrs_source_keys
                if wcp_attrs_scanned >= wcp_max_scan_attempts or wcp_attrs_bytes > wcp_max_total_input_bytes then
                    give back [collections.namedtuple([], []), wcp_attrs_budget]
                end
                set wcp_attrs_raw_key to _as_text(wcp_attrs_key, "")
                set wcp_attrs_scanned to wcp_attrs_scanned + 1
                set wcp_attrs_raw_value to collections.field(source, wcp_attrs_key)
                set wcp_attrs_raw_result to _raw_input_bytes(wcp_attrs_raw_value, wcp_attrs_budget)
                set wcp_attrs_budget to wcp_attrs_raw_result[1]
                set wcp_attrs_bytes to wcp_attrs_bytes + _byte_length(wcp_attrs_raw_key) + wcp_attrs_raw_result[0]
                if wcp_attrs_bytes > wcp_max_total_input_bytes then
                    give back [collections.namedtuple([], []), wcp_attrs_budget]
                end
                if _is_safe_text_number(wcp_attrs_key) and not _is_reserved_record_key(wcp_attrs_raw_key) then
                    set wcp_attrs_norm_key to _attribute_key(wcp_attrs_raw_key)
                    if wcp_attrs_norm_key is not "" and _is_valid_attribute_name(wcp_attrs_raw_key) then
                        set wcp_attrs_value to _structured_attribute_value(wcp_attrs_norm_key, wcp_attrs_raw_value, no)
                        if wcp_attrs_value is not nothing then
                            if wcp_attrs_count >= wcp_max_attribute_count then
                                give back [collections.namedtuple([], []), wcp_attrs_budget]
                            end
                            set wcp_attrs_put to _put_attribute_pair(wcp_attrs_map, wcp_attrs_sources, wcp_attrs_raw_key, wcp_attrs_norm_key, wcp_attrs_value)
                            set wcp_attrs_map to wcp_attrs_put[0]
                            set wcp_attrs_sources to wcp_attrs_put[1]
                            set wcp_attrs_count to wcp_attrs_count + 1
                        end
                    end
                end
            end
            // Merge any nested attributes container after the top-level
            // sibling fields, matching parse_set_cookie first-wins semantics.
            if wcp_attrs_nested_lookup[0] then
                set wcp_attrs_nested to wcp_attrs_nested_lookup[1]
                set wcp_attrs_nested_result to _nested_attribute_entries_with_canonical(wcp_attrs_nested, no, wcp_attrs_budget)
                set wcp_attrs_budget to wcp_attrs_nested_result[1]
                set wcp_attrs_nested_entries to wcp_attrs_nested_result[0]
                if _entries_have_attribute_overflow(wcp_attrs_nested_entries) then
                    give back [collections.namedtuple([], []), wcp_attrs_budget]
                end
                for each wcp_attrs_nested_entry in wcp_attrs_nested_entries
                    if wcp_attrs_count >= wcp_max_attribute_count then
                        give back [collections.namedtuple([], []), wcp_attrs_budget]
                    end
                    set wcp_attrs_put to _put_attribute_pair(wcp_attrs_map, wcp_attrs_sources, wcp_attrs_nested_entry.key, wcp_attrs_nested_entry.key, wcp_attrs_nested_entry.value)
                    set wcp_attrs_map to wcp_attrs_put[0]
                    set wcp_attrs_sources to wcp_attrs_put[1]
                    set wcp_attrs_count to wcp_attrs_count + 1
                end
            end
            give back [_attributes_public_record(_entry_map_entries(wcp_attrs_map)), wcp_attrs_budget]
        end
        give back [collections.namedtuple([], []), wcp_attrs_budget]
    end
    to cookie_attributes(source)
        set wcp_ca_result to _cookie_attributes_entry(source, {nodes: 0, suppress: no})
        give back wcp_ca_result[0]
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
        if not _is_safe_text_number(key) then
            give back ""
        end
        if is_text(key) then
            if length(key) > wcp_max_attribute_name_length or _byte_length(key) > wcp_max_attribute_name_length then
                give back ""
            end
        end
        if not _is_safe_text_number(value) then
            give back ""
        end
        set wcp_render_key to _attribute_key(key)
        if _is_reserved_key(wcp_render_key) then
            give back ""
        end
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
        if is_text(value) then
            if length(value) > wcp_max_attribute_length then
                give back ""
            end
        end
        set wcp_render_value_text to _as_text(value, "")
        if wcp_render_key is "path" or wcp_render_key is "domain" or wcp_render_key is "expires" then
            if _has_trim_removed_line_break(wcp_render_value_text) or _has_forbidden_text_byte(wcp_render_value_text) then
                give back ""
            end
            set wcp_render_value_text to trim(wcp_render_value_text)
        end
        if length(wcp_render_value_text) > wcp_max_attribute_length then
            give back ""
        end
        if _byte_length(wcp_render_value_text) > wcp_max_attribute_length then
            give back ""
        end
        if wcp_render_key is "max_age" then
            set wcp_render_text to _max_age_text(value)
        else if wcp_render_key is "expires" then
            set wcp_render_text to _encode_expires(wcp_render_value_text)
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
    // Dropping a valid known attribute because the output byte cap is full is
    // recorded as overflow so serialize_cookie can fail closed instead of
    // silently weakening the header. Unknown extension attributes may still
    // be truncated by the cap without failing an otherwise valid cookie.
    to _append_output_attribute(state, key, rendered, emitted)
        if rendered is "" then
            give back [state, emitted]
        end
        set wcp_output_cost to _byte_length(rendered) + 2
        if state.bytes + wcp_output_cost > wcp_max_header_length then
            set wcp_output_overflow to state.overflow
            if _is_known_attribute(key) then
                set wcp_output_overflow to yes
            end
            give back [{chunks: state.chunks, bytes: state.bytes, attrs: state.attrs, overflow: wcp_output_overflow}, emitted]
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
        set wcp_output_state to {chunks: push(state.chunks, rendered), bytes: state.bytes + wcp_output_cost, attrs: push(state.attrs, [key, wcp_output_value]), overflow: state.overflow}
        give back [wcp_output_state, push(emitted, key)]
    end
    to _append_rendered_attribute(state, key, rendered, emitted)
        if rendered is "" then
            give back [state, emitted]
        end
        set wcp_rendered_before_state to state
        set wcp_rendered_before_emitted to emitted
        set wcp_rendered_state to state
        set wcp_rendered_emitted to emitted
        // RFC 6265bis: Partitioned implies Secure. Add the companion before
        // Partitioned so the header stays canonical; fail closed and roll back
        // both if the byte cap cannot fit Secure.
        if key is "partitioned" and not _has_name(wcp_rendered_emitted, "secure") then
            set wcp_rendered_secure_first to _append_output_attribute(wcp_rendered_state, "secure", "Secure", wcp_rendered_emitted)
            if not _has_name(wcp_rendered_secure_first[1], "secure") then
                give back [_output_state_overflow(wcp_rendered_before_state), wcp_rendered_before_emitted]
            end
            set wcp_rendered_state to wcp_rendered_secure_first[0]
            set wcp_rendered_emitted to wcp_rendered_secure_first[1]
        end
        set wcp_rendered_applied to _append_output_attribute(wcp_rendered_state, key, rendered, wcp_rendered_emitted)
        set wcp_rendered_state to wcp_rendered_applied[0]
        set wcp_rendered_emitted to wcp_rendered_applied[1]
        if key is "partitioned" and not _has_name(wcp_rendered_emitted, "partitioned") then
            give back [_output_state_overflow(wcp_rendered_before_state), wcp_rendered_before_emitted]
        end
        if key is "same_site" and rendered is "SameSite=None" and _has_name(wcp_rendered_emitted, key) and not _has_name(wcp_rendered_emitted, "secure") then
            set wcp_rendered_secure to _append_output_attribute(wcp_rendered_state, "secure", "Secure", wcp_rendered_emitted)
            set wcp_rendered_state to wcp_rendered_secure[0]
            set wcp_rendered_emitted to wcp_rendered_secure[1]
            // If the byte cap prevented the mandatory Secure companion, roll
            // back the dependent attribute and preserve fail-closed overflow.
            if not _has_name(wcp_rendered_emitted, "secure") then
                give back [_output_state_overflow(wcp_rendered_before_state), wcp_rendered_before_emitted]
            end
        end
        give back [wcp_rendered_state, wcp_rendered_emitted]
    end
    // Append one textual extra attribute. Bare tokens keep their previous
    // spelling; name=value text is routed through the normal renderer so known
    // attributes are validated, canonicalised, and cannot duplicate an option.
    to _append_extra_text(state, raw, emitted)
        if length(raw) > wcp_max_attribute_length then
            give back [state, emitted]
        end
        if _byte_length(raw) > wcp_max_attribute_length then
            give back [state, emitted]
        end
        if _has_trim_removed_line_break(raw) then
            give back [state, emitted]
        end
        set wcp_extra_raw_equals to text.index_of(raw, "=")
        set wcp_extra_raw_name to raw
        if wcp_extra_raw_equals is not nothing then
            set wcp_extra_raw_name to text.slice(raw, 0, wcp_extra_raw_equals)
            set wcp_extra_raw_value to text.slice(raw, wcp_extra_raw_equals + 1, length(raw) - wcp_extra_raw_equals - 1)
            if _has_trim_removed_line_break(wcp_extra_raw_value) then
                give back [state, emitted]
            end
        end
        if _has_forbidden_text_byte(wcp_extra_raw_name) or _has_trim_removed_line_break(wcp_extra_raw_name) then
            give back [state, emitted]
        end
        set wcp_extra_text to trim(raw)
        if wcp_extra_text is "" then
            give back [state, emitted]
        end
        set wcp_extra_equals to text.index_of(wcp_extra_text, "=")
        if wcp_extra_equals is nothing then
            set wcp_extra_key to _attribute_key(wcp_extra_text)
            if wcp_extra_key is "" or _is_reserved_key(wcp_extra_key) or _byte_length(wcp_extra_text) > wcp_max_attribute_name_length or _has_name(emitted, wcp_extra_key) then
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
        if wcp_extra_key is "" or _is_reserved_key(wcp_extra_key) or _has_name(emitted, wcp_extra_key) then
            give back [state, emitted]
        end
        set wcp_extra_rendered to _render_attribute(wcp_extra_name, wcp_extra_value)
        give back _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
    end
    // A structured extra record without a value is a flag when the key is a
    // known flag (or an unknown extension), but must not invent a value for a
    // value-required attribute such as Path or SameSite.
    to _extra_record_value(item, item_keys, key)
        if contains(item_keys, "value") then
            give back collections.field(item, "value")
        end
        if _is_known_attribute(key) and not _is_flag_attribute(key) then
            give back nothing
        end
        give back yes
    end
    to _output_state_overflow(state)
        give back {chunks: state.chunks, bytes: state.bytes, attrs: state.attrs, overflow: yes}
    end
    // Extra attribute names share the same trimming and alias canonicalisation
    // as wire attributes. Trim before the name-length cap so a known attribute
    // padded past the raw-name limit still fails closed instead of vanishing.
    to _extra_attribute_key(raw_name)
        if not is_text(raw_name) then
            give back ""
        end
        set wcp_eak_trimmed to trim(raw_name)
        if wcp_eak_trimmed is "" then
            give back ""
        end
        if length(wcp_eak_trimmed) > wcp_max_attribute_name_length or _byte_length(wcp_eak_trimmed) > wcp_max_attribute_name_length then
            give back ""
        end
        give back _attribute_key(wcp_eak_trimmed)
    end
    to _extra_known_attribute_key(raw_name)
        set wcp_ekak_key to _extra_attribute_key(raw_name)
        if wcp_ekak_key is not "" and _is_known_attribute(wcp_ekak_key) then
            give back wcp_ekak_key
        end
        give back ""
    end
    to _extra_text_mentions_known(raw)
        if not is_text(raw) then
            give back no
        end
        set wcp_etmk_trimmed to trim(raw)
        if wcp_etmk_trimmed is "" then
            give back no
        end
        set wcp_etmk_name to wcp_etmk_trimmed
        set wcp_etmk_equals to text.index_of(wcp_etmk_trimmed, "=")
        if wcp_etmk_equals is not nothing then
            set wcp_etmk_name to trim(text.slice(wcp_etmk_trimmed, 0, wcp_etmk_equals))
        end
        if _extra_known_attribute_key(wcp_etmk_name) is not "" then
            give back yes
        end
        give back no
    end
    // A record whose name/key aliases disagree may still explicitly name a
    // known attribute in either alias. Such an ambiguous request must fail
    // closed instead of being silently discarded as an unrenderable extra.
    to _extra_conflicting_aliases_mention_known(item, item_keys)
        if not _has_conflicting_alias_with_keys(item, item_keys, ["name", "key"]) then
            give back no
        end
        for each wcp_ecamk_alias in ["name", "key"]
            if contains(item_keys, wcp_ecamk_alias) then
                set wcp_ecamk_value to collections.field(item, wcp_ecamk_alias)
                if wcp_ecamk_value is not nothing then
                    if _extra_known_attribute_key(_as_text(wcp_ecamk_value, "")) is not "" then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to _extra_item_mentions_known(item)
        if is_text(item) then
            give back _extra_text_mentions_known(item)
        end
        if is_record(item) then
            set wcp_eimk_keys to keys(item)
            if _has_conflicting_alias_with_keys(item, wcp_eimk_keys, ["name", "key"]) then
                give back _extra_conflicting_aliases_mention_known(item, wcp_eimk_keys)
            end
            set wcp_eimk_raw_name to _as_text(_first_option_with_keys(item, wcp_eimk_keys, ["name", "key"], nothing), "")
            if _extra_known_attribute_key(wcp_eimk_raw_name) is not "" then
                give back yes
            end
            give back no
        end
        if is_list(item) then
            if length(item) >= 2 then
                set wcp_eimk_raw_name to _as_text(item[0], "")
                if _extra_known_attribute_key(wcp_eimk_raw_name) is not "" then
                    give back yes
                end
            end
        end
        give back no
    end
    to _extra_contains_known_attribute(extra, budget)
        set wcp_ecka_nodes to 0
        set wcp_ecka_budget to budget
        set wcp_ecka_bytes to 0
        set wcp_ecka_text_bytes to 0
        set wcp_ecka_work to collections.deque([extra])
        while length(wcp_ecka_work) > 0
            set wcp_ecka_popped to collections.pop_right(wcp_ecka_work)
            set wcp_ecka_work to wcp_ecka_popped.deque
            set wcp_ecka_item to wcp_ecka_popped.value
            set wcp_ecka_nodes to wcp_ecka_nodes + 1
            set wcp_ecka_budget to {nodes: wcp_ecka_budget.nodes + 1, suppress: wcp_ecka_budget.suppress}
            if wcp_ecka_nodes > wcp_max_raw_nodes or wcp_ecka_budget.nodes > wcp_max_raw_nodes then
                give back [yes, wcp_ecka_budget]
            end
            if is_text(wcp_ecka_item) then
                // Textual extra values are dropped once the append byte
                // budget overflows, so allow a small bounded allowance before
                // failing closed; record name/key fields below use the strict
                // shared input byte cap.
                set wcp_ecka_text_bytes to wcp_ecka_text_bytes + _byte_length(wcp_ecka_item)
                if wcp_ecka_text_bytes > wcp_max_total_input_bytes * 2 then
                    give back [yes, wcp_ecka_budget]
                end
                if _extra_text_mentions_known(wcp_ecka_item) then
                    give back [yes, wcp_ecka_budget]
                end
            else if is_record(wcp_ecka_item) then
                set wcp_ecka_item_keys to keys(wcp_ecka_item)
                for each wcp_ecka_key in wcp_ecka_item_keys
                    set wcp_ecka_key_text to _as_text(wcp_ecka_key, "")
                    set wcp_ecka_bytes to wcp_ecka_bytes + _byte_length(wcp_ecka_key_text)
                    if wcp_ecka_bytes > wcp_max_total_input_bytes then
                        give back [yes, wcp_ecka_budget]
                    end
                    if _extra_known_attribute_key(wcp_ecka_key_text) is not "" then
                        give back [yes, wcp_ecka_budget]
                    end
                end
                if contains(wcp_ecka_item_keys, "name") then
                    set wcp_ecka_name_text to _as_text(collections.field(wcp_ecka_item, "name"), "")
                    set wcp_ecka_bytes to wcp_ecka_bytes + _byte_length(wcp_ecka_name_text)
                    if wcp_ecka_bytes > wcp_max_total_input_bytes then
                        give back [yes, wcp_ecka_budget]
                    end
                    if _extra_known_attribute_key(wcp_ecka_name_text) is not "" then
                        give back [yes, wcp_ecka_budget]
                    end
                end
                if contains(wcp_ecka_item_keys, "key") then
                    set wcp_ecka_key_field to _as_text(collections.field(wcp_ecka_item, "key"), "")
                    set wcp_ecka_bytes to wcp_ecka_bytes + _byte_length(wcp_ecka_key_field)
                    if wcp_ecka_bytes > wcp_max_total_input_bytes then
                        give back [yes, wcp_ecka_budget]
                    end
                    if _extra_known_attribute_key(wcp_ecka_key_field) is not "" then
                        give back [yes, wcp_ecka_budget]
                    end
                end
            else if is_list(wcp_ecka_item) then
                for each wcp_ecka_child in wcp_ecka_item
                    set wcp_ecka_work to collections.push_right(wcp_ecka_work, wcp_ecka_child)
                    if wcp_ecka_nodes + length(wcp_ecka_work) > wcp_max_raw_nodes or wcp_ecka_budget.nodes + length(wcp_ecka_work) > wcp_max_raw_nodes then
                        give back [yes, wcp_ecka_budget]
                    end
                end
            end
        end
        give back [no, wcp_ecka_budget]
    end
    to _extra_overflow_result(base_state, base_emitted, extra, budget)
        set wcp_eor_result to _extra_contains_known_attribute(extra, budget)
        if wcp_eor_result[0] then
            give back [_output_state_overflow(base_state), base_emitted, wcp_eor_result[1]]
        end
        give back [base_state, base_emitted, wcp_eor_result[1]]
    end
    // True when an extra explicitly requests a recognized attribute but the
    // final header does not carry it. Invalid known attributes used to be
    // silently omitted (weakening Secure/SameSite/HttpOnly/Max-Age/etc.);
    // a later valid duplicate still satisfies the request, preserving
    // first-valid-wins semantics.
    to _extra_missing_known(extra, emitted, budget)
        // Iterative, budgeted scan shared across nested lists so a huge or
        // deeply aliased extra container cannot force unbounded work after
        // serialization. Exceeding a bound fails closed (returns yes).
        set wcp_emk_budget to budget
        set wcp_emk_work to collections.deque([extra])
        set wcp_emk_scanned to 0
        set wcp_emk_bytes to 0
        while length(wcp_emk_work) > 0
            set wcp_emk_popped to collections.pop_right(wcp_emk_work)
            set wcp_emk_work to wcp_emk_popped.deque
            set wcp_emk_item to wcp_emk_popped.value
            set wcp_emk_scanned to wcp_emk_scanned + 1
            set wcp_emk_budget to {nodes: wcp_emk_budget.nodes + 1, suppress: wcp_emk_budget.suppress}
            if wcp_emk_scanned > wcp_max_scan_attempts or wcp_emk_bytes > wcp_max_total_input_bytes or wcp_emk_budget.nodes > wcp_max_raw_nodes then
                // Unresolved extras may still contain a requested known
                // attribute hidden past the scan cap; fail closed if so.
                give back _extra_contains_known_attribute(extra, wcp_emk_budget)
            end
            if is_text(wcp_emk_item) then
                set wcp_emk_bytes to wcp_emk_bytes + _byte_length(wcp_emk_item)
                if wcp_emk_bytes > wcp_max_total_input_bytes then
                    give back _extra_contains_known_attribute(extra, wcp_emk_budget)
                end
                set wcp_emk_trimmed to trim(wcp_emk_item)
                if wcp_emk_trimmed is not "" then
                    set wcp_emk_equals to text.index_of(wcp_emk_trimmed, "=")
                    set wcp_emk_name to wcp_emk_trimmed
                    if wcp_emk_equals is not nothing then
                        set wcp_emk_name to trim(text.slice(wcp_emk_trimmed, 0, wcp_emk_equals))
                    end
                    set wcp_emk_key to _extra_known_attribute_key(wcp_emk_name)
                    if wcp_emk_key is not "" and not _is_reserved_key(wcp_emk_key) and not _has_name(emitted, wcp_emk_key) then
                        give back [yes, wcp_emk_budget]
                    end
                end
            else if is_list(wcp_emk_item) then
                for each wcp_emk_child in wcp_emk_item
                    set wcp_emk_work to collections.push_right(wcp_emk_work, wcp_emk_child)
                    if wcp_emk_scanned + length(wcp_emk_work) > wcp_max_raw_nodes or wcp_emk_budget.nodes + length(wcp_emk_work) > wcp_max_raw_nodes then
                        give back _extra_contains_known_attribute(extra, wcp_emk_budget)
                    end
                end
            else if is_record(wcp_emk_item) then
                set wcp_emk_item_keys to keys(wcp_emk_item)
                for each wcp_emk_item_key in wcp_emk_item_keys
                    set wcp_emk_bytes to wcp_emk_bytes + _byte_length(_as_text(wcp_emk_item_key, ""))
                    if wcp_emk_bytes > wcp_max_total_input_bytes then
                        give back _extra_contains_known_attribute(extra, wcp_emk_budget)
                    end
                end
                // A top-level attribute record maps attribute names to values.
                // Nested list records/pairs use name/key plus value fields.
                if is_record(extra) and wcp_emk_item is extra then
                    for each wcp_emk_raw_key in wcp_emk_item_keys
                        set wcp_emk_key_text to _as_text(wcp_emk_raw_key, "")
                        set wcp_emk_key to _extra_known_attribute_key(wcp_emk_key_text)
                        if wcp_emk_key is not "" and not _is_reserved_key(wcp_emk_key) and not _has_name(emitted, wcp_emk_key) then
                            give back [yes, wcp_emk_budget]
                        end
                    end
                else if _has_conflicting_alias_with_keys(wcp_emk_item, wcp_emk_item_keys, ["name", "key"]) then
                    if _extra_conflicting_aliases_mention_known(wcp_emk_item, wcp_emk_item_keys) then
                        give back [yes, wcp_emk_budget]
                    end
                else
                    set wcp_emk_raw_name_value to _first_option_with_keys(wcp_emk_item, wcp_emk_item_keys, ["name", "key"], nothing)
                    set wcp_emk_raw_name to _as_text(wcp_emk_raw_name_value, "")
                    set wcp_emk_bytes to wcp_emk_bytes + _byte_length(wcp_emk_raw_name)
                    if wcp_emk_bytes > wcp_max_total_input_bytes then
                        give back _extra_contains_known_attribute(extra, wcp_emk_budget)
                    end
                    set wcp_emk_key to _extra_known_attribute_key(wcp_emk_raw_name)
                    // A record that names a known attribute requested it even
                    // when its value field is absent or invalid. Missing or
                    // unrenderable value-required attributes must fail closed.
                    if wcp_emk_key is not "" and not _is_reserved_key(wcp_emk_key) and not _has_name(emitted, wcp_emk_key) then
                        give back [yes, wcp_emk_budget]
                    end
                end
            end
        end
        give back [no, wcp_emk_budget]
    end
    to _append_extra_attributes(state, extra, emitted, budget)
        set wcp_extra_initial_state to state
        set wcp_extra_budget to budget
        set wcp_extra_initial_emitted to emitted
        set wcp_extra_count to 0
        set wcp_extra_scanned to 0
        set wcp_extra_bytes to 0
        if extra is not nothing and not is_list(extra) and not is_record(extra) and not is_text(extra) then
            give back [_output_state_overflow(state), emitted, wcp_extra_budget]
        end
        if is_list(extra) then
            for each wcp_extra_item in extra
                if wcp_extra_count >= wcp_max_attribute_count then
                    give back _extra_overflow_result(state, emitted, extra, wcp_extra_budget)
                end
                if wcp_extra_scanned >= wcp_max_scan_attempts then
                    give back _extra_overflow_result(wcp_extra_initial_state, wcp_extra_initial_emitted, extra, wcp_extra_budget)
                end
                set wcp_extra_scanned to wcp_extra_scanned + 1
                set wcp_extra_raw_result to _raw_input_bytes(wcp_extra_item, wcp_extra_budget)
                set wcp_extra_budget to wcp_extra_raw_result[1]
                set wcp_extra_bytes to wcp_extra_bytes + wcp_extra_raw_result[0] + 2
                if wcp_extra_bytes > wcp_max_total_input_bytes then
                    give back _extra_overflow_result(wcp_extra_initial_state, wcp_extra_initial_emitted, extra, wcp_extra_budget)
                end
                if is_text(wcp_extra_item) and _byte_length(wcp_extra_item) > wcp_max_attribute_length then
                    // Oversized textual extras are dropped before trimming/scanning,
                    // unless they name a known attribute which must fail closed.
                    if _extra_text_mentions_known(wcp_extra_item) then
                        give back [_output_state_overflow(state), emitted, wcp_extra_budget]
                    end
                else if is_record(wcp_extra_item) then
                    set wcp_extra_item_keys to keys(wcp_extra_item)
                    if _has_conflicting_alias_with_keys(wcp_extra_item, wcp_extra_item_keys, ["name", "key"]) then
                        if _extra_conflicting_aliases_mention_known(wcp_extra_item, wcp_extra_item_keys) then
                            give back [_output_state_overflow(state), emitted, wcp_extra_budget]
                        end
                    else
                        set wcp_extra_raw_name_value to _first_option_with_keys(wcp_extra_item, wcp_extra_item_keys, ["name", "key"], nothing)
                        set wcp_extra_raw_name to _as_text(wcp_extra_raw_name_value, "")
                        set wcp_extra_key to ""
                        if not _has_forbidden_text_byte(wcp_extra_raw_name) and not _has_trim_removed_line_break(wcp_extra_raw_name) then
                            set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        end
                        if _is_safe_text_number(wcp_extra_raw_name_value) and wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, _extra_record_value(wcp_extra_item, wcp_extra_item_keys, wcp_extra_key))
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
                        set wcp_extra_key to ""
                        if not _has_forbidden_text_byte(wcp_extra_raw_name) and not _has_trim_removed_line_break(wcp_extra_raw_name) then
                            set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        end
                        if _is_safe_text_number(wcp_extra_item[0]) and wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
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
                    give back _extra_overflow_result(state, emitted, extra, wcp_extra_budget)
                end
                if wcp_extra_scanned >= wcp_max_scan_attempts or wcp_extra_bytes > wcp_max_total_input_bytes then
                    give back _extra_overflow_result(wcp_extra_initial_state, wcp_extra_initial_emitted, extra, wcp_extra_budget)
                end
                set wcp_extra_scanned to wcp_extra_scanned + 1
                set wcp_extra_raw_value to collections.field(extra, wcp_extra_key_raw)
                set wcp_extra_raw_result to _raw_input_bytes(wcp_extra_raw_value, wcp_extra_budget)
                set wcp_extra_budget to wcp_extra_raw_result[1]
                set wcp_extra_bytes to wcp_extra_bytes + _byte_length(_as_text(wcp_extra_key_raw, "")) + wcp_extra_raw_result[0]
                if wcp_extra_bytes > wcp_max_total_input_bytes then
                    give back _extra_overflow_result(wcp_extra_initial_state, wcp_extra_initial_emitted, extra, wcp_extra_budget)
                end
                set wcp_extra_key_text to _as_text(wcp_extra_key_raw, "")
                set wcp_extra_key to ""
                if not _has_forbidden_text_byte(wcp_extra_key_text) and not _has_trim_removed_line_break(wcp_extra_key_text) then
                    set wcp_extra_key to _attribute_key(wcp_extra_key_text)
                end
                if _is_safe_text_number(wcp_extra_key_raw) and wcp_extra_key is not "" and not _is_reserved_key(wcp_extra_key) and not _has_name(emitted, wcp_extra_key) then
                    set wcp_extra_rendered to _render_attribute(wcp_extra_key_text, wcp_extra_raw_value)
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
                give back _extra_overflow_result(wcp_extra_initial_state, wcp_extra_initial_emitted, extra, wcp_extra_budget)
            end
            if _byte_length(extra) <= wcp_max_attribute_length then
                set wcp_extra_applied to _append_extra_text(state, extra, emitted)
                set state to wcp_extra_applied[0]
                set emitted to wcp_extra_applied[1]
            else if _extra_text_mentions_known(extra) then
                give back [_output_state_overflow(state), emitted, wcp_extra_budget]
            end
        end
        give back [state, emitted, wcp_extra_budget]
    end
    to _option_merge_key(key)
        set wcp_omk_text to _as_text(key, "")
        set wcp_omk_norm to _attribute_key(wcp_omk_text)
        if wcp_omk_norm is "" then
            give back wcp_omk_text
        end
        if wcp_omk_norm is "unquoted" or wcp_omk_norm is "no_quote" or wcp_omk_norm is "noquotes" then
            give back "raw"
        end
        if wcp_omk_norm is "extra" or wcp_omk_norm is "extensions" then
            give back "attributes"
        end
        give back wcp_omk_norm
    end
    // Option records are case-insensitive through the same canonical key
    // mapping used for conflict detection. Probe canonical targets so mixed or
    // uppercase spellings cannot silently drop security attributes.
    // Build one canonical key -> first non-nothing value map per option record
    // so serializer lookups are O(1) after a single O(keys) canonicalisation.
    to _canonical_option_map(options, option_keys)
        set wcp_comap to collections.defaultdict(nothing)
        if not is_record(options) then
            give back wcp_comap
        end
        for each wcp_comap_key in option_keys
            set wcp_comap_value to collections.field(options, wcp_comap_key)
            if wcp_comap_value is not nothing then
                set wcp_comap_canon to _option_merge_key(wcp_comap_key)
                if collections.get(wcp_comap, wcp_comap_canon).value is nothing then
                    set wcp_comap to collections.put(wcp_comap, wcp_comap_canon, wcp_comap_value)
                end
            end
        end
        give back wcp_comap
    end
    to _canonical_option_lookup_map(option_map, targets, fallback)
        for each wcp_colm_wanted in targets
            set wcp_colm_value to collections.get(option_map, wcp_colm_wanted).value
            if wcp_colm_value is not nothing then
                give back wcp_colm_value
            end
        end
        give back fallback
    end
    to _canonical_option_lookup(options, option_keys, targets, fallback)
        if not is_record(options) then
            give back fallback
        end
        set wcp_col_map to _canonical_option_map(options, option_keys)
        give back _canonical_option_lookup_map(wcp_col_map, targets, fallback)
    end
    // Extra attributes have their own scan/byte budget in
    // _append_extra_attributes, so treating their container as an unbounded
    // top-level option payload would reject otherwise-valid omitted extras.
    to _option_bulk_value(key)
        set wcp_obv_canon to _option_merge_key(key)
        if wcp_obv_canon is "attributes" then
            give back yes
        end
        give back no
    end
    to _option_record_work_bytes(record, record_keys, budget)
        set wcp_orwb_total to 0
        set wcp_orwb_budget to budget
        // Bound the key walk before iterating and charge one raw node per key
        // so wide records of empty-string keys cannot bypass both budgets.
        if length(record_keys) > wcp_max_scan_attempts then
            give back [wcp_max_total_input_bytes + 1, wcp_orwb_budget]
        end
        if not wcp_orwb_budget.suppress then
            if wcp_orwb_budget.nodes + length(record_keys) > wcp_max_raw_nodes then
                give back [wcp_max_total_input_bytes + 1, wcp_orwb_budget]
            end
            set wcp_orwb_budget to {nodes: wcp_orwb_budget.nodes + length(record_keys), suppress: wcp_orwb_budget.suppress}
        end
        for each wcp_orwb_key in record_keys
            set wcp_orwb_total to wcp_orwb_total + _byte_length(_as_text(wcp_orwb_key, ""))
            if not _option_bulk_value(wcp_orwb_key) then
                set wcp_orwb_raw_result to _raw_input_bytes(collections.field(record, wcp_orwb_key), wcp_orwb_budget)
                set wcp_orwb_budget to wcp_orwb_raw_result[1]
                set wcp_orwb_total to wcp_orwb_total + wcp_orwb_raw_result[0]
            end
            if wcp_orwb_total > wcp_max_total_input_bytes then
                give back [wcp_orwb_total, wcp_orwb_budget]
            end
        end
        give back [wcp_orwb_total, wcp_orwb_budget]
    end
    // Merge two option records by canonical attribute key. Identical duplicate
    // spellings are harmless; two different non-empty values for the same
    // option fail closed instead of silently dropping one source.
    to _merge_option_records(base, extra, budget)
        set wcp_mor_map to collections.defaultdict(nothing)
        set wcp_mor_budget to budget
        set wcp_mor_keys to collections.defaultdict(nothing)
        set wcp_mor_values to collections.defaultdict(nothing)
        set wcp_mor_scanned to 0
        set wcp_mor_bytes to 0
        if is_record(base) then
            set wcp_mor_base_keys to keys(base)
            if length(wcp_mor_base_keys) > wcp_max_scan_attempts then
                give back [nothing, wcp_mor_budget]
            end
            set wcp_mor_base_work to _option_record_work_bytes(base, wcp_mor_base_keys, wcp_mor_budget)
            set wcp_mor_budget to wcp_mor_base_work[1]
            if length(wcp_mor_base_keys) > wcp_max_scan_attempts or wcp_mor_base_work[0] > wcp_max_total_input_bytes then
                give back [nothing, wcp_mor_budget]
            end
            for each wcp_mor_base_key in wcp_mor_base_keys
                if wcp_mor_scanned >= wcp_max_scan_attempts or wcp_mor_bytes > wcp_max_total_input_bytes then
                    give back [nothing, wcp_mor_budget]
                end
                set wcp_mor_scanned to wcp_mor_scanned + 1
                set wcp_mor_base_value to collections.field(base, wcp_mor_base_key)
                set wcp_mor_bytes to wcp_mor_bytes + _byte_length(_as_text(wcp_mor_base_key, ""))
                if not _option_bulk_value(wcp_mor_base_key) then
                    set wcp_mor_base_raw_result to _raw_input_bytes(wcp_mor_base_value, wcp_mor_budget)
                    set wcp_mor_budget to wcp_mor_base_raw_result[1]
                    set wcp_mor_bytes to wcp_mor_bytes + wcp_mor_base_raw_result[0]
                end
                if wcp_mor_bytes > wcp_max_total_input_bytes then
                    give back [nothing, wcp_mor_budget]
                end
                set wcp_mor_base_canon to _option_merge_key(wcp_mor_base_key)
                if wcp_mor_base_value is not nothing then
                    set wcp_mor_prev_base to collections.get(wcp_mor_values, wcp_mor_base_canon).value
                    if wcp_mor_prev_base is not nothing and wcp_mor_prev_base is not wcp_mor_base_value then
                        give back [nothing, wcp_mor_budget]
                    end
                    set wcp_mor_values to collections.put(wcp_mor_values, wcp_mor_base_canon, wcp_mor_base_value)
                end
                set wcp_mor_base_list to collections.get(wcp_mor_keys, wcp_mor_base_canon).value
                if not is_list(wcp_mor_base_list) then
                    set wcp_mor_base_list to []
                end
                append("wcp_mor_base_list", wcp_mor_base_key)
                set wcp_mor_keys to collections.put(wcp_mor_keys, wcp_mor_base_canon, wcp_mor_base_list)
                set wcp_mor_map to collections.put(wcp_mor_map, wcp_mor_base_key, wcp_mor_base_value)
            end
        end
        if is_record(extra) then
            set wcp_mor_extra_keys to keys(extra)
            if length(wcp_mor_extra_keys) > wcp_max_scan_attempts then
                give back [nothing, wcp_mor_budget]
            end
            set wcp_mor_extra_work to _option_record_work_bytes(extra, wcp_mor_extra_keys, wcp_mor_budget)
            set wcp_mor_budget to wcp_mor_extra_work[1]
            if length(wcp_mor_extra_keys) > wcp_max_scan_attempts or wcp_mor_extra_work[0] > wcp_max_total_input_bytes then
                give back [nothing, wcp_mor_budget]
            end
            for each wcp_mor_extra_key in wcp_mor_extra_keys
                if wcp_mor_scanned >= wcp_max_scan_attempts or wcp_mor_bytes > wcp_max_total_input_bytes then
                    give back [nothing, wcp_mor_budget]
                end
                set wcp_mor_scanned to wcp_mor_scanned + 1
                set wcp_mor_new_value to collections.field(extra, wcp_mor_extra_key)
                set wcp_mor_bytes to wcp_mor_bytes + _byte_length(_as_text(wcp_mor_extra_key, ""))
                if not _option_bulk_value(wcp_mor_extra_key) then
                    set wcp_mor_extra_raw_result to _raw_input_bytes(wcp_mor_new_value, wcp_mor_budget)
                    set wcp_mor_budget to wcp_mor_extra_raw_result[1]
                    set wcp_mor_bytes to wcp_mor_bytes + wcp_mor_extra_raw_result[0]
                end
                if wcp_mor_bytes > wcp_max_total_input_bytes then
                    give back [nothing, wcp_mor_budget]
                end
                set wcp_mor_canon to _option_merge_key(wcp_mor_extra_key)
                set wcp_mor_existing_list to collections.get(wcp_mor_keys, wcp_mor_canon).value
                set wcp_mor_handled to no
                if is_list(wcp_mor_existing_list) then
                    if length(wcp_mor_existing_list) > 0 then
                        // Canonical value/representative maps keep alias
                        // merging O(1) per key without walking prior spellings.
                        set wcp_mor_prev_value to collections.get(wcp_mor_values, wcp_mor_canon).value
                        if wcp_mor_new_value is not nothing and wcp_mor_prev_value is not nothing and wcp_mor_prev_value is not wcp_mor_new_value then
                            give back [nothing, wcp_mor_budget]
                        end
                        set wcp_mor_target_key to wcp_mor_existing_list[0]
                        if wcp_mor_new_value is not nothing then
                            set wcp_mor_map to collections.put(wcp_mor_map, wcp_mor_target_key, wcp_mor_new_value)
                            set wcp_mor_values to collections.put(wcp_mor_values, wcp_mor_canon, wcp_mor_new_value)
                        end
                        set wcp_mor_handled to yes
                    end
                end
                if not wcp_mor_handled then
                    if wcp_mor_new_value is not nothing then
                        set wcp_mor_prev_new to collections.get(wcp_mor_values, wcp_mor_canon).value
                        if wcp_mor_prev_new is not nothing and wcp_mor_prev_new is not wcp_mor_new_value then
                            give back [nothing, wcp_mor_budget]
                        end
                        set wcp_mor_values to collections.put(wcp_mor_values, wcp_mor_canon, wcp_mor_new_value)
                    end
                    set wcp_mor_map to collections.put(wcp_mor_map, wcp_mor_extra_key, wcp_mor_new_value)
                    set wcp_mor_keys to collections.put(wcp_mor_keys, wcp_mor_canon, [wcp_mor_extra_key])
                end
            end
        end
        give back [_entry_map_record(wcp_mor_map), wcp_mor_budget]
    end
    // One option record may spell the same canonical option with several
    // aliases (path/Path, max_age/maxAge, sameSite/Same-Site). If those aliases
    // carry different concrete values the header would depend on key order or
    // silently drop one value, so fail closed on the ambiguity.
    to _option_record_conflict(record, budget)
        set wcp_orc_budget to budget
        if not is_record(record) then
            give back [no, wcp_orc_budget]
        end
        set wcp_orc_seen to collections.defaultdict(nothing)
        set wcp_orc_keys to keys(record)
        if length(wcp_orc_keys) > wcp_max_scan_attempts then
            give back [yes, wcp_orc_budget]
        end
        set wcp_orc_work to _option_record_work_bytes(record, wcp_orc_keys, wcp_orc_budget)
        set wcp_orc_budget to wcp_orc_work[1]
        if length(wcp_orc_keys) > wcp_max_scan_attempts or wcp_orc_work[0] > wcp_max_total_input_bytes then
            give back [yes, wcp_orc_budget]
        end
        set wcp_orc_scanned to 0
        set wcp_orc_bytes to 0
        for each wcp_orc_key in wcp_orc_keys
            if wcp_orc_scanned >= wcp_max_scan_attempts or wcp_orc_bytes > wcp_max_total_input_bytes then
                give back [yes, wcp_orc_budget]
            end
            set wcp_orc_scanned to wcp_orc_scanned + 1
            set wcp_orc_raw_value to collections.field(record, wcp_orc_key)
            set wcp_orc_bytes to wcp_orc_bytes + _byte_length(_as_text(wcp_orc_key, ""))
            if not _option_bulk_value(wcp_orc_key) then
                set wcp_orc_raw_result to _raw_input_bytes(wcp_orc_raw_value, wcp_orc_budget)
                set wcp_orc_budget to wcp_orc_raw_result[1]
                set wcp_orc_bytes to wcp_orc_bytes + wcp_orc_raw_result[0]
            end
            if wcp_orc_bytes > wcp_max_total_input_bytes then
                give back [yes, wcp_orc_budget]
            end
            if wcp_orc_raw_value is not nothing then
                set wcp_orc_canon to _option_merge_key(wcp_orc_key)
                if wcp_orc_canon is not "" then
                    set wcp_orc_previous to collections.get(wcp_orc_seen, wcp_orc_canon).value
                    if wcp_orc_previous is not nothing then
                        if wcp_orc_previous is not wcp_orc_raw_value then
                            give back [yes, wcp_orc_budget]
                        end
                    else
                        set wcp_orc_seen to collections.put(wcp_orc_seen, wcp_orc_canon, wcp_orc_raw_value)
                    end
                end
            end
        end
        give back [no, wcp_orc_budget]
    end
    // Build a Set-Cookie value. It accepts either (name, value, options) or a
    // single cookie record containing name, value, and attribute fields.
    to _serialize_cookie_entry(name, value, options, budget)
        set wcp_serialize_budget to budget
        set wcp_serialize_record_form to no
        set wcp_serialize_options to options
        set wcp_serialize_option_layers to []
        if is_record(name) then
            if _has_conflicting_alias(name, ["name", "key"]) then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_record_form to yes
            set wcp_serialize_options to name
            set wcp_serialize_name_keys to keys(name)
            set wcp_serialize_raw_name to _first_option_with_keys(name, wcp_serialize_name_keys, ["name", "key"], "")
            set wcp_serialize_raw_value to _first_option_with_keys(name, wcp_serialize_name_keys, ["value"], "")
            if is_record(wcp_serialize_raw_name) or is_list(wcp_serialize_raw_name) or is_record(wcp_serialize_raw_value) or is_list(wcp_serialize_raw_value) then
                give back ["", wcp_serialize_budget]
            end
            if not _is_safe_text_number(wcp_serialize_raw_name) or not _is_safe_text_number(wcp_serialize_raw_value) then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_name to _as_text(wcp_serialize_raw_name, "")
            set wcp_serialize_value to _as_text(wcp_serialize_raw_value, "")
            if is_record(value) then
                append("wcp_serialize_option_layers", value)
            end
            if is_record(options) then
                append("wcp_serialize_option_layers", options)
            end
        else if is_record(value) and options is nothing then
            set wcp_serialize_record_form to yes
            set wcp_serialize_options to value
            set wcp_serialize_value_keys to keys(value)
            set wcp_serialize_raw_value to _first_option_with_keys(value, wcp_serialize_value_keys, ["value"], "")
            if is_record(name) or is_list(name) or is_record(wcp_serialize_raw_value) or is_list(wcp_serialize_raw_value) then
                give back ["", wcp_serialize_budget]
            end
            if not _is_safe_text_number(name) or not _is_safe_text_number(wcp_serialize_raw_value) then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(wcp_serialize_raw_value, "")
        else
            if is_record(name) or is_list(name) or is_record(value) or is_list(value) then
                give back ["", wcp_serialize_budget]
            end
            if not _is_safe_text_number(name) or not _is_safe_text_number(value) then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(value, "")
        end
        if not is_record(wcp_serialize_options) then
            set wcp_serialize_options to {}
        end
        set wcp_serialize_conflict to _option_record_conflict(wcp_serialize_options, wcp_serialize_budget)
        set wcp_serialize_budget to wcp_serialize_conflict[1]
        if wcp_serialize_conflict[0] then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_option_keys to keys(wcp_serialize_options)
        set wcp_serialize_canonical_map to _canonical_option_map(wcp_serialize_options, wcp_serialize_option_keys)
        set wcp_serialize_nested_probe to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["options"], nothing)
        if wcp_serialize_nested_probe is not nothing then
            set wcp_serialize_nested_options to wcp_serialize_nested_probe
            if is_record(wcp_serialize_nested_options) then
                set wcp_serialize_ordered_layers to [wcp_serialize_nested_options]
                for each wcp_serialize_existing_layer in wcp_serialize_option_layers
                    append("wcp_serialize_ordered_layers", wcp_serialize_existing_layer)
                end
                set wcp_serialize_option_layers to wcp_serialize_ordered_layers
            end
        end
        if length(wcp_serialize_option_layers) > 0 then
            // Nested options first, then explicit option layers already in order.
            set wcp_serialize_merged_options to wcp_serialize_options
            set wcp_serialize_layer_index to 0
            while wcp_serialize_layer_index < length(wcp_serialize_option_layers)
                set wcp_serialize_merge_result to _merge_option_records(wcp_serialize_merged_options, wcp_serialize_option_layers[wcp_serialize_layer_index], wcp_serialize_budget)
                set wcp_serialize_budget to wcp_serialize_merge_result[1]
                set wcp_serialize_merged_options to wcp_serialize_merge_result[0]
                if wcp_serialize_merged_options is nothing then
                    give back ["", wcp_serialize_budget]
                end
                set wcp_serialize_layer_index to wcp_serialize_layer_index + 1
            end
            set wcp_serialize_options to wcp_serialize_merged_options
        end
        if wcp_serialize_record_form and not _is_structured_cookie_value(wcp_serialize_value) then
            give back ["", wcp_serialize_budget]
        end
        // Reject pathologically padded/oversized raw name or value text before
        // any trim scan or downstream byte accounting. The name allowance keeps
        // trimming of ordinary whitespace-padded names within the documented
        // boundary while bounding hostile megabyte padding.
        if is_text(wcp_serialize_name) and (length(wcp_serialize_name) > wcp_max_name_length + wcp_max_scan_attempts or _byte_length(wcp_serialize_name) > wcp_max_name_length + wcp_max_scan_attempts) then
            give back ["", wcp_serialize_budget]
        end
        if is_text(wcp_serialize_value) and (length(wcp_serialize_value) > wcp_max_value_length or _byte_length(wcp_serialize_value) > wcp_max_value_length) then
            give back ["", wcp_serialize_budget]
        end
        if not is_record(wcp_serialize_options) then
            set wcp_serialize_options to {}
        end
        set wcp_serialize_option_keys to keys(wcp_serialize_options)
        if length(wcp_serialize_option_keys) > wcp_max_scan_attempts then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_work_result to _option_record_work_bytes(wcp_serialize_options, wcp_serialize_option_keys, wcp_serialize_budget)
        set wcp_serialize_budget to wcp_serialize_work_result[1]
        if length(wcp_serialize_option_keys) > wcp_max_scan_attempts or wcp_serialize_work_result[0] > wcp_max_total_input_bytes then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_canonical_map to _canonical_option_map(wcp_serialize_options, wcp_serialize_option_keys)
        if length(wcp_serialize_value) > wcp_max_value_length then
            give back ["", wcp_serialize_budget]
        end
        // Reject edge CR/LF/VT/FF or Unicode whitespace before trim() can
        // erase it; internal CR/LF remains percent-encoded by _encode_token.
        if _has_trim_removed_line_break(wcp_serialize_name) then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_trimmed_name to trim(wcp_serialize_name)
        if length(wcp_serialize_trimmed_name) > wcp_max_name_length or _byte_length(wcp_serialize_trimmed_name) > wcp_max_name_length or _byte_length(wcp_serialize_value) > wcp_max_value_length then
            give back ["", wcp_serialize_budget]
        end
        // Reserved "$" names are skipped by every parser, so emitting one
        // would create a Set-Cookie that cannot round-trip.
        if wcp_serialize_trimmed_name is "" or starts_with(wcp_serialize_trimmed_name, "$") then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_path_option to _requested_attribute_text(_canonical_option_lookup_map(wcp_serialize_canonical_map, ["path"], nothing))
        set wcp_serialize_path to ""
        if wcp_serialize_path_option[0] then
            if wcp_serialize_path_option[1] is "" then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_path to wcp_serialize_path_option[1]
        end
        set wcp_serialize_domain_option to _requested_attribute_text(_canonical_option_lookup_map(wcp_serialize_canonical_map, ["domain"], nothing))
        set wcp_serialize_domain to ""
        if wcp_serialize_domain_option[0] then
            if wcp_serialize_domain_option[1] is "" then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_domain to wcp_serialize_domain_option[1]
        end
        set wcp_serialize_same_site_text to ""
        set wcp_serialize_same_site to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["same_site"], nothing)
        if not _is_absent_option_value(wcp_serialize_same_site) then
            set wcp_serialize_same_site_text to _same_site(wcp_serialize_same_site)
            // A requested SameSite that cannot be canonicalized would be
            // silently omitted, weakening the header: fail closed instead.
            if wcp_serialize_same_site_text is "" then
                give back ["", wcp_serialize_budget]
            end
        end
        set wcp_serialize_partitioned_option to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["partitioned"], nothing)
        if not _is_absent_option_value(wcp_serialize_partitioned_option) and not _is_valid_flag_option(wcp_serialize_partitioned_option) then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_partitioned_requested to _is_yes(wcp_serialize_partitioned_option)
        set wcp_serialize_secure_option to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["secure"], nothing)
        if not _is_absent_option_value(wcp_serialize_secure_option) and not _is_valid_flag_option(wcp_serialize_secure_option) then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_secure_requested to no
        if _is_yes(wcp_serialize_secure_option) or wcp_serialize_same_site_text is "None" or wcp_serialize_partitioned_requested then
            set wcp_serialize_secure_requested to yes
        end
        set wcp_serialize_token to _encode_token(wcp_serialize_trimmed_name)
        if wcp_serialize_token is "" then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_base to wcp_serialize_token + "=" + _serialize_value(wcp_serialize_value, wcp_serialize_canonical_map)
        set wcp_serialize_base_bytes to _byte_length(wcp_serialize_base)
        if wcp_serialize_base_bytes > wcp_max_header_length then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_state to {chunks: [wcp_serialize_base], bytes: wcp_serialize_base_bytes, attrs: [], overflow: no}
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
        set wcp_serialize_expires_option to _requested_attribute_text(_canonical_option_lookup_map(wcp_serialize_canonical_map, ["expires"], nothing))
        set wcp_serialize_expires to ""
        if wcp_serialize_expires_option[0] then
            if wcp_serialize_expires_option[1] is "" then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_expires to wcp_serialize_expires_option[1]
        end
        if wcp_serialize_expires is not "" and _byte_length(wcp_serialize_expires) <= wcp_max_attribute_length then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "expires", "Expires=" + _encode_expires(wcp_serialize_expires), wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        set wcp_serialize_max_age to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["max_age"], nothing)
        if not _is_absent_option_value(wcp_serialize_max_age) then
            set wcp_serialize_max_age_text to _max_age_text(wcp_serialize_max_age)
            // A malformed or out-of-range Max-Age must reject the cookie rather
            // than being silently omitted.
            if wcp_serialize_max_age_text is "" or _byte_length(wcp_serialize_max_age_text) > wcp_max_attribute_length then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "max_age", "Max-Age=" + wcp_serialize_max_age_text, wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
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
                give back ["", wcp_serialize_budget]
            end
        end
        set wcp_serialize_http_only_option to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["http_only"], nothing)
        if not _is_absent_option_value(wcp_serialize_http_only_option) and not _is_valid_flag_option(wcp_serialize_http_only_option) then
            give back ["", wcp_serialize_budget]
        end
        if _is_yes(wcp_serialize_http_only_option) then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "http_only", "HttpOnly", wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        if wcp_serialize_partitioned_requested then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "partitioned", "Partitioned", wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        set wcp_serialize_priority to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["priority"], nothing)
        if not _is_absent_option_value(wcp_serialize_priority) then
            set wcp_serialize_priority_text to _priority(wcp_serialize_priority)
            // A requested but unparseable Priority would be silently dropped;
            // reject the cookie instead.
            if wcp_serialize_priority_text is "" then
                give back ["", wcp_serialize_budget]
            end
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "priority", "Priority=" + wcp_serialize_priority_text, wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        set wcp_serialize_extra to _canonical_option_lookup_map(wcp_serialize_canonical_map, ["attributes", "extra", "extensions"], [])
        set wcp_serialize_applied to _append_extra_attributes(wcp_serialize_state, wcp_serialize_extra, wcp_serialize_emitted, wcp_serialize_budget)
        set wcp_serialize_state to wcp_serialize_applied[0]
        set wcp_serialize_emitted to wcp_serialize_applied[1]
        set wcp_serialize_budget to wcp_serialize_applied[2]
        // Overflow already decided this header fails closed; avoid a full
        // missing-known pass over a huge extra container after overflow.
        if wcp_serialize_state.overflow then
            give back ["", wcp_serialize_budget]
        end
        set wcp_serialize_missing_known to _extra_missing_known(wcp_serialize_extra, wcp_serialize_emitted, wcp_serialize_budget)
        set wcp_serialize_budget to wcp_serialize_missing_known[1]
        if wcp_serialize_missing_known[0] then
            // An extra explicitly requested a recognized attribute that did
            // not make it into the header: fail closed instead of weakening it.
            give back ["", wcp_serialize_budget]
        end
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
                give back ["", wcp_serialize_budget]
            end
            if starts_with(wcp_serialize_trimmed_name, "__Host-") then
                if wcp_serialize_domain_seen or not wcp_serialize_path_ok then
                    give back ["", wcp_serialize_budget]
                end
                if _canonical_option_lookup_map(wcp_serialize_canonical_map, ["domain"], nothing) is not nothing then
                    give back ["", wcp_serialize_budget]
                end
                if _structured_mentions_domain(wcp_serialize_extra) then
                    give back ["", wcp_serialize_budget]
                end
            end
        end
        if wcp_serialize_state.overflow then
            give back ["", wcp_serialize_budget]
        end
        give back [text.join(wcp_serialize_state.chunks, "; "), wcp_serialize_budget]
    end
    to serialize_cookie(name, value, options)
        set wcp_sc_result to _serialize_cookie_entry(name, value, options, {nodes: 0, suppress: no})
        give back wcp_sc_result[0]
    end
    to format_set_cookie(name, value, options)
        give back serialize_cookie(name, value, options)
    end
end
