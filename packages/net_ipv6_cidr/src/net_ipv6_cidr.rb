module net_ipv6_cidr
    constant NIC_HEX to "0123456789abcdef"
    constant NIC_DEC to "0123456789"
    constant NIC_SAFE_CHARS to "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ._-+%:"
    constant NIC_MAX_TEXT to 64
    constant NIC_MAX_RAW_TEXT to 256
    constant NIC_MAX_NESTING to 64
    to _nic_ok(groups)
        give back {ok: yes, groups: groups}
    end
    to _nic_err(kind, detail)
        give back {ok: no, kind: kind, detail: detail}
    end
    to _nic_fail(kind, detail)
        assert(no, "net_ipv6_cidr: " + kind + ": " + detail)
        give back nothing
    end
    to _nic_hex_digit(value)
        give back text.slice(NIC_HEX, value, 1)
    end
    to _nic_u16_short(value)
        if value is 0 then
            give back "0"
        end
        set nic_us_result to ""
        set nic_us_remaining to value
        while nic_us_remaining > 0
            set nic_us_digit to nic_us_remaining % 16
            set nic_us_result to _nic_hex_digit(nic_us_digit) + nic_us_result
            set nic_us_remaining to math.floor(nic_us_remaining / 16)
        end
        give back nic_us_result
    end
    to _nic_u16_hex4(value)
        set nic_h4_first to math.floor(value / 4096) % 16
        set nic_h4_second to math.floor(value / 256) % 16
        set nic_h4_third to math.floor(value / 16) % 16
        set nic_h4_fourth to value % 16
        give back _nic_hex_digit(nic_h4_first) + _nic_hex_digit(nic_h4_second) + _nic_hex_digit(nic_h4_third) + _nic_hex_digit(nic_h4_fourth)
    end
    to _nic_has_space(value)
        if text.index_of(value, " ") is not nothing then
            give back yes
        end
        if text.index_of(value, "\t") is not nothing then
            give back yes
        end
        if text.index_of(value, "\n") is not nothing then
            give back yes
        end
        if text.index_of(value, "\r") is not nothing then
            give back yes
        end
        give back no
    end
    to _nic_is_ascii_whitespace(value)
        if value is "" then
            give back no
        end
        if text.index_of(" \t\n\r", value) is nothing then
            give back no
        end
        give back yes
    end
    to _nic_trim_ascii(value)
        set nic_ta_start to 0
        set nic_ta_end to length(value)
        while nic_ta_start < nic_ta_end
            if not _nic_is_ascii_whitespace(text.slice(value, nic_ta_start, 1)) then
                break
            end
            set nic_ta_start to nic_ta_start + 1
        end
        while nic_ta_end > nic_ta_start
            if not _nic_is_ascii_whitespace(text.slice(value, nic_ta_end - 1, 1)) then
                break
            end
            set nic_ta_end to nic_ta_end - 1
        end
        give back text.slice(value, nic_ta_start, nic_ta_end - nic_ta_start)
    end
    to _nic_safe_fragment(value)
        if not is_text(value) then
            give back ""
        end
        set nic_sf_result to ""
        set nic_sf_index to 0
        while nic_sf_index < length(value) and nic_sf_index < 16
            set nic_sf_char to text.slice(value, nic_sf_index, 1)
            if text.index_of(NIC_SAFE_CHARS, nic_sf_char) is nothing then
                set nic_sf_result to nic_sf_result + "?"
            else
                set nic_sf_result to nic_sf_result + nic_sf_char
            end
            set nic_sf_index to nic_sf_index + 1
        end
        if length(value) > 16 then
            set nic_sf_result to nic_sf_result + "..."
        end
        give back nic_sf_result
    end
    to _nic_hextet_value(value)
        if not is_text(value) then
            give back nothing
        end
        set nic_ht_len to length(value)
        if nic_ht_len < 1 or nic_ht_len > 4 then
            give back nothing
        end
        set nic_ht_lower to lowercase(value)
        set nic_ht_number to 0
        set nic_ht_index to 0
        while nic_ht_index < nic_ht_len
            set nic_ht_char to text.slice(nic_ht_lower, nic_ht_index, 1)
            set nic_ht_digit to text.index_of(NIC_HEX, nic_ht_char)
            if nic_ht_digit is nothing then
                give back nothing
            end
            set nic_ht_number to nic_ht_number * 16 + nic_ht_digit
            set nic_ht_index to nic_ht_index + 1
        end
        give back nic_ht_number
    end
    to _nic_octet_value(value)
        if not is_text(value) then
            give back nothing
        end
        set nic_oct_len to length(value)
        if nic_oct_len < 1 or nic_oct_len > 3 then
            give back nothing
        end
        if nic_oct_len > 1 and text.slice(value, 0, 1) is "0" then
            give back nothing
        end
        set nic_oct_number to 0
        set nic_oct_index to 0
        while nic_oct_index < nic_oct_len
            set nic_oct_char to text.slice(value, nic_oct_index, 1)
            set nic_oct_digit to text.index_of(NIC_DEC, nic_oct_char)
            if nic_oct_digit is nothing then
                give back nothing
            end
            set nic_oct_number to nic_oct_number * 10 + nic_oct_digit
            set nic_oct_index to nic_oct_index + 1
        end
        if nic_oct_number > 255 then
            give back nothing
        end
        give back nic_oct_number
    end
    to _nic_parse_ipv4_tail(value)
        if not is_text(value) then
            give back nothing
        end
        set nic_ipt_parts to split(value, ".")
        if length(nic_ipt_parts) is not 4 then
            give back nothing
        end
        set nic_ipt_octets to []
        for each nic_ipt_part in nic_ipt_parts
            set nic_ipt_octet to _nic_octet_value(nic_ipt_part)
            if nic_ipt_octet is nothing then
                give back nothing
            end
            set nic_ipt_octets to push(nic_ipt_octets, nic_ipt_octet)
        end
        give back nic_ipt_octets
    end
    to _nic_parse_half_groups(value, side)
        set nic_phg_groups to []
        if length(value) is 0 then
            give back _nic_ok(nic_phg_groups)
        end
        set nic_phg_parts to split(value, ":")
        for each nic_phg_part in nic_phg_parts
            if length(nic_phg_part) is 0 then
                give back _nic_err("empty_group", "empty hextet on the " + side + " side of '::'")
            end
            set nic_phg_value to _nic_hextet_value(nic_phg_part)
            if nic_phg_value is nothing then
                give back _nic_err("invalid_group", "hextet '" + _nic_safe_fragment(nic_phg_part) + "' is not one to four hexadecimal digits")
            end
            set nic_phg_groups to push(nic_phg_groups, nic_phg_value)
        end
        give back _nic_ok(nic_phg_groups)
    end
    to _nic_parse_plain_groups(value)
        set nic_ppg_parts to split(value, ":")
        if length(nic_ppg_parts) is not 8 then
            give back _nic_err("group_count", "an address without '::' must contain exactly eight hextets")
        end
        set nic_ppg_groups to []
        for each nic_ppg_part in nic_ppg_parts
            if length(nic_ppg_part) is 0 then
                give back _nic_err("empty_group", "an address may not contain empty hextets")
            end
            set nic_ppg_value to _nic_hextet_value(nic_ppg_part)
            if nic_ppg_value is nothing then
                give back _nic_err("invalid_group", "hextet '" + _nic_safe_fragment(nic_ppg_part) + "' is not one to four hexadecimal digits")
            end
            set nic_ppg_groups to push(nic_ppg_groups, nic_ppg_value)
        end
        give back _nic_ok(nic_ppg_groups)
    end
    to _nic_parse_groups(body)
        set nic_pg_double to text.index_of(body, "::")
        if nic_pg_double is nothing then
            give back _nic_parse_plain_groups(body)
        end
        if contains(body, ":::") then
            give back _nic_err("multiple_compression", "'::' must be exactly two colons and may appear only once")
        end
        set nic_pg_right_text to text.slice(body, nic_pg_double + 2, length(body) - nic_pg_double - 2)
        if text.index_of(nic_pg_right_text, "::") is not nothing then
            give back _nic_err("multiple_compression", "'::' may appear at most once")
        end
        set nic_pg_left_text to text.slice(body, 0, nic_pg_double)
        set nic_pg_left to _nic_parse_half_groups(nic_pg_left_text, "left")
        if not nic_pg_left.ok then
            give back nic_pg_left
        end
        set nic_pg_right to _nic_parse_half_groups(nic_pg_right_text, "right")
        if not nic_pg_right.ok then
            give back nic_pg_right
        end
        set nic_pg_explicit to length(nic_pg_left.groups) + length(nic_pg_right.groups)
        if nic_pg_explicit >= 8 then
            give back _nic_err("group_count", "'::' must stand for at least one zero hextet")
        end
        set nic_pg_zero_count to 8 - nic_pg_explicit
        set nic_pg_combined to []
        for each nic_pg_left_group in nic_pg_left.groups
            set nic_pg_combined to push(nic_pg_combined, nic_pg_left_group)
        end
        set nic_pg_zero_index to 0
        while nic_pg_zero_index < nic_pg_zero_count
            set nic_pg_combined to push(nic_pg_combined, 0)
            set nic_pg_zero_index to nic_pg_zero_index + 1
        end
        for each nic_pg_right_group in nic_pg_right.groups
            set nic_pg_combined to push(nic_pg_combined, nic_pg_right_group)
        end
        give back _nic_ok(nic_pg_combined)
    end
    to _nic_try_parse_ipv6(value)
        if not is_text(value) then
            give back _nic_err("invalid_type", "IPv6 address must be text")
        end
        if length(value) > NIC_MAX_RAW_TEXT then
            give back _nic_err("input_too_long", "IPv6 text is too long")
        end
        set nic_tp_text to _nic_trim_ascii(value)
        if length(nic_tp_text) > NIC_MAX_TEXT then
            give back _nic_err("input_too_long", "IPv6 text is too long")
        end
        if length(nic_tp_text) is 0 then
            give back _nic_err("empty_address", "IPv6 address must not be empty")
        end
        if contains(nic_tp_text, "%") then
            give back _nic_err("zone_id", "zone identifiers are not supported")
        end
        if contains(nic_tp_text, "/") then
            if text.index_of(nic_tp_text, "/") is not text.last_index_of(nic_tp_text, "/") then
                give back _nic_err("invalid_prefix", "CIDR text may contain only one '/'")
            end
            set nic_tp_slash to text.index_of(nic_tp_text, "/")
            set nic_tp_prefix_text to text.slice(nic_tp_text, nic_tp_slash + 1, length(nic_tp_text) - nic_tp_slash - 1)
            set nic_tp_prefix to _nic_prefix_value(nic_tp_prefix_text)
            if nic_tp_prefix is nothing then
                give back _nic_err("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
            end
            give back _nic_err("unexpected_prefix", "parse_ipv6 accepts addresses only; use parse_cidr6 for CIDR text")
        end
        if _nic_has_space(nic_tp_text) then
            give back _nic_err("invalid_character", "whitespace inside an IPv6 address is not allowed")
        end
        set nic_tp_body to nic_tp_text
        if contains(nic_tp_body, ".") then
            set nic_tp_last_colon to text.last_index_of(nic_tp_body, ":")
            if nic_tp_last_colon is nothing then
                give back _nic_err("invalid_ipv4", "an embedded IPv4 address requires an IPv6 prefix")
            end
            set nic_tp_tail to text.slice(nic_tp_body, nic_tp_last_colon + 1, length(nic_tp_body) - nic_tp_last_colon - 1)
            set nic_tp_octets to _nic_parse_ipv4_tail(nic_tp_tail)
            if nic_tp_octets is nothing then
                give back _nic_err("invalid_ipv4", "embedded IPv4 tail must be four decimal octets in 0-255 without leading zeros")
            end
            set nic_tp_high to nic_tp_octets[0] * 256 + nic_tp_octets[1]
            set nic_tp_low to nic_tp_octets[2] * 256 + nic_tp_octets[3]
            set nic_tp_body to text.slice(nic_tp_body, 0, nic_tp_last_colon + 1) + _nic_u16_short(nic_tp_high) + ":" + _nic_u16_short(nic_tp_low)
        end
        return _nic_parse_groups(nic_tp_body)
    end
    to _nic_has_field(record, names)
        if not is_record(record) then
            give back no
        end
        set nic_hf_names to keys(record)
        set nic_hf_index to 0
        while nic_hf_index < length(names)
            set nic_hf_wanted to names[nic_hf_index]
            set nic_hf_scan to 0
            while nic_hf_scan < length(nic_hf_names)
                if nic_hf_names[nic_hf_scan] is nic_hf_wanted then
                    give back yes
                end
                set nic_hf_scan to nic_hf_scan + 1
            end
            set nic_hf_index to nic_hf_index + 1
        end
        give back no
    end
    to _nic_record_field_check(record)
        set nic_rfc_prefix_field to _nic_field_any(record, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
        if _nic_has_field(record, ["prefix", "prefix_len", "prefix_length", "bits"]) then
            if _nic_prefix_value(nic_rfc_prefix_field) is nothing then
                give back _nic_err("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
            end
            give back _nic_ok(nothing)
        end
        set nic_rfc_address_field to _nic_field_any(record, ["address", "addr", "host", "ip", "groups", "octets", "network_addr", "network", "first"], nothing)
        if is_text(nic_rfc_address_field) then
            if contains(nic_rfc_address_field, "/") then
                give back _nic_ok(nothing)
            end
        else if is_list(nic_rfc_address_field) then
            if length(nic_rfc_address_field) is 2 then
                give back _nic_ok(nothing)
            end
        else if is_record(nic_rfc_address_field) then
            give back _nic_ok(nothing)
        end
        if not _nic_has_field(record, ["cidr"]) then
            give back _nic_ok(nothing)
        end
        set nic_rfc_cidr_field to _nic_field_of(record, "cidr", nothing)
        if not is_text(nic_rfc_cidr_field) then
            give back _nic_err("invalid_record", "record cidr field must be address or CIDR text")
        end
        if length(nic_rfc_cidr_field) > NIC_MAX_RAW_TEXT then
            give back _nic_err("input_too_long", "CIDR text is too long")
        end
        set nic_rfc_cidr_text to _nic_trim_ascii(nic_rfc_cidr_field)
        if length(nic_rfc_cidr_text) is 0 then
            give back _nic_err("invalid_record", "record cidr field must not be empty")
        end
        set nic_rfc_slash to text.index_of(nic_rfc_cidr_text, "/")
        if nic_rfc_slash is nothing then
            set nic_rfc_address_result to _nic_try_parse_ipv6(nic_rfc_cidr_text)
            if not nic_rfc_address_result.ok then
                give back nic_rfc_address_result
            end
            give back _nic_ok(nothing)
        end
        set nic_rfc_rest to text.slice(nic_rfc_cidr_text, nic_rfc_slash + 1, length(nic_rfc_cidr_text) - nic_rfc_slash - 1)
        if text.index_of(nic_rfc_rest, "/") is not nothing then
            give back _nic_err("invalid_cidr", "CIDR text may contain only one '/'")
        end
        set nic_rfc_address_text to _nic_trim_ascii(text.slice(nic_rfc_cidr_text, 0, nic_rfc_slash))
        set nic_rfc_prefix_text to _nic_trim_ascii(nic_rfc_rest)
        if length(nic_rfc_address_text) is 0 then
            give back _nic_err("invalid_cidr", "CIDR address part must not be empty")
        end
        if length(nic_rfc_prefix_text) is 0 then
            give back _nic_err("invalid_cidr", "CIDR prefix part must not be empty")
        end
        if _nic_prefix_value(nic_rfc_prefix_text) is nothing then
            give back _nic_err("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
        end
        set nic_rfc_address_result to _nic_try_parse_ipv6(nic_rfc_address_text)
        if not nic_rfc_address_result.ok then
            give back nic_rfc_address_result
        end
        give back _nic_ok(nothing)
    end
    to _nic_try_groups_from_value(value)
        set nic_gfv_value to value
        set nic_gfv_depth to 0
        while nic_gfv_depth < NIC_MAX_NESTING
            if is_record(nic_gfv_value) then
                set nic_gfv_fields to _nic_record_field_check(nic_gfv_value)
                if not nic_gfv_fields.ok then
                    give back nic_gfv_fields
                end
                set nic_gfv_record to _nic_field_any(nic_gfv_value, ["address", "addr", "host", "ip", "groups", "octets", "network_addr", "network", "first"], nothing)
                if nic_gfv_record is nothing then
                    set nic_gfv_cidr_text to _nic_field_of(nic_gfv_value, "cidr", nothing)
                    if is_text(nic_gfv_cidr_text) then
                        set nic_gfv_record to nic_gfv_cidr_text
                    else
                        give back _nic_err("invalid_record", "record does not contain an IPv6 address field")
                    end
                end
                set nic_gfv_value to nic_gfv_record
                set nic_gfv_depth to nic_gfv_depth + 1
            else if is_list(nic_gfv_value) then
                if length(nic_gfv_value) is 8 then
                    set nic_gfv_groups to []
                    for each nic_gfv_item in nic_gfv_value
                        if not is_number(nic_gfv_item) then
                            give back _nic_err("invalid_group", "hextets must be numbers")
                        end
                        if not (nic_gfv_item is math.floor(nic_gfv_item)) then
                            give back _nic_err("invalid_group", "hextets must be integers")
                        end
                        if nic_gfv_item < 0 or nic_gfv_item > 65535 then
                            give back _nic_err("invalid_group", "hextets must be between 0 and 65535")
                        end
                        set nic_gfv_groups to push(nic_gfv_groups, nic_gfv_item)
                    end
                    give back _nic_ok(nic_gfv_groups)
                else if length(nic_gfv_value) is 2 then
                    set nic_gfv_value to nic_gfv_value[0]
                    set nic_gfv_depth to nic_gfv_depth + 1
                else
                    give back _nic_err("invalid_list", "an address list must contain exactly eight hextets")
                end
            else if is_text(nic_gfv_value) then
                if length(nic_gfv_value) > NIC_MAX_RAW_TEXT then
                    give back _nic_err("input_too_long", "IPv6 text is too long")
                end
                set nic_gfv_text to _nic_trim_ascii(nic_gfv_value)
                if length(nic_gfv_text) > NIC_MAX_TEXT then
                    give back _nic_err("input_too_long", "IPv6 text is too long")
                end
                if contains(nic_gfv_text, "/") then
                    set nic_gfv_cidr to _nic_try_parse_cidr6(nic_gfv_text, nothing)
                    if not nic_gfv_cidr.ok then
                        give back _nic_err(nic_gfv_cidr.kind, nic_gfv_cidr.detail)
                    end
                    give back _nic_ok(nic_gfv_cidr.cidr.groups)
                end
                give back _nic_try_parse_ipv6(nic_gfv_text)
            else
                give back _nic_err("invalid_type", "IPv6 address must be text, eight hextets, or a record")
            end
        end
        give back _nic_err("nesting_too_deep", "nested address wrappers exceed the maximum depth of 64")
    end
    to _nic_groups_from_value(value)
        set nic_ggv_result to _nic_try_groups_from_value(value)
        if not nic_ggv_result.ok then
            _nic_fail(nic_ggv_result.kind, nic_ggv_result.detail)
        end
        give back nic_ggv_result.groups
    end
    to _nic_is_mapped(groups)
        set nic_im_index to 0
        while nic_im_index < 5
            if not (groups[nic_im_index] is 0) then
                give back no
            end
            set nic_im_index to nic_im_index + 1
        end
        if groups[5] is 65535 then
            give back yes
        end
        give back no
    end
    to _nic_dotted_quad(groups)
        set nic_dq_high to groups[6]
        set nic_dq_low to groups[7]
        give back to_text(math.floor(nic_dq_high / 256)) + "." + to_text(nic_dq_high % 256) + "." + to_text(math.floor(nic_dq_low / 256)) + "." + to_text(nic_dq_low % 256)
    end
    to _nic_compress_groups(groups)
        set nic_cg_best_start to -1
        set nic_cg_best_len to 0
        set nic_cg_index to 0
        while nic_cg_index < 8
            if groups[nic_cg_index] is 0 then
                set nic_cg_run_start to nic_cg_index
                while nic_cg_index < 8
                    if not (groups[nic_cg_index] is 0) then
                        break
                    end
                    set nic_cg_index to nic_cg_index + 1
                end
                set nic_cg_run_len to nic_cg_index - nic_cg_run_start
                if nic_cg_run_len > nic_cg_best_len and nic_cg_run_len >= 2 then
                    set nic_cg_best_start to nic_cg_run_start
                    set nic_cg_best_len to nic_cg_run_len
                end
            else
                set nic_cg_index to nic_cg_index + 1
            end
        end
        if nic_cg_best_start < 0 then
            set nic_cg_full to []
            for each nic_cg_group in groups
                set nic_cg_full to push(nic_cg_full, _nic_u16_short(nic_cg_group))
            end
            give back join(nic_cg_full, ":")
        end
        set nic_cg_left to ""
        set nic_cg_left_index to 0
        while nic_cg_left_index < nic_cg_best_start
            if length(nic_cg_left) > 0 then
                set nic_cg_left to nic_cg_left + ":"
            end
            set nic_cg_left to nic_cg_left + _nic_u16_short(groups[nic_cg_left_index])
            set nic_cg_left_index to nic_cg_left_index + 1
        end
        set nic_cg_right to ""
        set nic_cg_right_index to nic_cg_best_start + nic_cg_best_len
        while nic_cg_right_index < 8
            if length(nic_cg_right) > 0 then
                set nic_cg_right to nic_cg_right + ":"
            end
            set nic_cg_right to nic_cg_right + _nic_u16_short(groups[nic_cg_right_index])
            set nic_cg_right_index to nic_cg_right_index + 1
        end
        if length(nic_cg_left) is 0 then
            give back "::" + nic_cg_right
        end
        if length(nic_cg_right) is 0 then
            give back nic_cg_left + "::"
        end
        give back nic_cg_left + "::" + nic_cg_right
    end
    to _nic_format_groups(groups)
        if _nic_is_mapped(groups) then
            give back "::ffff:" + _nic_dotted_quad(groups)
        end
        give back _nic_compress_groups(groups)
    end
    to _nic_prefix_value(value)
        if is_number(value) then
            if not (value is math.floor(value)) then
                give back nothing
            end
            if value < 0 or value > 128 then
                give back nothing
            end
            give back value
        end
        if not is_text(value) then
            give back nothing
        end
        set nic_pv_text to _nic_trim_ascii(value)
        set nic_pv_len to length(nic_pv_text)
        if nic_pv_len < 1 or nic_pv_len > 3 then
            give back nothing
        end
        if nic_pv_len > 1 and text.slice(nic_pv_text, 0, 1) is "0" then
            give back nothing
        end
        set nic_pv_number to 0
        set nic_pv_index to 0
        while nic_pv_index < nic_pv_len
            set nic_pv_char to text.slice(nic_pv_text, nic_pv_index, 1)
            set nic_pv_digit to text.index_of(NIC_DEC, nic_pv_char)
            if nic_pv_digit is nothing then
                give back nothing
            end
            set nic_pv_number to nic_pv_number * 10 + nic_pv_digit
            set nic_pv_index to nic_pv_index + 1
        end
        if nic_pv_number > 128 then
            give back nothing
        end
        give back nic_pv_number
    end
    to _nic_mask_groups(prefix)
        set nic_mg_groups to []
        set nic_mg_full to math.floor(prefix / 16)
        set nic_mg_rem to prefix % 16
        set nic_mg_index to 0
        while nic_mg_index < 8
            if nic_mg_index < nic_mg_full then
                set nic_mg_groups to push(nic_mg_groups, 65535)
            else if nic_mg_index is nic_mg_full and nic_mg_rem > 0 then
                set nic_mg_bits to 1
                set nic_mg_shift to nic_mg_rem
                while nic_mg_shift < 16
                    set nic_mg_bits to nic_mg_bits * 2
                    set nic_mg_shift to nic_mg_shift + 1
                end
                set nic_mg_groups to push(nic_mg_groups, 65536 - nic_mg_bits)
            else
                set nic_mg_groups to push(nic_mg_groups, 0)
            end
            set nic_mg_index to nic_mg_index + 1
        end
        give back nic_mg_groups
    end
    to _nic_host_mask_groups(prefix)
        set nic_hm_mask to _nic_mask_groups(prefix)
        set nic_hm_groups to []
        for each nic_hm_group in nic_hm_mask
            set nic_hm_groups to push(nic_hm_groups, 65535 - nic_hm_group)
        end
        give back nic_hm_groups
    end
    to _nic_apply_mask(groups, mask)
        set nic_am_result to []
        set nic_am_index to 0
        while nic_am_index < 8
            set nic_am_result to push(nic_am_result, _nic_band16(groups[nic_am_index], mask[nic_am_index]))
            set nic_am_index to nic_am_index + 1
        end
        give back nic_am_result
    end
    to _nic_band16(left, right)
        set nic_b16_result to 0
        set nic_b16_bit to 1
        set nic_b16_index to 0
        while nic_b16_index < 16
            set nic_b16_lbit to left % 2
            set nic_b16_rbit to right % 2
            if nic_b16_lbit is 1 and nic_b16_rbit is 1 then
                set nic_b16_result to nic_b16_result + nic_b16_bit
            end
            set nic_b16_bit to nic_b16_bit * 2
            set left to math.floor(left / 2)
            set right to math.floor(right / 2)
            set nic_b16_index to nic_b16_index + 1
        end
        give back nic_b16_result
    end
    to _nic_bor16(left, right)
        set nic_bo16_result to 0
        set nic_bo16_bit to 1
        set nic_bo16_index to 0
        while nic_bo16_index < 16
            set nic_bo16_lbit to left % 2
            set nic_bo16_rbit to right % 2
            if nic_bo16_lbit is 1 or nic_bo16_rbit is 1 then
                set nic_bo16_result to nic_bo16_result + nic_bo16_bit
            end
            set nic_bo16_bit to nic_bo16_bit * 2
            set left to math.floor(left / 2)
            set right to math.floor(right / 2)
            set nic_bo16_index to nic_bo16_index + 1
        end
        give back nic_bo16_result
    end
    to _nic_combine_groups(groups, mask)
        set nic_cg2_result to []
        set nic_cg2_index to 0
        while nic_cg2_index < 8
            set nic_cg2_result to push(nic_cg2_result, _nic_bor16(groups[nic_cg2_index], mask[nic_cg2_index]))
            set nic_cg2_index to nic_cg2_index + 1
        end
        give back nic_cg2_result
    end
    to _nic_groups_equal(left, right)
        set nic_ge_index to 0
        while nic_ge_index < 8
            if not (left[nic_ge_index] is right[nic_ge_index]) then
                give back no
            end
            set nic_ge_index to nic_ge_index + 1
        end
        give back yes
    end
    to _nic_groups_compare(left, right)
        set nic_gc_index to 0
        while nic_gc_index < 8
            if left[nic_gc_index] < right[nic_gc_index] then
                give back -1
            end
            if left[nic_gc_index] > right[nic_gc_index] then
                give back 1
            end
            set nic_gc_index to nic_gc_index + 1
        end
        give back 0
    end
    to _nic_groups_between(groups, first, last)
        if _nic_groups_compare(groups, first) < 0 then
            give back no
        end
        if _nic_groups_compare(groups, last) > 0 then
            give back no
        end
        give back yes
    end
    to _nic_double_decimal(digits)
        set nic_dd_carry to 0
        set nic_dd_result to ""
        set nic_dd_index to length(digits) - 1
        while nic_dd_index >= 0
            set nic_dd_char to text.slice(digits, nic_dd_index, 1)
            set nic_dd_digit to text.index_of(NIC_DEC, nic_dd_char)
            set nic_dd_value to nic_dd_digit * 2 + nic_dd_carry
            set nic_dd_result to text.slice(NIC_DEC, nic_dd_value % 10, 1) + nic_dd_result
            set nic_dd_carry to math.floor(nic_dd_value / 10)
            set nic_dd_index to nic_dd_index - 1
        end
        if nic_dd_carry > 0 then
            set nic_dd_result to text.slice(NIC_DEC, nic_dd_carry, 1) + nic_dd_result
        end
        give back nic_dd_result
    end
    to _nic_size_text(prefix)
        set nic_st_result to "1"
        set nic_st_index to prefix
        while nic_st_index < 128
            set nic_st_result to _nic_double_decimal(nic_st_result)
            set nic_st_index to nic_st_index + 1
        end
        give back nic_st_result
    end
    to _nic_make_cidr(groups, prefix)
        set nic_mc_mask to _nic_mask_groups(prefix)
        set nic_mc_host_mask to _nic_host_mask_groups(prefix)
        set nic_mc_network to _nic_apply_mask(groups, nic_mc_mask)
        set nic_mc_last to _nic_combine_groups(nic_mc_network, nic_mc_host_mask)
        set nic_mc_address_text to _nic_format_groups(groups)
        set nic_mc_network_text to _nic_format_groups(nic_mc_network)
        set nic_mc_last_text to _nic_format_groups(nic_mc_last)
        set nic_mc_mask_text to _nic_format_groups(nic_mc_mask)
        set nic_mc_host_mask_text to _nic_format_groups(nic_mc_host_mask)
        set nic_mc_canonical to no
        if _nic_groups_equal(groups, nic_mc_network) then
            set nic_mc_canonical to yes
        end
        set nic_mc_size to _nic_size_text(prefix)
        give back {kind: "net_ipv6_cidr.cidr", ip: groups, groups: groups, octets: groups, address: nic_mc_address_text, addr: nic_mc_address_text, host: nic_mc_address_text, prefix: prefix, prefix_len: prefix, prefix_length: prefix, bits: prefix, network: nic_mc_network_text, network_addr: nic_mc_network_text, network_groups: nic_mc_network, first: nic_mc_network_text, first_groups: nic_mc_network, last: nic_mc_last_text, broadcast: nic_mc_last_text, broadcast_addr: nic_mc_last_text, broadcast_groups: nic_mc_last, last_groups: nic_mc_last, mask: nic_mc_mask_text, netmask: nic_mc_mask_text, mask_groups: nic_mc_mask, host_mask: nic_mc_host_mask_text, hostmask: nic_mc_host_mask_text, host_mask_groups: nic_mc_host_mask, size: nic_mc_size, num_addresses: nic_mc_size, canonical: nic_mc_canonical, cidr: nic_mc_network_text + "/" + to_text(prefix)}
    end
    to _nic_try_parse_cidr6(value, prefix)
        set nic_tc_value to value
        set nic_tc_prefix_arg to prefix
        set nic_tc_depth to 0
        while nic_tc_depth < NIC_MAX_NESTING
            if not (nic_tc_prefix_arg is nothing) then
                set nic_tc_prefix to _nic_prefix_value(nic_tc_prefix_arg)
                if nic_tc_prefix is nothing then
                    give back _nic_err("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
                end
                set nic_tc_groups to _nic_try_groups_from_value(nic_tc_value)
                if not nic_tc_groups.ok then
                    give back nic_tc_groups
                end
                give back {ok: yes, cidr: _nic_make_cidr(nic_tc_groups.groups, nic_tc_prefix)}
            end
            if is_record(nic_tc_value) then
                set nic_tc_fields to _nic_record_field_check(nic_tc_value)
                if not nic_tc_fields.ok then
                    give back nic_tc_fields
                end
                set nic_tc_ctext to _nic_field_of(nic_tc_value, "cidr", nothing)
                set nic_tc_record_address to _nic_field_any(nic_tc_value, ["address", "addr", "host", "ip", "groups", "octets", "network_addr", "network", "first"], nothing)
                if nic_tc_record_address is nothing then
                    if is_text(nic_tc_ctext) then
                        set nic_tc_ctext_prefix to _nic_field_any(nic_tc_value, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
                        set nic_tc_value to nic_tc_ctext
                        if not (nic_tc_ctext_prefix is nothing) then
                            set nic_tc_prefix_arg to nic_tc_ctext_prefix
                        end
                        set nic_tc_depth to nic_tc_depth + 1
                    else
                        give back _nic_err("invalid_record", "record does not contain an IPv6 address or CIDR field")
                    end
                else
                    set nic_tc_record_prefix to _nic_field_any(nic_tc_value, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
                    if nic_tc_record_prefix is nothing then
                        set nic_tc_prefix_resolved to no
                        if is_text(nic_tc_ctext) then
                            if contains(nic_tc_ctext, "/") then
                                set nic_tc_inner to _nic_try_parse_cidr6(nic_tc_ctext, nothing)
                                if not nic_tc_inner.ok then
                                    give back nic_tc_inner
                                end
                                set nic_tc_record_prefix to nic_tc_inner.cidr.prefix
                                set nic_tc_prefix_resolved to yes
                            end
                        end
                        if not nic_tc_prefix_resolved then
                            if is_text(nic_tc_record_address) then
                                if contains(nic_tc_record_address, "/") then
                                    set nic_tc_inner_address to _nic_try_parse_cidr6(nic_tc_record_address, nothing)
                                    if not nic_tc_inner_address.ok then
                                        give back nic_tc_inner_address
                                    end
                                    set nic_tc_record_prefix to nic_tc_inner_address.cidr.prefix
                                else
                                    set nic_tc_record_prefix to 128
                                end
                            else if is_list(nic_tc_record_address) then
                                if length(nic_tc_record_address) is 2 then
                                    set nic_tc_record_prefix to nic_tc_record_address[1]
                                else
                                    set nic_tc_record_prefix to 128
                                end
                            else if is_record(nic_tc_record_address) then
                                set nic_tc_record_prefix to nothing
                            else
                                set nic_tc_record_prefix to 128
                            end
                        end
                    end
                    set nic_tc_value to nic_tc_record_address
                    set nic_tc_prefix_arg to nic_tc_record_prefix
                    set nic_tc_depth to nic_tc_depth + 1
                end
            else if is_list(nic_tc_value) then
                if length(nic_tc_value) is 2 then
                    set nic_tc_next_prefix to nic_tc_value[1]
                    set nic_tc_value to nic_tc_value[0]
                    set nic_tc_prefix_arg to nic_tc_next_prefix
                    set nic_tc_depth to nic_tc_depth + 1
                else if length(nic_tc_value) is 8 then
                    set nic_tc_groups to _nic_try_groups_from_value(nic_tc_value)
                    if not nic_tc_groups.ok then
                        give back nic_tc_groups
                    end
                    give back {ok: yes, cidr: _nic_make_cidr(nic_tc_groups.groups, 128)}
                else
                    give back _nic_err("invalid_list", "CIDR list must be [address, prefix] or eight hextets")
                end
            else if not is_text(nic_tc_value) then
                give back _nic_err("invalid_type", "CIDR value must be text, a list, or a record")
            else
                if length(nic_tc_value) > NIC_MAX_RAW_TEXT then
                    give back _nic_err("input_too_long", "CIDR text is too long")
                end
                set nic_tc_text to _nic_trim_ascii(nic_tc_value)
                if length(nic_tc_text) > NIC_MAX_TEXT then
                    give back _nic_err("input_too_long", "CIDR text is too long")
                end
                if length(nic_tc_text) is 0 then
                    give back _nic_err("empty_cidr", "CIDR text must not be empty")
                end
                set nic_tc_slash to text.index_of(nic_tc_text, "/")
                if nic_tc_slash is nothing then
                    set nic_tc_bare to _nic_try_groups_from_value(nic_tc_text)
                    if not nic_tc_bare.ok then
                        give back nic_tc_bare
                    end
                    give back {ok: yes, cidr: _nic_make_cidr(nic_tc_bare.groups, 128)}
                end
                set nic_tc_rest to text.slice(nic_tc_text, nic_tc_slash + 1, length(nic_tc_text) - nic_tc_slash - 1)
                if text.index_of(nic_tc_rest, "/") is not nothing then
                    give back _nic_err("invalid_cidr", "CIDR text may contain only one '/'")
                end
                set nic_tc_address_text to _nic_trim_ascii(text.slice(nic_tc_text, 0, nic_tc_slash))
                set nic_tc_prefix_text to _nic_trim_ascii(nic_tc_rest)
                if length(nic_tc_address_text) is 0 then
                    give back _nic_err("invalid_cidr", "CIDR address part must not be empty")
                end
                if length(nic_tc_prefix_text) is 0 then
                    give back _nic_err("invalid_cidr", "CIDR prefix part must not be empty")
                end
                set nic_tc_parsed_prefix to _nic_prefix_value(nic_tc_prefix_text)
                if nic_tc_parsed_prefix is nothing then
                    give back _nic_err("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
                end
                set nic_tc_parsed_address to _nic_try_parse_ipv6(nic_tc_address_text)
                if not nic_tc_parsed_address.ok then
                    give back _nic_err(nic_tc_parsed_address.kind, nic_tc_parsed_address.detail)
                end
                give back {ok: yes, cidr: _nic_make_cidr(nic_tc_parsed_address.groups, nic_tc_parsed_prefix)}
            end
        end
        give back _nic_err("nesting_too_deep", "nested CIDR wrappers exceed the maximum depth of 64")
    end
    to _nic_field_of(record, name, fallback)
        if not is_record(record) then
            give back fallback
        end
        set nic_fo_names to keys(record)
        set nic_fo_values to values(record)
        set nic_fo_index to 0
        while nic_fo_index < length(nic_fo_names)
            if nic_fo_names[nic_fo_index] is name then
                give back nic_fo_values[nic_fo_index]
            end
            set nic_fo_index to nic_fo_index + 1
        end
        give back fallback
    end
    to _nic_field_any(record, names, fallback)
        set nic_fa_index to 0
        while nic_fa_index < length(names)
            set nic_fa_value to _nic_field_of(record, names[nic_fa_index], nothing)
            if not (nic_fa_value is nothing) then
                give back nic_fa_value
            end
            set nic_fa_index to nic_fa_index + 1
        end
        give back fallback
    end
    to parse_ipv6(value)
        set nic_parse_result to _nic_try_parse_ipv6(value)
        if not nic_parse_result.ok then
            _nic_fail(nic_parse_result.kind, nic_parse_result.detail)
        end
        give back nic_parse_result.groups
    end
    to try_parse_ipv6(value)
        set nic_try_result to _nic_try_parse_ipv6(value)
        if not nic_try_result.ok then
            give back nothing
        end
        give back nic_try_result.groups
    end
    to parse_ipv6_result(value)
        give back _nic_try_parse_ipv6(value)
    end
    to format_ipv6(value)
        give back _nic_format_groups(_nic_groups_from_value(value))
    end
    to format_ipv6_expanded(value)
        set nic_fe_groups to _nic_groups_from_value(value)
        set nic_fe_parts to []
        for each nic_fe_group in nic_fe_groups
            set nic_fe_parts to push(nic_fe_parts, _nic_u16_hex4(nic_fe_group))
        end
        give back join(nic_fe_parts, ":")
    end
    to parse_cidr6(value, prefix)
        set nic_cidr_result to _nic_try_parse_cidr6(value, prefix)
        if not nic_cidr_result.ok then
            _nic_fail(nic_cidr_result.kind, nic_cidr_result.detail)
        end
        give back nic_cidr_result.cidr
    end
    to try_parse_cidr6(value, prefix)
        set nic_try_cidr to _nic_try_parse_cidr6(value, prefix)
        if not nic_try_cidr.ok then
            give back nothing
        end
        give back nic_try_cidr.cidr
    end
    to parse_cidr6_result(value, prefix)
        give back _nic_try_parse_cidr6(value, prefix)
    end
    to prefix_mask(prefix)
        set nic_pm_prefix to _nic_prefix_value(prefix)
        if nic_pm_prefix is nothing then
            _nic_fail("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
        end
        give back format_ipv6(_nic_mask_groups(nic_pm_prefix))
    end
    to prefix_mask_groups(prefix)
        set nic_pmg_prefix to _nic_prefix_value(prefix)
        if nic_pmg_prefix is nothing then
            _nic_fail("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
        end
        give back _nic_mask_groups(nic_pmg_prefix)
    end
    to host_mask(prefix)
        set nic_hm_prefix to _nic_prefix_value(prefix)
        if nic_hm_prefix is nothing then
            _nic_fail("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
        end
        give back format_ipv6(_nic_host_mask_groups(nic_hm_prefix))
    end
    to host_mask_groups(prefix)
        set nic_hmg_prefix to _nic_prefix_value(prefix)
        if nic_hmg_prefix is nothing then
            _nic_fail("invalid_prefix", "CIDR prefix must be a decimal integer between 0 and 128")
        end
        give back _nic_host_mask_groups(nic_hmg_prefix)
    end
    to _nic_declares_cidr(value, depth)
        if depth >= NIC_MAX_NESTING then
            give back no
        end
        if not is_record(value) then
            give back no
        end
        if _nic_has_field(value, ["prefix", "prefix_len", "prefix_length", "bits"]) then
            give back yes
        end
        set nic_dc_cidr to _nic_field_of(value, "cidr", nothing)
        if is_text(nic_dc_cidr) then
            if contains(nic_dc_cidr, "/") then
                give back yes
            end
        end
        set nic_dc_address to _nic_field_any(value, ["address", "addr", "host", "ip", "groups", "octets", "network_addr", "network", "first"], nothing)
        if is_text(nic_dc_address) then
            if contains(nic_dc_address, "/") then
                give back yes
            end
        else if is_list(nic_dc_address) then
            if length(nic_dc_address) is 2 then
                give back yes
            end
        else if is_record(nic_dc_address) then
            give back _nic_declares_cidr(nic_dc_address, depth + 1)
        end
        give back no
    end
    to normalize(value)
        if is_record(value) then
            if _nic_declares_cidr(value, 0) then
                give back parse_cidr6(value).cidr
            end
            set nic_norm_cidr to _nic_field_of(value, "cidr", nothing)
            set nic_norm_address to _nic_field_any(value, ["address", "addr", "host", "ip", "groups", "octets", "network_addr", "network", "first"], nothing)
            if nic_norm_address is nothing and is_text(nic_norm_cidr) then
                give back format_ipv6(nic_norm_cidr)
            end
            give back format_ipv6(value)
        end
        set nic_norm_is_cidr to no
        if is_list(value) then
            if length(value) is 2 then
                set nic_norm_is_cidr to yes
            end
        end
        if is_text(value) then
            if contains(value, "/") then
                set nic_norm_is_cidr to yes
            end
        end
        if nic_norm_is_cidr then
            give back parse_cidr6(value).cidr
        end
        give back format_ipv6(value)
    end
    to contains(cidr, address, prefix)
        set nic_ct_outer_result to _nic_try_parse_cidr6(cidr, prefix)
        if not nic_ct_outer_result.ok then
            give back no
        end
        set nic_ct_outer to nic_ct_outer_result.cidr
        set nic_ct_address_is_block to no
        if is_record(address) then
            set nic_ct_address_is_block to yes
        end
        if is_list(address) then
            if length(address) is 2 then
                set nic_ct_address_is_block to yes
            end
        end
        if is_text(address) then
            if contains(address, "/") then
                set nic_ct_address_is_block to yes
            end
        end
        if nic_ct_address_is_block then
            set nic_ct_inner_result to _nic_try_parse_cidr6(address, nothing)
            if not nic_ct_inner_result.ok then
                give back no
            end
            set nic_ct_inner to nic_ct_inner_result.cidr
            set nic_ct_low_ok to _nic_groups_compare(nic_ct_inner.first_groups, nic_ct_outer.first_groups) >= 0
            set nic_ct_high_ok to _nic_groups_compare(nic_ct_inner.last_groups, nic_ct_outer.last_groups) <= 0
            if nic_ct_low_ok and nic_ct_high_ok then
                give back yes
            end
            give back no
        end
        set nic_ct_groups_result to _nic_try_groups_from_value(address)
        if not nic_ct_groups_result.ok then
            give back no
        end
        if _nic_groups_between(nic_ct_groups_result.groups, nic_ct_outer.first_groups, nic_ct_outer.last_groups) then
            give back yes
        end
        give back no
    end
    export parse_ipv6, try_parse_ipv6, parse_ipv6_result
    export format_ipv6, format_ipv6_expanded
    export parse_cidr6, try_parse_cidr6, parse_cidr6_result
    export contains, prefix_mask, prefix_mask_groups, host_mask, host_mask_groups, normalize
end
