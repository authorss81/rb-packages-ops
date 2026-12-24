// net_idna_label - pure Redblue IDNA hostname label handling.
//
// Labels follow RFC 1034 and RFC 1123: 1..63 octets from the LDH set (letters,
// digits, hyphen), cannot begin or end with a hyphen, and may not use "--" in
// positions 3 and 4 unless they are canonical "xn--" A-labels. Unicode labels
// are UTS46-mapped and Punycode encoded as "xn--" A-labels using RFC 3492.
// A-label input is decoded, mapped, revalidated, and round-tripped so malformed
// or non-canonical encodings are rejected. Multi-label names are accepted by
// to_ascii and to_unicode as a convenience.
//
// Every local is prefixed so a nested helper cannot overwrite a caller's
// binding.

module net_idna_label
    constant IDN_MAX_LABEL_OCTETS to 63
    constant IDN_MAX_NAME_OCTETS to 253
    constant IDN_MAX_LABEL_INPUT_CHARS to 252
    constant IDN_MAX_NAME_INPUT_CHARS to 1016
    constant IDN_MAX_NAME_INPUT_CODEPOINTS to 254
    constant IDN_MAX_PUNY_SUFFIX_OCTETS to 59

    constant IDN_NFKC_UNSTABLE_RANGES to [
        [160, 160], [168, 168], [170, 170], [175, 175], [178, 181], [184, 186], [188, 190], [306, 307],
        [319, 320], [329, 329], [383, 383], [452, 460], [497, 499], [688, 696], [728, 733], [736, 740],
        [832, 833], [835, 836], [884, 884], [890, 890], [894, 894], [900, 901], [903, 903], [976, 982],
        [1008, 1010], [1012, 1013], [1017, 1017], [1415, 1415], [1653, 1656], [2392, 2399], [2524, 2525], [2527, 2527],
        [2611, 2611], [2614, 2614], [2649, 2651], [2654, 2654], [2908, 2909], [3635, 3635], [3763, 3763], [3804, 3805],
        [3852, 3852], [3907, 3907], [3917, 3917], [3922, 3922], [3927, 3927], [3932, 3932], [3945, 3945], [3955, 3955],
        [3957, 3961], [3969, 3969], [3987, 3987], [3997, 3997], [4002, 4002], [4007, 4007], [4012, 4012], [4025, 4025],
        [4348, 4348], [7296, 7304], [7468, 7470], [7472, 7482], [7484, 7501], [7503, 7530], [7544, 7544], [7579, 7615], [7834, 7835],
        [8049, 8049], [8051, 8051], [8053, 8053], [8055, 8055], [8057, 8057], [8059, 8059], [8061, 8061], [8064, 8111], [8123, 8123],
        [8125, 8129], [8137, 8137], [8139, 8139], [8141, 8143], [8147, 8147], [8155, 8155], [8157, 8159], [8163, 8163],
        [8171, 8171], [8173, 8175], [8185, 8185], [8187, 8187], [8189, 8190], [8192, 8202], [8209, 8209], [8215, 8215],
        [8228, 8230], [8239, 8239], [8243, 8244], [8246, 8247], [8252, 8252], [8254, 8254], [8263, 8265], [8279, 8279],
        [8287, 8287], [8304, 8305], [8308, 8334], [8336, 8348], [8360, 8360], [8448, 8451], [8453, 8455], [8457, 8467],
        [8469, 8470], [8473, 8477], [8480, 8482], [8484, 8484], [8486, 8486], [8488, 8488], [8490, 8493], [8495, 8497],
        [8499, 8505], [8507, 8512], [8517, 8521], [8528, 8575], [8585, 8585], [8748, 8749], [8751, 8752], [9001, 9002],
        [9312, 9450], [10764, 10764], [10868, 10870], [10972, 10972], [11388, 11389], [11631, 11631], [11935, 11935], [12019, 12019],
        [12032, 12245], [12288, 12288], [12342, 12342], [12344, 12346], [12443, 12444], [12447, 12447], [12543, 12543], [12593, 12686],
        [12690, 12703], [12800, 12830], [12832, 12871], [12880, 12926], [12928, 13311], [42652, 42653], [42864, 42864], [42994, 42996],
        [43000, 43001], [43868, 43871], [43881, 43881], [63744, 64013], [64016, 64016], [64018, 64018], [64021, 64030], [64032, 64032],
        [64034, 64034], [64037, 64038], [64042, 64109], [64112, 64217], [64256, 64262], [64275, 64279], [64285, 64285], [64287, 64310],
        [64312, 64316], [64318, 64318], [64320, 64321], [64323, 64324], [64326, 64433], [64467, 64829], [64848, 64911], [64914, 64967],
        [65008, 65020], [65040, 65049], [65072, 65092], [65095, 65106], [65108, 65126], [65128, 65131], [65136, 65138], [65140, 65140],
        [65142, 65276], [65281, 65470], [65474, 65479], [65482, 65487], [65490, 65495], [65498, 65500], [65504, 65510], [65512, 65518],
        [67457, 67461], [67463, 67504], [67506, 67514], [117974, 118009], [119134, 119140], [119227, 119232], [119808, 119892], [119894, 119964],
        [119966, 119967], [119970, 119970], [119973, 119974], [119977, 119980], [119982, 119993], [119995, 119995], [119997, 120003], [120005, 120069],
        [120071, 120074], [120077, 120084], [120086, 120092], [120094, 120121], [120123, 120126], [120128, 120132], [120134, 120134], [120138, 120144],
        [120146, 120485], [120488, 120779], [120782, 120831], [122928, 122989], [126464, 126467], [126469, 126495], [126497, 126498], [126500, 126500],
        [126503, 126503], [126505, 126514], [126516, 126519], [126521, 126521], [126523, 126523], [126530, 126530], [126535, 126535], [126537, 126537],
        [126539, 126539], [126541, 126543], [126545, 126546], [126548, 126548], [126551, 126551], [126553, 126553], [126555, 126555], [126557, 126557],
        [126559, 126559], [126561, 126562], [126564, 126564], [126567, 126570], [126572, 126578], [126580, 126583], [126585, 126588], [126590, 126590],
        [126592, 126601], [126603, 126619], [126625, 126627], [126629, 126633], [126635, 126651], [127232, 127242], [127248, 127278], [127280, 127311],
        [127338, 127340], [127376, 127376], [127488, 127490], [127504, 127547], [127552, 127560], [127568, 127569], [130032, 130041], [194560, 195101]
    ]

    to idn_char_code(cc_character)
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

    to idn_codepoints(cps_text)
        set cps_output to []
        set cps_index to 0
        while cps_index < length(cps_text)
            set cps_character to text.slice(cps_text, cps_index, 1)
            set cps_output to push(cps_output, idn_char_code(cps_character))
            set cps_index to cps_index + 1
        end
        give back cps_output
    end

    to idn_utf8_encode(ue_codepoints)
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

    to idn_is_ascii_text(iat_text)
        set iat_index to 0
        while iat_index < length(iat_text)
            set iat_code to idn_char_code(text.slice(iat_text, iat_index, 1))
            if iat_code < 0 or iat_code >= 128 then
                give back no
            end
            set iat_index to iat_index + 1
        end
        give back yes
    end

    to idn_is_ascii_digit_code(adc_code)
        if adc_code >= 48 and adc_code <= 57 then
            give back yes
        end
        give back no
    end

    to idn_is_extended_arabic_digit_code(ead_code)
        if ead_code >= 1776 and ead_code <= 1785 then
            give back yes
        end
        give back no
    end

    to idn_is_arabic_digit_code(ard_code)
        if ard_code >= 1632 and ard_code <= 1641 then
            give back yes
        end
        give back no
    end

    to idn_is_ascii_letter_code(alc_code)
        if alc_code >= 65 and alc_code <= 90 then
            give back yes
        end
        if alc_code >= 97 and alc_code <= 122 then
            give back yes
        end
        give back no
    end

    to idn_is_ldh_code(ldh_code)
        if idn_is_ascii_digit_code(ldh_code) then
            give back yes
        end
        if idn_is_ascii_letter_code(ldh_code) then
            give back yes
        end
        if ldh_code is 45 then
            give back yes
        end
        give back no
    end

    to idn_is_control_code(ctl_code)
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

    to idn_is_space_code(sp_code)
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

    to idn_is_forbidden_code(fbd_code)
        if idn_is_control_code(fbd_code) then
            give back yes
        end
        if idn_is_space_code(fbd_code) then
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
        if fbd_code > 1114111 then
            give back yes
        end
        if fbd_code >= 55296 and fbd_code <= 57343 then
            give back yes
        end
        if fbd_code >= 57344 and fbd_code <= 63743 then
            give back yes
        end
        if fbd_code >= 983040 and fbd_code <= 1048573 then
            give back yes
        end
        if fbd_code >= 1048576 and fbd_code <= 1114109 then
            give back yes
        end
        if fbd_code % 65536 is 65534 then
            give back yes
        end
        if fbd_code % 65536 is 65535 then
            give back yes
        end
        give back no
    end

    to idn_all_ascii_codepoints(aac_codepoints)
        for each aac_code in aac_codepoints
            if aac_code < 0 or aac_code >= 128 then
                give back no
            end
        end
        give back yes
    end

    to idn_matches_property(mp_character, mp_property)
        set mp_pattern to "\\p" + "{" + mp_property + "}"
        give back regex.is_match(mp_character, "^" + mp_pattern + "$")
    end

    to idn_is_rtl_code(rtl_code)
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

    to idn_cyrillic_extended_c_casefold(ce_code)
        if ce_code is 7296 then
            give back 1074
        end
        if ce_code is 7297 then
            give back 1076
        end
        if ce_code is 7298 then
            give back 1086
        end
        if ce_code is 7299 then
            give back 1089
        end
        if ce_code is 7300 then
            give back 1090
        end
        if ce_code is 7301 then
            give back 1090
        end
        if ce_code is 7302 then
            give back 1098
        end
        if ce_code is 7303 then
            give back 1123
        end
        if ce_code is 7304 then
            give back 42571
        end
        give back ce_code
    end

    to idn_is_greek_ypogegrammeni_code(gc_code)
        if gc_code >= 8064 and gc_code <= 8111 then
            give back yes
        end
        if gc_code is 8114 or gc_code is 8115 or gc_code is 8116 then
            give back yes
        end
        if gc_code is 8119 or gc_code is 8124 then
            give back yes
        end
        if gc_code is 8130 or gc_code is 8131 or gc_code is 8132 then
            give back yes
        end
        if gc_code is 8135 or gc_code is 8140 then
            give back yes
        end
        if gc_code is 8178 or gc_code is 8179 or gc_code is 8180 then
            give back yes
        end
        if gc_code is 8183 or gc_code is 8188 then
            give back yes
        end
        give back no
    end

    to idn_greek_ypogegrammeni_base(gy_code)
        if gy_code >= 8064 and gy_code <= 8071 then
            give back gy_code - 128
        end
        if gy_code >= 8072 and gy_code <= 8079 then
            give back gy_code - 136
        end
        if gy_code >= 8080 and gy_code <= 8087 then
            give back gy_code - 112
        end
        if gy_code >= 8088 and gy_code <= 8095 then
            give back gy_code - 120
        end
        if gy_code >= 8096 and gy_code <= 8103 then
            give back gy_code - 64
        end
        if gy_code >= 8104 and gy_code <= 8111 then
            give back gy_code - 72
        end
        if gy_code is 8114 then
            give back 8048
        end
        if gy_code is 8115 then
            give back 945
        end
        if gy_code is 8116 then
            give back 940
        end
        if gy_code is 8119 then
            give back 8118
        end
        if gy_code is 8124 then
            give back 945
        end
        if gy_code is 8130 then
            give back 8052
        end
        if gy_code is 8131 then
            give back 951
        end
        if gy_code is 8132 then
            give back 942
        end
        if gy_code is 8135 then
            give back 8134
        end
        if gy_code is 8140 then
            give back 951
        end
        if gy_code is 8178 then
            give back 8060
        end
        if gy_code is 8179 then
            give back 969
        end
        if gy_code is 8180 then
            give back 974
        end
        if gy_code is 8183 then
            give back 8182
        end
        if gy_code is 8188 then
            give back 969
        end
        give back gy_code
    end

    to idn_uts46_map_text(umt_text)
        set umt_prepared to text.replace(umt_text, "\u03A3", "\u03C3")
        set umt_lowered to text.lowercase(umt_prepared)
        set umt_codes to idn_codepoints(umt_lowered)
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
                            if umt_code >= 7296 and umt_code <= 7304 then
                                set umt_output to push(umt_output, idn_cyrillic_extended_c_casefold(umt_code))
                            else
                                if idn_is_greek_ypogegrammeni_code(umt_code) then
                                    set umt_output to push(umt_output, idn_greek_ypogegrammeni_base(umt_code))
                                    set umt_output to push(umt_output, 953)
                                else
                                    set umt_output to push(umt_output, umt_code)
                                end
                            end
                        end
                    end
                end
            end
        end
        give back idn_utf8_encode(umt_output)
    end

    to idn_is_disallowed_code(dis_code)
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

    to idn_is_nfkc_unstable_code(nfkc_code)
        for each nfkc_range in IDN_NFKC_UNSTABLE_RANGES
            if nfkc_code >= nfkc_range[0] and nfkc_code <= nfkc_range[1] then
                give back yes
            end
        end
        give back no
    end

    to idn_has_reserved_hyphens(rh_label)
        set rh_codes to idn_codepoints(rh_label)
        if length(rh_codes) < 4 then
            give back no
        end
        if rh_codes[2] is 45 and rh_codes[3] is 45 then
            give back yes
        end
        give back no
    end

    to idn_puny_digit_value(pdv_digit)
        if pdv_digit < 26 then
            give back 97 + pdv_digit
        end
        give back 48 + (pdv_digit - 26)
    end

    to idn_puny_threshold(pt_k, pt_bias)
        if pt_k <= pt_bias then
            give back 1
        end
        if pt_k >= pt_bias + 26 then
            give back 26
        end
        give back pt_k - pt_bias
    end

    to idn_puny_adapt(pa_delta, pa_numpoints, pa_firsttime)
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

    to idn_puny_encode(pe_codepoints)
        if length(pe_codepoints) < 1 then
            give back nothing
        end
        set pe_n to 128
        set pe_delta to 0
        set pe_bias to 72
        set pe_output to []
        set pe_basic to 0
        for each pe_code in pe_codepoints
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
        if length(pe_output) > IDN_MAX_PUNY_SUFFIX_OCTETS then
            give back nothing
        end
        set pe_handled to pe_basic
        if pe_basic > 0 then
            set pe_output to push(pe_output, 45)
        end
        if length(pe_output) > IDN_MAX_PUNY_SUFFIX_OCTETS then
            give back nothing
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
                            set pe_t to idn_puny_threshold(pe_k, pe_bias)
                            if pe_q < pe_t then
                                set pe_more to no
                            else
                                set pe_output to push(pe_output, idn_puny_digit_value(pe_t + (pe_q - pe_t) % (36 - pe_t)))
                                if length(pe_output) > IDN_MAX_PUNY_SUFFIX_OCTETS then
                                    give back nothing
                                end
                                set pe_q to math.floor((pe_q - pe_t) / (36 - pe_t))
                                set pe_k to pe_k + 36
                            end
                        end
                        set pe_output to push(pe_output, idn_puny_digit_value(pe_q))
                        if length(pe_output) > IDN_MAX_PUNY_SUFFIX_OCTETS then
                            give back nothing
                        end
                        set pe_bias to idn_puny_adapt(pe_delta, pe_handled + 1, pe_handled is pe_basic)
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

    to idn_puny_decode_digit(pdd_character)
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

    to idn_list_insert(li_list, li_position, li_value)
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

    to idn_puny_decode(pd_label)
        if length(pd_label) < 1 then
            give back nothing
        end
        if length(pd_label) > IDN_MAX_PUNY_SUFFIX_OCTETS then
            give back nothing
        end
        if not idn_is_ascii_text(pd_label) then
            give back nothing
        end
        set pd_input to idn_codepoints(pd_label)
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
                set pd_digit to idn_puny_decode_digit(pd_character)
                if pd_digit < 0 then
                    give back nothing
                end
                set pd_index to pd_index + pd_digit * pd_weight
                set pd_t to idn_puny_threshold(pd_k, pd_bias)
                set pd_position to pd_position + 1
                if pd_digit < pd_t then
                    set pd_more to no
                else
                    set pd_weight to pd_weight * (36 - pd_t)
                    set pd_k to pd_k + 36
                end
            end
            set pd_out_length to length(pd_output) + 1
            set pd_bias to idn_puny_adapt(pd_index - pd_old_index, pd_out_length, pd_old_index is 0)
            set pd_n to pd_n + math.floor(pd_index / pd_out_length)
            set pd_index to pd_index % pd_out_length
            if pd_n < 0 or pd_n > 1114111 then
                give back nothing
            end
            if pd_n >= 55296 and pd_n <= 57343 then
                give back nothing
            end
            set pd_output to idn_list_insert(pd_output, pd_index, pd_n)
            set pd_index to pd_index + 1
        end
        give back idn_utf8_encode(pd_output)
    end

    to idn_ascii_label_valid(alv_label)
        set alv_length to length(alv_label)
        if alv_length < 1 or alv_length > IDN_MAX_LABEL_OCTETS then
            give back no
        end
        set alv_codes to idn_codepoints(alv_label)
        if alv_codes[0] is 45 then
            give back no
        end
        if alv_codes[alv_length - 1] is 45 then
            give back no
        end
        for each alv_code in alv_codes
            if not idn_is_ldh_code(alv_code) then
                give back no
            end
        end
        give back yes
    end

    to idn_unicode_label_valid(ulv_label)
        if length(ulv_label) < 1 then
            give back no
        end
        set ulv_codes to idn_codepoints(ulv_label)
        set ulv_count to length(ulv_codes)
        if ulv_codes[0] is 45 then
            give back no
        end
        if ulv_codes[ulv_count - 1] is 45 then
            give back no
        end
        set ulv_first to text.slice(ulv_label, 0, 1)
        if idn_matches_property(ulv_first, "M") then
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
                if not idn_is_ldh_code(ulv_code) then
                    give back no
                end
                if idn_is_ascii_letter_code(ulv_code) then
                    set ulv_has_ltr to yes
                end
                if idn_is_ascii_digit_code(ulv_code) then
                    set ulv_has_en to yes
                end
            else
                if idn_is_forbidden_code(ulv_code) then
                    give back no
                end
                if idn_is_disallowed_code(ulv_code) then
                    give back no
                end
                if idn_is_nfkc_unstable_code(ulv_code) then
                    give back no
                end
                if idn_matches_property(ulv_character, "M") then
                    if ulv_code is not 3661 and ulv_code is not 3789 then
                        give back no
                    end
                end
                if idn_matches_property(ulv_character, "C") then
                    give back no
                end
                if idn_matches_property(ulv_character, "S") then
                    give back no
                end
                if idn_matches_property(ulv_character, "Z") then
                    give back no
                end
                if idn_matches_property(ulv_character, "P") then
                    give back no
                end
                if idn_matches_property(ulv_character, "Nl") then
                    give back no
                end
                if idn_matches_property(ulv_character, "No") then
                    give back no
                end
                if idn_matches_property(ulv_character, "Nd") then
                    if idn_is_extended_arabic_digit_code(ulv_code) then
                        set ulv_has_en to yes
                    else
                        if idn_is_arabic_digit_code(ulv_code) then
                            set ulv_has_an to yes
                        else
                            set ulv_has_other_digit to yes
                        end
                    end
                end
                if idn_is_rtl_code(ulv_code) then
                    set ulv_has_rtl to yes
                else
                    if idn_matches_property(ulv_character, "L") then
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
            if not idn_is_rtl_code(ulv_codes[0]) then
                give back no
            end
            set ulv_first_character to text.slice(ulv_label, 0, 1)
            if not idn_matches_property(ulv_first_character, "L") then
                give back no
            end
            set ulv_last to ulv_codes[ulv_count - 1]
            if not idn_is_rtl_code(ulv_last) then
                if not idn_is_ascii_digit_code(ulv_last) then
                    set ulv_last_character to text.slice(ulv_label, ulv_count - 1, 1)
                    if not idn_matches_property(ulv_last_character, "Nd") then
                        give back no
                    end
                end
            end
        end
        give back yes
    end

    to idn_label_input_size_ok(sz_label)
        if length(sz_label) > IDN_MAX_LABEL_INPUT_CHARS then
            give back no
        end
        if length(bytes_from_text(sz_label)) > IDN_MAX_LABEL_INPUT_CHARS then
            give back no
        end
        if length(idn_codepoints(sz_label)) > IDN_MAX_LABEL_OCTETS then
            give back no
        end
        give back yes
    end

    to idn_hostname_input_size_ok(sz_name)
        if length(sz_name) > IDN_MAX_NAME_INPUT_CHARS then
            give back no
        end
        if length(bytes_from_text(sz_name)) > IDN_MAX_NAME_INPUT_CHARS then
            give back no
        end
        if length(idn_codepoints(sz_name)) > IDN_MAX_NAME_INPUT_CODEPOINTS then
            give back no
        end
        give back yes
    end

    to idn_label_to_ascii(lta_label)
        if not is_text(lta_label) then
            give back nothing
        end
        if length(lta_label) < 1 then
            give back nothing
        end
        if not idn_label_input_size_ok(lta_label) then
            give back nothing
        end
        if idn_is_ascii_text(lta_label) then
            set lta_lower to text.lowercase(lta_label)
            if length(lta_lower) > IDN_MAX_LABEL_OCTETS then
                give back nothing
            end
            if starts_with(lta_lower, "xn--") then
                set lta_suffix to text.slice(lta_lower, 4, length(lta_lower) - 4)
                if length(lta_suffix) < 1 then
                    give back nothing
                end
                set lta_decoded to idn_puny_decode(lta_suffix)
                if lta_decoded is nothing then
                    give back nothing
                end
                if length(lta_decoded) < 1 then
                    give back nothing
                end
                set lta_mapped to idn_uts46_map_text(lta_decoded)
                if idn_all_ascii_codepoints(idn_codepoints(lta_mapped)) then
                    give back nothing
                end
                if idn_has_reserved_hyphens(lta_mapped) then
                    give back nothing
                end
                if starts_with(lta_mapped, "xn--") then
                    give back nothing
                end
                if not idn_unicode_label_valid(lta_mapped) then
                    give back nothing
                end
                set lta_reencoded to idn_puny_encode(idn_codepoints(lta_mapped))
                if lta_reencoded is nothing then
                    give back nothing
                end
                if lta_reencoded is not lta_suffix then
                    give back nothing
                end
                if not idn_ascii_label_valid(lta_lower) then
                    give back nothing
                end
                give back lta_lower
            end
            if idn_has_reserved_hyphens(lta_lower) then
                give back nothing
            end
            if not idn_ascii_label_valid(lta_lower) then
                give back nothing
            end
            give back lta_lower
        end
        set lta_original_codes to idn_codepoints(lta_label)
        for each lta_original_code in lta_original_codes
            if lta_original_code >= 128 then
                if idn_is_forbidden_code(lta_original_code) then
                    give back nothing
                end
                if idn_is_disallowed_code(lta_original_code) then
                    give back nothing
                end
            end
        end
        set lta_mapped to idn_uts46_map_text(lta_label)
        set lta_mapped_codes to idn_codepoints(lta_mapped)
        if idn_all_ascii_codepoints(lta_mapped_codes) then
            give back nothing
        end
        for each lta_mapped_code in lta_mapped_codes
            if lta_mapped_code >= 128 then
                if idn_is_forbidden_code(lta_mapped_code) then
                    give back nothing
                end
                if idn_is_disallowed_code(lta_mapped_code) then
                    give back nothing
                end
            end
        end
        if starts_with(lta_mapped, "xn--") then
            give back nothing
        end
        if idn_has_reserved_hyphens(lta_mapped) then
            give back nothing
        end
        if not idn_unicode_label_valid(lta_mapped) then
            give back nothing
        end
        set lta_encoded to idn_puny_encode(idn_codepoints(lta_mapped))
        if lta_encoded is nothing then
            give back nothing
        end
        set lta_ascii to "xn--" + lta_encoded
        if length(lta_ascii) > IDN_MAX_LABEL_OCTETS then
            give back nothing
        end
        if not idn_ascii_label_valid(lta_ascii) then
            give back nothing
        end
        give back lta_ascii
    end

    to idn_map_dot_equivalents(dse_text)
        set dse_mapped to text.replace(dse_text, "\u3002", ".")
        set dse_mapped to text.replace(dse_mapped, "\uFF0E", ".")
        set dse_mapped to text.replace(dse_mapped, "\uFF61", ".")
        give back dse_mapped
    end

    to idn_split_hostname(sh_name)
        if not is_text(sh_name) then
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
        if contains(sh_body, "..") then
            give back {ok: no, body: sh_body, trailing: sh_trailing, labels: []}
        end
        give back {ok: yes, body: sh_body, trailing: sh_trailing, labels: split(sh_body, ".")}
    end

    to validate_label(label)
        if not is_text(label) then
            give back no
        end
        if not idn_label_input_size_ok(label) then
            give back no
        end
        set vl_mapped to idn_map_dot_equivalents(label)
        if contains(vl_mapped, ".") then
            give back no
        end
        if idn_label_to_ascii(vl_mapped) is nothing then
            give back no
        end
        give back yes
    end

    to to_unicode_label(ul_label)
        if not is_text(ul_label) then
            give back nothing
        end
        if length(ul_label) < 1 then
            give back nothing
        end
        if not idn_label_input_size_ok(ul_label) then
            give back nothing
        end
        if contains(ul_label, ".") then
            give back nothing
        end
        if idn_is_ascii_text(ul_label) then
            set ul_lower to text.lowercase(ul_label)
            if length(ul_lower) > IDN_MAX_LABEL_OCTETS then
                give back nothing
            end
            if starts_with(ul_lower, "xn--") then
                set ul_suffix to text.slice(ul_lower, 4, length(ul_lower) - 4)
                if length(ul_suffix) < 1 then
                    give back nothing
                end
                set ul_decoded to idn_puny_decode(ul_suffix)
                if ul_decoded is nothing then
                    give back nothing
                end
                if length(ul_decoded) < 1 then
                    give back nothing
                end
                set ul_mapped to idn_uts46_map_text(ul_decoded)
                if idn_all_ascii_codepoints(idn_codepoints(ul_mapped)) then
                    give back nothing
                end
                if idn_has_reserved_hyphens(ul_mapped) then
                    give back nothing
                end
                if starts_with(ul_mapped, "xn--") then
                    give back nothing
                end
                if not idn_unicode_label_valid(ul_mapped) then
                    give back nothing
                end
                set ul_reencoded to idn_puny_encode(idn_codepoints(ul_mapped))
                if ul_reencoded is nothing then
                    give back nothing
                end
                if ul_reencoded is not ul_suffix then
                    give back nothing
                end
                if not idn_ascii_label_valid(ul_lower) then
                    give back nothing
                end
                give back ul_mapped
            end
            if idn_has_reserved_hyphens(ul_lower) then
                give back nothing
            end
            if not idn_ascii_label_valid(ul_lower) then
                give back nothing
            end
            give back ul_lower
        end
        set ul_original_codes to idn_codepoints(ul_label)
        for each ul_original_code in ul_original_codes
            if ul_original_code >= 128 then
                if idn_is_forbidden_code(ul_original_code) then
                    give back nothing
                end
                if idn_is_disallowed_code(ul_original_code) then
                    give back nothing
                end
            end
        end
        set ul_mapped to idn_uts46_map_text(ul_label)
        set ul_mapped_codes to idn_codepoints(ul_mapped)
        if idn_all_ascii_codepoints(ul_mapped_codes) then
            give back nothing
        end
        for each ul_mapped_code in ul_mapped_codes
            if ul_mapped_code >= 128 then
                if idn_is_forbidden_code(ul_mapped_code) then
                    give back nothing
                end
                if idn_is_disallowed_code(ul_mapped_code) then
                    give back nothing
                end
            end
        end
        if starts_with(ul_mapped, "xn--") then
            give back nothing
        end
        if idn_has_reserved_hyphens(ul_mapped) then
            give back nothing
        end
        if not idn_unicode_label_valid(ul_mapped) then
            give back nothing
        end
        set ul_encoded to idn_puny_encode(ul_mapped_codes)
        if ul_encoded is nothing then
            give back nothing
        end
        set ul_ascii to "xn--" + ul_encoded
        if length(ul_ascii) > IDN_MAX_LABEL_OCTETS then
            give back nothing
        end
        if not idn_ascii_label_valid(ul_ascii) then
            give back nothing
        end
        give back ul_mapped
    end

    to to_ascii(name)
        if not is_text(name) then
            give back nothing
        end
        if length(name) < 1 then
            give back nothing
        end
        if not idn_hostname_input_size_ok(name) then
            give back nothing
        end
        set ta_name to idn_map_dot_equivalents(name)
        if not contains(ta_name, ".") then
            give back idn_label_to_ascii(ta_name)
        end
        set ta_parts to idn_split_hostname(ta_name)
        if not ta_parts.ok then
            give back nothing
        end
        set ta_labels to []
        for each ta_label in ta_parts.labels
            set ta_ascii to idn_label_to_ascii(ta_label)
            if ta_ascii is nothing then
                give back nothing
            end
            set ta_labels to push(ta_labels, ta_ascii)
        end
        set ta_body to join(ta_labels, ".")
        if length(ta_body) > IDN_MAX_NAME_OCTETS then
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
        if not is_text(name) then
            give back nothing
        end
        if length(name) < 1 then
            give back nothing
        end
        if not idn_hostname_input_size_ok(name) then
            give back nothing
        end
        set tu_name to idn_map_dot_equivalents(name)
        if not contains(tu_name, ".") then
            give back to_unicode_label(tu_name)
        end
        set tu_parts to idn_split_hostname(tu_name)
        if not tu_parts.ok then
            give back nothing
        end
        set tu_labels to []
        for each tu_label in tu_parts.labels
            set tu_unicode to to_unicode_label(tu_label)
            if tu_unicode is nothing then
                give back nothing
            end
            set tu_labels to push(tu_labels, tu_unicode)
        end
        set tu_body to join(tu_labels, ".")
        if length(tu_body) > 0 then
            set tu_ascii_check to to_ascii(tu_body)
            if tu_ascii_check is nothing then
                give back nothing
            end
            if length(tu_ascii_check) > IDN_MAX_NAME_OCTETS then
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

    to normalize_label(label)
        if not is_text(label) then
            give back nothing
        end
        set nl_trimmed to text.trim(label)
        if length(nl_trimmed) < 1 then
            give back nothing
        end
        if not idn_label_input_size_ok(nl_trimmed) then
            give back nothing
        end
        set nl_mapped to idn_map_dot_equivalents(nl_trimmed)
        if contains(nl_mapped, ".") then
            give back nothing
        end
        give back to_ascii(nl_mapped)
    end

    export validate_label, to_ascii, to_unicode, normalize_label
end
