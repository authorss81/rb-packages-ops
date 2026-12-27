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
    constant NMA_ASCII_TEXT to " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\t\n\r"

    to _nma_is_ascii_text(nma_iat_value)
        if not is_text(nma_iat_value) then
            give back no
        end
        set nma_iat_size to length(nma_iat_value)
        if nma_iat_size > NMA_MAX_RAW_TEXT then
            give back no
        end
        set nma_iat_index to 0
        set nma_iat_rebuilt to ""
        while nma_iat_index < nma_iat_size
            set nma_iat_character to text.slice(nma_iat_value, nma_iat_index, 1)
            if not is_text(nma_iat_character) then
                give back no
            end
            if length(nma_iat_character) is not 1 then
                give back no
            end
            if text.index_of(NMA_ASCII_TEXT, nma_iat_character) is nothing then
                give back no
            end
            set nma_iat_rebuilt to nma_iat_rebuilt + nma_iat_character
            set nma_iat_index to nma_iat_index + 1
        end
        if length(nma_iat_rebuilt) is not nma_iat_size then
            give back no
        end
        if nma_iat_rebuilt is not nma_iat_value then
            give back no
        end
        give back yes
    end

    to _nma_is_whitespace(nma_iw_character)
        if not is_text(nma_iw_character) then
            give back no
        end
        if length(nma_iw_character) is not 1 then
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
        if is_number(nma_hv_lower) then
            if nma_hv_lower >= 0 and nma_hv_lower < 16 then
                give back nma_hv_lower
            end
        end
        set nma_hv_upper to text.index_of(NMA_HEX_UPPER, nma_hv_character)
        if is_number(nma_hv_upper) then
            if nma_hv_upper >= 0 and nma_hv_upper < 16 then
                give back nma_hv_upper
            end
        end
        give back nothing
    end

    to _nma_hex_text(nma_ht_value)
        if not is_text(nma_ht_value) then
            give back nothing
        end
        if length(nma_ht_value) > NMA_MAX_RAW_TEXT then
            give back nothing
        end
        if not _nma_is_ascii_text(nma_ht_value) then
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
        if not _nma_is_ascii_text(nma_pt_value) then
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

    to _nma_fail(nma_f_reason)
        set nma_f_message to "net_mac_addr: " + to_text(nma_f_reason)
        // Explicit, catchable package error. `assert(no, ...)` is Redblue's
        // documented runtime-failure primitive and is the convention used by
        // the other packages in this repository. It raises a Runtime error
        // carrying the message, so callers can catch it by kind and never see
        // a sentinel value returned from a strict parser.
        assert(no, nma_f_message)
        // Defensive fallback for runtimes that compile assertions out: never
        // return a plausible octet list from a strict parser.
        give back nothing
    end

    to _nma_is_finite(nma_if_value)
        if not is_number(nma_if_value) then
            give back no
        end
        // Guard NaN identity and subtraction so runtimes that trap non-finite
        // arithmetic return no instead of raising out of the helper.
        try
            if nma_if_value is not nma_if_value then
                give back no
            end
            set nma_if_difference to nma_if_value - nma_if_value
            if nma_if_difference is not 0 then
                give back no
            end
        catch nma_if_error
            give back no
        end
        give back yes
    end

    // An octet must be an exact integral number in 0..255. Integral-valued
    // floats (0.0, 255.0, -0.0) are documented as accepted and are normalized
    // to integers; every non-integral numeric value, including values that
    // round to an integer in IEEE-754 (for example 254.99999999999997 or
    // 255.00000000000003) and subnormal values near zero, is rejected.
    to _nma_is_octet_number(nma_ion_value)
        if not _nma_is_finite(nma_ion_value) then
            give back no
        end
        set nma_ion_integer to nothing
        try
            set nma_ion_integer to math.floor(nma_ion_value)
        catch nma_ion_floor_error
            give back no
        end
        if not is_number(nma_ion_integer) then
            give back no
        end
        // Exact integral test: floor(value) must equal value. This rejects
        // fractional, subnormal, and precision-rounded near-integer values.
        if nma_ion_integer is not nma_ion_value then
            give back no
        end
        if nma_ion_integer < 0 or nma_ion_integer > 255 then
            give back no
        end
        give back yes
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
            if not _nma_is_octet_number(nma_norm_item) then
                give back nothing
            end
            set nma_norm_integer to math.floor(nma_norm_item)
            // Normalize both -0.0 and 0.0 to integer 0.
            if nma_norm_integer is 0 then
                set nma_norm_integer to 0
            end
            set nma_norm_octets to push(nma_norm_octets, nma_norm_integer)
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

    to is_multicast_strict(nma_mcs_value)
        set nma_mcs_octets to _nma_normalize(nma_mcs_value)
        if nma_mcs_octets is nothing then
            give back nothing
        end
        if nma_mcs_octets[0] % 2 is 1 then
            give back yes
        end
        give back no
    end

    to is_multicast(nma_mc_value)
        set nma_mc_result to is_multicast_strict(nma_mc_value)
        if nma_mc_result is nothing then
            give back no
        end
        give back nma_mc_result
    end

    to is_unicast_strict(nma_ucs_value)
        set nma_ucs_octets to _nma_normalize(nma_ucs_value)
        if nma_ucs_octets is nothing then
            give back nothing
        end
        if nma_ucs_octets[0] % 2 is 0 then
            give back yes
        end
        give back no
    end

    to is_unicast(nma_uc_value)
        set nma_uc_result to is_unicast_strict(nma_uc_value)
        if nma_uc_result is nothing then
            give back no
        end
        give back nma_uc_result
    end

    to is_broadcast_strict(nma_bcs_value)
        set nma_bcs_octets to _nma_normalize(nma_bcs_value)
        if nma_bcs_octets is nothing then
            give back nothing
        end
        // IEEE 802 broadcast is defined only for 48-bit MAC addresses.
        if length(nma_bcs_octets) is not 6 then
            give back no
        end
        for each nma_bcs_octet in nma_bcs_octets
            if nma_bcs_octet is not 255 then
                give back no
            end
        end
        give back yes
    end

    to is_broadcast(nma_bc_value)
        set nma_bc_result to is_broadcast_strict(nma_bc_value)
        if nma_bc_result is nothing then
            give back no
        end
        give back nma_bc_result
    end

    to classify(nma_cl_value)
        set nma_cl_octets to _nma_normalize(nma_cl_value)
        if nma_cl_octets is nothing then
            give back nothing
        end
        set nma_cl_kind to "mac48"
        if length(nma_cl_octets) is 8 then
            set nma_cl_kind to "eui64"
        end
        set nma_cl_first to nma_cl_octets[0]
        set nma_cl_multicast to no
        if nma_cl_first % 2 is 1 then
            set nma_cl_multicast to yes
        end
        set nma_cl_local to no
        if math.floor(nma_cl_first / 2) % 2 is 1 then
            set nma_cl_local to yes
        end
        set nma_cl_broadcast to no
        if length(nma_cl_octets) is 6 then
            set nma_cl_all_ones to yes
            for each nma_cl_octet in nma_cl_octets
                if nma_cl_octet is not 255 then
                    set nma_cl_all_ones to no
                end
            end
            set nma_cl_broadcast to nma_cl_all_ones
        end
        give back {
            kind: nma_cl_kind,
            octets: nma_cl_octets,
            multicast: nma_cl_multicast,
            unicast: not nma_cl_multicast,
            broadcast: nma_cl_broadcast,
            locally_administered: nma_cl_local,
            universally_administered: not nma_cl_local
        }
    end

    to parse_mac_strict(nma_pms_value)
        set nma_pms_octets to _nma_normalize(nma_pms_value)
        if nma_pms_octets is nothing then
            give back _nma_fail("invalid MAC/EUI-64 value")
        end
        give back nma_pms_octets
    end

    to is_locally_administered_strict(nma_las_value)
        set nma_las_octets to _nma_normalize(nma_las_value)
        if nma_las_octets is nothing then
            give back nothing
        end
        if math.floor(nma_las_octets[0] / 2) % 2 is 1 then
            give back yes
        end
        give back no
    end

    to is_locally_administered(nma_la_value)
        set nma_la_result to is_locally_administered_strict(nma_la_value)
        if nma_la_result is nothing then
            give back no
        end
        give back nma_la_result
    end

    to is_universally_administered_strict(nma_uas_value)
        set nma_uas_octets to _nma_normalize(nma_uas_value)
        if nma_uas_octets is nothing then
            give back nothing
        end
        if math.floor(nma_uas_octets[0] / 2) % 2 is 0 then
            give back yes
        end
        give back no
    end

    to is_universally_administered(nma_ua_value)
        set nma_ua_result to is_universally_administered_strict(nma_ua_value)
        if nma_ua_result is nothing then
            give back no
        end
        give back nma_ua_result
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

    export parse_mac, parse_mac_strict, classify, format_colon, format_dash, format_cisco, format_compact, is_multicast, is_unicast, is_broadcast, is_multicast_strict, is_unicast_strict, is_broadcast_strict, is_locally_administered, is_universally_administered, is_locally_administered_strict, is_universally_administered_strict, oui_octets, oui_prefix, eui64_from_mac, mac_from_eui64, eui64_from_mac_modified, mac_from_eui64_modified
end
