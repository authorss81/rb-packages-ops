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
    constant OSC_MAX_DIGITS to 4
    constant OSC_MAX_BODY to 4096
    // Caller-supplied SGR CSI sequences are allowed only within bounded
    // byte/parameter budgets. Oversized sequences are consumed and dropped by
    // the sanitizer instead of being re-emitted to the terminal.
    constant CSI_MAX_BYTES to 4096
    constant CSI_MAX_PARAMS to 256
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
    // C0 controls except TAB (0x09) and LF (0x0A), plus DEL. Used to strip
    // plain-text log-forging controls from strip_ansi results.
    constant PLAIN_CONTROL_STRIP_PATTERN to "[\u0000-\u0008\u000b-\u001f\u007f]"
    // The regex fast path handles inputs with only ESC/TAB/LF as controls and
    // no C1 controls; BEL/CR/CAN/SUB/NUL/DEL and Unicode C1 chars force the
    // byte scanner. Non-C1 UTF-8 text is safe for the regex path.
    constant FAST_PATH_UNSAFE_PATTERN to "[\u0000-\u0008\u000b-\u001a\u001c-\u001f\u007f-\u009f]"
    // Native-regex fast path for large inputs. Every alternative mirrors the
    // byte scanner: string controls stop at BEL (OSC only), ST or EOF; CSI
    // consumes one optional legacy '[' prefix then parameter/intermediate bytes
    // and a final byte; ESC consumes intermediates and a final byte; C1
    // controls and legacy forms are stripped identically. Inputs containing
    // CAN/SUB cancellation bytes, and any fast-path result that still contains
    // an ESC or C1 byte, fall back to the reference byte scanner below.
    constant C1_CHAR_PATTERN to "[\u0080-\u009f]"
    constant ANSI_FAST_PATTERN to "(?s)(?:\u001b][^\u0007\u001b\u009c]{0,1024}(?:\u0007|\u001b\\\\|\u009c)|\u009d.*?(?:\u0007|\u001b\\\\|\u009c|\\z)|\u001b[PX^_].*?(?:\u001b\\\\|\u009c|\\z)|\u0090.*?(?:\u001b\\\\|\u009c|\\z)|\u0098.*?(?:\u001b\\\\|\u009c|\\z)|\u009e.*?(?:\u001b\\\\|\u009c|\\z)|\u009f.*?(?:\u001b\\\\|\u009c|\\z)|\u001b\\[\\[?[ -?]*[@-~]?|\u009b\\[?[ -?]*[@-~]?|\u001bO[0-~]?|\u008f[0-~]?|\u001b[ -/]+[0-~]?|\u001b[\u0030-\u004f\u0051-\u0057\u0059-\u005a\u0060-\u007e]|\u001b\\\\|\u001b\\z|\u009b|\u0090|\u0098|\u009e|\u009f|\u009d|\u008f|[\u0080-\u009f])"
    // Inputs carrying a CSI parameter body beyond CSI_MAX_BYTES bypass the
    // native-regex fast path so stripping and caller sanitisation share the
    // same bounded reference scanner behaviour.
    constant OVERSIZED_CSI_FAST_PATTERN to "(?:\u001b\\[|\u009b)\\[?[ -?]{4097,}"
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
    // Grapheme-cluster continuations: Mn/Me/Mc marks, ZWJ, variation
    // selectors, emoji modifiers, keycaps, halfwidth voiced marks and tag
    // characters. Sorted for binary search.
    constant AC_GRAPHEME_EXTEND_RANGES to [[768, 879], [1155, 1161], [1425, 1469], [1471, 1471],
        [1473, 1474], [1476, 1477], [1479, 1479], [1552, 1562], [1611, 1631], [1648, 1648], [1750, 1756],
        [1759, 1764], [1767, 1768], [1770, 1773], [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035],
        [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087], [2089, 2093], [2137, 2139], [2199, 2207],
        [2250, 2273], [2275, 2307], [2362, 2364], [2366, 2383], [2385, 2391], [2402, 2403], [2433, 2435],
        [2492, 2492], [2494, 2500], [2503, 2504], [2507, 2509], [2519, 2519], [2530, 2531], [2558, 2558],
        [2561, 2563], [2620, 2620], [2622, 2626], [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673],
        [2677, 2677], [2689, 2691], [2748, 2748], [2750, 2757], [2759, 2761], [2763, 2765], [2786, 2787],
        [2810, 2815], [2817, 2819], [2876, 2876], [2878, 2884], [2887, 2888], [2891, 2893], [2901, 2903],
        [2914, 2915], [2946, 2946], [3006, 3010], [3014, 3016], [3018, 3021], [3031, 3031], [3072, 3076],
        [3132, 3132], [3134, 3140], [3142, 3144], [3146, 3149], [3157, 3158], [3170, 3171], [3201, 3203],
        [3260, 3260], [3262, 3268], [3270, 3272], [3274, 3277], [3285, 3286], [3298, 3299], [3315, 3315],
        [3328, 3331], [3387, 3388], [3390, 3396], [3398, 3400], [3402, 3405], [3415, 3415], [3426, 3427],
        [3457, 3459], [3530, 3530], [3535, 3540], [3542, 3542], [3544, 3551], [3570, 3571], [3633, 3633],
        [3636, 3642], [3655, 3662], [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893],
        [3895, 3895], [3897, 3897], [3902, 3903], [3953, 3972], [3974, 3975], [3981, 3991], [3993, 4028],
        [4038, 4038], [4139, 4158], [4182, 4185], [4190, 4192], [4194, 4196], [4199, 4205], [4209, 4212],
        [4226, 4237], [4239, 4239], [4250, 4253], [4957, 4959], [5906, 5909], [5938, 5940], [5970, 5971],
        [6002, 6003], [6068, 6099], [6109, 6109], [6155, 6157], [6159, 6159], [6277, 6278], [6313, 6313],
        [6432, 6443], [6448, 6459], [6679, 6683], [6741, 6750], [6752, 6780], [6783, 6783], [6832, 6862],
        [6912, 6916], [6964, 6980], [7019, 7027], [7040, 7042], [7073, 7085], [7142, 7155], [7204, 7223],
        [7376, 7378], [7380, 7400], [7405, 7405], [7412, 7412], [7415, 7417], [7616, 7679], [8205, 8205],
        [8400, 8432], [11503, 11505], [11647, 11647], [11744, 11775], [12330, 12335], [12441, 12442],
        [42607, 42610], [42612, 42621], [42654, 42655], [42736, 42737], [43010, 43010], [43014, 43014],
        [43019, 43019], [43043, 43047], [43052, 43052], [43136, 43137], [43188, 43205], [43232, 43249],
        [43263, 43263], [43302, 43309], [43335, 43347], [43392, 43395], [43443, 43456], [43493, 43493],
        [43561, 43574], [43587, 43587], [43596, 43597], [43643, 43645], [43696, 43696], [43698, 43700],
        [43703, 43704], [43710, 43711], [43713, 43713], [43755, 43759], [43765, 43766], [44003, 44010],
        [44012, 44013], [64286, 64286], [65024, 65039], [65056, 65071], [65438, 65439], [66045, 66045],
        [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154],
        [68159, 68159], [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69372, 69375],
        [69446, 69456], [69506, 69509], [69632, 69634], [69688, 69702], [69744, 69744], [69747, 69748],
        [69759, 69762], [69808, 69818], [69826, 69826], [69888, 69890], [69927, 69940], [69957, 69958],
        [70003, 70003], [70016, 70018], [70067, 70080], [70089, 70092], [70094, 70095], [70188, 70199],
        [70206, 70206], [70209, 70209], [70367, 70378], [70400, 70403], [70459, 70460], [70462, 70468],
        [70471, 70472], [70475, 70477], [70487, 70487], [70498, 70499], [70502, 70508], [70512, 70516],
        [70584, 70592], [70594, 70594], [70597, 70597], [70599, 70602], [70604, 70608], [70610, 70610],
        [70625, 70626], [70709, 70726], [70750, 70750], [70832, 70851], [71087, 71093], [71096, 71104],
        [71132, 71133], [71216, 71232], [71339, 71351], [71453, 71467], [71724, 71738], [71984, 71989],
        [71991, 71992], [71995, 71998], [72000, 72000], [72002, 72003], [72145, 72151], [72154, 72160],
        [72164, 72164], [72193, 72202], [72243, 72249], [72251, 72254], [72263, 72263], [72273, 72283],
        [72330, 72345], [72751, 72758], [72760, 72767], [72850, 72871], [72873, 72886], [73009, 73014],
        [73018, 73018], [73020, 73021], [73023, 73029], [73031, 73031], [73098, 73102], [73104, 73105],
        [73107, 73111], [73459, 73462], [73472, 73473], [73475, 73475], [73524, 73530], [73534, 73538],
        [73562, 73562], [78912, 78912], [78919, 78933], [90398, 90415], [92912, 92916], [92976, 92982],
        [94031, 94031], [94033, 94087], [94095, 94098], [94180, 94180], [94192, 94193], [113821, 113822],
        [118528, 118573], [118576, 118598], [119141, 119145], [119149, 119154], [119163, 119170],
        [119173, 119179], [119210, 119213], [119362, 119364], [121344, 121398], [121403, 121452],
        [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886],
        [122888, 122904], [122907, 122913], [122915, 122916], [122918, 122922], [123023, 123023],
        [123184, 123190], [123566, 123566], [123628, 123631], [124140, 124143], [124398, 124399],
        [125136, 125142], [125252, 125258], [127995, 127999], [917536, 917631], [917760, 917999]]
    // Complete Unicode Cc/Cf/Zl/Zp table (plus the legacy extra zero-width
    // rejections already enforced here). Kept sorted for binary search.
    constant AC_UNSAFE_RANGES to [
        [0, 31], [127, 159], [173, 173], [847, 847], [1536, 1541],
        [1564, 1564], [1757, 1758], [1807, 1807], [1809, 1809],
        [2192, 2193], [2274, 2275], [6155, 6159], [8203, 8207],
        [8232, 8238], [8288, 8303], [13430, 13463], [65024, 65039],
        [65279, 65279], [65529, 65531], [69821, 69821], [69837, 69837],
        [78896, 78912], [113824, 113827], [119155, 119170],
        [119210, 119213], [123023, 123023], [123184, 123190],
        [124140, 124143], [125136, 125142], [917505, 917505],
        [917536, 917631], [917760, 917999]
    ]
    // /tmp and /var/tmp are shared, world-writable directories, so reading an
    // explicit env_file from them requires opt-in via `allow_tmp_env_file`.
    constant ENV_FILE_OPT_IN_ROOTS to ["/tmp", "/var/tmp"]
    // Only environment-snapshot-shaped basenames such as `.env`, `env`,
    // `environ`, `prod.env` or `*_env_*` are eligible. This keeps a caller
    // supplied env_file from turning supports_color into a generic
    // existence/content oracle for arbitrary files like package.json or a
    // repository config.
    constant ENV_FILE_BASENAME_MIN to 1
    // Conventional environment-profile suffixes accepted after `.env.` or
    // `env.`. An explicit allowlist prevents supports_color from becoming a
    // readability oracle for config lookalikes such as env.json or .env.yaml.
    constant ENV_FILE_PROFILE_SUFFIXES to [
        "alpha", "api", "backend", "beta", "canary", "ci", "compose",
        "database", "db", "debug", "default", "defaults", "demo",
        "development", "dev", "docker", "e2e", "env", "example",
        "frontend", "integration", "lint", "local", "nightly", "preview",
        "prod", "production", "qa", "release", "sample", "sandbox",
        "snapshot", "stage", "staging",
        "template", "test", "testing", "types", "unit", "web"
    ]
    // Positive allowlist of extensions permitted on env-shaped snapshot
    // basenames. Any other trailing extension (including arbitrary config or
    // data types) is rejected outright rather than relying on a denylist.
    constant ENV_FILE_ALLOWED_EXTENSIONS to ["env", "snapshot", "environ", "environment"]
    // Known non-env configuration/data extensions are rejected outright even
    // when they follow an env-shaped marker or appear in a middle snapshot.
    constant ENV_FILE_CONFIG_EXTENSIONS to [
        "bak", "bash", "c", "cfg", "cjs", "conf", "cpp", "crt", "css",
        "csv", "go", "gradle", "gz", "h", "hpp", "htm", "html", "ini",
        "java", "js", "json", "jsonl", "key", "lock", "log", "lua", "md",
        "mjs", "old", "orig", "pem", "php", "pl", "properties", "pub",
        "py", "rb", "rs", "sh", "sql", "swp", "tar", "tmp", "toml", "ts",
        "tsv", "txt", "xml", "yaml", "yml", "zip", "zsh"
    ]
    constant ST_SEQUENCE to "\u001b\\"
    constant ENV_FILE_DENIED_ROOTS to ["/", "/proc", "/sys", "/dev", "/etc", "/root", "/var/run"]
    constant SAFE_LABEL_MAX to 32
    constant BACKGROUND_MAX_DEPTH to 64
    constant ENV_FILE_CANDIDATES to ["/proc/self/environ", "/proc/thread-self/environ"]
    constant ENV_FILE_MAX_PATH_LENGTH to 4096
    constant ENV_FILE_MAX_BYTES to 1048576
    constant ENV_FILE_MAX_ENTRIES to 16384
    constant ENV_FILE_MAX_LINES to 16384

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
        set cfc_fail_message to "cli_ansi_color: " + cfc_fail_reason
        // `assert(no, ...)` raises Redblue's catchable Runtime failure carrying
        // this package-prefixed message.
        assert(no, cfc_fail_message)
        // Unconditional defense in depth if a host compiles assertions out:
        // looking up a missing record field always raises a catchable Runtime
        // failure whose message includes the package-prefixed reason. Parsing
        // text as a number is deliberately avoided because a host that clamps
        // or coerces could return a value and let the calling validator
        // continue with bad data.
        give back collections.field({}, cfc_fail_message)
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

    // Strictly anchored to the whole string. A bare "^...$" pair also matches
    // before a single trailing newline in most regex engines, which made the
    // fast path count "\n" as a visible column and shifted TUI alignment by
    // one for every newline-terminated line. Newlines, tabs and CR are handled
    // by the byte path below, which measures them as zero columns.
    constant AC_ASCII_PRINTABLE_PATTERN to "\\A[ -~]*\\z"

    // Display-width accounting follows the Unicode East Asian Width property:
    // wide/fullwidth scalars and emoji presentation glyphs occupy two terminal
    // columns, while combining marks, joiners, variation selectors, format
    // controls and C0/C1 controls occupy none. Grapheme clusters are measured
    // as one glyph so ZWJ sequences, skin-tone modifiers, keycaps and flags do
    // not inflate the width of a line. This is what terminal/TUI alignment
    // actually needs, unlike a raw code-point count.
    to _ac_is_continuation(ac_ic_byte)
        if ac_ic_byte >= 128 and ac_ic_byte <= 191 then
            give back yes
        end
        give back no
    end

    to _ac_char_code(ac_cc_character)
        set ac_cc_bytes to bytes.from_text(ac_cc_character)
        set ac_cc_count to length(ac_cc_bytes)
        if ac_cc_count is 1 then
            if ac_cc_bytes[0] >= 0 and ac_cc_bytes[0] < 128 then
                give back ac_cc_bytes[0]
            end
            give back -1
        end
        if ac_cc_count is 2 then
            set ac_cc_b0 to ac_cc_bytes[0]
            set ac_cc_b1 to ac_cc_bytes[1]
            if ac_cc_b0 >= 194 and ac_cc_b0 <= 223 then
                if _ac_is_continuation(ac_cc_b1) then
                    give back (ac_cc_b0 - 192) * 64 + (ac_cc_b1 - 128)
                end
            end
            give back -1
        end
        if ac_cc_count is 3 then
            set ac_cc_b0 to ac_cc_bytes[0]
            set ac_cc_b1 to ac_cc_bytes[1]
            set ac_cc_b2 to ac_cc_bytes[2]
            if ac_cc_b0 >= 224 and ac_cc_b0 <= 239 then
                if _ac_is_continuation(ac_cc_b1) and _ac_is_continuation(ac_cc_b2) then
                    if ac_cc_b0 is 224 and ac_cc_b1 < 160 then
                        give back -1
                    end
                    if ac_cc_b0 is 237 and ac_cc_b1 > 159 then
                        give back -1
                    end
                    give back (ac_cc_b0 - 224) * 4096 + (ac_cc_b1 - 128) * 64 + (ac_cc_b2 - 128)
                end
            end
            give back -1
        end
        if ac_cc_count is 4 then
            set ac_cc_b0 to ac_cc_bytes[0]
            set ac_cc_b1 to ac_cc_bytes[1]
            set ac_cc_b2 to ac_cc_bytes[2]
            set ac_cc_b3 to ac_cc_bytes[3]
            if ac_cc_b0 >= 240 and ac_cc_b0 <= 244 then
                if _ac_is_continuation(ac_cc_b1) and _ac_is_continuation(ac_cc_b2) and _ac_is_continuation(ac_cc_b3) then
                    if ac_cc_b0 is 240 and ac_cc_b1 < 144 then
                        give back -1
                    end
                    if ac_cc_b0 is 244 and ac_cc_b1 > 143 then
                        give back -1
                    end
                    give back (ac_cc_b0 - 240) * 262144 + (ac_cc_b1 - 128) * 4096 + (ac_cc_b2 - 128) * 64 + (ac_cc_b3 - 128)
                end
            end
            give back -1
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

    to _ac_is_grapheme_extend(ac_ge_code)
        give back _ac_is_in_ranges(ac_ge_code, AC_GRAPHEME_EXTEND_RANGES)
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
        set ac_sp_count to length(ac_sp_source)
        if ac_sp_index < 0 or ac_sp_index >= ac_sp_count then
            give back 1
        end
        set ac_sp_byte to ac_sp_source[ac_sp_index]
        if ac_sp_byte >= 0 and ac_sp_byte < 128 then
            give back 1
        end
        if ac_sp_byte >= 194 and ac_sp_byte <= 223 then
            if ac_sp_index + 1 < ac_sp_count then
                if _ac_is_continuation(ac_sp_source[ac_sp_index + 1]) then
                    give back 2
                end
            end
            give back 1
        end
        if ac_sp_byte >= 224 and ac_sp_byte <= 239 then
            if ac_sp_index + 2 < ac_sp_count then
                set ac_sp_b1 to ac_sp_source[ac_sp_index + 1]
                set ac_sp_b2 to ac_sp_source[ac_sp_index + 2]
                if _ac_is_continuation(ac_sp_b1) and _ac_is_continuation(ac_sp_b2) then
                    if ac_sp_byte is 224 and ac_sp_b1 < 160 then
                        give back 1
                    end
                    if ac_sp_byte is 237 and ac_sp_b1 > 159 then
                        give back 1
                    end
                    give back 3
                end
            end
            give back 1
        end
        if ac_sp_byte >= 240 and ac_sp_byte <= 244 then
            if ac_sp_index + 3 < ac_sp_count then
                set ac_sp_b1 to ac_sp_source[ac_sp_index + 1]
                set ac_sp_b2 to ac_sp_source[ac_sp_index + 2]
                set ac_sp_b3 to ac_sp_source[ac_sp_index + 3]
                if _ac_is_continuation(ac_sp_b1) and _ac_is_continuation(ac_sp_b2) and _ac_is_continuation(ac_sp_b3) then
                    if ac_sp_byte is 240 and ac_sp_b1 < 144 then
                        give back 1
                    end
                    if ac_sp_byte is 244 and ac_sp_b1 > 143 then
                        give back 1
                    end
                    give back 4
                end
            end
            give back 1
        end
        give back 1
    end

    to _ac_code_at(ac_ca_source, ac_ca_index)
        set ac_ca_count to length(ac_ca_source)
        if ac_ca_index < 0 or ac_ca_index >= ac_ca_count then
            give back -1
        end
        set ac_ca_span to _ac_span(ac_ca_source, ac_ca_index)
        set ac_ca_b0 to ac_ca_source[ac_ca_index]
        if ac_ca_span is 1 then
            if ac_ca_b0 >= 0 and ac_ca_b0 < 128 then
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
        if ac_ca_b0 < 240 or ac_ca_b0 > 244 then
            give back -1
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
                if ac_ce_code is 8205 then
                    // ZWJ is always a grapheme continuation. When the cluster
                    // base is emoji it also joins the following emoji base
                    // (including a regional-indicator pair) into the cluster.
                    set ac_ce_end to ac_ce_end + ac_ce_code_span
                    set ac_ce_more to yes
                    if _ac_is_emoji_base(ac_ce_base) then
                        if ac_ce_end < ac_ce_count then
                            set ac_ce_next to _ac_code_at(ac_ce_source, ac_ce_end)
                            if _ac_is_emoji_base(ac_ce_next) then
                                set ac_ce_after_end to ac_ce_end + _ac_span(ac_ce_source, ac_ce_end)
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
                            end
                        end
                    end
                else if _ac_is_grapheme_extend(ac_ce_code) then
                    // Combining marks (Mn/Me/Mc), variation selectors,
                    // emoji modifiers, keycaps, halfwidth voiced marks and
                    // tag characters stay inside the base cluster.
                    set ac_ce_end to ac_ce_end + ac_ce_code_span
                    set ac_ce_more to yes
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

    // Tab stops are every 8 columns from the start of the current line.
    // LF resets the column to zero; visible_len sums the expanded columns for
    // every line rather than reporting only the widest line.
    constant DISPLAY_TAB_WIDTH to 8

    to _ac_display_width(ac_dw_text)
        if regex.is_match(ac_dw_text, AC_ASCII_PRINTABLE_PATTERN) then
            give back length(ac_dw_text)
        end
        set ac_dw_source to bytes.from_text(ac_dw_text)
        set ac_dw_count to length(ac_dw_source)
        set ac_dw_total to 0
        set ac_dw_column to 0
        set ac_dw_index to 0
        while ac_dw_index < ac_dw_count
            set ac_dw_byte to ac_dw_source[ac_dw_index]
            if ac_dw_byte is 9 then
                set ac_dw_add to DISPLAY_TAB_WIDTH - (ac_dw_column mod DISPLAY_TAB_WIDTH)
                set ac_dw_total to ac_dw_total + ac_dw_add
                set ac_dw_column to ac_dw_column + ac_dw_add
                set ac_dw_index to ac_dw_index + 1
            else if ac_dw_byte is 10 then
                // Line feed starts a new line at column zero and contributes
                // no visible column itself.
                set ac_dw_column to 0
                set ac_dw_index to ac_dw_index + 1
            else if ac_dw_byte is 13 then
                // Carriage return returns to column zero for subsequent tab
                // stops and contributes no visible column itself.
                set ac_dw_column to 0
                set ac_dw_index to ac_dw_index + 1
            else if ac_dw_byte >= 32 and ac_dw_byte <= 126 then
                set ac_dw_join_cluster to no
                if ac_dw_index + 1 < ac_dw_count then
                    if ac_dw_source[ac_dw_index + 1] >= 128 then
                        set ac_dw_join_cluster to yes
                    end
                end
                if ac_dw_join_cluster then
                    set ac_dw_end to _ac_cluster_end(ac_dw_source, ac_dw_index)
                    set ac_dw_width to _ac_cluster_width(ac_dw_source, ac_dw_index, ac_dw_end)
                    set ac_dw_total to ac_dw_total + ac_dw_width
                    set ac_dw_column to ac_dw_column + ac_dw_width
                    set ac_dw_index to ac_dw_end
                else
                    set ac_dw_total to ac_dw_total + 1
                    set ac_dw_column to ac_dw_column + 1
                    set ac_dw_index to ac_dw_index + 1
                end
            else if ac_dw_byte < 128 then
                set ac_dw_index to ac_dw_index + 1
            else
                set ac_dw_end to _ac_cluster_end(ac_dw_source, ac_dw_index)
                if ac_dw_end <= ac_dw_index then
                    set ac_dw_end to ac_dw_index + 1
                end
                set ac_dw_width to _ac_cluster_width(ac_dw_source, ac_dw_index, ac_dw_end)
                set ac_dw_total to ac_dw_total + ac_dw_width
                set ac_dw_column to ac_dw_column + ac_dw_width
                set ac_dw_index to ac_dw_end
            end
        end
        give back ac_dw_total
    end

    // Reject every Unicode Cc/Cf/Zl/Zp control, including bidi overrides,
    // zero-width format characters and line/paragraph separators, before an
    // attacker-controlled colour name reaches an error message or log line.
    to _ac_is_unsafe_code(ac_uc_code)
        if ac_uc_code < 0 then
            give back yes
        end
        if ac_uc_code >= 127995 and ac_uc_code <= 127999 then
            give back no
        end
        if ac_uc_code >= 1114112 then
            give back yes
        end
        if _ac_is_in_ranges(ac_uc_code, AC_UNSAFE_RANGES) then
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

    to _ascii_lowercase(cfc_al_value)
        // Restrict case folding to raw ASCII letters so Unicode homoglyphs
        // such as U+212A KELVIN SIGN (which Unicode lowercases to ASCII 'k')
        // can never alias an ASCII colour name such as "black".
        set cfc_al_bytes to bytes.from_text(cfc_al_value)
        set cfc_al_out to []
        for each cfc_al_byte in cfc_al_bytes
            if cfc_al_byte >= 65 and cfc_al_byte <= 90 then
                append("cfc_al_out", cfc_al_byte + 32)
            else
                append("cfc_al_out", cfc_al_byte)
            end
        end
        give back bytes.text(cfc_al_out)
    end

    to _normalize_color(cfc_nc_value)
        set cfc_nc_name to _ascii_lowercase(text.trim(cfc_nc_value))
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
        // Restrict hexadecimal digits to raw ASCII code points BEFORE any
        // case folding. Unicode folds such as U+212A KELVIN SIGN -> 'k' or
        // fullwidth digits must never be accepted as hex digits.
        set cfc_hd_code to _ac_char_code(cfc_hd_character)
        if cfc_hd_code >= 48 and cfc_hd_code <= 57 then
            give back cfc_hd_code - 48
        end
        if cfc_hd_code >= 65 and cfc_hd_code <= 70 then
            give back cfc_hd_code - 65 + 10
        end
        if cfc_hd_code >= 97 and cfc_hd_code <= 102 then
            give back cfc_hd_code - 97 + 10
        end
        give back nothing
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
        set cfc_hr_raw to _require_text(cfc_hr_value, "hex color")
        set cfc_hr_trimmed to _trim_separator_edges(cfc_hr_raw)
        set cfc_hr_has_prefix to no
        if length(cfc_hr_trimmed) is 0 then
            _fail("hex color must have 3 or 6 hexadecimal digits")
        end
        set cfc_hr_first to text.slice(cfc_hr_trimmed, 0, 1)
        if cfc_hr_first is "#" then
            set cfc_hr_has_prefix to yes
        else if cfc_hr_first is "0" then
            if length(cfc_hr_trimmed) > 1 then
                set cfc_hr_second to text.slice(cfc_hr_trimmed, 1, 1)
                if cfc_hr_second is "x" or cfc_hr_second is "X" then
                    set cfc_hr_has_prefix to yes
                end
            end
        end
        if cfc_hr_has_prefix then
            set cfc_hr_text to cfc_hr_trimmed
        else
            // Unprefixed hex must not rely on separator trimming or Unicode
            // case folding; validate the original raw text as-is.
            if cfc_hr_raw is not cfc_hr_trimmed then
                _fail("hex color must not have surrounding separators without a prefix")
            end
            set cfc_hr_text to cfc_hr_raw
        end
        if length(cfc_hr_text) is 0 then
            _fail("hex color must have 3 or 6 hexadecimal digits")
        end
        if text.slice(cfc_hr_text, 0, 1) is "#" then
            set cfc_hr_text to text.slice(cfc_hr_text, 1, length(cfc_hr_text) - 1)
        else if length(cfc_hr_text) > 1 then
            if text.slice(cfc_hr_text, 0, 1) is "0" then
                set cfc_hr_second to text.slice(cfc_hr_text, 1, 1)
                if cfc_hr_second is "x" or cfc_hr_second is "X" then
                    set cfc_hr_text to text.slice(cfc_hr_text, 2, length(cfc_hr_text) - 2)
                end
            end
        end
        if length(cfc_hr_text) is not 3 and length(cfc_hr_text) is not 6 then
            _fail("hex color must have 3 or 6 hexadecimal digits")
        end
        set cfc_hr_digits to []
        set cfc_hr_index to 0
        while cfc_hr_index < length(cfc_hr_text)
            // ASCII-only digit check happens on the raw code point before any
            // case folding so homoglyphs like U+212A KELVIN SIGN cannot fold
            // into accepted hex digits.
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

    to _ac_scan_end_mode(ac_sem_text)
        set ac_sem_source to bytes.from_text(ac_sem_text)
        set ac_sem_count to length(ac_sem_source)
        set ac_sem_index to 0
        set ac_sem_mode to SCAN_NORMAL
        set ac_sem_allow_bel to no
        set ac_sem_prefixing to no
        while ac_sem_index < ac_sem_count
            set ac_sem_stop to ac_sem_index + SCAN_CHUNK_BYTES
            if ac_sem_stop > ac_sem_count then
                set ac_sem_stop to ac_sem_count
            end
            set ac_sem_part to _scan_ansi_range(ac_sem_source, ac_sem_index, ac_sem_stop, ac_sem_count, ac_sem_mode, ac_sem_allow_bel, ac_sem_prefixing)
            set ac_sem_index to ac_sem_part.next
            set ac_sem_mode to ac_sem_part.mode
            set ac_sem_allow_bel to ac_sem_part.allow_bel
            set ac_sem_prefixing to ac_sem_part.prefixing
        end
        give back ac_sem_mode
    end

    // Build a styled payload whose trailing RESET can never be swallowed by an
    // escape sequence left open by caller-supplied text. If the payload ends
    // mid-escape (ESC, CSI, OSC/DCS/... string, SS3 or ESC intermediate), emit
    // ST first so the terminal terminates/aborts the open sequence and then
    // applies the trailing SGR RESET. ST is also stripped cleanly by strip_ansi.
    // OSC 8 hyperlink close: OSC 8 ; (empty params) ; (empty URI) ST.
    constant OSC8_CLOSE to "\u001b]8;;\u001b\\"
    constant OSC8_START_BYTE to 93

    // Strict byte-validated allowlist for bytes inside an OSC payload:
    // printable ASCII (including the parameter separator) and valid UTF-8
    // scalar sequences, excluding all C0 controls, DEL, C1 controls (raw or
    // C2-encoded), malformed/overlong UTF-8 and unsafe format/bidi scalars.
    // This is deliberately stricter than merely excluding OSC terminators.
    to _ac_osc_body_safe(ac_obs_source, ac_obs_start, ac_obs_stop)
        set ac_obs_i to ac_obs_start
        while ac_obs_i < ac_obs_stop
            set ac_obs_b to ac_obs_source[ac_obs_i]
            if ac_obs_b < 32 or ac_obs_b is 127 then
                give back no
            end
            if ac_obs_b < 128 then
                set ac_obs_i to ac_obs_i + 1
            else
                set ac_obs_span to _ac_span(ac_obs_source, ac_obs_i)
                if ac_obs_span <= 1 or ac_obs_i + ac_obs_span > ac_obs_stop then
                    give back no
                end
                set ac_obs_code to _ac_code_at(ac_obs_source, ac_obs_i)
                if ac_obs_code < 0 then
                    give back no
                end
                if ac_obs_code >= 128 and ac_obs_code <= 159 then
                    give back no
                end
                if _ac_is_unsafe_code(ac_obs_code) then
                    give back no
                end
                set ac_obs_i to ac_obs_i + ac_obs_span
            end
        end
        give back yes
    end

    // OSC 8 URI validation: closing form (empty URI) is allowed. Non-empty
    // URIs must be printable with no whitespace/controls and must carry an
    // explicitly allowed scheme (http, https or mailto). Scheme-relative
    // "//host" and relative URIs are rejected because terminals may hand any
    // scheme to an OS handler on click.
    to _ac_osc8_uri_allowed(ac_oa_source, ac_oa_start, ac_oa_stop)
        if ac_oa_stop <= ac_oa_start then
            give back yes
        end
        set ac_oa_i to ac_oa_start
        while ac_oa_i < ac_oa_stop
            set ac_oa_b to ac_oa_source[ac_oa_i]
            if ac_oa_b <= 32 or ac_oa_b is 127 then
                give back no
            end
            set ac_oa_i to ac_oa_i + 1
        end
        // Locate the required scheme colon before any '/', '?' or '#'.
        set ac_oa_scan to ac_oa_start
        set ac_oa_colon to -1
        while ac_oa_scan < ac_oa_stop
            set ac_oa_b to ac_oa_source[ac_oa_scan]
            if ac_oa_b is 58 then
                set ac_oa_colon to ac_oa_scan
                break
            end
            if ac_oa_b is 47 or ac_oa_b is 63 or ac_oa_b is 35 then
                break
            end
            set ac_oa_scan to ac_oa_scan + 1
        end
        if ac_oa_colon < 0 then
            give back no
        end
        set ac_oa_scheme_len to ac_oa_colon - ac_oa_start
        if ac_oa_scheme_len <= 0 or ac_oa_scheme_len > 32 then
            give back no
        end
        // Scheme grammar: ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )
        set ac_oa_i to ac_oa_start
        while ac_oa_i < ac_oa_colon
            set ac_oa_b to ac_oa_source[ac_oa_i]
            set ac_oa_ok to no
            if ac_oa_b >= 65 and ac_oa_b <= 90 then
                set ac_oa_ok to yes
            else if ac_oa_b >= 97 and ac_oa_b <= 122 then
                set ac_oa_ok to yes
            else if ac_oa_i > ac_oa_start then
                if ac_oa_b >= 48 and ac_oa_b <= 57 then
                    set ac_oa_ok to yes
                else if ac_oa_b is 43 or ac_oa_b is 45 or ac_oa_b is 46 then
                    set ac_oa_ok to yes
                end
            end
            if ac_oa_ok is not yes then
                give back no
            end
            set ac_oa_i to ac_oa_i + 1
        end
        // Lowercase the short scheme and enforce the positive allowlist.
        set ac_oa_lower to ""
        set ac_oa_i to ac_oa_start
        while ac_oa_i < ac_oa_colon
            set ac_oa_b to ac_oa_source[ac_oa_i]
            if ac_oa_b >= 65 and ac_oa_b <= 90 then
                set ac_oa_b to ac_oa_b + 32
            end
            set ac_oa_lower to ac_oa_lower + bytes.text([ac_oa_b])
            set ac_oa_i to ac_oa_i + 1
        end
        if ac_oa_lower is "http" or ac_oa_lower is "https" or ac_oa_lower is "mailto" then
            give back yes
        end
        give back no
    end

    // Scan one OSC sequence starting after its introducer ("ESC ]" or C1 OSC).
    // The returned record carries the command digits, the exact stop offset
    // (always at least the end of the introducer), an allowlist verdict, and
    // unified OSC 8 structure/open-state fields for sanitizer and state
    // tracking alike.
    // True when the byte at a given offset is a UTF-8 continuation byte
    // belonging to a valid scalar that starts earlier in the same buffer.
    // Normal-mode raw C1 handling must never mistake such continuation bytes
    // for raw C1 control introducers.
    to _ac_is_continuation_byte(ac_cb_source, ac_cb_index)
        if ac_cb_index <= 0 then
            give back no
        end
        set ac_cb_byte to ac_cb_source[ac_cb_index]
        if ac_cb_byte < 128 or ac_cb_byte > 191 then
            give back no
        end
        set ac_cb_back to 1
        while ac_cb_back <= 3 and ac_cb_index - ac_cb_back >= 0
            set ac_cb_start to ac_cb_index - ac_cb_back
            set ac_cb_lead to ac_cb_source[ac_cb_start]
            if ac_cb_lead >= 194 then
                set ac_cb_span to _ac_span(ac_cb_source, ac_cb_start)
                if ac_cb_span > ac_cb_back then
                    give back yes
                end
                give back no
            end
            if ac_cb_lead < 128 or ac_cb_lead > 191 then
                give back no
            end
            set ac_cb_back to ac_cb_back + 1
        end
        give back no
    end

    to _ac_osc_scan(ac_osc_source, ac_osc_start, ac_osc_count)
        set ac_osc_i to ac_osc_start
        set ac_osc_command to -1
        set ac_osc_digits to 0
        set ac_osc_digits_ok to yes
        while ac_osc_i < ac_osc_count
            set ac_osc_b to ac_osc_source[ac_osc_i]
            if ac_osc_b >= 48 and ac_osc_b <= 57 then
                if ac_osc_digits >= OSC_MAX_DIGITS then
                    set ac_osc_digits_ok to no
                    break
                end
                if ac_osc_command < 0 then
                    set ac_osc_command to 0
                end
                set ac_osc_command to ac_osc_command * 10 + (ac_osc_b - 48)
                set ac_osc_digits to ac_osc_digits + 1
                set ac_osc_i to ac_osc_i + 1
            else
                break
            end
        end
        set ac_osc_prefix_ok to no
        if ac_osc_digits > 0 and ac_osc_digits_ok is yes and ac_osc_command >= 0 then
            if ac_osc_i >= ac_osc_count then
                set ac_osc_prefix_ok to yes
            else
                set ac_osc_next to ac_osc_source[ac_osc_i]
                if ac_osc_next is 59 or ac_osc_next is BEL_BYTE or ac_osc_next is ESC_BYTE or ac_osc_next is C1_LEAD_BYTE or ac_osc_next is CAN_BYTE or ac_osc_next is SUB_BYTE then
                    set ac_osc_prefix_ok to yes
                end
            end
        end
        if ac_osc_prefix_ok is not yes then
            set ac_osc_command to -1
        end
        // Locate the terminator in bounded windows. ESC inside the body
        // aborts only when it is not ST; CAN/SUB abort; otherwise ESC is just
        // a body byte that the strict body check later rejects. Valid UTF-8
        // scalars are skipped as units so continuation bytes (for example the
        // 0x9C inside U+00DC) are never mistaken for raw C1 terminators.
        // Oversized bodies fail closed at OSC_MAX_BODY and resume at that
        // boundary instead of discarding the remainder of the caller's text.
        set ac_osc_body_start to ac_osc_i
        set ac_osc_j to ac_osc_body_start
        set ac_osc_body_end to ac_osc_count
        set ac_osc_stop to ac_osc_count
        set ac_osc_term to "none"
        set ac_osc_oversize to no
        set ac_osc_resume to ac_osc_body_start + OSC_MAX_BODY
        while ac_osc_j < ac_osc_count
            set ac_osc_b to ac_osc_source[ac_osc_j]
            if ac_osc_b is BEL_BYTE then
                set ac_osc_body_end to ac_osc_j
                set ac_osc_stop to ac_osc_j + 1
                set ac_osc_term to "bel"
                break
            else if ac_osc_b is ESC_BYTE then
                if ac_osc_j + 1 < ac_osc_count then
                    if ac_osc_source[ac_osc_j + 1] is BACKSLASH_BYTE then
                        set ac_osc_body_end to ac_osc_j
                        set ac_osc_stop to ac_osc_j + 2
                        set ac_osc_term to "st"
                        break
                    end
                end
                if ac_osc_j - ac_osc_body_start >= OSC_MAX_BODY then
                    set ac_osc_oversize to yes
                    break
                end
                set ac_osc_j to ac_osc_j + 1
            else if ac_osc_b is CAN_BYTE or ac_osc_b is SUB_BYTE then
                set ac_osc_body_end to ac_osc_j
                set ac_osc_stop to ac_osc_j + 1
                set ac_osc_term to "abort"
                break
            else if ac_osc_b >= 128 then
                set ac_osc_span to _ac_span(ac_osc_source, ac_osc_j)
                if ac_osc_span > 1 then
                    set ac_osc_code to _ac_code_at(ac_osc_source, ac_osc_j)
                    if ac_osc_code is C1_ST_BYTE then
                        set ac_osc_body_end to ac_osc_j
                        set ac_osc_stop to ac_osc_j + ac_osc_span
                        set ac_osc_term to "st"
                        break
                    end
                    if ac_osc_j - ac_osc_body_start >= OSC_MAX_BODY then
                        set ac_osc_oversize to yes
                        break
                    end
                    if ac_osc_j + ac_osc_span - ac_osc_body_start > OSC_MAX_BODY then
                        // The scalar straddles OSC_MAX_BODY; resume only after
                        // the complete scalar so no continuation byte can be
                        // misread as a control introducer.
                        set ac_osc_resume to ac_osc_j + ac_osc_span
                        set ac_osc_oversize to yes
                        break
                    end
                    set ac_osc_j to ac_osc_j + ac_osc_span
                else
                    if ac_osc_b is C1_ST_BYTE then
                        set ac_osc_body_end to ac_osc_j
                        set ac_osc_stop to ac_osc_j + 1
                        set ac_osc_term to "st"
                        break
                    end
                    if ac_osc_j - ac_osc_body_start >= OSC_MAX_BODY then
                        set ac_osc_oversize to yes
                        break
                    end
                    set ac_osc_j to ac_osc_j + 1
                end
            else
                if ac_osc_j - ac_osc_body_start >= OSC_MAX_BODY then
                    set ac_osc_oversize to yes
                    break
                end
                set ac_osc_j to ac_osc_j + 1
            end
        end
        if ac_osc_oversize then
            if ac_osc_resume <= ac_osc_start then
                set ac_osc_resume to ac_osc_start + 1
            end
            if ac_osc_resume > ac_osc_count then
                set ac_osc_resume to ac_osc_count
            end
            give back {command: -1, stop: ac_osc_resume, allowed: no, osc8_ok: no, open: no, oversize: yes}
        end
        if ac_osc_term is "abort" then
            if ac_osc_stop <= ac_osc_start then
                set ac_osc_stop to ac_osc_start + 1
            end
            give back {command: -1, stop: ac_osc_stop, allowed: no, osc8_ok: no, open: no, oversize: no}
        end
        if ac_osc_stop <= ac_osc_start then
            set ac_osc_stop to ac_osc_start + 1
        end
        if ac_osc_command < 0 then
            give back {command: -1, stop: ac_osc_stop, allowed: no, osc8_ok: no, open: no, oversize: no}
        end
        // Command number may carry leading zeros; normalize returned command
        // numerically while preserving the original bytes when allowed.
        set ac_osc_allowed to no
        set ac_osc8_ok to no
        set ac_osc8_open to no
        if ac_osc_command is 0 or ac_osc_command is 2 then
            // Optional single ';' introduces the title body; a bare command
            // terminated immediately is an empty title.
            if ac_osc_body_start >= ac_osc_body_end then
                set ac_osc_allowed to yes
            else if ac_osc_source[ac_osc_body_start] is 59 then
                if _ac_osc_body_safe(ac_osc_source, ac_osc_body_start + 1, ac_osc_body_end) then
                    set ac_osc_allowed to yes
                end
            end
        else if ac_osc_command is 8 then
            // Strict OSC 8 grammar: 8 ; params ; URI
            if ac_osc_body_start < ac_osc_body_end then
                if ac_osc_source[ac_osc_body_start] is 59 then
                    set ac_osc_second to -1
                    set ac_osc_k to ac_osc_body_start + 1
                    while ac_osc_k < ac_osc_body_end
                        if ac_osc_source[ac_osc_k] is 59 then
                            set ac_osc_second to ac_osc_k
                            break
                        end
                        set ac_osc_k to ac_osc_k + 1
                    end
                    if ac_osc_second >= 0 then
                        if _ac_osc_body_safe(ac_osc_source, ac_osc_body_start + 1, ac_osc_body_end) then
                            if _ac_osc8_uri_allowed(ac_osc_source, ac_osc_second + 1, ac_osc_body_end) then
                                set ac_osc8_ok to yes
                                set ac_osc_allowed to yes
                                if ac_osc_second + 1 < ac_osc_body_end then
                                    set ac_osc8_open to yes
                                end
                            end
                        end
                    end
                end
            end
        end
        if ac_osc_command is 0 or ac_osc_command is 2 or ac_osc_command is 8 then
            if ac_osc_allowed is not yes then
                set ac_osc_command to -1
            end
        else
            set ac_osc_allowed to no
        end
        give back {command: ac_osc_command, stop: ac_osc_stop, allowed: ac_osc_allowed, osc8_ok: ac_osc8_ok, open: ac_osc8_open, oversize: no}
    end

    // True when an OSC 8 hyperlink (non-empty URI) is left open. This walks
    // the same unified OSC parser the sanitizer uses, so leading-zero command
    // forms such as "0008" and C1-introduced OSC 8 track identically.
    to _ac_osc8_open(ac_o8_text)
        set ac_o8_source to bytes.from_text(ac_o8_text)
        set ac_o8_count to length(ac_o8_source)
        set ac_o8_index to 0
        set ac_o8_open to no
        while ac_o8_index < ac_o8_count
            set ac_o8_byte to ac_o8_source[ac_o8_index]
            set ac_o8_start to -1
            if ac_o8_byte is ESC_BYTE then
                if ac_o8_index + 1 < ac_o8_count then
                    if ac_o8_source[ac_o8_index + 1] is OSC8_START_BYTE then
                        set ac_o8_start to ac_o8_index + 2
                    end
                end
            else if ac_o8_byte is C1_LEAD_BYTE then
                // C1 OSC is U+009D, encoded as the two-byte UTF-8 sequence
                // C2 9D, not a bare continuation byte.
                if ac_o8_index + 1 < ac_o8_count then
                    if ac_o8_source[ac_o8_index + 1] is C1_OSC_BYTE then
                        set ac_o8_start to ac_o8_index + 2
                    end
                end
            else if ac_o8_byte is C1_OSC_BYTE and _ac_is_continuation_byte(ac_o8_source, ac_o8_index) is no then
                // Raw single-byte C1 OSC introducer (outside UTF-8 scalars).
                set ac_o8_start to ac_o8_index + 1
            end
            if ac_o8_start >= 0 then
                if ac_o8_start >= ac_o8_count then
                    set ac_o8_index to ac_o8_count
                else
                    set ac_o8_part to _ac_osc_scan(ac_o8_source, ac_o8_start, ac_o8_count)
                    // Only a well-formed OSC 8 command updates hyperlink state;
                    // unrelated OSC strings are skipped verbatim.
                    if ac_o8_part.osc8_ok is yes then
                        set ac_o8_open to ac_o8_part.open
                    end
                    if ac_o8_part.stop > ac_o8_index then
                        set ac_o8_index to ac_o8_part.stop
                    else
                        set ac_o8_index to ac_o8_index + 1
                    end
                end
            else
                set ac_o8_index to ac_o8_index + 1
            end
        end
        give back ac_o8_open
    end

    to _ac_csi_scan(ac_cs_source, ac_cs_start, ac_cs_count)
        set ac_cs_i to ac_cs_start
        set ac_cs_len to 0
        set ac_cs_params to 1
        set ac_cs_bounded to yes
        if ac_cs_i < ac_cs_count then
            if ac_cs_source[ac_cs_i] is 91 then
                set ac_cs_i to ac_cs_i + 1
                set ac_cs_len to ac_cs_len + 1
            end
        end
        set ac_cs_private to no
        set ac_cs_sgr_safe to yes
        set ac_cs_intermediate to no
        while ac_cs_i < ac_cs_count
            set ac_cs_b to ac_cs_source[ac_cs_i]
            if ac_cs_b >= 64 and ac_cs_b <= 126 then
                set ac_cs_len to ac_cs_len + 1
                if ac_cs_len > CSI_MAX_BYTES or ac_cs_params > CSI_MAX_PARAMS then
                    set ac_cs_bounded to no
                    set ac_cs_sgr_safe to no
                end
                give back {stop: ac_cs_i + 1, private: ac_cs_private, final: ac_cs_b, complete: yes, sgr_safe: ac_cs_sgr_safe, intermediate: ac_cs_intermediate, bounded: ac_cs_bounded}
            end
            if ac_cs_b < 32 or ac_cs_b > 63 then
                // Malformed CSI interrupted by a control or non-parameter
                // byte: consume the introducer and collected bytes so the
                // following bytes cannot complete a destructive sequence.
                give back {stop: ac_cs_i, private: yes, final: -1, complete: yes, sgr_safe: no, intermediate: no, bounded: ac_cs_bounded}
            end
            set ac_cs_len to ac_cs_len + 1
            if ac_cs_len > CSI_MAX_BYTES then
                set ac_cs_bounded to no
                set ac_cs_sgr_safe to no
            end
            if ac_cs_b is 59 or ac_cs_b is 58 then
                set ac_cs_params to ac_cs_params + 1
                if ac_cs_params > CSI_MAX_PARAMS then
                    set ac_cs_bounded to no
                    set ac_cs_sgr_safe to no
                end
            end
            if ac_cs_b >= 60 and ac_cs_b <= 63 then
                set ac_cs_private to yes
                set ac_cs_sgr_safe to no
            else if ac_cs_b >= 32 and ac_cs_b <= 47 then
                set ac_cs_intermediate to yes
                set ac_cs_sgr_safe to no
            else if ac_cs_b is not 48 and ac_cs_b is not 59 and ac_cs_b is not 58 and (ac_cs_b < 48 or ac_cs_b > 57) then
                set ac_cs_sgr_safe to no
            end
            set ac_cs_i to ac_cs_i + 1
        end
        give back {stop: ac_cs_start, private: ac_cs_private, final: -1, complete: no, sgr_safe: no, intermediate: ac_cs_intermediate, bounded: ac_cs_bounded}
    end

    to _ac_csi_is_allowed(ac_cp_scan)
        if ac_cp_scan.complete is not yes then
            give back no
        end
        if ac_cp_scan.private is yes then
            give back no
        end
        if ac_cp_scan.intermediate is yes then
            give back no
        end
        if ac_cp_scan.sgr_safe is not yes then
            give back no
        end
        // Explicit byte/parameter budget verdict (defence in depth: the
        // scanner also clears sgr_safe when a budget is exceeded).
        if ac_cp_scan.bounded is not yes then
            give back no
        end
        if ac_cp_scan.final is 109 then
            give back yes
        end
        give back no
    end

    to _ac_string_stop(ac_ss_source, ac_ss_start, ac_ss_count)
        set ac_ss_i to ac_ss_start
        while ac_ss_i < ac_ss_count
            set ac_ss_b to ac_ss_source[ac_ss_i]
            if ac_ss_b is ESC_BYTE then
                if ac_ss_i + 1 < ac_ss_count then
                    if ac_ss_source[ac_ss_i + 1] is BACKSLASH_BYTE then
                        give back ac_ss_i + 2
                    end
                end
                set ac_ss_i to ac_ss_i + 1
            else if ac_ss_b is CAN_BYTE or ac_ss_b is SUB_BYTE then
                give back ac_ss_i + 1
            else if ac_ss_b >= 128 then
                set ac_ss_span to _ac_span(ac_ss_source, ac_ss_i)
                if ac_ss_span > 1 then
                    set ac_ss_code to _ac_code_at(ac_ss_source, ac_ss_i)
                    if ac_ss_code is C1_ST_BYTE then
                        give back ac_ss_i + ac_ss_span
                    end
                    set ac_ss_i to ac_ss_i + ac_ss_span
                else
                    if ac_ss_b is C1_ST_BYTE then
                        give back ac_ss_i + 1
                    end
                    set ac_ss_i to ac_ss_i + 1
                end
            else
                set ac_ss_i to ac_ss_i + 1
            end
        end
        give back ac_ss_count
    end

    // Caller-text byte allowlist for plain ASCII bytes: printable ASCII
    // (0x20..0x7E) plus the two documented safe whitespace controls TAB
    // (0x09) and LF (0x0A). Every other C0 control (NUL, BEL, BS, CR, ESC,
    // SO/SI, VT, FF, ...) and DEL (0x7F) is stripped. Bytes >= 0x80 are
    // validated as complete UTF-8 scalars by the caller before being emitted;
    // they are never blindly trusted by this ASCII predicate.
    to _ac_text_byte_safe(ac_tb_byte)
        if ac_tb_byte is 9 or ac_tb_byte is 10 then
            give back yes
        end
        if ac_tb_byte >= 32 and ac_tb_byte <= 126 then
            give back yes
        end
        give back no
    end

    to _ac_sanitize_caller_text(ac_sc_text, ac_sc_allow_osc)
        set ac_sc_source to bytes.from_text(ac_sc_text)
        set ac_sc_count to length(ac_sc_source)
        set ac_sc_out to []
        set ac_sc_index to 0
        while ac_sc_index < ac_sc_count
            set ac_sc_byte to ac_sc_source[ac_sc_index]
            set ac_sc_handled to no
            if ac_sc_byte is ESC_BYTE then
                if ac_sc_index + 1 < ac_sc_count then
                    set ac_sc_next to ac_sc_source[ac_sc_index + 1]
                    if ac_sc_next is 93 then
                        // ESC ] OSC. Terminal state escapes (titles/links)
                        // are default-denied; callers opt in explicitly.
                        set ac_sc_scan to _ac_osc_scan(ac_sc_source, ac_sc_index + 2, ac_sc_count)
                        if ac_sc_allow_osc is yes and ac_sc_scan.allowed is yes then
                            set ac_sc_j to ac_sc_index
                            while ac_sc_j < ac_sc_scan.stop
                                append("ac_sc_out", ac_sc_source[ac_sc_j])
                                set ac_sc_j to ac_sc_j + 1
                            end
                        end
                        set ac_sc_index to ac_sc_scan.stop
                        set ac_sc_handled to yes
                    else if ac_sc_next is 91 then
                        // ESC [ CSI
                        set ac_sc_scan to _ac_csi_scan(ac_sc_source, ac_sc_index + 2, ac_sc_count)
                        if ac_sc_scan.complete is yes then
                            if _ac_csi_is_allowed(ac_sc_scan) then
                                set ac_sc_j to ac_sc_index
                                while ac_sc_j < ac_sc_scan.stop
                                    append("ac_sc_out", ac_sc_source[ac_sc_j])
                                    set ac_sc_j to ac_sc_j + 1
                                end
                            end
                            set ac_sc_index to ac_sc_scan.stop
                        else
                            // A truncated CSI at end of input is dropped as a
                            // whole instead of leaking its parameter bytes as
                            // visible text ("ESC [31" must not become "[31").
                            set ac_sc_index to ac_sc_count
                        end
                        set ac_sc_handled to yes
                    else if ac_sc_next is 80 or ac_sc_next is 88 or ac_sc_next is 94 or ac_sc_next is 95 then
                        // ESC P (DCS), ESC X (SOS), ESC ^ (PM), ESC _ (APC)
                        set ac_sc_index to _ac_string_stop(ac_sc_source, ac_sc_index + 2, ac_sc_count)
                        set ac_sc_handled to yes
                    else if ac_sc_next is 92 then
                        // Lone ST (ESC backslash)
                        set ac_sc_index to ac_sc_index + 2
                        set ac_sc_handled to yes
                    else if ac_sc_next is 79 then
                        // ESC O (7-bit SS3): consume one optional final byte
                        // in 0x30..0x7e, matching strip_ansi's SCAN_SS3 state.
                        set ac_sc_index to ac_sc_index + 2
                        if ac_sc_index < ac_sc_count then
                            if ac_sc_source[ac_sc_index] >= 48 and ac_sc_source[ac_sc_index] <= 126 then
                                set ac_sc_index to ac_sc_index + 1
                            end
                        end
                        set ac_sc_handled to yes
                    else if ac_sc_next >= 32 and ac_sc_next <= 47 then
                        // ESC intermediates followed by a final byte.
                        set ac_sc_j to ac_sc_index + 1
                        while ac_sc_j < ac_sc_count
                            if ac_sc_source[ac_sc_j] >= 32 and ac_sc_source[ac_sc_j] <= 47 then
                                set ac_sc_j to ac_sc_j + 1
                            else
                                break
                            end
                        end
                        if ac_sc_j < ac_sc_count then
                            if ac_sc_source[ac_sc_j] >= 48 and ac_sc_source[ac_sc_j] <= 126 then
                                set ac_sc_index to ac_sc_j + 1
                                set ac_sc_handled to yes
                            else
                                // Malformed ESC intermediate sequence interrupted
                                // by a control byte: drop the introducer and
                                // intermediates, leaving the following byte to
                                // be processed as ordinary text.
                                set ac_sc_index to ac_sc_j
                                set ac_sc_handled to yes
                            end
                        else
                            // Truncated ESC intermediate at EOF is dropped
                            // whole rather than leaking its intermediate bytes.
                            set ac_sc_index to ac_sc_count
                            set ac_sc_handled to yes
                        end
                    else if ac_sc_next >= 48 and ac_sc_next <= 126 then
                        // Any other complete ESC Fe/Fs/Fp/Fn sequence (RIS,
                        // save/restore cursor, charset shift, index, ...).
                        set ac_sc_index to ac_sc_index + 2
                        set ac_sc_handled to yes
                    else if ac_sc_next is ESC_BYTE then
                        // Drop a duplicate introducer; the next ESC is
                        // processed normally on the following iteration.
                        set ac_sc_index to ac_sc_index + 1
                        set ac_sc_handled to yes
                    else
                        // ESC followed by an invalid control byte: strip ESC
                        // and leave the following byte in place.
                        set ac_sc_index to ac_sc_index + 1
                        set ac_sc_handled to yes
                    end
                end
            else if ac_sc_byte is C1_LEAD_BYTE and ac_sc_index + 1 < ac_sc_count then
                set ac_sc_next to ac_sc_source[ac_sc_index + 1]
                if ac_sc_next >= C1_MIN_BYTE and ac_sc_next <= C1_MAX_BYTE then
                    if ac_sc_next is C1_OSC_BYTE then
                        set ac_sc_scan to _ac_osc_scan(ac_sc_source, ac_sc_index + 2, ac_sc_count)
                        if ac_sc_allow_osc is yes and ac_sc_scan.allowed is yes then
                            set ac_sc_j to ac_sc_index
                            while ac_sc_j < ac_sc_scan.stop
                                append("ac_sc_out", ac_sc_source[ac_sc_j])
                                set ac_sc_j to ac_sc_j + 1
                            end
                        end
                        set ac_sc_index to ac_sc_scan.stop
                        set ac_sc_handled to yes
                    else if ac_sc_next is C1_CSI_BYTE then
                        set ac_sc_scan to _ac_csi_scan(ac_sc_source, ac_sc_index + 2, ac_sc_count)
                        if ac_sc_scan.complete is yes then
                            if _ac_csi_is_allowed(ac_sc_scan) then
                                set ac_sc_j to ac_sc_index
                                while ac_sc_j < ac_sc_scan.stop
                                    append("ac_sc_out", ac_sc_source[ac_sc_j])
                                    set ac_sc_j to ac_sc_j + 1
                                end
                            end
                            set ac_sc_index to ac_sc_scan.stop
                        else
                            // Malformed/incomplete C1 CSI: drop the whole
                            // truncated tail.
                            set ac_sc_index to ac_sc_count
                        end
                        set ac_sc_handled to yes
                    else if ac_sc_next is C1_SS3_BYTE then
                        // C1 SS3 consumes one following final byte when
                        // present, matching strip_ansi's SS3 scanner.
                        set ac_sc_index to ac_sc_index + 2
                        if ac_sc_index < ac_sc_count then
                            if ac_sc_source[ac_sc_index] >= 48 and ac_sc_source[ac_sc_index] <= 126 then
                                set ac_sc_index to ac_sc_index + 1
                            end
                        end
                        set ac_sc_handled to yes
                    else if ac_sc_next is C1_DCS_BYTE or ac_sc_next is C1_SOS_BYTE or ac_sc_next is C1_PM_BYTE or ac_sc_next is C1_APC_BYTE then
                        // C1 DCS/SOS/PM/APC strings terminate at ST/CAN/SUB.
                        set ac_sc_index to _ac_string_stop(ac_sc_source, ac_sc_index + 2, ac_sc_count)
                        set ac_sc_handled to yes
                    else
                        // All other C1 controls (including standalone ST,
                        // NEL, IND, RIS-like controls) are not allowed.
                        set ac_sc_index to ac_sc_index + 2
                        set ac_sc_handled to yes
                    end
                end
            else if ac_sc_byte >= 128 and ac_sc_byte <= 159 and _ac_is_continuation_byte(ac_sc_source, ac_sc_index) is no then
                // Raw C1 bytes are invalid UTF-8 starts but must still be
                // interpreted as C1 controls (never re-emitted raw). Their
                // payload is consumed identically to the C2-encoded forms;
                // raw controls themselves are always dropped. Continuation
                // bytes of a UTF-8 scalar are never C1 introducers.
                if ac_sc_byte is C1_CSI_BYTE then
                    set ac_sc_scan to _ac_csi_scan(ac_sc_source, ac_sc_index + 1, ac_sc_count)
                    if ac_sc_scan.complete is yes then
                        set ac_sc_index to ac_sc_scan.stop
                    else
                        set ac_sc_index to ac_sc_count
                    end
                else if ac_sc_byte is C1_OSC_BYTE then
                    set ac_sc_scan to _ac_osc_scan(ac_sc_source, ac_sc_index + 1, ac_sc_count)
                    set ac_sc_index to ac_sc_scan.stop
                else if ac_sc_byte is C1_SS3_BYTE then
                    set ac_sc_index to ac_sc_index + 1
                    if ac_sc_index < ac_sc_count then
                        if ac_sc_source[ac_sc_index] >= 48 and ac_sc_source[ac_sc_index] <= 126 then
                            set ac_sc_index to ac_sc_index + 1
                        end
                    end
                else if ac_sc_byte is C1_DCS_BYTE or ac_sc_byte is C1_SOS_BYTE or ac_sc_byte is C1_PM_BYTE or ac_sc_byte is C1_APC_BYTE then
                    set ac_sc_index to _ac_string_stop(ac_sc_source, ac_sc_index + 1, ac_sc_count)
                else
                    set ac_sc_index to ac_sc_index + 1
                end
                set ac_sc_handled to yes
            end
            if not ac_sc_handled then
                if ac_sc_byte >= 128 then
                    // Validate every high byte as a complete UTF-8 scalar.
                    // Invalid/overlong/truncated sequences and raw C1 bytes
                    // are dropped instead of being emitted or crashing
                    // bytes.text().
                    set ac_sc_span to _ac_span(ac_sc_source, ac_sc_index)
                    if ac_sc_span <= 1 then
                        set ac_sc_index to ac_sc_index + 1
                    else
                        set ac_sc_code to _ac_code_at(ac_sc_source, ac_sc_index)
                        if ac_sc_code >= 160 and not _ac_is_unsafe_code(ac_sc_code) then
                            set ac_sc_j to ac_sc_index
                            while ac_sc_j < ac_sc_index + ac_sc_span
                                append("ac_sc_out", ac_sc_source[ac_sc_j])
                                set ac_sc_j to ac_sc_j + 1
                            end
                        end
                        set ac_sc_index to ac_sc_index + ac_sc_span
                    end
                else
                    if _ac_text_byte_safe(ac_sc_byte) then
                        append("ac_sc_out", ac_sc_byte)
                    end
                    set ac_sc_index to ac_sc_index + 1
                end
            end
        end
        give back bytes.text(ac_sc_out)
    end

    to _ac_allow_osc_option(ac_ao_options)
        if ac_ao_options is nothing then
            give back no
        end
        if not is_record(ac_ao_options) then
            _fail("options must be a record")
        end
        give back _is_yes(_field(ac_ao_options, "allow_osc", no))
    end

    to _styled_text(st_prefix, st_text, st_options)
        set st_allow_osc to _ac_allow_osc_option(st_options)
        set st_body to _ac_sanitize_caller_text(st_text, st_allow_osc)
        if _ac_scan_end_mode(st_body) is not SCAN_NORMAL then
            set st_body to st_body + ST_SEQUENCE
        end
        // Close an OSC 8 hyperlink left open by opt-in caller text before the
        // trailing SGR RESET, otherwise the RESET is absorbed into the link
        // and the hyperlink leaks into every following line.
        if st_allow_osc is yes then
            if _ac_osc8_open(st_body) then
                set st_body to st_body + OSC8_CLOSE
            end
        end
        give back st_prefix + st_body + RESET
    end

    to colorize(cfc_cz_value, cfc_cz_color, cfc_cz_options)
        set cfc_cz_text to _require_text(cfc_cz_value, "text")
        set cfc_cz_code to _color_code(cfc_cz_color)
        give back _styled_text(ESC + "[" + cfc_cz_code + "m", cfc_cz_text, cfc_cz_options)
    end

    to style_bold(cfc_sb_value, cfc_sb_options)
        set cfc_sb_text to _require_text(cfc_sb_value, "text")
        give back _styled_text(ESC + "[1m", cfc_sb_text, cfc_sb_options)
    end

    to bold(cfc_bd_value, cfc_bd_options)
        set cfc_bd_text to _require_text(cfc_bd_value, "text")
        give back _styled_text(ESC + "[1m", cfc_bd_text, cfc_bd_options)
    end

    to dim(cfc_dm_value, cfc_dm_options)
        set cfc_dm_text to _require_text(cfc_dm_value, "text")
        give back _styled_text(ESC + "[2m", cfc_dm_text, cfc_dm_options)
    end

    to fg_rgb(cfc_fg_value, cfc_fg_red, cfc_fg_green, cfc_fg_blue, cfc_fg_options)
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
        give back _styled_text(ESC + "[" + cfc_fg_code + "m", cfc_fg_text, cfc_fg_options)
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


    to _ac_fast_strip_leftover_osc(cfc_fl_text)
        // Linear pure-ASCII helper for inputs whose only escape sequences are
        // OSC introducers. Splitting on ESC makes embedded ESC body bytes and
        // ST terminators explicit, and output chunks are joined once so many
        // OSC segments cannot trigger quadratic slicing/concatenation.
        set cfc_fl_parts to text.split(cfc_fl_text, "\u001b")
        set cfc_fl_count to length(cfc_fl_parts)
        set cfc_fl_out to []
        set cfc_fl_state to 0
        set cfc_fl_seen to 0
        set cfc_fl_i to 0
        while cfc_fl_i < cfc_fl_count
            set cfc_fl_part to cfc_fl_parts[cfc_fl_i]
            set cfc_fl_plen to length(cfc_fl_part)
            set cfc_fl_pos to 0
            if cfc_fl_i > 0 then
                if cfc_fl_state is 0 then
                    if cfc_fl_plen < 1 then
                        give back nothing
                    end
                    if text.slice(cfc_fl_part, 0, 1) is not "]" then
                        give back nothing
                    end
                    set cfc_fl_state to 1
                    set cfc_fl_seen to 0
                    set cfc_fl_pos to 1
                    set cfc_fl_digits to 0
                    while cfc_fl_pos < cfc_fl_plen and cfc_fl_digits < OSC_MAX_DIGITS
                        if text.index_of("0123456789", text.slice(cfc_fl_part, cfc_fl_pos, 1)) is nothing then
                            break
                        end
                        set cfc_fl_digits to cfc_fl_digits + 1
                        set cfc_fl_pos to cfc_fl_pos + 1
                    end
                else
                    // Continuation segments start at index 0: the introducer
                    // prefix belongs only to the segment that opened the OSC.
                    set cfc_fl_pos to 0
                    if cfc_fl_plen < 1 then
                        // The split ESC delimiter is itself an OSC body byte
                        // unless the body budget is already exhausted, in
                        // which case fall back to the reference scanner.
                        if cfc_fl_seen >= OSC_MAX_BODY then
                            give back nothing
                        end
                        set cfc_fl_seen to cfc_fl_seen + 1
                    else if text.slice(cfc_fl_part, 0, 1) is "\\" then
                        set cfc_fl_state to 0
                        set cfc_fl_pos to 1
                    else if cfc_fl_seen >= OSC_MAX_BODY then
                        if text.slice(cfc_fl_part, 0, 1) is not "]" then
                            give back nothing
                        end
                        set cfc_fl_state to 1
                        set cfc_fl_seen to 0
                        set cfc_fl_pos to 1
                        set cfc_fl_digits to 0
                        while cfc_fl_pos < cfc_fl_plen and cfc_fl_digits < OSC_MAX_DIGITS
                            if text.index_of("0123456789", text.slice(cfc_fl_part, cfc_fl_pos, 1)) is nothing then
                                break
                            end
                            set cfc_fl_digits to cfc_fl_digits + 1
                            set cfc_fl_pos to cfc_fl_pos + 1
                        end
                    else
                        // Count the split embedded ESC byte against the OSC
                        // body budget just like the reference byte scanner.
                        set cfc_fl_seen to cfc_fl_seen + 1
                    end
                end
            end
            if cfc_fl_state is 0 then
                if cfc_fl_pos < cfc_fl_plen then
                    append("cfc_fl_out", text.slice(cfc_fl_part, cfc_fl_pos, cfc_fl_plen - cfc_fl_pos))
                end
            else
                set cfc_fl_bel to text.index_of(cfc_fl_part, "\u0007")
                if cfc_fl_bel is not nothing then
                    if cfc_fl_bel < cfc_fl_pos then
                        set cfc_fl_bel to nothing
                    end
                end
                if cfc_fl_bel is nothing then
                    set cfc_fl_body_len to cfc_fl_plen - cfc_fl_pos
                else
                    set cfc_fl_body_len to cfc_fl_bel - cfc_fl_pos
                end
                set cfc_fl_budget to OSC_MAX_BODY - cfc_fl_seen
                if cfc_fl_budget < 0 then
                    set cfc_fl_budget to 0
                end
                if cfc_fl_bel is not nothing and cfc_fl_body_len <= cfc_fl_budget then
                    set cfc_fl_seen to cfc_fl_seen + cfc_fl_body_len
                    set cfc_fl_state to 0
                    set cfc_fl_tail_pos to cfc_fl_bel + 1
                    if cfc_fl_tail_pos < cfc_fl_plen then
                        append("cfc_fl_out", text.slice(cfc_fl_part, cfc_fl_tail_pos, cfc_fl_plen - cfc_fl_tail_pos))
                    end
                else if cfc_fl_body_len > cfc_fl_budget then
                    set cfc_fl_seen to OSC_MAX_BODY
                    set cfc_fl_state to 0
                    set cfc_fl_tail_pos to cfc_fl_pos + cfc_fl_budget
                    if cfc_fl_tail_pos < cfc_fl_plen then
                        append("cfc_fl_out", text.slice(cfc_fl_part, cfc_fl_tail_pos, cfc_fl_plen - cfc_fl_tail_pos))
                    end
                else
                    set cfc_fl_seen to cfc_fl_seen + cfc_fl_body_len
                end
            end
            set cfc_fl_i to cfc_fl_i + 1
        end
        set cfc_fl_result to text.join(cfc_fl_out, "")
        // Fail closed to the reference scanner if any unexpected non-printable
        // byte survives; the helper is only valid for plain ASCII text with
        // TAB/LF whitespace allowed through by strip_ansi.
        if regex.is_match(cfc_fl_result, "[^\u0009\u000a\u0020-\u007e]") then
            give back nothing
        end
        give back cfc_fl_result
    end

    // Validate high bytes as complete UTF-8 scalars outside the C1 range.
    // Used to guard every strip_ansi early/fast return so malformed or C1
    // high bytes can never bypass the reference byte scanner's validation
    // and filtering contract. Pure ASCII takes a constant-time regex return,
    // and non-ASCII text is validated in bounded scalar-aligned chunks so
    // megabyte inputs never exceed the host while-loop iteration cap.
    // Validate raw UTF-8 byte lists as complete non-C1 scalars. This is the
    // single byte-level gate used by every strip_ansi early/fast return and
    // is exposed to tests so malformed/overlong/surrogate/out-of-range vectors
    // can be checked even though Redblue text values themselves are UTF-8.
    to _ac_bytes_high_bytes_valid(cfc_bhb_source)
        if not is_list(cfc_bhb_source) then
            give back no
        end
        set cfc_bhb_count to length(cfc_bhb_source)
        set cfc_bhb_i to 0
        while cfc_bhb_i < cfc_bhb_count
            set cfc_bhb_b to cfc_bhb_source[cfc_bhb_i]
            if not is_number(cfc_bhb_b) then
                give back no
            end
            if cfc_bhb_b < 0 or cfc_bhb_b > 255 then
                give back no
            end
            if cfc_bhb_b >= 128 then
                if cfc_bhb_b <= 159 then
                    give back no
                end
                set cfc_bhb_span to _ac_span(cfc_bhb_source, cfc_bhb_i)
                if cfc_bhb_span <= 1 then
                    give back no
                end
                set cfc_bhb_code to _ac_code_at(cfc_bhb_source, cfc_bhb_i)
                if cfc_bhb_code < 160 then
                    give back no
                end
                set cfc_bhb_i to cfc_bhb_i + cfc_bhb_span
            else
                set cfc_bhb_i to cfc_bhb_i + 1
            end
        end
        give back yes
    end

    to _ac_text_chunk_high_bytes_valid(cfc_tcb_text)
        give back _ac_bytes_high_bytes_valid(bytes.from_text(cfc_tcb_text))
    end

    to _ac_text_high_bytes_valid(cfc_thbv_text)
        if not is_text(cfc_thbv_text) then
            give back no
        end
        if not regex.is_match(cfc_thbv_text, "[^\\u0000-\\u007f]") then
            give back yes
        end
        set cfc_thbv_len to length(cfc_thbv_text)
        set cfc_thbv_base to 0
        while cfc_thbv_base < cfc_thbv_len
            set cfc_thbv_end to cfc_thbv_base + 100000
            if cfc_thbv_end > cfc_thbv_len then
                set cfc_thbv_end to cfc_thbv_len
            end
            set cfc_thbv_chunk to text.slice(cfc_thbv_text, cfc_thbv_base, cfc_thbv_end - cfc_thbv_base)
            if _ac_text_chunk_high_bytes_valid(cfc_thbv_chunk) is not yes then
                give back no
            end
            set cfc_thbv_base to cfc_thbv_end
        end
        give back yes
    end

    to _ac_strip_ansi_mode(cfc_sa_value, cfc_sa_keep_cr)
        set cfc_sa_text to _require_text(cfc_sa_value, "text")
        if text.index_of(cfc_sa_text, "\u001b") is nothing then
            if not regex.is_match(cfc_sa_text, C1_CHAR_PATTERN) then
                if not regex.is_match(cfc_sa_text, PLAIN_CONTROL_STRIP_PATTERN) then
                    if _ac_text_high_bytes_valid(cfc_sa_text) is yes then
                        give back cfc_sa_text
                    end
                end
            end
        end
        // Native-regex fast path handles valid text without C1 controls or
        // banned C0/DEL bytes; OSC sequences are matched only within the
        // bounded body or handed to the bounded leftover helper, and anything
        // else falls back to the validated byte scanner below so invariants
        // match the styled caller-text sanitizer exactly.
        if length(cfc_sa_text) >= FAST_PATH_MIN then
            if not regex.is_match(cfc_sa_text, FAST_PATH_UNSAFE_PATTERN) and not regex.is_match(cfc_sa_text, OVERSIZED_CSI_FAST_PATTERN) then
                set cfc_sa_fast to regex.replace(cfc_sa_text, ANSI_FAST_PATTERN, "")
                if text.index_of(cfc_sa_fast, "\u001b") is nothing and not regex.is_match(cfc_sa_fast, C1_CHAR_PATTERN) and _ac_text_high_bytes_valid(cfc_sa_fast) is yes then
                    give back cfc_sa_fast
                end
                // Leftover ESC introducers are OSC sequences that were too
                // large or contained ESC bytes the bounded regex alternative
                // deliberately skipped. Handle pure-ASCII pure-OSC leftovers
                // linearly on the original text; anything else falls through
                // to the reference byte scanner below for exact parity.
                if not regex.is_match(cfc_sa_text, "[^\u0000-\u007f]") then
                    if text.index_of(cfc_sa_text, "\u001b]") is not nothing then
                        set cfc_sa_leftover to _ac_fast_strip_leftover_osc(cfc_sa_text)
                        if cfc_sa_leftover is not nothing and _ac_text_high_bytes_valid(cfc_sa_leftover) is yes then
                            give back cfc_sa_leftover
                        end
                    end
                end
            end
        end
        set cfc_sa_source to bytes.from_text(cfc_sa_text)
        set cfc_sa_count to length(cfc_sa_source)
        set cfc_sa_out to []
        set cfc_sa_index to 0
        set cfc_sa_mode to SCAN_NORMAL
        set cfc_sa_allow_bel to no
        set cfc_sa_prefixing to no
        set cfc_sa_osc_bound to no
        set cfc_sa_osc_seen to 0
        while cfc_sa_index < cfc_sa_count
            set cfc_sa_byte to cfc_sa_source[cfc_sa_index]
            if cfc_sa_mode is SCAN_NORMAL then
                if cfc_sa_byte is ESC_BYTE then
                    set cfc_sa_mode to SCAN_ESC
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte is C1_LEAD_BYTE and cfc_sa_index + 1 < cfc_sa_count then
                    set cfc_sa_next to cfc_sa_source[cfc_sa_index + 1]
                    if cfc_sa_next < C1_MIN_BYTE or cfc_sa_next > C1_MAX_BYTE then
                        // C2 followed by a non-C1 scalar is ordinary valid UTF-8
                        // (for example U+00A0 NBSP); fall through to validation.
                        set cfc_sa_span to _ac_span(cfc_sa_source, cfc_sa_index)
                        if cfc_sa_span > 1 then
                            set cfc_sa_code to _ac_code_at(cfc_sa_source, cfc_sa_index)
                            if cfc_sa_code >= 160 then
                                set cfc_sa_j to cfc_sa_index
                                while cfc_sa_j < cfc_sa_index + cfc_sa_span
                                    append("cfc_sa_out", cfc_sa_source[cfc_sa_j])
                                    set cfc_sa_j to cfc_sa_j + 1
                                end
                            end
                            set cfc_sa_index to cfc_sa_index + cfc_sa_span
                        else
                            set cfc_sa_index to cfc_sa_index + 1
                        end
                    else if cfc_sa_next is C1_CSI_BYTE then
                        set cfc_sa_mode to SCAN_CSI
                        set cfc_sa_prefixing to yes
                        set cfc_sa_index to cfc_sa_index + 2
                    else if cfc_sa_next is C1_OSC_BYTE then
                        set cfc_sa_mode to SCAN_STRING
                        set cfc_sa_allow_bel to yes
                        set cfc_sa_osc_bound to yes
                        set cfc_sa_osc_seen to 0
                        set cfc_sa_prefix_digits to 0
                        set cfc_sa_index to cfc_sa_index + 2
                        while cfc_sa_index < cfc_sa_count and cfc_sa_prefix_digits < OSC_MAX_DIGITS
                            if cfc_sa_source[cfc_sa_index] >= 48 and cfc_sa_source[cfc_sa_index] <= 57 then
                                set cfc_sa_prefix_digits to cfc_sa_prefix_digits + 1
                                set cfc_sa_index to cfc_sa_index + 1
                            else
                                break
                            end
                        end
                    else if cfc_sa_next is C1_DCS_BYTE or cfc_sa_next is C1_SOS_BYTE or cfc_sa_next is C1_PM_BYTE or cfc_sa_next is C1_APC_BYTE then
                        set cfc_sa_mode to SCAN_STRING
                        set cfc_sa_allow_bel to no
                        set cfc_sa_osc_bound to no
                        set cfc_sa_index to cfc_sa_index + 2
                    else if cfc_sa_next is C1_SS3_BYTE then
                        set cfc_sa_mode to SCAN_SS3
                        set cfc_sa_index to cfc_sa_index + 2
                    else
                        set cfc_sa_mode to SCAN_NORMAL
                        set cfc_sa_index to cfc_sa_index + 2
                    end
                else if cfc_sa_byte >= 128 and cfc_sa_byte <= 159 and _ac_is_continuation_byte(cfc_sa_source, cfc_sa_index) is no then
                    // Raw C1 byte: treat as its control meaning and drop.
                    // Continuation bytes of a UTF-8 scalar are never C1
                    // introducers.
                    if cfc_sa_byte is C1_CSI_BYTE then
                        set cfc_sa_mode to SCAN_CSI
                        set cfc_sa_prefixing to yes
                        set cfc_sa_index to cfc_sa_index + 1
                    else if cfc_sa_byte is C1_OSC_BYTE then
                        set cfc_sa_mode to SCAN_STRING
                        set cfc_sa_allow_bel to yes
                        set cfc_sa_osc_bound to yes
                        set cfc_sa_osc_seen to 0
                        set cfc_sa_prefix_digits to 0
                        set cfc_sa_index to cfc_sa_index + 1
                        while cfc_sa_index < cfc_sa_count and cfc_sa_prefix_digits < OSC_MAX_DIGITS
                            if cfc_sa_source[cfc_sa_index] >= 48 and cfc_sa_source[cfc_sa_index] <= 57 then
                                set cfc_sa_prefix_digits to cfc_sa_prefix_digits + 1
                                set cfc_sa_index to cfc_sa_index + 1
                            else
                                break
                            end
                        end
                    else if cfc_sa_byte is C1_DCS_BYTE or cfc_sa_byte is C1_SOS_BYTE or cfc_sa_byte is C1_PM_BYTE or cfc_sa_byte is C1_APC_BYTE then
                        set cfc_sa_mode to SCAN_STRING
                        set cfc_sa_allow_bel to no
                        set cfc_sa_osc_bound to no
                        set cfc_sa_index to cfc_sa_index + 1
                    else if cfc_sa_byte is C1_SS3_BYTE then
                        set cfc_sa_mode to SCAN_SS3
                        set cfc_sa_index to cfc_sa_index + 1
                    else
                        set cfc_sa_index to cfc_sa_index + 1
                    end
                else if cfc_sa_byte >= 128 then
                    // Validate every high byte as a complete UTF-8 scalar.
                    // Invalid/overlong/truncated bytes are dropped rather
                    // than emitted or passed to bytes.text().
                    set cfc_sa_span to _ac_span(cfc_sa_source, cfc_sa_index)
                    if cfc_sa_span <= 1 then
                        set cfc_sa_index to cfc_sa_index + 1
                    else
                        set cfc_sa_code to _ac_code_at(cfc_sa_source, cfc_sa_index)
                        if cfc_sa_code >= 160 then
                            set cfc_sa_j to cfc_sa_index
                            while cfc_sa_j < cfc_sa_index + cfc_sa_span
                                append("cfc_sa_out", cfc_sa_source[cfc_sa_j])
                                set cfc_sa_j to cfc_sa_j + 1
                            end
                        end
                        set cfc_sa_index to cfc_sa_index + cfc_sa_span
                    end
                else if cfc_sa_byte is 9 or cfc_sa_byte is 10 then
                    append("cfc_sa_out", cfc_sa_byte)
                    set cfc_sa_index to cfc_sa_index + 1
                else if (cfc_sa_byte is 13 and cfc_sa_keep_cr) then
                    append("cfc_sa_out", cfc_sa_byte)
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte < 32 or cfc_sa_byte is 127 then
                    // Strip C0 controls except TAB/LF, and DEL.
                    set cfc_sa_index to cfc_sa_index + 1
                else
                    append("cfc_sa_out", cfc_sa_byte)
                    set cfc_sa_index to cfc_sa_index + 1
                end
            else if cfc_sa_mode is SCAN_ESC then
                if cfc_sa_byte is 91 then
                    set cfc_sa_mode to SCAN_CSI
                    set cfc_sa_prefixing to yes
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte is 93 then
                    set cfc_sa_mode to SCAN_STRING
                    set cfc_sa_allow_bel to yes
                    set cfc_sa_osc_bound to yes
                    set cfc_sa_osc_seen to 0
                    set cfc_sa_prefix_digits to 0
                    set cfc_sa_index to cfc_sa_index + 1
                    while cfc_sa_index < cfc_sa_count and cfc_sa_prefix_digits < OSC_MAX_DIGITS
                        if cfc_sa_source[cfc_sa_index] >= 48 and cfc_sa_source[cfc_sa_index] <= 57 then
                            set cfc_sa_prefix_digits to cfc_sa_prefix_digits + 1
                            set cfc_sa_index to cfc_sa_index + 1
                        else
                            break
                        end
                    end
                else if cfc_sa_byte is 79 then
                    set cfc_sa_mode to SCAN_SS3
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte is 80 or cfc_sa_byte is 88 or cfc_sa_byte is 94 or cfc_sa_byte is 95 then
                    set cfc_sa_mode to SCAN_STRING
                    set cfc_sa_allow_bel to no
                    set cfc_sa_osc_bound to no
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte >= INTERMEDIATE_MIN_BYTE and cfc_sa_byte <= INTERMEDIATE_MAX_BYTE then
                    set cfc_sa_mode to SCAN_ESC_INTERMEDIATE
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte >= FINAL_MIN_BYTE and cfc_sa_byte <= FINAL_MAX_BYTE then
                    set cfc_sa_mode to SCAN_NORMAL
                    set cfc_sa_index to cfc_sa_index + 1
                else
                    set cfc_sa_mode to SCAN_NORMAL
                end
            else if cfc_sa_mode is SCAN_CSI then
                if cfc_sa_prefixing and contains(CSI_PREFIX_BYTES, cfc_sa_byte) then
                    set cfc_sa_prefixing to no
                    set cfc_sa_index to cfc_sa_index + 1
                else
                    set cfc_sa_prefixing to no
                    if cfc_sa_byte >= CSI_FINAL_MIN_BYTE and cfc_sa_byte <= FINAL_MAX_BYTE then
                        set cfc_sa_mode to SCAN_NORMAL
                        set cfc_sa_index to cfc_sa_index + 1
                    else if cfc_sa_byte < INTERMEDIATE_MIN_BYTE or cfc_sa_byte > CSI_PARAM_MAX_BYTE then
                        set cfc_sa_mode to SCAN_NORMAL
                    else
                        set cfc_sa_index to cfc_sa_index + 1
                    end
                end
            else if cfc_sa_mode is SCAN_STRING then
                if cfc_sa_allow_bel and cfc_sa_byte is BEL_BYTE then
                    set cfc_sa_mode to SCAN_NORMAL
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte is CAN_BYTE or cfc_sa_byte is SUB_BYTE then
                    // CAN/SUB abort the string and are C0 controls, so they
                    // are dropped before resuming normal scanning.
                    set cfc_sa_mode to SCAN_NORMAL
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte is ESC_BYTE then
                    if cfc_sa_index + 1 < cfc_sa_count then
                        if cfc_sa_source[cfc_sa_index + 1] is BACKSLASH_BYTE then
                            set cfc_sa_mode to SCAN_NORMAL
                            set cfc_sa_index to cfc_sa_index + 2
                        else
                            if cfc_sa_osc_bound then
                                if cfc_sa_osc_seen >= OSC_MAX_BODY then
                                    set cfc_sa_mode to SCAN_NORMAL
                                else
                                    set cfc_sa_osc_seen to cfc_sa_osc_seen + 1
                                    set cfc_sa_index to cfc_sa_index + 1
                                end
                            else
                                set cfc_sa_index to cfc_sa_index + 1
                            end
                        end
                    else
                        if cfc_sa_osc_bound then
                            if cfc_sa_osc_seen >= OSC_MAX_BODY then
                                set cfc_sa_mode to SCAN_NORMAL
                            else
                                set cfc_sa_osc_seen to cfc_sa_osc_seen + 1
                                set cfc_sa_index to cfc_sa_index + 1
                            end
                        else
                            set cfc_sa_index to cfc_sa_index + 1
                        end
                    end
                else if cfc_sa_byte >= 128 then
                    set cfc_sa_span to _ac_span(cfc_sa_source, cfc_sa_index)
                    if cfc_sa_span > 1 then
                        set cfc_sa_code to _ac_code_at(cfc_sa_source, cfc_sa_index)
                        if cfc_sa_code is C1_ST_BYTE then
                            set cfc_sa_mode to SCAN_NORMAL
                            set cfc_sa_index to cfc_sa_index + cfc_sa_span
                        else if cfc_sa_osc_bound then
                            if cfc_sa_osc_seen >= OSC_MAX_BODY then
                                set cfc_sa_mode to SCAN_NORMAL
                            else if cfc_sa_osc_seen + cfc_sa_span > OSC_MAX_BODY then
                                // The scalar straddles OSC_MAX_BODY; drop the
                                // whole scalar and resume normal scanning at
                                // the next valid scalar boundary.
                                set cfc_sa_osc_seen to OSC_MAX_BODY
                                set cfc_sa_index to cfc_sa_index + cfc_sa_span
                                set cfc_sa_mode to SCAN_NORMAL
                            else
                                set cfc_sa_osc_seen to cfc_sa_osc_seen + cfc_sa_span
                                set cfc_sa_index to cfc_sa_index + cfc_sa_span
                            end
                        else
                            set cfc_sa_index to cfc_sa_index + cfc_sa_span
                        end
                    else if cfc_sa_byte is C1_ST_BYTE then
                        set cfc_sa_mode to SCAN_NORMAL
                        set cfc_sa_index to cfc_sa_index + 1
                    else if cfc_sa_osc_bound and cfc_sa_osc_seen >= OSC_MAX_BODY then
                        // Oversized OSC body: drop introducer + prefix + the
                        // first OSC_MAX_BODY bytes, and resume scanning at
                        // this byte instead of jumping to EOF.
                        set cfc_sa_mode to SCAN_NORMAL
                    else
                        if cfc_sa_osc_bound then
                            set cfc_sa_osc_seen to cfc_sa_osc_seen + 1
                        end
                        set cfc_sa_index to cfc_sa_index + 1
                    end
                else if cfc_sa_osc_bound and cfc_sa_osc_seen >= OSC_MAX_BODY then
                    // Oversized OSC body: drop introducer + prefix + the first
                    // OSC_MAX_BODY body bytes, then resume normal scanning at
                    // this byte instead of jumping to EOF.
                    set cfc_sa_mode to SCAN_NORMAL
                else
                    if cfc_sa_osc_bound then
                        set cfc_sa_osc_seen to cfc_sa_osc_seen + 1
                    end
                    set cfc_sa_index to cfc_sa_index + 1
                end
            else if cfc_sa_mode is SCAN_SS3 then
                if cfc_sa_byte >= FINAL_MIN_BYTE and cfc_sa_byte <= FINAL_MAX_BYTE then
                    set cfc_sa_index to cfc_sa_index + 1
                end
                set cfc_sa_mode to SCAN_NORMAL
            else
                if cfc_sa_byte >= INTERMEDIATE_MIN_BYTE and cfc_sa_byte <= INTERMEDIATE_MAX_BYTE then
                    set cfc_sa_index to cfc_sa_index + 1
                else if cfc_sa_byte >= FINAL_MIN_BYTE and cfc_sa_byte <= FINAL_MAX_BYTE then
                    set cfc_sa_mode to SCAN_NORMAL
                    set cfc_sa_index to cfc_sa_index + 1
                else
                    set cfc_sa_mode to SCAN_NORMAL
                end
            end
        end
        give back bytes.text(cfc_sa_out)
    end

    to strip_ansi(cfc_sa_value)
        give back _ac_strip_ansi_mode(cfc_sa_value, no)
    end

    to visible_len(cfc_vl_value)
        give back _ac_display_width(_ac_strip_ansi_mode(cfc_vl_value, yes))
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

    // Hint values must be scalars (text, number or boolean). Collections and
    // other structured values are malformed environment hints: callers ignore
    // them instead of coercing them into text that could enable colour.
    to _env_hint_is_scalar(cfc_ehs_value)
        if cfc_ehs_value is nothing then
            give back yes
        end
        if is_text(cfc_ehs_value) then
            give back yes
        end
        if is_number(cfc_ehs_value) then
            // Non-finite numbers are malformed environment hints: fail
            // closed instead of coercing NaN/Infinity into a force-colour
            // switch or a lower-precedence hint.
            give back _is_finite_number(cfc_ehs_value)
        end
        if cfc_ehs_value is yes or cfc_ehs_value is no then
            give back yes
        end
        give back no
    end

    // Text-only hint lookup used by the positive terminal hints (TERM,
    // COLORTERM, TERM_PROGRAM). A non-text value is malformed and is treated as
    // absent so it can never enable colour on its own (fail closed).
    to _env_hint_text(cfc_eht_environment, cfc_eht_key)
        set cfc_eht_entry to _env_lookup(cfc_eht_environment, cfc_eht_key)
        if not cfc_eht_entry.found then
            give back ""
        end
        if not is_text(cfc_eht_entry.value) then
            give back ""
        end
        give back cfc_eht_entry.value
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
            // Without an exact canonical key, resolve case-insensitive matches
            // only when unambiguous. Multiple spellings such as force_color and
            // Force_Color fail closed instead of depending on record order.
            set cfc_el_match_name to nothing
            set cfc_el_match_count to 0
            for each cfc_el_name in keys(cfc_el_environment)
                if _env_key_is(cfc_el_name, cfc_el_key) then
                    set cfc_el_match_name to cfc_el_name
                    set cfc_el_match_count to cfc_el_match_count + 1
                end
            end
            if cfc_el_match_count is 1 then
                give back {found: yes, value: collections.field(cfc_el_environment, cfc_el_match_name)}
            end
            give back {found: no, value: nothing}
        end
        if is_list(cfc_el_environment) then
            // Lists (including parsed env_file snapshots) must resolve
            // duplicates exactly like records: an exact canonical key wins,
            // otherwise a single unambiguous case-insensitive match resolves,
            // and duplicate/ambiguous keys fail closed independent of order.
            set cfc_el_exact_count to 0
            set cfc_el_exact_value to nothing
            set cfc_el_ci_count to 0
            set cfc_el_ci_value to nothing
            for each cfc_el_entry in cfc_el_environment
                set cfc_el_have_entry to no
                set cfc_el_name to ""
                set cfc_el_value to ""
                if is_record(cfc_el_entry) then
                    if _has_field(cfc_el_entry, "name") then
                        set cfc_el_name to _field(cfc_el_entry, "name", "")
                        set cfc_el_value to _field(cfc_el_entry, "value", "")
                        set cfc_el_have_entry to yes
                    end
                else if is_text(cfc_el_entry) then
                    set cfc_el_equals to text.index_of(cfc_el_entry, "=")
                    if cfc_el_equals is not nothing then
                        set cfc_el_name to text.slice(cfc_el_entry, 0, cfc_el_equals)
                        set cfc_el_value to text.slice(cfc_el_entry, cfc_el_equals + 1, length(cfc_el_entry) - cfc_el_equals - 1)
                        set cfc_el_have_entry to yes
                    end
                end
                if cfc_el_have_entry then
                    if is_text(cfc_el_name) and cfc_el_name is cfc_el_key then
                        set cfc_el_exact_count to cfc_el_exact_count + 1
                        set cfc_el_exact_value to cfc_el_value
                    else if _env_key_is(cfc_el_name, cfc_el_key) then
                        set cfc_el_ci_count to cfc_el_ci_count + 1
                        set cfc_el_ci_value to cfc_el_value
                    end
                end
            end
            if cfc_el_exact_count is 1 then
                give back {found: yes, value: cfc_el_exact_value}
            end
            if cfc_el_exact_count > 1 then
                give back {found: no, value: nothing}
            end
            if cfc_el_ci_count is 1 then
                give back {found: yes, value: cfc_el_ci_value}
            end
            give back {found: no, value: nothing}
        end
        _fail("environment must be a record or list")
        give back {found: no, value: nothing}
    end

    to _normalize_environment(cfc_ne_value)
        if is_record(cfc_ne_value) or is_list(cfc_ne_value) then
            give back cfc_ne_value
        end
        _fail("environment must be a record or list")
        give back []
    end

    to _ac_env_text_code_is_safe(cfc_etc_code)
        if cfc_etc_code < 32 then
            give back no
        end
        if cfc_etc_code is 127 then
            give back no
        end
        if cfc_etc_code >= 128 and cfc_etc_code <= 159 then
            give back no
        end
        give back yes
    end

    to _parse_environment_text(cfc_pet_raw)
        set cfc_pet_entries to []
        if not is_text(cfc_pet_raw) then
            give back nothing
        end
        set cfc_pet_bytes to bytes.from_text(cfc_pet_raw)
        if length(cfc_pet_bytes) > ENV_FILE_MAX_BYTES then
            give back nothing
        end
        // Snapshots use a strict NUL-delimited NAME=VALUE grammar. Reject
        // newline/CR bytes up front so a line-oriented or mixed-format file
        // can never be folded into a single forged entry whose value hides
        // NO_COLOR/TERM switches.
        if text.index_of(cfc_pet_raw, "\n") is not nothing or text.index_of(cfc_pet_raw, "\r") is not nothing then
            give back nothing
        end
        // Bound segment count before split so a capped-byte NUL-dense file
        // cannot allocate an unbounded segment/entry list.
        set cfc_pet_nuls to 0
        for each cfc_pet_byte in cfc_pet_bytes
            if cfc_pet_byte is 0 then
                set cfc_pet_nuls to cfc_pet_nuls + 1
                if cfc_pet_nuls > ENV_FILE_MAX_ENTRIES then
                    give back nothing
                end
            end
        end
        if cfc_pet_raw is "" then
            give back cfc_pet_entries
        end
        set cfc_pet_parts to text.split(cfc_pet_raw, "\u0000")
        set cfc_pet_part_index to 0
        set cfc_pet_part_count to length(cfc_pet_parts)
        for each cfc_pet_part in cfc_pet_parts
            set cfc_pet_is_last to no
            if cfc_pet_part_index is cfc_pet_part_count - 1 then
                set cfc_pet_is_last to yes
            end
            if cfc_pet_part is not "" then
                set cfc_pet_equals to text.index_of(cfc_pet_part, "=")
                if cfc_pet_equals is nothing then
                    give back nothing
                end
                if cfc_pet_equals <= 0 then
                    give back nothing
                end
                if length(cfc_pet_entries) >= ENV_FILE_MAX_ENTRIES then
                    give back nothing
                end
                set cfc_pet_name to text.slice(cfc_pet_part, 0, cfc_pet_equals)
                set cfc_pet_value to text.slice(cfc_pet_part, cfc_pet_equals + 1, length(cfc_pet_part) - cfc_pet_equals - 1)
                set cfc_pet_name_scan to 0
                while cfc_pet_name_scan < length(cfc_pet_name)
                    set cfc_pet_name_char to text.slice(cfc_pet_name, cfc_pet_name_scan, 1)
                    set cfc_pet_name_code to _ac_char_code(cfc_pet_name_char)
                    if not _ac_env_text_code_is_safe(cfc_pet_name_code) then
                        give back nothing
                    end
                    if cfc_pet_name_code is 32 then
                        give back nothing
                    end
                    set cfc_pet_name_scan to cfc_pet_name_scan + 1
                end
                set cfc_pet_value_scan to 0
                while cfc_pet_value_scan < length(cfc_pet_value)
                    set cfc_pet_value_char to text.slice(cfc_pet_value, cfc_pet_value_scan, 1)
                    set cfc_pet_value_code to _ac_char_code(cfc_pet_value_char)
                    if cfc_pet_value_code < 32 and cfc_pet_value_code is not 9 then
                        give back nothing
                    end
                    if cfc_pet_value_code is 127 then
                        give back nothing
                    end
                    if cfc_pet_value_code >= 128 and cfc_pet_value_code <= 159 then
                        give back nothing
                    end
                    set cfc_pet_value_scan to cfc_pet_value_scan + 1
                end
                set cfc_pet_entries to push(cfc_pet_entries, {name: cfc_pet_name, value: cfc_pet_value})
            else
                // Only a single trailing NUL terminator may produce an
                // empty final segment; leading or consecutive NULs are
                // malformed mixed snapshots and fail closed.
                if not cfc_pet_is_last then
                    give back nothing
                end
            end
            set cfc_pet_part_index to cfc_pet_part_index + 1
        end
        give back cfc_pet_entries
    end

    // Trusted host process-environment snapshots (/proc/self/environ) are
    // NUL-delimited by the kernel but individual values may legally contain
    // newlines, CR or other control bytes. Parse each NUL-delimited entry
    // independently so an unrelated value can never suppress NO_COLOR,
    // FORCE_COLOR or TERM policy entries. Only structural resource bounds
    // (byte cap, entry cap) fail the whole snapshot closed.
    to _ac_parse_process_environment(cfc_ppe_raw)
        if not is_text(cfc_ppe_raw) then
            give back nothing
        end
        set cfc_ppe_bytes to bytes.from_text(cfc_ppe_raw)
        if length(cfc_ppe_bytes) > ENV_FILE_MAX_BYTES then
            give back nothing
        end
        set cfc_ppe_entries to []
        set cfc_ppe_saw_entry to no
        if cfc_ppe_raw is "" then
            give back cfc_ppe_entries
        end
        set cfc_ppe_nuls to 0
        for each cfc_ppe_byte in cfc_ppe_bytes
            if cfc_ppe_byte is 0 then
                set cfc_ppe_nuls to cfc_ppe_nuls + 1
                if cfc_ppe_nuls > ENV_FILE_MAX_ENTRIES then
                    give back nothing
                end
            end
        end
        for each cfc_ppe_part in text.split(cfc_ppe_raw, "\u0000")
            if cfc_ppe_part is not "" then
                set cfc_ppe_saw_entry to yes
                if length(cfc_ppe_entries) >= ENV_FILE_MAX_ENTRIES then
                    give back nothing
                end
                set cfc_ppe_equals to text.index_of(cfc_ppe_part, "=")
                if cfc_ppe_equals is not nothing then
                    if cfc_ppe_equals > 0 then
                        set cfc_ppe_name to text.slice(cfc_ppe_part, 0, cfc_ppe_equals)
                        set cfc_ppe_value to text.slice(cfc_ppe_part, cfc_ppe_equals + 1, length(cfc_ppe_part) - cfc_ppe_equals - 1)
                        set cfc_ppe_entries to push(cfc_ppe_entries, {name: cfc_ppe_name, value: cfc_ppe_value})
                    end
                end
            end
        end
        // A non-empty snapshot whose every entry is structurally malformed is
        // not a trustworthy empty environment: fail closed instead of letting
        // an unparseable /proc/self/environ snapshot hide NO_COLOR/false-force
        // policy and silently enable colour. Individual malformed entries are
        // still skipped when at least one valid NAME=VALUE entry exists, so an
        // unrelated legal entry cannot suppress policy keys.
        if cfc_ppe_saw_entry is yes and length(cfc_ppe_entries) is 0 then
            give back nothing
        end
        give back cfc_ppe_entries
    end

    to _ac_path_is_safe(cfc_ps_path)
        if not is_text(cfc_ps_path) then
            give back no
        end
        if cfc_ps_path is "" then
            give back no
        end
        set cfc_ps_bytes to bytes.from_text(cfc_ps_path)
        set cfc_ps_count to length(cfc_ps_bytes)
        if cfc_ps_count > ENV_FILE_MAX_PATH_LENGTH then
            give back no
        end
        set cfc_ps_len to length(cfc_ps_path)
        set cfc_ps_index to 0
        while cfc_ps_index < cfc_ps_len
            set cfc_ps_char to text.slice(cfc_ps_path, cfc_ps_index, 1)
            set cfc_ps_code to _ac_char_code(cfc_ps_char)
            // Reject Windows separators, drive-letter colons and NTFS
            // alternate-data-stream colons explicitly. Traversal checks only
            // split on '/', so these must never enter the allowlist path.
            if cfc_ps_code is 92 or cfc_ps_code is 58 then
                give back no
            end
            if _ac_is_unsafe_code(cfc_ps_code) then
                give back no
            end
            set cfc_ps_index to cfc_ps_index + 1
        end
        for each cfc_ps_segment in text.split(cfc_ps_path, "/")
            if cfc_ps_segment is ".." then
                give back no
            end
        end
        give back yes
    end

    to _ac_path_under(cfc_pu_path, cfc_pu_root)
        if not is_text(cfc_pu_path) or not is_text(cfc_pu_root) then
            give back no
        end
        if text.index_of(cfc_pu_path, "\\") is not nothing or text.index_of(cfc_pu_root, "\\") is not nothing then
            give back no
        end
        if text.index_of(cfc_pu_path, ":") is not nothing or text.index_of(cfc_pu_root, ":") is not nothing then
            give back no
        end
        if cfc_pu_root is "/" then
            // Descendants of the filesystem root begin with "/"; avoid
            // building "//" which never matches a canonical absolute path.
            give back text.starts_with(cfc_pu_path, "/")
        end
        if text.starts_with(cfc_pu_root, "/") is not yes then
            give back no
        end
        if cfc_pu_path is cfc_pu_root then
            give back yes
        end
        if text.starts_with(cfc_pu_path, cfc_pu_root + "/") then
            give back yes
        end
        give back no
    end

    to _ac_realpath(cfc_rp_path)
        set cfc_rp_real to nothing
        try
            set cfc_rp_real to to_text(path.realpath(cfc_rp_path))
        catch cfc_rp_error
            set cfc_rp_real to nothing
        end
        if not is_text(cfc_rp_real) or cfc_rp_real is "" then
            give back nothing
        end
        give back cfc_rp_real
    end

    to _ac_cwd_root()
        set cfc_cr_root to nothing
        try
            set cfc_cr_root to to_text(path.realpath("."))
        catch cfc_cr_error
            set cfc_cr_root to nothing
        end
        if not is_text(cfc_cr_root) or cfc_cr_root is "" then
            give back ""
        end
        for each cfc_cr_denied in ENV_FILE_DENIED_ROOTS
            if cfc_cr_denied is "/" then
                // Every absolute path is under "/", so only reject a root
                // working directory there; specific denied roots still apply.
                if cfc_cr_root is "/" then
                    give back ""
                end
            else if _ac_path_under(cfc_cr_root, cfc_cr_denied) then
                give back ""
            end
        end
        // World-writable opt-in roots are never trusted merely because they
        // happen to be the process working directory; callers must still pass
        // allow_tmp_env_file explicitly.
        for each cfc_cr_optin in ENV_FILE_OPT_IN_ROOTS
            if _ac_path_under(cfc_cr_root, cfc_cr_optin) then
                give back ""
            end
            set cfc_cr_optin_real to _ac_realpath(cfc_cr_optin)
            if is_text(cfc_cr_optin_real) and cfc_cr_optin_real is not "" then
                if _ac_path_under(cfc_cr_root, cfc_cr_optin_real) then
                    give back ""
                end
            end
        end
        give back cfc_cr_root
    end

    to _ac_path_is_allowed(cfc_pa_path, cfc_pa_allow_tmp)
        // Specific denied roots always win, even over tmp opt-in.
        for each cfc_pa_denied in ENV_FILE_DENIED_ROOTS
            if cfc_pa_denied is not "/" then
                if _ac_path_under(cfc_pa_path, cfc_pa_denied) then
                    give back no
                end
                set cfc_pa_denied_real to _ac_realpath(cfc_pa_denied)
                if is_text(cfc_pa_denied_real) and cfc_pa_denied_real is not "" then
                    if _ac_path_under(cfc_pa_path, cfc_pa_denied_real) then
                        give back no
                    end
                end
            end
        end
        // Explicitly allowed roots: tmp opt-in roots only with opt-in, then
        // the already-validated working directory.
        if cfc_pa_allow_tmp is yes then
            for each cfc_pa_root in ENV_FILE_OPT_IN_ROOTS
                if _ac_path_under(cfc_pa_path, cfc_pa_root) then
                    give back yes
                end
                set cfc_pa_real to _ac_realpath(cfc_pa_root)
                if is_text(cfc_pa_real) and cfc_pa_real is not "" then
                    if _ac_path_under(cfc_pa_path, cfc_pa_real) then
                        give back yes
                    end
                end
            end
        end
        set cfc_pa_cwd to _ac_cwd_root()
        if cfc_pa_cwd is not "" then
            if _ac_path_under(cfc_pa_path, cfc_pa_cwd) then
                give back yes
            end
        end
        // The root "/" entry provides the catch-all default deny for every
        // absolute path not covered by an explicit allow root above.
        for each cfc_pa_denied in ENV_FILE_DENIED_ROOTS
            if cfc_pa_denied is "/" then
                if _ac_path_under(cfc_pa_path, cfc_pa_denied) then
                    give back no
                end
            end
        end
        give back no
    end

    to _ac_env_basename_has_config_extension(cfc_ec_base)
        set cfc_ec_last_dot to -1
        set cfc_ec_scan to 0
        while cfc_ec_scan < length(cfc_ec_base)
            if text.slice(cfc_ec_base, cfc_ec_scan, 1) is "." then
                set cfc_ec_last_dot to cfc_ec_scan
            end
            set cfc_ec_scan to cfc_ec_scan + 1
        end
        if cfc_ec_last_dot < 0 then
            give back no
        end
        set cfc_ec_ext to text.slice(cfc_ec_base, cfc_ec_last_dot + 1, length(cfc_ec_base) - cfc_ec_last_dot - 1)
        if cfc_ec_ext is "" then
            give back no
        end
        if contains(ENV_FILE_CONFIG_EXTENSIONS, cfc_ec_ext) then
            give back yes
        end
        give back no
    end

    to _ac_env_basename_extension(cfc_ee_base)
        set cfc_ee_last to -1
        set cfc_ee_scan to 0
        while cfc_ee_scan < length(cfc_ee_base)
            if text.slice(cfc_ee_base, cfc_ee_scan, 1) is "." then
                set cfc_ee_last to cfc_ee_scan
            end
            set cfc_ee_scan to cfc_ee_scan + 1
        end
        if cfc_ee_last < 0 then
            give back ""
        end
        give back text.slice(cfc_ee_base, cfc_ee_last + 1, length(cfc_ee_base) - cfc_ee_last - 1)
    end

    to _ac_env_numeric_token_ok(cfc_nt_value)
        // Positive numeric/fraction shape used by generated snapshot names
        // such as 42, 1_2, 0.431_0.276 or slice28_123_456. Any arbitrary word
        // such as dump, token or secret fails closed.
        if cfc_nt_value is "" then
            give back no
        end
        set cfc_nt_has_digit to no
        set cfc_nt_scan to 0
        while cfc_nt_scan < length(cfc_nt_value)
            set cfc_nt_ch to text.slice(cfc_nt_value, cfc_nt_scan, 1)
            set cfc_nt_code to _ac_char_code(cfc_nt_ch)
            if cfc_nt_code >= 48 and cfc_nt_code <= 57 then
                set cfc_nt_has_digit to yes
            else if cfc_nt_code is 45 or cfc_nt_code is 46 or cfc_nt_code is 95 then
                // allowed token separators
            else
                give back no
            end
            set cfc_nt_scan to cfc_nt_scan + 1
        end
        give back cfc_nt_has_digit
    end

    to _ac_env_slice_piece_ok(cfc_sp_value)
        // A slice suffix segment is an unsigned integer or decimal fraction:
        // digits, or digits '.' digits. Repeated/leading/trailing dots fail.
        if cfc_sp_value is "" then
            give back no
        end
        set cfc_sp_dot to -1
        set cfc_sp_scan to 0
        while cfc_sp_scan < length(cfc_sp_value)
            set cfc_sp_code to _ac_char_code(text.slice(cfc_sp_value, cfc_sp_scan, 1))
            if cfc_sp_code >= 48 and cfc_sp_code <= 57 then
                // digit
            else if cfc_sp_code is 46 and cfc_sp_dot < 0 then
                if cfc_sp_scan is 0 or cfc_sp_scan is length(cfc_sp_value) - 1 then
                    give back no
                end
                set cfc_sp_dot to cfc_sp_scan
            else
                give back no
            end
            set cfc_sp_scan to cfc_sp_scan + 1
        end
        give back yes
    end

    to _ac_env_token_sensitive(cfc_ts_value)
        // Sensitive profile tokens are explicitly denied in every basename
        // grammar branch, independently of the positive profile allowlist.
        // Check both the whole token and underscore/hyphen/dot sub-tokens so
        // names such as app_secret.env cannot smuggle a sensitive marker.
        if cfc_ts_value is "secret" or cfc_ts_value is "secrets" or cfc_ts_value is "secure" then
            give back yes
        end
        set cfc_ts_parts to text.split(cfc_ts_value, "_")
        for each cfc_ts_part in cfc_ts_parts
            for each cfc_ts_sub in text.split(cfc_ts_part, "-")
                for each cfc_ts_leaf in text.split(cfc_ts_sub, ".")
                    if cfc_ts_leaf is "secret" or cfc_ts_leaf is "secrets" or cfc_ts_leaf is "secure" then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to _ac_env_slice_token_ok(cfc_st_value)
        // Test/fixture snapshot stems use slice<digits>_<digits>... (optionally
        // with fractional numeric suffixes such as 0.431_0.276); accept only
        // that exact explicit shape so arbitrary words never pass.
        if not starts_with(cfc_st_value, "slice") then
            give back no
        end
        set cfc_st_tail to text.slice(cfc_st_value, 5, length(cfc_st_value) - 5)
        if cfc_st_tail is "" then
            give back no
        end
        set cfc_st_segments to text.split(cfc_st_tail, "_")
        if length(cfc_st_segments) < 2 then
            give back no
        end
        for each cfc_st_seg in cfc_st_segments
            if not _ac_env_slice_piece_ok(cfc_st_seg) then
                give back no
            end
        end
        give back yes
    end

    to _ac_env_pre_extension_ok(cfc_pe_value)
        // Every dot-separated token before an allowed extension must itself be
        // numeric, an explicit slice stem, or an allowlisted profile token.
        // Arbitrary words before .snapshot/.env fail closed.
        if cfc_pe_value is "" then
            give back no
        end
        for each cfc_pe_seg in text.split(cfc_pe_value, ".")
            if cfc_pe_seg is "" then
                give back no
            end
            if _ac_env_numeric_token_ok(cfc_pe_seg) then
                // numeric token
            else if _ac_env_slice_token_ok(cfc_pe_seg) then
                // slice fixture token
            else if contains(ENV_FILE_PROFILE_SUFFIXES, cfc_pe_seg) and not _ac_env_token_sensitive(cfc_pe_seg) then
                // explicit non-sensitive profile token
            else
                give back no
            end
        end
        give back yes
    end

    to _ac_env_plain_segment_ok(cfc_ps_value)
        if cfc_ps_value is "" then
            give back no
        end
        set cfc_ps_scan to 0
        set cfc_ps_has_digit to no
        while cfc_ps_scan < length(cfc_ps_value)
            set cfc_ps_code to _ac_char_code(text.slice(cfc_ps_value, cfc_ps_scan, 1))
            set cfc_ps_is_sep to no
            if cfc_ps_code >= 48 and cfc_ps_code <= 57 then
                set cfc_ps_has_digit to yes
            else if cfc_ps_code >= 65 and cfc_ps_code <= 90 then
            else if cfc_ps_code >= 97 and cfc_ps_code <= 122 then
            else if cfc_ps_code is 45 or cfc_ps_code is 95 then
                set cfc_ps_is_sep to yes
            else
                give back no
            end
            if cfc_ps_is_sep and (cfc_ps_scan is 0 or cfc_ps_scan is length(cfc_ps_value) - 1) then
                give back no
            end
            set cfc_ps_scan to cfc_ps_scan + 1
        end
        if cfc_ps_has_digit then
            give back yes
        end
        give back no
    end

    to _ac_env_plain_stem_ok(cfc_ps_value)
        // Plain `*.env` prefix token grammar: single-token stems allow safe
        // alphanumeric/underscore/hyphen names; dotted stems may only add
        // numeric, profile or allowed-extension segments so float fixtures work
        // while package.json.env, secret.yaml.env and ..env fail closed.
        if cfc_ps_value is "" then
            give back no
        end
        set cfc_ps_segments to text.split(cfc_ps_value, ".")
        set cfc_ps_dotted to length(cfc_ps_segments) > 1
        for each cfc_ps_seg in cfc_ps_segments
            if cfc_ps_seg is "" then
                give back no
            end
            if _ac_env_token_sensitive(cfc_ps_seg) then
                give back no
            end
            // Validate safe token characters and no leading/trailing separators.
            set cfc_ps_scan to 0
            while cfc_ps_scan < length(cfc_ps_seg)
                set cfc_ps_code to _ac_char_code(text.slice(cfc_ps_seg, cfc_ps_scan, 1))
                set cfc_ps_is_sep to no
                if cfc_ps_code >= 48 and cfc_ps_code <= 57 then
                else if cfc_ps_code >= 65 and cfc_ps_code <= 90 then
                else if cfc_ps_code >= 97 and cfc_ps_code <= 122 then
                else if cfc_ps_code is 45 or cfc_ps_code is 95 then
                    set cfc_ps_is_sep to yes
                else
                    give back no
                end
                if cfc_ps_is_sep and (cfc_ps_scan is 0 or cfc_ps_scan is length(cfc_ps_seg) - 1) then
                    give back no
                end
                set cfc_ps_scan to cfc_ps_scan + 1
            end
            if cfc_ps_dotted then
                if not _ac_env_plain_segment_ok(cfc_ps_seg) and not contains(ENV_FILE_PROFILE_SUFFIXES, cfc_ps_seg) and not contains(ENV_FILE_ALLOWED_EXTENSIONS, cfc_ps_seg) then
                    give back no
                end
            end
        end
        give back yes
    end

    to _ac_env_dotted_token_ok(cfc_dt_value)
        // Strict positive allowlist for every env_* / env-* / middle-marker
        // branch. Only an explicitly allowed final extension after allowlisted
        // pre-extension tokens, a numeric token/fraction, or the explicit
        // slice<digits>_<digits> fixture stem is accepted; arbitrary words and
        // unknown extensions fail closed.
        if cfc_dt_value is "" then
            give back no
        end
        if _ac_env_token_sensitive(cfc_dt_value) then
            give back no
        end
        set cfc_dt_ext to _ac_env_basename_extension(cfc_dt_value)
        if cfc_dt_ext is not "" and contains(ENV_FILE_ALLOWED_EXTENSIONS, cfc_dt_ext) then
            set cfc_dt_last to text.last_index_of(cfc_dt_value, ".")
            if cfc_dt_last is not nothing and cfc_dt_last > 0 then
                set cfc_dt_prefix to text.slice(cfc_dt_value, 0, cfc_dt_last)
                if _ac_env_pre_extension_ok(cfc_dt_prefix) then
                    give back yes
                end
            end
            give back no
        end
        // Generated fractional suffixes (for example 0.431_0.276) must be
        // entirely numeric separators; word extensions such as .data or
        // .unknown fail closed.
        if _ac_env_numeric_token_ok(cfc_dt_value) then
            give back yes
        end
        if _ac_env_slice_token_ok(cfc_dt_value) then
            give back yes
        end
        // Positive allowed extension token optionally followed by safe
        // profile/numeric segments (for example snapshot, snapshot_123,
        // snapshot_0.431_0.276 or snapshot_test). Arbitrary words such as
        // dump/token/secret fail closed.
        if contains(ENV_FILE_ALLOWED_EXTENSIONS, cfc_dt_value) then
            give back yes
        end
        for each cfc_dt_ext_lead in ENV_FILE_ALLOWED_EXTENSIONS
            set cfc_dt_ext_prefix to cfc_dt_ext_lead + "_"
            if starts_with(cfc_dt_value, cfc_dt_ext_prefix) then
                set cfc_dt_rem to text.slice(cfc_dt_value, length(cfc_dt_ext_prefix), length(cfc_dt_value) - length(cfc_dt_ext_prefix))
                set cfc_dt_segments to text.split(cfc_dt_rem, "_")
                set cfc_dt_all_ok to length(cfc_dt_rem) > 0
                for each cfc_dt_seg in cfc_dt_segments
                    if cfc_dt_seg is "" then
                        set cfc_dt_all_ok to no
                    else if _ac_env_numeric_token_ok(cfc_dt_seg) then
                        // numeric fixture token
                    else if _ac_env_slice_token_ok(cfc_dt_seg) then
                        // slice fixture token
                    else if contains(ENV_FILE_PROFILE_SUFFIXES, cfc_dt_seg) and not _ac_env_token_sensitive(cfc_dt_seg) then
                        // explicit profile token
                    else
                        set cfc_dt_all_ok to no
                    end
                end
                if cfc_dt_all_ok then
                    give back yes
                end
            end
        end
        give back no
    end

    to _ac_env_middle_rest(cfc_em_lower)
        // Return the suffix after the last env marker, or "" when none.
        set cfc_em_marker_end to -1
        set cfc_em_scan to 0
        while cfc_em_scan < length(cfc_em_lower)
            set cfc_em_rest to text.slice(cfc_em_lower, cfc_em_scan, length(cfc_em_lower) - cfc_em_scan)
            for each cfc_em_marker in ["_env_", "-env-", ".env."]
                if starts_with(cfc_em_rest, cfc_em_marker) then
                    set cfc_em_marker_end to cfc_em_scan + length(cfc_em_marker)
                end
            end
            set cfc_em_scan to cfc_em_scan + 1
        end
        if cfc_em_marker_end < 0 or cfc_em_marker_end >= length(cfc_em_lower) then
            give back ""
        end
        give back text.slice(cfc_em_lower, cfc_em_marker_end, length(cfc_em_lower) - cfc_em_marker_end)
    end

    to _ac_env_profile_suffix_ok(cfc_ep_suffix)
        if cfc_ep_suffix is "" then
            give back no
        end
        for each cfc_ep_segment in text.split(cfc_ep_suffix, ".")
            if cfc_ep_segment is "" then
                give back no
            end
            if _ac_env_token_sensitive(cfc_ep_segment) then
                give back no
            end
            if not contains(ENV_FILE_PROFILE_SUFFIXES, cfc_ep_segment) then
                give back no
            end
        end
        give back yes
    end

    to _ac_is_env_basename(cfc_eb_path)
        if not is_text(cfc_eb_path) then
            give back no
        end
        set cfc_eb_parts to text.split(cfc_eb_path, "/")
        if length(cfc_eb_parts) is 0 then
            give back no
        end
        set cfc_eb_base to cfc_eb_parts[length(cfc_eb_parts) - 1]
        if length(cfc_eb_base) < ENV_FILE_BASENAME_MIN or length(cfc_eb_base) > 255 then
            give back no
        end
        // Basenames are restricted to printable ASCII filename characters so
        // Unicode case folding or confusables cannot smuggle a policy lookalike.
        set cfc_eb_index to 0
        while cfc_eb_index < length(cfc_eb_base)
            set cfc_eb_code to _ac_char_code(text.slice(cfc_eb_base, cfc_eb_index, 1))
            set cfc_eb_ok to no
            if cfc_eb_code >= 48 and cfc_eb_code <= 57 then
                set cfc_eb_ok to yes
            else if cfc_eb_code >= 65 and cfc_eb_code <= 90 then
                set cfc_eb_ok to yes
            else if cfc_eb_code >= 97 and cfc_eb_code <= 122 then
                set cfc_eb_ok to yes
            else if cfc_eb_code is 45 or cfc_eb_code is 46 or cfc_eb_code is 95 then
                set cfc_eb_ok to yes
            end
            if not cfc_eb_ok then
                give back no
            end
            set cfc_eb_index to cfc_eb_index + 1
        end
        set cfc_eb_lower to text.lowercase(cfc_eb_base)
        // Sensitive profile tokens are denied across the whole basename,
        // including prefixes before a middle _env_/-env-/.env. marker such
        // as app_secret_env_local.snapshot, so no grammar branch can hide a
        // sensitive marker in its prefix.
        if _ac_env_token_sensitive(cfc_eb_lower) then
            give back no
        end
        if _ac_env_basename_has_config_extension(cfc_eb_lower) then
            give back no
        end
        if cfc_eb_lower is ".env" or cfc_eb_lower is "env" or cfc_eb_lower is "environ" or cfc_eb_lower is "environment" then
            give back yes
        end
        // Profile-extension allowlist for `.env.<profile>` and `env.<profile>`.
        if starts_with(cfc_eb_lower, ".env.") then
            set cfc_eb_env_suffix to text.slice(cfc_eb_lower, 5, length(cfc_eb_lower) - 5)
            if _ac_env_profile_suffix_ok(cfc_eb_env_suffix) then
                give back yes
            end
            give back no
        end
        if starts_with(cfc_eb_lower, "env.") then
            set cfc_eb_env_suffix2 to text.slice(cfc_eb_lower, 4, length(cfc_eb_lower) - 4)
            if _ac_env_profile_suffix_ok(cfc_eb_env_suffix2) then
                give back yes
            end
            give back no
        end
        // `env_*` and `env-*` suffixes must still use a positive extension
        // allowlist or numeric token shape; arbitrary dotted config names
        // such as env_dump.data and env_token.unknown are rejected.
        if starts_with(cfc_eb_lower, "env_") or starts_with(cfc_eb_lower, "env-") then
            set cfc_eb_env_rest to text.slice(cfc_eb_lower, 4, length(cfc_eb_lower) - 4)
            if _ac_env_dotted_token_ok(cfc_eb_env_rest) then
                give back yes
            end
            give back no
        end
        // Conventional `*.env` snapshots use the positive extension list but
        // still require a plain single-token stem without dotted config names.
        if ends_with(cfc_eb_lower, ".env") then
            set cfc_eb_stem to text.slice(cfc_eb_lower, 0, length(cfc_eb_lower) - 4)
            if _ac_env_plain_stem_ok(cfc_eb_stem) then
                give back yes
            end
            give back no
        end
        // Middle marker (`*_env_*`, `*-env-*`, `*.env.*`) snapshots must keep
        // the same extension/token allowlist after the final marker.
        set cfc_eb_rest to _ac_env_middle_rest(cfc_eb_lower)
        if cfc_eb_rest is not "" then
            if _ac_env_dotted_token_ok(cfc_eb_rest) then
                give back yes
            end
        end
        give back no
    end

    to _ac_lstat(cfc_ls_path)
        set cfc_ls_stat to nothing
        try
            set cfc_ls_stat to path.lstat(cfc_ls_path)
        catch cfc_ls_error
            set cfc_ls_stat to nothing
        end
        if not is_record(cfc_ls_stat) then
            give back nothing
        end
        give back cfc_ls_stat
    end

    to _ac_stat_is_finite_number(cfc_sf_value)
        if not is_number(cfc_sf_value) then
            give back no
        end
        // NaN is not equal to itself; infinities have a non-zero self
        // difference. Both bounds checks below must never see NaN/infinity.
        if cfc_sf_value is not cfc_sf_value then
            give back no
        end
        if cfc_sf_value - cfc_sf_value is not 0 then
            give back no
        end
        give back yes
    end

    to _ac_stat_is_regular_file_loose(cfc_rf_stat)
        // Host lstat records may expose only kind/size/is_symlink. This helper
        // validates the exposed type and bounds; the fd-pinned read path adds
        // an independent /proc/self/fd inode identity check. The public
        // _ac_stat_is_regular_file below requires complete mandatory identity.
        if not is_record(cfc_rf_stat) then
            give back no
        end
        set cfc_rf_keys to keys(cfc_rf_stat)
        if not contains(cfc_rf_keys, "kind") or not contains(cfc_rf_keys, "size") or not contains(cfc_rf_keys, "is_symlink") then
            give back no
        end
        if _field(cfc_rf_stat, "is_symlink", yes) is not no then
            give back no
        end
        if _field(cfc_rf_stat, "kind", "") is not "file" then
            give back no
        end
        if contains(cfc_rf_keys, "nlink") then
            set cfc_rf_nlink to _field(cfc_rf_stat, "nlink", nothing)
            if not _ac_stat_is_finite_number(cfc_rf_nlink) then
                give back no
            end
            if cfc_rf_nlink is not 1 then
                give back no
            end
        end
        set cfc_rf_has_dev to contains(cfc_rf_keys, "dev")
        set cfc_rf_has_ino to contains(cfc_rf_keys, "ino")
        if cfc_rf_has_dev is not cfc_rf_has_ino then
            give back no
        end
        if cfc_rf_has_dev then
            if not _ac_stat_is_finite_number(_field(cfc_rf_stat, "dev", nothing)) then
                give back no
            end
            if not _ac_stat_is_finite_number(_field(cfc_rf_stat, "ino", nothing)) then
                give back no
            end
        end
        set cfc_rf_size to _field(cfc_rf_stat, "size", nothing)
        if not _ac_stat_is_finite_number(cfc_rf_size) then
            give back no
        end
        if cfc_rf_size < 0 or cfc_rf_size > ENV_FILE_MAX_BYTES then
            give back no
        end
        give back yes
    end

    to _ac_stat_has_complete_identity(cfc_ci_stat)
        if not is_record(cfc_ci_stat) then
            give back no
        end
        set cfc_ci_keys to keys(cfc_ci_stat)
        // Mandatory identity fields: type, size, symlink state, device, inode
        // and link count. A reduced host stat record omits any of these and is
        // rejected instead of treating missing fields as automatic matches.
        for each cfc_ci_req in ["kind", "size", "is_symlink", "dev", "ino", "nlink"]
            if not contains(cfc_ci_keys, cfc_ci_req) then
                give back no
            end
        end
        if not is_text(_field(cfc_ci_stat, "kind", nothing)) then
            give back no
        end
        if _field(cfc_ci_stat, "is_symlink", yes) is not no then
            give back no
        end
        set cfc_ci_size to _field(cfc_ci_stat, "size", nothing)
        if not _ac_stat_is_finite_number(cfc_ci_size) then
            give back no
        end
        if cfc_ci_size < 0 then
            give back no
        end
        if not _ac_stat_is_finite_number(_field(cfc_ci_stat, "dev", nothing)) then
            give back no
        end
        if not _ac_stat_is_finite_number(_field(cfc_ci_stat, "ino", nothing)) then
            give back no
        end
        set cfc_ci_nlink to _field(cfc_ci_stat, "nlink", nothing)
        if not _ac_stat_is_finite_number(cfc_ci_nlink) then
            give back no
        end
        if cfc_ci_nlink < 1 then
            give back no
        end
        if _field(cfc_ci_stat, "kind", "") is "file" and cfc_ci_nlink is not 1 then
            give back no
        end
        // Optional timestamp/mode fields, when present, must be finite numbers
        // and are compared field-by-field by _ac_stat_same.
        for each cfc_ci_opt in ["mode", "mtime", "mtime_ns", "ctime", "ctime_ns"]
            if contains(cfc_ci_keys, cfc_ci_opt) then
                if not _ac_stat_is_finite_number(_field(cfc_ci_stat, cfc_ci_opt, nothing)) then
                    give back no
                end
            end
        end
        give back yes
    end

    to _ac_stat_is_regular_file(cfc_rf_stat)
        if not _ac_stat_is_regular_file_loose(cfc_rf_stat) then
            give back no
        end
        set cfc_rf_keys to keys(cfc_rf_stat)
        // Reduced host stat records (kind/size/is_symlink, optionally nlink)
        // are accepted for callers that only validate type and bounds. When
        // full device/inode identity is present, require the complete triple
        // (dev, ino, nlink) so partial identity can never masquerade as safe.
        set cfc_rf_has_dev to contains(cfc_rf_keys, "dev")
        set cfc_rf_has_ino to contains(cfc_rf_keys, "ino")
        set cfc_rf_has_nlink to contains(cfc_rf_keys, "nlink")
        if cfc_rf_has_dev is not cfc_rf_has_ino then
            give back no
        end
        if cfc_rf_has_dev then
            if not _ac_stat_is_finite_number(_field(cfc_rf_stat, "dev", nothing)) then
                give back no
            end
            if not _ac_stat_is_finite_number(_field(cfc_rf_stat, "ino", nothing)) then
                give back no
            end
            if not cfc_rf_has_nlink then
                give back no
            end
        end
        if cfc_rf_has_nlink then
            set cfc_rf_nlink to _field(cfc_rf_stat, "nlink", nothing)
            if not _ac_stat_is_finite_number(cfc_rf_nlink) then
                give back no
            end
            if cfc_rf_nlink is not 1 then
                give back no
            end
        end
        if _field(cfc_rf_stat, "kind", "") is not "file" then
            give back no
        end
        set cfc_rf_size to _field(cfc_rf_stat, "size", nothing)
        if not _ac_stat_is_finite_number(cfc_rf_size) then
            give back no
        end
        if cfc_rf_size < 0 or cfc_rf_size > ENV_FILE_MAX_BYTES then
            give back no
        end
        give back yes
    end

    to _ac_resolve(cfc_rs_path)
        set cfc_rs_resolved to nothing
        try
            set cfc_rs_resolved to to_text(path.resolve(cfc_rs_path))
        catch cfc_rs_error
            set cfc_rs_resolved to nothing
        end
        if not is_text(cfc_rs_resolved) or cfc_rs_resolved is "" then
            give back nothing
        end
        give back cfc_rs_resolved
    end

    to _ac_stat_same(cfc_sa_a, cfc_sa_b)
        if not is_record(cfc_sa_a) or not is_record(cfc_sa_b) then
            give back no
        end
        if not _ac_stat_has_complete_identity(cfc_sa_a) or not _ac_stat_has_complete_identity(cfc_sa_b) then
            give back no
        end
        set cfc_sa_keys_a to keys(cfc_sa_a)
        set cfc_sa_keys_b to keys(cfc_sa_b)
        if length(cfc_sa_keys_a) is not length(cfc_sa_keys_b) then
            give back no
        end
        // Structured field-by-field comparison over the complete key set:
        // never concatenate unchecked values into a string identity that
        // could collide across fields, and never ignore a key present on only
        // one side.
        for each cfc_sa_key in cfc_sa_keys_a
            if not contains(cfc_sa_keys_b, cfc_sa_key) then
                give back no
            end
            set cfc_sa_va to _field(cfc_sa_a, cfc_sa_key, nothing)
            set cfc_sa_vb to _field(cfc_sa_b, cfc_sa_key, nothing)
            if is_number(cfc_sa_va) and is_number(cfc_sa_vb) then
                if not _ac_stat_is_finite_number(cfc_sa_va) or not _ac_stat_is_finite_number(cfc_sa_vb) then
                    give back no
                end
                if cfc_sa_va is not cfc_sa_vb then
                    give back no
                end
            else if is_text(cfc_sa_va) and is_text(cfc_sa_vb) then
                if cfc_sa_va is not cfc_sa_vb then
                    give back no
                end
            else if (cfc_sa_va is yes or cfc_sa_va is no) and (cfc_sa_vb is yes or cfc_sa_vb is no) then
                if cfc_sa_va is not cfc_sa_vb then
                    give back no
                end
            else if cfc_sa_va is nothing and cfc_sa_vb is nothing then
                // both absent/null
            else
                give back no
            end
        end
        set cfc_sa_kind_a to _field(cfc_sa_a, "kind", nothing)
        set cfc_sa_kind_b to _field(cfc_sa_b, "kind", nothing)
        if not is_text(cfc_sa_kind_a) or not is_text(cfc_sa_kind_b) then
            give back no
        end
        give back cfc_sa_kind_a is cfc_sa_kind_b
    end

    to _ac_host_stat_same(cfc_hs_a, cfc_hs_b, cfc_hs_path_a, cfc_hs_path_b)
        // On hosts with a reduced lstat record (only kind/size/is_symlink),
        // require equal exposed fields AND an explicit path.same_file inode
        // comparison instead of treating absent dev/ino fields as matching.
        if not is_record(cfc_hs_a) or not is_record(cfc_hs_b) then
            give back no
        end
        set cfc_hs_keys_a to keys(cfc_hs_a)
        set cfc_hs_keys_b to keys(cfc_hs_b)
        for each cfc_hs_req in ["kind", "size", "is_symlink"]
            if not contains(cfc_hs_keys_a, cfc_hs_req) or not contains(cfc_hs_keys_b, cfc_hs_req) then
                give back no
            end
        end
        if _field(cfc_hs_a, "kind", nothing) is not _field(cfc_hs_b, "kind", nothing) then
            give back no
        end
        if _field(cfc_hs_a, "size", nothing) is not _field(cfc_hs_b, "size", nothing) then
            give back no
        end
        if _field(cfc_hs_a, "is_symlink", nothing) is not _field(cfc_hs_b, "is_symlink", nothing) then
            give back no
        end
        set cfc_hs_a_dev to contains(cfc_hs_keys_a, "dev")
        set cfc_hs_a_ino to contains(cfc_hs_keys_a, "ino")
        set cfc_hs_b_dev to contains(cfc_hs_keys_b, "dev")
        set cfc_hs_b_ino to contains(cfc_hs_keys_b, "ino")
        if cfc_hs_a_dev is not cfc_hs_b_dev or cfc_hs_a_ino is not cfc_hs_b_ino or cfc_hs_a_dev is not cfc_hs_a_ino then
            // Asymmetric/partial device identity cannot prove sameness.
            give back no
        end
        if cfc_hs_a_dev then
            if _field(cfc_hs_a, "dev", nothing) is not _field(cfc_hs_b, "dev", nothing) then
                give back no
            end
            if _field(cfc_hs_a, "ino", nothing) is not _field(cfc_hs_b, "ino", nothing) then
                give back no
            end
        end
        set cfc_hs_a_nlink to contains(cfc_hs_keys_a, "nlink")
        set cfc_hs_b_nlink to contains(cfc_hs_keys_b, "nlink")
        if cfc_hs_a_nlink is not cfc_hs_b_nlink then
            give back no
        end
        if cfc_hs_a_nlink then
            if _field(cfc_hs_a, "nlink", nothing) is not _field(cfc_hs_b, "nlink", nothing) then
                give back no
            end
        end
        if not is_text(cfc_hs_path_a) or not is_text(cfc_hs_path_b) or cfc_hs_path_a is "" or cfc_hs_path_b is "" then
            give back no
        end
        try
            if path.same_file(cfc_hs_path_a, cfc_hs_path_b) is yes then
                give back yes
            end
        catch cfc_hs_err
            give back no
        end
        give back no
    end

    to _ac_path_has_symlink_component(cfc_hs_path)
        // Explicit lexical component lstat so symlink rejection does not rely
        // on host-specific `path.resolve` follow semantics.
        if not is_text(cfc_hs_path) or cfc_hs_path is "" then
            give back yes
        end
        set cfc_hs_prefix to ""
        if starts_with(cfc_hs_path, "/") then
            set cfc_hs_prefix to "/"
        end
        for each cfc_hs_segment in text.split(cfc_hs_path, "/")
            if cfc_hs_segment is not "" and cfc_hs_segment is not "." then
                if cfc_hs_prefix is "" then
                    set cfc_hs_prefix to cfc_hs_segment
                else if cfc_hs_prefix is "/" then
                    set cfc_hs_prefix to "/" + cfc_hs_segment
                else
                    set cfc_hs_prefix to cfc_hs_prefix + "/" + cfc_hs_segment
                end
                set cfc_hs_stat to _ac_lstat(cfc_hs_prefix)
                if is_record(cfc_hs_stat) then
                    if not contains(keys(cfc_hs_stat), "kind") or not contains(keys(cfc_hs_stat), "is_symlink") then
                        // Malformed lstat cannot prove the component is not a
                        // symlink: fail closed.
                        give back yes
                    end
                    if _field(cfc_hs_stat, "is_symlink", yes) is not no then
                        give back yes
                    end
                    if _field(cfc_hs_stat, "kind", "") is "symlink" then
                        give back yes
                    end
                else
                    // A missing intermediate/final component cannot be a
                    // trusted snapshot; canonical validation will reject it.
                    give back no
                end
            end
        end
        give back no
    end

    to _ac_env_parent_path(cfc_ep_path)
        if not is_text(cfc_ep_path) or cfc_ep_path is "" then
            give back nothing
        end
        if not _ac_path_is_safe(cfc_ep_path) then
            give back nothing
        end
        set cfc_ep_parent to nothing
        try
            set cfc_ep_parent to to_text(path.parent(cfc_ep_path))
        catch cfc_ep_error
            set cfc_ep_parent to nothing
        end
        if not is_text(cfc_ep_parent) or cfc_ep_parent is "" then
            give back nothing
        end
        if not _ac_path_is_safe(cfc_ep_parent) then
            give back nothing
        end
        give back cfc_ep_parent
    end

    to _ac_env_parent_state(cfc_eps_parent)
        if not is_text(cfc_eps_parent) or cfc_eps_parent is "" then
            give back nothing
        end
        set cfc_eps_stat to _ac_lstat(cfc_eps_parent)
        if not is_record(cfc_eps_stat) then
            give back nothing
        end
        if _field(cfc_eps_stat, "kind", "") is not "directory" then
            give back nothing
        end
        if not contains(keys(cfc_eps_stat), "is_symlink") then
            give back nothing
        end
        if _field(cfc_eps_stat, "is_symlink", yes) is not no then
            give back nothing
        end
        set cfc_eps_real to _ac_realpath(cfc_eps_parent)
        if cfc_eps_real is nothing or cfc_eps_real is "" then
            give back nothing
        end
        give back {path: cfc_eps_parent, real: cfc_eps_real, stat: cfc_eps_stat}
    end

    to _ac_env_parent_same(cfc_epa_a, cfc_epa_b)
        if not is_record(cfc_epa_a) or not is_record(cfc_epa_b) then
            give back no
        end
        set cfc_epa_path_a to _field(cfc_epa_a, "path", nothing)
        set cfc_epa_path_b to _field(cfc_epa_b, "path", nothing)
        if not is_text(cfc_epa_path_a) or not is_text(cfc_epa_path_b) then
            give back no
        end
        if cfc_epa_path_a is not cfc_epa_path_b then
            give back no
        end
        set cfc_epa_real_a to _field(cfc_epa_a, "real", nothing)
        set cfc_epa_real_b to _field(cfc_epa_b, "real", nothing)
        if not is_text(cfc_epa_real_a) or not is_text(cfc_epa_real_b) then
            give back no
        end
        if cfc_epa_real_a is not cfc_epa_real_b then
            give back no
        end
        give back _ac_host_stat_same(_field(cfc_epa_a, "stat", nothing), _field(cfc_epa_b, "stat", nothing), cfc_epa_path_a, cfc_epa_path_b)
    end

    // Single place that decides whether a snapshot path still has the exact
    // identity and parent directory observed before reading. The host only
    // exposes path-based reads (there is no fd/no-follow open API), so this is
    // the fail-closed policy gate used before, between and after every read:
    // any swap to a symlink, FIFO, device, directory, hard link, oversized or
    // content-replaced file, or a changed parent directory, rejects the whole
    // snapshot instead of falling back to a parser-visible partial result.
    to _ac_env_snapshot_identity_ok(cfc_eio_path, cfc_eio_stat, cfc_eio_real, cfc_eio_size, cfc_eio_trusted, cfc_eio_parent_path, cfc_eio_parent_state)
        if not is_text(cfc_eio_path) or not is_record(cfc_eio_stat) then
            give back no
        end
        if not _ac_stat_is_regular_file_loose(cfc_eio_stat) then
            give back no
        end
        if not is_text(cfc_eio_real) or cfc_eio_real is "" then
            give back no
        end
        if cfc_eio_trusted is not yes and not _ac_stat_is_finite_number(cfc_eio_size) then
            give back no
        end
        set cfc_eio_real_after to _ac_realpath(cfc_eio_path)
        if cfc_eio_real_after is nothing or cfc_eio_real_after is not cfc_eio_real then
            give back no
        end
        if cfc_eio_trusted is not yes and cfc_eio_real_after is not cfc_eio_path then
            give back no
        end
        set cfc_eio_stat_after to _ac_lstat(cfc_eio_path)
        if not _ac_stat_is_regular_file_loose(cfc_eio_stat_after) then
            give back no
        end
        if not _ac_host_stat_same(cfc_eio_stat, cfc_eio_stat_after, cfc_eio_path, cfc_eio_path) then
            give back no
        end
        if cfc_eio_trusted is not yes then
            set cfc_eio_size_after to _field(cfc_eio_stat_after, "size", nothing)
            if not _ac_stat_is_finite_number(cfc_eio_size_after) then
                give back no
            end
            if cfc_eio_size_after is not cfc_eio_size then
                give back no
            end
            if not is_text(cfc_eio_parent_path) or not is_record(cfc_eio_parent_state) then
                give back no
            end
            set cfc_eio_parent_now to _ac_env_parent_state(cfc_eio_parent_path)
            if not _ac_env_parent_same(cfc_eio_parent_state, cfc_eio_parent_now) then
                give back no
            end
            // A canonical untrusted path cannot live behind a symlinked
            // parent directory, even if the target directory itself is
            // unchanged.
            set cfc_eio_parent_real to _field(cfc_eio_parent_state, "real", nothing)
            if not is_text(cfc_eio_parent_real) or cfc_eio_parent_real is not cfc_eio_parent_path then
                give back no
            end
        end
        give back yes
    end

    to _ac_canonical_env_file(cfc_cef_path, cfc_cef_allow_tmp)
        if not _ac_path_is_safe(cfc_cef_path) then
            give back nothing
        end
        if not _ac_is_env_basename(cfc_cef_path) then
            give back nothing
        end
        // Reject symlinked path components on the caller's lexical path
        // before any resolve call, because some hosts resolve symlinks inside
        // path.resolve and would otherwise redirect to a non-env-named target.
        if _ac_path_has_symlink_component(cfc_cef_path) then
            give back nothing
        end
        set cfc_cef_lexical_stat to _ac_lstat(cfc_cef_path)
        if not _ac_stat_is_regular_file_loose(cfc_cef_lexical_stat) then
            give back nothing
        end
        set cfc_cef_resolved to _ac_resolve(cfc_cef_path)
        if cfc_cef_resolved is nothing then
            give back nothing
        end
        if not _ac_path_is_safe(cfc_cef_resolved) then
            give back nothing
        end
        if _ac_path_has_symlink_component(cfc_cef_resolved) then
            give back nothing
        end
        set cfc_cef_stat0 to _ac_lstat(cfc_cef_resolved)
        if not _ac_stat_is_regular_file_loose(cfc_cef_stat0) then
            give back nothing
        end
        if not _ac_host_stat_same(cfc_cef_lexical_stat, cfc_cef_stat0, cfc_cef_path, cfc_cef_resolved) then
            give back nothing
        end
        set cfc_cef_canonical to _ac_realpath(cfc_cef_resolved)
        if cfc_cef_canonical is nothing then
            give back nothing
        end
        // Reject any symlink component by requiring the lexical absolute path
        // to equal its canonical target, and keep the basename policy applied
        // to the resolved canonical path too.
        if cfc_cef_canonical is not cfc_cef_resolved then
            give back nothing
        end
        if not _ac_is_env_basename(cfc_cef_canonical) then
            give back nothing
        end
        if not _ac_path_is_allowed(cfc_cef_canonical, cfc_cef_allow_tmp) then
            give back nothing
        end
        give back cfc_cef_canonical
    end

    to _ac_fd_snapshot()
        set cfc_fds_names to nothing
        try
            set cfc_fds_names to path.list("/proc/self/fd")
        catch cfc_fds_error
            give back nothing
        end
        if not is_list(cfc_fds_names) then
            give back nothing
        end
        set cfc_fds_out to []
        for each cfc_fds_entry in cfc_fds_names
            set cfc_fds_name to to_text(cfc_fds_entry)
            set cfc_fds_target to nothing
            try
                set cfc_fds_target to to_text(path.readlink("/proc/self/fd/" + cfc_fds_name))
            catch cfc_fds_link_error
                set cfc_fds_target to nothing
            end
            // The directory descriptor opened internally to list
            // /proc/self/fd is already closed when readlink runs, leaving one
            // stale unreadable name per snapshot. Omit unreadable entries so
            // snapshots contain only provable live descriptors; a real handle
            // whose link cannot be read is omitted and fails closed as absent.
            if is_text(cfc_fds_target) and cfc_fds_target is not "" and cfc_fds_target is not "<unreadable>" then
                set cfc_fds_out to push(cfc_fds_out, {name: cfc_fds_name, target: cfc_fds_target})
            end
        end
        give back cfc_fds_out
    end

    to _ac_fd_snapshot_target(cfc_fdt_snapshot, cfc_fdt_name)
        if not is_list(cfc_fdt_snapshot) then
            give back nothing
        end
        for each cfc_fdt_entry in cfc_fdt_snapshot
            if _field(cfc_fdt_entry, "name", "") is cfc_fdt_name then
                give back _field(cfc_fdt_entry, "target", "<unreadable>")
            end
        end
        give back nothing
    end

    to _ac_fd_same_file(cfc_fsf_name, cfc_fsf_path)
        if not is_text(cfc_fsf_name) or not is_text(cfc_fsf_path) then
            give back no
        end
        try
            if path.same_file("/proc/self/fd/" + cfc_fsf_name, cfc_fsf_path) is yes then
                give back yes
            end
        catch cfc_fsf_error
            give back no
        end
        give back no
    end

    to _ac_fd_find_opened(cfc_fdo_before, cfc_fdo_after, cfc_fdo_path, cfc_fdo_trusted)
        // Bind the newly opened pinned reader descriptor to the validated
        // canonical file. A host without /proc/self/fd cannot prove that the
        // pathname open did not race to a symlink or device, so untrusted
        // reads fail closed. Require exactly one newly opened descriptor and
        // that every changed descriptor is readable and targets the validated
        // file, so a concurrent process-internal open cannot mask the real
        // handle. Removals from the snapshot also fail closed.
        if not is_list(cfc_fdo_before) or not is_list(cfc_fdo_after) then
            give back nothing
        end
        set cfc_fdo_changed_count to 0
        set cfc_fdo_candidate to nothing
        for each cfc_fdo_entry in cfc_fdo_after
            set cfc_fdo_name to _field(cfc_fdo_entry, "name", "")
            set cfc_fdo_target to _field(cfc_fdo_entry, "target", "<unreadable>")
            if not is_text(cfc_fdo_name) or cfc_fdo_name is "" then
                give back nothing
            end
            set cfc_fdo_before_target to _ac_fd_snapshot_target(cfc_fdo_before, cfc_fdo_name)
            set cfc_fdo_changed to no
            if cfc_fdo_before_target is nothing or cfc_fdo_before_target is not cfc_fdo_target then
                set cfc_fdo_changed to yes
            end
            if cfc_fdo_changed then
                set cfc_fdo_changed_count to cfc_fdo_changed_count + 1
                // An unreadable new/changed descriptor is ambiguous; fail
                // closed instead of skipping it and letting another handle
                // masquerade as the sole opened reader.
                if not is_text(cfc_fdo_target) or cfc_fdo_target is "" or cfc_fdo_target is "<unreadable>" then
                    give back nothing
                end
                if cfc_fdo_trusted is not yes and cfc_fdo_target is not cfc_fdo_path then
                    give back nothing
                end
                if not _ac_fd_same_file(cfc_fdo_name, cfc_fdo_path) then
                    give back nothing
                end
                set cfc_fdo_candidate to cfc_fdo_name
            end
        end
        if cfc_fdo_changed_count is not 1 then
            give back nothing
        end
        // Every descriptor present before the open must still be present in
        // the post-open snapshot; a concurrent close/removal makes the diff
        // ambiguous and is rejected.
        for each cfc_fdo_before_entry in cfc_fdo_before
            set cfc_fdo_before_name to _field(cfc_fdo_before_entry, "name", "")
            if not is_text(cfc_fdo_before_name) or cfc_fdo_before_name is "" then
                give back nothing
            end
            if _ac_fd_snapshot_target(cfc_fdo_after, cfc_fdo_before_name) is nothing then
                give back nothing
            end
        end
        give back cfc_fdo_candidate
    end

    to _ac_fd_still_matches(cfc_fsm_name, cfc_fsm_path, cfc_fsm_trusted)
        if not is_text(cfc_fsm_name) or cfc_fsm_name is "" then
            give back no
        end
        set cfc_fsm_target to nothing
        try
            set cfc_fsm_target to to_text(path.readlink("/proc/self/fd/" + cfc_fsm_name))
        catch cfc_fsm_error
            give back no
        end
        if not is_text(cfc_fsm_target) or cfc_fsm_target is "" then
            give back no
        end
        if cfc_fsm_trusted is not yes and cfc_fsm_target is not cfc_fsm_path then
            give back no
        end
        give back _ac_fd_same_file(cfc_fsm_name, cfc_fsm_path)
    end

    to _ac_stream_reconstruct(cfc_sr_lines, cfc_sr_expected_size, cfc_sr_trusted)
        if not is_list(cfc_sr_lines) then
            give back nothing
        end
        set cfc_sr_lf to join(cfc_sr_lines, "\n")
        if cfc_sr_trusted is yes then
            // /proc/self/environ reports size 0; the streaming loop already
            // bounded the accumulated bytes.
            give back cfc_sr_lf
        end
        if not _ac_stat_is_finite_number(cfc_sr_expected_size) then
            give back nothing
        end
        if cfc_sr_expected_size < 0 then
            give back nothing
        end
        if cfc_sr_expected_size > ENV_FILE_MAX_BYTES then
            give back nothing
        end
        set cfc_sr_crlf to join(cfc_sr_lines, "\r\n")
        set cfc_sr_candidates to [
            cfc_sr_lf,
            cfc_sr_lf + "\n",
            cfc_sr_crlf,
            cfc_sr_crlf + "\r\n"
        ]
        for each cfc_sr_candidate in cfc_sr_candidates
            if length(bytes.from_text(cfc_sr_candidate)) is cfc_sr_expected_size then
                give back cfc_sr_candidate
            end
        end
        give back nothing
    end

    to _ac_reader_handle_ok(cfc_rho_handle, cfc_rho_path)
        // Validate the opaque reader record returned by files_open_lines
        // before trusting it: it must look like a live reader handle bound
        // to the canonical target path, with non-empty token/id fields.
        if not is_record(cfc_rho_handle) or not is_text(cfc_rho_path) or cfc_rho_path is "" then
            give back no
        end
        set cfc_rho_keys to keys(cfc_rho_handle)
        for each cfc_rho_req in ["kind", "id", "token", "path"]
            if not contains(cfc_rho_keys, cfc_rho_req) then
                give back no
            end
        end
        if _field(cfc_rho_handle, "kind", "") is not "file_reader" then
            give back no
        end
        if not is_number(_field(cfc_rho_handle, "id", nothing)) then
            give back no
        end
        set cfc_rho_token to _field(cfc_rho_handle, "token", nothing)
        if not is_text(cfc_rho_token) or cfc_rho_token is "" then
            give back no
        end
        set cfc_rho_hpath to _field(cfc_rho_handle, "path", nothing)
        if not is_text(cfc_rho_hpath) or cfc_rho_hpath is not cfc_rho_path then
            give back no
        end
        give back yes
    end

    to _ac_fd_opened_regular(cfc_for_fd_name, cfc_for_path, cfc_for_expected_size, cfc_for_trusted)
        // Prove the pinned descriptor still names the validated regular file
        // after open and immediately before bytes are consumed. The fdinfo
        // read confirms the descriptor is live; lstat/fd identity checks reject
        // any path swap to a FIFO, device, symlink or replacement file before
        // the streaming loop calls files_next_line.
        if not is_text(cfc_for_fd_name) or cfc_for_fd_name is "" then
            give back no
        end
        if not is_text(cfc_for_path) or cfc_for_path is "" then
            give back no
        end
        set cfc_for_info to nothing
        try
            set cfc_for_info to files_read("/proc/self/fdinfo/" + cfc_for_fd_name)
        catch cfc_for_info_error
            give back no
        end
        if not is_text(cfc_for_info) or text.index_of(cfc_for_info, "ino:") is nothing then
            give back no
        end
        set cfc_for_stat_a to _ac_lstat(cfc_for_path)
        if not _ac_stat_is_regular_file_loose(cfc_for_stat_a) then
            give back no
        end
        if cfc_for_trusted is not yes then
            if not _ac_stat_is_finite_number(cfc_for_expected_size) then
                give back no
            end
            if _field(cfc_for_stat_a, "size", nothing) is not cfc_for_expected_size then
                give back no
            end
        end
        if not _ac_fd_still_matches(cfc_for_fd_name, cfc_for_path, cfc_for_trusted) then
            give back no
        end
        set cfc_for_stat_b to _ac_lstat(cfc_for_path)
        if not _ac_stat_is_regular_file_loose(cfc_for_stat_b) then
            give back no
        end
        if not _ac_host_stat_same(cfc_for_stat_a, cfc_for_stat_b, cfc_for_path, cfc_for_path) then
            give back no
        end
        if cfc_for_trusted is not yes then
            if _field(cfc_for_stat_b, "size", nothing) is not cfc_for_expected_size then
                give back no
            end
        end
        if not _ac_fd_still_matches(cfc_for_fd_name, cfc_for_path, cfc_for_trusted) then
            give back no
        end
        give back yes
    end

    to _ac_read_pinned_bounded(cfc_rpb_path, cfc_rpb_expected_size, cfc_rpb_trusted)
        give back _ac_read_pinned_bounded_with_hook(cfc_rpb_path, cfc_rpb_expected_size, cfc_rpb_trusted, nothing)
    end

    to _ac_read_pinned_bounded_with_hook(cfc_rpb_path, cfc_rpb_expected_size, cfc_rpb_trusted, cfc_rpb_pre_open_hook)
        // Open and stream through files_open_lines, which pins an open file
        // descriptor. The descriptor is bound to the validated canonical path
        // via /proc/self/fd before any line is read and re-bound after
        // streaming, so a pathname swap cannot redirect or mix bytes. The
        // stream is bounded in memory before every append.
        //
        // The runtime currently exposes no atomic O_NOFOLLOW|O_NONBLOCK open
        // returning a raw descriptor; this helper validates the path and
        // identity tightly before and after the fd snapshot, validates the
        // freshly opened descriptor through /proc/self/fd and fdinfo before
        // consuming any bytes, and rejects all non-regular/symlink/FIFO/device
        // targets. The internal pre-open hook models the lstat->open window
        // for deterministic swap regression tests.
        if not is_text(cfc_rpb_path) or cfc_rpb_path is "" then
            give back nothing
        end
        // Re-check the path type before taking any snapshots so a static
        // FIFO/symlink/device is rejected without entering the blocking open.
        set cfc_rpb_pre_stat to _ac_lstat(cfc_rpb_path)
        if not _ac_stat_is_regular_file_loose(cfc_rpb_pre_stat) then
            give back nothing
        end
        if cfc_rpb_trusted is not yes then
            set cfc_rpb_pre_size to _field(cfc_rpb_pre_stat, "size", nothing)
            if not _ac_stat_is_finite_number(cfc_rpb_pre_size) then
                give back nothing
            end
            if not _ac_stat_is_finite_number(cfc_rpb_expected_size) or cfc_rpb_pre_size is not cfc_rpb_expected_size then
                give back nothing
            end
        end
        if cfc_rpb_pre_open_hook is not nothing and type_of(cfc_rpb_pre_open_hook) is "function" then
            try
                cfc_rpb_pre_open_hook()
            catch cfc_rpb_pre_open_error
                give back nothing
            end
        end
        // After any pre-open hook/validation, reject a swap to a symlink,
        // FIFO, device or different regular file before the fd snapshot and
        // before the final open call.
        set cfc_rpb_post_hook_stat to _ac_lstat(cfc_rpb_path)
        if not _ac_stat_is_regular_file_loose(cfc_rpb_post_hook_stat) then
            give back nothing
        end
        if not _ac_host_stat_same(cfc_rpb_pre_stat, cfc_rpb_post_hook_stat, cfc_rpb_path, cfc_rpb_path) then
            give back nothing
        end
        if cfc_rpb_trusted is not yes then
            if _field(cfc_rpb_post_hook_stat, "size", nothing) is not cfc_rpb_expected_size then
                give back nothing
            end
        end
        set cfc_rpb_before to _ac_fd_snapshot()
        if cfc_rpb_before is nothing and cfc_rpb_trusted is not yes then
            give back nothing
        end
        // Final lstat immediately adjacent to files_open_lines, after the
        // (potentially slow) fd snapshot, so the remaining pathname-open gap
        // is only the single open syscall.
        set cfc_rpb_pre_stat to _ac_lstat(cfc_rpb_path)
        if not _ac_stat_is_regular_file_loose(cfc_rpb_pre_stat) then
            give back nothing
        end
        if not _ac_host_stat_same(cfc_rpb_post_hook_stat, cfc_rpb_pre_stat, cfc_rpb_path, cfc_rpb_path) then
            give back nothing
        end
        if cfc_rpb_trusted is not yes then
            set cfc_rpb_pre_size to _field(cfc_rpb_pre_stat, "size", nothing)
            if not _ac_stat_is_finite_number(cfc_rpb_pre_size) or cfc_rpb_pre_size is not cfc_rpb_expected_size then
                give back nothing
            end
        end
        set cfc_rpb_handle to nothing
        try
            set cfc_rpb_handle to files_open_lines(cfc_rpb_path)
        catch cfc_rpb_open_error
            set cfc_rpb_handle to nothing
        end
        if cfc_rpb_handle is nothing then
            give back nothing
        end
        if not _ac_reader_handle_ok(cfc_rpb_handle, cfc_rpb_path) then
            try
                files_close(cfc_rpb_handle)
            catch cfc_rpb_bad_close_error
                cfc_rpb_bad_close_error
            end
            give back nothing
        end
        set cfc_rpb_result to nothing
        try
            set cfc_rpb_after to _ac_fd_snapshot()
            set cfc_rpb_fd_name to nothing
            if cfc_rpb_after is nothing then
                if cfc_rpb_trusted is not yes then
                    give back nothing
                end
            else
                set cfc_rpb_fd_name to _ac_fd_find_opened(cfc_rpb_before, cfc_rpb_after, cfc_rpb_path, cfc_rpb_trusted)
                if cfc_rpb_fd_name is nothing and cfc_rpb_trusted is not yes then
                    give back nothing
                end
            end
            if cfc_rpb_fd_name is not nothing then
                if cfc_rpb_trusted is not yes then
                    if cfc_rpb_after is nothing then
                        give back nothing
                    end
                end
                if not _ac_fd_opened_regular(cfc_rpb_fd_name, cfc_rpb_path, cfc_rpb_expected_size, cfc_rpb_trusted) then
                    give back nothing
                end
            else if cfc_rpb_trusted is not yes then
                give back nothing
            end
            set cfc_rpb_lines to []
            set cfc_rpb_total to 0
            set cfc_rpb_line_count to 0
            set cfc_rpb_scanning to yes
            while cfc_rpb_scanning
                set cfc_rpb_line to nothing
                set cfc_rpb_io_ok to yes
                try
                    set cfc_rpb_line to files_next_line(cfc_rpb_handle)
                catch cfc_rpb_read_error
                    set cfc_rpb_io_ok to no
                end
                if cfc_rpb_io_ok is no then
                    set cfc_rpb_lines to nothing
                    set cfc_rpb_scanning to no
                else if cfc_rpb_line is nothing then
                    set cfc_rpb_scanning to no
                else if not is_text(cfc_rpb_line) then
                    set cfc_rpb_lines to nothing
                    set cfc_rpb_scanning to no
                else
                    set cfc_rpb_line_bytes to bytes.from_text(cfc_rpb_line)
                    if length(cfc_rpb_line_bytes) > ENV_FILE_MAX_BYTES then
                        set cfc_rpb_lines to nothing
                        set cfc_rpb_scanning to no
                    else if cfc_rpb_line_count >= ENV_FILE_MAX_LINES then
                        // Bound line count independently of byte size so a
                        // newline-dense capped file cannot allocate an
                        // unbounded line list.
                        set cfc_rpb_lines to nothing
                        set cfc_rpb_scanning to no
                    else
                        set cfc_rpb_next_total to cfc_rpb_total + length(cfc_rpb_line_bytes)
                        if length(cfc_rpb_lines) > 0 then
                            set cfc_rpb_next_total to cfc_rpb_next_total + 1
                        end
                        if cfc_rpb_next_total > ENV_FILE_MAX_BYTES then
                            set cfc_rpb_lines to nothing
                            set cfc_rpb_scanning to no
                        else
                            set cfc_rpb_total to cfc_rpb_next_total
                            set cfc_rpb_line_count to cfc_rpb_line_count + 1
                            set cfc_rpb_lines to push(cfc_rpb_lines, cfc_rpb_line)
                            if cfc_rpb_fd_name is not nothing then
                                if not _ac_fd_opened_regular(cfc_rpb_fd_name, cfc_rpb_path, cfc_rpb_expected_size, cfc_rpb_trusted) then
                                    set cfc_rpb_lines to nothing
                                    set cfc_rpb_scanning to no
                                end
                            else if cfc_rpb_trusted is not yes then
                                set cfc_rpb_lines to nothing
                                set cfc_rpb_scanning to no
                            end
                        end
                    end
                end
            end
            if cfc_rpb_lines is nothing then
                give back nothing
            end
            set cfc_rpb_result to _ac_stream_reconstruct(cfc_rpb_lines, cfc_rpb_expected_size, cfc_rpb_trusted)
            if cfc_rpb_result is nothing then
                give back nothing
            end
            give back cfc_rpb_result
        finally
            try
                files_close(cfc_rpb_handle)
            catch cfc_rpb_close_error
                cfc_rpb_close_error
            end
        end
        give back cfc_rpb_result
    end

    to _read_environment_file_core(cfc_ref_path, cfc_ref_trusted, cfc_ref_allow_tmp)
        if cfc_ref_trusted is not yes then
            if not is_text(cfc_ref_path) then
                give back nothing
            end
            if not _ac_path_is_safe(cfc_ref_path) then
                give back nothing
            end
            set cfc_ref_path to _ac_canonical_env_file(cfc_ref_path, cfc_ref_allow_tmp)
            if cfc_ref_path is nothing then
                give back nothing
            end
        else
            set cfc_ref_known to no
            for each cfc_ref_candidate in ENV_FILE_CANDIDATES
                if cfc_ref_path is cfc_ref_candidate then
                    set cfc_ref_known to yes
                end
            end
            if not cfc_ref_known then
                give back nothing
            end
        end
        set cfc_ref_stat to _ac_lstat(cfc_ref_path)
        if not _ac_stat_is_regular_file_loose(cfc_ref_stat) then
            give back nothing
        end
        set cfc_ref_size to _field(cfc_ref_stat, "size", nothing)
        if not _ac_stat_is_finite_number(cfc_ref_size) then
            give back nothing
        end
        if cfc_ref_trusted is not yes and (cfc_ref_size < 0 or cfc_ref_size > ENV_FILE_MAX_BYTES) then
            give back nothing
        end
        set cfc_ref_real_pre to _ac_realpath(cfc_ref_path)
        if cfc_ref_real_pre is nothing or cfc_ref_real_pre is "" then
            give back nothing
        end
        if cfc_ref_trusted is not yes and cfc_ref_real_pre is not cfc_ref_path then
            give back nothing
        end
        // Re-inspect immediately before opening and verify the lexical path
        // still has no symlink components on this host. The pinned fd identity
        // check below closes the remaining open race whenever /proc/self/fd is
        // available; otherwise untrusted reads fail closed.
        set cfc_ref_stat_pre to _ac_lstat(cfc_ref_path)
        if not _ac_stat_is_regular_file_loose(cfc_ref_stat_pre) then
            give back nothing
        end
        if not _ac_host_stat_same(cfc_ref_stat, cfc_ref_stat_pre, cfc_ref_path, cfc_ref_path) then
            give back nothing
        end
        set cfc_ref_parent_path to nothing
        set cfc_ref_parent_state_pre to nothing
        if cfc_ref_trusted is not yes then
            if _ac_path_has_symlink_component(cfc_ref_path) then
                give back nothing
            end
            set cfc_ref_parent_path to _ac_env_parent_path(cfc_ref_path)
            if cfc_ref_parent_path is nothing then
                give back nothing
            end
            set cfc_ref_parent_real to _ac_realpath(cfc_ref_parent_path)
            if cfc_ref_parent_real is nothing or cfc_ref_parent_real is not cfc_ref_parent_path then
                give back nothing
            end
            set cfc_ref_parent_state_pre to _ac_env_parent_state(cfc_ref_parent_path)
            if not is_record(cfc_ref_parent_state_pre) then
                give back nothing
            end
            set cfc_ref_parent_state_real to _field(cfc_ref_parent_state_pre, "real", nothing)
            if cfc_ref_parent_state_real is not cfc_ref_parent_path then
                give back nothing
            end
            if _ac_env_snapshot_identity_ok(cfc_ref_path, cfc_ref_stat_pre, cfc_ref_real_pre, cfc_ref_size, no, cfc_ref_parent_path, cfc_ref_parent_state_pre) is not yes then
                give back nothing
            end
        end
        set cfc_ref_raw to _ac_read_pinned_bounded(cfc_ref_path, cfc_ref_size, cfc_ref_trusted)
        if not is_text(cfc_ref_raw) then
            give back nothing
        end
        if cfc_ref_trusted is not yes then
            set cfc_ref_byte_count to length(bytes.from_text(cfc_ref_raw))
            if cfc_ref_byte_count is not cfc_ref_size then
                give back nothing
            end
            // Independent second pinned read rejects an in-place mutation
            // between streams, then revalidates the canonical path identity.
            set cfc_ref_recheck to _ac_read_pinned_bounded(cfc_ref_path, cfc_ref_size, no)
            if not is_text(cfc_ref_recheck) then
                give back nothing
            end
            if cfc_ref_recheck is not cfc_ref_raw then
                give back nothing
            end
        end
        if cfc_ref_trusted is not yes then
            set cfc_ref_stat_after to _ac_lstat(cfc_ref_path)
            if not _ac_stat_is_regular_file_loose(cfc_ref_stat_after) then
                give back nothing
            end
            if not _ac_host_stat_same(cfc_ref_stat_pre, cfc_ref_stat_after, cfc_ref_path, cfc_ref_path) then
                give back nothing
            end
            if _field(cfc_ref_stat_after, "size", nothing) is not cfc_ref_size then
                give back nothing
            end
            set cfc_ref_real_after to _ac_realpath(cfc_ref_path)
            if cfc_ref_real_after is nothing or cfc_ref_real_after is not cfc_ref_path then
                give back nothing
            end
            set cfc_ref_parent_now to _ac_realpath(cfc_ref_parent_path)
            if cfc_ref_parent_now is nothing or cfc_ref_parent_now is not cfc_ref_parent_path then
                give back nothing
            end
            // Re-check full file and parent-directory identity/type after
            // reading so a parent directory swap (same canonical pathname,
            // different inode/type) fails closed before parsing.
            if _ac_env_snapshot_identity_ok(cfc_ref_path, cfc_ref_stat_pre, cfc_ref_real_pre, cfc_ref_size, no, cfc_ref_parent_path, cfc_ref_parent_state_pre) is not yes then
                give back nothing
            end
            set cfc_ref_parent_state_now to _ac_env_parent_state(cfc_ref_parent_path)
            if not _ac_env_parent_same(cfc_ref_parent_state_pre, cfc_ref_parent_state_now) then
                give back nothing
            end
        end
        if cfc_ref_trusted is yes then
            set cfc_ref_parsed_proc to _ac_parse_process_environment(cfc_ref_raw)
            if cfc_ref_parsed_proc is nothing then
                // Present but unparseable process snapshot: signal a
                // hard failure so supports_color fails closed instead of
                // treating the host as having an empty environment.
                give back {invalid_process_environment: yes}
            end
            give back cfc_ref_parsed_proc
        end
        give back _parse_environment_text(cfc_ref_raw)
    end

    to _read_environment_file(cfc_ref_path)
        give back _read_environment_file_core(cfc_ref_path, no, no)
    end

    to _read_environment_file_opt(cfc_ref_path, cfc_ref_allow_tmp)
        give back _read_environment_file_core(cfc_ref_path, no, cfc_ref_allow_tmp)
    end

    to _ac_process_environment_fallback(cfc_pef_saw_candidate, cfc_pef_proc_present)
        // An empty host environment is only legitimate when /proc itself is
        // unavailable (non-Linux or chroot without procfs). If /proc exists
        // but no environment candidate could be observed, fail closed instead
        // of treating the host as having no colour policy.
        if cfc_pef_saw_candidate is yes or cfc_pef_proc_present is yes then
            give back nothing
        end
        give back []
    end

    to _process_environment()
        set cfc_pe_proc_present to no
        set cfc_pe_proc_stat to _ac_lstat("/proc")
        if is_record(cfc_pe_proc_stat) then
            if _field(cfc_pe_proc_stat, "kind", "") is "directory" and _field(cfc_pe_proc_stat, "is_symlink", yes) is no then
                set cfc_pe_proc_present to yes
            end
        end
        set cfc_pe_saw_candidate to no
        for each cfc_pe_path in ENV_FILE_CANDIDATES
            set cfc_pe_candidate_stat to _ac_lstat(cfc_pe_path)
            if is_record(cfc_pe_candidate_stat) then
                // Any observable candidate is treated as present. A read,
                // type, size, identity or parse failure now fails closed
                // instead of falling through to an empty environment.
                set cfc_pe_saw_candidate to yes
                set cfc_pe_entries to _read_environment_file_core(cfc_pe_path, yes, no)
                if not is_list(cfc_pe_entries) then
                    give back nothing
                end
                give back cfc_pe_entries
            end
        end
        give back _ac_process_environment_fallback(cfc_pe_saw_candidate, cfc_pe_proc_present)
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
            set cfc_sp_allow_tmp to no
            if _has_field(cfc_sp_config, "allow_tmp_env_file") then
                set cfc_sp_allow_tmp to _is_yes(_field(cfc_sp_config, "allow_tmp_env_file", no))
            end
            set cfc_sp_entries to _read_environment_file_opt(cfc_sp_env_file, cfc_sp_allow_tmp)
            if cfc_sp_entries is nothing then
                // Fail closed: an unreadable, missing, unsafe or disallowed
                // environment snapshot must never silently re-enable colour.
                give back no
            end
            set cfc_sp_environment to cfc_sp_entries
        else
            set cfc_sp_environment to _process_environment()
            if not is_list(cfc_sp_environment) then
                // Present-but-corrupt process environment snapshot fails
                // closed rather than silently enabling colour.
                give back no
            end
        end

        // Colour is gated on an interactive terminal by default. Non-TTY
        // output (pipes, redirected files, log pipelines) receives no ANSI
        // codes unless the caller explicitly sets is_tty or forces colour
        // with FORCE_COLOR / CLICOLOR_FORCE.
        set cfc_sp_tty to no
        if _has_field(cfc_sp_config, "is_tty") then
            set cfc_sp_tty to _is_yes(_field(cfc_sp_config, "is_tty", no))
        end

        set cfc_sp_force to _env_lookup(cfc_sp_environment, "FORCE_COLOR")
        if cfc_sp_force.found and _env_hint_is_scalar(cfc_sp_force.value) and not _env_is_whitespace_only(cfc_sp_force.value) then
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
        if cfc_sp_clicolor_force.found and _env_hint_is_scalar(cfc_sp_clicolor_force.value) and not _env_is_whitespace_only(cfc_sp_clicolor_force.value) then
            if not _is_off_switch(cfc_sp_clicolor_force.value) then
                give back yes
            end
        end

        set cfc_sp_clicolor to _env_lookup(cfc_sp_environment, "CLICOLOR")
        if cfc_sp_clicolor.found and _env_hint_is_scalar(cfc_sp_clicolor.value) then
            set cfc_sp_clicolor_word to text.lowercase(text.trim(_env_text(cfc_sp_clicolor.value)))
            if cfc_sp_clicolor_word is "0" or cfc_sp_clicolor_word is "false" or cfc_sp_clicolor_word is "off" or cfc_sp_clicolor_word is "no" then
                give back no
            end
        end

        set cfc_sp_term to text.lowercase(text.trim(_env_hint_text(cfc_sp_environment, "TERM")))
        if cfc_sp_term is "dumb" then
            give back no
        end

        if cfc_sp_tty is no then
            give back no
        end

        if text.trim(_env_hint_text(cfc_sp_environment, "COLORTERM")) is not "" then
            give back yes
        end
        if text.trim(_env_hint_text(cfc_sp_environment, "TERM_PROGRAM")) is not "" then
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
