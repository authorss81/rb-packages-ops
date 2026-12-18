module net_ipv4_cidr
    constant NCID_WHITESPACE to " \t\n\r"
    constant NCID_MAX_RAW_TEXT to 256
    constant NCID_MAX_TEXT to 64
    constant NCID_MAX_PREFIX_TEXT to 64

    to ncid_is_whitespace(character)
        if character is "" then
            give back no
        end
        if text.index_of(NCID_WHITESPACE, character) is nothing then
            give back no
        end
        give back yes
    end

    to ncid_trim_ascii(value)
        set ncid_ta_start to 0
        set ncid_ta_end to length(value)
        while ncid_ta_start < ncid_ta_end
            if not ncid_is_whitespace(text.slice(value, ncid_ta_start, 1)) then
                break
            end
            set ncid_ta_start to ncid_ta_start + 1
        end
        while ncid_ta_end > ncid_ta_start
            if not ncid_is_whitespace(text.slice(value, ncid_ta_end - 1, 1)) then
                break
            end
            set ncid_ta_end to ncid_ta_end - 1
        end
        give back text.slice(value, ncid_ta_start, ncid_ta_end - ncid_ta_start)
    end

    to ncid_is_integer(value)
        if not is_number(value) then
            give back no
        end
        if not (value is math.floor(value)) then
            give back no
        end
        give back yes
    end

    to ncid_octet_value(value)
        if not is_text(value) then
            give back nothing
        end
        set ncid_octet_length to length(value)
        if ncid_octet_length < 1 or ncid_octet_length > 3 then
            give back nothing
        end
        if ncid_octet_length > 1 and text.slice(value, 0, 1) is "0" then
            give back nothing
        end
        set ncid_octet_index to 0
        set ncid_octet_number to 0
        while ncid_octet_index < ncid_octet_length
            set ncid_octet_character to text.slice(value, ncid_octet_index, 1)
            set ncid_octet_digit to text.index_of("0123456789", ncid_octet_character)
            if ncid_octet_digit is nothing then
                give back nothing
            end
            set ncid_octet_number to ncid_octet_number * 10 + ncid_octet_digit
            set ncid_octet_index to ncid_octet_index + 1
        end
        if ncid_octet_number > 255 then
            give back nothing
        end
        give back ncid_octet_number
    end

    to ncid_parse_ipv4_text(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NCID_MAX_RAW_TEXT then
            give back nothing
        end
        set ncid_parse_text to ncid_trim_ascii(value)
        if length(ncid_parse_text) is 0 then
            give back nothing
        end
        if length(ncid_parse_text) > NCID_MAX_TEXT then
            give back nothing
        end
        set ncid_parse_parts to split(ncid_parse_text, ".")
        if length(ncid_parse_parts) is not 4 then
            give back nothing
        end
        set ncid_parse_octets to []
        for each ncid_parse_part in ncid_parse_parts
            set ncid_parse_octet to ncid_octet_value(ncid_parse_part)
            if ncid_parse_octet is nothing then
                give back nothing
            end
            set ncid_parse_octets to push(ncid_parse_octets, ncid_parse_octet)
        end
        give back ncid_parse_octets
    end

    to ncid_octets_to_u32(value)
        if not is_list(value) then
            give back nothing
        end
        if length(value) is not 4 then
            give back nothing
        end
        set ncid_octets_result to 0
        set ncid_octets_index to 0
        while ncid_octets_index < 4
            set ncid_octets_octet to value[ncid_octets_index]
            if not ncid_is_integer(ncid_octets_octet) then
                give back nothing
            end
            if ncid_octets_octet < 0 or ncid_octets_octet > 255 then
                give back nothing
            end
            set ncid_octets_result to ncid_octets_result * 256 + ncid_octets_octet
            set ncid_octets_index to ncid_octets_index + 1
        end
        give back ncid_octets_result
    end

    to ncid_u32_to_octets(value)
        if not ncid_is_integer(value) then
            give back nothing
        end
        if value < 0 or value > 4294967295 then
            give back nothing
        end
        set ncid_u32_octets to []
        set ncid_u32_octets to push(ncid_u32_octets, math.floor(value / 16777216) % 256)
        set ncid_u32_octets to push(ncid_u32_octets, math.floor(value / 65536) % 256)
        set ncid_u32_octets to push(ncid_u32_octets, math.floor(value / 256) % 256)
        set ncid_u32_octets to push(ncid_u32_octets, value % 256)
        give back ncid_u32_octets
    end

    to ncid_octets_to_text(value)
        set ncid_octets_text_values to ncid_u32_to_octets(ncid_octets_to_u32(value))
        if ncid_octets_text_values is nothing then
            give back nothing
        end
        set ncid_octets_text_parts to []
        for each ncid_octets_text_value in ncid_octets_text_values
            set ncid_octets_text_parts to push(ncid_octets_text_parts, to_text(ncid_octets_text_value))
        end
        give back join(ncid_octets_text_parts, ".")
    end

    to ncid_u32_to_text(value)
        give back ncid_octets_to_text(ncid_u32_to_octets(value))
    end

    to ncid_field_of(record, name, fallback)
        if not is_record(record) then
            give back fallback
        end
        set ncid_field_names to keys(record)
        set ncid_field_values to values(record)
        set ncid_field_index to 0
        while ncid_field_index < length(ncid_field_names)
            if ncid_field_names[ncid_field_index] is name then
                give back ncid_field_values[ncid_field_index]
            end
            set ncid_field_index to ncid_field_index + 1
        end
        give back fallback
    end

    to ncid_field_any(record, names, fallback)
        set ncid_alias_index to 0
        while ncid_alias_index < length(names)
            set ncid_alias_value to ncid_field_of(record, names[ncid_alias_index], nothing)
            if not (ncid_alias_value is nothing) then
                give back ncid_alias_value
            end
            set ncid_alias_index to ncid_alias_index + 1
        end
        give back fallback
    end

    to ncid_record_cidr_conflicts(record)
        set ncid_rcc_cidr to ncid_field_any(record, ["cidr"], nothing)
        if not is_text(ncid_rcc_cidr) then
            give back no
        end
        if text.index_of(ncid_rcc_cidr, "/") is nothing then
            give back no
        end
        set ncid_rcc_block to ncid_parse_cidr_value(ncid_rcc_cidr)
        if ncid_rcc_block is nothing then
            give back no
        end
        set ncid_rcc_ip to ncid_field_any(record, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing)
        if ncid_rcc_ip is nothing then
            give back no
        end
        set ncid_rcc_ip_u32 to ncid_ip_to_u32(ncid_rcc_ip)
        if ncid_rcc_ip_u32 is nothing then
            give back no
        end
        if ncid_rcc_ip_u32 < ncid_rcc_block.network_u32 or ncid_rcc_ip_u32 > ncid_rcc_block.broadcast_u32 then
            give back yes
        end
        give back no
    end

    to ncid_record_fields_consistent(record)
        if ncid_record_cidr_conflicts(record) then
            give back no
        end
        set ncid_rfc_cidr to ncid_field_any(record, ["cidr"], nothing)
        set ncid_rfc_prefix to ncid_field_any(record, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
        if ncid_rfc_prefix is nothing then
            if ncid_rfc_cidr is nothing then
                give back yes
            end
            if ncid_cidr_field_prefix(ncid_rfc_cidr) is nothing then
                give back no
            end
            give back yes
        end
        set ncid_rfc_prefix_value to ncid_prefix_or_mask_value(ncid_rfc_prefix)
        if ncid_rfc_prefix_value is nothing then
            give back no
        end
        if ncid_rfc_cidr is nothing then
            give back yes
        end
        set ncid_rfc_cidr_prefix to ncid_cidr_field_prefix(ncid_rfc_cidr)
        if ncid_rfc_cidr_prefix is nothing then
            give back yes
        end
        if ncid_rfc_cidr_prefix is not ncid_rfc_prefix_value then
            give back no
        end
        give back yes
    end

    to ncid_ip_to_u32(value)
        if is_record(value) then
            if not ncid_record_fields_consistent(value) then
                give back nothing
            end
            set ncid_record_ip to ncid_field_any(value, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing)
            if ncid_record_ip is nothing then
                give back nothing
            end
            if is_list(ncid_record_ip) then
                if length(ncid_record_ip) is 2 then
                    set ncid_record_block to ncid_parse_cidr_value(ncid_record_ip)
                    if ncid_record_block is nothing then
                        give back nothing
                    end
                    set ncid_record_ip to ncid_record_block.ip
                end
            end
            give back ncid_ip_to_u32(ncid_record_ip)
        end
        if is_text(value) then
            give back ncid_octets_to_u32(ncid_parse_ipv4_text(value))
        end
        if is_list(value) then
            give back ncid_octets_to_u32(value)
        end
        if ncid_is_integer(value) then
            if value < 0 or value > 4294967295 then
                give back nothing
            end
            give back value
        end
        give back nothing
    end

    to ncid_prefix_value(value)
        if ncid_is_integer(value) then
            if value < 0 or value > 32 then
                give back nothing
            end
            give back math.floor(value)
        end
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NCID_MAX_PREFIX_TEXT then
            give back nothing
        end
        set ncid_prefix_text to ncid_trim_ascii(value)
        set ncid_prefix_length to length(ncid_prefix_text)
        if ncid_prefix_length < 1 or ncid_prefix_length > 2 then
            give back nothing
        end
        if ncid_prefix_length > 1 and text.slice(ncid_prefix_text, 0, 1) is "0" then
            give back nothing
        end
        set ncid_prefix_number to 0
        set ncid_prefix_index to 0
        while ncid_prefix_index < ncid_prefix_length
            set ncid_prefix_character to text.slice(ncid_prefix_text, ncid_prefix_index, 1)
            set ncid_prefix_digit to text.index_of("0123456789", ncid_prefix_character)
            if ncid_prefix_digit is nothing then
                give back nothing
            end
            set ncid_prefix_number to ncid_prefix_number * 10 + ncid_prefix_digit
            set ncid_prefix_index to ncid_prefix_index + 1
        end
        if ncid_prefix_number > 32 then
            give back nothing
        end
        give back ncid_prefix_number
    end

    to ncid_cidr_field_prefix(cidr_field)
        if is_text(cidr_field) then
            if text.index_of(cidr_field, "/") is not nothing then
                set ncid_cfp_block to ncid_parse_cidr_value(cidr_field)
                if ncid_cfp_block is nothing then
                    give back nothing
                end
                give back ncid_cfp_block.prefix
            end
        end
        give back ncid_prefix_or_mask_value(cidr_field)
    end

    to ncid_cidr_field_agrees(cidr_field, prefix)
        set ncid_cfa_derived to ncid_cidr_field_prefix(cidr_field)
        if ncid_cfa_derived is nothing then
            give back yes
        end
        if ncid_cfa_derived is prefix then
            give back yes
        end
        give back no
    end

    to ncid_host_count(prefix)
        set ncid_host_result to 1
        set ncid_host_index to prefix
        while ncid_host_index < 32
            set ncid_host_result to ncid_host_result * 2
            set ncid_host_index to ncid_host_index + 1
        end
        give back ncid_host_result
    end

    to ncid_mask_u32(prefix)
        set ncid_mask_hosts to ncid_host_count(prefix)
        give back 4294967295 - (ncid_mask_hosts - 1)
    end

    to ncid_prefix_from_mask(mask)
        if not ncid_is_integer(mask) then
            give back nothing
        end
        if mask < 0 or mask > 4294967295 then
            give back nothing
        end
        set ncid_pfm_index to 0
        while ncid_pfm_index <= 32
            if ncid_mask_u32(ncid_pfm_index) is mask then
                give back ncid_pfm_index
            end
            set ncid_pfm_index to ncid_pfm_index + 1
        end
        give back nothing
    end

    to ncid_prefix_or_mask_value(value)
        set ncid_pom_prefix to ncid_prefix_value(value)
        if not (ncid_pom_prefix is nothing) then
            give back ncid_pom_prefix
        end
        if not is_text(value) then
            give back nothing
        end
        set ncid_pom_mask_octets to ncid_parse_ipv4_text(value)
        if ncid_pom_mask_octets is nothing then
            give back nothing
        end
        set ncid_pom_mask_u32 to ncid_octets_to_u32(ncid_pom_mask_octets)
        if ncid_pom_mask_u32 is nothing then
            give back nothing
        end
        set ncid_pom_prefix_from_mask to ncid_prefix_from_mask(ncid_pom_mask_u32)
        if ncid_pom_prefix_from_mask is nothing then
            set ncid_pom_inverse_u32 to 4294967295 - ncid_pom_mask_u32
            set ncid_pom_prefix_from_mask to ncid_prefix_from_mask(ncid_pom_inverse_u32)
        end
        give back ncid_pom_prefix_from_mask
    end

    to ncid_build_cidr(ip_value, prefix)
        if not ncid_is_integer(ip_value) then
            give back nothing
        end
        if ip_value < 0 or ip_value > 4294967295 then
            give back nothing
        end
        set ncid_build_prefix to ncid_prefix_value(prefix)
        if ncid_build_prefix is nothing then
            give back nothing
        end
        set prefix to ncid_build_prefix
        set ncid_build_hosts to ncid_host_count(prefix)
        set ncid_build_network to ip_value - (ip_value % ncid_build_hosts)
        set ncid_build_broadcast to ncid_build_network + ncid_build_hosts - 1
        set ncid_build_mask to ncid_mask_u32(prefix)
        set ncid_build_hostmask to 4294967295 - ncid_build_mask
        set ncid_build_ip_octets to ncid_u32_to_octets(ip_value)
        set ncid_build_network_octets to ncid_u32_to_octets(ncid_build_network)
        set ncid_build_broadcast_octets to ncid_u32_to_octets(ncid_build_broadcast)
        set ncid_build_mask_octets to ncid_u32_to_octets(ncid_build_mask)
        set ncid_build_hostmask_octets to ncid_u32_to_octets(ncid_build_hostmask)
        set ncid_build_ip_text to ncid_octets_to_text(ncid_build_ip_octets)
        set ncid_build_network_text to ncid_octets_to_text(ncid_build_network_octets)
        set ncid_build_broadcast_text to ncid_octets_to_text(ncid_build_broadcast_octets)
        set ncid_build_mask_text to ncid_octets_to_text(ncid_build_mask_octets)
        set ncid_build_hostmask_text to ncid_octets_to_text(ncid_build_hostmask_octets)
        set ncid_build_canonical to no
        if ncid_build_network is ip_value then
            set ncid_build_canonical to yes
        end
        give back {
            ip: ncid_build_ip_octets,
            octets: ncid_build_ip_octets,
            address: ncid_build_ip_text,
            prefix: prefix,
            prefix_len: prefix,
            network: ncid_build_network_text,
            network_addr: ncid_build_network_text,
            network_octets: ncid_build_network_octets,
            network_u32: ncid_build_network,
            broadcast: ncid_build_broadcast_text,
            broadcast_addr: ncid_build_broadcast_text,
            broadcast_octets: ncid_build_broadcast_octets,
            broadcast_u32: ncid_build_broadcast,
            mask: ncid_build_mask_text,
            netmask: ncid_build_mask_text,
            mask_octets: ncid_build_mask_octets,
            mask_u32: ncid_build_mask,
            host_mask: ncid_build_hostmask_text,
            hostmask: ncid_build_hostmask_text,
            host_mask_octets: ncid_build_hostmask_octets,
            host_mask_u32: ncid_build_hostmask,
            size: ncid_build_hosts,
            num_addresses: ncid_build_hosts,
            canonical: ncid_build_canonical,
            cidr: ncid_build_network_text + "/" + to_text(prefix)
        }
    end

    to ncid_parse_cidr_value(value)
        if is_record(value) then
            if ncid_record_cidr_conflicts(value) then
                give back nothing
            end
            set ncid_cv_ip to ncid_field_any(value, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing)
            if ncid_cv_ip is nothing then
                set ncid_cv_cidr_only to ncid_field_any(value, ["cidr"], nothing)
                if ncid_cv_cidr_only is nothing then
                    give back nothing
                end
                if ncid_is_integer(ncid_cv_cidr_only) then
                    give back nothing
                end
                set ncid_cv_only_prefix to ncid_field_any(value, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
                if ncid_cv_only_prefix is nothing then
                    give back ncid_parse_cidr_value(ncid_cv_cidr_only)
                end
                set ncid_cv_only_prefix_value to ncid_prefix_or_mask_value(ncid_cv_only_prefix)
                if ncid_cv_only_prefix_value is nothing then
                    give back nothing
                end
                give back ncid_resolve_cidr(ncid_cv_cidr_only, ncid_cv_only_prefix_value)
            end
            set ncid_cv_prefix to ncid_field_any(value, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
            if ncid_cv_prefix is nothing then
                set ncid_cv_cidr_field to ncid_field_any(value, ["cidr"], nothing)
                if ncid_cv_cidr_field is nothing then
                    give back ncid_parse_cidr_value(ncid_cv_ip)
                end
                set ncid_cv_cidr_has_slash to no
                if is_text(ncid_cv_cidr_field) then
                    if text.index_of(ncid_cv_cidr_field, "/") is not nothing then
                        set ncid_cv_cidr_has_slash to yes
                    end
                end
                if ncid_cv_cidr_has_slash then
                    set ncid_cv_cidr_block to ncid_parse_cidr_value(ncid_cv_cidr_field)
                    if ncid_cv_cidr_block is nothing then
                        give back nothing
                    end
                    set ncid_cv_prefix to ncid_cv_cidr_block.prefix
                else
                    set ncid_cv_prefix to ncid_prefix_or_mask_value(ncid_cv_cidr_field)
                    if ncid_cv_prefix is nothing then
                        give back nothing
                    end
                end
            end
            set ncid_cv_prefix_value to ncid_prefix_or_mask_value(ncid_cv_prefix)
            if ncid_cv_prefix_value is nothing then
                give back nothing
            end
            set ncid_cv_record_cidr to ncid_field_any(value, ["cidr"], nothing)
            if not (ncid_cv_record_cidr is nothing) then
                if not ncid_cidr_field_agrees(ncid_cv_record_cidr, ncid_cv_prefix_value) then
                    give back nothing
                end
            end
            set ncid_cv_resolved to ncid_resolve_cidr(ncid_cv_ip, ncid_cv_prefix_value)
            if ncid_cv_resolved is nothing then
                give back nothing
            end
            give back ncid_cv_resolved
        end
        if is_list(value) then
            if length(value) is 4 then
                set ncid_cv_list_u32 to ncid_octets_to_u32(value)
                if ncid_cv_list_u32 is nothing then
                    give back nothing
                end
                give back ncid_build_cidr(ncid_cv_list_u32, 32)
            end
            if length(value) is 2 then
                set ncid_cv_list_prefix to ncid_prefix_or_mask_value(value[1])
                if ncid_cv_list_prefix is nothing then
                    give back nothing
                end
                give back ncid_resolve_cidr(value[0], ncid_cv_list_prefix)
            end
            give back nothing
        end
        if ncid_is_integer(value) then
            if value < 0 or value > 4294967295 then
                give back nothing
            end
            give back ncid_build_cidr(value, 32)
        end
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NCID_MAX_RAW_TEXT then
            give back nothing
        end
        set ncid_cv_text to ncid_trim_ascii(value)
        if length(ncid_cv_text) is 0 then
            give back nothing
        end
        if length(ncid_cv_text) > NCID_MAX_TEXT then
            give back nothing
        end
        set ncid_cv_slash to text.index_of(ncid_cv_text, "/")
        if ncid_cv_slash is nothing then
            set ncid_cv_plain_u32 to ncid_ip_to_u32(ncid_cv_text)
            if ncid_cv_plain_u32 is nothing then
                give back nothing
            end
            give back ncid_build_cidr(ncid_cv_plain_u32, 32)
        end
        set ncid_cv_ip_text to text.slice(ncid_cv_text, 0, ncid_cv_slash)
        set ncid_cv_prefix_text to text.slice(ncid_cv_text, ncid_cv_slash + 1, length(ncid_cv_text) - ncid_cv_slash - 1)
        set ncid_cv_prefix_text to ncid_trim_ascii(ncid_cv_prefix_text)
        if length(ncid_cv_prefix_text) is 0 then
            give back nothing
        end
        if text.index_of(ncid_cv_prefix_text, "/") is not nothing then
            give back nothing
        end
        set ncid_cv_slash_u32 to ncid_ip_to_u32(ncid_cv_ip_text)
        if ncid_cv_slash_u32 is nothing then
            give back nothing
        end
        set ncid_cv_slash_prefix to ncid_prefix_value(ncid_cv_prefix_text)
        if ncid_cv_slash_prefix is nothing then
            set ncid_cv_mask_octets to ncid_parse_ipv4_text(ncid_cv_prefix_text)
            if ncid_cv_mask_octets is nothing then
                give back nothing
            end
            set ncid_cv_mask_u32 to ncid_octets_to_u32(ncid_cv_mask_octets)
            set ncid_cv_slash_prefix to ncid_prefix_from_mask(ncid_cv_mask_u32)
            if ncid_cv_slash_prefix is nothing then
                set ncid_cv_inverse_u32 to 4294967295 - ncid_cv_mask_u32
                set ncid_cv_slash_prefix to ncid_prefix_from_mask(ncid_cv_inverse_u32)
            end
            if ncid_cv_slash_prefix is nothing then
                give back nothing
            end
        end
        give back ncid_build_cidr(ncid_cv_slash_u32, ncid_cv_slash_prefix)
    end

    to ncid_resolve_cidr(value, prefix)
        if not (prefix is nothing) then
            set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix)
            if ncid_rc_prefix is nothing then
                give back nothing
            end
            if is_record(value) then
                if ncid_record_cidr_conflicts(value) then
                    give back nothing
                end
                set ncid_rc_record_ip to ncid_field_any(value, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing)
                if ncid_rc_record_ip is nothing then
                    set ncid_rc_record_cidr to ncid_field_any(value, ["cidr"], nothing)
                    if ncid_rc_record_cidr is nothing then
                        give back nothing
                    end
                    if ncid_is_integer(ncid_rc_record_cidr) then
                        give back nothing
                    end
                    set ncid_rc_only_prefix to ncid_field_any(value, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
                    if not (ncid_rc_only_prefix is nothing) then
                        set ncid_rc_only_prefix_value to ncid_prefix_or_mask_value(ncid_rc_only_prefix)
                        if ncid_rc_only_prefix_value is nothing then
                            give back nothing
                        end
                        if ncid_rc_only_prefix_value is not ncid_rc_prefix then
                            give back nothing
                        end
                    end
                    give back ncid_resolve_cidr(ncid_rc_record_cidr, ncid_rc_prefix)
                end
                set ncid_rc_record_prefix to ncid_field_any(value, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
                if ncid_rc_record_prefix is nothing then
                    set ncid_rc_record_cidr_field to ncid_field_any(value, ["cidr"], nothing)
                    if not (ncid_rc_record_cidr_field is nothing) then
                        set ncid_rc_record_cidr_has_slash to no
                        if is_text(ncid_rc_record_cidr_field) then
                            if text.index_of(ncid_rc_record_cidr_field, "/") is not nothing then
                                set ncid_rc_record_cidr_has_slash to yes
                            end
                        end
                        if ncid_rc_record_cidr_has_slash then
                            set ncid_rc_record_cidr_block to ncid_parse_cidr_value(ncid_rc_record_cidr_field)
                            if ncid_rc_record_cidr_block is nothing then
                                give back nothing
                            end
                            set ncid_rc_record_prefix to ncid_rc_record_cidr_block.prefix
                        else
                            set ncid_rc_record_prefix to ncid_prefix_or_mask_value(ncid_rc_record_cidr_field)
                            if ncid_rc_record_prefix is nothing then
                                give back nothing
                            end
                        end
                    end
                end
                if not (ncid_rc_record_prefix is nothing) then
                    set ncid_rc_record_prefix_value to ncid_prefix_or_mask_value(ncid_rc_record_prefix)
                    if ncid_rc_record_prefix_value is nothing then
                        give back nothing
                    end
                    if ncid_rc_record_prefix_value is not ncid_rc_prefix then
                        give back nothing
                    end
                end
                set ncid_rc_record_cidr_value to ncid_field_any(value, ["cidr"], nothing)
                if not (ncid_rc_record_cidr_value is nothing) then
                    if not ncid_cidr_field_agrees(ncid_rc_record_cidr_value, ncid_rc_prefix) then
                        give back nothing
                    end
                end
                give back ncid_resolve_cidr(ncid_rc_record_ip, ncid_rc_prefix)
            end
            if is_list(value) then
                if length(value) is 2 then
                    set ncid_rc_list_prefix to ncid_prefix_or_mask_value(value[1])
                    if ncid_rc_list_prefix is nothing then
                        give back nothing
                    end
                    if ncid_rc_list_prefix is not ncid_rc_prefix then
                        give back nothing
                    end
                    give back ncid_resolve_cidr(value[0], ncid_rc_prefix)
                end
            end
            if is_text(value) then
                if length(value) > NCID_MAX_RAW_TEXT then
                    give back nothing
                end
                set ncid_rc_text to ncid_trim_ascii(value)
                if length(ncid_rc_text) > NCID_MAX_TEXT then
                    give back nothing
                end
                if text.index_of(ncid_rc_text, "/") is not nothing then
                    set ncid_rc_embedded to ncid_parse_cidr_value(ncid_rc_text)
                    if ncid_rc_embedded is nothing then
                        give back nothing
                    end
                    if ncid_rc_embedded.prefix is not ncid_rc_prefix then
                        give back nothing
                    end
                    give back ncid_rc_embedded
                end
            end
            set ncid_rc_ip to ncid_ip_to_u32(value)
            if ncid_rc_ip is nothing then
                give back nothing
            end
            give back ncid_build_cidr(ncid_rc_ip, ncid_rc_prefix)
        end
        give back ncid_parse_cidr_value(value)
    end

    to ncid_parse_ip_value(value)
        if is_record(value) then
            set ncid_pip_record to ncid_field_any(value, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing)
            if ncid_pip_record is nothing then
                set ncid_pip_record to ncid_field_any(value, ["cidr"], nothing)
                if ncid_pip_record is nothing then
                    give back nothing
                end
                if ncid_is_integer(ncid_pip_record) then
                    give back nothing
                end
            end
            give back ncid_parse_ip_value(ncid_pip_record)
        end
        if is_list(value) then
            if length(value) is 2 then
                set ncid_pip_block to ncid_parse_cidr_value(value)
                if ncid_pip_block is nothing then
                    give back nothing
                end
                give back ncid_pip_block.ip
            end
        end
        if not is_text(value) then
            set ncid_pip_u32 to ncid_ip_to_u32(value)
            if ncid_pip_u32 is nothing then
                give back nothing
            end
            give back ncid_u32_to_octets(ncid_pip_u32)
        end
        if length(value) > NCID_MAX_RAW_TEXT then
            give back nothing
        end
        set ncid_pip_text to ncid_trim_ascii(value)
        if length(ncid_pip_text) is 0 then
            give back nothing
        end
        if length(ncid_pip_text) > NCID_MAX_TEXT then
            give back nothing
        end
        set ncid_pip_slash to text.index_of(ncid_pip_text, "/")
        if ncid_pip_slash is nothing then
            give back ncid_parse_ipv4_text(ncid_pip_text)
        end
        set ncid_pip_cidr to ncid_parse_cidr_value(ncid_pip_text)
        if ncid_pip_cidr is nothing then
            give back nothing
        end
        give back ncid_pip_cidr.ip
    end

    to parse_ip(value, prefix)
        set ncid_pi_record_prefix_value to nothing
        set ncid_pi_record_cidr_values to []
        while is_record(value)
            if ncid_record_cidr_conflicts(value) then
                give back nothing
            end
            set ncid_pi_record_ip to ncid_field_any(value, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing)
            if ncid_pi_record_ip is nothing then
                set ncid_pi_record_ip to ncid_field_any(value, ["cidr"], nothing)
                if ncid_pi_record_ip is nothing then
                    give back nothing
                end
                if ncid_is_integer(ncid_pi_record_ip) then
                    give back nothing
                end
            end
            set ncid_pi_record_cidr_field to ncid_field_any(value, ["cidr"], nothing)
            if not (ncid_pi_record_cidr_field is nothing) then
                if ncid_pi_record_cidr_field is not ncid_pi_record_ip then
                    set ncid_pi_record_cidr_values to push(ncid_pi_record_cidr_values, ncid_pi_record_cidr_field)
                end
            end
            set ncid_pi_record_prefix to ncid_field_any(value, ["prefix", "prefix_len", "prefix_length", "bits"], nothing)
            if not (ncid_pi_record_prefix is nothing) then
                set ncid_pi_record_prefix_candidate to ncid_prefix_or_mask_value(ncid_pi_record_prefix)
                if ncid_pi_record_prefix_candidate is nothing then
                    give back nothing
                end
                if not (ncid_pi_record_prefix_value is nothing) then
                    if ncid_pi_record_prefix_value is not ncid_pi_record_prefix_candidate then
                        give back nothing
                    end
                end
                set ncid_pi_record_prefix_value to ncid_pi_record_prefix_candidate
            end
            set value to ncid_pi_record_ip
        end
        set ncid_pi_effective_prefix to nothing
        if not (prefix is nothing) then
            set ncid_pi_prefix to ncid_prefix_value(prefix)
            if ncid_pi_prefix is nothing then
                give back nothing
            end
            if not (ncid_pi_record_prefix_value is nothing) then
                if ncid_pi_record_prefix_value is not ncid_pi_prefix then
                    give back nothing
                end
            end
            set ncid_pi_effective_prefix to ncid_pi_prefix
        end
        if ncid_pi_effective_prefix is nothing then
            set ncid_pi_effective_prefix to ncid_pi_record_prefix_value
        end
        if ncid_pi_effective_prefix is nothing then
            if is_text(value) then
                if length(value) <= NCID_MAX_RAW_TEXT then
                    set ncid_pi_embedded_text to ncid_trim_ascii(value)
                    if length(ncid_pi_embedded_text) <= NCID_MAX_TEXT then
                        if text.index_of(ncid_pi_embedded_text, "/") is not nothing then
                            set ncid_pi_embedded_cidr to ncid_parse_cidr_value(ncid_pi_embedded_text)
                            if ncid_pi_embedded_cidr is nothing then
                                give back nothing
                            end
                            set ncid_pi_effective_prefix to ncid_pi_embedded_cidr.prefix
                        end
                    end
                end
            end
        end
        if ncid_pi_effective_prefix is nothing then
            if is_list(value) then
                if length(value) is 2 then
                    set ncid_pi_effective_prefix to ncid_prefix_or_mask_value(value[1])
                end
            end
        end
        if ncid_pi_effective_prefix is nothing then
            for each ncid_pi_plain_cidr_value in ncid_pi_record_cidr_values
                if ncid_cidr_field_prefix(ncid_pi_plain_cidr_value) is nothing then
                    give back nothing
                end
            end
        end
        if not (ncid_pi_effective_prefix is nothing) then
            for each ncid_pi_record_cidr_value in ncid_pi_record_cidr_values
                if not ncid_cidr_field_agrees(ncid_pi_record_cidr_value, ncid_pi_effective_prefix) then
                    give back nothing
                end
            end
            if is_text(value) then
                if length(value) > NCID_MAX_RAW_TEXT then
                    give back nothing
                end
                set ncid_pi_text to ncid_trim_ascii(value)
                if length(ncid_pi_text) > NCID_MAX_TEXT then
                    give back nothing
                end
                if text.index_of(ncid_pi_text, "/") is not nothing then
                    set ncid_pi_cidr to ncid_parse_cidr_value(ncid_pi_text)
                    if ncid_pi_cidr is nothing then
                        give back nothing
                    end
                    if ncid_pi_cidr.prefix is not ncid_pi_effective_prefix then
                        give back nothing
                    end
                    give back ncid_pi_cidr.ip
                end
            end
            if is_list(value) then
                if length(value) is 2 then
                    set ncid_pi_list_prefix to ncid_prefix_or_mask_value(value[1])
                    if ncid_pi_list_prefix is nothing then
                        give back nothing
                    end
                    if ncid_pi_list_prefix is not ncid_pi_effective_prefix then
                        give back nothing
                    end
                end
            end
        end
        give back ncid_parse_ip_value(value)
    end

    to parse_cidr(value, prefix)
        give back ncid_resolve_cidr(value, prefix)
    end

    to format_ip(value)
        set ncid_format_u32 to ncid_ip_to_u32(value)
        if ncid_format_u32 is nothing then
            give back nothing
        end
        give back ncid_u32_to_text(ncid_format_u32)
    end

    to ip_to_u32(value)
        give back ncid_ip_to_u32(value)
    end

    to u32_to_ip(value)
        give back ncid_u32_to_text(value)
    end

    to prefix_to_mask(value)
        set ncid_ptm_prefix to ncid_prefix_value(value)
        if ncid_ptm_prefix is nothing then
            give back nothing
        end
        give back ncid_u32_to_text(ncid_mask_u32(ncid_ptm_prefix))
    end

    to mask_to_prefix(value)
        set ncid_mtp_u32 to ncid_ip_to_u32(value)
        if ncid_mtp_u32 is nothing then
            give back nothing
        end
        set ncid_mtp_prefix to ncid_prefix_from_mask(ncid_mtp_u32)
        if ncid_mtp_prefix is nothing then
            set ncid_mtp_inverse to 4294967295 - ncid_mtp_u32
            set ncid_mtp_prefix to ncid_prefix_from_mask(ncid_mtp_inverse)
        end
        give back ncid_mtp_prefix
    end

    to network_addr(value, prefix)
        set ncid_na_cidr to ncid_resolve_cidr(value, prefix)
        if ncid_na_cidr is nothing then
            give back nothing
        end
        give back ncid_na_cidr.network
    end

    to broadcast_addr(value, prefix)
        set ncid_ba_cidr to ncid_resolve_cidr(value, prefix)
        if ncid_ba_cidr is nothing then
            give back nothing
        end
        give back ncid_ba_cidr.broadcast
    end

    to network_addr_u32(value, prefix)
        set ncid_nau_cidr to ncid_resolve_cidr(value, prefix)
        if ncid_nau_cidr is nothing then
            give back nothing
        end
        give back ncid_nau_cidr.network_u32
    end

    to broadcast_addr_u32(value, prefix)
        set ncid_bau_cidr to ncid_resolve_cidr(value, prefix)
        if ncid_bau_cidr is nothing then
            give back nothing
        end
        give back ncid_bau_cidr.broadcast_u32
    end

    to network_addr_octets(value, prefix)
        set ncid_nao_cidr to ncid_resolve_cidr(value, prefix)
        if ncid_nao_cidr is nothing then
            give back nothing
        end
        give back ncid_nao_cidr.network_octets
    end

    to broadcast_addr_octets(value, prefix)
        set ncid_bao_cidr to ncid_resolve_cidr(value, prefix)
        if ncid_bao_cidr is nothing then
            give back nothing
        end
        give back ncid_bao_cidr.broadcast_octets
    end

    to cidr_to_text(value, prefix)
        set ncid_ctt_cidr to ncid_resolve_cidr(value, prefix)
        if ncid_ctt_cidr is nothing then
            give back nothing
        end
        give back ncid_ctt_cidr.cidr
    end

    to is_valid_cidr(value, prefix)
        if ncid_resolve_cidr(value, prefix) is nothing then
            give back no
        end
        give back yes
    end

    to contains(cidr, address, prefix)
        set ncid_contains_cidr to ncid_resolve_cidr(cidr, prefix)
        if ncid_contains_cidr is nothing then
            give back no
        end
        set ncid_contains_is_block to no
        if is_record(address) then
            set ncid_contains_is_block to yes
        end
        if is_list(address) then
            if length(address) is 2 then
                set ncid_contains_is_block to yes
            end
        end
        if is_text(address) then
            if text.index_of(address, "/") is not nothing then
                set ncid_contains_is_block to yes
            end
        end
        if ncid_contains_is_block then
            set ncid_contains_other to ncid_parse_cidr_value(address)
            if ncid_contains_other is nothing then
                give back no
            end
            if ncid_contains_other.network_u32 >= ncid_contains_cidr.network_u32 and ncid_contains_other.broadcast_u32 <= ncid_contains_cidr.broadcast_u32 then
                give back yes
            end
            give back no
        end
        set ncid_contains_address to ncid_ip_to_u32(address)
        if ncid_contains_address is nothing then
            give back no
        end
        if ncid_contains_address >= ncid_contains_cidr.network_u32 and ncid_contains_address <= ncid_contains_cidr.broadcast_u32 then
            give back yes
        end
        give back no
    end

    export parse_ip, parse_cidr, contains, network_addr, broadcast_addr
    export format_ip, ip_to_u32, u32_to_ip, prefix_to_mask, mask_to_prefix
    export network_addr_u32, broadcast_addr_u32, network_addr_octets, broadcast_addr_octets
    export cidr_to_text, is_valid_cidr
end
