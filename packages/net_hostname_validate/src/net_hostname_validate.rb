// net_hostname_validate - pure Redblue hostname validation and IDNA conversion.
//
// Hostnames follow RFC 1034 and RFC 1123: labels are 1..63 octets from the LDH
// set (letters, digits, hyphen), cannot begin or end with a hyphen, and the
// whole name is at most 253 octets excluding an optional trailing dot. Unicode
// labels are lowercased and Punycode encoded as "xn--" A-labels using RFC 3492.
//
// Every local is prefixed so a nested helper cannot overwrite a caller's
// binding.

module net_hostname_validate
    constant NHV_MAX_INPUT_TEXT to 1024
    constant NHV_MAX_LABEL_OCTETS to 63
    constant NHV_MAX_NAME_OCTETS to 253
    // An A-label is "xn--" plus a Punycode suffix that is never shorter than
    // the mapped U-label it represents, so any mapped label longer than this
    // can only produce an A-label above the 63-octet limit. Rejecting it up
    // front bounds Punycode work on very long Unicode labels.
    constant NHV_MAX_PUNY_INPUT_CHARS to 59
    // A 63-octet A-label is "xn--" plus at most 59 Punycode suffix octets.
    // The encoder rejects a longer suffix before it can be held as text.
    constant NHV_MAX_PUNY_OUTPUT_CHARS to 59
    constant NHV_ASCII_WHITESPACE to " \t\n\r"
    // Bounds for Punycode arithmetic. A valid A-label can only represent a
    // code point in 0..0x10FFFF, so an accumulated delta above this bound can
    // never decode to a valid label. Gauging these keeps crafted, deeply
    // nested digit runs from overflowing the integer arithmetic.
    constant NHV_PUNY_MAX_INDEX to 1000000000
    constant NHV_PUNY_MAX_WEIGHT to 1000000000000000

    to nhv_is_ascii_whitespace(iw_character)
        if iw_character is "" then
            give back no
        end
        if text.index_of(NHV_ASCII_WHITESPACE, iw_character) is nothing then
            give back no
        end
        give back yes
    end

    to nhv_trim_ascii(ta_value)
        set ta_start to 0
        set ta_end to length(ta_value)
        while ta_start < ta_end
            if not nhv_is_ascii_whitespace(text.slice(ta_value, ta_start, 1)) then
                break
            end
            set ta_start to ta_start + 1
        end
        while ta_end > ta_start
            if not nhv_is_ascii_whitespace(text.slice(ta_value, ta_end - 1, 1)) then
                break
            end
            set ta_end to ta_end - 1
        end
        give back text.slice(ta_value, ta_start, ta_end - ta_start)
    end

    to nhv_char_code(cc_character)
        set cc_bytes to bytes_from_text(cc_character)
        set cc_length to length(cc_bytes)
        if cc_length is 1 then
            if cc_bytes[0] < 128 then
                give back cc_bytes[0]
            end
            give back -1
        end
        if cc_length is 2 then
            if cc_bytes[0] < 194 or cc_bytes[0] > 223 then
                give back -1
            end
            if cc_bytes[1] < 128 or cc_bytes[1] > 191 then
                give back -1
            end
            give back (cc_bytes[0] - 192) * 64 + (cc_bytes[1] - 128)
        end
        if cc_length is 3 then
            if cc_bytes[0] < 224 or cc_bytes[0] > 239 then
                give back -1
            end
            if cc_bytes[1] < 128 or cc_bytes[1] > 191 then
                give back -1
            end
            if cc_bytes[2] < 128 or cc_bytes[2] > 191 then
                give back -1
            end
            if cc_bytes[0] is 224 and cc_bytes[1] < 160 then
                give back -1
            end
            if cc_bytes[0] is 237 and cc_bytes[1] > 159 then
                give back -1
            end
            give back (cc_bytes[0] - 224) * 4096 + (cc_bytes[1] - 128) * 64 + (cc_bytes[2] - 128)
        end
        if cc_length is 4 then
            if cc_bytes[0] < 240 or cc_bytes[0] > 244 then
                give back -1
            end
            if cc_bytes[1] < 128 or cc_bytes[1] > 191 then
                give back -1
            end
            if cc_bytes[2] < 128 or cc_bytes[2] > 191 then
                give back -1
            end
            if cc_bytes[3] < 128 or cc_bytes[3] > 191 then
                give back -1
            end
            if cc_bytes[0] is 240 and cc_bytes[1] < 144 then
                give back -1
            end
            if cc_bytes[0] is 244 and cc_bytes[1] > 143 then
                give back -1
            end
            give back (cc_bytes[0] - 240) * 262144 + (cc_bytes[1] - 128) * 4096 + (cc_bytes[2] - 128) * 64 + (cc_bytes[3] - 128)
        end
        give back -1
    end

    to nhv_codepoints(cps_text)
        set cps_output to []
        set cps_index to 0
        while cps_index < length(cps_text)
            set cps_character to text.slice(cps_text, cps_index, 1)
            set cps_output to push(cps_output, nhv_char_code(cps_character))
            set cps_index to cps_index + 1
        end
        give back cps_output
    end

    to nhv_utf8_encode(ue_codepoints)
        set ue_bytes to []
        for each ue_code in ue_codepoints
            if ue_code < 0 or ue_code > 1114111 then
                give back nothing
            end
            if ue_code >= 55296 and ue_code <= 57343 then
                give back nothing
            end
            if ue_code < 128 then
                set ue_bytes to push(ue_bytes, ue_code)
            else
                if ue_code < 2048 then
                    set ue_bytes to push(ue_bytes, 192 + math.floor(ue_code / 64))
                    set ue_bytes to push(ue_bytes, 128 + ue_code % 64)
                else
                    if ue_code < 65536 then
                        set ue_bytes to push(ue_bytes, 224 + math.floor(ue_code / 4096))
                        set ue_bytes to push(ue_bytes, 128 + math.floor(ue_code / 64) % 64)
                        set ue_bytes to push(ue_bytes, 128 + ue_code % 64)
                    else
                        set ue_bytes to push(ue_bytes, 240 + math.floor(ue_code / 262144))
                        set ue_bytes to push(ue_bytes, 128 + math.floor(ue_code / 4096) % 64)
                        set ue_bytes to push(ue_bytes, 128 + math.floor(ue_code / 64) % 64)
                        set ue_bytes to push(ue_bytes, 128 + ue_code % 64)
                    end
                end
            end
        end
        give back bytes_text(ue_bytes)
    end

    to nhv_is_ascii_text(iat_text)
        set iat_index to 0
        while iat_index < length(iat_text)
            set iat_code to nhv_char_code(text.slice(iat_text, iat_index, 1))
            if iat_code < 0 or iat_code >= 128 then
                give back no
            end
            set iat_index to iat_index + 1
        end
        give back yes
    end

    to nhv_is_ascii_digit_code(adc_code)
        if adc_code >= 48 and adc_code <= 57 then
            give back yes
        end
        give back no
    end

    to nhv_is_extended_arabic_digit_code(ead_code)
        if ead_code >= 1776 and ead_code <= 1785 then
            give back yes
        end
        give back no
    end

    to nhv_is_arabic_digit_code(ard_code)
        if ard_code >= 1632 and ard_code <= 1641 then
            give back yes
        end
        give back no
    end

    to nhv_is_ascii_letter_code(alc_code)
        if alc_code >= 65 and alc_code <= 90 then
            give back yes
        end
        if alc_code >= 97 and alc_code <= 122 then
            give back yes
        end
        give back no
    end

    to nhv_is_ldh_code(ldh_code)
        if nhv_is_ascii_digit_code(ldh_code) then
            give back yes
        end
        if nhv_is_ascii_letter_code(ldh_code) then
            give back yes
        end
        if ldh_code is 45 then
            give back yes
        end
        give back no
    end

    to nhv_is_control_code(ctl_code)
        if ctl_code < 32 then
            give back yes
        end
        if ctl_code is 127 then
            give back yes
        end
        if ctl_code >= 128 and ctl_code <= 159 then
            give back yes
        end
        give back no
    end

    to nhv_is_space_code(sp_code)
        if sp_code is 32 then
            give back yes
        end
        if sp_code >= 9 and sp_code <= 13 then
            give back yes
        end
        if sp_code is 160 then
            give back yes
        end
        if sp_code is 5760 then
            give back yes
        end
        if sp_code >= 8192 and sp_code <= 8202 then
            give back yes
        end
        if sp_code is 8232 then
            give back yes
        end
        if sp_code is 8233 then
            give back yes
        end
        if sp_code is 8239 then
            give back yes
        end
        if sp_code is 8287 then
            give back yes
        end
        if sp_code is 12288 then
            give back yes
        end
        give back no
    end

    to nhv_is_noncharacter(nc_code)
        if nc_code >= 64976 and nc_code <= 65007 then
            give back yes
        end
        if nc_code >= 65534 and nc_code <= 65535 then
            give back yes
        end
        if nc_code >= 131070 and nc_code <= 131071 then
            give back yes
        end
        if nc_code >= 196606 and nc_code <= 196607 then
            give back yes
        end
        if nc_code >= 262142 and nc_code <= 262143 then
            give back yes
        end
        if nc_code >= 327678 and nc_code <= 327679 then
            give back yes
        end
        if nc_code >= 393214 and nc_code <= 393215 then
            give back yes
        end
        if nc_code >= 458750 and nc_code <= 458751 then
            give back yes
        end
        if nc_code >= 524286 and nc_code <= 524287 then
            give back yes
        end
        if nc_code >= 589822 and nc_code <= 589823 then
            give back yes
        end
        if nc_code >= 655358 and nc_code <= 655359 then
            give back yes
        end
        if nc_code >= 720894 and nc_code <= 720895 then
            give back yes
        end
        if nc_code >= 786430 and nc_code <= 786431 then
            give back yes
        end
        if nc_code >= 851966 and nc_code <= 851967 then
            give back yes
        end
        if nc_code >= 917502 and nc_code <= 917503 then
            give back yes
        end
        if nc_code >= 983038 and nc_code <= 983039 then
            give back yes
        end
        if nc_code >= 1048574 and nc_code <= 1048575 then
            give back yes
        end
        if nc_code >= 1114110 and nc_code <= 1114111 then
            give back yes
        end
        give back no
    end

    to nhv_is_forbidden_code(fbd_code)
        if fbd_code < 0 then
            give back yes
        end
        if nhv_is_control_code(fbd_code) then
            give back yes
        end
        if nhv_is_space_code(fbd_code) then
            give back yes
        end
        if fbd_code is 65294 then
            give back yes
        end
        if fbd_code is 65377 then
            give back yes
        end
        if fbd_code is 12290 then
            give back yes
        end
        if nhv_is_noncharacter(fbd_code) then
            give back yes
        end
        give back no
    end

    to nhv_all_ascii_codepoints(aac_codepoints)
        for each aac_code in aac_codepoints
            if aac_code < 0 or aac_code >= 128 then
                give back no
            end
        end
        give back yes
    end

    to nhv_matches_property(mp_character, mp_property)
        set mp_pattern to "\\p" + "{" + mp_property + "}"
        give back regex.is_match(mp_character, "^" + mp_pattern + "$")
    end

    to nhv_is_rtl_code(rtl_code)
        if rtl_code >= 1776 and rtl_code <= 1785 then
            give back no
        end
        if rtl_code >= 1424 and rtl_code <= 1535 then
            give back yes
        end
        if rtl_code >= 1536 and rtl_code <= 1791 then
            give back yes
        end
        if rtl_code >= 1792 and rtl_code <= 1871 then
            give back yes
        end
        if rtl_code >= 1872 and rtl_code <= 1919 then
            give back yes
        end
        if rtl_code >= 1920 and rtl_code <= 2047 then
            give back yes
        end
        if rtl_code >= 2048 and rtl_code <= 2159 then
            give back yes
        end
        if rtl_code >= 2160 and rtl_code <= 2303 then
            give back yes
        end
        if rtl_code >= 64285 and rtl_code <= 64335 then
            give back yes
        end
        if rtl_code >= 64336 and rtl_code <= 65023 then
            give back yes
        end
        if rtl_code >= 65136 and rtl_code <= 65279 then
            give back yes
        end
        if rtl_code >= 67584 and rtl_code <= 69631 then
            give back yes
        end
        if rtl_code >= 124928 and rtl_code <= 126975 then
            give back yes
        end
        give back no
    end

    to nhv_uts46_map_text(umt_text)
        set umt_lowered to text.lowercase(umt_text)
        set umt_codes to nhv_codepoints(umt_lowered)
        set umt_output to []
        for each umt_code in umt_codes
            if umt_code is 3635 then
                set umt_output to push(umt_output, 3661)
                set umt_output to push(umt_output, 3634)
            else
                if umt_code is 3763 then
                    set umt_output to push(umt_output, 3789)
                    set umt_output to push(umt_output, 3762)
                else
                    if umt_code >= 43888 and umt_code <= 43967 then
                        set umt_output to push(umt_output, umt_code - 38864)
                    else
                        if umt_code >= 5112 and umt_code <= 5117 then
                            set umt_output to push(umt_output, umt_code - 8)
                        else
                            set umt_output to push(umt_output, umt_code)
                        end
                    end
                end
            end
        end
        give back nhv_utf8_encode(umt_output)
    end

    to nhv_is_disallowed_code(dis_code)
        if dis_code is 170 or dis_code is 186 then
            give back yes
        end
        if dis_code >= 178 and dis_code <= 181 then
            give back yes
        end
        if dis_code is 185 then
            give back yes
        end
        if dis_code >= 188 and dis_code <= 190 then
            give back yes
        end
        if dis_code >= 306 and dis_code <= 307 then
            give back yes
        end
        if dis_code >= 319 and dis_code <= 320 then
            give back yes
        end
        if dis_code is 329 then
            give back yes
        end
        if dis_code is 383 then
            give back yes
        end
        if dis_code >= 452 and dis_code <= 460 then
            give back yes
        end
        if dis_code >= 497 and dis_code <= 499 then
            give back yes
        end
        if dis_code >= 688 and dis_code <= 767 then
            give back yes
        end
        if dis_code is 884 then
            give back yes
        end
        if dis_code is 890 then
            give back yes
        end
        if dis_code is 1013 then
            give back yes
        end
        if dis_code is 1600 then
            give back yes
        end
        if dis_code is 2042 then
            give back yes
        end
        if dis_code is 8126 then
            give back yes
        end
        if dis_code >= 12337 and dis_code <= 12341 then
            give back yes
        end
        if dis_code is 12347 then
            give back yes
        end
        if dis_code >= 4352 and dis_code <= 4607 then
            give back yes
        end
        if dis_code >= 43360 and dis_code <= 43391 then
            give back yes
        end
        if dis_code >= 55216 and dis_code <= 55295 then
            give back yes
        end
        if dis_code >= 7468 and dis_code <= 7530 then
            give back yes
        end
        if dis_code >= 8304 and dis_code <= 8399 then
            give back yes
        end
        if dis_code >= 8448 and dis_code <= 8527 then
            give back yes
        end
        if dis_code >= 8528 and dis_code <= 8591 then
            give back yes
        end
        if dis_code >= 9312 and dis_code <= 9471 then
            give back yes
        end
        if dis_code >= 12592 and dis_code <= 12687 then
            give back yes
        end
        if dis_code >= 12800 and dis_code <= 13311 then
            give back yes
        end
        if dis_code >= 64256 and dis_code <= 64335 then
            give back yes
        end
        if dis_code >= 64336 and dis_code <= 65023 then
            give back yes
        end
        if dis_code >= 65024 and dis_code <= 65279 then
            give back yes
        end
        if dis_code >= 63744 and dis_code <= 64255 then
            give back yes
        end
        if dis_code >= 65280 and dis_code <= 65519 then
            give back yes
        end
        if dis_code >= 119808 and dis_code <= 120831 then
            give back yes
        end
        if dis_code >= 126464 and dis_code <= 126719 then
            give back yes
        end
        if dis_code >= 127232 and dis_code <= 127743 then
            give back yes
        end
        if dis_code >= 130032 and dis_code <= 130041 then
            give back yes
        end
        if dis_code >= 194560 and dis_code <= 195103 then
            give back yes
        end
        give back no
    end

    to nhv_has_reserved_hyphens(rh_label)
        set rh_codes to nhv_codepoints(rh_label)
        if length(rh_codes) < 4 then
            give back no
        end
        if rh_codes[2] is 45 and rh_codes[3] is 45 then
            give back yes
        end
        give back no
    end

    to nhv_puny_digit_value(pdv_digit)
        if pdv_digit < 26 then
            give back 97 + pdv_digit
        end
        give back 48 + (pdv_digit - 26)
    end

    to nhv_puny_threshold(pt_k, pt_bias)
        if pt_k <= pt_bias then
            give back 1
        end
        if pt_k >= pt_bias + 26 then
            give back 26
        end
        give back pt_k - pt_bias
    end

    to nhv_puny_adapt(pa_delta, pa_numpoints, pa_firsttime)
        if pa_firsttime then
            set pa_delta to math.floor(pa_delta / 700)
        else
            set pa_delta to math.floor(pa_delta / 2)
        end
        set pa_delta to pa_delta + math.floor(pa_delta / pa_numpoints)
        set pa_k to 0
        while pa_delta > math.floor((36 - 1) * 26 / 2)
            set pa_delta to math.floor(pa_delta / (36 - 1))
            set pa_k to pa_k + 36
        end
        give back pa_k + math.floor((36 - 1 + 1) * pa_delta / (pa_delta + 38))
    end

    to nhv_puny_encode(pe_codepoints)
        // A mapped U-label that cannot fit in a 59-octet Punycode suffix can
        // never produce a valid 63-octet A-label. Public callers already
        // enforce this bound; the guard keeps internal callers from forcing
        // unbounded encoding work.
        if length(pe_codepoints) > NHV_MAX_PUNY_INPUT_CHARS then
            give back nothing
        end
        set pe_n to 128
        set pe_delta to 0
        set pe_bias to 72
        set pe_output to []
        set pe_basic to 0
        for each pe_code in pe_codepoints
            // Defense in depth: encode must never emit invalid UTF-8, even if an
            // internal caller ever passes an out-of-range scalar.
            if pe_code < 0 or pe_code > 1114111 then
                give back nothing
            end
            if pe_code >= 55296 and pe_code <= 57343 then
                give back nothing
            end
            if pe_code < 128 then
                set pe_output to push(pe_output, pe_code)
                set pe_basic to pe_basic + 1
            end
        end
        set pe_handled to pe_basic
        if length(pe_output) > NHV_MAX_PUNY_OUTPUT_CHARS then
            give back nothing
        end
        if pe_basic > 0 then
            set pe_output to push(pe_output, 45)
        end
        while pe_handled < length(pe_codepoints)
            set pe_m to -1
            for each pe_code in pe_codepoints
                if pe_code >= pe_n then
                    if pe_m < 0 then
                        set pe_m to pe_code
                    else
                        if pe_code < pe_m then
                            set pe_m to pe_code
                        end
                    end
                end
            end
            if pe_m < 0 then
                give back nothing
            end
            set pe_delta to pe_delta + (pe_m - pe_n) * (pe_handled + 1)
            set pe_n to pe_m
            for each pe_code in pe_codepoints
                if pe_code < pe_n then
                    set pe_delta to pe_delta + 1
                else
                    if pe_code is pe_n then
                        set pe_q to pe_delta
                        set pe_k to 36
                        set pe_more to yes
                        while pe_more
                            set pe_t to nhv_puny_threshold(pe_k, pe_bias)
                            if pe_q < pe_t then
                                set pe_more to no
                            else
                                set pe_output to push(pe_output, nhv_puny_digit_value(pe_t + (pe_q - pe_t) % (36 - pe_t)))
                                if length(pe_output) > NHV_MAX_PUNY_OUTPUT_CHARS then
                                    give back nothing
                                end
                                set pe_q to math.floor((pe_q - pe_t) / (36 - pe_t))
                                set pe_k to pe_k + 36
                            end
                        end
                        set pe_output to push(pe_output, nhv_puny_digit_value(pe_q))
                        if length(pe_output) > NHV_MAX_PUNY_OUTPUT_CHARS then
                            give back nothing
                        end
                        set pe_bias to nhv_puny_adapt(pe_delta, pe_handled + 1, pe_handled is pe_basic)
                        set pe_delta to 0
                        set pe_handled to pe_handled + 1
                    end
                end
            end
            set pe_delta to pe_delta + 1
            set pe_n to pe_n + 1
        end
        if length(pe_output) > NHV_MAX_PUNY_OUTPUT_CHARS then
            give back nothing
        end
        give back bytes_text(pe_output)
    end

    to nhv_puny_decode_digit(pdd_character)
        set pdd_lower to text.lowercase(pdd_character)
        set pdd_index to text.index_of("abcdefghijklmnopqrstuvwxyz", pdd_lower)
        if pdd_index is not nothing then
            give back pdd_index
        end
        set pdd_index to text.index_of("0123456789", pdd_lower)
        if pdd_index is not nothing then
            give back 26 + pdd_index
        end
        give back -1
    end

    to nhv_list_insert(li_list, li_position, li_value)
        set li_output to []
        set li_index to 0
        while li_index < length(li_list)
            if li_index is li_position then
                set li_output to push(li_output, li_value)
            end
            set li_output to push(li_output, li_list[li_index])
            set li_index to li_index + 1
        end
        if li_position >= length(li_list) then
            set li_output to push(li_output, li_value)
        end
        give back li_output
    end

    to nhv_puny_decode(pd_label)
        if not is_text(pd_label) then
            give back nothing
        end
        if length(pd_label) < 1 then
            give back nothing
        end
        if length(pd_label) > NHV_MAX_PUNY_INPUT_CHARS then
            give back nothing
        end
        set pd_input to nhv_codepoints(pd_label)
        set pd_basic to 0
        set pd_scan to 0
        while pd_scan < length(pd_input)
            if pd_input[pd_scan] is 45 then
                set pd_basic to pd_scan
            end
            set pd_scan to pd_scan + 1
        end
        set pd_output to []
        set pd_position to 0
        if pd_basic > 0 then
            while pd_position < pd_basic
                if pd_input[pd_position] >= 128 then
                    give back nothing
                end
                // The literal portion of a legal A-label can only contain LDH
                // octets. Reject punctuation, whitespace, and control bytes here
                // rather than carrying them into UTS46 mapping and label checks.
                if not nhv_is_ldh_code(pd_input[pd_position]) then
                    give back nothing
                end
                set pd_output to push(pd_output, pd_input[pd_position])
                set pd_position to pd_position + 1
            end
            set pd_position to pd_basic + 1
        end
        set pd_n to 128
        set pd_index to 0
        set pd_bias to 72
        while pd_position < length(pd_input)
            set pd_old_index to pd_index
            set pd_weight to 1
            set pd_k to 36
            set pd_more to yes
            while pd_more
                if pd_position >= length(pd_input) then
                    give back nothing
                end
                if pd_input[pd_position] >= 128 then
                    give back nothing
                end
                set pd_character to bytes_text([pd_input[pd_position]])
                set pd_digit to nhv_puny_decode_digit(pd_character)
                if pd_digit < 0 then
                    give back nothing
                end
                set pd_index to pd_index + pd_digit * pd_weight
                if pd_index < 0 or pd_index > NHV_PUNY_MAX_INDEX then
                    give back nothing
                end
                set pd_t to nhv_puny_threshold(pd_k, pd_bias)
                set pd_position to pd_position + 1
                if pd_digit < pd_t then
                    set pd_more to no
                else
                    set pd_weight to pd_weight * (36 - pd_t)
                    if pd_weight < 1 or pd_weight > NHV_PUNY_MAX_WEIGHT then
                        give back nothing
                    end
                    set pd_k to pd_k + 36
                end
            end
            set pd_out_length to length(pd_output) + 1
            set pd_bias to nhv_puny_adapt(pd_index - pd_old_index, pd_out_length, pd_old_index is 0)
            set pd_n to pd_n + math.floor(pd_index / pd_out_length)
            set pd_index to pd_index % pd_out_length
            if pd_n < 0 or pd_n > 1114111 then
                give back nothing
            end
            if pd_n >= 55296 and pd_n <= 57343 then
                give back nothing
            end
            set pd_output to nhv_list_insert(pd_output, pd_index, pd_n)
            set pd_index to pd_index + 1
        end
        give back nhv_utf8_encode(pd_output)
    end

    to nhv_ascii_label_valid(alv_label)
        set alv_length to length(alv_label)
        if alv_length < 1 or alv_length > NHV_MAX_LABEL_OCTETS then
            give back no
        end
        set alv_codes to nhv_codepoints(alv_label)
        if alv_codes[0] is 45 then
            give back no
        end
        if alv_codes[alv_length - 1] is 45 then
            give back no
        end
        for each alv_code in alv_codes
            if not nhv_is_ldh_code(alv_code) then
                give back no
            end
        end
        give back yes
    end

    to nhv_unicode_label_valid(ulv_label)
        if length(ulv_label) < 1 then
            give back no
        end
        set ulv_codes to nhv_codepoints(ulv_label)
        set ulv_count to length(ulv_codes)
        if ulv_codes[0] is 45 then
            give back no
        end
        if ulv_codes[ulv_count - 1] is 45 then
            give back no
        end
        set ulv_first to text.slice(ulv_label, 0, 1)
        if nhv_matches_property(ulv_first, "M") then
            give back no
        end
        set ulv_has_rtl to no
        set ulv_has_ltr to no
        set ulv_has_en to no
        set ulv_has_an to no
        set ulv_has_other_digit to no
        set ulv_index to 0
        while ulv_index < ulv_count
            set ulv_code to ulv_codes[ulv_index]
            set ulv_character to text.slice(ulv_label, ulv_index, 1)
            if ulv_code < 128 then
                if not nhv_is_ldh_code(ulv_code) then
                    give back no
                end
                if nhv_is_ascii_letter_code(ulv_code) then
                    set ulv_has_ltr to yes
                end
                if nhv_is_ascii_digit_code(ulv_code) then
                    set ulv_has_en to yes
                end
            else
                if nhv_is_forbidden_code(ulv_code) then
                    give back no
                end
                if nhv_is_disallowed_code(ulv_code) then
                    give back no
                end
                if nhv_matches_property(ulv_character, "M") then
                    if ulv_code is not 3661 and ulv_code is not 3789 then
                        give back no
                    end
                end
                if nhv_matches_property(ulv_character, "C") then
                    give back no
                end
                if nhv_matches_property(ulv_character, "S") then
                    give back no
                end
                if nhv_matches_property(ulv_character, "Z") then
                    give back no
                end
                if nhv_matches_property(ulv_character, "P") then
                    give back no
                end
                if nhv_matches_property(ulv_character, "Nl") then
                    give back no
                end
                if nhv_matches_property(ulv_character, "No") then
                    give back no
                end
                if nhv_matches_property(ulv_character, "Nd") then
                    if nhv_is_extended_arabic_digit_code(ulv_code) then
                        set ulv_has_en to yes
                    else
                        if nhv_is_arabic_digit_code(ulv_code) then
                            set ulv_has_an to yes
                        else
                            set ulv_has_other_digit to yes
                        end
                    end
                end
                if nhv_is_rtl_code(ulv_code) then
                    set ulv_has_rtl to yes
                else
                    if nhv_matches_property(ulv_character, "L") then
                        set ulv_has_ltr to yes
                    end
                end
            end
            set ulv_index to ulv_index + 1
        end
        if ulv_has_rtl and ulv_has_ltr then
            give back no
        end
        if ulv_has_rtl then
            if ulv_has_en and ulv_has_an then
                give back no
            end
            if ulv_has_other_digit then
                give back no
            end
            if not nhv_is_rtl_code(ulv_codes[0]) then
                give back no
            end
            set ulv_first_character to text.slice(ulv_label, 0, 1)
            if not nhv_matches_property(ulv_first_character, "L") then
                give back no
            end
            set ulv_last to ulv_codes[ulv_count - 1]
            if not nhv_is_rtl_code(ulv_last) then
                if not nhv_is_ascii_digit_code(ulv_last) then
                    set ulv_last_character to text.slice(ulv_label, ulv_count - 1, 1)
                    if not nhv_matches_property(ulv_last_character, "Nd") then
                        give back no
                    end
                end
            end
        end
        give back yes
    end

    to nhv_label_to_ascii(lta_label)
        if not is_text(lta_label) then
            give back nothing
        end
        if length(lta_label) < 1 then
            give back nothing
        end
        if length(lta_label) > NHV_MAX_LABEL_OCTETS then
            give back nothing
        end
        if nhv_is_ascii_text(lta_label) then
            set lta_lower to text.lowercase(lta_label)
            if length(lta_lower) > NHV_MAX_LABEL_OCTETS then
                give back nothing
            end
            if starts_with(lta_lower, "xn--") then
                set lta_suffix to text.slice(lta_lower, 4, length(lta_lower) - 4)
                if length(lta_suffix) < 1 then
                    give back nothing
                end
                set lta_decoded to nhv_puny_decode(lta_suffix)
                if lta_decoded is nothing then
                    give back nothing
                end
                if length(lta_decoded) < 1 then
                    give back nothing
                end
                set lta_mapped to nhv_uts46_map_text(lta_decoded)
                if lta_mapped is nothing then
                    give back nothing
                end
                // Mirror the U-label mapped-length bound on the A-label path.
                // A valid suffix is at most 59 octets, so a decoded label
                // longer than that cannot round-trip. This bounds Punycode
                // re-encoding work even before the canonicality comparison.
                if length(lta_mapped) > NHV_MAX_PUNY_INPUT_CHARS then
                    give back nothing
                end
                if nhv_all_ascii_codepoints(nhv_codepoints(lta_mapped)) then
                    give back nothing
                end
                if nhv_has_reserved_hyphens(lta_mapped) then
                    give back nothing
                end
                if starts_with(lta_mapped, "xn--") then
                    give back nothing
                end
                if not nhv_unicode_label_valid(lta_mapped) then
                    give back nothing
                end
                set lta_reencoded to nhv_puny_encode(nhv_codepoints(lta_mapped))
                if lta_reencoded is nothing then
                    give back nothing
                end
                if lta_reencoded is not lta_suffix then
                    give back nothing
                end
                give back lta_lower
            end
            if nhv_has_reserved_hyphens(lta_lower) then
                give back nothing
            end
            if not nhv_ascii_label_valid(lta_lower) then
                give back nothing
            end
            give back lta_lower
        end
        set lta_original_codes to nhv_codepoints(lta_label)
        for each lta_original_code in lta_original_codes
            if lta_original_code >= 128 then
                if nhv_is_forbidden_code(lta_original_code) then
                    give back nothing
                end
                if nhv_is_disallowed_code(lta_original_code) then
                    give back nothing
                end
            end
        end
        set lta_mapped to nhv_uts46_map_text(lta_label)
        if lta_mapped is nothing then
            give back nothing
        end
        set lta_mapped_codes to nhv_codepoints(lta_mapped)
        for each lta_mapped_code in lta_mapped_codes
            if lta_mapped_code >= 128 then
                if nhv_is_forbidden_code(lta_mapped_code) then
                    give back nothing
                end
                if nhv_is_disallowed_code(lta_mapped_code) then
                    give back nothing
                end
            end
        end
        if nhv_all_ascii_codepoints(lta_mapped_codes) then
            give back nothing
        end
        if length(lta_mapped) > NHV_MAX_PUNY_INPUT_CHARS then
            give back nothing
        end
        if starts_with(lta_mapped, "xn--") then
            give back nothing
        end
        if nhv_has_reserved_hyphens(lta_mapped) then
            give back nothing
        end
        if not nhv_unicode_label_valid(lta_mapped) then
            give back nothing
        end
        set lta_encoded to nhv_puny_encode(nhv_codepoints(lta_mapped))
        if lta_encoded is nothing then
            give back nothing
        end
        set lta_ascii to "xn--" + lta_encoded
        if length(lta_ascii) > NHV_MAX_LABEL_OCTETS then
            give back nothing
        end
        give back lta_ascii
    end

    to nhv_split_hostname(sh_name)
        if not is_text(sh_name) then
            give back {ok: no, body: "", trailing: no, labels: []}
        end
        if length(sh_name) > NHV_MAX_INPUT_TEXT then
            give back {ok: no, body: "", trailing: no, labels: []}
        end
        if length(sh_name) is 0 then
            give back {ok: no, body: "", trailing: no, labels: []}
        end
        if sh_name is "." then
            give back {ok: yes, body: "", trailing: yes, labels: []}
        end
        set sh_trailing to no
        set sh_body to sh_name
        if ends_with(sh_name, ".") then
            set sh_trailing to yes
            set sh_body to text.slice(sh_name, 0, length(sh_name) - 1)
        end
        if length(sh_body) is 0 then
            give back {ok: no, body: "", trailing: sh_trailing, labels: []}
        end
        if starts_with(sh_body, ".") then
            give back {ok: no, body: sh_body, trailing: sh_trailing, labels: []}
        end
        if ends_with(sh_body, ".") then
            give back {ok: no, body: sh_body, trailing: sh_trailing, labels: []}
        end
        // Every output label is at least as long as its mapped input, so a
        // body longer than the 253-octet name limit cannot become valid.
        // Reject it before splitting, bounding label-list work for dotted
        // stress inputs.
        if length(sh_body) > NHV_MAX_NAME_OCTETS then
            give back {ok: no, body: sh_body, trailing: sh_trailing, labels: []}
        end
        if contains(sh_body, "..") then
            give back {ok: no, body: sh_body, trailing: sh_trailing, labels: []}
        end
        give back {ok: yes, body: sh_body, trailing: sh_trailing, labels: split(sh_body, ".")}
    end

    to hostname_to_ascii(name)
        set hta_parts to nhv_split_hostname(name)
        if not hta_parts.ok then
            give back nothing
        end
        set hta_labels to []
        for each hta_label in hta_parts.labels
            set hta_ascii to nhv_label_to_ascii(hta_label)
            if hta_ascii is nothing then
                give back nothing
            end
            set hta_labels to push(hta_labels, hta_ascii)
        end
        set hta_body to join(hta_labels, ".")
        if length(hta_body) > NHV_MAX_NAME_OCTETS then
            give back nothing
        end
        if hta_parts.trailing then
            if length(hta_body) is 0 then
                give back "."
            end
            give back hta_body + "."
        end
        give back hta_body
    end

    to hostname_normalize(name)
        if not is_text(name) then
            give back nothing
        end
        if length(name) > NHV_MAX_INPUT_TEXT then
            give back nothing
        end
        set hn_trimmed to nhv_trim_ascii(name)
        set hn_ascii to hostname_to_ascii(hn_trimmed)
        if hn_ascii is nothing then
            give back nothing
        end
        if hn_ascii is "." then
            give back "."
        end
        if ends_with(hn_ascii, ".") then
            give back text.slice(hn_ascii, 0, length(hn_ascii) - 1)
        end
        give back hn_ascii
    end

    to hostname_split_labels(name)
        set hsl_parts to nhv_split_hostname(name)
        if not hsl_parts.ok then
            give back nothing
        end
        set hsl_labels to []
        for each hsl_label in hsl_parts.labels
            set hsl_ascii to nhv_label_to_ascii(hsl_label)
            if hsl_ascii is nothing then
                give back nothing
            end
            set hsl_labels to push(hsl_labels, hsl_ascii)
        end
        set hsl_body to join(hsl_labels, ".")
        if length(hsl_body) > NHV_MAX_NAME_OCTETS then
            give back nothing
        end
        give back hsl_labels
    end

    to hostname_is_valid(name)
        if not is_text(name) then
            give back no
        end
        if hostname_to_ascii(name) is nothing then
            give back no
        end
        give back yes
    end

    export hostname_normalize, hostname_is_valid, hostname_split_labels, hostname_to_ascii
end
