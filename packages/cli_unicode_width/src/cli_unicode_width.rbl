// cli_unicode_width - terminal display width for Unicode scalars and strings.
//
// Widths follow the Unicode East Asian Width property (wide/fullwidth scalars
// occupy two columns), the zero-width conventions for control characters,
// combining marks, format controls and joiners, and the usual emoji presentation
// rules. Grapheme clusters are kept intact so that variation selectors, skin
// tone modifiers, regional-indicator flags and zero-width-joiner sequences are
// measured as a single visible glyph. ANSI control sequences have zero width.
// Widths accepted by truncate_width and pad_width are bounded to 1,000,000
// columns, and UTF-8 input is materialised once so scanning stays linear.
//
// The implementation is original pure Redblue. Its range tables and cluster
// handling are informed by Go go-runewidth (MIT), Rust unicode-width
// (MIT/Apache-2.0), Python wcwidth (MIT) and the Unicode Standard Annex #11.
module cli_unicode_width
    constant CUW_VERSION to "0.2.0"
    constant CUW_VS15 to 65038
    constant CUW_VS16 to 65039
    constant CUW_KEYCAP to 8419
    constant CUW_TAG_LOW to 917536
    constant CUW_TAG_HIGH to 917631
    constant CUW_CAN to 24
    constant CUW_SUB to 26
    constant CUW_MAX_WIDTH to 1000000
    constant CUW_EMOJI_RANGES to [[169, 169], [174, 174], [8252, 8252], [8265, 8265], [8482, 8482], [8505, 8505], [8596, 8601], [8617, 8618], [8986, 8987], [9000, 9000], [9167, 9167], [9193, 9203], [9208, 9210], [9410, 9410], [9642, 9643], [9654, 9654], [9664, 9664], [9723, 9726], [9728, 9732], [9742, 9742], [9745, 9745], [9748, 9749], [9752, 9752], [9757, 9757], [9760, 9760], [9762, 9763], [9766, 9766], [9770, 9770], [9774, 9775], [9784, 9786], [9792, 9792], [9794, 9794], [9800, 9811], [9823, 9824], [9827, 9827], [9829, 9830], [9832, 9832], [9851, 9851], [9854, 9855], [9874, 9879], [9881, 9881], [9883, 9884], [9888, 9889], [9895, 9895], [9898, 9899], [9904, 9905], [9917, 9918], [9924, 9925], [9928, 9928], [9934, 9935], [9937, 9937], [9939, 9940], [9961, 9962], [9968, 9973], [9975, 9978], [9981, 9981], [9986, 9986], [9989, 9989], [9992, 9997], [9999, 9999], [10002, 10002], [10004, 10004], [10006, 10006], [10013, 10013], [10017, 10017], [10024, 10024], [10035, 10036], [10052, 10052], [10055, 10055], [10060, 10060], [10062, 10062], [10067, 10069], [10071, 10071], [10083, 10084], [10133, 10135], [10145, 10145], [10160, 10160], [10175, 10175], [10548, 10549], [11013, 11015], [11035, 11036], [11088, 11088], [11093, 11093], [12336, 12336], [12349, 12349], [12951, 12951], [12953, 12953], [126980, 126980], [127183, 127183], [127344, 127345], [127358, 127359], [127374, 127374], [127377, 127386], [127462, 127487], [127489, 127490], [127514, 127514], [127535, 127535], [127538, 127546], [127568, 127569], [127744, 127777], [127780, 127891], [127894, 127895], [127897, 127899], [127902, 127984], [127987, 127989], [127991, 127994], [128000, 128253], [128255, 128317], [128329, 128334], [128336, 128359], [128367, 128368], [128371, 128378], [128391, 128391], [128394, 128397], [128400, 128400], [128405, 128406], [128420, 128421], [128424, 128424], [128433, 128434], [128444, 128444], [128450, 128452], [128465, 128467], [128476, 128478], [128481, 128481], [128483, 128483], [128488, 128488], [128495, 128495], [128499, 128499], [128506, 128591], [128640, 128709], [128715, 128722], [128725, 128727], [128732, 128741], [128745, 128745], [128747, 128748], [128752, 128752], [128755, 128764], [128992, 129003], [129008, 129008], [129292, 129338], [129340, 129349], [129351, 129535], [129648, 129660], [129664, 129673], [129679, 129734], [129742, 129756], [129759, 129769], [129776, 129784]]
    constant CUW_ZERO_RANGES to [[173, 173], [768, 879], [1155, 1161], [1425, 1469], [1471, 1471], [1473, 1474], [1476, 1477], [1479, 1479], [1536, 1541], [1552, 1562], [1564, 1564], [1611, 1631], [1648, 1648], [1750, 1757], [1759, 1764], [1767, 1768], [1770, 1773], [1807, 1807], [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035], [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087], [2089, 2093], [2137, 2139], [2192, 2193], [2199, 2207], [2250, 2306], [2362, 2362], [2364, 2364], [2369, 2376], [2381, 2381], [2385, 2391], [2402, 2403], [2433, 2433], [2492, 2492], [2497, 2500], [2509, 2509], [2530, 2531], [2558, 2558], [2561, 2562], [2620, 2620], [2625, 2626], [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673], [2677, 2677], [2689, 2690], [2748, 2748], [2753, 2757], [2759, 2760], [2765, 2765], [2786, 2787], [2810, 2815], [2817, 2817], [2876, 2876], [2879, 2879], [2881, 2884], [2893, 2893], [2901, 2902], [2914, 2915], [2946, 2946], [3008, 3008], [3021, 3021], [3072, 3072], [3076, 3076], [3132, 3132], [3134, 3136], [3142, 3144], [3146, 3149], [3157, 3158], [3170, 3171], [3201, 3201], [3260, 3260], [3263, 3263], [3270, 3270], [3276, 3277], [3298, 3299], [3328, 3329], [3387, 3388], [3393, 3396], [3405, 3405], [3426, 3427], [3457, 3457], [3530, 3530], [3538, 3540], [3542, 3542], [3633, 3633], [3636, 3642], [3655, 3662], [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893], [3895, 3895], [3897, 3897], [3953, 3966], [3968, 3972], [3974, 3975], [3981, 3991], [3993, 4028], [4038, 4038], [4141, 4144], [4146, 4151], [4153, 4154], [4157, 4158], [4184, 4185], [4190, 4192], [4209, 4212], [4226, 4226], [4229, 4230], [4237, 4237], [4253, 4253], [4448, 4607], [4957, 4959], [5906, 5908], [5938, 5939], [5970, 5971], [6002, 6003], [6068, 6069], [6071, 6077], [6086, 6086], [6089, 6099], [6109, 6109], [6155, 6159], [6277, 6278], [6313, 6313], [6432, 6434], [6439, 6440], [6450, 6450], [6457, 6459], [6679, 6680], [6683, 6683], [6742, 6742], [6744, 6750], [6752, 6752], [6754, 6754], [6757, 6764], [6771, 6780], [6783, 6783], [6832, 6862], [6912, 6915], [6964, 6964], [6966, 6970], [6972, 6972], [6978, 6978], [7019, 7027], [7040, 7041], [7074, 7077], [7080, 7081], [7083, 7085], [7142, 7142], [7144, 7145], [7149, 7149], [7151, 7153], [7212, 7219], [7222, 7223], [7376, 7378], [7380, 7392], [7394, 7400], [7405, 7405], [7412, 7412], [7416, 7417], [7616, 7679], [8203, 8207], [8234, 8238], [8288, 8292], [8294, 8303], [8400, 8432], [11503, 11505], [11647, 11647], [11744, 11775], [12330, 12333], [12441, 12442], [42607, 42610], [42612, 42621], [42654, 42655], [42736, 42737], [43010, 43010], [43014, 43014], [43019, 43019], [43045, 43046], [43052, 43052], [43204, 43205], [43232, 43249], [43263, 43263], [43302, 43309], [43335, 43345], [43392, 43394], [43443, 43443], [43446, 43449], [43452, 43453], [43493, 43493], [43561, 43566], [43569, 43570], [43573, 43574], [43587, 43587], [43596, 43596], [43644, 43644], [43696, 43696], [43698, 43700], [43703, 43704], [43710, 43711], [43713, 43713], [43756, 43757], [43766, 43766], [44005, 44005], [44008, 44008], [44013, 44013], [64286, 64286], [65024, 65039], [65056, 65071], [65279, 65279], [65529, 65531], [66045, 66045], [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154], [68159, 68159], [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69372, 69375], [69446, 69456], [69506, 69509], [69633, 69633], [69688, 69702], [69744, 69744], [69747, 69748], [69759, 69761], [69811, 69814], [69817, 69818], [69821, 69821], [69826, 69826], [69837, 69837], [69888, 69890], [69927, 69931], [69933, 69940], [70003, 70003], [70016, 70017], [70070, 70078], [70089, 70092], [70095, 70095], [70191, 70193], [70196, 70196], [70198, 70199], [70206, 70206], [70209, 70209], [70367, 70367], [70371, 70378], [70400, 70401], [70459, 70460], [70464, 70464], [70502, 70508], [70512, 70516], [70587, 70592], [70606, 70606], [70608, 70608], [70610, 70610], [70625, 70626], [70712, 70719], [70722, 70724], [70726, 70726], [70750, 70750], [70835, 70840], [70842, 70842], [70847, 70848], [70850, 70851], [71090, 71093], [71100, 71101], [71103, 71104], [71132, 71133], [71219, 71226], [71229, 71229], [71231, 71232], [71339, 71339], [71341, 71341], [71344, 71349], [71351, 71351], [71453, 71453], [71455, 71455], [71458, 71461], [71463, 71467], [71727, 71735], [71737, 71738], [71995, 71996], [71998, 71998], [72003, 72003], [72148, 72151], [72154, 72155], [72160, 72160], [72193, 72202], [72243, 72248], [72251, 72254], [72263, 72263], [72273, 72278], [72281, 72283], [72330, 72342], [72344, 72345], [72752, 72758], [72760, 72765], [72767, 72767], [72850, 72871], [72874, 72880], [72882, 72883], [72885, 72886], [73009, 73014], [73018, 73018], [73020, 73021], [73023, 73029], [73031, 73031], [73104, 73105], [73109, 73109], [73111, 73111], [73459, 73460], [73472, 73473], [73526, 73530], [73536, 73536], [73538, 73538], [73562, 73562], [78896, 78912], [78919, 78933], [90398, 90409], [90413, 90415], [92912, 92916], [92976, 92982], [94031, 94031], [94095, 94098], [94180, 94180], [113821, 113822], [113824, 113827], [118528, 118573], [118576, 118598], [119143, 119145], [119155, 119170], [119173, 119179], [119210, 119213], [119362, 119364], [121344, 121398], [121403, 121452], [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886], [122888, 122904], [122907, 122913], [122915, 122916], [122918, 122922], [123023, 123023], [123184, 123190], [123566, 123566], [123628, 123631], [124140, 124143], [124398, 124399], [125136, 125142], [125252, 125258], [127995, 127999], [917505, 917505], [917536, 917631], [917760, 917999]]
    to _cuw_fail(reason)
        assert(no, "cli_unicode_width: " + reason)
        give back nothing
    end
    to _cuw_require_text(value, label)
        if not is_text(value) then
            give back _cuw_fail(label + " must be text")
        end
        give back value
    end
    to _cuw_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _cuw_require_whole(value, label, minimum, maximum)
        if not is_number(value) then
            give back _cuw_fail(label + " must be a whole number")
        end
        if not _cuw_is_finite(value) then
            give back _cuw_fail(label + " must be a finite whole number")
        end
        if value is not math.floor(value) then
            give back _cuw_fail(label + " must be a whole number")
        end
        if value < minimum then
            give back _cuw_fail(label + " must be at least " + to_text(minimum))
        end
        if value > maximum then
            give back _cuw_fail(label + " must be at most " + to_text(maximum))
        end
        give back value
    end
    to _cuw_char_code(character)
        set cuw_cc_bytes to bytes_from_text(character)
        if length(cuw_cc_bytes) is 1 then
            give back cuw_cc_bytes[0]
        end
        if length(cuw_cc_bytes) is 2 then
            give back (cuw_cc_bytes[0] - 192) * 64 + (cuw_cc_bytes[1] - 128)
        end
        if length(cuw_cc_bytes) is 3 then
            give back (cuw_cc_bytes[0] - 224) * 4096 + (cuw_cc_bytes[1] - 128) * 64 + (cuw_cc_bytes[2] - 128)
        end
        if length(cuw_cc_bytes) is 4 then
            give back (cuw_cc_bytes[0] - 240) * 262144 + (cuw_cc_bytes[1] - 128) * 4096 + (cuw_cc_bytes[2] - 128) * 64 + (cuw_cc_bytes[3] - 128)
        end
        give back -1
    end
    to _cuw_is_zero_range(code)
        set cuw_zr_low to 0
        set cuw_zr_high to length(CUW_ZERO_RANGES) - 1
        while cuw_zr_low <= cuw_zr_high
            set cuw_zr_mid to math.floor((cuw_zr_low + cuw_zr_high) / 2)
            if code < CUW_ZERO_RANGES[cuw_zr_mid][0] then
                set cuw_zr_high to cuw_zr_mid - 1
            else if code > CUW_ZERO_RANGES[cuw_zr_mid][1] then
                set cuw_zr_low to cuw_zr_mid + 1
            else
                give back yes
            end
        end
        give back no
    end
    to _cuw_scalar_width(code)
        if code < 0 then
            give back 1
        end
        if code < 32 or code >= 127 and code < 160 then
            give back 0
        end
        if code < 768 then
            if code is 173 then
                give back 0
            end
            give back 1
        end
        if _cuw_is_zero_range(code) then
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
    to _cuw_is_emoji_base(code)
        set cuw_eb_low to 0
        set cuw_eb_high to length(CUW_EMOJI_RANGES) - 1
        while cuw_eb_low <= cuw_eb_high
            set cuw_eb_mid to math.floor((cuw_eb_low + cuw_eb_high) / 2)
            if code < CUW_EMOJI_RANGES[cuw_eb_mid][0] then
                set cuw_eb_high to cuw_eb_mid - 1
            else if code > CUW_EMOJI_RANGES[cuw_eb_mid][1] then
                set cuw_eb_low to cuw_eb_mid + 1
            else
                give back yes
            end
        end
        give back no
    end
    to _cuw_is_keycap_base(code)
        if code is 35 or code is 42 then
            give back yes
        end
        if code >= 48 and code <= 57 then
            give back yes
        end
        give back no
    end
    to _cuw_span(source, index)
        set cuw_sp_byte to source[index]
        set cuw_sp_total to length(source)
        if cuw_sp_byte < 128 then
            give back 1
        end
        if cuw_sp_byte >= 194 and cuw_sp_byte <= 223 then
            if index + 1 < cuw_sp_total then
                give back 2
            end
            give back 1
        end
        if cuw_sp_byte >= 224 and cuw_sp_byte <= 239 then
            if index + 2 < cuw_sp_total then
                give back 3
            end
            give back 1
        end
        if cuw_sp_byte >= 240 and cuw_sp_byte <= 244 then
            if index + 3 < cuw_sp_total then
                give back 4
            end
            give back 1
        end
        give back 1
    end
    to _cuw_code_at(source, index)
        set cuw_ca_byte to source[index]
        set cuw_ca_total to length(source)
        if cuw_ca_byte < 128 then
            give back cuw_ca_byte
        end
        if cuw_ca_byte >= 194 and cuw_ca_byte <= 223 then
            if index + 1 < cuw_ca_total then
                give back (cuw_ca_byte - 192) * 64 + (source[index + 1] - 128)
            end
        end
        if cuw_ca_byte >= 224 and cuw_ca_byte <= 239 then
            if index + 2 < cuw_ca_total then
                give back (cuw_ca_byte - 224) * 4096 + (source[index + 1] - 128) * 64 + (source[index + 2] - 128)
            end
        end
        if cuw_ca_byte >= 240 and cuw_ca_byte <= 244 then
            if index + 3 < cuw_ca_total then
                give back (cuw_ca_byte - 240) * 262144 + (source[index + 1] - 128) * 4096 + (source[index + 2] - 128) * 64 + (source[index + 3] - 128)
            end
        end
        give back cuw_ca_byte
    end
    to _cuw_ascii_run_end(source, index)
        set cuw_ar_index to index
        while cuw_ar_index < length(source)
            set cuw_ar_byte to source[cuw_ar_index]
            if cuw_ar_byte < 32 or cuw_ar_byte > 126 then
                break
            end
            if cuw_ar_byte is 35 or cuw_ar_byte is 42 or cuw_ar_byte >= 48 and cuw_ar_byte <= 57 then
                break
            end
            set cuw_ar_index to cuw_ar_index + 1
        end
        give back cuw_ar_index
    end
    to _cuw_ansi_csi_end(source, start)
        set cuw_ac_index to start
        while cuw_ac_index < length(source)
            set cuw_ac_span to _cuw_span(source, cuw_ac_index)
            set cuw_ac_code to _cuw_code_at(source, cuw_ac_index)
            if cuw_ac_code >= 64 and cuw_ac_code <= 126 then
                give back cuw_ac_index + cuw_ac_span
            end
            if cuw_ac_code < 32 or cuw_ac_code > 63 then
                give back cuw_ac_index
            end
            set cuw_ac_index to cuw_ac_index + cuw_ac_span
        end
        give back -1
    end
    to _cuw_ansi_string_end(source, start, allow_bel)
        set cuw_as_index to start
        while cuw_as_index < length(source)
            set cuw_as_span to _cuw_span(source, cuw_as_index)
            set cuw_as_code to _cuw_code_at(source, cuw_as_index)
            if allow_bel and cuw_as_code is 7 then
                give back cuw_as_index + cuw_as_span
            end
            if cuw_as_code is CUW_CAN or cuw_as_code is CUW_SUB then
                give back cuw_as_index
            end
            if cuw_as_code is 156 then
                give back cuw_as_index + cuw_as_span
            end
            if cuw_as_code is 27 then
                if cuw_as_index + cuw_as_span < length(source) then
                    if _cuw_code_at(source, cuw_as_index + cuw_as_span) is 92 then
                        give back cuw_as_index + cuw_as_span + _cuw_span(source, cuw_as_index + cuw_as_span)
                    end
                end
            end
            set cuw_as_index to cuw_as_index + cuw_as_span
        end
        give back -1
    end
    to _cuw_ansi_ss3_end(source, start)
        if start < length(source) then
            set cuw_s3_code to _cuw_code_at(source, start)
            if cuw_s3_code >= 64 and cuw_s3_code <= 126 then
                give back start + _cuw_span(source, start)
            end
            give back start
        end
        give back -1
    end
    to _cuw_ansi_end(source, index)
        set cuw_ae_code to _cuw_code_at(source, index)
        set cuw_ae_span to _cuw_span(source, index)
        if cuw_ae_code is 27 then
            set cuw_ae_next_index to index + cuw_ae_span
            if cuw_ae_next_index >= length(source) then
                give back -1
            end
            set cuw_ae_next to _cuw_code_at(source, cuw_ae_next_index)
            set cuw_ae_next_span to _cuw_span(source, cuw_ae_next_index)
            if cuw_ae_next is 91 then
                give back _cuw_ansi_csi_end(source, cuw_ae_next_index + cuw_ae_next_span)
            end
            if cuw_ae_next is 79 then
                give back _cuw_ansi_ss3_end(source, cuw_ae_next_index + cuw_ae_next_span)
            end
            if cuw_ae_next is 93 then
                give back _cuw_ansi_string_end(source, cuw_ae_next_index + cuw_ae_next_span, yes)
            end
            if cuw_ae_next is 80 or cuw_ae_next is 88 or cuw_ae_next is 94 or cuw_ae_next is 95 then
                give back _cuw_ansi_string_end(source, cuw_ae_next_index + cuw_ae_next_span, no)
            end
            if cuw_ae_next < 32 or cuw_ae_next is 127 or cuw_ae_next > 126 then
                give back cuw_ae_next_index
            end
            set cuw_ae_index to cuw_ae_next_index
            while cuw_ae_index < length(source)
                set cuw_ae_index_span to _cuw_span(source, cuw_ae_index)
                set cuw_ae_index_code to _cuw_code_at(source, cuw_ae_index)
                if cuw_ae_index_code < 32 or cuw_ae_index_code is 127 or cuw_ae_index_code > 126 then
                    give back cuw_ae_index
                end
                if cuw_ae_index_code < 48 then
                    set cuw_ae_index to cuw_ae_index + cuw_ae_index_span
                else
                    give back cuw_ae_index + cuw_ae_index_span
                end
            end
            give back -1
        end
        if cuw_ae_code is 155 then
            give back _cuw_ansi_csi_end(source, index + cuw_ae_span)
        end
        if cuw_ae_code is 143 then
            give back _cuw_ansi_ss3_end(source, index + cuw_ae_span)
        end
        if cuw_ae_code is 157 then
            give back _cuw_ansi_string_end(source, index + cuw_ae_span, yes)
        end
        if cuw_ae_code is 144 or cuw_ae_code is 152 or cuw_ae_code is 158 or cuw_ae_code is 159 then
            give back _cuw_ansi_string_end(source, index + cuw_ae_span, no)
        end
        give back index
    end
    to _cuw_cluster_end(source, index)
        set cuw_ce_first to _cuw_code_at(source, index)
        set cuw_ce_end to index + _cuw_span(source, index)
        set cuw_ce_base to cuw_ce_first
        if cuw_ce_first >= 127462 and cuw_ce_first <= 127487 then
            if cuw_ce_end < length(source) then
                set cuw_ce_next to _cuw_code_at(source, cuw_ce_end)
                if cuw_ce_next >= 127462 and cuw_ce_next <= 127487 then
                    set cuw_ce_end to cuw_ce_end + _cuw_span(source, cuw_ce_end)
                    set cuw_ce_base to cuw_ce_next
                end
            end
        end
        set cuw_ce_more to yes
        while cuw_ce_more
            set cuw_ce_more to no
            if cuw_ce_end < length(source) then
                set cuw_ce_code to _cuw_code_at(source, cuw_ce_end)
                set cuw_ce_span to _cuw_span(source, cuw_ce_end)
                if cuw_ce_code is CUW_VS16 or cuw_ce_code is CUW_VS15 or cuw_ce_code >= 127995 and cuw_ce_code <= 127999 then
                    set cuw_ce_end to cuw_ce_end + cuw_ce_span
                    set cuw_ce_more to yes
                else if cuw_ce_code >= CUW_TAG_LOW and cuw_ce_code <= CUW_TAG_HIGH then
                    if _cuw_is_emoji_base(cuw_ce_base) then
                        set cuw_ce_end to cuw_ce_end + cuw_ce_span
                        set cuw_ce_more to yes
                    end
                else if cuw_ce_code is CUW_KEYCAP then
                    if _cuw_is_keycap_base(cuw_ce_base) then
                        set cuw_ce_end to cuw_ce_end + cuw_ce_span
                        set cuw_ce_more to yes
                    end
                else if cuw_ce_code is 8205 then
                    if _cuw_is_emoji_base(cuw_ce_base) then
                        set cuw_ce_after to cuw_ce_end + cuw_ce_span
                        if cuw_ce_after < length(source) then
                            set cuw_ce_next to _cuw_code_at(source, cuw_ce_after)
                            if _cuw_is_emoji_base(cuw_ce_next) then
                                set cuw_ce_after_end to cuw_ce_after + _cuw_span(source, cuw_ce_after)
                                if cuw_ce_next >= 127462 and cuw_ce_next <= 127487 then
                                    if cuw_ce_after_end < length(source) then
                                        set cuw_ce_pair to _cuw_code_at(source, cuw_ce_after_end)
                                        if cuw_ce_pair >= 127462 and cuw_ce_pair <= 127487 then
                                            set cuw_ce_after_end to cuw_ce_after_end + _cuw_span(source, cuw_ce_after_end)
                                            set cuw_ce_next to cuw_ce_pair
                                        end
                                    end
                                end
                                set cuw_ce_end to cuw_ce_after_end
                                set cuw_ce_base to cuw_ce_next
                                set cuw_ce_more to yes
                            end
                        end
                    end
                end
            end
        end
        give back cuw_ce_end
    end
    to _cuw_cluster_width(source, start, finish)
        set cuw_cw_total to 0
        set cuw_cw_index to start
        set cuw_cw_prev_width to 0
        set cuw_cw_prev_code to 0
        set cuw_cw_join_next to no
        while cuw_cw_index < finish
            set cuw_cw_span to _cuw_span(source, cuw_cw_index)
            set cuw_cw_code to _cuw_code_at(source, cuw_cw_index)
            if cuw_cw_code is 8205 then
                set cuw_cw_join_next to yes
                set cuw_cw_index to cuw_cw_index + cuw_cw_span
            else if cuw_cw_code is CUW_VS16 or cuw_cw_code is CUW_KEYCAP or cuw_cw_code >= 127995 and cuw_cw_code <= 127999 then
                if cuw_cw_code is CUW_KEYCAP then
                    if _cuw_is_keycap_base(cuw_cw_prev_code) and cuw_cw_total > 0 and cuw_cw_prev_width < 2 then
                        set cuw_cw_total to cuw_cw_total + (2 - cuw_cw_prev_width)
                        set cuw_cw_prev_width to 2
                    end
                else if _cuw_is_emoji_base(cuw_cw_prev_code) then
                    if cuw_cw_total > 0 and cuw_cw_prev_width < 2 then
                        set cuw_cw_total to cuw_cw_total + (2 - cuw_cw_prev_width)
                        set cuw_cw_prev_width to 2
                    end
                end
                set cuw_cw_join_next to no
                set cuw_cw_index to cuw_cw_index + cuw_cw_span
            else
                set cuw_cw_width to _cuw_scalar_width(cuw_cw_code)
                set cuw_cw_step to cuw_cw_span
                if cuw_cw_code >= 127462 and cuw_cw_code <= 127487 then
                    set cuw_cw_pair_end to cuw_cw_index + cuw_cw_span
                    if cuw_cw_pair_end < finish then
                        set cuw_cw_pair_code to _cuw_code_at(source, cuw_cw_pair_end)
                        if cuw_cw_pair_code >= 127462 and cuw_cw_pair_code <= 127487 then
                            set cuw_cw_width to 2
                            set cuw_cw_step to cuw_cw_step + _cuw_span(source, cuw_cw_pair_end)
                        end
                    end
                end
                if cuw_cw_width is 0 then
                    set cuw_cw_index to cuw_cw_index + cuw_cw_span
                else if cuw_cw_join_next and _cuw_is_emoji_base(cuw_cw_prev_code) and _cuw_is_emoji_base(cuw_cw_code) then
                    if cuw_cw_width > cuw_cw_prev_width then
                        set cuw_cw_total to cuw_cw_total + (cuw_cw_width - cuw_cw_prev_width)
                        set cuw_cw_prev_width to cuw_cw_width
                    end
                    set cuw_cw_prev_code to cuw_cw_code
                    set cuw_cw_join_next to no
                    set cuw_cw_index to cuw_cw_index + cuw_cw_step
                else
                    set cuw_cw_total to cuw_cw_total + cuw_cw_width
                    set cuw_cw_prev_width to cuw_cw_width
                    set cuw_cw_prev_code to cuw_cw_code
                    set cuw_cw_join_next to no
                    set cuw_cw_index to cuw_cw_index + cuw_cw_step
                end
            end
        end
        give back cuw_cw_total
    end
    to _cuw_repeat(character, count)
        if count <= 0 then
            give back ""
        end
        set cuw_rep_pieces to []
        set cuw_rep_block to character
        set cuw_rep_left to count
        while cuw_rep_left > 0
            if cuw_rep_left % 2 is 1 then
                append("cuw_rep_pieces", cuw_rep_block)
            end
            set cuw_rep_left to math.floor(cuw_rep_left / 2)
            if cuw_rep_left > 0 then
                set cuw_rep_block to cuw_rep_block + cuw_rep_block
            end
        end
        set cuw_rep_text to ""
        for each cuw_rep_piece in cuw_rep_pieces
            set cuw_rep_text to cuw_rep_text + cuw_rep_piece
        end
        give back cuw_rep_text
    end
    to _cuw_normalized_code(value)
        if is_number(value) then
            if not _cuw_is_finite(value) then
                give back _cuw_fail("code point must be a finite whole number")
            end
            if value is not math.floor(value) then
                give back _cuw_fail("code point must be a whole number")
            end
            if value < 0 or value > 1114111 then
                give back _cuw_fail("code point must be between 0 and 1114111")
            end
            if value >= 55296 and value <= 57343 then
                give back _cuw_fail("code point must not be a surrogate")
            end
            give back value
        end
        _cuw_require_text(value, "value")
        if length(value) is 0 then
            give back -1
        end
        give back _cuw_char_code(text.slice(value, 0, 1))
    end
    to str_width(value)
        set cuw_sw_text to _cuw_require_text(value, "text")
        set cuw_sw_source to bytes.from_text(cuw_sw_text)
        set cuw_sw_total to 0
        set cuw_sw_index to 0
        while cuw_sw_index < length(cuw_sw_source)
            set cuw_sw_byte to cuw_sw_source[cuw_sw_index]
            if cuw_sw_byte >= 32 and cuw_sw_byte <= 126 and cuw_sw_byte is not 35 and cuw_sw_byte is not 42 and not (cuw_sw_byte >= 48 and cuw_sw_byte <= 57) then
                set cuw_sw_run_end to _cuw_ascii_run_end(cuw_sw_source, cuw_sw_index)
                set cuw_sw_total to cuw_sw_total + (cuw_sw_run_end - cuw_sw_index)
                set cuw_sw_index to cuw_sw_run_end
            else
                set cuw_sw_ansi to _cuw_ansi_end(cuw_sw_source, cuw_sw_index)
                if cuw_sw_ansi < 0 then
                    break
                else if cuw_sw_ansi > cuw_sw_index then
                    set cuw_sw_index to cuw_sw_ansi
                else
                    set cuw_sw_cluster_end to _cuw_cluster_end(cuw_sw_source, cuw_sw_index)
                    set cuw_sw_total to cuw_sw_total + _cuw_cluster_width(cuw_sw_source, cuw_sw_index, cuw_sw_cluster_end)
                    set cuw_sw_index to cuw_sw_cluster_end
                end
            end
        end
        give back cuw_sw_total
    end
    to char_width(value)
        if is_text(value) then
            if length(value) is 0 then
                give back 0
            end
            if length(value) is 1 then
                give back _cuw_scalar_width(_cuw_char_code(value))
            end
            give back str_width(value)
        end
        set cuw_cw_code to _cuw_normalized_code(value)
        if cuw_cw_code < 0 then
            give back 0
        end
        give back _cuw_scalar_width(cuw_cw_code)
    end
    to is_wide(value)
        if is_number(value) then
            give back _cuw_scalar_width(_cuw_normalized_code(value)) is 2
        end
        set cuw_iw_text to _cuw_require_text(value, "value")
        set cuw_iw_source to bytes.from_text(cuw_iw_text)
        set cuw_iw_index to 0
        while cuw_iw_index < length(cuw_iw_source)
            set cuw_iw_byte to cuw_iw_source[cuw_iw_index]
            if cuw_iw_byte >= 32 and cuw_iw_byte <= 126 and cuw_iw_byte is not 35 and cuw_iw_byte is not 42 and not (cuw_iw_byte >= 48 and cuw_iw_byte <= 57) then
                set cuw_iw_index to _cuw_ascii_run_end(cuw_iw_source, cuw_iw_index)
            else
                set cuw_iw_ansi to _cuw_ansi_end(cuw_iw_source, cuw_iw_index)
                if cuw_iw_ansi < 0 then
                    break
                else if cuw_iw_ansi > cuw_iw_index then
                    set cuw_iw_index to cuw_iw_ansi
                else
                    set cuw_iw_cluster_end to _cuw_cluster_end(cuw_iw_source, cuw_iw_index)
                    if _cuw_cluster_width(cuw_iw_source, cuw_iw_index, cuw_iw_cluster_end) is 2 then
                        give back yes
                    end
                    set cuw_iw_index to cuw_iw_cluster_end
                end
            end
        end
        give back no
    end
    to _cuw_last_escape_start(source, count)
        set cuw_les_index to count - 1
        while cuw_les_index >= 0
            set cuw_les_byte to source[cuw_les_index]
            if cuw_les_byte is 27 then
                give back cuw_les_index
            end
            if cuw_les_byte >= 128 and cuw_les_byte <= 159 then
                if cuw_les_index > 0 then
                    if source[cuw_les_index - 1] is 194 then
                        give back cuw_les_index - 1
                    end
                end
            end
            set cuw_les_index to cuw_les_index - 1
        end
        give back -1
    end
    to _cuw_escape_is_open(source, start, finish)
        set cuw_eio_tail to []
        set cuw_eio_index to start
        while cuw_eio_index < finish
            append("cuw_eio_tail", source[cuw_eio_index])
            set cuw_eio_index to cuw_eio_index + 1
        end
        if _cuw_ansi_end(cuw_eio_tail, 0) < 0 then
            give back yes
        end
        give back no
    end
    to truncate_width(value, width)
        set cuw_tw_text to _cuw_require_text(value, "text")
        set cuw_tw_limit to _cuw_require_whole(width, "width", 0, CUW_MAX_WIDTH)
        set cuw_tw_source to bytes.from_text(cuw_tw_text)
        set cuw_tw_out to []
        set cuw_tw_used to 0
        set cuw_tw_index to 0
        while cuw_tw_index < length(cuw_tw_source)
            set cuw_tw_byte to cuw_tw_source[cuw_tw_index]
            if cuw_tw_byte >= 32 and cuw_tw_byte <= 126 and cuw_tw_byte is not 35 and cuw_tw_byte is not 42 and not (cuw_tw_byte >= 48 and cuw_tw_byte <= 57) then
                set cuw_tw_run_end to _cuw_ascii_run_end(cuw_tw_source, cuw_tw_index)
                set cuw_tw_run_width to cuw_tw_run_end - cuw_tw_index
                set cuw_tw_available to cuw_tw_limit - cuw_tw_used
                if cuw_tw_run_width > cuw_tw_available then
                    set cuw_tw_stop to cuw_tw_index + cuw_tw_available
                    while cuw_tw_index < cuw_tw_stop
                        append("cuw_tw_out", cuw_tw_source[cuw_tw_index])
                        set cuw_tw_index to cuw_tw_index + 1
                    end
                    break
                end
                while cuw_tw_index < cuw_tw_run_end
                    append("cuw_tw_out", cuw_tw_source[cuw_tw_index])
                    set cuw_tw_index to cuw_tw_index + 1
                end
                set cuw_tw_used to cuw_tw_used + cuw_tw_run_width
            else
                set cuw_tw_ansi to _cuw_ansi_end(cuw_tw_source, cuw_tw_index)
                if cuw_tw_ansi < 0 then
                    break
                else if cuw_tw_ansi > cuw_tw_index then
                    while cuw_tw_index < cuw_tw_ansi
                        append("cuw_tw_out", cuw_tw_source[cuw_tw_index])
                        set cuw_tw_index to cuw_tw_index + 1
                    end
                else
                    set cuw_tw_cluster_end to _cuw_cluster_end(cuw_tw_source, cuw_tw_index)
                    set cuw_tw_cluster_width to _cuw_cluster_width(cuw_tw_source, cuw_tw_index, cuw_tw_cluster_end)
                    if cuw_tw_used + cuw_tw_cluster_width > cuw_tw_limit then
                        break
                    end
                    while cuw_tw_index < cuw_tw_cluster_end
                        append("cuw_tw_out", cuw_tw_source[cuw_tw_index])
                        set cuw_tw_index to cuw_tw_index + 1
                    end
                    set cuw_tw_used to cuw_tw_used + cuw_tw_cluster_width
                end
            end
        end
        set cuw_tw_out_length to length(cuw_tw_out)
        set cuw_tw_stable to no
        while not cuw_tw_stable
            set cuw_tw_stable to yes
            while cuw_tw_out_length >= 3
                if cuw_tw_out[cuw_tw_out_length - 3] is 226 and cuw_tw_out[cuw_tw_out_length - 2] is 128 and cuw_tw_out[cuw_tw_out_length - 1] is 141 then
                    set cuw_tw_out_length to cuw_tw_out_length - 3
                    set cuw_tw_stable to no
                else
                    break
                end
            end
            set cuw_tw_escape to _cuw_last_escape_start(cuw_tw_out, cuw_tw_out_length)
            if cuw_tw_escape >= 0 then
                if _cuw_escape_is_open(cuw_tw_out, cuw_tw_escape, cuw_tw_out_length) then
                    set cuw_tw_out_length to cuw_tw_escape
                    set cuw_tw_stable to no
                end
            end
        end
        if cuw_tw_out_length is length(cuw_tw_out) then
            give back bytes.text(cuw_tw_out)
        end
        set cuw_tw_trimmed to []
        set cuw_tw_trim_index to 0
        while cuw_tw_trim_index < cuw_tw_out_length
            append("cuw_tw_trimmed", cuw_tw_out[cuw_tw_trim_index])
            set cuw_tw_trim_index to cuw_tw_trim_index + 1
        end
        give back bytes.text(cuw_tw_trimmed)
    end
    to pad_width(value, width)
        set cuw_pw_text to _cuw_require_text(value, "text")
        set cuw_pw_limit to _cuw_require_whole(width, "width", 0, CUW_MAX_WIDTH)
        set cuw_pw_clipped to truncate_width(cuw_pw_text, cuw_pw_limit)
        set cuw_pw_used to str_width(cuw_pw_clipped)
        if cuw_pw_used >= cuw_pw_limit then
            give back cuw_pw_clipped
        end
        give back cuw_pw_clipped + _cuw_repeat(" ", cuw_pw_limit - cuw_pw_used)
    end
    to version()
        give back CUW_VERSION
    end
    export char_width, str_width, truncate_width, pad_width, is_wide, version
end
