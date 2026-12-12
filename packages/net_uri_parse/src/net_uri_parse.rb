module net_uri_parse
    to refuse(reason)
        assert(no, "net_uri_parse: " + reason)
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

    to is_hex_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefABCDEF", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_ascii_trim_space(character)
        if character is "" then
            give back no
        end
        if text.index_of(" \t\n\r", character) is nothing then
            give back no
        end
        give back yes
    end

    to trim_ascii(value)
        set nup_trim_start to 0
        set nup_trim_end to length(value)
        while nup_trim_start is less than nup_trim_end
            if not is_ascii_trim_space(text.slice(value, nup_trim_start, 1)) then
                break
            end
            set nup_trim_start to nup_trim_start + 1
        end
        while nup_trim_end is greater than nup_trim_start
            if not is_ascii_trim_space(text.slice(value, nup_trim_end - 1, 1)) then
                break
            end
            set nup_trim_end to nup_trim_end - 1
        end
        give back text.slice(value, nup_trim_start, nup_trim_end - nup_trim_start)
    end

    to hex_value(character)
        set nup_hexv_at to text.index_of("0123456789abcdef", lowercase(character))
        if nup_hexv_at is nothing then
            give back nothing
        end
        give back nup_hexv_at
    end

    to is_hex_byte(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 70 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 102 then
            give back yes
        end
        give back no
    end

    to hex_byte_value(byte)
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

    to hex_digit_byte(value)
        if value is less than 10 then
            give back 48 + value
        end
        give back 55 + value
    end

    to lowercase_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back byte + 32
        end
        give back byte
    end

    to is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        set nup_digits_data to bytes.from_text(value)
        if length(nup_digits_data) is 0 then
            give back no
        end
        for each nup_digits_byte in nup_digits_data
            if nup_digits_byte is less than 48 or nup_digits_byte is greater than 57 then
                give back no
            end
        end
        give back yes
    end

    to is_scheme(value)
        if not is_text(value) then
            give back no
        end
        set nup_scheme_data to bytes.from_text(value)
        set nup_scheme_total to length(nup_scheme_data)
        if nup_scheme_total is 0 then
            give back no
        end
        set nup_scheme_first to nup_scheme_data[0]
        if not ((nup_scheme_first is greater than or equal to 65 and nup_scheme_first is less than or equal to 90) or (nup_scheme_first is greater than or equal to 97 and nup_scheme_first is less than or equal to 122)) then
            give back no
        end
        set nup_scheme_index to 1
        while nup_scheme_index is less than nup_scheme_total
            set nup_scheme_byte to nup_scheme_data[nup_scheme_index]
            set nup_scheme_ok to nup_scheme_byte is 43 or nup_scheme_byte is 45 or nup_scheme_byte is 46 or (nup_scheme_byte is greater than or equal to 48 and nup_scheme_byte is less than or equal to 57) or (nup_scheme_byte is greater than or equal to 65 and nup_scheme_byte is less than or equal to 90) or (nup_scheme_byte is greater than or equal to 97 and nup_scheme_byte is less than or equal to 122)
            if nup_scheme_ok is no then
                give back no
            end
            set nup_scheme_index to nup_scheme_index + 1
        end
        give back yes
    end

    to is_unreserved_byte(byte)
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

    to is_unreserved_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_forbidden_ascii_byte(byte, component)
        if byte is less than 32 or byte is 32 or byte is 127 then
            give back yes
        end
        if byte is 34 or byte is 60 or byte is 62 or byte is 92 or byte is 94 or byte is 96 or byte is 123 or byte is 124 or byte is 125 then
            give back yes
        end
        if byte is 35 or byte is 91 or byte is 93 then
            give back yes
        end
        if component is "userinfo" and byte is 64 then
            give back yes
        end
        give back no
    end

    to is_forbidden_code_point(code_point)
        if code_point is less than 32 or code_point is 32 or code_point is 127 then
            give back yes
        end
        if code_point is greater than or equal to 128 and code_point is less than or equal to 159 then
            give back yes
        end
        if code_point is 160 or code_point is 5760 or code_point is 8239 or code_point is 8287 or code_point is 12288 then
            give back yes
        end
        if code_point is greater than or equal to 8192 and code_point is less than or equal to 8202 then
            give back yes
        end
        if code_point is 173 or code_point is 1564 or code_point is 1757 or code_point is 1807 or code_point is 2274 or code_point is 6158 then
            give back yes
        end
        if code_point is greater than or equal to 1536 and code_point is less than or equal to 1541 then
            give back yes
        end
        if code_point is greater than or equal to 2192 and code_point is less than or equal to 2193 then
            give back yes
        end
        if code_point is greater than or equal to 8203 and code_point is less than or equal to 8207 then
            give back yes
        end
        if code_point is greater than or equal to 8232 and code_point is less than or equal to 8238 then
            give back yes
        end
        if code_point is greater than or equal to 8288 and code_point is less than or equal to 8303 then
            give back yes
        end
        if code_point is 65279 then
            give back yes
        end
        if code_point is greater than or equal to 65529 and code_point is less than or equal to 65531 then
            give back yes
        end
        if code_point is greater than or equal to 64976 and code_point is less than or equal to 65007 then
            give back yes
        end
        if code_point % 65536 is greater than or equal to 65534 then
            give back yes
        end
        if code_point is 69821 or code_point is 69837 then
            give back yes
        end
        if code_point is greater than or equal to 78896 and code_point is less than or equal to 78911 then
            give back yes
        end
        if code_point is greater than or equal to 113824 and code_point is less than or equal to 113827 then
            give back yes
        end
        if code_point is greater than or equal to 119155 and code_point is less than or equal to 119162 then
            give back yes
        end
        if code_point is 917505 then
            give back yes
        end
        if code_point is greater than or equal to 917536 and code_point is less than or equal to 917631 then
            give back yes
        end
        give back no
    end

    to utf8_code_point_at(data, index)
        set nup_utf8_b0 to data[index]
        if nup_utf8_b0 is less than 128 then
            give back [nup_utf8_b0, index + 1]
        end
        set nup_utf8_needed to 0
        set nup_utf8_code_point to 0
        if nup_utf8_b0 is greater than or equal to 194 and nup_utf8_b0 is less than or equal to 223 then
            set nup_utf8_needed to 2
            set nup_utf8_code_point to nup_utf8_b0 - 192
        else if nup_utf8_b0 is greater than or equal to 224 and nup_utf8_b0 is less than or equal to 239 then
            set nup_utf8_needed to 3
            set nup_utf8_code_point to nup_utf8_b0 - 224
        else if nup_utf8_b0 is greater than or equal to 240 and nup_utf8_b0 is less than or equal to 244 then
            set nup_utf8_needed to 4
            set nup_utf8_code_point to nup_utf8_b0 - 240
        else
            give back [65533, index + 1]
        end
        set nup_utf8_index to index + 1
        set nup_utf8_seen to 1
        while nup_utf8_seen is less than nup_utf8_needed
            if nup_utf8_index is greater than or equal to length(data) then
                give back [65533, length(data)]
            end
            set nup_utf8_byte to data[nup_utf8_index]
            if nup_utf8_byte is less than 128 or nup_utf8_byte is greater than 191 then
                give back [65533, index + 1]
            end
            set nup_utf8_code_point to nup_utf8_code_point * 64 + nup_utf8_byte - 128
            set nup_utf8_index to nup_utf8_index + 1
            set nup_utf8_seen to nup_utf8_seen + 1
        end
        give back [nup_utf8_code_point, nup_utf8_index]
    end

    to validate_percent_encoding(value, component)
        if not is_text(value) then
            give back value
        end
        set nup_vpe_data to bytes.from_text(value)
        set nup_vpe_index to 0
        set nup_vpe_total to length(nup_vpe_data)
        while nup_vpe_index is less than nup_vpe_total
            set nup_vpe_byte to nup_vpe_data[nup_vpe_index]
            if nup_vpe_byte is 37 then
                if nup_vpe_index + 2 is greater than or equal to nup_vpe_total then
                    refuse("invalid percent-encoding in " + component)
                end
                if not (is_hex_byte(nup_vpe_data[nup_vpe_index + 1]) and is_hex_byte(nup_vpe_data[nup_vpe_index + 2])) then
                    refuse("invalid percent-encoding in " + component)
                end
                set nup_vpe_index to nup_vpe_index + 3
            else if nup_vpe_byte is less than 128 then
                if is_forbidden_ascii_byte(nup_vpe_byte, component) then
                    refuse("invalid character in " + component)
                end
                set nup_vpe_index to nup_vpe_index + 1
            else
                set nup_vpe_decoded to utf8_code_point_at(nup_vpe_data, nup_vpe_index)
                if is_forbidden_code_point(nup_vpe_decoded[0]) then
                    refuse("invalid character in " + component)
                end
                set nup_vpe_index to nup_vpe_decoded[1]
            end
        end
        give back value
    end

    to percent_normalize(value)
        if not is_text(value) then
            give back value
        end
        validate_percent_encoding(value, "component")
        set nup_pn_data to bytes.from_text(value)
        set nup_pn_output to []
        set nup_pn_index to 0
        set nup_pn_total to length(nup_pn_data)
        while nup_pn_index is less than nup_pn_total
            set nup_pn_byte to nup_pn_data[nup_pn_index]
            if nup_pn_byte is 37 and nup_pn_index + 2 is less than nup_pn_total then
                set nup_pn_high to hex_byte_value(nup_pn_data[nup_pn_index + 1])
                set nup_pn_low to hex_byte_value(nup_pn_data[nup_pn_index + 2])
                if nup_pn_high is not nothing and nup_pn_low is not nothing then
                    set nup_pn_decoded to nup_pn_high * 16 + nup_pn_low
                    if is_unreserved_byte(nup_pn_decoded) then
                        append("nup_pn_output", nup_pn_decoded)
                    else
                        append("nup_pn_output", 37)
                        append("nup_pn_output", hex_digit_byte(nup_pn_high))
                        append("nup_pn_output", hex_digit_byte(nup_pn_low))
                    end
                    set nup_pn_index to nup_pn_index + 3
                else
                    append("nup_pn_output", nup_pn_byte)
                    set nup_pn_index to nup_pn_index + 1
                end
            else
                append("nup_pn_output", nup_pn_byte)
                set nup_pn_index to nup_pn_index + 1
            end
        end
        give back bytes.text(nup_pn_output)
    end

    to normalize_host(value)
        if not is_text(value) then
            give back value
        end
        if starts_with(value, "[") then
            give back lowercase(value)
        end
        set nup_nh_data to bytes.from_text(value)
        set nup_nh_output to []
        set nup_nh_index to 0
        set nup_nh_total to length(nup_nh_data)
        while nup_nh_index is less than nup_nh_total
            set nup_nh_byte to nup_nh_data[nup_nh_index]
            if nup_nh_byte is 37 and nup_nh_index + 2 is less than nup_nh_total then
                set nup_nh_high to hex_byte_value(nup_nh_data[nup_nh_index + 1])
                set nup_nh_low to hex_byte_value(nup_nh_data[nup_nh_index + 2])
                if nup_nh_high is not nothing and nup_nh_low is not nothing then
                    set nup_nh_decoded to nup_nh_high * 16 + nup_nh_low
                    if is_unreserved_byte(nup_nh_decoded) then
                        append("nup_nh_output", lowercase_byte(nup_nh_decoded))
                    else
                        append("nup_nh_output", 37)
                        append("nup_nh_output", hex_digit_byte(nup_nh_high))
                        append("nup_nh_output", hex_digit_byte(nup_nh_low))
                    end
                    set nup_nh_index to nup_nh_index + 3
                else
                    append("nup_nh_output", lowercase_byte(nup_nh_byte))
                    set nup_nh_index to nup_nh_index + 1
                end
            else
                append("nup_nh_output", lowercase_byte(nup_nh_byte))
                set nup_nh_index to nup_nh_index + 1
            end
        end
        give back bytes.text(nup_nh_output)
    end

    to is_reg_name_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_reg_name_byte(byte)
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
        if byte is 33 or byte is 36 or byte is 38 or byte is 39 or byte is 40 or byte is 41 or byte is 42 or byte is 43 or byte is 44 or byte is 59 or byte is 61 then
            give back yes
        end
        give back no
    end

    to is_control_or_space(character)
        for each nup_cs_byte in bytes.from_text(character)
            if nup_cs_byte is less than 32 or nup_cs_byte is 32 or nup_cs_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to is_hextet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 4 then
            give back no
        end
        set nup_hex_index to 0
        while nup_hex_index is less than length(value)
            if not is_hex_digit(text.slice(value, nup_hex_index, 1)) then
                give back no
            end
            set nup_hex_index to nup_hex_index + 1
        end
        give back yes
    end

    to is_ipv4_octet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 3 then
            give back no
        end
        if length(value) is greater than 1 and starts_with(value, "0") then
            give back no
        end
        if not is_all_digits(value) then
            give back no
        end
        if to_number(value) is greater than 255 then
            give back no
        end
        give back yes
    end

    to is_ipv4_tail(value)
        set nup_ipv4_parts to text.split(value, ".")
        if length(nup_ipv4_parts) is not 4 then
            give back no
        end
        for each nup_ipv4_part in nup_ipv4_parts
            if not is_ipv4_octet(nup_ipv4_part) then
                give back no
            end
        end
        give back yes
    end

    to is_ipv6_groups(value)
        set nup_groups_double_at to text.index_of(value, "::")
        if nup_groups_double_at is nothing then
            set nup_groups_parts to text.split(value, ":")
            if length(nup_groups_parts) is not 8 then
                give back no
            end
            for each nup_groups_part in nup_groups_parts
                if not is_hextet(nup_groups_part) then
                    give back no
                end
            end
            give back yes
        end

        set nup_groups_after to text.slice(value, nup_groups_double_at + 2, length(value) - nup_groups_double_at - 2)
        if text.index_of(nup_groups_after, "::") is not nothing then
            give back no
        end
        set nup_groups_left to text.slice(value, 0, nup_groups_double_at)
        set nup_groups_explicit to 0
        if nup_groups_left is not "" then
            for each nup_groups_left_part in text.split(nup_groups_left, ":")
                if not is_hextet(nup_groups_left_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_after is not "" then
            for each nup_groups_right_part in text.split(nup_groups_after, ":")
                if not is_hextet(nup_groups_right_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_explicit is greater than or equal to 8 then
            give back no
        end
        give back yes
    end

    to is_zone_id(value)
        if value is "" then
            give back no
        end
        set nup_zone_data to bytes.from_text(value)
        set nup_zone_index to 0
        set nup_zone_total to length(nup_zone_data)
        while nup_zone_index is less than nup_zone_total
            set nup_zone_byte to nup_zone_data[nup_zone_index]
            if nup_zone_byte is 37 then
                if nup_zone_index + 2 is greater than or equal to nup_zone_total then
                    give back no
                end
                if not (is_hex_byte(nup_zone_data[nup_zone_index + 1]) and is_hex_byte(nup_zone_data[nup_zone_index + 2])) then
                    give back no
                end
                set nup_zone_index to nup_zone_index + 3
            else if is_unreserved_byte(nup_zone_byte) then
                set nup_zone_index to nup_zone_index + 1
            else
                give back no
            end
        end
        give back yes
    end

    to is_ipv6_literal(value)
        if value is "" then
            give back no
        end
        if text.index_of(value, "/") is not nothing then
            give back no
        end
        set nup_ipv6_body to value
        set nup_ipv6_percent_at to text.index_of(nup_ipv6_body, "%")
        if nup_ipv6_percent_at is not nothing then
            if nup_ipv6_percent_at + 2 is greater than or equal to length(nup_ipv6_body) then
                give back no
            end
            if text.slice(nup_ipv6_body, nup_ipv6_percent_at, 3) is not "%25" then
                give back no
            end
            set nup_ipv6_zone to text.slice(nup_ipv6_body, nup_ipv6_percent_at + 3, length(nup_ipv6_body) - nup_ipv6_percent_at - 3)
            if not is_zone_id(nup_ipv6_zone) then
                give back no
            end
            set nup_ipv6_body to text.slice(nup_ipv6_body, 0, nup_ipv6_percent_at)
        end
        if nup_ipv6_body is "" then
            give back no
        end
        if text.index_of(nup_ipv6_body, ".") is not nothing then
            set nup_ipv6_last_colon to text.last_index_of(nup_ipv6_body, ":")
            if nup_ipv6_last_colon is nothing then
                give back no
            end
            set nup_ipv6_tail to text.slice(nup_ipv6_body, nup_ipv6_last_colon + 1, length(nup_ipv6_body) - nup_ipv6_last_colon - 1)
            if not is_ipv4_tail(nup_ipv6_tail) then
                give back no
            end
            set nup_ipv6_body to text.slice(nup_ipv6_body, 0, nup_ipv6_last_colon + 1) + "0:0"
        end
        give back is_ipv6_groups(nup_ipv6_body)
    end

    to is_ipvfuture_literal(value)
        if length(value) is less than 4 then
            give back no
        end
        if lowercase(text.slice(value, 0, 1)) is not "v" then
            give back no
        end
        set nup_future_dot_at to text.index_of(value, ".")
        if nup_future_dot_at is nothing then
            give back no
        end
        if nup_future_dot_at is less than 2 then
            give back no
        end
        set nup_future_index to 1
        while nup_future_index is less than nup_future_dot_at
            if not is_hex_digit(text.slice(value, nup_future_index, 1)) then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        if nup_future_dot_at is length(value) - 1 then
            give back no
        end
        set nup_future_index to nup_future_dot_at + 1
        while nup_future_index is less than length(value)
            set nup_future_character to text.slice(value, nup_future_index, 1)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=:", nup_future_character) is nothing then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        give back yes
    end

    to validate_host(host)
        if host is "" then
            give back ""
        end
        if starts_with(host, "[") then
            set nup_vh_close to text.index_of(host, "]")
            if nup_vh_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            set nup_vh_interior to text.slice(host, 1, nup_vh_close - 1)
            if nup_vh_interior is "" then
                refuse("an IPv6 host literal cannot be empty")
            end
            set nup_vh_interior_data to bytes.from_text(nup_vh_interior)
            set nup_vh_index to 0
            while nup_vh_index is less than length(nup_vh_interior_data)
                set nup_vh_byte to nup_vh_interior_data[nup_vh_index]
                if nup_vh_byte is 91 or nup_vh_byte is 93 or nup_vh_byte is less than 32 or nup_vh_byte is 32 or nup_vh_byte is 127 then
                    refuse("invalid character in an IPv6 host")
                end
                set nup_vh_index to nup_vh_index + 1
            end
            if not (is_ipv6_literal(nup_vh_interior) or is_ipvfuture_literal(nup_vh_interior)) then
                refuse("invalid IP literal in host")
            end
            give back lowercase(host)
        end
        if text.index_of(host, ":") is not nothing then
            refuse("an unbracketed host cannot contain ':'")
        end
        set nup_vh_data to bytes.from_text(host)
        set nup_vh_total to length(nup_vh_data)
        set nup_vh_index to 0
        while nup_vh_index is less than nup_vh_total
            set nup_vh_byte to nup_vh_data[nup_vh_index]
            if nup_vh_byte is 37 then
                if nup_vh_index + 2 is greater than or equal to nup_vh_total then
                    refuse("invalid percent-encoding in host")
                end
                if not (is_hex_byte(nup_vh_data[nup_vh_index + 1]) and is_hex_byte(nup_vh_data[nup_vh_index + 2])) then
                    refuse("invalid percent-encoding in host")
                end
                set nup_vh_index to nup_vh_index + 3
            else if is_reg_name_byte(nup_vh_byte) then
                set nup_vh_index to nup_vh_index + 1
            else
                refuse("invalid character in host")
            end
        end
        give back normalize_host(host)
    end

    to reconstruct_segments(segments, parents, top)
        set nup_rs_chain to []
        set nup_rs_cursor to top
        while nup_rs_cursor is greater than or equal to 0
            append("nup_rs_chain", segments[nup_rs_cursor])
            set nup_rs_cursor to parents[nup_rs_cursor]
        end
        set nup_rs_output to []
        set nup_rs_index to length(nup_rs_chain) - 1
        while nup_rs_index is greater than or equal to 0
            append("nup_rs_output", nup_rs_chain[nup_rs_index])
            set nup_rs_index to nup_rs_index - 1
        end
        give back nup_rs_output
    end

    to remove_dot_segments(path)
        if path is "" then
            give back ""
        end
        set nup_dots_absolute to starts_with(path, "/")
        set nup_dots_parts to text.split(path, "/")
        set nup_dots_index to 0
        if nup_dots_absolute then
            set nup_dots_index to 1
        end
        set nup_dots_segments to []
        set nup_dots_parents to []
        set nup_dots_top to -1
        set nup_dots_rooted to nup_dots_absolute
        set nup_dots_total to length(nup_dots_parts)
        while nup_dots_index is less than nup_dots_total
            set nup_dots_segment to nup_dots_parts[nup_dots_index]
            set nup_dots_is_last to nup_dots_index is nup_dots_total - 1
            if nup_dots_segment is "." then
                if nup_dots_is_last then
                    append("nup_dots_segments", "")
                    append("nup_dots_parents", nup_dots_top)
                    set nup_dots_top to length(nup_dots_segments) - 1
                end
            else if nup_dots_segment is ".." then
                if nup_dots_top is greater than or equal to 0 then
                    set nup_dots_top to nup_dots_parents[nup_dots_top]
                    if nup_dots_top is less than 0 then
                        set nup_dots_rooted to yes
                    end
                end
                if nup_dots_is_last then
                    append("nup_dots_segments", "")
                    append("nup_dots_parents", nup_dots_top)
                    set nup_dots_top to length(nup_dots_segments) - 1
                end
            else
                append("nup_dots_segments", nup_dots_segment)
                append("nup_dots_parents", nup_dots_top)
                set nup_dots_top to length(nup_dots_segments) - 1
            end
            set nup_dots_index to nup_dots_index + 1
        end
        set nup_dots_output to reconstruct_segments(nup_dots_segments, nup_dots_parents, nup_dots_top)
        set nup_dots_joined to join(nup_dots_output, "/")
        if nup_dots_rooted then
            give back "/" + nup_dots_joined
        end
        give back nup_dots_joined
    end

    to drop_last_item(items)
        set nup_dli_result to []
        set nup_dli_index to 0
        set nup_dli_limit to length(items) - 1
        while nup_dli_index is less than nup_dli_limit
            append("nup_dli_result", items[nup_dli_index])
            set nup_dli_index to nup_dli_index + 1
        end
        give back nup_dli_result
    end

    to normalize_path(path, relative, absolute, has_host)
        if path is "" then
            give back ""
        end
        set nup_np_parts to text.split(path, "/")
        set nup_np_index to 0
        if absolute is yes then
            set nup_np_index to 1
        end
        set nup_np_output to []
        set nup_np_total to length(nup_np_parts)
        while nup_np_index is less than nup_np_total
            set nup_np_segment to nup_np_parts[nup_np_index]
            set nup_np_is_last to nup_np_index is nup_np_total - 1
            if nup_np_segment is "." then
                set nup_np_keep to no
                if length(nup_np_output) is 0 and nup_np_is_last is no then
                    set nup_np_next to nup_np_parts[nup_np_index + 1]
                    if nup_np_next is "" and has_host is no then
                        set nup_np_keep to yes
                    else if relative is yes then
                        if text.index_of(nup_np_next, ":") is not nothing then
                            set nup_np_keep to yes
                        end
                    end
                end
                if nup_np_keep is yes then
                    append("nup_np_output", ".")
                else if nup_np_is_last then
                    append("nup_np_output", "")
                end
            else if nup_np_segment is ".." then
                set nup_np_remove to yes
                if relative is yes then
                    if length(nup_np_output) is 0 then
                        set nup_np_remove to no
                    else if nup_np_output[length(nup_np_output) - 1] is ".." then
                        set nup_np_remove to no
                    end
                end
                if nup_np_remove is yes then
                    if length(nup_np_output) is greater than 0 then
                        set nup_np_output to drop_last_item(nup_np_output)
                    end
                    if nup_np_is_last then
                        append("nup_np_output", "")
                    end
                else
                    append("nup_np_output", "..")
                end
            else
                append("nup_np_output", nup_np_segment)
            end
            set nup_np_index to nup_np_index + 1
        end
        if absolute is yes then
            give back "/" + join(nup_np_output, "/")
        end
        if length(nup_np_output) is 1 then
            if nup_np_output[0] is "" and has_host is no then
                set nup_np_output to []
            end
        end
        give back join(nup_np_output, "/")
    end

    to parse_port(value)
        if value is "" then
            give back nothing
        end
        set nup_port_data to bytes.from_text(value)
        set nup_port_total to length(nup_port_data)
        set nup_port_index to 0
        while nup_port_index is less than nup_port_total
            if nup_port_data[nup_port_index] is less than 48 or nup_port_data[nup_port_index] is greater than 57 then
                refuse("invalid port '" + value + "'")
            end
            set nup_port_index to nup_port_index + 1
        end
        set nup_port_first to 0
        while nup_port_first is less than nup_port_total
            if nup_port_data[nup_port_first] is not 48 then
                break
            end
            set nup_port_first to nup_port_first + 1
        end
        if nup_port_first is nup_port_total then
            give back 0
        end
        set nup_port_significant to nup_port_total - nup_port_first
        if nup_port_significant is greater than 5 then
            refuse("port is outside 0 to 65535")
        end
        set nup_port_digits to text.slice(value, nup_port_first, nup_port_significant)
        set nup_port_number to to_number(nup_port_digits)
        if nup_port_number is greater than 65535 then
            refuse("port is outside 0 to 65535")
        end
        give back nup_port_number
    end

    to parse_authority(authority)
        set nup_auth_userinfo to nothing
        set nup_auth_hostport to authority
        set nup_auth_at to text.last_index_of(authority, "@")
        if nup_auth_at is not nothing then
            set nup_auth_userinfo to text.slice(authority, 0, nup_auth_at)
            set nup_auth_hostport to text.slice(authority, nup_auth_at + 1, length(authority) - nup_auth_at - 1)
        end

        set nup_auth_username to nothing
        set nup_auth_password to nothing
        if nup_auth_userinfo is not nothing then
            set nup_auth_colon to text.index_of(nup_auth_userinfo, ":")
            if nup_auth_colon is nothing then
                set nup_auth_username to nup_auth_userinfo
            else
                set nup_auth_username to text.slice(nup_auth_userinfo, 0, nup_auth_colon)
                set nup_auth_password to text.slice(nup_auth_userinfo, nup_auth_colon + 1, length(nup_auth_userinfo) - nup_auth_colon - 1)
            end
        end

        set nup_auth_host to ""
        set nup_auth_port to nothing
        if starts_with(nup_auth_hostport, "[") then
            set nup_auth_close to text.index_of(nup_auth_hostport, "]")
            if nup_auth_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            set nup_auth_host to text.slice(nup_auth_hostport, 0, nup_auth_close + 1)
            set nup_auth_rest to text.slice(nup_auth_hostport, nup_auth_close + 1, length(nup_auth_hostport) - nup_auth_close - 1)
            if nup_auth_rest is not "" then
                if not starts_with(nup_auth_rest, ":") then
                    refuse("unexpected text after an IPv6 host")
                end
                set nup_auth_port to parse_port(text.slice(nup_auth_rest, 1, length(nup_auth_rest) - 1))
            end
        else
            set nup_auth_colon to text.last_index_of(nup_auth_hostport, ":")
            if nup_auth_colon is nothing then
                set nup_auth_host to nup_auth_hostport
            else
                set nup_auth_maybe_host to text.slice(nup_auth_hostport, 0, nup_auth_colon)
                set nup_auth_maybe_port to text.slice(nup_auth_hostport, nup_auth_colon + 1, length(nup_auth_hostport) - nup_auth_colon - 1)
                if nup_auth_maybe_port is "" then
                    set nup_auth_host to nup_auth_maybe_host
                else if is_all_digits(nup_auth_maybe_port) then
                    set nup_auth_host to nup_auth_maybe_host
                    set nup_auth_port to parse_port(nup_auth_maybe_port)
                else
                    refuse("invalid port '" + nup_auth_maybe_port + "'")
                end
            end
        end

        give back {
            userinfo: nup_auth_userinfo,
            username: nup_auth_username,
            password: nup_auth_password,
            host: validate_host(nup_auth_host),
            port: nup_auth_port
        }
    end

    to path_starts_with_scheme(path)
        if path is "" then
            give back no
        end
        set nup_pss_first to path
        set nup_pss_slash to text.index_of(path, "/")
        if nup_pss_slash is not nothing then
            set nup_pss_first to text.slice(path, 0, nup_pss_slash)
        end
        set nup_pss_colon to text.index_of(nup_pss_first, ":")
        if nup_pss_colon is nothing or nup_pss_colon is 0 then
            give back no
        end
        give back is_scheme(text.slice(nup_pss_first, 0, nup_pss_colon))
    end

    to protect_path_from_authority(path, has_scheme)
        if starts_with(path, "//") then
            give back "/." + path
        end
        if has_scheme is no and path_starts_with_scheme(path) then
            give back "./" + path
        end
        give back path
    end

    to format_uri(parts)
        if not is_record(parts) then
            refuse("format_uri expects a URI record")
        end

        set nup_fmt_scheme to parts.scheme
        set nup_fmt_authority to parts.authority
        set nup_fmt_userinfo to parts.userinfo
        set nup_fmt_username to parts.username
        set nup_fmt_password to parts.password
        set nup_fmt_host to parts.host
        set nup_fmt_port to parts.port
        set nup_fmt_path to parts.path
        set nup_fmt_query to parts.query
        set nup_fmt_fragment to parts.fragment

        set nup_fmt_output to ""

        set nup_fmt_has_scheme to no
        if nup_fmt_scheme is not nothing and to_text(nup_fmt_scheme) is not "" then
            set nup_fmt_has_scheme to yes
            set nup_fmt_output to nup_fmt_output + lowercase(to_text(nup_fmt_scheme)) + ":"
        end

        set nup_fmt_has_authority_parts to no
        if nup_fmt_username is not nothing or nup_fmt_userinfo is not nothing or nup_fmt_host is not nothing or nup_fmt_port is not nothing then
            set nup_fmt_has_authority_parts to yes
        end

        if nup_fmt_authority is not nothing or nup_fmt_has_authority_parts then
            set nup_fmt_output to nup_fmt_output + "//"
            if nup_fmt_has_authority_parts is no then
                set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_authority)
            else
                if nup_fmt_username is not nothing then
                    set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_username)
                    if nup_fmt_password is not nothing then
                        set nup_fmt_output to nup_fmt_output + ":" + to_text(nup_fmt_password)
                    end
                    set nup_fmt_output to nup_fmt_output + "@"
                else if nup_fmt_userinfo is not nothing then
                    set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_userinfo) + "@"
                end
                if nup_fmt_host is not nothing then
                    set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_host)
                end
                if nup_fmt_port is not nothing then
                    set nup_fmt_output to nup_fmt_output + ":" + to_text(nup_fmt_port)
                end
            end
        end

        if nup_fmt_path is not nothing then
            set nup_fmt_path_text to to_text(nup_fmt_path)
            if nup_fmt_authority is nothing then
                set nup_fmt_path_text to protect_path_from_authority(nup_fmt_path_text, nup_fmt_has_scheme)
            end
            set nup_fmt_output to nup_fmt_output + nup_fmt_path_text
        end

        if nup_fmt_query is not nothing then
            set nup_fmt_output to nup_fmt_output + "?" + to_text(nup_fmt_query)
        end

        if nup_fmt_fragment is not nothing then
            set nup_fmt_output to nup_fmt_output + "#" + to_text(nup_fmt_fragment)
        end

        give back nup_fmt_output
    end

    to bytes_text_lossy(data)
        set nup_btl_fast to might fail bytes.text(data)
        if nup_btl_fast is not nothing then
            give back nup_btl_fast
        end
        set nup_btl_output to []
        set nup_btl_index to 0
        set nup_btl_total to length(data)
        while nup_btl_index is less than nup_btl_total
            set nup_btl_b0 to data[nup_btl_index]
            if nup_btl_b0 is less than 128 then
                append("nup_btl_output", nup_btl_b0)
                set nup_btl_index to nup_btl_index + 1
            else
                set nup_btl_needed to 0
                if nup_btl_b0 is greater than or equal to 194 and nup_btl_b0 is less than or equal to 223 then
                    set nup_btl_needed to 2
                else if nup_btl_b0 is greater than or equal to 224 and nup_btl_b0 is less than or equal to 239 then
                    set nup_btl_needed to 3
                else if nup_btl_b0 is greater than or equal to 240 and nup_btl_b0 is less than or equal to 244 then
                    set nup_btl_needed to 4
                end
                if nup_btl_needed is 0 then
                    append("nup_btl_output", 239)
                    append("nup_btl_output", 191)
                    append("nup_btl_output", 189)
                    set nup_btl_index to nup_btl_index + 1
                else
                    set nup_btl_j to nup_btl_index + 1
                    set nup_btl_seen to 1
                    set nup_btl_ok to yes
                    while nup_btl_seen is less than nup_btl_needed
                        if nup_btl_j is greater than or equal to nup_btl_total then
                            set nup_btl_ok to no
                            break
                        end
                        set nup_btl_c to data[nup_btl_j]
                        set nup_btl_allowed to yes
                        if nup_btl_seen is 1 then
                            if nup_btl_b0 is 224 then
                                if nup_btl_c is less than 160 or nup_btl_c is greater than 191 then
                                    set nup_btl_allowed to no
                                end
                            else if nup_btl_b0 is 237 then
                                if nup_btl_c is less than 128 or nup_btl_c is greater than 159 then
                                    set nup_btl_allowed to no
                                end
                            else if nup_btl_b0 is 240 then
                                if nup_btl_c is less than 144 or nup_btl_c is greater than 191 then
                                    set nup_btl_allowed to no
                                end
                            else if nup_btl_b0 is 244 then
                                if nup_btl_c is less than 128 or nup_btl_c is greater than 143 then
                                    set nup_btl_allowed to no
                                end
                            else
                                if nup_btl_c is less than 128 or nup_btl_c is greater than 191 then
                                    set nup_btl_allowed to no
                                end
                            end
                        else
                            if nup_btl_c is less than 128 or nup_btl_c is greater than 191 then
                                set nup_btl_allowed to no
                            end
                        end
                        if nup_btl_allowed is no then
                            set nup_btl_ok to no
                            break
                        end
                        set nup_btl_j to nup_btl_j + 1
                        set nup_btl_seen to nup_btl_seen + 1
                    end
                    if nup_btl_ok is yes then
                        set nup_btl_copy to nup_btl_index
                        while nup_btl_copy is less than nup_btl_j
                            append("nup_btl_output", data[nup_btl_copy])
                            set nup_btl_copy to nup_btl_copy + 1
                        end
                        set nup_btl_index to nup_btl_j
                    else
                        append("nup_btl_output", 239)
                        append("nup_btl_output", 191)
                        append("nup_btl_output", 189)
                        if nup_btl_j is greater than or equal to nup_btl_total then
                            set nup_btl_index to nup_btl_total
                        else
                            set nup_btl_index to nup_btl_j
                        end
                    end
                end
            end
        end
        give back bytes.text(nup_btl_output)
    end

    to percent_decode(value)
        if not is_text(value) then
            set nup_pd_text to to_text(value)
        else
            set nup_pd_text to value
        end
        set nup_pd_data to bytes.from_text(nup_pd_text)
        set nup_pd_output to []
        set nup_pd_index to 0
        set nup_pd_total to length(nup_pd_data)
        while nup_pd_index is less than nup_pd_total
            set nup_pd_byte to nup_pd_data[nup_pd_index]
            if nup_pd_byte is 43 then
                append("nup_pd_output", 32)
                set nup_pd_index to nup_pd_index + 1
            else if nup_pd_byte is 37 then
                if nup_pd_index + 2 is greater than or equal to nup_pd_total then
                    refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                end
                set nup_pd_high to hex_byte_value(nup_pd_data[nup_pd_index + 1])
                set nup_pd_low to hex_byte_value(nup_pd_data[nup_pd_index + 2])
                if nup_pd_high is nothing or nup_pd_low is nothing then
                    refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                end
                append("nup_pd_output", nup_pd_high * 16 + nup_pd_low)
                set nup_pd_index to nup_pd_index + 3
            else
                append("nup_pd_output", nup_pd_byte)
                set nup_pd_index to nup_pd_index + 1
            end
        end
        give back bytes_text_lossy(nup_pd_output)
    end

    to entries_to_record(entries)
        set nup_record_names to []
        set nup_record_values to []
        for each nup_record_entry in entries
            append("nup_record_names", nup_record_entry.key)
            append("nup_record_values", nup_record_entry.value)
        end
        give back collections.namedtuple(nup_record_names, nup_record_values)
    end

    to query_pairs(query)
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            refuse("query_pairs expects a text query string")
        end

        set nup_qp_text to query
        if starts_with(nup_qp_text, "?") then
            set nup_qp_text to text.slice(nup_qp_text, 1, length(nup_qp_text) - 1)
        end
        if nup_qp_text is "" then
            give back []
        end

        set nup_qp_result to []
        for each nup_qp_part in text.split(nup_qp_text, "&")
            if nup_qp_part is not "" then
                set nup_qp_equals to text.index_of(nup_qp_part, "=")
                if nup_qp_equals is nothing then
                    set nup_qp_key to percent_decode(nup_qp_part)
                    set nup_qp_value to ""
                else
                    set nup_qp_key to percent_decode(text.slice(nup_qp_part, 0, nup_qp_equals))
                    set nup_qp_value to percent_decode(text.slice(nup_qp_part, nup_qp_equals + 1, length(nup_qp_part) - nup_qp_equals - 1))
                end
                append("nup_qp_result", [nup_qp_key, nup_qp_value])
            end
        end
        give back nup_qp_result
    end

    to query_record_from_pairs(pairs)
        set nup_qr_total to length(pairs)
        if nup_qr_total is 0 then
            give back entries_to_record([])
        end
        set nup_qr_width to length(to_text(nup_qr_total))
        set nup_qr_sortable to []
        set nup_qr_index to 0
        while nup_qr_index is less than nup_qr_total
            set nup_qr_pair to pairs[nup_qr_index]
            set nup_qr_position to to_text(nup_qr_index)
            while length(nup_qr_position) is less than nup_qr_width
                set nup_qr_position to "0" + nup_qr_position
            end
            append("nup_qr_sortable", {
                key: nup_qr_pair[0],
                value: nup_qr_pair[1],
                index: nup_qr_index,
                sort_key: hex.encode(bytes.from_text(nup_qr_pair[0])) + ":" + nup_qr_position
            })
            set nup_qr_index to nup_qr_index + 1
        end
        set nup_qr_sorted to sort(nup_qr_sortable, "sort_key")
        set nup_qr_unique to []
        set nup_qr_index to 0
        set nup_qr_sorted_total to length(nup_qr_sorted)
        while nup_qr_index is less than nup_qr_sorted_total
            set nup_qr_first to nup_qr_sorted[nup_qr_index]
            set nup_qr_last_index to nup_qr_index
            while nup_qr_last_index + 1 is less than nup_qr_sorted_total
                if nup_qr_sorted[nup_qr_last_index + 1].key is not nup_qr_first.key then
                    break
                end
                set nup_qr_last_index to nup_qr_last_index + 1
            end
            set nup_qr_last to nup_qr_sorted[nup_qr_last_index]
            append("nup_qr_unique", {key: nup_qr_first.key, value: nup_qr_last.value, first: nup_qr_first.index})
            set nup_qr_index to nup_qr_last_index + 1
        end
        set nup_qr_ordered to sort(nup_qr_unique, "first")
        set nup_qr_names to []
        set nup_qr_values to []
        for each nup_qr_entry in nup_qr_ordered
            append("nup_qr_names", nup_qr_entry.key)
            append("nup_qr_values", nup_qr_entry.value)
        end
        give back collections.namedtuple(nup_qr_names, nup_qr_values)
    end

    to query_record(query)
        give back query_record_from_pairs(query_pairs(query))
    end

    to parse_uri(raw)
        if not is_text(raw) then
            refuse("parse_uri expects a text URI")
        end

        set nup_parse_text to trim_ascii(raw)

        set nup_parse_fragment to nothing
        set nup_parse_hash_at to text.index_of(nup_parse_text, "#")
        if nup_parse_hash_at is not nothing then
            set nup_parse_fragment to text.slice(nup_parse_text, nup_parse_hash_at + 1, length(nup_parse_text) - nup_parse_hash_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_hash_at)
        end
        if nup_parse_fragment is not nothing then
            validate_percent_encoding(nup_parse_fragment, "fragment")
        end

        set nup_parse_query to nothing
        set nup_parse_question_at to text.index_of(nup_parse_text, "?")
        if nup_parse_question_at is not nothing then
            set nup_parse_query to text.slice(nup_parse_text, nup_parse_question_at + 1, length(nup_parse_text) - nup_parse_question_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_question_at)
        end
        if nup_parse_query is not nothing then
            validate_percent_encoding(nup_parse_query, "query")
        end

        set nup_parse_scheme to nothing
        set nup_parse_colon_at to text.index_of(nup_parse_text, ":")
        if nup_parse_colon_at is not nothing then
            set nup_parse_possible_scheme to text.slice(nup_parse_text, 0, nup_parse_colon_at)
            if is_scheme(nup_parse_possible_scheme) then
                set nup_parse_scheme to lowercase(nup_parse_possible_scheme)
                set nup_parse_text to text.slice(nup_parse_text, nup_parse_colon_at + 1, length(nup_parse_text) - nup_parse_colon_at - 1)
            end
        end

        set nup_parse_authority to nothing
        set nup_parse_userinfo to nothing
        set nup_parse_username to nothing
        set nup_parse_password to nothing
        set nup_parse_host to nothing
        set nup_parse_port to nothing

        if starts_with(nup_parse_text, "//") then
            set nup_parse_after to text.slice(nup_parse_text, 2, length(nup_parse_text) - 2)
            set nup_parse_slash_at to text.index_of(nup_parse_after, "/")
            if nup_parse_slash_at is nothing then
                set nup_parse_authority to nup_parse_after
                set nup_parse_text to ""
            else
                set nup_parse_authority to text.slice(nup_parse_after, 0, nup_parse_slash_at)
                set nup_parse_text to text.slice(nup_parse_after, nup_parse_slash_at, length(nup_parse_after) - nup_parse_slash_at)
            end
            set nup_parse_authority_parts to parse_authority(nup_parse_authority)
            set nup_parse_userinfo to nup_parse_authority_parts.userinfo
            set nup_parse_username to nup_parse_authority_parts.username
            set nup_parse_password to nup_parse_authority_parts.password
            set nup_parse_host to nup_parse_authority_parts.host
            set nup_parse_port to nup_parse_authority_parts.port
        end
        if nup_parse_userinfo is not nothing then
            validate_percent_encoding(nup_parse_userinfo, "userinfo")
        end

        validate_percent_encoding(nup_parse_text, "path")
        set nup_parse_path to nup_parse_text
        if nup_parse_authority is not nothing then
            if nup_parse_path is not "" and not starts_with(nup_parse_path, "/") then
                refuse("a URI with an authority must have an empty or absolute path")
            end
        end
        if nup_parse_authority is nothing and starts_with(nup_parse_path, "//") then
            refuse("a URI without an authority cannot start its path with '//'")
        end
        if nup_parse_query is nothing then
            set nup_parse_pairs to []
            set nup_parse_params to entries_to_record([])
        else
            set nup_parse_pairs to query_pairs(nup_parse_query)
            set nup_parse_params to query_record_from_pairs(nup_parse_pairs)
        end

        set nup_parse_result to {
            scheme: nup_parse_scheme,
            authority: nup_parse_authority,
            userinfo: nup_parse_userinfo,
            username: nup_parse_username,
            password: nup_parse_password,
            host: nup_parse_host,
            port: nup_parse_port,
            path: nup_parse_path,
            query: nup_parse_query,
            fragment: nup_parse_fragment,
            query_params: nup_parse_params,
            query_pairs: nup_parse_pairs,
            href: ""
        }
        set nup_parse_result.href to format_uri(nup_parse_result)
        give back nup_parse_result
    end

    to default_port(scheme)
        if scheme is "http" or scheme is "ws" then
            give back 80
        end
        if scheme is "https" or scheme is "wss" then
            give back 443
        end
        if scheme is "ftp" then
            give back 21
        end
        give back nothing
    end

    to normalize_uri(value)
        if is_record(value) then
            set nup_norm_input to format_uri(value)
        else if is_text(value) then
            set nup_norm_input to value
        else
            refuse("normalize_uri expects a text URI or a parsed URI record")
        end

        set nup_norm_parsed to parse_uri(nup_norm_input)

        set nup_norm_username to nup_norm_parsed.username
        set nup_norm_password to nup_norm_parsed.password
        set nup_norm_userinfo to nup_norm_parsed.userinfo
        if nup_norm_username is not nothing then
            set nup_norm_username to percent_normalize(nup_norm_username)
            if nup_norm_password is not nothing then
                set nup_norm_password to percent_normalize(nup_norm_password)
            end
            if nup_norm_userinfo is not nothing then
                if nup_norm_password is not nothing then
                    set nup_norm_userinfo to nup_norm_username + ":" + nup_norm_password
                else
                    set nup_norm_userinfo to nup_norm_username
                end
            end
        else
            if nup_norm_password is not nothing then
                set nup_norm_password to percent_normalize(nup_norm_password)
            end
            if nup_norm_userinfo is not nothing then
                set nup_norm_userinfo to percent_normalize(nup_norm_userinfo)
            end
        end

        set nup_norm_host to nup_norm_parsed.host
        if nup_norm_host is not nothing then
            set nup_norm_host to normalize_host(nup_norm_host)
        end

        set nup_norm_port to nup_norm_parsed.port
        set nup_norm_default to default_port(nup_norm_parsed.scheme)
        if nup_norm_port is not nothing and nup_norm_default is not nothing and nup_norm_port is nup_norm_default then
            set nup_norm_port to nothing
        end

        set nup_norm_path to nup_norm_parsed.path
        if nup_norm_path is not nothing then
            set nup_norm_path to percent_normalize(nup_norm_path)
            set nup_norm_path_absolute to starts_with(nup_norm_path, "/")
            set nup_norm_path_relative to no
            if nup_norm_parsed.scheme is nothing and nup_norm_parsed.authority is nothing then
                if nup_norm_path_absolute is no then
                    set nup_norm_path_relative to yes
                end
            end
            set nup_norm_path_has_host to nup_norm_parsed.authority is not nothing
            set nup_norm_path to normalize_path(nup_norm_path, nup_norm_path_relative, nup_norm_path_absolute, nup_norm_path_has_host)
        end

        set nup_norm_query to nup_norm_parsed.query
        if nup_norm_query is not nothing then
            set nup_norm_query to percent_normalize(nup_norm_query)
        end

        set nup_norm_fragment to nup_norm_parsed.fragment
        if nup_norm_fragment is not nothing then
            set nup_norm_fragment to percent_normalize(nup_norm_fragment)
        end

        set nup_norm_result to {
            scheme: nup_norm_parsed.scheme,
            authority: nup_norm_parsed.authority,
            userinfo: nup_norm_userinfo,
            username: nup_norm_username,
            password: nup_norm_password,
            host: nup_norm_host,
            port: nup_norm_port,
            path: nup_norm_path,
            query: nup_norm_query,
            fragment: nup_norm_fragment
        }
        give back format_uri(nup_norm_result)
    end

    to filter_empty_middle(items)
        set nup_fem_result to []
        set nup_fem_index to 0
        set nup_fem_total to length(items)
        while nup_fem_index is less than nup_fem_total
            set nup_fem_item to items[nup_fem_index]
            if nup_fem_index is 0 or nup_fem_index is nup_fem_total - 1 or nup_fem_item is not "" then
                append("nup_fem_result", nup_fem_item)
            end
            set nup_fem_index to nup_fem_index + 1
        end
        give back nup_fem_result
    end

    to resolve_relative_base_path(base_path, reference_path)
        set nup_rrp_base_parts to text.split(base_path, "/")
        set nup_rrp_base_total to length(nup_rrp_base_parts)
        set nup_rrp_base_limit to nup_rrp_base_total
        if nup_rrp_base_total is greater than 0 then
            if nup_rrp_base_parts[nup_rrp_base_total - 1] is not "" then
                set nup_rrp_base_limit to nup_rrp_base_total - 1
            end
        end

        set nup_rrp_segments to []
        if starts_with(reference_path, "/") then
            set nup_rrp_segments to text.split(reference_path, "/")
        else
            set nup_rrp_base_index to 0
            while nup_rrp_base_index is less than nup_rrp_base_limit
                append("nup_rrp_segments", nup_rrp_base_parts[nup_rrp_base_index])
                set nup_rrp_base_index to nup_rrp_base_index + 1
            end
            set nup_rrp_reference_parts to text.split(reference_path, "/")
            set nup_rrp_reference_total to length(nup_rrp_reference_parts)
            set nup_rrp_reference_index to 0
            while nup_rrp_reference_index is less than nup_rrp_reference_total
                append("nup_rrp_segments", nup_rrp_reference_parts[nup_rrp_reference_index])
                set nup_rrp_reference_index to nup_rrp_reference_index + 1
            end
            set nup_rrp_segments to filter_empty_middle(nup_rrp_segments)
        end

        set nup_rrp_segments_store to []
        set nup_rrp_parents to []
        set nup_rrp_top to -1
        for each nup_rrp_segment in nup_rrp_segments
            if nup_rrp_segment is ".." then
                if nup_rrp_top is greater than or equal to 0 then
                    set nup_rrp_top to nup_rrp_parents[nup_rrp_top]
                end
            else if nup_rrp_segment is not "." then
                append("nup_rrp_segments_store", nup_rrp_segment)
                append("nup_rrp_parents", nup_rrp_top)
                set nup_rrp_top to length(nup_rrp_segments_store) - 1
            end
        end

        set nup_rrp_output to reconstruct_segments(nup_rrp_segments_store, nup_rrp_parents, nup_rrp_top)
        set nup_rrp_segment_total to length(nup_rrp_segments)
        if nup_rrp_segment_total is greater than 0 then
            set nup_rrp_last to nup_rrp_segments[nup_rrp_segment_total - 1]
            if nup_rrp_last is "." or nup_rrp_last is ".." then
                append("nup_rrp_output", "")
            end
        end

        set nup_rrp_joined to join(nup_rrp_output, "/")
        if nup_rrp_joined is "" then
            give back "/"
        end
        if starts_with(base_path, "/") and not starts_with(nup_rrp_joined, "/") then
            give back "/" + nup_rrp_joined
        end
        give back nup_rrp_joined
    end

    to merge_path(base, reference_path)
        if base.authority is not nothing and base.path is "" then
            give back "/" + reference_path
        end
        set nup_merge_slash to text.last_index_of(base.path, "/")
        if nup_merge_slash is nothing then
            give back reference_path
        end
        give back text.slice(base.path, 0, nup_merge_slash + 1) + reference_path
    end

    to join_uri(base_text, reference_text)
        if not is_text(base_text) then
            refuse("join_uri expects a text base URI")
        end
        if not is_text(reference_text) then
            refuse("join_uri expects a text reference URI")
        end

        set nup_join_base to parse_uri(base_text)
        set nup_join_ref to parse_uri(reference_text)

        if nup_join_ref.scheme is not nothing then
            set nup_join_absolute to {
                scheme: nup_join_ref.scheme,
                authority: nup_join_ref.authority,
                userinfo: nup_join_ref.userinfo,
                username: nup_join_ref.username,
                password: nup_join_ref.password,
                host: nup_join_ref.host,
                port: nup_join_ref.port,
                path: remove_dot_segments(nup_join_ref.path),
                query: nup_join_ref.query,
                fragment: nup_join_ref.fragment
            }
            give back format_uri(nup_join_absolute)
        end

        set nup_join_target to {
            scheme: nup_join_base.scheme,
            authority: nup_join_base.authority,
            userinfo: nup_join_base.userinfo,
            username: nup_join_base.username,
            password: nup_join_base.password,
            host: nup_join_base.host,
            port: nup_join_base.port,
            path: nup_join_base.path,
            query: nup_join_base.query,
            fragment: nup_join_ref.fragment
        }

        if nup_join_ref.authority is not nothing then
            set nup_join_target.authority to nup_join_ref.authority
            set nup_join_target.userinfo to nup_join_ref.userinfo
            set nup_join_target.username to nup_join_ref.username
            set nup_join_target.password to nup_join_ref.password
            set nup_join_target.host to nup_join_ref.host
            set nup_join_target.port to nup_join_ref.port
            set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
            set nup_join_target.query to nup_join_ref.query
        else
            if nup_join_ref.path is "" then
                if nup_join_ref.query is not nothing then
                    set nup_join_target.query to nup_join_ref.query
                end
            else
                if nup_join_base.scheme is nothing and nup_join_base.authority is nothing then
                    set nup_join_target.path to resolve_relative_base_path(nup_join_base.path, nup_join_ref.path)
                else if starts_with(nup_join_ref.path, "/") then
                    set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
                else
                    set nup_join_target.path to remove_dot_segments(merge_path(nup_join_base, nup_join_ref.path))
                end
                set nup_join_target.query to nup_join_ref.query
            end
        end

        give back format_uri(nup_join_target)
    end

    export parse_uri, normalize_uri, join_uri, query_pairs, format_uri
end
