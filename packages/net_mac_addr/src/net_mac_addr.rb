// net_mac_addr - pure Redblue IEEE 802 MAC-48 and EUI-64 address helpers.
//
// A parsed address is a list of six octets (MAC-48) or eight octets (EUI-64).
// parse_mac accepts colon, hyphen, Cisco dotted, and compact hexadecimal text.
// The format_* helpers accept either text or an octet list and always render
// lowercase output. The predicates follow IEEE 802: the least significant bit
// of the first octet is the I/G multicast bit and the next bit is the U/L
// locally-administered bit. oui_prefix returns the 24-bit organizationally
// unique identifier as lowercase colon-separated text.
//
// Text parsing follows IEEE 802 and RFC 7042 presentation conventions. The
// implementation is original pure Redblue and is informed by Python's
// netaddr package (BSD-3-Clause), the Rust macaddr crate (MIT/Apache-2.0),
// and Go's net.ParseMAC (BSD-3-Clause).

module net_mac_addr
    constant NMA_HEX to "0123456789abcdef"
    constant NMA_HEX_UPPER to "0123456789ABCDEF"
    constant NMA_WHITESPACE to " \t\n\r"
    constant NMA_MAX_RAW_TEXT to 256
    constant NMA_MAX_TEXT to 64

    to _nma_is_whitespace(nma_iw_character)
        if nma_iw_character is "" then
            give back no
        end
        if text.index_of(NMA_WHITESPACE, nma_iw_character) is nothing then
            give back no
        end
        give back yes
    end

    to _nma_trim_ascii(nma_ta_value)
        set nma_ta_start to 0
        set nma_ta_end to length(nma_ta_value)
        while nma_ta_start < nma_ta_end
            if not _nma_is_whitespace(text.slice(nma_ta_value, nma_ta_start, 1)) then
                break
            end
            set nma_ta_start to nma_ta_start + 1
        end
        while nma_ta_end > nma_ta_start
            if not _nma_is_whitespace(text.slice(nma_ta_value, nma_ta_end - 1, 1)) then
                break
            end
            set nma_ta_end to nma_ta_end - 1
        end
        give back text.slice(nma_ta_value, nma_ta_start, nma_ta_end - nma_ta_start)
    end

    to _nma_hex_value(nma_hv_character)
        if not is_text(nma_hv_character) then
            give back nothing
        end
        if length(nma_hv_character) is not 1 then
            give back nothing
        end
        set nma_hv_lower to text.index_of(NMA_HEX, nma_hv_character)
        if nma_hv_lower is not nothing then
            give back nma_hv_lower
        end
        give back text.index_of(NMA_HEX_UPPER, nma_hv_character)
    end

    to _nma_hex_text(nma_ht_value)
        if not is_text(nma_ht_value) then
            give back nothing
        end
        if length(nma_ht_value) > NMA_MAX_RAW_TEXT then
            give back nothing
        end
        set nma_ht_trimmed to _nma_trim_ascii(nma_ht_value)
        if length(nma_ht_trimmed) is 0 then
            give back nothing
        end
        if length(nma_ht_trimmed) > NMA_MAX_TEXT then
            give back nothing
        end
        set nma_ht_index to 0
        while nma_ht_index < length(nma_ht_trimmed)
            if _nma_hex_value(text.slice(nma_ht_trimmed, nma_ht_index, 1)) is nothing then
                give back nothing
            end
            set nma_ht_index to nma_ht_index + 1
        end
        give back lowercase(nma_ht_trimmed)
    end

    to _nma_octets_from_hex(nma_of_hex)
        if not is_text(nma_of_hex) then
            give back nothing
        end
        if length(nma_of_hex) % 2 is not 0 then
            give back nothing
        end
        if length(nma_of_hex) is not 12 then
            if length(nma_of_hex) is not 16 then
                give back nothing
            end
        end
        set nma_of_octets to []
        set nma_of_index to 0
        while nma_of_index < length(nma_of_hex)
            set nma_of_high to _nma_hex_value(text.slice(nma_of_hex, nma_of_index, 1))
            set nma_of_low to _nma_hex_value(text.slice(nma_of_hex, nma_of_index + 1, 1))
            if nma_of_high is nothing or nma_of_low is nothing then
                give back nothing
            end
            set nma_of_octets to push(nma_of_octets, nma_of_high * 16 + nma_of_low)
            set nma_of_index to nma_of_index + 2
        end
        give back nma_of_octets
    end

    to _nma_part_to_hex(nma_pth_part, nma_pth_width)
        if not is_text(nma_pth_part) then
            give back nothing
        end
        if length(nma_pth_part) is not nma_pth_width then
            give back nothing
        end
        set nma_pth_index to 0
        while nma_pth_index < nma_pth_width
            if _nma_hex_value(text.slice(nma_pth_part, nma_pth_index, 1)) is nothing then
                give back nothing
            end
            set nma_pth_index to nma_pth_index + 1
        end
        give back lowercase(nma_pth_part)
    end

    to _nma_parse_separated(nma_ps_text, nma_ps_separator, nma_ps_width)
        set nma_ps_parts to split(nma_ps_text, nma_ps_separator)
        set nma_ps_count to length(nma_ps_parts)
        if nma_ps_count is not 6 then
            if nma_ps_count is not 8 then
                give back nothing
            end
        end
        set nma_ps_hex to ""
        for each nma_ps_part in nma_ps_parts
            set nma_ps_chunk to _nma_part_to_hex(nma_ps_part, nma_ps_width)
            if nma_ps_chunk is nothing then
                give back nothing
            end
            set nma_ps_hex to nma_ps_hex + nma_ps_chunk
        end
        give back _nma_octets_from_hex(nma_ps_hex)
    end

    to _nma_parse_dotted(nma_pdot_text)
        set nma_pdot_parts to split(nma_pdot_text, ".")
        set nma_pdot_count to length(nma_pdot_parts)
        if nma_pdot_count is not 3 and nma_pdot_count is not 4 then
            give back nothing
        end
        set nma_pdot_hex to ""
        for each nma_pdot_part in nma_pdot_parts
            set nma_pdot_chunk to _nma_part_to_hex(nma_pdot_part, 4)
            if nma_pdot_chunk is nothing then
                give back nothing
            end
            set nma_pdot_hex to nma_pdot_hex + nma_pdot_chunk
        end
        give back _nma_octets_from_hex(nma_pdot_hex)
    end

    to _nma_parse_text(nma_pt_value)
        if not is_text(nma_pt_value) then
            give back nothing
        end
        if length(nma_pt_value) > NMA_MAX_RAW_TEXT then
            give back nothing
        end
        set nma_pt_trimmed to _nma_trim_ascii(nma_pt_value)
        if length(nma_pt_trimmed) is 0 then
            give back nothing
        end
        if length(nma_pt_trimmed) > NMA_MAX_TEXT then
            give back nothing
        end
        if contains(nma_pt_trimmed, ":") then
            if contains(nma_pt_trimmed, "-") or contains(nma_pt_trimmed, ".") then
                give back nothing
            end
            give back _nma_parse_separated(nma_pt_trimmed, ":", 2)
        end
        if contains(nma_pt_trimmed, "-") then
            if contains(nma_pt_trimmed, ":") or contains(nma_pt_trimmed, ".") then
                give back nothing
            end
            give back _nma_parse_separated(nma_pt_trimmed, "-", 2)
        end
        if contains(nma_pt_trimmed, ".") then
            if contains(nma_pt_trimmed, ":") or contains(nma_pt_trimmed, "-") then
                give back nothing
            end
            give back _nma_parse_dotted(nma_pt_trimmed)
        end
        set nma_pt_compact to _nma_hex_text(nma_pt_trimmed)
        if nma_pt_compact is nothing then
            give back nothing
        end
        if length(nma_pt_compact) is not 12 then
            if length(nma_pt_compact) is not 16 then
                give back nothing
            end
        end
        give back _nma_octets_from_hex(nma_pt_compact)
    end

    to _nma_normalize(nma_norm_value)
        if is_text(nma_norm_value) then
            give back _nma_parse_text(nma_norm_value)
        end
        if not is_list(nma_norm_value) then
            give back nothing
        end
        if length(nma_norm_value) is not 6 then
            if length(nma_norm_value) is not 8 then
                give back nothing
            end
        end
        set nma_norm_octets to []
        for each nma_norm_item in nma_norm_value
            if not is_number(nma_norm_item) then
                give back nothing
            end
            if not (nma_norm_item is math.floor(nma_norm_item)) then
                give back nothing
            end
            if nma_norm_item < 0 or nma_norm_item > 255 then
                give back nothing
            end
            set nma_norm_octets to push(nma_norm_octets, math.floor(nma_norm_item))
        end
        give back nma_norm_octets
    end

    to _nma_byte_hex(nma_bh_value)
        set nma_bh_high to math.floor(nma_bh_value / 16)
        set nma_bh_low to nma_bh_value % 16
        give back text.slice(NMA_HEX, nma_bh_high, 1) + text.slice(NMA_HEX, nma_bh_low, 1)
    end

    to _nma_hex_from_octets(nma_hfo_octets)
        set nma_hfo_hex to ""
        for each nma_hfo_octet in nma_hfo_octets
            set nma_hfo_hex to nma_hfo_hex + _nma_byte_hex(nma_hfo_octet)
        end
        give back nma_hfo_hex
    end

    to _nma_format_separated(nma_fsep_value, nma_fsep_separator)
        set nma_fsep_octets to _nma_normalize(nma_fsep_value)
        if nma_fsep_octets is nothing then
            give back nothing
        end
        set nma_fsep_parts to []
        for each nma_fsep_octet in nma_fsep_octets
            set nma_fsep_parts to push(nma_fsep_parts, _nma_byte_hex(nma_fsep_octet))
        end
        give back join(nma_fsep_parts, nma_fsep_separator)
    end

    to parse_mac(value)
        give back _nma_parse_text(value)
    end

    to format_colon(value)
        give back _nma_format_separated(value, ":")
    end

    to format_dash(value)
        give back _nma_format_separated(value, "-")
    end

    to format_cisco(nma_fc_value)
        set nma_fc_octets to _nma_normalize(nma_fc_value)
        if nma_fc_octets is nothing then
            give back nothing
        end
        set nma_fc_hex to _nma_hex_from_octets(nma_fc_octets)
        set nma_fc_parts to []
        set nma_fc_index to 0
        while nma_fc_index < length(nma_fc_hex)
            set nma_fc_parts to push(nma_fc_parts, text.slice(nma_fc_hex, nma_fc_index, 4))
            set nma_fc_index to nma_fc_index + 4
        end
        give back join(nma_fc_parts, ".")
    end

    to format_compact(value)
        set nma_fcompact_octets to _nma_normalize(value)
        if nma_fcompact_octets is nothing then
            give back nothing
        end
        give back _nma_hex_from_octets(nma_fcompact_octets)
    end

    to is_multicast(nma_mc_value)
        set nma_mc_octets to _nma_normalize(nma_mc_value)
        if nma_mc_octets is nothing then
            give back no
        end
        if nma_mc_octets[0] % 2 is 1 then
            give back yes
        end
        give back no
    end

    to is_unicast(nma_uc_value)
        set nma_uc_octets to _nma_normalize(nma_uc_value)
        if nma_uc_octets is nothing then
            give back no
        end
        if nma_uc_octets[0] % 2 is 0 then
            give back yes
        end
        give back no
    end

    to is_broadcast(nma_bc_value)
        set nma_bc_octets to _nma_normalize(nma_bc_value)
        if nma_bc_octets is nothing then
            give back no
        end
        for each nma_bc_octet in nma_bc_octets
            if nma_bc_octet is not 255 then
                give back no
            end
        end
        give back yes
    end

    to is_locally_administered(nma_la_value)
        set nma_la_octets to _nma_normalize(nma_la_value)
        if nma_la_octets is nothing then
            give back no
        end
        if math.floor(nma_la_octets[0] / 2) % 2 is 1 then
            give back yes
        end
        give back no
    end

    to is_universally_administered(nma_ua_value)
        set nma_ua_octets to _nma_normalize(nma_ua_value)
        if nma_ua_octets is nothing then
            give back no
        end
        if math.floor(nma_ua_octets[0] / 2) % 2 is 0 then
            give back yes
        end
        give back no
    end

    to oui_octets(nma_oo_value)
        set nma_oo_octets to _nma_normalize(nma_oo_value)
        if nma_oo_octets is nothing then
            give back nothing
        end
        set nma_oo_result to []
        set nma_oo_index to 0
        while nma_oo_index < 3
            set nma_oo_result to push(nma_oo_result, nma_oo_octets[nma_oo_index])
            set nma_oo_index to nma_oo_index + 1
        end
        give back nma_oo_result
    end

    to oui_prefix(nma_op_value)
        set nma_op_octets to oui_octets(nma_op_value)
        if nma_op_octets is nothing then
            give back nothing
        end
        give back _nma_byte_hex(nma_op_octets[0]) + ":" + _nma_byte_hex(nma_op_octets[1]) + ":" + _nma_byte_hex(nma_op_octets[2])
    end

    to eui64_from_mac(nma_em_value)
        set nma_em_octets to _nma_normalize(nma_em_value)
        if nma_em_octets is nothing then
            give back nothing
        end
        if length(nma_em_octets) is not 6 then
            give back nothing
        end
        set nma_em_result to []
        set nma_em_index to 0
        while nma_em_index < 3
            set nma_em_result to push(nma_em_result, nma_em_octets[nma_em_index])
            set nma_em_index to nma_em_index + 1
        end
        set nma_em_result to push(nma_em_result, 255)
        set nma_em_result to push(nma_em_result, 254)
        set nma_em_index to 3
        while nma_em_index < 6
            set nma_em_result to push(nma_em_result, nma_em_octets[nma_em_index])
            set nma_em_index to nma_em_index + 1
        end
        give back nma_em_result
    end

    to mac_from_eui64(nma_me_value)
        set nma_me_octets to _nma_normalize(nma_me_value)
        if nma_me_octets is nothing then
            give back nothing
        end
        if length(nma_me_octets) is not 8 then
            give back nothing
        end
        if nma_me_octets[3] is not 255 or nma_me_octets[4] is not 254 then
            give back nothing
        end
        set nma_me_result to []
        set nma_me_index to 0
        while nma_me_index < 3
            set nma_me_result to push(nma_me_result, nma_me_octets[nma_me_index])
            set nma_me_index to nma_me_index + 1
        end
        set nma_me_index to 5
        while nma_me_index < 8
            set nma_me_result to push(nma_me_result, nma_me_octets[nma_me_index])
            set nma_me_index to nma_me_index + 1
        end
        give back nma_me_result
    end

    to eui64_from_mac_modified(nma_emm_value)
        set nma_emm_base to eui64_from_mac(nma_emm_value)
        if nma_emm_base is nothing then
            give back nothing
        end
        set nma_emm_first to nma_emm_base[0]
        if math.floor(nma_emm_first / 2) % 2 is 1 then
            set nma_emm_first to nma_emm_first - 2
        else
            set nma_emm_first to nma_emm_first + 2
        end
        set nma_emm_result to [nma_emm_first]
        set nma_emm_index to 1
        while nma_emm_index < 8
            set nma_emm_result to push(nma_emm_result, nma_emm_base[nma_emm_index])
            set nma_emm_index to nma_emm_index + 1
        end
        give back nma_emm_result
    end

    to mac_from_eui64_modified(nma_mem_value)
        set nma_mem_octets to _nma_normalize(nma_mem_value)
        if nma_mem_octets is nothing then
            give back nothing
        end
        if length(nma_mem_octets) is not 8 then
            give back nothing
        end
        if nma_mem_octets[3] is not 255 or nma_mem_octets[4] is not 254 then
            give back nothing
        end
        set nma_mem_first to nma_mem_octets[0]
        if math.floor(nma_mem_first / 2) % 2 is 1 then
            set nma_mem_first to nma_mem_first - 2
        else
            set nma_mem_first to nma_mem_first + 2
        end
        set nma_mem_result to [nma_mem_first]
        set nma_mem_index to 1
        while nma_mem_index < 3
            set nma_mem_result to push(nma_mem_result, nma_mem_octets[nma_mem_index])
            set nma_mem_index to nma_mem_index + 1
        end
        set nma_mem_index to 5
        while nma_mem_index < 8
            set nma_mem_result to push(nma_mem_result, nma_mem_octets[nma_mem_index])
            set nma_mem_index to nma_mem_index + 1
        end
        give back nma_mem_result
    end

    export parse_mac, format_colon, format_dash, format_cisco, format_compact, is_multicast, is_unicast, is_broadcast, is_locally_administered, is_universally_administered, oui_octets, oui_prefix, eui64_from_mac, mac_from_eui64, eui64_from_mac_modified, mac_from_eui64_modified
end
