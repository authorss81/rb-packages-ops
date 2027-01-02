// sys_utf8_truncate - pure Redblue UTF-8 byte and display-width truncation.
//
// The package measures UTF-8 text by bytes, Unicode scalar values and terminal
// display columns. truncate_bytes never cuts a multibyte code point in half,
// and truncate_width never splits an emoji, flag, keycap, skin-tone or ZWJ
// grapheme cluster. All output paths remain valid UTF-8.
//
// Display widths follow the wcwidth convention: ASCII and most Latin text are
// one column, East Asian wide text and emoji are two columns, and combining
// marks, variation selectors, joiners and control characters are zero. The
// implementation is original pure Redblue informed by Unicode TR11 and the
// MIT/Apache-2.0 unicode-width, MIT wcwidth and MIT go-runewidth projects.
module sys_utf8_truncate
    constant SUT_MAX_CODE_POINT to 1114111

    // Zero-width scalar ranges from the Unicode wcwidth convention. The table
    // covers combining marks (Mn, Mc, Me), format controls, Hangul Jamo
    // medial/final consonants and other non-spacing scalars.
    constant SUT_ZERO_RANGES to [
        [0, 0], [768, 879], [1155, 1161], [1425, 1469], [1471, 1471], [1473, 1474], [1476, 1477], [1479, 1481],
        [1536, 1541], [1552, 1562], [1564, 1564], [1611, 1631], [1648, 1648], [1750, 1756], [1757, 1757], [1759, 1764],
        [1767, 1768], [1770, 1773], [1807, 1807],
        [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035], [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087],
        [2089, 2093], [2137, 2139], [2192, 2193], [2199, 2207], [2250, 2273], [2274, 2274], [2275, 2307], [2362, 2364],
        [2366, 2383], [2385, 2391],
        [2402, 2403], [2433, 2435], [2492, 2492], [2494, 2500], [2503, 2504], [2507, 2509], [2519, 2519], [2530, 2531],
        [2558, 2558], [2561, 2563], [2620, 2620], [2622, 2626], [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673],
        [2677, 2677], [2689, 2691], [2748, 2748], [2750, 2757], [2759, 2761], [2763, 2765], [2786, 2787], [2810, 2815],
        [2817, 2819], [2876, 2876], [2878, 2884], [2887, 2888], [2891, 2893], [2899, 2903], [2914, 2915], [2946, 2946],
        [3006, 3010], [3014, 3016], [3018, 3021], [3031, 3031], [3072, 3076], [3132, 3132], [3134, 3140], [3142, 3144],
        [3146, 3149], [3157, 3158], [3170, 3171], [3201, 3203], [3260, 3260], [3262, 3268], [3270, 3272], [3274, 3277],
        [3285, 3286], [3298, 3299], [3315, 3315], [3328, 3331], [3387, 3388], [3390, 3396], [3398, 3400], [3402, 3405],
        [3415, 3415], [3426, 3427], [3457, 3459], [3530, 3530], [3535, 3540], [3542, 3542], [3544, 3551], [3570, 3571],
        [3633, 3633], [3636, 3642], [3655, 3662], [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893],
        [3895, 3895], [3897, 3897], [3902, 3903], [3953, 3972], [3974, 3975], [3981, 3991], [3993, 4028], [4038, 4038],
        [4139, 4158], [4182, 4185], [4190, 4192], [4194, 4196], [4199, 4205], [4209, 4212], [4226, 4237], [4239, 4239],
        [4250, 4253], [4448, 4607], [4957, 4959], [5906, 5909], [5938, 5940], [5970, 5971], [6002, 6003], [6068, 6099],
        [6109, 6109], [6155, 6159], [6277, 6278], [6313, 6313], [6432, 6443], [6448, 6459], [6679, 6683], [6741, 6750],
        [6752, 6780], [6783, 6783], [6832, 6896], [6912, 6916], [6964, 6980], [7019, 7027], [7040, 7042], [7073, 7085],
        [7142, 7155], [7204, 7223], [7376, 7378], [7380, 7400], [7405, 7405], [7412, 7412], [7415, 7417], [7616, 7679],
        [8203, 8207], [8232, 8238], [8288, 8303], [8400, 8432], [11503, 11505], [11647, 11647], [11744, 11775], [12330, 12335],
        [12441, 12442], [12644, 12644], [42607, 42610], [42612, 42621], [42654, 42655], [42736, 42737], [43010, 43010], [43014, 43014],
        [43019, 43019], [43043, 43047], [43052, 43052], [43136, 43137], [43188, 43205], [43232, 43249], [43263, 43263], [43302, 43309],
        [43335, 43347], [43392, 43395], [43443, 43456], [43493, 43493], [43561, 43574], [43587, 43587], [43596, 43597], [43643, 43645],
        [43696, 43696], [43698, 43700], [43703, 43704], [43710, 43711], [43713, 43713], [43755, 43759], [43765, 43766], [44003, 44010],
        [44012, 44013], [55216, 55295], [64286, 64286], [65024, 65039], [65056, 65071], [65279, 65279], [65440, 65440], [65520, 65531],
        [66045, 66045], [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154], [68159, 68159],
        [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69323, 69327], [69360, 69375], [69446, 69456], [69506, 69509],
        [69632, 69634], [69688, 69702], [69744, 69744], [69747, 69748], [69759, 69762], [69808, 69818], [69821, 69821],
        [69826, 69826], [69837, 69837], [69888, 69890],
        [69927, 69940], [69957, 69958], [70003, 70003], [70016, 70018], [70067, 70080], [70089, 70092], [70094, 70095], [70188, 70199],
        [70206, 70206], [70209, 70209], [70367, 70378], [70400, 70403], [70459, 70460], [70462, 70468], [70471, 70472], [70475, 70477],
        [70487, 70487], [70498, 70499], [70502, 70508], [70512, 70516], [70584, 70592], [70594, 70594], [70597, 70597], [70599, 70602],
        [70604, 70608], [70610, 70610], [70625, 70626], [70709, 70726], [70750, 70750], [70832, 70851], [71087, 71093], [71096, 71104],
        [71132, 71133], [71216, 71232], [71339, 71351], [71453, 71467], [71724, 71738], [71984, 71989], [71991, 71992], [71995, 71998],
        [72000, 72000], [72002, 72003], [72145, 72151], [72154, 72160], [72164, 72164], [72193, 72202], [72243, 72249], [72251, 72254],
        [72263, 72263], [72273, 72283], [72330, 72345], [72544, 72551], [72751, 72758], [72760, 72767], [72850, 72871], [72873, 72886],
        [73009, 73014], [73018, 73018], [73020, 73021], [73023, 73029], [73031, 73031], [73098, 73102], [73104, 73105], [73107, 73111],
        [73200, 73200], [73459, 73462], [73472, 73473], [73475, 73475], [73524, 73530], [73534, 73538], [73562, 73562], [78896, 78912],
        [78919, 78933], [90398, 90415], [92912, 92916], [92976, 92982], [94031, 94031], [94033, 94087], [94095, 94098], [94180, 94180],
        [94192, 94193], [113821, 113822], [113824, 113827], [118528, 118573], [118576, 118598], [119079, 119080], [119141, 119145], [119149, 119170],
        [119173, 119179], [119210, 119213], [119362, 119364], [119376, 119378], [119387, 119388], [119391, 119391], [119424, 119425], [121344, 121398],
        [121403, 121452], [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886], [122888, 122904], [122907, 122913],
        [122915, 122916], [122918, 122922], [123023, 123023], [123184, 123190], [123566, 123566], [123628, 123631], [124140, 124143], [124398, 124399],
        [124643, 124643], [124646, 124646], [124654, 124655], [124661, 124661], [125136, 125142], [125252, 125258], [917504, 921599],
    ]

    to _sut_in_zero_ranges(code)
        set sut_zr_low to 0
        set sut_zr_high to length(SUT_ZERO_RANGES) - 1
        while sut_zr_low <= sut_zr_high
            set sut_zr_mid to math.floor((sut_zr_low + sut_zr_high) / 2)
            set sut_zr_pair to SUT_ZERO_RANGES[sut_zr_mid]
            if code < sut_zr_pair[0] then
                set sut_zr_high to sut_zr_mid - 1
            else if code > sut_zr_pair[1] then
                set sut_zr_low to sut_zr_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to _sut_fail(reason)
        assert(no, "sys_utf8_truncate: " + reason)
        give back nothing
    end

    to _sut_text(value, label)
        if not is_text(value) then
            _sut_fail(label + " must be text")
        end
        give back value
    end

    to _sut_whole(value, label, minimum)
        if not is_number(value) then
            _sut_fail(label + " must be a whole number")
        end
        if value is not math.floor(value) then
            _sut_fail(label + " must be a whole number")
        end
        if value < minimum then
            _sut_fail(label + " must be at least " + to_text(minimum))
        end
        give back value
    end

    to _sut_limit(value, label)
        give back _sut_whole(value, label, 0)
    end

    to _sut_code_value(value)
        set sut_cv_code to _sut_whole(value, "code point", 0)
        if sut_cv_code > SUT_MAX_CODE_POINT then
            _sut_fail("code point must not exceed " + to_text(SUT_MAX_CODE_POINT))
        end
        if sut_cv_code >= 55296 and sut_cv_code <= 57343 then
            _sut_fail("code point must not be a UTF-16 surrogate")
        end
        give back sut_cv_code
    end

    to _sut_unicode_width(code)
        if code < 0 then
            give back 1
        end
        if code < 32 or code >= 127 and code < 160 then
            give back 0
        end
        if code < 127 then
            give back 1
        end
        if code is 173 or code is 847 or code is 6158 then
            give back 0
        end
        if code >= 8203 and code <= 8207 then
            give back 0
        end
        if code >= 8234 and code <= 8238 then
            give back 0
        end
        if code >= 8288 and code <= 8297 then
            give back 0
        end
        if code is 65279 then
            give back 0
        end
        if code is 917505 then
            give back 0
        end
        if code >= 917536 and code <= 917631 then
            give back 0
        end
        if code >= 127995 and code <= 127999 then
            give back 0
        end
        if code >= 768 and code <= 879 then
            give back 0
        end
        if code >= 6832 and code <= 6911 then
            give back 0
        end
        if code >= 7616 and code <= 7679 then
            give back 0
        end
        if code >= 8400 and code <= 8447 then
            give back 0
        end
        if code >= 65024 and code <= 65039 then
            give back 0
        end
        if code >= 65056 and code <= 65071 then
            give back 0
        end
        if code >= 917760 and code <= 917999 then
            give back 0
        end
        if code >= 12330 and code <= 12333 then
            give back 0
        end
        if code >= 12441 and code <= 12442 then
            give back 0
        end
        if _sut_in_zero_ranges(code) then
            give back 0
        end
        if code >= 4352 and code <= 4447 then
            give back 2
        end
        if code >= 8986 and code <= 8987 then
            give back 2
        end
        if code >= 9001 and code <= 9002 then
            give back 2
        end
        if code >= 9193 and code <= 9196 then
            give back 2
        end
        if code is 9200 then
            give back 2
        end
        if code is 9203 then
            give back 2
        end
        if code >= 9725 and code <= 9726 then
            give back 2
        end
        if code >= 9748 and code <= 9749 then
            give back 2
        end
        if code >= 9776 and code <= 9783 then
            give back 2
        end
        if code >= 9800 and code <= 9811 then
            give back 2
        end
        if code is 9855 then
            give back 2
        end
        if code >= 9866 and code <= 9871 then
            give back 2
        end
        if code is 9875 then
            give back 2
        end
        if code is 9889 then
            give back 2
        end
        if code >= 9898 and code <= 9899 then
            give back 2
        end
        if code >= 9917 and code <= 9918 then
            give back 2
        end
        if code >= 9924 and code <= 9925 then
            give back 2
        end
        if code is 9934 then
            give back 2
        end
        if code is 9940 then
            give back 2
        end
        if code is 9962 then
            give back 2
        end
        if code >= 9970 and code <= 9971 then
            give back 2
        end
        if code is 9973 then
            give back 2
        end
        if code is 9978 then
            give back 2
        end
        if code is 9981 then
            give back 2
        end
        if code is 9989 then
            give back 2
        end
        if code >= 9994 and code <= 9995 then
            give back 2
        end
        if code is 10024 then
            give back 2
        end
        if code is 10060 then
            give back 2
        end
        if code is 10062 then
            give back 2
        end
        if code >= 10067 and code <= 10069 then
            give back 2
        end
        if code is 10071 then
            give back 2
        end
        if code >= 10133 and code <= 10135 then
            give back 2
        end
        if code is 10160 then
            give back 2
        end
        if code is 10175 then
            give back 2
        end
        if code >= 11035 and code <= 11036 then
            give back 2
        end
        if code is 11088 then
            give back 2
        end
        if code is 11093 then
            give back 2
        end
        if code >= 11904 and code <= 11929 then
            give back 2
        end
        if code >= 11931 and code <= 12019 then
            give back 2
        end
        if code >= 12032 and code <= 12245 then
            give back 2
        end
        if code >= 12272 and code <= 12350 then
            give back 2
        end
        if code >= 12353 and code <= 12438 then
            give back 2
        end
        if code >= 12441 and code <= 12543 then
            give back 2
        end
        if code >= 12549 and code <= 12591 then
            give back 2
        end
        if code >= 12593 and code <= 12686 then
            give back 2
        end
        if code >= 12688 and code <= 12773 then
            give back 2
        end
        if code >= 12783 and code <= 12830 then
            give back 2
        end
        if code >= 12832 and code <= 12871 then
            give back 2
        end
        if code >= 12880 and code <= 42124 then
            give back 2
        end
        if code >= 42128 and code <= 42182 then
            give back 2
        end
        if code >= 43360 and code <= 43388 then
            give back 2
        end
        if code >= 44032 and code <= 55203 then
            give back 2
        end
        if code >= 63744 and code <= 64255 then
            give back 2
        end
        if code >= 65040 and code <= 65049 then
            give back 2
        end
        if code >= 65072 and code <= 65106 then
            give back 2
        end
        if code >= 65108 and code <= 65126 then
            give back 2
        end
        if code >= 65128 and code <= 65131 then
            give back 2
        end
        if code >= 65281 and code <= 65376 then
            give back 2
        end
        if code >= 65504 and code <= 65510 then
            give back 2
        end
        if code >= 94176 and code <= 94180 then
            give back 2
        end
        if code >= 94192 and code <= 94193 then
            give back 2
        end
        if code >= 94208 and code <= 100343 then
            give back 2
        end
        if code >= 100352 and code <= 101589 then
            give back 2
        end
        if code >= 101631 and code <= 101640 then
            give back 2
        end
        if code >= 110576 and code <= 110579 then
            give back 2
        end
        if code >= 110581 and code <= 110587 then
            give back 2
        end
        if code >= 110589 and code <= 110590 then
            give back 2
        end
        if code >= 110592 and code <= 110882 then
            give back 2
        end
        if code is 110898 then
            give back 2
        end
        if code >= 110928 and code <= 110930 then
            give back 2
        end
        if code is 110933 then
            give back 2
        end
        if code >= 110948 and code <= 110951 then
            give back 2
        end
        if code >= 110960 and code <= 111355 then
            give back 2
        end
        if code >= 119552 and code <= 119638 then
            give back 2
        end
        if code >= 119648 and code <= 119670 then
            give back 2
        end
        if code is 126980 then
            give back 2
        end
        if code is 127183 then
            give back 2
        end
        if code is 127374 then
            give back 2
        end
        if code >= 127377 and code <= 127386 then
            give back 2
        end
        if code >= 127488 and code <= 127490 then
            give back 2
        end
        if code >= 127504 and code <= 127547 then
            give back 2
        end
        if code >= 127552 and code <= 127560 then
            give back 2
        end
        if code >= 127568 and code <= 127569 then
            give back 2
        end
        if code >= 127584 and code <= 127589 then
            give back 2
        end
        if code >= 127744 and code <= 127776 then
            give back 2
        end
        if code >= 127789 and code <= 127797 then
            give back 2
        end
        if code >= 127799 and code <= 127868 then
            give back 2
        end
        if code >= 127870 and code <= 127891 then
            give back 2
        end
        if code >= 127904 and code <= 127946 then
            give back 2
        end
        if code >= 127951 and code <= 127955 then
            give back 2
        end
        if code >= 127968 and code <= 127984 then
            give back 2
        end
        if code is 127988 then
            give back 2
        end
        if code >= 127992 and code <= 128062 then
            give back 2
        end
        if code is 128064 then
            give back 2
        end
        if code >= 128066 and code <= 128252 then
            give back 2
        end
        if code >= 128255 and code <= 128317 then
            give back 2
        end
        if code >= 128331 and code <= 128334 then
            give back 2
        end
        if code >= 128336 and code <= 128359 then
            give back 2
        end
        if code is 128378 then
            give back 2
        end
        if code >= 128405 and code <= 128406 then
            give back 2
        end
        if code is 128420 then
            give back 2
        end
        if code >= 128507 and code <= 128591 then
            give back 2
        end
        if code >= 128640 and code <= 128709 then
            give back 2
        end
        if code is 128716 then
            give back 2
        end
        if code >= 128720 and code <= 128722 then
            give back 2
        end
        if code >= 128725 and code <= 128727 then
            give back 2
        end
        if code >= 128732 and code <= 128735 then
            give back 2
        end
        if code >= 128747 and code <= 128748 then
            give back 2
        end
        if code >= 128756 and code <= 128764 then
            give back 2
        end
        if code >= 128992 and code <= 129003 then
            give back 2
        end
        if code is 129008 then
            give back 2
        end
        if code >= 129292 and code <= 129338 then
            give back 2
        end
        if code >= 129340 and code <= 129349 then
            give back 2
        end
        if code >= 129351 and code <= 129535 then
            give back 2
        end
        if code >= 129648 and code <= 129660 then
            give back 2
        end
        if code >= 129664 and code <= 129673 then
            give back 2
        end
        if code >= 129679 and code <= 129734 then
            give back 2
        end
        if code >= 129742 and code <= 129756 then
            give back 2
        end
        if code >= 129759 and code <= 129769 then
            give back 2
        end
        if code >= 129776 and code <= 129784 then
            give back 2
        end
        if code >= 131072 and code <= 196605 then
            give back 2
        end
        if code >= 196608 and code <= 262141 then
            give back 2
        end
        if code >= 127344 and code <= 127359 then
            give back 2
        end
        give back 1
    end

    to _sut_char_width_code(code)
        give back _sut_unicode_width(code)
    end

    to _sut_is_emoji_base(code)
        if code >= 126976 and code <= 129791 then
            give back yes
        end
        if code >= 9728 and code <= 10175 then
            give back yes
        end
        if code >= 8960 and code <= 9215 then
            give back yes
        end
        if code >= 11008 and code <= 11263 then
            give back yes
        end
        if code is 169 or code is 174 or code is 8252 or code is 8265 or code is 8482 or code is 8505 then
            give back yes
        end
        if code >= 8592 and code <= 8687 then
            give back yes
        end
        if code is 8986 or code is 8987 or code is 9193 or code is 9194 or code is 9195 or code is 9196 then
            give back yes
        end
        if code is 9203 or code is 9208 or code is 9209 or code is 9410 then
            give back yes
        end
        if code is 9642 or code is 9643 or code is 9654 or code is 9664 then
            give back yes
        end
        if code >= 9723 and code <= 9726 then
            give back yes
        end
        if code >= 10548 and code <= 10549 then
            give back yes
        end
        if code is 11013 or code is 11014 or code is 11015 or code is 11035 or code is 11036 or code is 11088 or code is 11093 then
            give back yes
        end
        if code is 12336 or code is 12349 or code is 12951 or code is 12953 then
            give back yes
        end
        give back no
    end

    to _sut_read_code(data, index)
        set sut_rc_first to data[index]
        if sut_rc_first < 128 then
            give back {code: sut_rc_first, next: index + 1}
        end
        if sut_rc_first < 224 then
            give back {code: (sut_rc_first - 192) * 64 + (data[index + 1] - 128), next: index + 2}
        end
        if sut_rc_first < 240 then
            give back {code: (sut_rc_first - 224) * 4096 + (data[index + 1] - 128) * 64 + (data[index + 2] - 128), next: index + 3}
        end
        give back {code: (sut_rc_first - 240) * 262144 + (data[index + 1] - 128) * 4096 + (data[index + 2] - 128) * 64 + (data[index + 3] - 128), next: index + 4}
    end

    to _sut_is_keycap_base(code)
        if code is 35 or code is 42 then
            give back yes
        end
        if code >= 48 and code <= 57 then
            give back yes
        end
        give back no
    end

    to _sut_is_cluster_extend(code)
        if code is 8205 then
            give back no
        end
        if code >= 65038 and code <= 65039 then
            give back yes
        end
        if code is 8419 then
            give back yes
        end
        if code >= 127995 and code <= 127999 then
            give back yes
        end
        if code >= 917536 and code <= 917631 then
            give back yes
        end
        if code >= 768 and _sut_in_zero_ranges(code) then
            give back yes
        end
        give back no
    end

    to _sut_cluster_end(data, index)
        if data[index] < 128 then
            if index + 1 >= length(data) then
                give back index + 1
            end
            if data[index + 1] < 128 then
                give back index + 1
            end
        end
        set sut_ce_first to _sut_read_code(data, index)
        set sut_ce_end to sut_ce_first.next
        set sut_ce_base to sut_ce_first.code
        if sut_ce_first.code >= 127462 and sut_ce_first.code <= 127487 then
            if sut_ce_end < length(data) then
                set sut_ce_next to _sut_read_code(data, sut_ce_end)
                if sut_ce_next.code >= 127462 and sut_ce_next.code <= 127487 then
                    set sut_ce_end to sut_ce_next.next
                    set sut_ce_base to sut_ce_next.code
                end
            end
        end
        set sut_ce_more to yes
        while sut_ce_more
            set sut_ce_more to no
            if sut_ce_end < length(data) then
                set sut_ce_code to _sut_read_code(data, sut_ce_end)
                if sut_ce_code.code is 8205 then
                    if sut_ce_code.next < length(data) then
                        set sut_ce_after to _sut_read_code(data, sut_ce_code.next)
                        if _sut_is_emoji_base(sut_ce_base) and _sut_is_emoji_base(sut_ce_after.code) then
                            set sut_ce_end to sut_ce_after.next
                            set sut_ce_base to sut_ce_after.code
                            set sut_ce_more to yes
                        end
                    end
                else if _sut_is_cluster_extend(sut_ce_code.code) then
                    set sut_ce_end to sut_ce_code.next
                    set sut_ce_more to yes
                end
            end
        end
        give back sut_ce_end
    end

    to _sut_cluster_width(data, start, finish)
        if finish is start + 1 and data[start] < 128 then
            if data[start] >= 32 and data[start] is not 127 then
                give back 1
            end
            give back 0
        end
        set sut_cw_total to 0
        set sut_cw_index to start
        set sut_cw_prev_code to 0
        set sut_cw_join_next to no
        while sut_cw_index < finish
            set sut_cw_read to _sut_read_code(data, sut_cw_index)
            set sut_cw_code to sut_cw_read.code
            if sut_cw_code is 8205 then
                set sut_cw_join_next to yes
                set sut_cw_index to sut_cw_read.next
            else if sut_cw_code is 65039 or sut_cw_code is 8419 or sut_cw_code >= 127995 and sut_cw_code <= 127999 then
                if sut_cw_code is 8419 then
                    if _sut_is_keycap_base(sut_cw_prev_code) and sut_cw_total > 0 and sut_cw_total < 2 then
                        set sut_cw_total to 2
                    end
                else if _sut_is_emoji_base(sut_cw_prev_code) then
                    if sut_cw_total > 0 and sut_cw_total < 2 then
                        set sut_cw_total to 2
                    end
                end
                set sut_cw_join_next to no
                set sut_cw_index to sut_cw_read.next
            else
                set sut_cw_width to _sut_char_width_code(sut_cw_code)
                if sut_cw_width is 0 then
                    set sut_cw_index to sut_cw_read.next
                else if sut_cw_join_next and _sut_is_emoji_base(sut_cw_prev_code) and _sut_is_emoji_base(sut_cw_code) then
                    if sut_cw_total < 2 then
                        set sut_cw_total to 2
                    end
                    set sut_cw_prev_code to sut_cw_code
                    set sut_cw_join_next to no
                    set sut_cw_index to sut_cw_read.next
                else
                    set sut_cw_total to sut_cw_total + sut_cw_width
                    set sut_cw_prev_code to sut_cw_code
                    set sut_cw_join_next to no
                    set sut_cw_index to sut_cw_read.next
                end
            end
        end
        give back sut_cw_total
    end

    to _sut_display_width(data)
        set sut_dw_total to 0
        set sut_dw_index to 0
        set sut_dw_count to length(data)
        while sut_dw_index < sut_dw_count
            set sut_dw_ascii to no
            if data[sut_dw_index] < 128 then
                if sut_dw_index + 1 >= sut_dw_count then
                    set sut_dw_ascii to yes
                else if data[sut_dw_index + 1] < 128 then
                    set sut_dw_ascii to yes
                end
            end
            if sut_dw_ascii then
                if data[sut_dw_index] >= 32 and data[sut_dw_index] is not 127 then
                    set sut_dw_total to sut_dw_total + 1
                end
                set sut_dw_index to sut_dw_index + 1
            else
                set sut_dw_end to _sut_cluster_end(data, sut_dw_index)
                set sut_dw_total to sut_dw_total + _sut_cluster_width(data, sut_dw_index, sut_dw_end)
                set sut_dw_index to sut_dw_end
            end
        end
        give back sut_dw_total
    end

    to _sut_prev_start(data, finish)
        set sut_ps_index to finish - 1
        while sut_ps_index > 0 and data[sut_ps_index] >= 128 and data[sut_ps_index] <= 191
            set sut_ps_index to sut_ps_index - 1
        end
        give back sut_ps_index
    end

    to _sut_output(data)
        set sut_o_end to length(data)
        set sut_o_trim to yes
        while sut_o_trim
            set sut_o_trim to no
            set sut_o_scan to sut_o_end
            set sut_o_extended to no
            while sut_o_scan > 0
                set sut_o_prev to _sut_prev_start(data, sut_o_scan)
                set sut_o_code to _sut_read_code(data, sut_o_prev).code
                if sut_o_code is 8205 then
                    if sut_o_extended then
                        set sut_o_probe to sut_o_prev
                        set sut_o_has_base to no
                        while sut_o_probe > 0
                            set sut_o_pstart to _sut_prev_start(data, sut_o_probe)
                            set sut_o_pcode to _sut_read_code(data, sut_o_pstart).code
                            if sut_o_pcode is 8205 or _sut_is_cluster_extend(sut_o_pcode) then
                                set sut_o_probe to sut_o_pstart
                            else
                                set sut_o_has_base to yes
                                break
                            end
                        end
                        if sut_o_has_base or sut_o_prev is 0 then
                            set sut_o_end to sut_o_prev
                            set sut_o_trim to yes
                        end
                    end
                    break
                end
                if _sut_is_cluster_extend(sut_o_code) then
                    set sut_o_extended to yes
                    set sut_o_scan to sut_o_prev
                else
                    break
                end
            end
            if sut_o_end >= 3 then
                if data[sut_o_end - 3] is 226 and data[sut_o_end - 2] is 128 and data[sut_o_end - 1] is 141 then
                    set sut_o_end to sut_o_end - 3
                    set sut_o_trim to yes
                end
            end
        end
        if sut_o_end is length(data) then
            give back bytes.text(data)
        end
        set sut_o_out to []
        set sut_o_index to 0
        while sut_o_index < sut_o_end
            append("sut_o_out", data[sut_o_index])
            set sut_o_index to sut_o_index + 1
        end
        give back bytes.text(sut_o_out)
    end

    to byte_len(value)
        set sut_bl_text to _sut_text(value, "value")
        give back length(bytes.from_text(sut_bl_text))
    end

    to char_count(value)
        set sut_cc_text to _sut_text(value, "value")
        give back length(sut_cc_text)
    end

    to char_width(value)
        if is_number(value) then
            give back _sut_unicode_width(_sut_code_value(value))
        end
        set sut_ch_text to _sut_text(value, "character")
        if length(sut_ch_text) is 0 then
            give back 0
        end
        give back _sut_display_width(bytes.from_text(sut_ch_text))
    end

    to str_width(value)
        set sut_sw_text to _sut_text(value, "value")
        give back _sut_display_width(bytes.from_text(sut_sw_text))
    end

    to truncate_bytes(value, limit)
        set sut_tb_text to _sut_text(value, "value")
        set sut_tb_limit to _sut_limit(limit, "byte limit")
        set sut_tb_bytes to bytes.from_text(sut_tb_text)
        set sut_tb_len to length(sut_tb_bytes)
        if sut_tb_limit >= sut_tb_len then
            give back sut_tb_text
        end
        if sut_tb_limit is 0 then
            give back ""
        end
        set sut_tb_end to sut_tb_limit
        while sut_tb_end > 0
            set sut_tb_byte to sut_tb_bytes[sut_tb_end]
            if sut_tb_byte >= 128 and sut_tb_byte <= 191 then
                set sut_tb_end to sut_tb_end - 1
            else
                break
            end
        end
        set sut_tb_out to []
        set sut_tb_index to 0
        while sut_tb_index < sut_tb_end
            append("sut_tb_out", sut_tb_bytes[sut_tb_index])
            set sut_tb_index to sut_tb_index + 1
        end
        give back bytes.text(sut_tb_out)
    end

    to truncate_width(value, limit)
        set sut_tw_text to _sut_text(value, "value")
        set sut_tw_limit to _sut_limit(limit, "width limit")
        if sut_tw_limit is 0 then
            give back ""
        end
        set sut_tw_data to bytes.from_text(sut_tw_text)
        set sut_tw_count to length(sut_tw_data)
        set sut_tw_out to []
        set sut_tw_used to 0
        set sut_tw_index to 0
        while sut_tw_index < sut_tw_count
            set sut_tw_ascii to no
            if sut_tw_data[sut_tw_index] < 128 then
                if sut_tw_index + 1 >= sut_tw_count then
                    set sut_tw_ascii to yes
                else if sut_tw_data[sut_tw_index + 1] < 128 then
                    set sut_tw_ascii to yes
                end
            end
            if sut_tw_ascii then
                set sut_tw_end to sut_tw_index + 1
                if sut_tw_data[sut_tw_index] >= 32 and sut_tw_data[sut_tw_index] is not 127 then
                    set sut_tw_cluster_width to 1
                else
                    set sut_tw_cluster_width to 0
                end
            else
                set sut_tw_end to _sut_cluster_end(sut_tw_data, sut_tw_index)
                set sut_tw_cluster_width to _sut_cluster_width(sut_tw_data, sut_tw_index, sut_tw_end)
            end
            if sut_tw_used + sut_tw_cluster_width > sut_tw_limit then
                give back _sut_output(sut_tw_out)
            end
            set sut_tw_scan to sut_tw_index
            while sut_tw_scan < sut_tw_end
                append("sut_tw_out", sut_tw_data[sut_tw_scan])
                set sut_tw_scan to sut_tw_scan + 1
            end
            set sut_tw_used to sut_tw_used + sut_tw_cluster_width
            set sut_tw_index to sut_tw_end
        end
        give back _sut_output(sut_tw_out)
    end

    export byte_len, char_count, char_width, str_width, truncate_bytes, truncate_width
end
