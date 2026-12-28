module web_forwarded_parse
    export parse_forwarded, parse_x_forwarded_for, parse_x_forwarded_proto, parse_x_forwarded_host, client_ip, first_hop, validate_ip_literal, trusted_chain

    set wfp_max_header_length to 131072
    set wfp_max_hops to 256
    set wfp_max_params to 64
    set wfp_max_node_length to 256
    set wfp_max_host_length to 512
    set wfp_max_depth to 16
    set wfp_max_trusted_rules to 256
    set wfp_digits to "0123456789"
    set wfp_hex_digits to "0123456789abcdef"
    set wfp_token_extra to "!#$%&'*+-.^_`|~"
    set wfp_obfuscated_chars to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-"

    to _wfp_field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end

    to _wfp_has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end

    to _wfp_normalize_record_key(key)
        if not is_text(key) then
            give back nothing
        end
        give back text.replace(lowercase(key), "_", "-")
    end

    to _wfp_record_has_key(record, names)
        if not is_record(record) then
            give back no
        end
        set wfp_rk_wanted to []
        for each wfp_rk_name in names
            set wfp_rk_norm to _wfp_normalize_record_key(wfp_rk_name)
            if wfp_rk_norm is not nothing and not (wfp_rk_norm is in wfp_rk_wanted) then
                set wfp_rk_wanted to push(wfp_rk_wanted, wfp_rk_norm)
            end
        end
        for each wfp_rk_key in keys(record)
            set wfp_rk_norm_key to _wfp_normalize_record_key(wfp_rk_key)
            if wfp_rk_norm_key is not nothing and wfp_rk_norm_key is in wfp_rk_wanted then
                give back yes
            end
        end
        give back no
    end

    to _wfp_lookup_record(record, names)
        if not is_record(record) then
            give back {found: no, ambiguous: no, value: nothing}
        end
        for each wfp_lr_name in names
            set wfp_lr_wanted to _wfp_normalize_record_key(wfp_lr_name)
            if wfp_lr_wanted is not nothing then
                set wfp_lr_count to 0
                set wfp_lr_value to nothing
                for each wfp_lr_key in keys(record)
                    set wfp_lr_norm_key to _wfp_normalize_record_key(wfp_lr_key)
                    if wfp_lr_norm_key is wfp_lr_wanted then
                        set wfp_lr_count to wfp_lr_count + 1
                        if wfp_lr_count is 1 then
                            set wfp_lr_value to collections.field(record, wfp_lr_key)
                        end
                    end
                end
                if wfp_lr_count > 1 then
                    give back {found: no, ambiguous: yes, value: nothing}
                end
                if wfp_lr_count is 1 then
                    give back {found: yes, ambiguous: no, value: wfp_lr_value}
                end
            end
        end
        give back {found: no, ambiguous: no, value: nothing}
    end

    to _wfp_first_option(options, names, fallback)
        set wfp_fo_lookup to _wfp_lookup_record(options, names)
        if wfp_fo_lookup.ambiguous then
            give back fallback
        end
        if wfp_fo_lookup.found and wfp_fo_lookup.value is not nothing then
            give back wfp_fo_lookup.value
        end
        give back fallback
    end

    to _wfp_is_printable_ascii(character)
        give back _wfp_is_ascii_text(character)
    end

    to _wfp_is_ascii_text(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back yes
        end
        set wfp_as_bytes to nothing
        try
            set wfp_as_bytes to bytes.from_text(value)
        catch problem
            give back no
        end
        if not is_list(wfp_as_bytes) then
            give back no
        end
        set wfp_as_index to 0
        set wfp_as_total to length(wfp_as_bytes)
        while wfp_as_index < wfp_as_total
            if wfp_as_bytes[wfp_as_index] < 32 or wfp_as_bytes[wfp_as_index] > 126 then
                give back no
            end
            set wfp_as_index to wfp_as_index + 1
        end
        give back yes
    end

    to _wfp_is_token_char(character)
        if length(character) is not 1 then
            give back no
        end
        set wfp_tc_characters to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789" + wfp_token_extra
        if text.index_of(wfp_tc_characters, character) is nothing then
            give back no
        end
        give back yes
    end

    to _wfp_is_token(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set wfp_t_index to 0
        while wfp_t_index < length(value)
            if not _wfp_is_token_char(text.slice(value, wfp_t_index, 1)) then
                give back no
            end
            set wfp_t_index to wfp_t_index + 1
        end
        give back yes
    end

    to _wfp_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set wfp_ad_index to 0
        while wfp_ad_index < length(value)
            if text.index_of(wfp_digits, text.slice(value, wfp_ad_index, 1)) is nothing then
                give back no
            end
            set wfp_ad_index to wfp_ad_index + 1
        end
        give back yes
    end

    to _wfp_hex_value(character)
        set wfp_hv_index to text.index_of(wfp_hex_digits, lowercase(character))
        if wfp_hv_index is nothing then
            give back nothing
        end
        give back wfp_hv_index
    end

    to _wfp_ipv4_octet(value)
        if not is_text(value) then
            give back nothing
        end
        set wfp_io_length to length(value)
        if wfp_io_length < 1 or wfp_io_length > 3 then
            give back nothing
        end
        if wfp_io_length > 1 and text.slice(value, 0, 1) is "0" then
            give back nothing
        end
        if not _wfp_all_digits(value) then
            give back nothing
        end
        set wfp_io_number to 0
        set wfp_io_index to 0
        while wfp_io_index < wfp_io_length
            set wfp_io_number to wfp_io_number * 10 + text.index_of(wfp_digits, text.slice(value, wfp_io_index, 1))
            set wfp_io_index to wfp_io_index + 1
        end
        if wfp_io_number > 255 then
            give back nothing
        end
        give back wfp_io_number
    end

    to _wfp_ipv4_groups(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) < 7 or length(value) > 15 then
            give back nothing
        end
        set wfp_ip4_parts to split(value, ".")
        if length(wfp_ip4_parts) is not 4 then
            give back nothing
        end
        set wfp_ip4_groups to []
        for each wfp_ip4_part in wfp_ip4_parts
            set wfp_ip4_octet to _wfp_ipv4_octet(wfp_ip4_part)
            if wfp_ip4_octet is nothing then
                give back nothing
            end
            set wfp_ip4_groups to push(wfp_ip4_groups, wfp_ip4_octet)
        end
        give back wfp_ip4_groups
    end

    to _wfp_ipv4_int(groups)
        if not is_list(groups) then
            give back nothing
        end
        if length(groups) is not 4 then
            give back nothing
        end
        give back ((groups[0] * 256 + groups[1]) * 256 + groups[2]) * 256 + groups[3]
    end

    to _wfp_hextet(value)
        if not is_text(value) then
            give back nothing
        end
        set wfp_hx_length to length(value)
        if wfp_hx_length < 1 or wfp_hx_length > 4 then
            give back nothing
        end
        set wfp_hx_number to 0
        set wfp_hx_index to 0
        while wfp_hx_index < wfp_hx_length
            set wfp_hx_digit to _wfp_hex_value(text.slice(value, wfp_hx_index, 1))
            if wfp_hx_digit is nothing then
                give back nothing
            end
            set wfp_hx_number to wfp_hx_number * 16 + wfp_hx_digit
            set wfp_hx_index to wfp_hx_index + 1
        end
        give back wfp_hx_number
    end

    to _wfp_ipv6_side(value, allow_ipv4_tail)
        if value is "" then
            give back {ok: yes, groups: []}
        end
        set wfp_i6s_parts to split(value, ":")
        set wfp_i6s_groups to []
        set wfp_i6s_index to 0
        while wfp_i6s_index < length(wfp_i6s_parts)
            set wfp_i6s_part to wfp_i6s_parts[wfp_i6s_index]
            if wfp_i6s_part is "" then
                give back {ok: no, groups: []}
            end
            if contains(wfp_i6s_part, ".") then
                if not allow_ipv4_tail then
                    give back {ok: no, groups: []}
                end
                if wfp_i6s_index is not length(wfp_i6s_parts) - 1 then
                    give back {ok: no, groups: []}
                end
                set wfp_i6s_ipv4 to _wfp_ipv4_groups(wfp_i6s_part)
                if wfp_i6s_ipv4 is nothing then
                    give back {ok: no, groups: []}
                end
                set wfp_i6s_groups to push(wfp_i6s_groups, wfp_i6s_ipv4[0] * 256 + wfp_i6s_ipv4[1])
                set wfp_i6s_groups to push(wfp_i6s_groups, wfp_i6s_ipv4[2] * 256 + wfp_i6s_ipv4[3])
            else
                set wfp_i6s_hextet to _wfp_hextet(wfp_i6s_part)
                if wfp_i6s_hextet is nothing then
                    give back {ok: no, groups: []}
                end
                set wfp_i6s_groups to push(wfp_i6s_groups, wfp_i6s_hextet)
            end
            set wfp_i6s_index to wfp_i6s_index + 1
        end
        give back {ok: yes, groups: wfp_i6s_groups}
    end

    to _wfp_ipv6_groups(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) < 2 or length(value) > 64 then
            give back nothing
        end
        if not _wfp_is_ascii_text(value) then
            give back nothing
        end
        if contains(value, "%") then
            give back nothing
        end
        set wfp_i6_lower to lowercase(value)
        set wfp_i6_first to text.index_of(wfp_i6_lower, "::")
        if wfp_i6_first is nothing then
            set wfp_i6_side to _wfp_ipv6_side(wfp_i6_lower, yes)
            if not wfp_i6_side.ok then
                give back nothing
            end
            if length(wfp_i6_side.groups) is not 8 then
                give back nothing
            end
            give back wfp_i6_side.groups
        end
        set wfp_i6_after_first to text.slice(wfp_i6_lower, wfp_i6_first + 2, length(wfp_i6_lower) - wfp_i6_first - 2)
        if text.index_of(wfp_i6_after_first, "::") is not nothing then
            give back nothing
        end
        set wfp_i6_left_text to text.slice(wfp_i6_lower, 0, wfp_i6_first)
        set wfp_i6_right_text to wfp_i6_after_first
        set wfp_i6_left to _wfp_ipv6_side(wfp_i6_left_text, no)
        if not wfp_i6_left.ok then
            give back nothing
        end
        set wfp_i6_right to _wfp_ipv6_side(wfp_i6_right_text, yes)
        if not wfp_i6_right.ok then
            give back nothing
        end
        set wfp_i6_explicit to length(wfp_i6_left.groups) + length(wfp_i6_right.groups)
        if wfp_i6_explicit >= 8 then
            give back nothing
        end
        set wfp_i6_combined to []
        for each wfp_i6_group in wfp_i6_left.groups
            set wfp_i6_combined to push(wfp_i6_combined, wfp_i6_group)
        end
        set wfp_i6_zeros to 8 - wfp_i6_explicit
        set wfp_i6_zero_index to 0
        while wfp_i6_zero_index < wfp_i6_zeros
            set wfp_i6_combined to push(wfp_i6_combined, 0)
            set wfp_i6_zero_index to wfp_i6_zero_index + 1
        end
        for each wfp_i6_group in wfp_i6_right.groups
            set wfp_i6_combined to push(wfp_i6_combined, wfp_i6_group)
        end
        give back wfp_i6_combined
    end

    to _wfp_validate_port(value)
        if not is_text(value) then
            give back nothing
        end
        set wfp_vp_length to length(value)
        if wfp_vp_length < 1 or wfp_vp_length > 5 then
            give back nothing
        end
        if not _wfp_all_digits(value) then
            give back nothing
        end
        set wfp_vp_number to 0
        set wfp_vp_index to 0
        while wfp_vp_index < wfp_vp_length
            set wfp_vp_number to wfp_vp_number * 10 + text.index_of(wfp_digits, text.slice(value, wfp_vp_index, 1))
            set wfp_vp_index to wfp_vp_index + 1
        end
        if wfp_vp_number > 65535 then
            give back nothing
        end
        give back wfp_vp_number
    end

    to validate_ip_literal(value)
        if not is_text(value) then
            give back no
        end
        if length(value) < 2 or length(value) > 64 then
            give back no
        end
        if starts_with(value, "[") or ends_with(value, "]") then
            give back no
        end
        if contains(value, ":") then
            if _wfp_ipv6_groups(value) is nothing then
                give back no
            end
            give back yes
        end
        if _wfp_ipv4_groups(value) is nothing then
            give back no
        end
        give back yes
    end

    to _wfp_parse_node(value)
        if not is_text(value) then
            give back nothing
        end
        set wfp_pn_length to length(value)
        if wfp_pn_length < 1 or wfp_pn_length > wfp_max_node_length then
            give back nothing
        end
        if not _wfp_is_ascii_text(value) then
            give back nothing
        end
        if lowercase(value) is "unknown" then
            give back {ok: yes, kind: "unknown", identifier: value, ip: nothing, port: nothing, port_text: nothing, obfuscated: no, raw: value}
        end
        if starts_with(value, "_") then
            if wfp_pn_length < 2 then
                give back nothing
            end
            set wfp_pn_index to 1
            while wfp_pn_index < wfp_pn_length
                if text.index_of(wfp_obfuscated_chars, text.slice(value, wfp_pn_index, 1)) is nothing then
                    give back nothing
                end
                set wfp_pn_index to wfp_pn_index + 1
            end
            give back {ok: yes, kind: "obfuscated", identifier: value, ip: nothing, port: nothing, port_text: nothing, obfuscated: yes, raw: value}
        end
        if starts_with(value, "[") then
            set wfp_pn_close to text.index_of(value, "]")
            if wfp_pn_close is nothing then
                give back nothing
            end
            set wfp_pn_inner to text.slice(value, 1, wfp_pn_close - 1)
            if not contains(wfp_pn_inner, ":") then
                give back nothing
            end
            if _wfp_ipv6_groups(wfp_pn_inner) is nothing then
                give back nothing
            end
            set wfp_pn_rest to text.slice(value, wfp_pn_close + 1, wfp_pn_length - wfp_pn_close - 1)
            set wfp_pn_port to nothing
            set wfp_pn_port_text to nothing
            if wfp_pn_rest is not "" then
                if not starts_with(wfp_pn_rest, ":") then
                    give back nothing
                end
                set wfp_pn_port_text to text.slice(wfp_pn_rest, 1, length(wfp_pn_rest) - 1)
                set wfp_pn_port to _wfp_validate_port(wfp_pn_port_text)
                if wfp_pn_port is nothing then
                    give back nothing
                end
            end
            give back {ok: yes, kind: "ip", identifier: wfp_pn_inner, ip: wfp_pn_inner, port: wfp_pn_port, port_text: wfp_pn_port_text, obfuscated: no, raw: value}
        end
        if validate_ip_literal(value) then
            give back {ok: yes, kind: "ip", identifier: value, ip: value, port: nothing, port_text: nothing, obfuscated: no, raw: value}
        end
        set wfp_pn_colon to text.last_index_of(value, ":")
        if wfp_pn_colon is not nothing then
            set wfp_pn_host to text.slice(value, 0, wfp_pn_colon)
            set wfp_pn_port_text to text.slice(value, wfp_pn_colon + 1, wfp_pn_length - wfp_pn_colon - 1)
            set wfp_pn_port to _wfp_validate_port(wfp_pn_port_text)
            if wfp_pn_port is not nothing then
                if _wfp_ipv4_groups(wfp_pn_host) is not nothing then
                    give back {ok: yes, kind: "ip", identifier: wfp_pn_host, ip: wfp_pn_host, port: wfp_pn_port, port_text: wfp_pn_port_text, obfuscated: no, raw: value}
                end
            end
        end
        give back nothing
    end

    to _wfp_is_valid_host(value)
        if not is_text(value) then
            give back no
        end
        set wfp_vh_length to length(value)
        if wfp_vh_length < 1 or wfp_vh_length > wfp_max_host_length then
            give back no
        end
        if not _wfp_is_ascii_text(value) then
            give back no
        end
        if starts_with(value, "[") then
            set wfp_vh_close to text.index_of(value, "]")
            if wfp_vh_close is nothing then
                give back no
            end
            set wfp_vh_inner to text.slice(value, 1, wfp_vh_close - 1)
            if _wfp_ipv6_groups(wfp_vh_inner) is nothing then
                give back no
            end
            set wfp_vh_rest to text.slice(value, wfp_vh_close + 1, wfp_vh_length - wfp_vh_close - 1)
            if wfp_vh_rest is "" then
                give back yes
            end
            if not starts_with(wfp_vh_rest, ":") then
                give back no
            end
            if _wfp_validate_port(text.slice(wfp_vh_rest, 1, length(wfp_vh_rest) - 1)) is nothing then
                give back no
            end
            give back yes
        end
        if validate_ip_literal(value) then
            give back yes
        end
        set wfp_vh_host to value
        set wfp_vh_colon to text.last_index_of(value, ":")
        if wfp_vh_colon is not nothing then
            if _wfp_validate_port(text.slice(value, wfp_vh_colon + 1, wfp_vh_length - wfp_vh_colon - 1)) is nothing then
                give back no
            end
            set wfp_vh_host to text.slice(value, 0, wfp_vh_colon)
        end
        if wfp_vh_host is "" then
            give back no
        end
        if length(wfp_vh_host) > 253 then
            give back no
        end
        if starts_with(wfp_vh_host, ".") or starts_with(wfp_vh_host, "-") then
            give back no
        end
        if ends_with(wfp_vh_host, "-") then
            give back no
        end
        if contains(wfp_vh_host, "..") then
            give back no
        end
        set wfp_vh_labels to split(wfp_vh_host, ".")
        for each wfp_vh_label in wfp_vh_labels
            if length(wfp_vh_label) < 1 or length(wfp_vh_label) > 63 then
                give back no
            end
            if starts_with(wfp_vh_label, "-") or ends_with(wfp_vh_label, "-") then
                give back no
            end
            set wfp_vh_index to 0
            while wfp_vh_index < length(wfp_vh_label)
                set wfp_vh_character to text.slice(wfp_vh_label, wfp_vh_index, 1)
                set wfp_vh_allowed to "abcdefghijklmnopqrstuvwxyz0123456789-_"
                if text.index_of(wfp_vh_allowed, lowercase(wfp_vh_character)) is nothing then
                    give back no
                end
                set wfp_vh_index to wfp_vh_index + 1
            end
        end
        give back yes
    end

    to _wfp_read_quoted(value)
        if not is_text(value) then
            give back nothing
        end
        if not starts_with(value, "\"") then
            give back nothing
        end
        set wfp_rq_length to length(value)
        if not _wfp_is_ascii_text(value) then
            give back nothing
        end
        set wfp_rq_output to []
        set wfp_rq_index to 1
        while wfp_rq_index < wfp_rq_length
            set wfp_rq_character to text.slice(value, wfp_rq_index, 1)
            if wfp_rq_character is "\\" then
                if wfp_rq_index + 1 >= wfp_rq_length then
                    give back nothing
                end
                set wfp_rq_index to wfp_rq_index + 1
                set wfp_rq_escaped to text.slice(value, wfp_rq_index, 1)
                append("wfp_rq_output", wfp_rq_escaped)
            else if wfp_rq_character is "\"" then
                give back {ok: yes, value: text.join(wfp_rq_output, ""), finish: wfp_rq_index + 1}
            else
                append("wfp_rq_output", wfp_rq_character)
            end
            set wfp_rq_index to wfp_rq_index + 1
        end
        give back nothing
    end

    to _wfp_split_quoted(value, separator)
        if not is_text(value) then
            give back nothing
        end
        if not _wfp_is_ascii_text(value) then
            give back nothing
        end
        set wfp_sq_parts to []
        set wfp_sq_current to []
        set wfp_sq_quoted to no
        set wfp_sq_escaped to no
        set wfp_sq_index to 0
        set wfp_sq_length to length(value)
        while wfp_sq_index < wfp_sq_length
            set wfp_sq_character to text.slice(value, wfp_sq_index, 1)
            if wfp_sq_escaped then
                append("wfp_sq_current", wfp_sq_character)
                set wfp_sq_escaped to no
            else if wfp_sq_quoted and wfp_sq_character is "\\" then
                append("wfp_sq_current", wfp_sq_character)
                set wfp_sq_escaped to yes
            else if wfp_sq_character is "\"" then
                set wfp_sq_quoted to not wfp_sq_quoted
                append("wfp_sq_current", wfp_sq_character)
            else if wfp_sq_character is separator and not wfp_sq_quoted then
                append("wfp_sq_parts", text.join(wfp_sq_current, ""))
                set wfp_sq_current to []
            else
                append("wfp_sq_current", wfp_sq_character)
            end
            set wfp_sq_index to wfp_sq_index + 1
        end
        if wfp_sq_quoted or wfp_sq_escaped then
            give back nothing
        end
        append("wfp_sq_parts", text.join(wfp_sq_current, ""))
        give back wfp_sq_parts
    end

    to _wfp_param_value(raw)
        if not is_text(raw) then
            give back nothing
        end
        if length(raw) is 0 then
            give back nothing
        end
        if starts_with(raw, "\"") then
            set wfp_pv_quoted to _wfp_read_quoted(raw)
            if wfp_pv_quoted is nothing then
                give back nothing
            end
            if wfp_pv_quoted.finish is not length(raw) then
                give back nothing
            end
            if length(wfp_pv_quoted.value) is 0 then
                give back nothing
            end
            give back {ok: yes, value: wfp_pv_quoted.value, quoted: yes}
        end
        if contains(raw, "\"") or contains(raw, "\\") then
            give back nothing
        end
        if not _wfp_is_ascii_text(raw) then
            give back nothing
        end
        set wfp_pv_index to 0
        while wfp_pv_index < length(raw)
            set wfp_pv_character to text.slice(raw, wfp_pv_index, 1)
            if text.index_of(" \t", wfp_pv_character) is not nothing then
                give back nothing
            end
            if text.index_of(",;=", wfp_pv_character) is not nothing then
                give back nothing
            end
            set wfp_pv_index to wfp_pv_index + 1
        end
        give back {ok: yes, value: raw, quoted: no}
    end

    to _wfp_split_pair(pair)
        if not is_text(pair) then
            give back nothing
        end
        set wfp_sp_pair to trim(pair)
        if wfp_sp_pair is "" then
            give back nothing
        end
        set wfp_sp_equals to text.index_of(wfp_sp_pair, "=")
        if wfp_sp_equals is nothing then
            give back nothing
        end
        set wfp_sp_name to trim(text.slice(wfp_sp_pair, 0, wfp_sp_equals))
        if not _wfp_is_token(wfp_sp_name) then
            give back nothing
        end
        set wfp_sp_raw to trim(text.slice(wfp_sp_pair, wfp_sp_equals + 1, length(wfp_sp_pair) - wfp_sp_equals - 1))
        set wfp_sp_value to _wfp_param_value(wfp_sp_raw)
        if wfp_sp_value is nothing then
            give back nothing
        end
        give back {ok: yes, name: lowercase(wfp_sp_name), raw: wfp_sp_raw, value: wfp_sp_value.value, quoted: wfp_sp_value.quoted}
    end

    to _wfp_params_record(entries)
        set wfp_pr_names to []
        set wfp_pr_values to []
        for each wfp_pr_entry in entries
            set wfp_pr_names to push(wfp_pr_names, wfp_pr_entry.name)
            set wfp_pr_values to push(wfp_pr_values, wfp_pr_entry.value)
        end
        give back collections.namedtuple(wfp_pr_names, wfp_pr_values)
    end

    to _wfp_node_field(node, key, fallback)
        if node is nothing then
            give back fallback
        end
        if is_record(node) then
            if key is in keys(node) then
                give back collections.field(node, key)
            end
        end
        give back fallback
    end

    to _wfp_port_number_valid(value)
        if not is_number(value) then
            give back no
        end
        if value < 0 or value > 65535 then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end

    to _wfp_node_value_valid(value)
        if not is_text(value) or value is "" then
            give back no
        end
        if not _wfp_is_ascii_text(value) then
            give back no
        end
        if length(value) > wfp_max_node_length then
            give back no
        end
        if _wfp_parse_node(value) is nothing then
            give back no
        end
        give back yes
    end

    to _wfp_node_identifier_valid(value)
        if not is_text(value) or value is "" then
            give back no
        end
        if not _wfp_is_ascii_text(value) then
            give back no
        end
        set wfp_ni_node to _wfp_parse_node(value)
        if wfp_ni_node is nothing then
            give back no
        end
        if wfp_ni_node.identifier is not value then
            give back no
        end
        give back yes
    end

    to _wfp_hop_record_payload(value, depth)
        if depth > wfp_max_depth then
            give back nothing
        end
        if is_text(value) then
            give back length(value)
        end
        if is_record(value) then
            set wfp_hp_total to 0
            for each wfp_hp_key in keys(value)
                if is_text(wfp_hp_key) then
                    set wfp_hp_total to wfp_hp_total + length(wfp_hp_key)
                    set wfp_hp_child to _wfp_hop_record_payload(collections.field(value, wfp_hp_key), depth + 1)
                    if wfp_hp_child is nothing then
                        give back nothing
                    end
                    set wfp_hp_total to wfp_hp_total + wfp_hp_child
                    if wfp_hp_total > wfp_max_header_length then
                        give back wfp_hp_total
                    end
                else
                    give back nothing
                end
            end
            give back wfp_hp_total
        end
        if is_list(value) then
            set wfp_hp_total to 0
            for each wfp_hp_item in value
                set wfp_hp_child to _wfp_hop_record_payload(wfp_hp_item, depth + 1)
                if wfp_hp_child is nothing then
                    give back nothing
                end
                set wfp_hp_total to wfp_hp_total + wfp_hp_child
                if wfp_hp_total > wfp_max_header_length then
                    give back wfp_hp_total
                end
            end
            give back wfp_hp_total
        end
        give back 0
    end

    to _wfp_hop_record_text_field(record, name, allow_empty)
        set wfp_htf_lookup to _wfp_lookup_record(record, [name])
        if wfp_htf_lookup.ambiguous then
            give back {ok: no, present: no, value: nothing}
        end
        if not wfp_htf_lookup.found or wfp_htf_lookup.value is nothing then
            give back {ok: yes, present: no, value: nothing}
        end
        if not is_text(wfp_htf_lookup.value) then
            give back {ok: no, present: yes, value: nothing}
        end
        if length(wfp_htf_lookup.value) > wfp_max_header_length then
            give back {ok: no, present: yes, value: nothing}
        end
        if not _wfp_is_ascii_text(wfp_htf_lookup.value) then
            give back {ok: no, present: yes, value: nothing}
        end
        if not allow_empty and wfp_htf_lookup.value is "" then
            give back {ok: no, present: yes, value: nothing}
        end
        give back {ok: yes, present: yes, value: wfp_htf_lookup.value}
    end

    to _wfp_ip_equal(left, right)
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if length(left) is 0 or length(right) is 0 then
            give back no
        end
        if length(left) > 64 or length(right) > 64 then
            give back no
        end
        if not _wfp_is_ascii_text(left) or not _wfp_is_ascii_text(right) then
            give back no
        end
        set wfp_ie_left_v6 to contains(left, ":")
        set wfp_ie_right_v6 to contains(right, ":")
        if wfp_ie_left_v6 and wfp_ie_right_v6 then
            set wfp_ie_left_groups to _wfp_ipv6_groups(left)
            set wfp_ie_right_groups to _wfp_ipv6_groups(right)
            if wfp_ie_left_groups is nothing or wfp_ie_right_groups is nothing then
                give back no
            end
            if length(wfp_ie_left_groups) is not 8 or length(wfp_ie_right_groups) is not 8 then
                give back no
            end
            set wfp_ie_left_mapped to _wfp_ipv4_mapped_groups(wfp_ie_left_groups)
            set wfp_ie_right_mapped to _wfp_ipv4_mapped_groups(wfp_ie_right_groups)
            if wfp_ie_left_mapped is not nothing or wfp_ie_right_mapped is not nothing then
                if wfp_ie_left_mapped is nothing or wfp_ie_right_mapped is nothing then
                    give back no
                end
                if _wfp_ipv4_int(wfp_ie_left_mapped) is _wfp_ipv4_int(wfp_ie_right_mapped) then
                    give back yes
                end
                give back no
            end
            set wfp_ie_index to 0
            while wfp_ie_index < 8
                if wfp_ie_left_groups[wfp_ie_index] is not wfp_ie_right_groups[wfp_ie_index] then
                    give back no
                end
                set wfp_ie_index to wfp_ie_index + 1
            end
            give back yes
        end
        if wfp_ie_left_v6 is not wfp_ie_right_v6 then
            set wfp_ie_v6_text to left
            set wfp_ie_v4_text to right
            if wfp_ie_right_v6 then
                set wfp_ie_v6_text to right
                set wfp_ie_v4_text to left
            end
            set wfp_ie_v6_groups to _wfp_ipv6_groups(wfp_ie_v6_text)
            if wfp_ie_v6_groups is nothing then
                give back no
            end
            set wfp_ie_v6_mapped to _wfp_ipv4_mapped_groups(wfp_ie_v6_groups)
            if wfp_ie_v6_mapped is nothing then
                give back no
            end
            set wfp_ie_v4_groups to _wfp_ipv4_groups(wfp_ie_v4_text)
            if wfp_ie_v4_groups is nothing then
                give back no
            end
            if _wfp_ipv4_int(wfp_ie_v6_mapped) is _wfp_ipv4_int(wfp_ie_v4_groups) then
                give back yes
            end
            give back no
        end
        set wfp_ie_left4 to _wfp_ipv4_groups(left)
        set wfp_ie_right4 to _wfp_ipv4_groups(right)
        if wfp_ie_left4 is nothing or wfp_ie_right4 is nothing then
            give back no
        end
        if _wfp_ipv4_int(wfp_ie_left4) is _wfp_ipv4_int(wfp_ie_right4) then
            give back yes
        end
        give back no
    end

    to _wfp_ipv4_mapped_groups(groups)
        if not is_list(groups) or length(groups) is not 8 then
            give back nothing
        end
        set wfp_im_index to 0
        while wfp_im_index < 5
            if groups[wfp_im_index] is not 0 then
                give back nothing
            end
            set wfp_im_index to wfp_im_index + 1
        end
        if groups[5] is not 65535 then
            give back nothing
        end
        give back [math.floor(groups[6] / 256), groups[6] % 256, math.floor(groups[7] / 256), groups[7] % 256]
    end

    to _wfp_identifier_same(left, right)
        if left is right then
            give back yes
        end
        if lowercase(left) is "unknown" and lowercase(right) is "unknown" then
            give back yes
        end
        if validate_ip_literal(left) and validate_ip_literal(right) then
            if _wfp_ip_equal(left, right) then
                give back yes
            end
        end
        give back no
    end

    to _wfp_hop_identity_consistent(identifiers)
        if length(identifiers) < 2 then
            give back yes
        end
        set wfp_hic_first to identifiers[0]
        set wfp_hic_index to 1
        while wfp_hic_index < length(identifiers)
            if not _wfp_identifier_same(wfp_hic_first, identifiers[wfp_hic_index]) then
                give back no
            end
            set wfp_hic_index to wfp_hic_index + 1
        end
        give back yes
    end

    to _wfp_hop_record_valid(record)
        if not is_record(record) then
            give back no
        end
        set wfp_hv_request_keys to ["forwarded", "x-forwarded-for", "x-forwarded-proto", "x-forwarded-host", "headers", "chain", "hops"]
        if _wfp_record_has_key(record, wfp_hv_request_keys) then
            give back no
        end
        set wfp_hv_hop_keys to ["identifier", "for", "for_raw", "for_value", "for_ip", "by", "by_raw", "by_ip", "kind", "params", "port", "port_number", "port_text", "for_port", "for_port_number", "for_port_text", "by_port", "ip", "address", "obfuscated", "valid", "host", "proto"]
        if not _wfp_record_has_key(record, wfp_hv_hop_keys) then
            give back no
        end
        set wfp_hv_payload to _wfp_hop_record_payload(record, 0)
        if wfp_hv_payload is nothing or wfp_hv_payload > wfp_max_header_length then
            give back no
        end
        for each wfp_hv_key in keys(record)
            if not is_text(wfp_hv_key) then
                give back no
            end
            if not _wfp_is_ascii_text(wfp_hv_key) then
                give back no
            end
        end
        set wfp_hv_for_ids to []
        set wfp_hv_by_ids to []
        set wfp_hv_node_fields to ["for", "for_raw", "by", "by_raw"]
        for each wfp_hv_name in wfp_hv_node_fields
            set wfp_hv_field to _wfp_hop_record_text_field(record, wfp_hv_name, yes)
            if not wfp_hv_field.ok then
                give back no
            end
            if wfp_hv_field.present and wfp_hv_field.value is not "" then
                if not _wfp_node_value_valid(wfp_hv_field.value) then
                    give back no
                end
                set wfp_hv_node to _wfp_parse_node(wfp_hv_field.value)
                if wfp_hv_node.kind is "unknown" or wfp_hv_node.kind is "obfuscated" or wfp_hv_node.identifier is not "" then
                    if starts_with(wfp_hv_name, "by") then
                        if wfp_hv_node.identifier is not "" then
                            set wfp_hv_by_ids to push(wfp_hv_by_ids, wfp_hv_node.identifier)
                        end
                    else
                        if wfp_hv_node.identifier is not "" then
                            set wfp_hv_for_ids to push(wfp_hv_for_ids, wfp_hv_node.identifier)
                        end
                    end
                end
            end
        end
        set wfp_hv_identifier_fields to ["identifier", "for_value"]
        for each wfp_hv_name in wfp_hv_identifier_fields
            set wfp_hv_field to _wfp_hop_record_text_field(record, wfp_hv_name, yes)
            if not wfp_hv_field.ok then
                give back no
            end
            if wfp_hv_field.present and wfp_hv_field.value is not "" then
                if not _wfp_node_identifier_valid(wfp_hv_field.value) then
                    give back no
                end
                set wfp_hv_for_ids to push(wfp_hv_for_ids, wfp_hv_field.value)
            end
        end
        set wfp_hv_ip_fields to ["for_ip", "by_ip", "ip", "address"]
        for each wfp_hv_name in wfp_hv_ip_fields
            set wfp_hv_field to _wfp_hop_record_text_field(record, wfp_hv_name, yes)
            if not wfp_hv_field.ok then
                give back no
            end
            if wfp_hv_field.present and wfp_hv_field.value is not "" then
                if not validate_ip_literal(wfp_hv_field.value) then
                    give back no
                end
                if wfp_hv_name is "by_ip" then
                    set wfp_hv_by_ids to push(wfp_hv_by_ids, wfp_hv_field.value)
                else
                    set wfp_hv_for_ids to push(wfp_hv_for_ids, wfp_hv_field.value)
                end
            end
        end
        if not _wfp_hop_identity_consistent(wfp_hv_for_ids) then
            give back no
        end
        if not _wfp_hop_identity_consistent(wfp_hv_by_ids) then
            give back no
        end
        set wfp_hv_kind_field to _wfp_hop_record_text_field(record, "kind", yes)
        if not wfp_hv_kind_field.ok then
            give back no
        end
        if wfp_hv_kind_field.present and wfp_hv_kind_field.value is not "" then
            if not (lowercase(wfp_hv_kind_field.value) is in ["ip", "obfuscated", "unknown"]) then
                give back no
            end
        end
        set wfp_hv_host_field to _wfp_hop_record_text_field(record, "host", yes)
        if not wfp_hv_host_field.ok then
            give back no
        end
        if wfp_hv_host_field.present and wfp_hv_host_field.value is not "" then
            if not _wfp_is_valid_host(wfp_hv_host_field.value) then
                give back no
            end
        end
        set wfp_hv_proto_field to _wfp_hop_record_text_field(record, "proto", yes)
        if not wfp_hv_proto_field.ok then
            give back no
        end
        if wfp_hv_proto_field.present and wfp_hv_proto_field.value is not "" then
            if not _wfp_is_token(wfp_hv_proto_field.value) then
                give back no
            end
        end
        set wfp_hv_port_text_fields to ["port_text", "for_port_text"]
        for each wfp_hv_name in wfp_hv_port_text_fields
            set wfp_hv_field to _wfp_hop_record_text_field(record, wfp_hv_name, no)
            if not wfp_hv_field.ok then
                give back no
            end
            if wfp_hv_field.present then
                if _wfp_validate_port(wfp_hv_field.value) is nothing then
                    give back no
                end
            end
        end
        set wfp_hv_port_number_fields to ["port", "port_number", "for_port", "for_port_number", "by_port"]
        set wfp_hv_for_port_values to []
        for each wfp_hv_name in wfp_hv_port_number_fields
            set wfp_hv_lookup to _wfp_lookup_record(record, [wfp_hv_name])
            if wfp_hv_lookup.ambiguous then
                give back no
            end
            if wfp_hv_lookup.found and wfp_hv_lookup.value is not nothing then
                if not _wfp_port_number_valid(wfp_hv_lookup.value) then
                    give back no
                end
                if wfp_hv_name is not "by_port" then
                    set wfp_hv_for_port_values to push(wfp_hv_for_port_values, wfp_hv_lookup.value)
                end
            end
        end
        if length(wfp_hv_for_port_values) > 1 then
            set wfp_hv_port_index to 1
            while wfp_hv_port_index < length(wfp_hv_for_port_values)
                if wfp_hv_for_port_values[wfp_hv_port_index] is not wfp_hv_for_port_values[0] then
                    give back no
                end
                set wfp_hv_port_index to wfp_hv_port_index + 1
            end
        end
        give back yes
    end

    to _wfp_hop_record(for_node, by_node, host, protocol, entries)
        set wfp_hr_for_raw to _wfp_node_field(for_node, "raw", "")
        set wfp_hr_for_value to _wfp_node_field(for_node, "identifier", "")
        set wfp_hr_for_ip to _wfp_node_field(for_node, "ip", "")
        set wfp_hr_for_port to _wfp_node_field(for_node, "port", nothing)
        set wfp_hr_for_port_text to _wfp_node_field(for_node, "port_text", nothing)
        set wfp_hr_obfuscated to _wfp_node_field(for_node, "obfuscated", no)
        set wfp_hr_kind to _wfp_node_field(for_node, "kind", "")
        set wfp_hr_by_raw to _wfp_node_field(by_node, "raw", "")
        set wfp_hr_by_ip to _wfp_node_field(by_node, "ip", "")
        set wfp_hr_by_port to _wfp_node_field(by_node, "port", nothing)
        set wfp_hr_names to ["for", "for_raw", "for_value", "for_ip", "for_port", "for_port_number", "for_port_text", "identifier", "ip", "address", "port", "port_number", "port_text", "obfuscated", "kind", "by", "by_ip", "by_port", "host", "proto", "params", "valid"]
        set wfp_hr_values to [wfp_hr_for_raw, wfp_hr_for_raw, wfp_hr_for_value, wfp_hr_for_ip, wfp_hr_for_port, wfp_hr_for_port, wfp_hr_for_port_text, wfp_hr_for_value, wfp_hr_for_ip, wfp_hr_for_ip, wfp_hr_for_port, wfp_hr_for_port, wfp_hr_for_port_text, wfp_hr_obfuscated, wfp_hr_kind, wfp_hr_by_raw, wfp_hr_by_ip, wfp_hr_by_port, host, protocol, _wfp_params_record(entries), yes]
        give back collections.namedtuple(wfp_hr_names, wfp_hr_values)
    end

    to _wfp_hop_identifier(hop)
        if is_text(hop) then
            if hop is "" then
                give back nothing
            end
            give back hop
        end
        if not is_record(hop) then
            give back nothing
        end
        set wfp_hi_identifier to _wfp_field(hop, "identifier", nothing)
        if is_text(wfp_hi_identifier) and wfp_hi_identifier is not "" then
            return wfp_hi_identifier
        end
        set wfp_hi_value to _wfp_field(hop, "for_value", nothing)
        if is_text(wfp_hi_value) and wfp_hi_value is not "" then
            return wfp_hi_value
        end
        set wfp_hi_ip to _wfp_field(hop, "for_ip", nothing)
        if is_text(wfp_hi_ip) and wfp_hi_ip is not "" then
            return wfp_hi_ip
        end
        set wfp_hi_for to _wfp_field(hop, "for", nothing)
        if is_text(wfp_hi_for) and wfp_hi_for is not "" then
            return wfp_hi_for
        end
        give back nothing
    end

    to _wfp_strip_label(value, wanted)
        set wfp_sl_text to trim(value)
        set wfp_sl_colon to text.index_of(wfp_sl_text, ":")
        if wfp_sl_colon is not nothing then
            set wfp_sl_label to lowercase(trim(text.slice(wfp_sl_text, 0, wfp_sl_colon)))
            if wfp_sl_label is wanted then
                give back trim(text.slice(wfp_sl_text, wfp_sl_colon + 1, length(wfp_sl_text) - wfp_sl_colon - 1))
            end
        end
        give back wfp_sl_text
    end

    to _wfp_xff_parse_text(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > wfp_max_header_length then
            give back nothing
        end
        if not _wfp_is_ascii_text(value) then
            give back nothing
        end
        set wfp_xh_text to _wfp_strip_label(value, "x-forwarded-for")
        if wfp_xh_text is "" then
            give back nothing
        end
        set wfp_xh_parts to _wfp_split_quoted(wfp_xh_text, ",")
        if wfp_xh_parts is nothing then
            give back nothing
        end
        if length(wfp_xh_parts) > wfp_max_hops then
            give back nothing
        end
        set wfp_xh_hops to []
        for each wfp_xh_part in wfp_xh_parts
            set wfp_xh_element to trim(wfp_xh_part)
            if wfp_xh_element is "" then
                give back nothing
            end
            if starts_with(wfp_xh_element, "\"") then
                set wfp_xh_quoted to _wfp_read_quoted(wfp_xh_element)
                if wfp_xh_quoted is nothing then
                    give back nothing
                end
                if wfp_xh_quoted.finish is not length(wfp_xh_element) then
                    give back nothing
                end
                set wfp_xh_element to wfp_xh_quoted.value
            end
            set wfp_xh_node to _wfp_parse_node(wfp_xh_element)
            if wfp_xh_node is nothing then
                give back nothing
            end
            set wfp_xh_hops to push(wfp_xh_hops, _wfp_hop_record(wfp_xh_node, nothing, "", "", [{name: "for", value: wfp_xh_node.identifier}]))
        end
        give back wfp_xh_hops
    end

    to _wfp_xff_collect(value, depth)
        set wfp_xc_stack to [{value: value, depth: depth}]
        set wfp_xc_items to []
        set wfp_xc_length to 0
        while length(wfp_xc_stack) > 0
            set wfp_xc_entry to wfp_xc_stack[length(wfp_xc_stack) - 1]
            set wfp_xc_stack to take(wfp_xc_stack, length(wfp_xc_stack) - 1)
            if wfp_xc_entry.depth > wfp_max_depth then
                give back nothing
            end
            set wfp_xc_current to wfp_xc_entry.value
            if is_list(wfp_xc_current) then
                if length(wfp_xc_current) is 0 or length(wfp_xc_current) > wfp_max_hops then
                    give back nothing
                end
                set wfp_xc_child_index to length(wfp_xc_current) - 1
                while wfp_xc_child_index >= 0
                    set wfp_xc_stack to push(wfp_xc_stack, {value: wfp_xc_current[wfp_xc_child_index], depth: wfp_xc_entry.depth + 1})
                    set wfp_xc_child_index to wfp_xc_child_index - 1
                end
            else if is_record(wfp_xc_current) then
                set wfp_xc_lookup to _wfp_lookup_record(wfp_xc_current, ["x_forwarded_for", "x-forwarded-for", "X-Forwarded-For"])
                if wfp_xc_lookup.ambiguous or not wfp_xc_lookup.found or wfp_xc_lookup.value is nothing then
                    give back nothing
                end
                set wfp_xc_stack to push(wfp_xc_stack, {value: wfp_xc_lookup.value, depth: wfp_xc_entry.depth + 1})
            else if is_text(wfp_xc_current) then
                if length(wfp_xc_current) is 0 or length(wfp_xc_current) > wfp_max_header_length then
                    give back nothing
                end
                set wfp_xc_hops to _wfp_xff_parse_text(wfp_xc_current)
                if wfp_xc_hops is nothing then
                    give back nothing
                end
                if length(wfp_xc_current) > wfp_max_header_length - wfp_xc_length then
                    give back nothing
                end
                set wfp_xc_length to wfp_xc_length + length(wfp_xc_current)
                if length(wfp_xc_items) + length(wfp_xc_hops) > wfp_max_hops then
                    give back nothing
                end
                for each wfp_xc_hop in wfp_xc_hops
                    set wfp_xc_items to push(wfp_xc_items, wfp_xc_hop)
                end
            else
                give back nothing
            end
        end
        give back {hops: wfp_xc_items, length: wfp_xc_length}
    end

    to _wfp_xff_hops(value)
        set wfp_xh_result to _wfp_xff_collect(value, 0)
        if wfp_xh_result is nothing then
            give back nothing
        end
        give back wfp_xh_result.hops
    end

    to _wfp_parse_forwarded_text(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > wfp_max_header_length then
            give back nothing
        end
        if not _wfp_is_ascii_text(value) then
            give back nothing
        end
        set wfp_pf_text to _wfp_strip_label(value, "forwarded")
        if wfp_pf_text is "" then
            give back nothing
        end
        set wfp_pf_hops_text to _wfp_split_quoted(wfp_pf_text, ",")
        if wfp_pf_hops_text is nothing then
            give back nothing
        end
        if length(wfp_pf_hops_text) > wfp_max_hops then
            give back nothing
        end
        set wfp_pf_hops to []
        for each wfp_pf_hop_text in wfp_pf_hops_text
            set wfp_pf_hop_trimmed to trim(wfp_pf_hop_text)
            if wfp_pf_hop_trimmed is "" then
                give back nothing
            end
            set wfp_pf_pairs_text to _wfp_split_quoted(wfp_pf_hop_trimmed, ";")
            if wfp_pf_pairs_text is nothing then
                give back nothing
            end
            if length(wfp_pf_pairs_text) > wfp_max_params then
                give back nothing
            end
            set wfp_pf_entries to []
            set wfp_pf_names_seen to []
            set wfp_pf_for_node to nothing
            set wfp_pf_by_node to nothing
            set wfp_pf_host to ""
            set wfp_pf_proto to ""
            for each wfp_pf_pair_text in wfp_pf_pairs_text
                set wfp_pf_pair to _wfp_split_pair(wfp_pf_pair_text)
                if wfp_pf_pair is nothing then
                    give back nothing
                end
                if wfp_pf_pair.name is in wfp_pf_names_seen then
                    give back nothing
                end
                set wfp_pf_names_seen to push(wfp_pf_names_seen, wfp_pf_pair.name)
                if wfp_pf_pair.name is "for" then
                    set wfp_pf_for_node to _wfp_parse_node(wfp_pf_pair.value)
                    if wfp_pf_for_node is nothing then
                        give back nothing
                    end
                else if wfp_pf_pair.name is "by" then
                    set wfp_pf_by_node to _wfp_parse_node(wfp_pf_pair.value)
                    if wfp_pf_by_node is nothing then
                        give back nothing
                    end
                else if wfp_pf_pair.name is "host" then
                    if not _wfp_is_valid_host(wfp_pf_pair.value) then
                        give back nothing
                    end
                    set wfp_pf_host to wfp_pf_pair.value
                else if wfp_pf_pair.name is "proto" then
                    if not _wfp_is_token(wfp_pf_pair.value) then
                        give back nothing
                    end
                    set wfp_pf_proto to wfp_pf_pair.value
                end
                set wfp_pf_entries to push(wfp_pf_entries, {name: wfp_pf_pair.name, value: wfp_pf_pair.value})
            end
            set wfp_pf_hops to push(wfp_pf_hops, _wfp_hop_record(wfp_pf_for_node, wfp_pf_by_node, wfp_pf_host, wfp_pf_proto, wfp_pf_entries))
        end
        give back wfp_pf_hops
    end

    to _wfp_parse_forwarded_value(value, depth)
        set wfp_pf_current to value
        set wfp_pf_depth to depth
        while is_record(wfp_pf_current)
            if wfp_pf_depth > wfp_max_depth then
                give back nothing
            end
            set wfp_pf_lookup to _wfp_lookup_record(wfp_pf_current, ["forwarded", "Forwarded"])
            if wfp_pf_lookup.ambiguous or not wfp_pf_lookup.found or wfp_pf_lookup.value is nothing then
                give back nothing
            end
            set wfp_pf_current to wfp_pf_lookup.value
            set wfp_pf_depth to wfp_pf_depth + 1
        end
        if wfp_pf_depth > wfp_max_depth then
            give back nothing
        end
        if is_list(wfp_pf_current) then
            if length(wfp_pf_current) is 0 then
                give back nothing
            end
            if is_record(wfp_pf_current[0]) then
                if length(wfp_pf_current) > wfp_max_hops then
                    give back nothing
                end
                set wfp_pf_record_length to 0
                for each wfp_pf_record_hop in wfp_pf_current
                    if not _wfp_hop_record_valid(wfp_pf_record_hop) then
                        give back nothing
                    end
                    set wfp_pf_record_payload to _wfp_hop_record_payload(wfp_pf_record_hop, 0)
                    if wfp_pf_record_payload is nothing then
                        give back nothing
                    end
                    if wfp_pf_record_payload > wfp_max_header_length - wfp_pf_record_length then
                        give back nothing
                    end
                    set wfp_pf_record_length to wfp_pf_record_length + wfp_pf_record_payload
                end
                give back wfp_pf_current
            end
            set wfp_pf_list_hops to []
            set wfp_pf_list_length to 0
            for each wfp_pf_list_item in wfp_pf_current
                if not is_text(wfp_pf_list_item) then
                    give back nothing
                end
                set wfp_pf_list_length to wfp_pf_list_length + length(wfp_pf_list_item)
                if wfp_pf_list_length > wfp_max_header_length then
                    give back nothing
                end
                set wfp_pf_list_part to _wfp_parse_forwarded_text(wfp_pf_list_item)
                if wfp_pf_list_part is nothing then
                    give back nothing
                end
                if length(wfp_pf_list_hops) + length(wfp_pf_list_part) > wfp_max_hops then
                    give back nothing
                end
                for each wfp_pf_list_hop in wfp_pf_list_part
                    set wfp_pf_list_hops to push(wfp_pf_list_hops, wfp_pf_list_hop)
                end
            end
            give back wfp_pf_list_hops
        end
        if not is_text(wfp_pf_current) then
            give back nothing
        end
        give back _wfp_parse_forwarded_text(wfp_pf_current)
    end

    to parse_forwarded(value)
        give back _wfp_parse_forwarded_value(value, 0)
    end

    to parse_x_forwarded_for(value)
        set wfp_xp_hops to _wfp_xff_hops(value)
        if wfp_xp_hops is nothing then
            give back nothing
        end
        set wfp_xp_result to []
        for each wfp_xp_hop in wfp_xp_hops
            set wfp_xp_identifier to _wfp_hop_identifier(wfp_xp_hop)
            if wfp_xp_identifier is nothing or wfp_xp_identifier is "" then
                give back nothing
            end
            set wfp_xp_result to push(wfp_xp_result, wfp_xp_identifier)
        end
        give back wfp_xp_result
    end

    to _wfp_x_forwarded_parse_text(value, header_name, kind)
        if not is_text(value) then
            give back nothing
        end
        if length(value) is 0 or length(value) > wfp_max_header_length then
            give back nothing
        end
        if not _wfp_is_ascii_text(value) then
            give back nothing
        end
        set wfp_xl_text to _wfp_strip_label(value, header_name)
        if wfp_xl_text is "" then
            give back nothing
        end
        set wfp_xl_parts to _wfp_split_quoted(wfp_xl_text, ",")
        if wfp_xl_parts is nothing then
            give back nothing
        end
        if length(wfp_xl_parts) > wfp_max_hops then
            give back nothing
        end
        set wfp_xl_result to []
        for each wfp_xl_part in wfp_xl_parts
            set wfp_xl_element to trim(wfp_xl_part)
            if wfp_xl_element is "" then
                give back nothing
            end
            if starts_with(wfp_xl_element, "\"") then
                set wfp_xl_quoted to _wfp_read_quoted(wfp_xl_element)
                if wfp_xl_quoted is nothing then
                    give back nothing
                end
                if wfp_xl_quoted.finish is not length(wfp_xl_element) then
                    give back nothing
                end
                set wfp_xl_element to wfp_xl_quoted.value
            end
            if kind is "proto" then
                if not _wfp_is_token(wfp_xl_element) then
                    give back nothing
                end
            else
                if not _wfp_is_valid_host(wfp_xl_element) then
                    give back nothing
                end
            end
            set wfp_xl_result to push(wfp_xl_result, wfp_xl_element)
        end
        give back wfp_xl_result
    end

    to _wfp_x_forwarded_collect(value, header_name, kind, depth)
        set wfp_xc_stack to [{value: value, depth: depth}]
        set wfp_xc_items to []
        set wfp_xc_length to 0
        while length(wfp_xc_stack) > 0
            set wfp_xc_entry to wfp_xc_stack[length(wfp_xc_stack) - 1]
            set wfp_xc_stack to take(wfp_xc_stack, length(wfp_xc_stack) - 1)
            if wfp_xc_entry.depth > wfp_max_depth then
                give back nothing
            end
            set wfp_xc_current to wfp_xc_entry.value
            if is_list(wfp_xc_current) then
                if length(wfp_xc_current) is 0 or length(wfp_xc_current) > wfp_max_hops then
                    give back nothing
                end
                set wfp_xc_child_index to length(wfp_xc_current) - 1
                while wfp_xc_child_index >= 0
                    set wfp_xc_stack to push(wfp_xc_stack, {value: wfp_xc_current[wfp_xc_child_index], depth: wfp_xc_entry.depth + 1})
                    set wfp_xc_child_index to wfp_xc_child_index - 1
                end
            else if is_record(wfp_xc_current) then
                set wfp_xc_lookup to _wfp_lookup_record(wfp_xc_current, [header_name, "x-forwarded-" + kind, "x_forwarded_" + kind])
                if wfp_xc_lookup.ambiguous or not wfp_xc_lookup.found or wfp_xc_lookup.value is nothing then
                    give back nothing
                end
                set wfp_xc_stack to push(wfp_xc_stack, {value: wfp_xc_lookup.value, depth: wfp_xc_entry.depth + 1})
            else if is_text(wfp_xc_current) then
                if length(wfp_xc_current) is 0 or length(wfp_xc_current) > wfp_max_header_length then
                    give back nothing
                end
                set wfp_xc_items_text to _wfp_x_forwarded_parse_text(wfp_xc_current, header_name, kind)
                if wfp_xc_items_text is nothing then
                    give back nothing
                end
                if length(wfp_xc_current) > wfp_max_header_length - wfp_xc_length then
                    give back nothing
                end
                set wfp_xc_length to wfp_xc_length + length(wfp_xc_current)
                if length(wfp_xc_items) + length(wfp_xc_items_text) > wfp_max_hops then
                    give back nothing
                end
                for each wfp_xc_parsed_item in wfp_xc_items_text
                    set wfp_xc_items to push(wfp_xc_items, wfp_xc_parsed_item)
                end
            else
                give back nothing
            end
        end
        give back {items: wfp_xc_items, length: wfp_xc_length}
    end

    to _wfp_x_forwarded_list(value, header_name, kind)
        set wfp_xl_collected to _wfp_x_forwarded_collect(value, header_name, kind, 0)
        if wfp_xl_collected is nothing then
            give back nothing
        end
        give back wfp_xl_collected.items
    end

    to parse_x_forwarded_proto(value)
        give back _wfp_x_forwarded_list(value, "x-forwarded-proto", "proto")
    end

    to parse_x_forwarded_host(value)
        give back _wfp_x_forwarded_list(value, "x-forwarded-host", "host")
    end

    to _wfp_source_hops_collect(source, depth)
        set wfp_sc_stack to [{value: source, depth: depth}]
        set wfp_sc_items to []
        set wfp_sc_length to 0
        while length(wfp_sc_stack) > 0
            set wfp_sc_entry to wfp_sc_stack[length(wfp_sc_stack) - 1]
            set wfp_sc_stack to take(wfp_sc_stack, length(wfp_sc_stack) - 1)
            if wfp_sc_entry.depth > wfp_max_depth then
                give back nothing
            end
            set wfp_sc_current to wfp_sc_entry.value
            if is_list(wfp_sc_current) then
                if length(wfp_sc_current) is 0 or length(wfp_sc_current) > wfp_max_hops then
                    give back nothing
                end
                set wfp_sc_child_index to length(wfp_sc_current) - 1
                while wfp_sc_child_index >= 0
                    set wfp_sc_stack to push(wfp_sc_stack, {value: wfp_sc_current[wfp_sc_child_index], depth: wfp_sc_entry.depth + 1})
                    set wfp_sc_child_index to wfp_sc_child_index - 1
                end
            else if is_record(wfp_sc_current) then
                set wfp_sc_hop_keys to ["identifier", "for", "for_raw", "for_value", "for_ip", "by", "by_raw", "by_ip", "kind", "params", "port", "port_number", "port_text", "host", "proto"]
                set wfp_sc_header_keys to ["forwarded", "x-forwarded-for", "x-forwarded-proto", "x-forwarded-host", "headers", "chain", "hops"]
                set wfp_sc_has_hop to _wfp_record_has_key(wfp_sc_current, wfp_sc_hop_keys)
                set wfp_sc_has_header to _wfp_record_has_key(wfp_sc_current, wfp_sc_header_keys)
                if wfp_sc_has_hop and wfp_sc_has_header then
                    give back nothing
                end
                if wfp_sc_has_hop then
                    if not _wfp_hop_record_valid(wfp_sc_current) then
                        give back nothing
                    end
                    set wfp_sc_hop_payload to _wfp_hop_record_payload(wfp_sc_current, 0)
                    if wfp_sc_hop_payload is nothing or wfp_sc_hop_payload > wfp_max_header_length - wfp_sc_length then
                        give back nothing
                    end
                    set wfp_sc_length to wfp_sc_length + wfp_sc_hop_payload
                    if length(wfp_sc_items) + 1 > wfp_max_hops then
                        give back nothing
                    end
                    set wfp_sc_items to push(wfp_sc_items, wfp_sc_current)
                else
                    set wfp_sc_lookup to _wfp_lookup_record(wfp_sc_current, ["forwarded", "Forwarded"])
                    if wfp_sc_lookup.ambiguous then
                        give back nothing
                    end
                    if wfp_sc_lookup.found then
                        if wfp_sc_lookup.value is nothing then
                            give back nothing
                        end
                        set wfp_sc_stack to push(wfp_sc_stack, {value: wfp_sc_lookup.value, depth: wfp_sc_entry.depth + 1})
                    else
                        set wfp_sc_xff_lookup to _wfp_lookup_record(wfp_sc_current, ["x_forwarded_for", "x-forwarded-for", "X-Forwarded-For", "x_forwarded_for_header"])
                        if wfp_sc_xff_lookup.ambiguous then
                            give back nothing
                        end
                        if wfp_sc_xff_lookup.found then
                            if wfp_sc_xff_lookup.value is nothing then
                                give back nothing
                            end
                            set wfp_sc_stack to push(wfp_sc_stack, {value: wfp_sc_xff_lookup.value, depth: wfp_sc_entry.depth + 1})
                        else
                            set wfp_sc_headers_lookup to _wfp_lookup_record(wfp_sc_current, ["headers", "Headers"])
                            if wfp_sc_headers_lookup.ambiguous then
                                give back nothing
                            end
                            if wfp_sc_headers_lookup.found then
                                if wfp_sc_headers_lookup.value is nothing then
                                    give back nothing
                                end
                                set wfp_sc_stack to push(wfp_sc_stack, {value: wfp_sc_headers_lookup.value, depth: wfp_sc_entry.depth + 1})
                            else
                                set wfp_sc_chain_lookup to _wfp_lookup_record(wfp_sc_current, ["chain", "hops"])
                                if wfp_sc_chain_lookup.ambiguous then
                                    give back nothing
                                end
                                if wfp_sc_chain_lookup.found then
                                    if wfp_sc_chain_lookup.value is nothing then
                                        give back nothing
                                    end
                                    set wfp_sc_stack to push(wfp_sc_stack, {value: wfp_sc_chain_lookup.value, depth: wfp_sc_entry.depth + 1})
                                else
                                    give back nothing
                                end
                            end
                        end
                    end
                end
            else if is_text(wfp_sc_current) then
                set wfp_sh_text to trim(wfp_sc_current)
                if wfp_sh_text is "" then
                    give back nothing
                end
                if length(wfp_sh_text) > wfp_max_header_length then
                    give back nothing
                end
                if not _wfp_is_ascii_text(wfp_sh_text) then
                    give back nothing
                end
                set wfp_sh_lower to lowercase(wfp_sh_text)
                set wfp_sh_leaf to nothing
                if starts_with(wfp_sh_lower, "forwarded:") then
                    set wfp_sh_hops to _wfp_parse_forwarded_text(wfp_sh_text)
                    if wfp_sh_hops is nothing then
                        give back nothing
                    end
                    set wfp_sh_leaf to {hops: wfp_sh_hops, length: length(wfp_sh_text)}
                else if starts_with(wfp_sh_lower, "x-forwarded-for:") then
                    set wfp_sh_leaf to _wfp_xff_collect(wfp_sh_text, wfp_sc_entry.depth + 1)
                else if contains(wfp_sh_text, "=") then
                    set wfp_sh_hops to _wfp_parse_forwarded_text(wfp_sh_text)
                    if wfp_sh_hops is nothing then
                        give back nothing
                    end
                    set wfp_sh_leaf to {hops: wfp_sh_hops, length: length(wfp_sh_text)}
                else
                    set wfp_sh_leaf to _wfp_xff_collect(wfp_sh_text, wfp_sc_entry.depth + 1)
                end
                if wfp_sh_leaf is nothing then
                    give back nothing
                end
                if wfp_sh_leaf.length > wfp_max_header_length - wfp_sc_length then
                    give back nothing
                end
                set wfp_sc_length to wfp_sc_length + wfp_sh_leaf.length
                if length(wfp_sc_items) + length(wfp_sh_leaf.hops) > wfp_max_hops then
                    give back nothing
                end
                for each wfp_sh_leaf_hop in wfp_sh_leaf.hops
                    set wfp_sc_items to push(wfp_sc_items, wfp_sh_leaf_hop)
                end
            else
                give back nothing
            end
        end
        give back {hops: wfp_sc_items, length: wfp_sc_length}
    end

    to _wfp_source_hops(source)
        set wfp_sh_result to _wfp_source_hops_collect(source, 0)
        if wfp_sh_result is nothing then
            give back nothing
        end
        give back wfp_sh_result.hops
    end

    to _wfp_parse_trusted(trusted)
        give back _wfp_parse_trusted_depth(trusted, 0)
    end

    to _wfp_parse_trusted_depth(trusted, depth)
        set wfp_pt_current to trusted
        set wfp_pt_depth to depth
        while is_text(wfp_pt_current) or is_record(wfp_pt_current)
            if wfp_pt_depth > wfp_max_depth then
                give back nothing
            end
            if is_text(wfp_pt_current) then
                if length(wfp_pt_current) > wfp_max_header_length then
                    give back nothing
                end
                if not _wfp_is_ascii_text(wfp_pt_current) then
                    give back nothing
                end
                set wfp_pt_text to trim(wfp_pt_current)
                if wfp_pt_text is "" then
                    give back []
                end
                set wfp_pt_current to split(wfp_pt_text, ",")
                set wfp_pt_depth to wfp_pt_depth + 1
            else
                set wfp_pt_lookup to _wfp_lookup_record(wfp_pt_current, ["trusted_proxies", "trusted", "proxies", "ips", "addresses", "ranges"])
                if wfp_pt_lookup.ambiguous or not wfp_pt_lookup.found or wfp_pt_lookup.value is nothing then
                    give back nothing
                end
                set wfp_pt_current to wfp_pt_lookup.value
                set wfp_pt_depth to wfp_pt_depth + 1
            end
        end
        if wfp_pt_depth > wfp_max_depth then
            give back nothing
        end
        if not is_list(wfp_pt_current) then
            give back nothing
        end
        if length(wfp_pt_current) > wfp_max_trusted_rules then
            give back nothing
        end
        set wfp_pt_rules to []
        set wfp_pt_total_length to 0
        for each wfp_pt_item in wfp_pt_current
            set wfp_pt_entry to wfp_pt_item
            if is_record(wfp_pt_item) then
                set wfp_pt_item_lookup to _wfp_lookup_record(wfp_pt_item, ["cidr", "ip", "address", "value", "range"])
                if wfp_pt_item_lookup.ambiguous or not wfp_pt_item_lookup.found then
                    give back nothing
                end
                set wfp_pt_entry to wfp_pt_item_lookup.value
            end
            if not is_text(wfp_pt_entry) then
                give back nothing
            end
            if length(wfp_pt_entry) > wfp_max_header_length - wfp_pt_total_length then
                give back nothing
            end
            set wfp_pt_total_length to wfp_pt_total_length + length(wfp_pt_entry)
            if not _wfp_is_ascii_text(wfp_pt_entry) then
                give back nothing
            end
            set wfp_pt_value to trim(wfp_pt_entry)
            if wfp_pt_value is "" then
                give back nothing
            end
            set wfp_pt_slash to text.index_of(wfp_pt_value, "/")
            if wfp_pt_slash is nothing then
                if validate_ip_literal(wfp_pt_value) then
                    set wfp_pt_rules to push(wfp_pt_rules, {kind: "ip", address: wfp_pt_value, prefix: nothing})
                else
                    give back nothing
                end
            else
                set wfp_pt_address to text.slice(wfp_pt_value, 0, wfp_pt_slash)
                set wfp_pt_prefix_text to text.slice(wfp_pt_value, wfp_pt_slash + 1, length(wfp_pt_value) - wfp_pt_slash - 1)
                if length(wfp_pt_prefix_text) < 1 or length(wfp_pt_prefix_text) > 3 then
                    give back nothing
                end
                if contains(wfp_pt_prefix_text, "/") then
                    give back nothing
                end
                if not _wfp_all_digits(wfp_pt_prefix_text) then
                    give back nothing
                end
                if length(wfp_pt_prefix_text) > 1 and starts_with(wfp_pt_prefix_text, "0") then
                    give back nothing
                end
                if not validate_ip_literal(wfp_pt_address) then
                    give back nothing
                end
                set wfp_pt_prefix to 0
                set wfp_pt_prefix_index to 0
                while wfp_pt_prefix_index < length(wfp_pt_prefix_text)
                    set wfp_pt_prefix to wfp_pt_prefix * 10 + text.index_of(wfp_digits, text.slice(wfp_pt_prefix_text, wfp_pt_prefix_index, 1))
                    set wfp_pt_prefix_index to wfp_pt_prefix_index + 1
                end
                if contains(wfp_pt_address, ":") then
                    if wfp_pt_prefix > 128 then
                        give back nothing
                    end
                else
                    if wfp_pt_prefix > 32 then
                        give back nothing
                    end
                end
                set wfp_pt_rules to push(wfp_pt_rules, {kind: "cidr", address: wfp_pt_address, prefix: wfp_pt_prefix})
            end
        end
        give back wfp_pt_rules
    end

    to _wfp_cidr_match_ipv4(target4, network4, prefix)
        if target4 is nothing or network4 is nothing then
            give back no
        end
        if prefix < 0 or prefix > 32 then
            give back no
        end
        set wfp_cmi_target to _wfp_ipv4_int(target4)
        set wfp_cmi_network to _wfp_ipv4_int(network4)
        if wfp_cmi_target is nothing or wfp_cmi_network is nothing then
            give back no
        end
        set wfp_cmi_size to math.pow(2, 32 - prefix)
        if math.floor(wfp_cmi_target / wfp_cmi_size) is math.floor(wfp_cmi_network / wfp_cmi_size) then
            give back yes
        end
        give back no
    end

    to _wfp_cidr_match_ipv6(target6, network6, prefix)
        if target6 is nothing or network6 is nothing then
            give back no
        end
        if length(target6) is not 8 or length(network6) is not 8 then
            give back no
        end
        if prefix < 0 or prefix > 128 then
            give back no
        end
        set wfp_cm6_full to math.floor(prefix / 16)
        set wfp_cm6_partial to prefix % 16
        set wfp_cm6_index to 0
        while wfp_cm6_index < wfp_cm6_full
            if target6[wfp_cm6_index] is not network6[wfp_cm6_index] then
                give back no
            end
            set wfp_cm6_index to wfp_cm6_index + 1
        end
        if wfp_cm6_partial is 0 then
            give back yes
        end
        set wfp_cm6_size to math.pow(2, 16 - wfp_cm6_partial)
        if math.floor(target6[wfp_cm6_full] / wfp_cm6_size) is math.floor(network6[wfp_cm6_full] / wfp_cm6_size) then
            give back yes
        end
        give back no
    end

    to _wfp_cidr_match(identifier, rule)
        set wfp_cm_rule_v6 to contains(rule.address, ":")
        set wfp_cm_id_v6 to contains(identifier, ":")
        if wfp_cm_rule_v6 then
            set wfp_cm_network6 to _wfp_ipv6_groups(rule.address)
            if wfp_cm_network6 is nothing then
                give back no
            end
            set wfp_cm_network_mapped to _wfp_ipv4_mapped_groups(wfp_cm_network6)
            if wfp_cm_network_mapped is not nothing then
                set wfp_cm_target4 to nothing
                if wfp_cm_id_v6 then
                    set wfp_cm_target6 to _wfp_ipv6_groups(identifier)
                    if wfp_cm_target6 is nothing then
                        give back no
                    end
                    set wfp_cm_target4 to _wfp_ipv4_mapped_groups(wfp_cm_target6)
                else
                    set wfp_cm_target4 to _wfp_ipv4_groups(identifier)
                end
                set wfp_cm_mapped_prefix to rule.prefix - 96
                if wfp_cm_mapped_prefix < 0 then
                    set wfp_cm_mapped_prefix to 0
                end
                give back _wfp_cidr_match_ipv4(wfp_cm_target4, wfp_cm_network_mapped, wfp_cm_mapped_prefix)
            end
            if not wfp_cm_id_v6 then
                give back no
            end
            set wfp_cm_target6 to _wfp_ipv6_groups(identifier)
            if wfp_cm_target6 is nothing then
                give back no
            end
            give back _wfp_cidr_match_ipv6(wfp_cm_target6, wfp_cm_network6, rule.prefix)
        end
        set wfp_cm_network4 to _wfp_ipv4_groups(rule.address)
        if wfp_cm_network4 is nothing then
            give back no
        end
        set wfp_cm_target4 to nothing
        if wfp_cm_id_v6 then
            set wfp_cm_target6 to _wfp_ipv6_groups(identifier)
            if wfp_cm_target6 is nothing then
                give back no
            end
            set wfp_cm_target4 to _wfp_ipv4_mapped_groups(wfp_cm_target6)
        else
            set wfp_cm_target4 to _wfp_ipv4_groups(identifier)
        end
        give back _wfp_cidr_match_ipv4(wfp_cm_target4, wfp_cm_network4, rule.prefix)
    end

    to _wfp_is_trusted(identifier, rules)
        if not is_text(identifier) then
            give back no
        end
        if not is_list(rules) then
            give back no
        end
        for each wfp_it_rule in rules
            if wfp_it_rule.kind is "cidr" then
                if _wfp_cidr_match(identifier, wfp_it_rule) then
                    give back yes
                end
            else
                if _wfp_ip_equal(identifier, wfp_it_rule.address) then
                    give back yes
                end
            end
        end
        give back no
    end

    to _wfp_select(hops, rules)
        if hops is nothing or not is_list(hops) then
            give back nothing
        end
        set wfp_sel_length to length(hops)
        if wfp_sel_length is 0 then
            give back nothing
        end
        if rules is nothing then
            give back _wfp_hop_identifier(hops[0])
        end
        if not is_list(rules) then
            give back nothing
        end
        if length(rules) is 0 then
            give back nothing
        end
        set wfp_sel_rightmost to _wfp_hop_identifier(hops[wfp_sel_length - 1])
        if wfp_sel_rightmost is nothing then
            give back nothing
        end
        if not _wfp_is_trusted(wfp_sel_rightmost, rules) then
            give back nothing
        end
        set wfp_sel_index to wfp_sel_length - 1
        while wfp_sel_index >= 0
            set wfp_sel_identifier to _wfp_hop_identifier(hops[wfp_sel_index])
            if wfp_sel_identifier is nothing or wfp_sel_identifier is "" then
                give back nothing
            end
            if _wfp_is_trusted(wfp_sel_identifier, rules) then
                if wfp_sel_index is 0 then
                    give back wfp_sel_identifier
                end
                set wfp_sel_index to wfp_sel_index - 1
            else
                give back wfp_sel_identifier
            end
        end
        give back nothing
    end

    to first_hop(value)
        set wfp_fh_hops to _wfp_source_hops(value)
        if wfp_fh_hops is nothing then
            give back nothing
        end
        if not is_list(wfp_fh_hops) then
            give back nothing
        end
        if length(wfp_fh_hops) is 0 then
            give back nothing
        end
        give back _wfp_hop_identifier(wfp_fh_hops[0])
    end

    to trusted_chain(chain, trusted, options)
        if is_record(trusted) and options is nothing then
            set options to trusted
            set trusted to nothing
        end
        set wfp_tc_policy to trusted
        if wfp_tc_policy is nothing then
            set wfp_tc_policy to _wfp_first_option(options, ["trusted_proxies", "trusted", "proxies", "policy"], nothing)
        end
        set wfp_tc_hops to _wfp_source_hops(chain)
        if wfp_tc_hops is nothing then
            give back nothing
        end
        if wfp_tc_policy is nothing then
            give back _wfp_select(wfp_tc_hops, nothing)
        end
        set wfp_tc_rules to _wfp_parse_trusted(wfp_tc_policy)
        if wfp_tc_rules is nothing then
            give back nothing
        end
        if length(wfp_tc_rules) is 0 then
            give back nothing
        end
        give back _wfp_select(wfp_tc_hops, wfp_tc_rules)
    end

    to client_ip(source, trusted, options)
        if is_record(trusted) and options is nothing then
            set options to trusted
            set trusted to nothing
        end
        set wfp_ci_policy to trusted
        if wfp_ci_policy is nothing then
            set wfp_ci_policy to _wfp_first_option(options, ["trusted_proxies", "trusted", "proxies", "policy"], nothing)
        end
        set wfp_ci_hops to _wfp_source_hops(source)
        if wfp_ci_hops is nothing then
            give back nothing
        end
        if wfp_ci_policy is nothing then
            give back _wfp_select(wfp_ci_hops, nothing)
        end
        set wfp_ci_rules to _wfp_parse_trusted(wfp_ci_policy)
        if wfp_ci_rules is nothing then
            give back nothing
        end
        if length(wfp_ci_rules) is 0 then
            give back nothing
        end
        give back _wfp_select(wfp_ci_hops, wfp_ci_rules)
    end
end
