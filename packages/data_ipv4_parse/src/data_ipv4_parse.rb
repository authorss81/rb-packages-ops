module data_ipv4_parse
    constant DIP_MAX_INT to 4294967295
    constant DIP_MAX_TEXT_LENGTH to 15
    constant DIP_DIGITS to "0123456789"
    constant DIP_THIS_NETWORK to 0
    constant DIP_RFC1918_10 to 167772160
    constant DIP_RFC1918_172 to 2886729728
    constant DIP_RFC1918_192 to 3232235520
    constant DIP_LOOPBACK to 2130706432
    constant DIP_LINK_LOCAL to 2851995648
    constant DIP_SHARED to 1681915904
    constant DIP_IETF_PROTOCOL to 3221225472
    constant DIP_SIX_TO_FOUR to 3227017984
    constant DIP_DOCUMENTATION_1 to 3221225984
    constant DIP_DOCUMENTATION_2 to 3325256704
    constant DIP_DOCUMENTATION_3 to 3405803776
    constant DIP_BENCHMARK to 3323068416
    constant DIP_MULTICAST to 3758096384
    constant DIP_RESERVED to 4026531840
    constant DIP_AS112_1 to 3223307264
    constant DIP_AMT to 3224682752
    constant DIP_AS112_2 to 3232706560

    to _dip_fail(reason)
        assert(no, "data_ipv4_parse: " + reason)
        give back nothing
    end

    to _dip_is_whole(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if math.abs(value) > DIP_MAX_INT then
            give back no
        end
        give back yes
    end

    to _dip_try_number(value)
        if type_of(value) is "decimal" then
            set dip_tn_ok to yes
            set dip_tn_number to 0
            try
                set dip_tn_number to decimal.to_number(value)
            catch dip_tn_problem
                set dip_tn_ok to no
            end
            if dip_tn_ok is no then
                give back nothing
            end
            set value to dip_tn_number
        end
        if not _dip_is_whole(value) then
            give back nothing
        end
        give back value
    end

    to _dip_octet_value(part)
        set dip_ov_length to length(part)
        if dip_ov_length is 0 then
            give back nothing
        end
        if dip_ov_length > 3 then
            give back nothing
        end
        if dip_ov_length > 1 and text.slice(part, 0, 1) is "0" then
            give back nothing
        end
        set dip_ov_number to 0
        set dip_ov_index to 0
        while dip_ov_index < dip_ov_length
            set dip_ov_digit to text.index_of(DIP_DIGITS, text.slice(part, dip_ov_index, 1))
            if dip_ov_digit is nothing then
                give back nothing
            end
            set dip_ov_number to dip_ov_number * 10 + dip_ov_digit
            set dip_ov_index to dip_ov_index + 1
        end
        if dip_ov_number > 255 then
            give back nothing
        end
        give back dip_ov_number
    end

    to _dip_octet_reason(part)
        set dip_or_length to length(part)
        if dip_or_length is 0 then
            give back "is empty"
        end
        if dip_or_length > 1 and text.slice(part, 0, 1) is "0" then
            give back "must not have leading zeros"
        end
        if dip_or_length > 3 then
            give back "must contain at most three decimal digits"
        end
        set dip_or_index to 0
        while dip_or_index < dip_or_length
            if text.index_of(DIP_DIGITS, text.slice(part, dip_or_index, 1)) is nothing then
                give back "must contain only decimal digits"
            end
            set dip_or_index to dip_or_index + 1
        end
        give back "must be in the range 0 to 255"
    end

    to _dip_try_parse_text(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > DIP_MAX_TEXT_LENGTH then
            give back nothing
        end
        set dip_tp_parts to split(value, ".")
        if length(dip_tp_parts) is not 4 then
            give back nothing
        end
        set dip_tp_octets to []
        for each dip_tp_part in dip_tp_parts
            set dip_tp_octet to _dip_octet_value(dip_tp_part)
            if dip_tp_octet is nothing then
                give back nothing
            end
            set dip_tp_octets to push(dip_tp_octets, dip_tp_octet)
        end
        give back dip_tp_octets
    end

    to _dip_parse_text_strict(value)
        if not is_text(value) then
            _dip_fail("IPv4 address must be text")
        end
        if length(value) > DIP_MAX_TEXT_LENGTH then
            _dip_fail("address must contain at most " + to_text(DIP_MAX_TEXT_LENGTH) + " characters")
        end
        set dip_ps_parts to split(value, ".")
        if length(dip_ps_parts) is not 4 then
            if length(dip_ps_parts) < 4 then
                _dip_fail("octet " + to_text(length(dip_ps_parts) + 1) + " is missing; expected exactly four dot-separated octets, got " + to_text(length(dip_ps_parts)))
            end
            _dip_fail("octet 5 is unexpected; expected exactly four dot-separated octets, got " + to_text(length(dip_ps_parts)))
        end
        set dip_ps_octets to []
        set dip_ps_index to 0
        while dip_ps_index < 4
            set dip_ps_part to dip_ps_parts[dip_ps_index]
            set dip_ps_octet to _dip_octet_value(dip_ps_part)
            if dip_ps_octet is nothing then
                _dip_fail("octet " + to_text(dip_ps_index + 1) + " \"" + dip_ps_part + "\" " + _dip_octet_reason(dip_ps_part))
            end
            set dip_ps_octets to push(dip_ps_octets, dip_ps_octet)
            set dip_ps_index to dip_ps_index + 1
        end
        give back dip_ps_octets
    end

    to _dip_try_octet_list(value)
        if not is_list(value) then
            give back nothing
        end
        if length(value) is not 4 then
            give back nothing
        end
        set dip_tol_result to []
        set dip_tol_index to 0
        while dip_tol_index < 4
            set dip_tol_octet to _dip_try_number(value[dip_tol_index])
            if dip_tol_octet is nothing then
                give back nothing
            end
            if dip_tol_octet < 0 or dip_tol_octet > 255 then
                give back nothing
            end
            set dip_tol_result to push(dip_tol_result, dip_tol_octet)
            set dip_tol_index to dip_tol_index + 1
        end
        give back dip_tol_result
    end

    to _dip_octet_list_strict(value)
        if not is_list(value) then
            _dip_fail("octets must be a list of four integers")
        end
        if length(value) is not 4 then
            _dip_fail("octet list must contain exactly four values, got " + to_text(length(value)))
        end
        set dip_ols_result to []
        set dip_ols_index to 0
        while dip_ols_index < 4
            set dip_ols_octet to _dip_try_number(value[dip_ols_index])
            if dip_ols_octet is nothing then
                _dip_fail("octet " + to_text(dip_ols_index + 1) + " must be a whole number")
            end
            if dip_ols_octet < 0 or dip_ols_octet > 255 then
                _dip_fail("octet " + to_text(dip_ols_index + 1) + " must be in the range 0 to 255")
            end
            set dip_ols_result to push(dip_ols_result, dip_ols_octet)
            set dip_ols_index to dip_ols_index + 1
        end
        give back dip_ols_result
    end

    to _dip_octets_to_int(octets)
        give back octets[0] * 16777216 + octets[1] * 65536 + octets[2] * 256 + octets[3]
    end

    to _dip_format_octets(octets)
        set dip_fo_parts to []
        for each dip_fo_octet in octets
            set dip_fo_parts to push(dip_fo_parts, to_text(dip_fo_octet))
        end
        give back text.join(dip_fo_parts, ".")
    end

    to _dip_try_address_int(value)
        if is_text(value) then
            set dip_tai_octets to _dip_try_parse_text(value)
            if dip_tai_octets is nothing then
                give back nothing
            end
            give back _dip_octets_to_int(dip_tai_octets)
        end
        if is_list(value) then
            set dip_tai_list to _dip_try_octet_list(value)
            if dip_tai_list is nothing then
                give back nothing
            end
            give back _dip_octets_to_int(dip_tai_list)
        end
        set dip_tai_number to _dip_try_number(value)
        if dip_tai_number is nothing then
            give back nothing
        end
        if dip_tai_number < 0 or dip_tai_number > DIP_MAX_INT then
            give back nothing
        end
        give back dip_tai_number
    end

    to _dip_first(number_value)
        give back math.floor(number_value / 16777216) % 256
    end

    to _dip_second(number_value)
        give back math.floor(number_value / 65536) % 256
    end

    to _dip_in_block(number_value, prefix, bits)
        set dip_ib_prefix to prefix
        set dip_ib_size to math.pow(2, 32 - bits)
        if number_value < dip_ib_prefix then
            give back no
        end
        if number_value >= dip_ib_prefix + dip_ib_size then
            give back no
        end
        give back yes
    end

    to _dip_number_or_fail(value, reason)
        set dip_nof_number to _dip_try_address_int(value)
        if dip_nof_number is nothing then
            _dip_fail(reason)
        end
        give back dip_nof_number
    end

    to ipv4_parse(value)
        give back _dip_parse_text_strict(value)
    end

    to ipv4_format(value)
        set dip_f_octets to nothing
        if is_text(value) then
            set dip_f_octets to _dip_parse_text_strict(value)
        else if is_list(value) then
            set dip_f_octets to _dip_octet_list_strict(value)
        else
            _dip_fail("address must be canonical text or a list of four octets")
        end
        give back _dip_format_octets(dip_f_octets)
    end

    to ipv4_to_int(value)
        if is_text(value) then
            give back _dip_octets_to_int(_dip_parse_text_strict(value))
        end
        if is_list(value) then
            give back _dip_octets_to_int(_dip_octet_list_strict(value))
        end
        set dip_ti_number to _dip_try_number(value)
        if dip_ti_number is nothing then
            _dip_fail("value must be an IPv4 address or a whole integer from 0 to 4294967295")
        end
        if dip_ti_number < 0 or dip_ti_number > DIP_MAX_INT then
            _dip_fail("integer must be in the range 0 to 4294967295")
        end
        give back dip_ti_number
    end

    to ipv4_from_int(value)
        set dip_fi_number to _dip_try_number(value)
        if dip_fi_number is nothing then
            _dip_fail("integer must be a whole number from 0 to 4294967295")
        end
        if dip_fi_number < 0 or dip_fi_number > DIP_MAX_INT then
            _dip_fail("integer must be in the range 0 to 4294967295")
        end
        set dip_fi_octets to []
        set dip_fi_octets to push(dip_fi_octets, math.floor(dip_fi_number / 16777216) % 256)
        set dip_fi_octets to push(dip_fi_octets, math.floor(dip_fi_number / 65536) % 256)
        set dip_fi_octets to push(dip_fi_octets, math.floor(dip_fi_number / 256) % 256)
        set dip_fi_octets to push(dip_fi_octets, dip_fi_number % 256)
        give back _dip_format_octets(dip_fi_octets)
    end

    to ipv4_is_valid(value)
        if not is_text(value) then
            give back no
        end
        if _dip_try_parse_text(value) is nothing then
            give back no
        end
        give back yes
    end

    to ipv4_try_format(value)
        set dip_tf_octets to nothing
        if is_text(value) then
            set dip_tf_octets to _dip_try_parse_text(value)
        else if is_list(value) then
            set dip_tf_octets to _dip_try_octet_list(value)
        else
            give back nothing
        end
        if dip_tf_octets is nothing then
            give back nothing
        end
        give back _dip_format_octets(dip_tf_octets)
    end

    to ipv4_try_from_int(value)
        set dip_tfi_number to _dip_try_number(value)
        if dip_tfi_number is nothing then
            give back nothing
        end
        if dip_tfi_number < 0 or dip_tfi_number > DIP_MAX_INT then
            give back nothing
        end
        give back ipv4_from_int(dip_tfi_number)
    end

    to ipv4_is_rfc1918(value)
        set dip_irfc_number to _dip_try_address_int(value)
        if dip_irfc_number is nothing then
            give back no
        end
        if _dip_in_block(dip_irfc_number, DIP_RFC1918_10, 8) then
            give back yes
        end
        if _dip_in_block(dip_irfc_number, DIP_RFC1918_172, 12) then
            give back yes
        end
        if _dip_in_block(dip_irfc_number, DIP_RFC1918_192, 16) then
            give back yes
        end
        give back no
    end

    to ipv4_is_this_network(value)
        set dip_itn_number to _dip_try_address_int(value)
        if dip_itn_number is nothing then
            give back no
        end
        give back _dip_in_block(dip_itn_number, DIP_THIS_NETWORK, 8)
    end

    to ipv4_is_ietf_protocol(value)
        set dip_iip_number to _dip_try_address_int(value)
        if dip_iip_number is nothing then
            give back no
        end
        give back _dip_in_block(dip_iip_number, DIP_IETF_PROTOCOL, 24)
    end

    to ipv4_is_six_to_four(value)
        set dip_istf_number to _dip_try_address_int(value)
        if dip_istf_number is nothing then
            give back no
        end
        give back _dip_in_block(dip_istf_number, DIP_SIX_TO_FOUR, 24)
    end

    to ipv4_is_as112(value)
        set dip_ia_number to _dip_try_address_int(value)
        if dip_ia_number is nothing then
            give back no
        end
        if _dip_in_block(dip_ia_number, DIP_AS112_1, 24) then
            give back yes
        end
        if _dip_in_block(dip_ia_number, DIP_AS112_2, 24) then
            give back yes
        end
        give back no
    end

    to ipv4_is_amt(value)
        set dip_iam_number to _dip_try_address_int(value)
        if dip_iam_number is nothing then
            give back no
        end
        give back _dip_in_block(dip_iam_number, DIP_AMT, 24)
    end

    to ipv4_is_limited_broadcast(value)
        set dip_ilb_number to _dip_try_address_int(value)
        if dip_ilb_number is nothing then
            give back no
        end
        if dip_ilb_number is DIP_MAX_INT then
            give back yes
        end
        give back no
    end

    to ipv4_is_private(value)
        set dip_ip_number to _dip_try_address_int(value)
        if dip_ip_number is nothing then
            give back no
        end
        set dip_ip_first to _dip_first(dip_ip_number)
        set dip_ip_second to _dip_second(dip_ip_number)
        if dip_ip_first is 10 then
            give back yes
        end
        if dip_ip_first is 172 and dip_ip_second >= 16 and dip_ip_second <= 31 then
            give back yes
        end
        if dip_ip_first is 192 and dip_ip_second is 168 then
            give back yes
        end
        if dip_ip_first is 127 then
            give back yes
        end
        if dip_ip_first is 169 and dip_ip_second is 254 then
            give back yes
        end
        give back no
    end

    to ipv4_is_loopback(value)
        set dip_il_number to _dip_try_address_int(value)
        if dip_il_number is nothing then
            give back no
        end
        if _dip_first(dip_il_number) is 127 then
            give back yes
        end
        give back no
    end

    to ipv4_is_link_local(value)
        set dip_ill_number to _dip_try_address_int(value)
        if dip_ill_number is nothing then
            give back no
        end
        if _dip_first(dip_ill_number) is 169 and _dip_second(dip_ill_number) is 254 then
            give back yes
        end
        give back no
    end

    to ipv4_is_multicast(value)
        set dip_im_number to _dip_try_address_int(value)
        if dip_im_number is nothing then
            give back no
        end
        set dip_im_first to _dip_first(dip_im_number)
        if dip_im_first >= 224 and dip_im_first <= 239 then
            give back yes
        end
        give back no
    end

    to ipv4_is_broadcast(value)
        set dip_ib_number to _dip_try_address_int(value)
        if dip_ib_number is nothing then
            give back no
        end
        if dip_ib_number is DIP_MAX_INT then
            give back yes
        end
        give back no
    end

    to ipv4_is_unspecified(value)
        set dip_iu_number to _dip_try_address_int(value)
        if dip_iu_number is nothing then
            give back no
        end
        if dip_iu_number is 0 then
            give back yes
        end
        give back no
    end

    to ipv4_try_parse(value)
        give back _dip_try_parse_text(value)
    end

    to ipv4_try_to_int(value)
        give back _dip_try_address_int(value)
    end

    to ipv4_is_shared(value)
        set dip_is_number to _dip_try_address_int(value)
        if dip_is_number is nothing then
            give back no
        end
        give back _dip_in_block(dip_is_number, DIP_SHARED, 10)
    end

    to ipv4_is_documentation(value)
        set dip_id_number to _dip_try_address_int(value)
        if dip_id_number is nothing then
            give back no
        end
        if _dip_in_block(dip_id_number, DIP_DOCUMENTATION_1, 24) then
            give back yes
        end
        if _dip_in_block(dip_id_number, DIP_DOCUMENTATION_2, 24) then
            give back yes
        end
        if _dip_in_block(dip_id_number, DIP_DOCUMENTATION_3, 24) then
            give back yes
        end
        give back no
    end

    to ipv4_is_benchmark(value)
        set dip_ib_number to _dip_try_address_int(value)
        if dip_ib_number is nothing then
            give back no
        end
        give back _dip_in_block(dip_ib_number, DIP_BENCHMARK, 15)
    end

    to ipv4_is_reserved(value)
        set dip_ir_number to _dip_try_address_int(value)
        if dip_ir_number is nothing then
            give back no
        end
        give back _dip_in_block(dip_ir_number, DIP_RESERVED, 4)
    end

    to ipv4_is_global(value)
        set dip_ig_number to _dip_try_address_int(value)
        if dip_ig_number is nothing then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_THIS_NETWORK, 8) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_RFC1918_10, 8) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_LOOPBACK, 8) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_LINK_LOCAL, 16) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_SHARED, 10) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_RFC1918_172, 12) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_RFC1918_192, 16) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_IETF_PROTOCOL, 24) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_SIX_TO_FOUR, 24) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_AS112_1, 24) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_AMT, 24) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_AS112_2, 24) then
            give back no
        end
        if ipv4_is_documentation(dip_ig_number) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_BENCHMARK, 15) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_MULTICAST, 4) then
            give back no
        end
        if _dip_in_block(dip_ig_number, DIP_RESERVED, 4) then
            give back no
        end
        give back yes
    end

    to ipv4_is_public(value)
        give back ipv4_is_global(value)
    end

    to ipv4_is_special(value)
        set dip_isp_number to _dip_try_address_int(value)
        if dip_isp_number is nothing then
            give back no
        end
        if ipv4_is_global(dip_isp_number) then
            give back no
        end
        give back yes
    end

    to _dip_class_of(number_value)
        set dip_co_first to _dip_first(number_value)
        if dip_co_first < 128 then
            give back "A"
        end
        if dip_co_first < 192 then
            give back "B"
        end
        if dip_co_first < 224 then
            give back "C"
        end
        if dip_co_first < 240 then
            give back "D"
        end
        give back "E"
    end

    to ipv4_class(value)
        set dip_c_number to _dip_number_or_fail(value, "value must be an IPv4 address or a whole integer from 0 to 4294967295")
        give back _dip_class_of(dip_c_number)
    end

    to ipv4_try_class(value)
        set dip_tc_number to _dip_try_address_int(value)
        if dip_tc_number is nothing then
            give back nothing
        end
        give back _dip_class_of(dip_tc_number)
    end

    export ipv4_parse, ipv4_format, ipv4_to_int, ipv4_from_int, ipv4_is_private, ipv4_is_valid, ipv4_is_loopback, ipv4_is_link_local, ipv4_is_multicast, ipv4_is_broadcast, ipv4_is_unspecified, ipv4_try_parse, ipv4_try_to_int, ipv4_try_format, ipv4_try_from_int, ipv4_is_shared, ipv4_is_documentation, ipv4_is_benchmark, ipv4_is_reserved, ipv4_is_global, ipv4_is_public, ipv4_is_special, ipv4_is_rfc1918, ipv4_is_this_network, ipv4_is_ietf_protocol, ipv4_is_six_to_four, ipv4_is_limited_broadcast, ipv4_is_as112, ipv4_is_amt, ipv4_class, ipv4_try_class
end
