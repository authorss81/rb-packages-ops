module net_ipv6_addr
    to nia_hex_digit(value)
        if value < 10 then
            give back to_text(value)
        end
        give back text.slice("abcdef", value - 10, 1)
    end

    to nia_u16_to_hex_short(value)
        if value is 0 then
            give back "0"
        end
        set nia_short_result to ""
        set nia_short_remaining to value
        while nia_short_remaining > 0
            set nia_short_digit to nia_short_remaining % 16
            set nia_short_result to nia_hex_digit(nia_short_digit) + nia_short_result
            set nia_short_remaining to math.floor(nia_short_remaining / 16)
        end
        give back nia_short_result
    end

    to nia_u16_to_hex4(value)
        set nia_hex4_first to math.floor(value / 4096) % 16
        set nia_hex4_second to math.floor(value / 256) % 16
        set nia_hex4_third to math.floor(value / 16) % 16
        set nia_hex4_fourth to value % 16
        give back nia_hex_digit(nia_hex4_first) + nia_hex_digit(nia_hex4_second) + nia_hex_digit(nia_hex4_third) + nia_hex_digit(nia_hex4_fourth)
    end

    to nia_hextet_value(value)
        if not is_text(value) then
            give back nothing
        end
        set nia_hextet_length to length(value)
        if nia_hextet_length < 1 or nia_hextet_length > 4 then
            give back nothing
        end
        set nia_hextet_lower to lowercase(value)
        set nia_hextet_number to 0
        set nia_hextet_index to 0
        while nia_hextet_index < nia_hextet_length
            set nia_hextet_character to text.slice(nia_hextet_lower, nia_hextet_index, 1)
            set nia_hextet_digit to text.index_of("0123456789abcdef", nia_hextet_character)
            if nia_hextet_digit is nothing then
                give back nothing
            end
            set nia_hextet_number to nia_hextet_number * 16 + nia_hextet_digit
            set nia_hextet_index to nia_hextet_index + 1
        end
        give back nia_hextet_number
    end

    to nia_octet_value(value)
        if not is_text(value) then
            give back nothing
        end
        set nia_octet_length to length(value)
        if nia_octet_length < 1 or nia_octet_length > 3 then
            give back nothing
        end
        if nia_octet_length > 1 and text.slice(value, 0, 1) is "0" then
            give back nothing
        end
        set nia_octet_number to 0
        set nia_octet_index to 0
        while nia_octet_index < nia_octet_length
            set nia_octet_character to text.slice(value, nia_octet_index, 1)
            set nia_octet_digit to text.index_of("0123456789", nia_octet_character)
            if nia_octet_digit is nothing then
                give back nothing
            end
            set nia_octet_number to nia_octet_number * 10 + nia_octet_digit
            set nia_octet_index to nia_octet_index + 1
        end
        if nia_octet_number > 255 then
            give back nothing
        end
        give back nia_octet_number
    end

    to nia_parse_ipv4_tail(value)
        if not is_text(value) then
            give back nothing
        end
        set nia_tail_parts to split(value, ".")
        if length(nia_tail_parts) is not 4 then
            give back nothing
        end
        set nia_tail_octets to []
        for each nia_tail_part in nia_tail_parts
            set nia_tail_octet to nia_octet_value(nia_tail_part)
            if nia_tail_octet is nothing then
                give back nothing
            end
            set nia_tail_octets to push(nia_tail_octets, nia_tail_octet)
        end
        give back nia_tail_octets
    end

    to nia_parse_groups(body)
        set nia_double_index to text.index_of(body, "::")
        if nia_double_index is nothing then
            set nia_plain_parts to split(body, ":")
            if length(nia_plain_parts) is not 8 then
                give back nothing
            end
            set nia_plain_groups to []
            for each nia_plain_part in nia_plain_parts
                set nia_plain_value to nia_hextet_value(nia_plain_part)
                if nia_plain_value is nothing then
                    give back nothing
                end
                set nia_plain_groups to push(nia_plain_groups, nia_plain_value)
            end
            give back nia_plain_groups
        end
        if contains(body, ":::") then
            give back nothing
        end
        set nia_right_text to text.slice(body, nia_double_index + 2, length(body) - nia_double_index - 2)
        if text.index_of(nia_right_text, "::") is not nothing then
            give back nothing
        end
        set nia_left_text to text.slice(body, 0, nia_double_index)
        set nia_left_groups to []
        if length(nia_left_text) > 0 then
            set nia_left_parts to split(nia_left_text, ":")
            for each nia_left_part in nia_left_parts
                set nia_left_value to nia_hextet_value(nia_left_part)
                if nia_left_value is nothing then
                    give back nothing
                end
                set nia_left_groups to push(nia_left_groups, nia_left_value)
            end
        end
        set nia_right_groups to []
        if length(nia_right_text) > 0 then
            set nia_right_parts to split(nia_right_text, ":")
            for each nia_right_part in nia_right_parts
                set nia_right_value to nia_hextet_value(nia_right_part)
                if nia_right_value is nothing then
                    give back nothing
                end
                set nia_right_groups to push(nia_right_groups, nia_right_value)
            end
        end
        set nia_explicit_count to length(nia_left_groups) + length(nia_right_groups)
        if nia_explicit_count >= 8 then
            give back nothing
        end
        set nia_zero_count to 8 - nia_explicit_count
        set nia_combined to []
        for each nia_left_group in nia_left_groups
            set nia_combined to push(nia_combined, nia_left_group)
        end
        set nia_zero_index to 0
        while nia_zero_index < nia_zero_count
            set nia_combined to push(nia_combined, 0)
            set nia_zero_index to nia_zero_index + 1
        end
        for each nia_right_group in nia_right_groups
            set nia_combined to push(nia_combined, nia_right_group)
        end
        give back nia_combined
    end

    to parse_ipv6(value)
        if not is_text(value) then
            give back nothing
        end
        set nia_parse_text to text.trim(value)
        if length(nia_parse_text) is 0 then
            give back nothing
        end
        if contains(nia_parse_text, "%") then
            give back nothing
        end
        if contains(nia_parse_text, "/") then
            give back nothing
        end
        set nia_parse_body to nia_parse_text
        if contains(nia_parse_body, ".") then
            set nia_last_colon to text.last_index_of(nia_parse_body, ":")
            if nia_last_colon is nothing then
                give back nothing
            end
            set nia_tail_text to text.slice(nia_parse_body, nia_last_colon + 1, length(nia_parse_body) - nia_last_colon - 1)
            set nia_tail_octets to nia_parse_ipv4_tail(nia_tail_text)
            if nia_tail_octets is nothing then
                give back nothing
            end
            set nia_tail_high to nia_tail_octets[0] * 256 + nia_tail_octets[1]
            set nia_tail_low to nia_tail_octets[2] * 256 + nia_tail_octets[3]
            set nia_parse_body to text.slice(nia_parse_body, 0, nia_last_colon + 1) + nia_u16_to_hex_short(nia_tail_high) + ":" + nia_u16_to_hex_short(nia_tail_low)
        end
        give back nia_parse_groups(nia_parse_body)
    end

    to nia_normalize(value)
        if is_text(value) then
            give back parse_ipv6(value)
        end
        if not is_list(value) then
            give back nothing
        end
        if length(value) is not 8 then
            give back nothing
        end
        set nia_normalized to []
        for each nia_normal_item in value
            if not is_number(nia_normal_item) then
                give back nothing
            end
            if not (nia_normal_item is math.floor(nia_normal_item)) then
                give back nothing
            end
            if nia_normal_item < 0 or nia_normal_item > 65535 then
                give back nothing
            end
            set nia_normalized to push(nia_normalized, nia_normal_item)
        end
        give back nia_normalized
    end

    to format_ipv6(value)
        set nia_format_groups to nia_normalize(value)
        if nia_format_groups is nothing then
            give back nothing
        end
        set nia_format_parts to []
        for each nia_format_group in nia_format_groups
            set nia_format_parts to push(nia_format_parts, nia_u16_to_hex4(nia_format_group))
        end
        give back join(nia_format_parts, ":")
    end

    to compress_ipv6(value)
        set nia_compress_groups to nia_normalize(value)
        if nia_compress_groups is nothing then
            give back nothing
        end
        set nia_best_start to -1
        set nia_best_length to 0
        set nia_scan_index to 0
        while nia_scan_index < 8
            if nia_compress_groups[nia_scan_index] is 0 then
                set nia_run_start to nia_scan_index
                while nia_scan_index < 8
                    if nia_compress_groups[nia_scan_index] is not 0 then
                        break
                    end
                    set nia_scan_index to nia_scan_index + 1
                end
                set nia_run_length to nia_scan_index - nia_run_start
                if nia_run_length > nia_best_length and nia_run_length >= 2 then
                    set nia_best_start to nia_run_start
                    set nia_best_length to nia_run_length
                end
            else
                set nia_scan_index to nia_scan_index + 1
            end
        end
        if nia_best_start < 0 then
            set nia_full_parts to []
            for each nia_full_group in nia_compress_groups
                set nia_full_parts to push(nia_full_parts, nia_u16_to_hex_short(nia_full_group))
            end
            give back join(nia_full_parts, ":")
        end
        set nia_compress_left to ""
        set nia_left_index to 0
        while nia_left_index < nia_best_start
            if length(nia_compress_left) > 0 then
                set nia_compress_left to nia_compress_left + ":"
            end
            set nia_compress_left to nia_compress_left + nia_u16_to_hex_short(nia_compress_groups[nia_left_index])
            set nia_left_index to nia_left_index + 1
        end
        set nia_compress_right to ""
        set nia_right_index to nia_best_start + nia_best_length
        while nia_right_index < 8
            if length(nia_compress_right) > 0 then
                set nia_compress_right to nia_compress_right + ":"
            end
            set nia_compress_right to nia_compress_right + nia_u16_to_hex_short(nia_compress_groups[nia_right_index])
            set nia_right_index to nia_right_index + 1
        end
        if length(nia_compress_left) is 0 then
            give back "::" + nia_compress_right
        end
        if length(nia_compress_right) is 0 then
            give back nia_compress_left + "::"
        end
        give back nia_compress_left + "::" + nia_compress_right
    end

    to is_loopback(value)
        set nia_loopback_groups to nia_normalize(value)
        if nia_loopback_groups is nothing then
            give back no
        end
        set nia_loopback_index to 0
        while nia_loopback_index < 7
            if nia_loopback_groups[nia_loopback_index] is not 0 then
                give back no
            end
            set nia_loopback_index to nia_loopback_index + 1
        end
        if nia_loopback_groups[7] is 1 then
            give back yes
        end
        give back no
    end

    to is_link_local(value)
        set nia_link_groups to nia_normalize(value)
        if nia_link_groups is nothing then
            give back no
        end
        set nia_link_first to nia_link_groups[0]
        if nia_link_first >= 65152 and nia_link_first <= 65215 then
            give back yes
        end
        give back no
    end

    export parse_ipv6, format_ipv6, compress_ipv6, is_loopback, is_link_local
end
