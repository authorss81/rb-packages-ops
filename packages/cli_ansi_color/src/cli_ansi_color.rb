// cli_ansi_color - pure Redblue ANSI terminal colour styling and stripping.
//
// The module emits standard ECMA-48 SGR escape sequences, always resets the
// style after coloured text, converts #rgb/#rrggbb colours to truecolor SGR
// prefixes, removes ANSI/VT escape sequences for plain-text measurement, and
// reports whether a terminal is expected to support colour. No host FFI,
// dependencies or bytecode shims are used.
module cli_ansi_color
    constant ESC to "\u001b"
    constant RESET to "\u001b[0m"
    constant HEX_DIGITS to "0123456789abcdef"
    constant COLOR_SEPARATOR_CLASS to "[ \t\n\r\u000b\u000c\u0085\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000_-]"
    constant COLOR_SEPARATOR_PATTERN to COLOR_SEPARATOR_CLASS + "+"
    constant SEPARATOR_LEADING_PATTERN to "^" + COLOR_SEPARATOR_CLASS + "+"
    constant SEPARATOR_TRAILING_PATTERN to COLOR_SEPARATOR_CLASS + "+$"
    // After collapsing separators to underscores, trim edge runs with anchored
    // regexes instead of repeatedly slicing the string (which is quadratic on
    // adversarial separator-only colour specifications).
    constant NORMALIZED_LEADING_PATTERN to "^_+"
    constant NORMALIZED_TRAILING_PATTERN to "_+$"
    constant ESC_BYTE to 27
    constant BEL_BYTE to 7
    constant CAN_BYTE to 24
    constant SUB_BYTE to 26
    constant BACKSLASH_BYTE to 92
    constant C1_LEAD_BYTE to 194
    constant C1_MIN_BYTE to 128
    constant C1_MAX_BYTE to 159
    constant C1_CSI_BYTE to 155
    constant C1_SS3_BYTE to 143
    constant C1_OSC_BYTE to 157
    constant C1_ST_BYTE to 156
    constant C1_DCS_BYTE to 144
    constant C1_SOS_BYTE to 152
    constant C1_PM_BYTE to 158
    constant C1_APC_BYTE to 159
    constant INTERMEDIATE_MIN_BYTE to 32
    constant INTERMEDIATE_MAX_BYTE to 47
    constant CSI_PARAM_MAX_BYTE to 63
    constant CSI_FINAL_MIN_BYTE to 64
    constant FINAL_MIN_BYTE to 48
    constant FINAL_MAX_BYTE to 126
    // Only a second "[" after CSI is the legacy Linux-console introducer.
    // Treating other parameter, intermediate or final bytes as prefixes (for
    // example the valid final byte "]") makes the scanner swallow following
    // printable text until the next final byte.
    constant CSI_PREFIX_BYTES to [91]
    constant SCAN_NORMAL to 0
    constant SCAN_ESC to 1
    constant SCAN_CSI to 2
    constant SCAN_STRING to 3
    constant SCAN_SS3 to 4
    constant SCAN_ESC_INTERMEDIATE to 5
    constant SCAN_CHUNK_BYTES to 250000
    constant FAST_PATH_MIN to 512
    constant CONTROL_PATTERN to "[\u0000-\u001f\u007f-\u009f]"
    // Native-regex fast path for large inputs. Every alternative mirrors the
    // byte scanner: string controls stop at BEL (OSC only), ST or EOF; CSI
    // consumes one optional legacy '[' prefix then parameter/intermediate bytes
    // and a final byte; ESC consumes intermediates and a final byte; C1
    // controls and legacy forms are stripped identically. Inputs containing
    // CAN/SUB cancellation bytes, and any fast-path result that still contains
    // an ESC or C1 byte, fall back to the reference byte scanner below.
    constant C1_CHAR_PATTERN to "[\u0080-\u009f]"
    constant ANSI_FAST_PATTERN to "(?s)(?:\u001b].*?(?:\u0007|\u001b\\\\|\u009c|$)|\u009d.*?(?:\u0007|\u001b\\\\|\u009c|$)|\u001b[PX^_].*?(?:\u001b\\\\|\u009c|$)|\u0090.*?(?:\u001b\\\\|\u009c|$)|\u0098.*?(?:\u001b\\\\|\u009c|$)|\u009e.*?(?:\u001b\\\\|\u009c|$)|\u009f.*?(?:\u001b\\\\|\u009c|$)|\u001b\\[\\[?[ -?]*[@-~]?|\u009b\\[?[ -?]*[@-~]?|\u001bO[0-~]?|\u008f[0-~]?|\u001b[ -/]*[0-~]?|\u009b|\u0090|\u0098|\u009e|\u009f|\u009d|\u008f|[\u0080-\u009f])"
    // East Asian Wide/Fullwidth scalars plus emoji presentation ranges. These
    // follow Unicode East Asian Width and the terminal wcwidth conventions.
    constant AC_WIDE_RANGES to [
        [4352, 4447], [8986, 8987], [9001, 9002], [9193, 9203], [9725, 9726],
        [9748, 9749], [9776, 9783], [9800, 9811], [9855, 9855], [9866, 9871],
        [9875, 9875], [9889, 9889], [9898, 9899], [9917, 9918], [9924, 9925],
        [9934, 9934], [9940, 9940], [9962, 9962], [9970, 9971], [9973, 9973],
        [9978, 9978], [9981, 9981], [9989, 9989], [9994, 9995], [10024, 10024],
        [10060, 10060], [10062, 10062], [10067, 10069], [10071, 10071],
        [10133, 10135], [10160, 10160], [10175, 10175], [11035, 11036],
        [11088, 11088], [11093, 11093], [11904, 11929], [11931, 12019],
        [12032, 12245], [12272, 12350], [12353, 12438], [12441, 12543],
        [12549, 12591], [12593, 12686], [12688, 12773], [12783, 12830],
        [12832, 12871], [12880, 42124], [42128, 42182], [43360, 43388],
        [44032, 55203], [63744, 64255], [65040, 65049], [65072, 65106],
        [65108, 65126], [65128, 65131], [65281, 65376], [65504, 65510],
        [94176, 94180], [94192, 94193], [94208, 100343], [100352, 101589],
        [101631, 101640], [110576, 110579], [110581, 110587], [110589, 110590],
        [110592, 110882], [110898, 110898], [110928, 110930], [110933, 110933],
        [110948, 110951], [110960, 111355], [119552, 119638], [119648, 119670],
        [127183, 127183], [127374, 127374], [127377, 127386], [127488, 127490],
        [127504, 127547], [127552, 127560], [127568, 127569], [127584, 127589],
        [127744, 127776], [127789, 127797], [127799, 127868], [127870, 127891],
        [127904, 127946], [127951, 127955], [127968, 127984], [127988, 127988],
        [127992, 128062], [128064, 128064], [128066, 128252], [128255, 128317],
        [128331, 128334], [128336, 128359], [128378, 128378], [128405, 128406],
        [128420, 128420], [128507, 128591], [128640, 128709], [128715, 128722],
        [128725, 128727], [128732, 128741], [128745, 128745], [128747, 128748],
        [128752, 128752], [128755, 128764], [128992, 129003], [129008, 129008],
        [129292, 129338], [129340, 129349], [129351, 129535], [129648, 129660],
        [129664, 129673], [129679, 129734], [129742, 129756], [129759, 129769],
        [129776, 129784]
    ]
    // Supplement East Asian Wide ranges omitted from the BMP-oriented table:
    // Egyptian hieroglyphs and astral CJK ideograph extensions/supplements.
    constant AC_WIDE_SUPPLEMENT_RANGES to [
        [77824, 78895], [131072, 173791], [173824, 177983], [177984, 178207],
        [178208, 183983], [183984, 191471], [191472, 192095], [194560, 195103],
        [196608, 201551], [201552, 205743]
    ]
    constant AC_EMOJI_RANGES to [[169, 169], [174, 174], [8252, 8252], [8265, 8265], [8482, 8482], [8505, 8505], [8596, 8601], [8617, 8618], [8986, 8987], [9000, 9000], [9167, 9167], [9193, 9203], [9208, 9210], [9410, 9410], [9642, 9643], [9654, 9654], [9664, 9664], [9723, 9726], [9728, 9732], [9742, 9742], [9745, 9745], [9748, 9749], [9752, 9752], [9757, 9757], [9760, 9760], [9762, 9763], [9766, 9766], [9770, 9770], [9774, 9775], [9784, 9786], [9792, 9792], [9794, 9794], [9800, 9811], [9823, 9824], [9827, 9827], [9829, 9830], [9832, 9832], [9851, 9851], [9854, 9855], [9874, 9879], [9881, 9881], [9883, 9884], [9888, 9889], [9895, 9895], [9898, 9899], [9904, 9905], [9917, 9918], [9924, 9925], [9928, 9928], [9934, 9935], [9937, 9937], [9939, 9940], [9961, 9962], [9968, 9973], [9975, 9978], [9981, 9981], [9986, 9986], [9989, 9989], [9992, 9997], [9999, 9999], [10002, 10002], [10004, 10004], [10006, 10006], [10013, 10013], [10017, 10017], [10024, 10024], [10035, 10036], [10052, 10052], [10055, 10055], [10060, 10060], [10062, 10062], [10067, 10069], [10071, 10071], [10083, 10084], [10133, 10135], [10145, 10145], [10160, 10160], [10175, 10175], [10548, 10549], [11013, 11015], [11035, 11036], [11088, 11088], [11093, 11093], [12336, 12336], [12349, 12349], [12951, 12951], [12953, 12953], [126980, 126980], [127183, 127183], [127344, 127345], [127358, 127359], [127374, 127374], [127377, 127386], [127462, 127487], [127489, 127490], [127514, 127514], [127535, 127535], [127538, 127546], [127568, 127569], [127744, 127777], [127780, 127891], [127894, 127895], [127897, 127899], [127902, 127984], [127987, 127989], [127991, 127994], [128000, 128253], [128255, 128317], [128329, 128334], [128336, 128359], [128367, 128368], [128371, 128378], [128391, 128391], [128394, 128397], [128400, 128400], [128405, 128406], [128420, 128421], [128424, 128424], [128433, 128434], [128444, 128444], [128450, 128452], [128465, 128467], [128476, 128478], [128481, 128481], [128483, 128483], [128488, 128488], [128495, 128495], [128499, 128499], [128506, 128591], [128640, 128709], [128715, 128722], [128725, 128727], [128732, 128741], [128745, 128745], [128747, 128748], [128752, 128752], [128755, 128764], [128992, 129003], [129008, 129008], [129292, 129338], [129340, 129349], [129351, 129535], [129648, 129660], [129664, 129673], [129679, 129734], [129742, 129756], [129759, 129769], [129776, 129784]]
    constant AC_ZERO_RANGES to [[173, 173], [768, 879], [1155, 1161], [1425, 1469], [1471, 1471], [1473, 1474], [1476, 1477], [1479, 1479], [1536, 1541], [1552, 1562], [1564, 1564], [1611, 1631], [1648, 1648], [1750, 1757], [1759, 1764], [1767, 1768], [1770, 1773], [1807, 1807], [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035], [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087], [2089, 2093], [2137, 2139], [2192, 2193], [2199, 2207], [2250, 2306], [2362, 2362], [2364, 2364], [2369, 2376], [2381, 2381], [2385, 2391], [2402, 2403], [2433, 2433], [2492, 2492], [2497, 2500], [2509, 2509], [2530, 2531], [2558, 2558], [2561, 2562], [2620, 2620], [2625, 2626], [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673], [2677, 2677], [2689, 2690], [2748, 2748], [2753, 2757], [2759, 2760], [2765, 2765], [2786, 2787], [2810, 2815], [2817, 2817], [2876, 2876], [2879, 2879], [2881, 2884], [2893, 2893], [2901, 2902], [2914, 2915], [2946, 2946], [3008, 3008], [3021, 3021], [3072, 3072], [3076, 3076], [3132, 3132], [3134, 3136], [3142, 3144], [3146, 3149], [3157, 3158], [3170, 3171], [3201, 3201], [3260, 3260], [3263, 3263], [3270, 3270], [3276, 3277], [3298, 3299], [3328, 3329], [3387, 3388], [3393, 3396], [3405, 3405], [3426, 3427], [3457, 3457], [3530, 3530], [3538, 3540], [3542, 3542], [3633, 3633], [3636, 3642], [3655, 3662], [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893], [3895, 3895], [3897, 3897], [3953, 3966], [3968, 3972], [3974, 3975], [3981, 3991], [3993, 4028], [4038, 4038], [4141, 4144], [4146, 4151], [4153, 4154], [4157, 4158], [4184, 4185], [4190, 4192], [4209, 4212], [4226, 4226], [4229, 4230], [4237, 4237], [4253, 4253], [4448, 4607], [4957, 4959], [5906, 5908], [5938, 5939], [5970, 5971], [6002, 6003], [6068, 6069], [6071, 6077], [6086, 6086], [6089, 6099], [6109, 6109], [6155, 6159], [6277, 6278], [6313, 6313], [6432, 6434], [6439, 6440], [6450, 6450], [6457, 6459], [6679, 6680], [6683, 6683], [6742, 6742], [6744, 6750], [6752, 6752], [6754, 6754], [6757, 6764], [6771, 6780], [6783, 6783], [6832, 6862], [6912, 6915], [6964, 6964], [6966, 6970], [6972, 6972], [6978, 6978], [7019, 7027], [7040, 7041], [7074, 7077], [7080, 7081], [7083, 7085], [7142, 7142], [7144, 7145], [7149, 7149], [7151, 7153], [7212, 7219], [7222, 7223], [7376, 7378], [7380, 7392], [7394, 7400], [7405, 7405], [7412, 7412], [7416, 7417], [7616, 7679], [8203, 8207], [8234, 8238], [8288, 8292], [8294, 8303], [8400, 8432], [11503, 11505], [11647, 11647], [11744, 11775], [12330, 12333], [12441, 12442], [42607, 42610], [42612, 42621], [42654, 42655], [42736, 42737], [43010, 43010], [43014, 43014], [43019, 43019], [43045, 43046], [43052, 43052], [43204, 43205], [43232, 43249], [43263, 43263], [43302, 43309], [43335, 43345], [43392, 43394], [43443, 43443], [43446, 43449], [43452, 43453], [43493, 43493], [43561, 43566], [43569, 43570], [43573, 43574], [43587, 43587], [43596, 43596], [43644, 43644], [43696, 43696], [43698, 43700], [43703, 43704], [43710, 43711], [43713, 43713], [43756, 43757], [43766, 43766], [44005, 44005], [44008, 44008], [44013, 44013], [64286, 64286], [65024, 65039], [65056, 65071], [65279, 65279], [65529, 65531], [66045, 66045], [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154], [68159, 68159], [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69372, 69375], [69446, 69456], [69506, 69509], [69633, 69633], [69688, 69702], [69744, 69744], [69747, 69748], [69759, 69761], [69811, 69814], [69817, 69818], [69821, 69821], [69826, 69826], [69837, 69837], [69888, 69890], [69927, 69931], [69933, 69940], [70003, 70003], [70016, 70017], [70070, 70078], [70089, 70092], [70095, 70095], [70191, 70193], [70196, 70196], [70198, 70199], [70206, 70206], [70209, 70209], [70367, 70367], [70371, 70378], [70400, 70401], [70459, 70460], [70464, 70464], [70502, 70508], [70512, 70516], [70587, 70592], [70606, 70606], [70608, 70608], [70610, 70610], [70625, 70626], [70712, 70719], [70722, 70724], [70726, 70726], [70750, 70750], [70835, 70840], [70842, 70842], [70847, 70848], [70850, 70851], [71090, 71093], [71100, 71101], [71103, 71104], [71132, 71133], [71219, 71226], [71229, 71229], [71231, 71232], [71339, 71339], [71341, 71341], [71344, 71349], [71351, 71351], [71453, 71453], [71455, 71455], [71458, 71461], [71463, 71467], [71727, 71735], [71737, 71738], [71995, 71996], [71998, 71998], [72003, 72003], [72148, 72151], [72154, 72155], [72160, 72160], [72193, 72202], [72243, 72248], [72251, 72254], [72263, 72263], [72273, 72278], [72281, 72283], [72330, 72342], [72344, 72345], [72752, 72758], [72760, 72765], [72767, 72767], [72850, 72871], [72874, 72880], [72882, 72883], [72885, 72886], [73009, 73014], [73018, 73018], [73020, 73021], [73023, 73029], [73031, 73031], [73104, 73105], [73109, 73109], [73111, 73111], [73459, 73460], [73472, 73473], [73526, 73530], [73536, 73536], [73538, 73538], [73562, 73562], [78896, 78912], [78919, 78933], [90398, 90409], [90413, 90415], [92912, 92916], [92976, 92982], [94031, 94031], [94095, 94098], [94180, 94180], [113821, 113822], [113824, 113827], [118528, 118573], [118576, 118598], [119143, 119145], [119155, 119170], [119173, 119179], [119210, 119213], [119362, 119364], [121344, 121398], [121403, 121452], [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886], [122888, 122904], [122907, 122913], [122915, 122916], [122918, 122922], [123023, 123023], [123184, 123190], [123566, 123566], [123628, 123631], [124140, 124143], [124398, 124399], [125136, 125142], [125252, 125258], [127995, 127999], [917505, 917505], [917536, 917631], [917760, 917999]]
    constant SAFE_LABEL_MAX to 32
    constant BACKGROUND_MAX_DEPTH to 64
    constant ENV_FILE_CANDIDATES to ["/proc/self/environ", "/proc/thread-self/environ"]
    constant ENV_FILE_MAX_PATH_LENGTH to 4096
    constant ENV_FILE_MAX_BYTES to 1048576

    constant NAMED_COLORS to {
        black: 30,
        red: 31,
        green: 32,
        yellow: 33,
        blue: 34,
        magenta: 35,
        purple: 35,
        cyan: 36,
        aqua: 36,
        white: 37,
        default: 39,
        gray: 90,
        grey: 90,
        bright_black: 90,
        bright_red: 91,
        bright_green: 92,
        bright_yellow: 93,
        bright_blue: 94,
        bright_magenta: 95,
        bright_purple: 95,
        bright_cyan: 96,
        bright_white: 97,
        light_black: 90,
        light_red: 91,
        light_green: 92,
        light_yellow: 93,
        light_blue: 94,
        light_magenta: 95,
        light_purple: 95,
        light_cyan: 96,
        light_white: 97,
        light_gray: 90,
        light_grey: 90,
        dark_gray: 90,
        dark_grey: 90
    }

    to _fail(cfc_fail_reason)
        assert(no, "cli_ansi_color: " + cfc_fail_reason)
        give back nothing
    end

    to _field(cfc_field_record, cfc_field_key, cfc_field_fallback)
        if is_record(cfc_field_record) then
            if contains(keys(cfc_field_record), cfc_field_key) then
                give back collections.field(cfc_field_record, cfc_field_key)
            end
        end
        give back cfc_field_fallback
    end

    to _has_field(cfc_hf_record, cfc_hf_key)
        if not is_record(cfc_hf_record) then
            give back no
        end
        give back contains(keys(cfc_hf_record), cfc_hf_key)
    end

    to _is_yes(cfc_iy_value)
        if cfc_iy_value is yes then
            give back yes
        end
        if is_number(cfc_iy_value) then
            if cfc_iy_value is 1 then
                give back yes
            end
            give back no
        end
        if is_text(cfc_iy_value) then
            set cfc_iy_word to text.lowercase(text.trim(cfc_iy_value))
            if cfc_iy_word is "yes" or cfc_iy_word is "true" or cfc_iy_word is "1" or cfc_iy_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _is_off_switch(cfc_ios_value)
        if cfc_ios_value is no then
            give back yes
        end
        if is_number(cfc_ios_value) then
            if cfc_ios_value is 0 then
                give back yes
            end
            give back no
        end
        if is_text(cfc_ios_value) then
            set cfc_ios_word to text.lowercase(text.trim(cfc_ios_value))
            if cfc_ios_word is "0" or cfc_ios_word is "false" or cfc_ios_word is "off" or cfc_ios_word is "no" then
                give back yes
            end
        end
        give back no
    end

    to _background_flag(cfc_bf_value)
        set cfc_bf_current to cfc_bf_value
        set cfc_bf_depth to 0
        while yes
            if cfc_bf_current is nothing then
                give back no
            end
            if cfc_bf_current is yes then
                give back yes
            end
            if cfc_bf_current is no then
                give back no
            end
            if is_record(cfc_bf_current) then
                set cfc_bf_depth to cfc_bf_depth + 1
                if cfc_bf_depth > BACKGROUND_MAX_DEPTH then
                    _fail("background option nesting is too deep")
                end
                if not _has_field(cfc_bf_current, "background") then
                    give back no
                end
                set cfc_bf_current to _field(cfc_bf_current, "background", nothing)
            else if is_number(cfc_bf_current) then
                if cfc_bf_current is 1 then
                    give back yes
                end
                if cfc_bf_current is 0 then
                    give back no
                end
                _fail("background option must be yes/no, 0/1, a text switch, or a record")
            else if is_text(cfc_bf_current) then
                set cfc_bf_word to text.lowercase(text.trim(cfc_bf_current))
                if cfc_bf_word is "bg" or cfc_bf_word is "background" or cfc_bf_word is "back" or cfc_bf_word is "yes" or cfc_bf_word is "true" or cfc_bf_word is "1" or cfc_bf_word is "on" then
                    give back yes
                end
                if cfc_bf_word is "fg" or cfc_bf_word is "foreground" or cfc_bf_word is "front" or cfc_bf_word is "no" or cfc_bf_word is "false" or cfc_bf_word is "0" or cfc_bf_word is "off" then
                    give back no
                end
                _fail("background option must be yes/no, bg/fg, or a record")
            else
                _fail("background option must be yes/no, 0/1, a text switch, or a record")
            end
        end
        give back no
    end

    constant AC_ASCII_PRINTABLE_PATTERN to "^[ -~]*$"

    // Display-width accounting follows the Unicode East Asian Width property:
    // wide/fullwidth scalars and emoji presentation glyphs occupy two terminal
    // columns, while combining marks, joiners, variation selectors, format
    // controls and C0/C1 controls occupy none. Grapheme clusters are measured
    // as one glyph so ZWJ sequences, skin-tone modifiers, keycaps and flags do
    // not inflate the width of a line. This is what terminal/TUI alignment
    // actually needs, unlike a raw code-point count.
    to _ac_char_code(ac_cc_character)
        set ac_cc_bytes to bytes.from_text(ac_cc_character)
        if length(ac_cc_bytes) is 1 then
            give back ac_cc_bytes[0]
        end
        if length(ac_cc_bytes) is 2 then
            give back (ac_cc_bytes[0] - 192) * 64 + (ac_cc_bytes[1] - 128)
        end
        if length(ac_cc_bytes) is 3 then
            give back (ac_cc_bytes[0] - 224) * 4096 + (ac_cc_bytes[1] - 128) * 64 + (ac_cc_bytes[2] - 128)
        end
        if length(ac_cc_bytes) is 4 then
            give back (ac_cc_bytes[0] - 240) * 262144 + (ac_cc_bytes[1] - 128) * 4096 + (ac_cc_bytes[2] - 128) * 64 + (ac_cc_bytes[3] - 128)
        end
        give back -1
    end

    to _ac_is_in_ranges(ac_ir_code, ac_ir_ranges)
        set ac_ir_low to 0
        set ac_ir_high to length(ac_ir_ranges) - 1
        while ac_ir_low <= ac_ir_high
            set ac_ir_mid to math.floor((ac_ir_low + ac_ir_high) / 2)
            if ac_ir_code < ac_ir_ranges[ac_ir_mid][0] then
                set ac_ir_high to ac_ir_mid - 1
            else if ac_ir_code > ac_ir_ranges[ac_ir_mid][1] then
                set ac_ir_low to ac_ir_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to _ac_is_zero_range(ac_zr_code)
        give back _ac_is_in_ranges(ac_zr_code, AC_ZERO_RANGES)
    end

    to _ac_is_emoji_base(ac_eb_code)
        give back _ac_is_in_ranges(ac_eb_code, AC_EMOJI_RANGES)
    end

    to _ac_scalar_width(ac_sw_code)
        if ac_sw_code < 0 then
            give back 1
        end
        if ac_sw_code < 32 or (ac_sw_code >= 127 and ac_sw_code < 160) then
            give back 0
        end
        if ac_sw_code is 8232 or ac_sw_code is 8233 then
            give back 0
        end
        if ac_sw_code < 768 then
            if ac_sw_code is 173 then
                give back 0
            end
            give back 1
        end
        if _ac_is_zero_range(ac_sw_code) then
            give back 0
        end
        if _ac_is_in_ranges(ac_sw_code, AC_WIDE_RANGES) then
            give back 2
        end
        if _ac_is_in_ranges(ac_sw_code, AC_WIDE_SUPPLEMENT_RANGES) then
            give back 2
        end
        give back 1
    end

    to _ac_span(ac_sp_source, ac_sp_index)
        set ac_sp_byte to ac_sp_source[ac_sp_index]
        if ac_sp_byte < 128 then
            give back 1
        end
        set ac_sp_count to length(ac_sp_source)
        if ac_sp_byte >= 194 and ac_sp_byte <= 223 and ac_sp_index + 1 < ac_sp_count then
            give back 2
        end
        if ac_sp_byte >= 224 and ac_sp_byte <= 239 and ac_sp_index + 2 < ac_sp_count then
            give back 3
        end
        if ac_sp_byte >= 240 and ac_sp_byte <= 244 and ac_sp_index + 3 < ac_sp_count then
            give back 4
        end
        give back 1
    end

    to _ac_code_at(ac_ca_source, ac_ca_index)
        set ac_ca_span to _ac_span(ac_ca_source, ac_ca_index)
        set ac_ca_b0 to ac_ca_source[ac_ca_index]
        if ac_ca_span is 1 then
            if ac_ca_b0 < 128 then
                give back ac_ca_b0
            end
            give back -1
        end
        if ac_ca_span is 2 then
            give back (ac_ca_b0 - 192) * 64 + (ac_ca_source[ac_ca_index + 1] - 128)
        end
        if ac_ca_span is 3 then
            give back (ac_ca_b0 - 224) * 4096 + (ac_ca_source[ac_ca_index + 1] - 128) * 64 + (ac_ca_source[ac_ca_index + 2] - 128)
        end
        give back (ac_ca_b0 - 240) * 262144 + (ac_ca_source[ac_ca_index + 1] - 128) * 4096 + (ac_ca_source[ac_ca_index + 2] - 128) * 64 + (ac_ca_source[ac_ca_index + 3] - 128)
    end

    to _ac_cluster_end(ac_ce_source, ac_ce_index)
        set ac_ce_count to length(ac_ce_source)
        set ac_ce_end to ac_ce_index + _ac_span(ac_ce_source, ac_ce_index)
        set ac_ce_base to _ac_code_at(ac_ce_source, ac_ce_index)
        if ac_ce_base >= 127462 and ac_ce_base <= 127487 then
            if ac_ce_end < ac_ce_count then
                set ac_ce_next to _ac_code_at(ac_ce_source, ac_ce_end)
                if ac_ce_next >= 127462 and ac_ce_next <= 127487 then
                    set ac_ce_end to ac_ce_end + _ac_span(ac_ce_source, ac_ce_end)
                    set ac_ce_base to ac_ce_next
                end
            end
        end
        set ac_ce_more to yes
        while ac_ce_more
            set ac_ce_more to no
            if ac_ce_end < ac_ce_count then
                set ac_ce_code to _ac_code_at(ac_ce_source, ac_ce_end)
                set ac_ce_code_span to _ac_span(ac_ce_source, ac_ce_end)
                if ac_ce_code is 65038 or ac_ce_code is 65039 or (ac_ce_code >= 127995 and ac_ce_code <= 127999) then
                    set ac_ce_end to ac_ce_end + ac_ce_code_span
                    set ac_ce_more to yes
                else if ac_ce_code >= 917536 and ac_ce_code <= 917631 then
                    if _ac_is_emoji_base(ac_ce_base) then
                        set ac_ce_end to ac_ce_end + ac_ce_code_span
                        set ac_ce_more to yes
                    end
                else if ac_ce_code is 8419 then
                    if (ac_ce_base >= 48 and ac_ce_base <= 57) or ac_ce_base is 35 or ac_ce_base is 42 then
                        set ac_ce_end to ac_ce_end + ac_ce_code_span
                        set ac_ce_more to yes
                    end
                else if ac_ce_code is 8205 then
                    if _ac_is_emoji_base(ac_ce_base) then
                        set ac_ce_after to ac_ce_end + ac_ce_code_span
                        if ac_ce_after < ac_ce_count then
                            set ac_ce_next to _ac_code_at(ac_ce_source, ac_ce_after)
                            if _ac_is_emoji_base(ac_ce_next) then
                                set ac_ce_after_end to ac_ce_after + _ac_span(ac_ce_source, ac_ce_after)
                                if ac_ce_next >= 127462 and ac_ce_next <= 127487 then
                                    if ac_ce_after_end < ac_ce_count then
                                        set ac_ce_pair to _ac_code_at(ac_ce_source, ac_ce_after_end)
                                        if ac_ce_pair >= 127462 and ac_ce_pair <= 127487 then
                                            set ac_ce_after_end to ac_ce_after_end + _ac_span(ac_ce_source, ac_ce_after_end)
                                            set ac_ce_next to ac_ce_pair
                                        end
                                    end
                                end
                                set ac_ce_end to ac_ce_after_end
                                set ac_ce_base to ac_ce_next
                                set ac_ce_more to yes
                            end
                        end
                    end
                end
            end
        end
        give back ac_ce_end
    end

    to _ac_cluster_width(ac_cw_source, ac_cw_start, ac_cw_finish)
        set ac_cw_total to 0
        set ac_cw_index to ac_cw_start
        set ac_cw_has_join to no
        set ac_cw_has_vs15 to no
        set ac_cw_has_vs16 to no
        set ac_cw_has_skin_tone to no
        set ac_cw_has_keycap to no
        set ac_cw_ri_count to 0
        set ac_cw_base to _ac_code_at(ac_cw_source, ac_cw_start)
        while ac_cw_index < ac_cw_finish
            set ac_cw_code to _ac_code_at(ac_cw_source, ac_cw_index)
            if ac_cw_code is 8205 then
                set ac_cw_has_join to yes
            else if ac_cw_code is 65038 then
                set ac_cw_has_vs15 to yes
            else if ac_cw_code is 65039 then
                set ac_cw_has_vs16 to yes
            else if ac_cw_code >= 127995 and ac_cw_code <= 127999 then
                set ac_cw_has_skin_tone to yes
            else if ac_cw_code is 8419 then
                // A combining enclosing keycap only forms a two-column keycap
                // glyph after an ASCII digit, '#' or '*'. Without a keycap base
                // it is a zero-width combining mark and must not inflate width.
                if (ac_cw_base >= 48 and ac_cw_base <= 57) or ac_cw_base is 35 or ac_cw_base is 42 then
                    set ac_cw_has_keycap to yes
                end
            else
                if ac_cw_code >= 127462 and ac_cw_code <= 127487 then
                    set ac_cw_ri_count to ac_cw_ri_count + 1
                end
                set ac_cw_width to _ac_scalar_width(ac_cw_code)
                if ac_cw_width > ac_cw_total then
                    set ac_cw_total to ac_cw_width
                end
            end
            set ac_cw_index to ac_cw_index + _ac_span(ac_cw_source, ac_cw_index)
        end
        if ac_cw_has_keycap then
            give back 2
        end
        if ac_cw_has_vs15 and _ac_is_emoji_base(ac_cw_base) then
            // Text presentation selector collapses emoji bases to one column.
            give back 1
        end
        if ac_cw_has_vs16 and _ac_is_emoji_base(ac_cw_base) then
            give back 2
        end
        if ac_cw_has_skin_tone and _ac_is_emoji_base(ac_cw_base) then
            // Skin-tone modifiers force emoji presentation even when the base
            // scalar alone is narrow (for example U+261D + U+1F3FD).
            give back 2
        end
        if ac_cw_has_join and _ac_is_emoji_base(ac_cw_base) then
            give back 2
        end
        if ac_cw_ri_count >= 2 then
            give back 2
        end
        give back ac_cw_total
    end

    to _ac_display_width(ac_dw_text)
        if regex.is_match(ac_dw_text, AC_ASCII_PRINTABLE_PATTERN) then
            give back length(ac_dw_text)
        end
        set ac_dw_source to bytes.from_text(ac_dw_text)
        set ac_dw_count to length(ac_dw_source)
        set ac_dw_total to 0
        set ac_dw_index to 0
        while ac_dw_index < ac_dw_count
            set ac_dw_byte to ac_dw_source[ac_dw_index]
            if ac_dw_byte >= 32 and ac_dw_byte <= 126 then
                set ac_dw_join_cluster to no
                if ac_dw_index + 1 < ac_dw_count then
                    if ac_dw_source[ac_dw_index + 1] >= 128 then
                        set ac_dw_join_cluster to yes
                    end
                end
                if ac_dw_join_cluster then
                    set ac_dw_end to _ac_cluster_end(ac_dw_source, ac_dw_index)
                    set ac_dw_total to ac_dw_total + _ac_cluster_width(ac_dw_source, ac_dw_index, ac_dw_end)
                    set ac_dw_index to ac_dw_end
                else
                    set ac_dw_total to ac_dw_total + 1
                    set ac_dw_index to ac_dw_index + 1
                end
            else if ac_dw_byte < 128 then
                set ac_dw_index to ac_dw_index + 1
            else
                set ac_dw_end to _ac_cluster_end(ac_dw_source, ac_dw_index)
                if ac_dw_end <= ac_dw_index then
                    set ac_dw_end to ac_dw_index + 1
                end
                set ac_dw_total to ac_dw_total + _ac_cluster_width(ac_dw_source, ac_dw_index, ac_dw_end)
                set ac_dw_index to ac_dw_end
            end
        end
        give back ac_dw_total
    end

    // Reject every Unicode Cc/Cf/Zl/Zp control, including bidi overrides,
    // zero-width format characters and line/paragraph separators, before an
    // attacker-controlled colour name reaches an error message or log line.
    to _ac_is_unsafe_code(ac_uc_code)
        if ac_uc_code < 32 then
            give back yes
        end
        if ac_uc_code >= 127 and ac_uc_code <= 159 then
            give back yes
        end
        if ac_uc_code is 173 or ac_uc_code is 847 or ac_uc_code is 1564 or ac_uc_code is 1807 or ac_uc_code is 6158 or ac_uc_code is 65279 then
            give back yes
        end
        if ac_uc_code is 1536 or ac_uc_code >= 1537 and ac_uc_code <= 1541 then
            give back yes
        end
        if ac_uc_code >= 1757 and ac_uc_code <= 1758 then
            give back yes
        end
        if ac_uc_code >= 2192 and ac_uc_code <= 2193 then
            give back yes
        end
        if ac_uc_code >= 2274 and ac_uc_code <= 2275 then
            give back yes
        end
        if ac_uc_code >= 6155 and ac_uc_code <= 6159 then
            give back yes
        end
        if ac_uc_code >= 8203 and ac_uc_code <= 8207 then
            give back yes
        end
        if ac_uc_code >= 8232 and ac_uc_code <= 8233 then
            give back yes
        end
        if ac_uc_code >= 8234 and ac_uc_code <= 8238 then
            give back yes
        end
        if ac_uc_code >= 8288 and ac_uc_code <= 8303 then
            give back yes
        end
        if ac_uc_code >= 65024 and ac_uc_code <= 65039 then
            give back yes
        end
        if ac_uc_code >= 65529 and ac_uc_code <= 65531 then
            give back yes
        end
        if ac_uc_code >= 917505 and ac_uc_code <= 917505 then
            give back yes
        end
        if ac_uc_code >= 917536 and ac_uc_code <= 917631 then
            give back yes
        end
        if ac_uc_code >= 917760 and ac_uc_code <= 917999 then
            give back yes
        end
        if ac_uc_code >= 78896 and ac_uc_code <= 78912 then
            give back yes
        end
        if ac_uc_code >= 113824 and ac_uc_code <= 113827 then
            give back yes
        end
        if ac_uc_code >= 119155 and ac_uc_code <= 119170 then
            give back yes
        end
        if ac_uc_code >= 119210 and ac_uc_code <= 119213 then
            give back yes
        end
        if ac_uc_code >= 123023 and ac_uc_code <= 123023 then
            give back yes
        end
        if ac_uc_code is 69821 or ac_uc_code is 69837 then
            // Kaithi number sign / number sign above (Unicode Cf).
            give back yes
        end
        if ac_uc_code >= 123184 and ac_uc_code <= 123190 then
            give back yes
        end
        if ac_uc_code >= 124140 and ac_uc_code <= 124143 then
            give back yes
        end
        if ac_uc_code >= 125136 and ac_uc_code <= 125142 then
            give back yes
        end
        if ac_uc_code >= 127995 and ac_uc_code <= 127999 then
            give back no
        end
        if ac_uc_code >= 13430 and ac_uc_code <= 13463 then
            give back yes
        end
        if ac_uc_code >= 1114112 then
            give back yes
        end
        give back no
    end

    to _safe_label(cfc_sl_value)
        set cfc_sl_limit to length(cfc_sl_value)
        if cfc_sl_limit > SAFE_LABEL_MAX then
            set cfc_sl_limit to SAFE_LABEL_MAX
        end
        set cfc_sl_clean to ""
        set cfc_sl_index to 0
        while cfc_sl_index < cfc_sl_limit
            set cfc_sl_char to text.slice(cfc_sl_value, cfc_sl_index, 1)
            if _ac_is_unsafe_code(_ac_char_code(cfc_sl_char)) then
                set cfc_sl_clean to cfc_sl_clean + "?"
            else
                set cfc_sl_clean to cfc_sl_clean + cfc_sl_char
            end
            set cfc_sl_index to cfc_sl_index + 1
        end
        if length(cfc_sl_value) > SAFE_LABEL_MAX then
            give back cfc_sl_clean + "..."
        end
        give back cfc_sl_clean
    end

    to _require_text(cfc_rt_value, cfc_rt_label)
        if not is_text(cfc_rt_value) then
            _fail(cfc_rt_label + " must be text")
        end
        give back cfc_rt_value
    end

    to _is_finite_number(cfc_fn_value)
        if not is_number(cfc_fn_value) then
            give back no
        end
        if cfc_fn_value is not cfc_fn_value then
            give back no
        end
        if cfc_fn_value - cfc_fn_value is not 0 then
            give back no
        end
        give back yes
    end

    to _channel(cfc_ch_value, cfc_ch_label)
        if not _is_finite_number(cfc_ch_value) then
            _fail(cfc_ch_label + " must be a finite number")
        end
        if cfc_ch_value is not math.floor(cfc_ch_value) then
            _fail(cfc_ch_label + " must be a whole number")
        end
        if cfc_ch_value < 0 or cfc_ch_value > 255 then
            _fail(cfc_ch_label + " must be between 0 and 255")
        end
        if cfc_ch_value is 0 then
            // Normalize IEEE negative zero so SGR never contains "-0".
            give back 0
        end
        give back cfc_ch_value
    end

    to _trim_separator_edges(cfc_tse_value)
        set cfc_tse_text to regex.replace(cfc_tse_value, SEPARATOR_LEADING_PATTERN, "")
        give back regex.replace(cfc_tse_text, SEPARATOR_TRAILING_PATTERN, "")
    end

    to _normalize_color(cfc_nc_value)
        set cfc_nc_name to text.lowercase(text.trim(cfc_nc_value))
        set cfc_nc_name to regex.replace(cfc_nc_name, COLOR_SEPARATOR_PATTERN, "_")
        set cfc_nc_name to regex.replace(cfc_nc_name, NORMALIZED_LEADING_PATTERN, "")
        set cfc_nc_name to regex.replace(cfc_nc_name, NORMALIZED_TRAILING_PATTERN, "")
        give back cfc_nc_name
    end

    to _named_code(cfc_nd_name)
        if contains(keys(NAMED_COLORS), cfc_nd_name) then
            give back collections.field(NAMED_COLORS, cfc_nd_name)
        end
        give back nothing
    end

    to _hex_digit(cfc_hd_character)
        give back text.index_of(HEX_DIGITS, text.lowercase(cfc_hd_character))
    end

    to _is_hex_like(cfc_i_hl_value)
        set cfc_i_hl_len to length(cfc_i_hl_value)
        if cfc_i_hl_len is not 3 and cfc_i_hl_len is not 6 then
            give back no
        end
        set cfc_i_hl_index to 0
        while cfc_i_hl_index < cfc_i_hl_len
            if _hex_digit(text.slice(cfc_i_hl_value, cfc_i_hl_index, 1)) is nothing then
                give back no
            end
            set cfc_i_hl_index to cfc_i_hl_index + 1
        end
        give back yes
    end

    to _hex_rgb(cfc_hr_value)
        set cfc_hr_raw to text.lowercase(_require_text(cfc_hr_value, "hex color"))
        set cfc_hr_trimmed to _trim_separator_edges(cfc_hr_raw)
        if starts_with(cfc_hr_trimmed, "#") or starts_with(cfc_hr_trimmed, "0x") then
            set cfc_hr_text to cfc_hr_trimmed
        else
            if cfc_hr_raw is not cfc_hr_trimmed then
                _fail("hex color must not have surrounding separators without a prefix")
            end
            set cfc_hr_text to cfc_hr_raw
        end
        if starts_with(cfc_hr_text, "#") then
            set cfc_hr_text to text.slice(cfc_hr_text, 1, length(cfc_hr_text) - 1)
        else if starts_with(cfc_hr_text, "0x") then
            set cfc_hr_text to text.slice(cfc_hr_text, 2, length(cfc_hr_text) - 2)
        end
        if length(cfc_hr_text) is not 3 and length(cfc_hr_text) is not 6 then
            _fail("hex color must have 3 or 6 hexadecimal digits")
        end
        set cfc_hr_digits to []
        set cfc_hr_index to 0
        while cfc_hr_index < length(cfc_hr_text)
            set cfc_hr_digit to _hex_digit(text.slice(cfc_hr_text, cfc_hr_index, 1))
            if cfc_hr_digit is nothing then
                _fail("hex color contains a non-hexadecimal digit")
            end
            set cfc_hr_digits to push(cfc_hr_digits, cfc_hr_digit)
            set cfc_hr_index to cfc_hr_index + 1
        end
        if length(cfc_hr_digits) is 3 then
            give back {
                r: cfc_hr_digits[0] * 17,
                g: cfc_hr_digits[1] * 17,
                b: cfc_hr_digits[2] * 17
            }
        end
        give back {
            r: cfc_hr_digits[0] * 16 + cfc_hr_digits[1],
            g: cfc_hr_digits[2] * 16 + cfc_hr_digits[3],
            b: cfc_hr_digits[4] * 16 + cfc_hr_digits[5]
        }
    end

    to _rgb_code(cfc_rc_red, cfc_rc_green, cfc_rc_blue)
        set cfc_rc_red_value to _channel(cfc_rc_red, "red")
        set cfc_rc_green_value to _channel(cfc_rc_green, "green")
        set cfc_rc_blue_value to _channel(cfc_rc_blue, "blue")
        give back "38;2;" + to_text(cfc_rc_red_value) + ";" + to_text(cfc_rc_green_value) + ";" + to_text(cfc_rc_blue_value)
    end

    to _record_rgb_code(cfc_rr_color)
        if "r" is in keys(cfc_rr_color) and "g" is in keys(cfc_rr_color) and "b" is in keys(cfc_rr_color) then
            give back _rgb_code(cfc_rr_color.r, cfc_rr_color.g, cfc_rr_color.b)
        end
        if "red" is in keys(cfc_rr_color) and "green" is in keys(cfc_rr_color) and "blue" is in keys(cfc_rr_color) then
            give back _rgb_code(cfc_rr_color.red, cfc_rr_color.green, cfc_rr_color.blue)
        end
        if "hex" is in keys(cfc_rr_color) then
            set cfc_rr_rgb to _hex_rgb(_require_text(cfc_rr_color.hex, "hex"))
            give back _rgb_code(cfc_rr_rgb.r, cfc_rr_rgb.g, cfc_rr_rgb.b)
        end
        _fail("RGB record needs r, g, b or red, green, blue fields")
        give back nothing
    end

    to _color_code(cfc_cc_color)
        if is_number(cfc_cc_color) then
            give back "38;5;" + to_text(_channel(cfc_cc_color, "color"))
        end
        if is_list(cfc_cc_color) then
            if length(cfc_cc_color) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            give back _rgb_code(cfc_cc_color[0], cfc_cc_color[1], cfc_cc_color[2])
        end
        if is_record(cfc_cc_color) then
            give back _record_rgb_code(cfc_cc_color)
        end
        if is_text(cfc_cc_color) then
            set cfc_cc_name to _normalize_color(cfc_cc_color)
            if cfc_cc_name is "" then
                _fail("color name must not be empty")
            end
            if starts_with(cfc_cc_name, "#") or starts_with(cfc_cc_name, "0x") then
                set cfc_cc_rgb to _hex_rgb(cfc_cc_name)
                give back _rgb_code(cfc_cc_rgb.r, cfc_cc_rgb.g, cfc_cc_rgb.b)
            end
            if _is_hex_like(cfc_cc_name) then
                // Unprefixed hexadecimal values stay strict about edge
                // separators; validate the original text instead of the
                // separator-trimmed colour name.
                set cfc_cc_raw_rgb to _hex_rgb(cfc_cc_color)
                give back _rgb_code(cfc_cc_raw_rgb.r, cfc_cc_raw_rgb.g, cfc_cc_raw_rgb.b)
            end
            set cfc_cc_code to _named_code(cfc_cc_name)
            if cfc_cc_code is nothing then
                _fail("unknown color '" + _safe_label(cfc_cc_name) + "'")
            end
            give back to_text(cfc_cc_code)
        end
        _fail("color must be a name, number, list, or record")
        give back nothing
    end

    to colorize(cfc_cz_value, cfc_cz_color)
        set cfc_cz_text to _require_text(cfc_cz_value, "text")
        set cfc_cz_code to _color_code(cfc_cz_color)
        give back ESC + "[" + cfc_cz_code + "m" + cfc_cz_text + RESET
    end

    to style_bold(cfc_sb_value)
        set cfc_sb_text to _require_text(cfc_sb_value, "text")
        give back ESC + "[1m" + cfc_sb_text + RESET
    end

    to bold(cfc_bd_value)
        give back style_bold(cfc_bd_value)
    end

    to dim(cfc_dm_value)
        set cfc_dm_text to _require_text(cfc_dm_value, "text")
        give back ESC + "[2m" + cfc_dm_text + RESET
    end

    to fg_rgb(cfc_fg_value, cfc_fg_red, cfc_fg_green, cfc_fg_blue)
        set cfc_fg_text to _require_text(cfc_fg_value, "text")
        set cfc_fg_code to ""
        if is_list(cfc_fg_red) then
            if length(cfc_fg_red) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            set cfc_fg_code to _rgb_code(cfc_fg_red[0], cfc_fg_red[1], cfc_fg_red[2])
        else if is_record(cfc_fg_red) then
            set cfc_fg_code to _record_rgb_code(cfc_fg_red)
        else if is_text(cfc_fg_red) then
            set cfc_fg_rgb to _hex_rgb(cfc_fg_red)
            set cfc_fg_code to _rgb_code(cfc_fg_rgb.r, cfc_fg_rgb.g, cfc_fg_rgb.b)
        else
            if cfc_fg_green is nothing or cfc_fg_blue is nothing then
                _fail("fg_rgb needs red, green, and blue channels")
            end
            set cfc_fg_code to _rgb_code(cfc_fg_red, cfc_fg_green, cfc_fg_blue)
        end
        give back ESC + "[" + cfc_fg_code + "m" + cfc_fg_text + RESET
    end

    to hex_to_ansi(cfc_ha_value, cfc_ha_options)
        set cfc_ha_rgb to _hex_rgb(cfc_ha_value)
        set cfc_ha_background to no
        if is_record(cfc_ha_options) then
            set cfc_ha_background to _background_flag(_field(cfc_ha_options, "background", nothing))
        else if cfc_ha_options is not nothing then
            set cfc_ha_background to _background_flag(cfc_ha_options)
        end
        if cfc_ha_background then
            give back ESC + "[48;2;" + to_text(cfc_ha_rgb.r) + ";" + to_text(cfc_ha_rgb.g) + ";" + to_text(cfc_ha_rgb.b) + "m"
        end
        give back ESC + "[38;2;" + to_text(cfc_ha_rgb.r) + ";" + to_text(cfc_ha_rgb.g) + ";" + to_text(cfc_ha_rgb.b) + "m"
    end

    to reset()
        give back RESET
    end

    to _scan_ansi_range(cfc_sr_source, cfc_sr_start, cfc_sr_stop, cfc_sr_count, cfc_sr_mode, cfc_sr_allow_bel, cfc_sr_prefixing)
        set cfc_sr_out to []
        set cfc_sr_index to cfc_sr_start
        while cfc_sr_index < cfc_sr_stop
            set cfc_sr_byte to cfc_sr_source[cfc_sr_index]
            if cfc_sr_mode is SCAN_NORMAL then
                if cfc_sr_byte is ESC_BYTE then
                    set cfc_sr_mode to SCAN_ESC
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is C1_LEAD_BYTE and cfc_sr_index + 1 < cfc_sr_count then
                    set cfc_sr_next to cfc_sr_source[cfc_sr_index + 1]
                    if cfc_sr_next >= C1_MIN_BYTE and cfc_sr_next <= C1_MAX_BYTE then
                        if cfc_sr_next is C1_CSI_BYTE then
                            set cfc_sr_mode to SCAN_CSI
                            set cfc_sr_prefixing to yes
                        else if cfc_sr_next is C1_SS3_BYTE then
                            set cfc_sr_mode to SCAN_SS3
                        else if cfc_sr_next is C1_OSC_BYTE then
                            set cfc_sr_mode to SCAN_STRING
                            set cfc_sr_allow_bel to yes
                        else if cfc_sr_next is C1_DCS_BYTE or cfc_sr_next is C1_SOS_BYTE or cfc_sr_next is C1_PM_BYTE or cfc_sr_next is C1_APC_BYTE then
                            set cfc_sr_mode to SCAN_STRING
                            set cfc_sr_allow_bel to no
                        else
                            set cfc_sr_mode to SCAN_NORMAL
                        end
                        set cfc_sr_index to cfc_sr_index + 2
                    else
                        append("cfc_sr_out", cfc_sr_byte)
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                else
                    append("cfc_sr_out", cfc_sr_byte)
                    set cfc_sr_index to cfc_sr_index + 1
                end
            else if cfc_sr_mode is SCAN_ESC then
                if cfc_sr_byte is 91 then
                    set cfc_sr_mode to SCAN_CSI
                    set cfc_sr_prefixing to yes
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is 93 then
                    set cfc_sr_mode to SCAN_STRING
                    set cfc_sr_allow_bel to yes
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is 79 then
                    set cfc_sr_mode to SCAN_SS3
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is 80 or cfc_sr_byte is 88 or cfc_sr_byte is 94 or cfc_sr_byte is 95 then
                    set cfc_sr_mode to SCAN_STRING
                    set cfc_sr_allow_bel to no
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte >= INTERMEDIATE_MIN_BYTE and cfc_sr_byte <= INTERMEDIATE_MAX_BYTE then
                    set cfc_sr_mode to SCAN_ESC_INTERMEDIATE
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte >= FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else
                    set cfc_sr_mode to SCAN_NORMAL
                end
            else if cfc_sr_mode is SCAN_CSI then
                if cfc_sr_prefixing and contains(CSI_PREFIX_BYTES, cfc_sr_byte) then
                    set cfc_sr_prefixing to no
                    set cfc_sr_index to cfc_sr_index + 1
                else
                    set cfc_sr_prefixing to no
                    if cfc_sr_byte >= CSI_FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                        set cfc_sr_mode to SCAN_NORMAL
                        set cfc_sr_index to cfc_sr_index + 1
                    else if cfc_sr_byte < INTERMEDIATE_MIN_BYTE or cfc_sr_byte > CSI_PARAM_MAX_BYTE then
                        set cfc_sr_mode to SCAN_NORMAL
                    else
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                end
            else if cfc_sr_mode is SCAN_STRING then
                if cfc_sr_allow_bel and cfc_sr_byte is BEL_BYTE then
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is CAN_BYTE or cfc_sr_byte is SUB_BYTE then
                    append("cfc_sr_out", cfc_sr_byte)
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is ESC_BYTE then
                    if cfc_sr_index + 1 < cfc_sr_count then
                        set cfc_sr_next to cfc_sr_source[cfc_sr_index + 1]
                        if cfc_sr_next is BACKSLASH_BYTE then
                            set cfc_sr_mode to SCAN_NORMAL
                            set cfc_sr_index to cfc_sr_index + 2
                        else
                            set cfc_sr_index to cfc_sr_index + 1
                        end
                    else
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                else if cfc_sr_byte is C1_LEAD_BYTE then
                    if cfc_sr_index + 1 < cfc_sr_count then
                        set cfc_sr_next to cfc_sr_source[cfc_sr_index + 1]
                        if cfc_sr_next is C1_ST_BYTE then
                            set cfc_sr_mode to SCAN_NORMAL
                            set cfc_sr_index to cfc_sr_index + 2
                        else
                            set cfc_sr_index to cfc_sr_index + 1
                        end
                    else
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                else
                    set cfc_sr_index to cfc_sr_index + 1
                end
            else if cfc_sr_mode is SCAN_SS3 then
                if cfc_sr_byte >= FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                    set cfc_sr_index to cfc_sr_index + 1
                end
                set cfc_sr_mode to SCAN_NORMAL
            else
                if cfc_sr_byte >= INTERMEDIATE_MIN_BYTE and cfc_sr_byte <= INTERMEDIATE_MAX_BYTE then
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte >= FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else
                    set cfc_sr_mode to SCAN_NORMAL
                end
            end
        end
        give back {
            next: cfc_sr_index,
            mode: cfc_sr_mode,
            allow_bel: cfc_sr_allow_bel,
            prefixing: cfc_sr_prefixing,
            out: cfc_sr_out
        }
    end

    to strip_ansi(cfc_sa_value)
        set cfc_sa_text to _require_text(cfc_sa_value, "text")
        if text.index_of(cfc_sa_text, "\u001b") is nothing then
            if not regex.is_match(cfc_sa_text, C1_CHAR_PATTERN) then
                give back cfc_sa_text
            end
        end
        if length(cfc_sa_text) >= FAST_PATH_MIN then
            if text.index_of(cfc_sa_text, "\u0018") is nothing and text.index_of(cfc_sa_text, "\u001a") is nothing then
                set cfc_sa_fast to regex.replace(cfc_sa_text, ANSI_FAST_PATTERN, "")
                if text.index_of(cfc_sa_fast, "\u001b") is nothing and not regex.is_match(cfc_sa_fast, C1_CHAR_PATTERN) then
                    give back cfc_sa_fast
                end
            end
        end
        set cfc_sa_source to bytes.from_text(cfc_sa_text)
        set cfc_sa_count to length(cfc_sa_source)
        set cfc_sa_pieces to []
        set cfc_sa_index to 0
        set cfc_sa_mode to SCAN_NORMAL
        set cfc_sa_allow_bel to no
        set cfc_sa_prefixing to no
        while cfc_sa_index < cfc_sa_count
            set cfc_sa_stop to cfc_sa_index + SCAN_CHUNK_BYTES
            if cfc_sa_stop > cfc_sa_count then
                set cfc_sa_stop to cfc_sa_count
            end
            set cfc_sa_part to _scan_ansi_range(cfc_sa_source, cfc_sa_index, cfc_sa_stop, cfc_sa_count, cfc_sa_mode, cfc_sa_allow_bel, cfc_sa_prefixing)
            append("cfc_sa_pieces", cfc_sa_part.out)
            set cfc_sa_index to cfc_sa_part.next
            set cfc_sa_mode to cfc_sa_part.mode
            set cfc_sa_allow_bel to cfc_sa_part.allow_bel
            set cfc_sa_prefixing to cfc_sa_part.prefixing
        end
        set cfc_sa_result to []
        for each cfc_sa_piece in cfc_sa_pieces
            for each cfc_sa_byte in cfc_sa_piece
                append("cfc_sa_result", cfc_sa_byte)
            end
        end
        give back bytes.text(cfc_sa_result)
    end

    to visible_len(cfc_vl_value)
        give back _ac_display_width(strip_ansi(cfc_vl_value))
    end

    // Raw Unicode code-point count after stripping escape sequences. Kept as a
    // separate API so callers that need character counts do not have to guess
    // whether visible_len means display columns.
    to codepoint_len(cfc_cl_value)
        give back length(strip_ansi(cfc_cl_value))
    end

    to _env_text(cfc_et_value)
        if cfc_et_value is nothing then
            give back ""
        end
        if is_text(cfc_et_value) then
            give back cfc_et_value
        end
        give back to_text(cfc_et_value)
    end

    to _env_key_is(cfc_eki_key, cfc_eki_target)
        if not is_text(cfc_eki_key) then
            give back cfc_eki_key is cfc_eki_target
        end
        give back text.lowercase(cfc_eki_key) is text.lowercase(cfc_eki_target)
    end

    to _env_lookup(cfc_el_environment, cfc_el_key)
        if is_record(cfc_el_environment) then
            if contains(keys(cfc_el_environment), cfc_el_key) then
                give back {found: yes, value: collections.field(cfc_el_environment, cfc_el_key)}
            end
            for each cfc_el_name in keys(cfc_el_environment)
                if _env_key_is(cfc_el_name, cfc_el_key) then
                    give back {found: yes, value: collections.field(cfc_el_environment, cfc_el_name)}
                end
            end
            give back {found: no, value: nothing}
        end
        if is_list(cfc_el_environment) then
            for each cfc_el_entry in cfc_el_environment
                if is_record(cfc_el_entry) then
                    if _has_field(cfc_el_entry, "name") then
                        if _env_key_is(_field(cfc_el_entry, "name", ""), cfc_el_key) then
                            give back {found: yes, value: _field(cfc_el_entry, "value", "")}
                        end
                    end
                else if is_text(cfc_el_entry) then
                    set cfc_el_equals to text.index_of(cfc_el_entry, "=")
                    if cfc_el_equals is not nothing then
                        set cfc_el_name to text.slice(cfc_el_entry, 0, cfc_el_equals)
                        if _env_key_is(cfc_el_name, cfc_el_key) then
                            give back {found: yes, value: text.slice(cfc_el_entry, cfc_el_equals + 1, length(cfc_el_entry) - cfc_el_equals - 1)}
                        end
                    end
                end
            end
            give back {found: no, value: nothing}
        end
        _fail("environment must be a record or list")
        give back {found: no, value: nothing}
    end

    to _env_value(cfc_ev_environment, cfc_ev_key)
        set cfc_ev_entry to _env_lookup(cfc_ev_environment, cfc_ev_key)
        if cfc_ev_entry.found then
            give back _env_text(cfc_ev_entry.value)
        end
        give back ""
    end

    to _normalize_environment(cfc_ne_value)
        if is_record(cfc_ne_value) or is_list(cfc_ne_value) then
            give back cfc_ne_value
        end
        _fail("environment must be a record or list")
        give back []
    end

    to _parse_environment_text(cfc_pet_raw)
        set cfc_pet_entries to []
        if not is_text(cfc_pet_raw) then
            give back cfc_pet_entries
        end
        for each cfc_pet_part in text.split(cfc_pet_raw, "\u0000")
            set cfc_pet_equals to text.index_of(cfc_pet_part, "=")
            if cfc_pet_equals is not nothing then
                if cfc_pet_equals > 0 then
                    set cfc_pet_name to text.slice(cfc_pet_part, 0, cfc_pet_equals)
                    set cfc_pet_value to text.slice(cfc_pet_part, cfc_pet_equals + 1, length(cfc_pet_part) - cfc_pet_equals - 1)
                    set cfc_pet_entries to push(cfc_pet_entries, {name: cfc_pet_name, value: cfc_pet_value})
                end
            end
        end
        give back cfc_pet_entries
    end

    to _ac_path_is_safe(cfc_ps_path)
        if not is_text(cfc_ps_path) then
            give back no
        end
        if cfc_ps_path is "" then
            give back no
        end
        if length(cfc_ps_path) > ENV_FILE_MAX_PATH_LENGTH then
            give back no
        end
        set cfc_ps_bytes to bytes.from_text(cfc_ps_path)
        for each cfc_ps_byte in cfc_ps_bytes
            if cfc_ps_byte < 32 or cfc_ps_byte is 127 then
                give back no
            end
        end
        give back yes
    end

    to _read_environment_file(cfc_ref_path)
        if not _ac_path_is_safe(cfc_ref_path) then
            give back nothing
        end
        set cfc_ref_exists to no
        try
            set cfc_ref_exists to files.exists(cfc_ref_path)
        catch cfc_ref_exists_error
            set cfc_ref_exists to no
        end
        if cfc_ref_exists is not yes then
            give back nothing
        end
        set cfc_ref_raw to nothing
        try
            set cfc_ref_raw to files.read(cfc_ref_path)
        catch cfc_ref_read_error
            set cfc_ref_raw to nothing
        end
        if not is_text(cfc_ref_raw) then
            give back nothing
        end
        if length(cfc_ref_raw) > ENV_FILE_MAX_BYTES then
            give back nothing
        end
        give back _parse_environment_text(cfc_ref_raw)
    end

    to _process_environment()
        for each cfc_pe_path in ENV_FILE_CANDIDATES
            set cfc_pe_entries to _read_environment_file(cfc_pe_path)
            if cfc_pe_entries is not nothing then
                give back cfc_pe_entries
            end
        end
        // Explicit fallback outside Linux/proc hosts: no readable process
        // environment is available, so callers get an empty environment and
        // can pass env or env_file for portable detection.
        give back []
    end

    to _env_is_blank(cfc_eib_value)
        if cfc_eib_value is nothing then
            give back yes
        end
        if is_text(cfc_eib_value) then
            // no-color.org: any non-empty NO_COLOR value, including
            // whitespace-only text, disables colour. Only "" is absent.
            give back cfc_eib_value is ""
        end
        if is_list(cfc_eib_value) then
            if length(cfc_eib_value) is 0 then
                give back yes
            end
            give back no
        end
        if is_record(cfc_eib_value) then
            if length(keys(cfc_eib_value)) is 0 then
                give back yes
            end
            give back no
        end
        give back no
    end

    to _env_is_whitespace_only(cfc_eiwo_value)
        if cfc_eiwo_value is nothing then
            give back yes
        end
        if is_text(cfc_eiwo_value) then
            if cfc_eiwo_value is not "" and text.trim(cfc_eiwo_value) is "" then
                give back yes
            end
            give back no
        end
        if is_list(cfc_eiwo_value) then
            if length(cfc_eiwo_value) is 0 then
                give back yes
            end
            give back no
        end
        if is_record(cfc_eiwo_value) then
            if length(keys(cfc_eiwo_value)) is 0 then
                give back yes
            end
            give back no
        end
        give back no
    end

    to supports_color(cfc_sp_options)
        set cfc_sp_config to cfc_sp_options
        if cfc_sp_config is nothing then
            set cfc_sp_config to {}
        end
        if not is_record(cfc_sp_config) then
            _fail("supports_color options must be a record")
        end

        set cfc_sp_environment to []
        if _has_field(cfc_sp_config, "env") then
            set cfc_sp_environment to _normalize_environment(_field(cfc_sp_config, "env", {}))
        else if _has_field(cfc_sp_config, "env_file") then
            set cfc_sp_env_file to _field(cfc_sp_config, "env_file", "")
            if not is_text(cfc_sp_env_file) then
                _fail("env_file must be text")
            end
            set cfc_sp_entries to _read_environment_file(cfc_sp_env_file)
            if cfc_sp_entries is nothing then
                set cfc_sp_environment to []
            else
                set cfc_sp_environment to cfc_sp_entries
            end
        else
            set cfc_sp_environment to _process_environment()
        end

        set cfc_sp_tty to nothing
        if _has_field(cfc_sp_config, "is_tty") then
            set cfc_sp_tty to _is_yes(_field(cfc_sp_config, "is_tty", no))
        end

        set cfc_sp_force to _env_lookup(cfc_sp_environment, "FORCE_COLOR")
        if cfc_sp_force.found and not _env_is_whitespace_only(cfc_sp_force.value) then
            if _is_off_switch(cfc_sp_force.value) then
                give back no
            end
            give back yes
        end

        set cfc_sp_no_color to _env_lookup(cfc_sp_environment, "NO_COLOR")
        if cfc_sp_no_color.found and not _env_is_blank(cfc_sp_no_color.value) then
            give back no
        end

        set cfc_sp_clicolor_force to _env_lookup(cfc_sp_environment, "CLICOLOR_FORCE")
        if cfc_sp_clicolor_force.found and not _env_is_whitespace_only(cfc_sp_clicolor_force.value) then
            if not _is_off_switch(cfc_sp_clicolor_force.value) then
                give back yes
            end
        end

        set cfc_sp_clicolor to _env_lookup(cfc_sp_environment, "CLICOLOR")
        if cfc_sp_clicolor.found then
            set cfc_sp_clicolor_word to text.lowercase(text.trim(_env_text(cfc_sp_clicolor.value)))
            if cfc_sp_clicolor_word is "0" or cfc_sp_clicolor_word is "false" or cfc_sp_clicolor_word is "off" or cfc_sp_clicolor_word is "no" then
                give back no
            end
        end

        set cfc_sp_term to text.lowercase(text.trim(_env_value(cfc_sp_environment, "TERM")))
        if cfc_sp_term is "dumb" then
            give back no
        end

        if cfc_sp_tty is no then
            give back no
        end

        if text.trim(_env_value(cfc_sp_environment, "COLORTERM")) is not "" then
            give back yes
        end
        if text.trim(_env_value(cfc_sp_environment, "TERM_PROGRAM")) is not "" then
            give back yes
        end
        if cfc_sp_term is not "" then
            give back yes
        end
        if cfc_sp_tty is yes then
            give back yes
        end
        give back no
    end

    export colorize, strip_ansi, hex_to_ansi, style_bold, supports_color, bold, dim, fg_rgb, reset, visible_len, codepoint_len
end
