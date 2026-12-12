// net_dns_name - pure Redblue DNS name validation and IDNA Punycode conversion.
//
// The implementation follows RFC 3492 Punycode and the IDNA label rules used by
// Python's idna codec and the Rust idna crate. ASCII labels are restricted to
// the LDH set (letters, digits, hyphen), cannot begin or end with a hyphen, and
// are limited to 63 octets. Unicode labels are lowercased, checked for control
// and separator characters, and encoded as "xn--" A-labels.
//
// Every local is prefixed so a nested helper cannot overwrite a caller's
// binding.

module net_dns_name
    to ndn_char_code(cc_character)
        set cc_bytes to bytes_from_text(cc_character)
        if length(cc_bytes) is 1 then
            give back cc_bytes[0]
        end
        if length(cc_bytes) is 2 then
            give back (cc_bytes[0] - 192) * 64 + (cc_bytes[1] - 128)
        end
        if length(cc_bytes) is 3 then
            give back (cc_bytes[0] - 224) * 4096 + (cc_bytes[1] - 128) * 64 + (cc_bytes[2] - 128)
        end
        if length(cc_bytes) is 4 then
            give back (cc_bytes[0] - 240) * 262144 + (cc_bytes[1] - 128) * 4096 + (cc_bytes[2] - 128) * 64 + (cc_bytes[3] - 128)
        end
        give back -1
    end

    to ndn_codepoints(cps_text)
        set cps_output to []
        set cps_index to 0
        while cps_index < length(cps_text)
            set cps_character to text.slice(cps_text, cps_index, 1)
            set cps_output to push(cps_output, ndn_char_code(cps_character))
            set cps_index to cps_index + 1
        end
        give back cps_output
    end

    to ndn_utf8_encode(ue_codepoints)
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

    to ndn_is_ascii_text(iat_text)
        set iat_index to 0
        while iat_index < length(iat_text)
            if ndn_char_code(text.slice(iat_text, iat_index, 1)) >= 128 then
                give back no
            end
            set iat_index to iat_index + 1
        end
        give back yes
    end

    to ndn_is_ascii_digit_code(adc_code)
        if adc_code >= 48 and adc_code <= 57 then
            give back yes
        end
        give back no
    end

    to ndn_is_ascii_letter_code(alc_code)
        if alc_code >= 65 and alc_code <= 90 then
            give back yes
        end
        if alc_code >= 97 and alc_code <= 122 then
            give back yes
        end
        give back no
    end

    to ndn_is_ldh_code(ldh_code)
        if ndn_is_ascii_digit_code(ldh_code) then
            give back yes
        end
        if ndn_is_ascii_letter_code(ldh_code) then
            give back yes
        end
        if ldh_code is 45 then
            give back yes
        end
        give back no
    end

    to ndn_is_control_code(ctl_code)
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

    to ndn_is_space_code(sp_code)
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

    to ndn_is_forbidden_code(fbd_code)
        if ndn_is_control_code(fbd_code) then
            give back yes
        end
        if ndn_is_space_code(fbd_code) then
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
        if fbd_code >= 64976 and fbd_code <= 65007 then
            give back yes
        end
        if fbd_code >= 65534 and fbd_code <= 65535 then
            give back yes
        end
        give back no
    end

    to ndn_all_ascii_codepoints(aac_codepoints)
        for each aac_code in aac_codepoints
            if aac_code >= 128 then
                give back no
            end
        end
        give back yes
    end

    to ndn_puny_digit_value(pdv_digit)
        if pdv_digit < 26 then
            give back 97 + pdv_digit
        end
        give back 48 + (pdv_digit - 26)
    end

    to ndn_puny_threshold(pt_k, pt_bias)
        if pt_k <= pt_bias then
            give back 1
        end
        if pt_k >= pt_bias + 26 then
            give back 26
        end
        give back pt_k - pt_bias
    end

    to ndn_puny_adapt(pa_delta, pa_numpoints, pa_firsttime)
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

    to ndn_puny_encode(pe_codepoints)
        set pe_n to 128
        set pe_delta to 0
        set pe_bias to 72
        set pe_output to []
        set pe_basic to 0
        for each pe_code in pe_codepoints
            if pe_code < 128 then
                set pe_output to push(pe_output, pe_code)
                set pe_basic to pe_basic + 1
            end
        end
        set pe_handled to pe_basic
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
                            set pe_t to ndn_puny_threshold(pe_k, pe_bias)
                            if pe_q < pe_t then
                                set pe_more to no
                            else
                                set pe_output to push(pe_output, ndn_puny_digit_value(pe_t + (pe_q - pe_t) % (36 - pe_t)))
                                set pe_q to math.floor((pe_q - pe_t) / (36 - pe_t))
                                set pe_k to pe_k + 36
                            end
                        end
                        set pe_output to push(pe_output, ndn_puny_digit_value(pe_q))
                        set pe_bias to ndn_puny_adapt(pe_delta, pe_handled + 1, pe_handled is pe_basic)
                        set pe_delta to 0
                        set pe_handled to pe_handled + 1
                    end
                end
            end
            set pe_delta to pe_delta + 1
            set pe_n to pe_n + 1
        end
        give back bytes_text(pe_output)
    end

    to ndn_puny_decode_digit(pdd_character)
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

    to ndn_list_insert(li_list, li_position, li_value)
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

    to ndn_puny_decode(pd_label)
        set pd_input to ndn_codepoints(pd_label)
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
                set pd_character to bytes_text([pd_input[pd_position]])
                set pd_digit to ndn_puny_decode_digit(pd_character)
                if pd_digit < 0 then
                    give back nothing
                end
                set pd_index to pd_index + pd_digit * pd_weight
                set pd_t to ndn_puny_threshold(pd_k, pd_bias)
                set pd_position to pd_position + 1
                if pd_digit < pd_t then
                    set pd_more to no
                else
                    set pd_weight to pd_weight * (36 - pd_t)
                    set pd_k to pd_k + 36
                end
            end
            set pd_out_length to length(pd_output) + 1
            set pd_bias to ndn_puny_adapt(pd_index - pd_old_index, pd_out_length, pd_old_index is 0)
            set pd_n to pd_n + math.floor(pd_index / pd_out_length)
            set pd_index to pd_index % pd_out_length
            if pd_n < 0 or pd_n > 1114111 then
                give back nothing
            end
            if pd_n >= 55296 and pd_n <= 57343 then
                give back nothing
            end
            set pd_output to ndn_list_insert(pd_output, pd_index, pd_n)
            set pd_index to pd_index + 1
        end
        give back ndn_utf8_encode(pd_output)
    end

    to ndn_ascii_label_valid(alv_label)
        set alv_length to length(alv_label)
        if alv_length < 1 or alv_length > 63 then
            give back no
        end
        set alv_codes to ndn_codepoints(alv_label)
        if alv_codes[0] is 45 then
            give back no
        end
        if alv_codes[alv_length - 1] is 45 then
            give back no
        end
        for each alv_code in alv_codes
            if not ndn_is_ldh_code(alv_code) then
                give back no
            end
        end
        give back yes
    end

    to ndn_unicode_label_valid(ulv_label)
        if length(ulv_label) < 1 then
            give back no
        end
        set ulv_codes to ndn_codepoints(ulv_label)
        if ulv_codes[0] is 45 then
            give back no
        end
        if ulv_codes[length(ulv_codes) - 1] is 45 then
            give back no
        end
        for each ulv_code in ulv_codes
            if ulv_code < 128 then
                if not ndn_is_ldh_code(ulv_code) then
                    give back no
                end
            else
                if ndn_is_forbidden_code(ulv_code) then
                    give back no
                end
            end
        end
        give back yes
    end

    to ndn_label_to_ascii(lta_label)
        if not is_text(lta_label) then
            give back nothing
        end
        if length(lta_label) < 1 then
            give back nothing
        end
        if ndn_is_ascii_text(lta_label) then
            set lta_lower to text.lowercase(lta_label)
            if starts_with(lta_lower, "xn--") then
                set lta_suffix to text.slice(lta_lower, 4, length(lta_lower) - 4)
                set lta_decoded to ndn_puny_decode(lta_suffix)
                if lta_decoded is nothing then
                    give back nothing
                end
                if length(lta_decoded) < 1 then
                    give back nothing
                end
                if ndn_all_ascii_codepoints(ndn_codepoints(lta_decoded)) then
                    give back nothing
                end
                if not ndn_unicode_label_valid(lta_decoded) then
                    give back nothing
                end
                if length(lta_lower) > 63 then
                    give back nothing
                end
                give back lta_lower
            end
            if not ndn_ascii_label_valid(lta_lower) then
                give back nothing
            end
            give back lta_lower
        end
        set lta_mapped to text.lowercase(lta_label)
        if not ndn_unicode_label_valid(lta_mapped) then
            give back nothing
        end
        set lta_encoded to ndn_puny_encode(ndn_codepoints(lta_mapped))
        if lta_encoded is nothing then
            give back nothing
        end
        set lta_ascii to "xn--" + lta_encoded
        if length(lta_ascii) > 63 then
            give back nothing
        end
        give back lta_ascii
    end

    to ndn_split_name(sn_name)
        if not is_text(sn_name) then
            give back {ok: no, body: "", trailing: no, labels: []}
        end
        if length(sn_name) is 0 then
            give back {ok: no, body: "", trailing: no, labels: []}
        end
        if sn_name is "." then
            give back {ok: yes, body: "", trailing: yes, labels: []}
        end
        set sn_trailing to no
        set sn_body to sn_name
        if ends_with(sn_name, ".") then
            set sn_trailing to yes
            set sn_body to text.slice(sn_name, 0, length(sn_name) - 1)
        end
        if length(sn_body) is 0 then
            give back {ok: no, body: "", trailing: sn_trailing, labels: []}
        end
        if starts_with(sn_body, ".") then
            give back {ok: no, body: sn_body, trailing: sn_trailing, labels: []}
        end
        if ends_with(sn_body, ".") then
            give back {ok: no, body: sn_body, trailing: sn_trailing, labels: []}
        end
        if contains(sn_body, "..") then
            give back {ok: no, body: sn_body, trailing: sn_trailing, labels: []}
        end
        give back {ok: yes, body: sn_body, trailing: sn_trailing, labels: split(sn_body, ".")}
    end

    to validate_label(label)
        if not is_text(label) then
            give back no
        end
        if ndn_label_to_ascii(label) is nothing then
            give back no
        end
        give back yes
    end

    to to_ascii(name)
        set ta_parts to ndn_split_name(name)
        if not ta_parts.ok then
            give back nothing
        end
        set ta_labels to []
        for each ta_label in ta_parts.labels
            set ta_ascii to ndn_label_to_ascii(ta_label)
            if ta_ascii is nothing then
                give back nothing
            end
            set ta_labels to push(ta_labels, ta_ascii)
        end
        set ta_body to join(ta_labels, ".")
        if length(ta_body) > 253 then
            give back nothing
        end
        if ta_parts.trailing then
            if length(ta_body) is 0 then
                give back "."
            end
            give back ta_body + "."
        end
        give back ta_body
    end

    to to_unicode(name)
        set tu_parts to ndn_split_name(name)
        if not tu_parts.ok then
            give back nothing
        end
        set tu_labels to []
        for each tu_label in tu_parts.labels
            if ndn_is_ascii_text(tu_label) then
                set tu_lower to text.lowercase(tu_label)
                if starts_with(tu_lower, "xn--") then
                    set tu_suffix to text.slice(tu_lower, 4, length(tu_lower) - 4)
                    set tu_decoded to ndn_puny_decode(tu_suffix)
                    if tu_decoded is nothing then
                        give back nothing
                    end
                    if length(tu_decoded) < 1 then
                        give back nothing
                    end
                    if ndn_all_ascii_codepoints(ndn_codepoints(tu_decoded)) then
                        give back nothing
                    end
                    if not ndn_unicode_label_valid(tu_decoded) then
                        give back nothing
                    end
                    set tu_labels to push(tu_labels, tu_decoded)
                else
                    if not ndn_ascii_label_valid(tu_lower) then
                        give back nothing
                    end
                    set tu_labels to push(tu_labels, tu_lower)
                end
            else
                set tu_mapped to text.lowercase(tu_label)
                if not ndn_unicode_label_valid(tu_mapped) then
                    give back nothing
                end
                if ndn_label_to_ascii(tu_mapped) is nothing then
                    give back nothing
                end
                set tu_labels to push(tu_labels, tu_mapped)
            end
        end
        set tu_body to join(tu_labels, ".")
        if length(tu_body) > 0 then
            set tu_ascii_check to to_ascii(tu_body)
            if tu_ascii_check is nothing then
                give back nothing
            end
            if length(tu_ascii_check) > 253 then
                give back nothing
            end
        end
        if tu_parts.trailing then
            if length(tu_body) is 0 then
                give back "."
            end
            give back tu_body + "."
        end
        give back tu_body
    end

    to normalize_name(name)
        if not is_text(name) then
            give back nothing
        end
        set nn_trimmed to text.trim(name)
        set nn_ascii to to_ascii(nn_trimmed)
        if nn_ascii is nothing then
            give back nothing
        end
        if nn_ascii is "." then
            give back "."
        end
        if ends_with(nn_ascii, ".") then
            give back text.slice(nn_ascii, 0, length(nn_ascii) - 1)
        end
        give back nn_ascii
    end

    to is_valid_name(name)
        if not is_text(name) then
            give back no
        end
        if to_ascii(name) is nothing then
            give back no
        end
        give back yes
    end

    export validate_label, to_ascii, to_unicode, normalize_name, is_valid_name
end
