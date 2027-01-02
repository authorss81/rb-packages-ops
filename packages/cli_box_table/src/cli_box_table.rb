// cli_box_table - pure Redblue Unicode box frames and aligned column tables.
//
// render_box draws a frame around text or a list of lines. render_table lays
// out header and data rows in aligned columns, with padding, per-column
// alignment, optional row separators and selectable border styles. pad_cell,
// align_right and divider expose the primitives used by both renderers.
//
// The implementation is original pure Redblue and uses only the standard text,
// list, record and math modules. No host FFI, native shims or external
// dependencies are used.
module cli_box_table
    constant CBT_SINGLE to {h: "─", v: "│", tl: "┌", tr: "┐", bl: "└", br: "┘", ml: "├", mr: "┤", tm: "┬", bm: "┴", mm: "┼"}
    constant CBT_DOUBLE to {h: "═", v: "║", tl: "╔", tr: "╗", bl: "╚", br: "╝", ml: "╠", mr: "╣", tm: "╦", bm: "╩", mm: "╬"}
    constant CBT_ROUND to {h: "─", v: "│", tl: "╭", tr: "╮", bl: "╰", br: "╯", ml: "├", mr: "┤", tm: "┬", bm: "┴", mm: "┼"}
    constant CBT_HEAVY to {h: "━", v: "┃", tl: "┏", tr: "┓", bl: "┗", br: "┛", ml: "┣", mr: "┫", tm: "┳", bm: "┻", mm: "╋"}
    constant CBT_ASCII to {h: "-", v: "|", tl: "+", tr: "+", bl: "+", br: "+", ml: "+", mr: "+", tm: "+", bm: "+", mm: "+"}
    constant CBT_NONE to {h: " ", v: " ", tl: " ", tr: " ", bl: " ", br: " ", ml: " ", mr: " ", tm: " ", bm: " ", mm: " "}
    constant CBT_ESC to "\u001b"
    constant CBT_BEL to "\u0007"
    constant CBT_C1_CSI to "\u009b"
    constant CBT_C1_ST to "\u009c"
    constant CBT_C1_OSC to "\u009d"
    constant CBT_C1_DCS to "\u0090"
    constant CBT_C1_SOS to "\u0098"
    constant CBT_C1_PM to "\u009e"
    constant CBT_C1_APC to "\u009f"
    constant CBT_CSI_FINAL to "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
    constant CBT_INTERMEDIATES to " !\"#$%&'()*+,-./"
    constant CBT_DIGITS to "0123456789"
    constant CBT_DIGIT_CHARS to ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]
    constant CBT_SGR_CHARS_PATTERN to "\\A[0-9;:]*\\z"
    constant CBT_ASCII_VISIBLE_PATTERN to "\\A[!-~]*\\z"
    constant CBT_ASCII_PRINTABLE_PATTERN to "\\A[ -~]*\\z"
    constant CBT_ASCII_ONLY_PATTERN to "\\A[\\x00-\\x7f]*\\z"
    constant CBT_SGR_LONG_DIGITS_PATTERN to "[0-9]{10}"
    constant CBT_RAW_CONTROL_PATTERN to "[\\x00-\\x1f\\x7f-\\x9f\\u2028-\\u2029\\u2060-\\u206f" + "\\p" + "{" + "Cf" + "}" + "\\x" + "{" + "E0000" + "}" + "-\\x" + "{" + "E007F" + "}]"
    constant CBT_CJK_PATTERN to "\\A[\\u4e00-\\u9fff\\uac00-\\ud7a3]*\\z"
    // Bounded, unambiguous SGR/OSC-8 fast paths. Each pattern parses a single
    // escape unit with disjoint delimiters/digit runs; no outer stream-star is
    // combined with an inner wildcard/repetition. Streams are validated by
    // stripping complete units and requiring the remainder to be printable.
    constant CBT_SAFE_SGR_SEQUENCE_PATTERN to "\\x1b\\[(?:[0-69]{1,9}(?:;[0-69]{1,9}){0,127})?m"
    constant CBT_LONG_SGR_PATTERN to "\\x1b\\[[0-69;]{257,}"
    // Safe URI fast path (max 2177 chars structurally). Any open sequence
    // carrying a URI longer than CBT_MAX_URI is filtered by the overlong guard
    // below before this pattern is used, keeping the fast path consistent with
    // _valid_uri's 2048-char limit.
    constant CBT_SAFE_OSC8_URI_PATTERN to "https?://[A-Za-z][A-Za-z0-9]{0,15}(?:\\.[A-Za-z][A-Za-z0-9]{0,15}){0,7}(?:/[A-Za-z0-9._~/-]{0,2033})?"
    constant CBT_SAFE_OSC8_OPEN_PATTERN to "\\x1b\\]8;[A-Za-z0-9._-]{0,256};" + CBT_SAFE_OSC8_URI_PATTERN + "\\x07"
    constant CBT_SAFE_OVERLONG_OSC8_PATTERN to "\\x1b\\]8;[A-Za-z0-9._-]{0,256};(?:https://[A-Za-z0-9._~/-]{2041,2169}|http://[A-Za-z0-9._~/-]{2042,2169})\\x07"
    constant CBT_SAFE_OSC8_CLOSE_PATTERN to "\\x1b\\]8;;\\x07"
    constant CBT_SAFE_OSC8_UNIT_PATTERN to CBT_SAFE_OSC8_OPEN_PATTERN + "[ -~]*" + CBT_SAFE_OSC8_CLOSE_PATTERN
    constant CBT_ASCII_CONTROLS to "\u0000\u0001\u0002\u0003\u0004\u0005\u0006\u0007\u0008\u0009\u000a\u000b\u000c\u000d\u000e\u000f\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b\u001c\u001d\u001e\u001f\u007f"
    constant CBT_MAX_WIDTH to 1000000
    constant CBT_MAX_PADDING to 10000
    constant CBT_MAX_ROWS to 10000
    constant CBT_MAX_COLUMNS to 1024
    constant CBT_MAX_CELLS to 200000
    constant CBT_MAX_TEXT to 1000000
    constant CBT_MAX_ALIGN_CHARS to 16
    constant CBT_MAX_ALIGN_OPTION_CHARS to 16384
    constant CBT_MAX_OUTPUT_CHARS to 4000000
    constant CBT_MAX_OUTPUT_LINES to 20000
    constant CBT_MAX_TABLE_TEXT to 4000000
    constant CBT_MAX_DISPLAY_COLUMNS to 4000000
    constant CBT_MAX_OSC to 4096
    constant CBT_MAX_URI to 2048
    constant CBT_MAX_PARAMS to 256
    constant CBT_POLICY_KEYS to ["allow_sgr", "allow_ansi", "allow_escape", "allow_escapes", "sgr", "ansi", "allow_links", "allow_hyperlinks", "allow_osc8", "hyperlinks", "links", "osc8", "strip_ansi", "strip_escapes", "sanitize", "sanitize_ansi", "strip_controls", "allow_link_text_mismatch", "allow_mismatched_links", "link_text_mismatch"]
    constant CBT_BOX_KEYS to ["allow_sgr", "allow_ansi", "allow_escape", "allow_escapes", "sgr", "ansi", "allow_links", "allow_hyperlinks", "allow_osc8", "hyperlinks", "links", "osc8", "strip_ansi", "strip_escapes", "sanitize", "sanitize_ansi", "strip_controls", "allow_link_text_mismatch", "allow_mismatched_links", "link_text_mismatch", "style", "charset", "padding", "align", "fill", "title", "width", "title_align"]
    constant CBT_TABLE_KEYS to ["allow_sgr", "allow_ansi", "allow_escape", "allow_escapes", "sgr", "ansi", "allow_links", "allow_hyperlinks", "allow_osc8", "hyperlinks", "links", "osc8", "strip_ansi", "strip_escapes", "sanitize", "sanitize_ansi", "strip_controls", "allow_link_text_mismatch", "allow_mismatched_links", "link_text_mismatch", "style", "charset", "padding", "headers", "header", "has_header", "show_header", "include_header", "strict_width", "row_separators", "row_lines", "separators", "column_widths", "widths", "aligns", "align", "column_aligns", "header_align"]
    constant CBT_DIVIDER_KEYS to ["style", "charset", "fill", "position", "where"]
    constant CBT_PADDING_KEYS to ["x", "horizontal", "y", "vertical", "left", "right", "top", "bottom"]
    constant CBT_STYLE_KEYS to ["h", "v", "tl", "tr", "bl", "br", "ml", "mr", "tm", "bm", "mm"]
    constant CBT_TABLE_RECORD_KEYS to ["rows", "data", "headers", "header"]
    constant CBT_EMOJI_MODIFIER_BASE to [[9757, 9757], [9977, 9977], [9994, 9997], [127877, 127877], [127938, 127940], [127943, 127943], [127946, 127948], [128066, 128067], [128070, 128080], [128102, 128120], [128124, 128124], [128129, 128131], [128133, 128135], [128143, 128143], [128145, 128145], [128170, 128170], [128372, 128373], [128378, 128378], [128400, 128400], [128405, 128406], [128581, 128583], [128587, 128591], [128675, 128675], [128692, 128694], [128704, 128704], [128716, 128716], [129292, 129292], [129295, 129295], [129304, 129311], [129318, 129318], [129328, 129337], [129340, 129342], [129399, 129399], [129461, 129462], [129464, 129465], [129467, 129467], [129485, 129487], [129489, 129501], [129731, 129733], [129776, 129784]]
    constant CBT_EMOJI_CHARS to [[35, 35], [42, 42], [48, 57], [169, 169], [174, 174], [8252, 8252], [8265, 8265], [8482, 8482], [8505, 8505], [8596, 8601], [8617, 8618], [8986, 8987], [9000, 9000], [9167, 9167], [9193, 9203], [9208, 9210], [9410, 9410], [9642, 9643], [9654, 9654], [9664, 9664], [9723, 9726], [9728, 9732], [9742, 9742], [9745, 9745], [9748, 9749], [9752, 9752], [9757, 9757], [9760, 9760], [9762, 9763], [9766, 9766], [9770, 9770], [9774, 9775], [9784, 9786], [9792, 9792], [9794, 9794], [9800, 9811], [9823, 9824], [9827, 9827], [9829, 9830], [9832, 9832], [9851, 9851], [9854, 9855], [9874, 9879], [9881, 9881], [9883, 9884], [9888, 9889], [9895, 9895], [9898, 9899], [9904, 9905], [9917, 9918], [9924, 9925], [9928, 9928], [9934, 9935], [9937, 9937], [9939, 9940], [9961, 9962], [9968, 9973], [9975, 9978], [9981, 9981], [9986, 9986], [9989, 9989], [9992, 9997], [9999, 9999], [10002, 10002], [10004, 10004], [10006, 10006], [10013, 10013], [10017, 10017], [10024, 10024], [10035, 10036], [10052, 10052], [10055, 10055], [10060, 10060], [10062, 10062], [10067, 10069], [10071, 10071], [10083, 10084], [10133, 10135], [10145, 10145], [10160, 10160], [10175, 10175], [10548, 10549], [11013, 11015], [11035, 11036], [11088, 11088], [11093, 11093], [12336, 12336], [12349, 12349], [12951, 12951], [12953, 12953], [126980, 126980], [127183, 127183], [127344, 127345], [127358, 127359], [127374, 127374], [127377, 127386], [127462, 127487], [127489, 127490], [127514, 127514], [127535, 127535], [127538, 127546], [127568, 127569], [127744, 127777], [127780, 127891], [127894, 127895], [127897, 127899], [127902, 127984], [127987, 127989], [127991, 128253], [128255, 128317], [128329, 128334], [128336, 128359], [128367, 128368], [128371, 128378], [128391, 128391], [128394, 128397], [128400, 128400], [128405, 128406], [128420, 128421], [128424, 128424], [128433, 128434], [128444, 128444], [128450, 128452], [128465, 128467], [128476, 128478], [128481, 128481], [128483, 128483], [128488, 128488], [128495, 128495], [128499, 128499], [128506, 128591], [128640, 128709], [128715, 128722], [128725, 128727], [128732, 128741], [128745, 128745], [128747, 128748], [128752, 128752], [128755, 128764], [128992, 129003], [129008, 129008], [129292, 129338], [129340, 129349], [129351, 129535], [129648, 129660], [129664, 129673], [129679, 129734], [129742, 129756], [129759, 129769], [129776, 129784]]
    constant CBT_EMOJI_ZWJ_BASES to [[8596, 8597], [9760, 9760], [9792, 9792], [9794, 9794], [9877, 9878], [9895, 9895], [9939, 9939], [9977, 9977], [9992, 9992], [10052, 10052], [10084, 10084], [10145, 10145], [11035, 11035], [127752, 127752], [127787, 127787], [127806, 127806], [127812, 127812], [127819, 127819], [127859, 127859], [127868, 127868], [127876, 127876], [127891, 127891], [127908, 127908], [127912, 127912], [127939, 127940], [127946, 127948], [127979, 127979], [127981, 127981], [127987, 127988], [127995, 127999], [128008, 128008], [128021, 128021], [128038, 128038], [128059, 128059], [128065, 128065], [128102, 128105], [128110, 128113], [128115, 128115], [128119, 128119], [128129, 128130], [128134, 128135], [128139, 128139], [128165, 128165], [128168, 128168], [128171, 128171], [128187, 128188], [128293, 128293], [128295, 128295], [128300, 128300], [128373, 128373], [128488, 128488], [128558, 128558], [128565, 128566], [128578, 128578], [128581, 128583], [128587, 128587], [128589, 128590], [128640, 128640], [128658, 128658], [128675, 128675], [128692, 128694], [129001, 129001], [129003, 129003], [129309, 129309], [129318, 129318], [129333, 129333], [129335, 129337], [129340, 129342], [129455, 129459], [129464, 129466], [129468, 129469], [129485, 129487], [129489, 129490], [129492, 129492], [129494, 129503], [129657, 129657], [129777, 129778]]
    // Central fail-closed set of invisible/format controls: all Unicode Cf
    // code points plus default-ignorable non-Cf gaps (CGJ U+034F, Hangul
    // fillers U+115F/U+1160, Mongolian free variation selectors U+180B-U+180F,
    // Khmer inherent vowels, Hangul filler U+3164, halfwidth filler U+FFA0,
    // unassigned FFF0-FFF8, and unassigned default-ignorable planes).
    // U+200D ZERO WIDTH JOINER is intentionally not a control/invisible
    // format code here: it remains available for emoji ZWJ sequences (and
    // has zero display width when measuring text).
    constant CBT_INVISIBLE_FORMAT_RANGES to [[173, 173], [847, 847], [1536, 1541], [1564, 1564], [1757, 1757], [1807, 1807], [2192, 2193], [2274, 2274], [4447, 4448], [6068, 6069], [6158, 6158], [8203, 8204], [8206, 8207], [8234, 8238], [8288, 8303], [12644, 12644], [65279, 65279], [65440, 65440], [65520, 65528], [65529, 65531], [69821, 69821], [69837, 69837], [78896, 78911], [113824, 113827], [119155, 119162], [917504, 917631], [917632, 917759], [918000, 921599]]
    constant CBT_ZERO_RANGES to [[173, 173], [768, 879], [1155, 1161], [1425, 1469], [1471, 1471], [1473, 1474], [1476, 1477], [1479, 1479], [1536, 1541], [1552, 1562], [1564, 1564], [1611, 1631], [1648, 1648], [1750, 1757], [1759, 1764], [1767, 1768], [1770, 1773], [1807, 1807], [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035], [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087], [2089, 2093], [2137, 2139], [2192, 2193], [2199, 2207], [2250, 2306], [2362, 2362], [2364, 2364], [2369, 2376], [2381, 2381], [2385, 2391], [2402, 2403], [2433, 2433], [2492, 2492], [2497, 2500], [2509, 2509], [2530, 2531], [2558, 2558], [2561, 2562], [2620, 2620], [2625, 2626], [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673], [2677, 2677], [2689, 2690], [2748, 2748], [2753, 2757], [2759, 2760], [2765, 2765], [2786, 2787], [2810, 2815], [2817, 2817], [2876, 2876], [2879, 2879], [2881, 2884], [2893, 2893], [2901, 2902], [2914, 2915], [2946, 2946], [3008, 3008], [3021, 3021], [3072, 3072], [3076, 3076], [3132, 3132], [3134, 3136], [3142, 3144], [3146, 3149], [3157, 3158], [3170, 3171], [3201, 3201], [3260, 3260], [3263, 3263], [3270, 3270], [3276, 3277], [3298, 3299], [3328, 3329], [3387, 3388], [3393, 3396], [3405, 3405], [3426, 3427], [3457, 3457], [3530, 3530], [3538, 3540], [3542, 3542], [3633, 3633], [3636, 3642], [3655, 3662], [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893], [3895, 3895], [3897, 3897], [3953, 3966], [3968, 3972], [3974, 3975], [3981, 3991], [3993, 4028], [4038, 4038], [4141, 4144], [4146, 4151], [4153, 4154], [4157, 4158], [4184, 4185], [4190, 4192], [4209, 4212], [4226, 4226], [4229, 4230], [4237, 4237], [4253, 4253], [4448, 4607], [4957, 4959], [5906, 5908], [5938, 5939], [5970, 5971], [6002, 6003], [6068, 6069], [6071, 6077], [6086, 6086], [6089, 6099], [6109, 6109], [6155, 6159], [6277, 6278], [6313, 6313], [6432, 6434], [6439, 6440], [6450, 6450], [6457, 6459], [6679, 6680], [6683, 6683], [6742, 6742], [6744, 6750], [6752, 6752], [6754, 6754], [6757, 6764], [6771, 6780], [6783, 6783], [6832, 6915], [6964, 6964], [6966, 6970], [6972, 6972], [6978, 6978], [7019, 7027], [7040, 7041], [7074, 7077], [7080, 7081], [7083, 7085], [7142, 7142], [7144, 7145], [7149, 7149], [7151, 7153], [7212, 7219], [7222, 7223], [7376, 7378], [7380, 7392], [7394, 7400], [7405, 7405], [7412, 7412], [7416, 7417], [7616, 7679], [8203, 8207], [8234, 8238], [8288, 8303], [8400, 8447], [11503, 11505], [11647, 11647], [11744, 11775], [12330, 12333], [12441, 12442], [42607, 42610], [42612, 42621], [42654, 42655], [42736, 42737], [43010, 43010], [43014, 43014], [43019, 43019], [43045, 43046], [43052, 43052], [43204, 43205], [43232, 43249], [43263, 43263], [43302, 43309], [43335, 43345], [43392, 43394], [43443, 43443], [43446, 43449], [43452, 43453], [43493, 43493], [43561, 43566], [43569, 43570], [43573, 43574], [43587, 43587], [43596, 43596], [43644, 43644], [43696, 43696], [43698, 43700], [43703, 43704], [43710, 43711], [43713, 43713], [43756, 43757], [43766, 43766], [44005, 44005], [44008, 44008], [44013, 44013], [64286, 64286], [65024, 65039], [65056, 65071], [65279, 65279], [65529, 65531], [66045, 66045], [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154], [68159, 68159], [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69372, 69375], [69446, 69456], [69506, 69509], [69633, 69633], [69688, 69702], [69744, 69744], [69747, 69748], [69759, 69761], [69811, 69814], [69817, 69818], [69821, 69821], [69826, 69826], [69837, 69837], [69888, 69890], [69927, 69931], [69933, 69940], [70003, 70003], [70016, 70017], [70070, 70078], [70089, 70092], [70095, 70095], [70191, 70193], [70196, 70196], [70198, 70199], [70206, 70206], [70209, 70209], [70367, 70367], [70371, 70378], [70400, 70401], [70459, 70460], [70464, 70464], [70502, 70508], [70512, 70516], [70587, 70592], [70606, 70606], [70608, 70608], [70610, 70610], [70625, 70626], [70712, 70719], [70722, 70724], [70726, 70726], [70750, 70750], [70835, 70840], [70842, 70842], [70847, 70848], [70850, 70851], [71090, 71093], [71100, 71101], [71103, 71104], [71132, 71133], [71219, 71226], [71229, 71229], [71231, 71232], [71339, 71339], [71341, 71341], [71344, 71349], [71351, 71351], [71453, 71453], [71455, 71455], [71458, 71461], [71463, 71467], [71727, 71735], [71737, 71738], [71995, 71996], [71998, 71998], [72003, 72003], [72148, 72151], [72154, 72155], [72160, 72160], [72193, 72202], [72243, 72248], [72251, 72254], [72263, 72263], [72273, 72278], [72281, 72283], [72330, 72342], [72344, 72345], [72752, 72758], [72760, 72765], [72767, 72767], [72850, 72871], [72874, 72880], [72882, 72883], [72885, 72886], [73009, 73014], [73018, 73018], [73020, 73021], [73023, 73029], [73031, 73031], [73104, 73105], [73109, 73109], [73111, 73111], [73459, 73460], [73472, 73473], [73526, 73530], [73536, 73536], [73538, 73538], [73562, 73562], [78896, 78912], [78919, 78933], [90398, 90409], [90413, 90415], [92912, 92916], [92976, 92982], [94031, 94031], [94095, 94098], [94180, 94180], [113821, 113822], [113824, 113827], [118528, 118573], [118576, 118598], [119143, 119145], [119155, 119170], [119173, 119179], [119210, 119213], [119362, 119364], [121344, 121398], [121403, 121452], [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886], [122888, 122904], [122907, 122913], [122915, 122916], [122918, 122922], [123023, 123023], [123184, 123190], [123566, 123566], [123628, 123631], [124140, 124143], [124398, 124399], [125136, 125142], [125252, 125258], [127995, 127999], [917504, 917631], [917760, 917999]]
constant CBT_CHAR_WIDE_RANGES to [[4352, 4447], [8986, 8987], [9001, 9002], [9193, 9196], [9200, 9200], [9203, 9203], [9725, 9726], [9748, 9749], [9776, 9783], [9800, 9811], [9855, 9855], [9866, 9871], [9875, 9875], [9889, 9889], [9898, 9899], [9917, 9918], [9924, 9925], [9934, 9934], [9940, 9940], [9962, 9962], [9970, 9971], [9973, 9973], [9978, 9978], [9981, 9981], [9989, 9989], [9994, 9995], [10024, 10024], [10060, 10060], [10062, 10062], [10067, 10069], [10071, 10071], [10133, 10135], [10160, 10160], [10175, 10175], [11035, 11036], [11088, 11088], [11093, 11093], [11904, 11929], [11931, 12019], [12032, 12245], [12272, 12350], [12353, 12438], [12441, 12543], [12549, 12591], [12593, 12686], [12688, 12773], [12783, 12830], [12832, 12871], [12880, 42124], [42128, 42182], [43360, 43388], [44032, 55203], [63744, 64255], [65040, 65049], [65072, 65106], [65108, 65126], [65128, 65131], [65281, 65376], [65504, 65510], [94176, 94180], [94192, 94193], [94208, 100343], [100352, 101589], [101631, 101640], [110576, 110579], [110581, 110587], [110589, 110590], [110592, 110882], [110898, 110898], [110928, 110930], [110933, 110933], [110948, 110951], [110960, 111355], [119552, 119638], [119648, 119670], [126980, 126980], [127183, 127183], [127344, 127359], [127374, 127374], [127377, 127386], [127488, 127490], [127504, 127547], [127552, 127560], [127568, 127569], [127584, 127589], [127744, 127776], [127789, 127797], [127799, 127868], [127870, 127891], [127904, 127946], [127951, 127955], [127968, 127984], [127988, 127988], [127992, 128062], [128064, 128064], [128066, 128252], [128255, 128317], [128331, 128334], [128336, 128359], [128378, 128378], [128405, 128406], [128420, 128420], [128507, 128591], [128640, 128709], [128716, 128716], [128720, 128722], [128725, 128727], [128732, 128735], [128747, 128748], [128756, 128764], [128992, 129003], [129008, 129008], [129292, 129338], [129340, 129349], [129351, 129535], [129648, 129660], [129664, 129673], [129679, 129734], [129742, 129756], [129759, 129769], [129776, 129784], [131072, 196605], [196608, 262141]]
    to _is_bidi_control(code)
        if code is 1564 or code is 8206 or code is 8207 or code is 65279 then
            give back yes
        end
        if code >= 8234 and code <= 8238 then
            give back yes
        end
        if code >= 8294 and code <= 8297 then
            give back yes
        end
        give back no
    end
    to _is_invisible_format_code(code)
        give back _in_code_ranges(code, CBT_INVISIBLE_FORMAT_RANGES)
    end
    to _is_control_code(code)
        if code < 0 then
            give back yes
        end
        if code < 32 then
            give back yes
        end
        if code >= 127 and code < 160 then
            give back yes
        end
        if code is 8232 or code is 8233 then
            give back yes
        end
        if _is_invisible_format_code(code) then
            give back yes
        end
        if _is_bidi_control(code) then
            give back yes
        end
        give back no
    end
    to _safe_message(reason)
        set cbt_sm_parts to []
        set cbt_sm_index to 0
        while cbt_sm_index < length(reason) and cbt_sm_index < 256
            set cbt_sm_char to text.slice(reason, cbt_sm_index, 1)
            set cbt_sm_code to _char_code(cbt_sm_char)
            if _is_control_code(cbt_sm_code) or cbt_sm_code is 8205 then
                set cbt_sm_parts to push(cbt_sm_parts, "?")
            else
                set cbt_sm_parts to push(cbt_sm_parts, cbt_sm_char)
            end
            set cbt_sm_index to cbt_sm_index + 1
        end
        if length(reason) > 256 then
            set cbt_sm_parts to push(cbt_sm_parts, "...")
        end
        give back text.join(cbt_sm_parts, "")
    end
    to _fail(reason)
        assert(no, "cli_box_table: " + _safe_message(reason))
        give back nothing
    end
    to _has(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end
    to _field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end
    to _switch(value, fallback)
        if value is nothing then
            give back fallback
        end
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_text(value) then
            set cbt_sw_word to text.lowercase(text.trim(_reject_controls(value, "option")))
            if cbt_sw_word is "yes" or cbt_sw_word is "true" or cbt_sw_word is "1" or cbt_sw_word is "on" then
                give back yes
            end
            if cbt_sw_word is "no" or cbt_sw_word is "false" or cbt_sw_word is "0" or cbt_sw_word is "off" then
                give back no
            end
        end
        _fail("expected a yes/no option")
        give back fallback
    end
    to _is_finite_number(value)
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
    to _index_limit(value, label, maximum)
        if not is_number(value) then
            _fail(label + " must be a number")
        end
        if not _is_finite_number(value) then
            _fail(label + " must be a finite number")
        end
        if value is not math.floor(value) then
            _fail(label + " must be a whole number")
        end
        if value < 0 then
            _fail(label + " must not be negative")
        end
        if value > maximum then
            _fail(label + " must not exceed " + to_text(maximum))
        end
        give back value
    end
    to _index(value, label)
        give back _index_limit(value, label, CBT_MAX_WIDTH)
    end
    to _pad_index(value, label)
        give back _index_limit(value, label, CBT_MAX_PADDING)
    end
    to _cell_text(value, label)
        if is_text(value) then
            give back value
        end
        if value is nothing then
            give back ""
        end
        if value is yes then
            give back "true"
        end
        if value is no then
            give back "false"
        end
        if is_number(value) then
            if not _is_finite_number(value) then
                _fail(label + " must be a finite number")
            end
            give back to_text(value)
        end
        _fail(label + " must be text, a number, yes/no, or nothing")
        give back ""
    end
    to _repeat(character, count)
        set cbt_rep_text to ""
        set cbt_rep_piece to character
        set cbt_rep_remaining to count
        while cbt_rep_remaining > 0
            set cbt_rep_half to math.floor(cbt_rep_remaining / 2)
            if cbt_rep_half * 2 < cbt_rep_remaining then
                set cbt_rep_text to cbt_rep_text + cbt_rep_piece
            end
            set cbt_rep_remaining to cbt_rep_half
            if cbt_rep_remaining > 0 then
                set cbt_rep_piece to cbt_rep_piece + cbt_rep_piece
            end
        end
        give back cbt_rep_text
    end
    to _char_code(character)
        set cbt_cc_bytes to bytes_from_text(character)
        set cbt_cc_len to length(cbt_cc_bytes)
        if cbt_cc_len is 1 then
            if cbt_cc_bytes[0] <= 127 then
                give back cbt_cc_bytes[0]
            end
            give back -1
        end
        if cbt_cc_len is 2 then
            if cbt_cc_bytes[0] < 194 or cbt_cc_bytes[0] > 223 then
                give back -1
            end
            if cbt_cc_bytes[1] < 128 or cbt_cc_bytes[1] > 191 then
                give back -1
            end
            give back (cbt_cc_bytes[0] - 192) * 64 + (cbt_cc_bytes[1] - 128)
        end
        if cbt_cc_len is 3 then
            if cbt_cc_bytes[0] < 224 or cbt_cc_bytes[0] > 239 then
                give back -1
            end
            if cbt_cc_bytes[1] < 128 or cbt_cc_bytes[1] > 191 then
                give back -1
            end
            if cbt_cc_bytes[2] < 128 or cbt_cc_bytes[2] > 191 then
                give back -1
            end
            if cbt_cc_bytes[0] is 224 and cbt_cc_bytes[1] < 160 then
                give back -1
            end
            if cbt_cc_bytes[0] is 237 and cbt_cc_bytes[1] >= 160 then
                give back -1
            end
            give back (cbt_cc_bytes[0] - 224) * 4096 + (cbt_cc_bytes[1] - 128) * 64 + (cbt_cc_bytes[2] - 128)
        end
        if cbt_cc_len is 4 then
            if cbt_cc_bytes[0] < 240 or cbt_cc_bytes[0] > 244 then
                give back -1
            end
            if cbt_cc_bytes[1] < 128 or cbt_cc_bytes[1] > 191 then
                give back -1
            end
            if cbt_cc_bytes[2] < 128 or cbt_cc_bytes[2] > 191 then
                give back -1
            end
            if cbt_cc_bytes[3] < 128 or cbt_cc_bytes[3] > 191 then
                give back -1
            end
            if cbt_cc_bytes[0] is 240 and cbt_cc_bytes[1] < 144 then
                give back -1
            end
            if cbt_cc_bytes[0] is 244 and cbt_cc_bytes[1] >= 144 then
                give back -1
            end
            give back (cbt_cc_bytes[0] - 240) * 262144 + (cbt_cc_bytes[1] - 128) * 4096 + (cbt_cc_bytes[2] - 128) * 64 + (cbt_cc_bytes[3] - 128)
        end
        give back -1
    end
    to _in_zero_ranges(code)
        if _in_code_ranges(code, CBT_INVISIBLE_FORMAT_RANGES) then
            give back yes
        end
        give back _in_code_ranges(code, CBT_ZERO_RANGES)
    end
    to _char_width(code)
        if code < 0 then
            give back 1
        end
        if code < 32 or code >= 127 and code < 160 then
            give back 0
        end
        if code >= 127995 and code <= 127999 then
            give back 2
        end
        if _in_zero_ranges(code) then
            give back 0
        end
        if _in_code_ranges(code, CBT_CHAR_WIDE_RANGES) then
            give back 2
        end
        give back 1
    end
    to _in_code_ranges(code, ranges)
        set cbt_icr_low to 0
        set cbt_icr_high to length(ranges) - 1
        while cbt_icr_low <= cbt_icr_high
            set cbt_icr_mid to math.floor((cbt_icr_low + cbt_icr_high) / 2)
            if code < ranges[cbt_icr_mid][0] then
                set cbt_icr_high to cbt_icr_mid - 1
            else if code > ranges[cbt_icr_mid][1] then
                set cbt_icr_low to cbt_icr_mid + 1
            else
                give back yes
            end
        end
        give back no
    end
    to _is_emoji_modifier_base(code)
        give back _in_code_ranges(code, CBT_EMOJI_MODIFIER_BASE)
    end
    to _is_emoji_presentation(code)
        give back _in_code_ranges(code, CBT_EMOJI_CHARS)
    end
    to _is_emoji_zwj_base(code)
        give back _in_code_ranges(code, CBT_EMOJI_ZWJ_BASES)
    end
    to _ansi_has_sequence(value)
        if text.index_of(value, CBT_ESC) is not nothing then
            give back yes
        end
        for each cbt_ah_marker in [CBT_C1_CSI, CBT_C1_DCS, CBT_C1_SOS, CBT_C1_OSC, CBT_C1_PM, CBT_C1_APC]
            if text.index_of(value, cbt_ah_marker) is not nothing then
                give back yes
            end
        end
        give back no
    end
    to _ansi_skip_csi(value, start)
        // Use the same strict SGR grammar as the validator and fail closed.
        give back _ansi_valid_sgr(value, start)
    end
    to _ansi_skip_string(value, start)
        set cbt_as_total to length(value)
        if start >= cbt_as_total then
            give back -1
        end
        // Scan to the first terminator in place; never copy a fixed window per sequence.
        set cbt_as_index to start
        set cbt_as_scanned to 0
        while cbt_as_index < cbt_as_total and cbt_as_scanned <= CBT_MAX_OSC
            set cbt_as_char to text.slice(value, cbt_as_index, 1)
            if cbt_as_char is CBT_BEL or cbt_as_char is CBT_C1_ST then
                give back cbt_as_index + 1
            end
            if cbt_as_char is CBT_ESC then
                if cbt_as_index + 1 < cbt_as_total then
                    if text.slice(value, cbt_as_index + 1, 1) is "\\" then
                        give back cbt_as_index + 2
                    end
                end
                give back -1
            end
            set cbt_as_index to cbt_as_index + 1
            set cbt_as_scanned to cbt_as_scanned + 1
        end
        give back -1
    end
    to _ansi_skip_escape(value, start)
        set cbt_ae_index to start + 1
        if cbt_ae_index >= length(value) then
            give back -1
        end
        set cbt_ae_next to text.slice(value, cbt_ae_index, 1)
        if cbt_ae_next is "[" then
            give back _ansi_skip_csi(value, cbt_ae_index + 1)
        end
        if cbt_ae_next is "]" or cbt_ae_next is "P" or cbt_ae_next is "X" or cbt_ae_next is "^" or cbt_ae_next is "_" then
            give back _ansi_skip_string(value, cbt_ae_index + 1)
        end
        set cbt_ae_scanned to 0
        set cbt_ae_total to length(value)
        while cbt_ae_index < cbt_ae_total
            if cbt_ae_scanned > CBT_MAX_PARAMS then
                give back -1
            end
            set cbt_ae_char to text.slice(value, cbt_ae_index, 1)
            if not contains(CBT_INTERMEDIATES, cbt_ae_char) then
                give back cbt_ae_index + 1
            end
            set cbt_ae_index to cbt_ae_index + 1
            set cbt_ae_scanned to cbt_ae_scanned + 1
        end
        give back -1
    end
    to _strip_ansi(value)
        if _ansi_has_sequence(value) is no then
            give back value
        end
        set cbt_sa_parts to []
        set cbt_sa_len to length(value)
        set cbt_sa_index to 0
        while cbt_sa_index < cbt_sa_len
            set cbt_sa_char to text.slice(value, cbt_sa_index, 1)
            if cbt_sa_char is CBT_ESC then
                set cbt_sa_next to _ansi_skip_escape(value, cbt_sa_index)
                if cbt_sa_next < 0 then
                    give back nothing
                end
                set cbt_sa_index to cbt_sa_next
            else if cbt_sa_char is CBT_C1_CSI then
                set cbt_sa_next to _ansi_skip_csi(value, cbt_sa_index + 1)
                if cbt_sa_next < 0 then
                    give back nothing
                end
                set cbt_sa_index to cbt_sa_next
            else if cbt_sa_char is CBT_C1_DCS or cbt_sa_char is CBT_C1_SOS or cbt_sa_char is CBT_C1_OSC or cbt_sa_char is CBT_C1_PM or cbt_sa_char is CBT_C1_APC then
                set cbt_sa_next to _ansi_skip_string(value, cbt_sa_index + 1)
                if cbt_sa_next < 0 then
                    give back nothing
                end
                set cbt_sa_index to cbt_sa_next
            else
                set cbt_sa_parts to push(cbt_sa_parts, cbt_sa_char)
                set cbt_sa_index to cbt_sa_index + 1
            end
        end
        give back text.join(cbt_sa_parts, "")
    end
    to _sgr_number(token)
        if length(token) is 0 then
            give back 0
        end
        if length(token) > 9 then
            give back -1
        end
        set cbt_sn_value to 0
        set cbt_sn_index to 0
        while cbt_sn_index < length(token)
            set cbt_sn_char to text.slice(token, cbt_sn_index, 1)
            set cbt_sn_pos to text.index_of(CBT_DIGITS, cbt_sn_char)
            if cbt_sn_pos is nothing then
                give back -1
            end
            set cbt_sn_value to cbt_sn_value * 10 + cbt_sn_pos
            set cbt_sn_index to cbt_sn_index + 1
        end
        give back cbt_sn_value
    end
    to _sgr_colon_deceptive(token)
        set cbt_sg_parts to text.split(token, ":")
        set cbt_sg_count to length(cbt_sg_parts)
        if cbt_sg_count < 2 then
            give back yes
        end
        set cbt_sg_index to 0
        while cbt_sg_index < cbt_sg_count
            set cbt_sg_comp to cbt_sg_parts[cbt_sg_index]
            if length(cbt_sg_comp) > 9 then
                give back yes
            end
            if length(cbt_sg_comp) > 0 then
                set cbt_sg_val to _sgr_number(cbt_sg_comp)
                if cbt_sg_val < 0 then
                    give back yes
                end
                if cbt_sg_val is 7 or cbt_sg_val is 8 then
                    give back yes
                end
            end
            set cbt_sg_index to cbt_sg_index + 1
        end
        set cbt_sg_head to cbt_sg_parts[0]
        if length(cbt_sg_head) is 0 then
            give back yes
        end
        set cbt_sg_code to _sgr_number(cbt_sg_head)
        if cbt_sg_code < 0 then
            give back yes
        end
        if cbt_sg_code is 4 then
            if cbt_sg_count is not 2 then
                give back yes
            end
            set cbt_sg_style to cbt_sg_parts[1]
            if length(cbt_sg_style) is 0 then
                give back yes
            end
            set cbt_sg_sval to _sgr_number(cbt_sg_style)
            if cbt_sg_sval < 0 or cbt_sg_sval > 5 then
                give back yes
            end
            give back no
        end
        if cbt_sg_code is 38 or cbt_sg_code is 48 or cbt_sg_code is 58 then
            if cbt_sg_count is 3 and cbt_sg_parts[1] is "5" then
                if length(cbt_sg_parts[2]) is 0 then
                    give back yes
                end
                if _sgr_number(cbt_sg_parts[2]) > 255 then
                    give back yes
                end
                give back no
            end
            if cbt_sg_count is 5 and cbt_sg_parts[1] is "2" then
                set cbt_sg_ci to 2
                while cbt_sg_ci < 5
                    if length(cbt_sg_parts[cbt_sg_ci]) is 0 then
                        give back yes
                    end
                    if _sgr_number(cbt_sg_parts[cbt_sg_ci]) > 255 then
                        give back yes
                    end
                    set cbt_sg_ci to cbt_sg_ci + 1
                end
                give back no
            end
            if cbt_sg_count is 6 and cbt_sg_parts[1] is "2" then
                if length(cbt_sg_parts[2]) > 0 then
                    if _sgr_number(cbt_sg_parts[2]) > 255 then
                        give back yes
                    end
                end
                set cbt_sg_cj to 3
                while cbt_sg_cj < 6
                    if length(cbt_sg_parts[cbt_sg_cj]) is 0 then
                        give back yes
                    end
                    if _sgr_number(cbt_sg_parts[cbt_sg_cj]) > 255 then
                        give back yes
                    end
                    set cbt_sg_cj to cbt_sg_cj + 1
                end
                give back no
            end
        end
        give back yes
    end
    to _sgr_is_deceptive(params_text)
        if length(params_text) is 0 then
            give back no
        end
        if _sgr_has_empty_param(params_text) then
            give back yes
        end
        if not contains(params_text, ":") then
            if not contains(params_text, "7") and not contains(params_text, "8") then
                if regex.is_match(params_text, CBT_SGR_LONG_DIGITS_PATTERN) then
                    give back yes
                end
                give back no
            end
        end
        set cbt_sd_parts to text.split(params_text, ";")
        set cbt_sd_count to length(cbt_sd_parts)
        set cbt_sd_index to 0
        while cbt_sd_index < cbt_sd_count
            set cbt_sd_token to cbt_sd_parts[cbt_sd_index]
            if contains(cbt_sd_token, ":") then
                if _sgr_colon_deceptive(cbt_sd_token) then
                    give back yes
                end
                set cbt_sd_index to cbt_sd_index + 1
            else
                if length(cbt_sd_token) > 9 then
                    give back yes
                end
                if length(cbt_sd_token) is 0 then
                    set cbt_sd_code to 0
                else
                    set cbt_sd_code to _sgr_number(cbt_sd_token)
                end
                if cbt_sd_code < 0 then
                    give back yes
                end
                if cbt_sd_code is 7 or cbt_sd_code is 8 then
                    give back yes
                end
                if cbt_sd_code is 38 or cbt_sd_code is 48 or cbt_sd_code is 58 then
                    if cbt_sd_index + 1 >= cbt_sd_count then
                        give back yes
                    end
                    set cbt_sd_next to cbt_sd_parts[cbt_sd_index + 1]
                    if length(cbt_sd_next) > 9 then
                        give back yes
                    end
                    if text.index_of(cbt_sd_next, ":") is not nothing then
                        give back yes
                    end
                    if length(cbt_sd_next) is 0 then
                        set cbt_sd_mode to 0
                    else
                        set cbt_sd_mode to _sgr_number(cbt_sd_next)
                    end
                    if cbt_sd_mode < 0 then
                        give back yes
                    end
                    if cbt_sd_mode is 5 then
                        if cbt_sd_index + 2 >= cbt_sd_count then
                            give back yes
                        end
                        set cbt_sd_v5 to cbt_sd_parts[cbt_sd_index + 2]
                        if length(cbt_sd_v5) is 0 or length(cbt_sd_v5) > 9 or text.index_of(cbt_sd_v5, ":") is not nothing then
                            give back yes
                        end
                        set cbt_sd_v5_num to _sgr_number(cbt_sd_v5)
                        if cbt_sd_v5_num < 0 or cbt_sd_v5_num > 255 then
                            give back yes
                        end
                        set cbt_sd_index to cbt_sd_index + 3
                    else if cbt_sd_mode is 2 then
                        if cbt_sd_index + 4 >= cbt_sd_count then
                            give back yes
                        end
                        set cbt_sd_vk to cbt_sd_index + 2
                        while cbt_sd_vk <= cbt_sd_index + 4
                            set cbt_sd_vt to cbt_sd_parts[cbt_sd_vk]
                            if length(cbt_sd_vt) is 0 or length(cbt_sd_vt) > 9 or text.index_of(cbt_sd_vt, ":") is not nothing then
                                give back yes
                            end
                            set cbt_sd_vt_num to _sgr_number(cbt_sd_vt)
                            if cbt_sd_vt_num < 0 or cbt_sd_vt_num > 255 then
                                give back yes
                            end
                            set cbt_sd_vk to cbt_sd_vk + 1
                        end
                        set cbt_sd_index to cbt_sd_index + 5
                    else
                        give back yes
                    end
                else
                    set cbt_sd_index to cbt_sd_index + 1
                end
            end
        end
        give back no
    end
    to _sgr_chars_ok(value)
        give back regex.is_match(value, CBT_SGR_CHARS_PATTERN)
    end
    to _ascii_visible_text(value)
        give back regex.is_match(value, CBT_ASCII_VISIBLE_PATTERN)
    end
    to _ansi_valid_sgr(value, start)
        set cbt_vs_total to length(value)
        if start >= cbt_vs_total then
            give back -1
        end
        // Walk characters incrementally up to the terminating m / parameter cap.
        // This avoids allocating a 257-char window for every minimal SGR sequence.
        set cbt_vs_limit to start + CBT_MAX_PARAMS + 1
        if cbt_vs_limit > cbt_vs_total then
            set cbt_vs_limit to cbt_vs_total
        end
        set cbt_vs_index to start
        set cbt_vs_digit_run to 0
        set cbt_vs_has_colon to no
        set cbt_vs_has_7 to no
        set cbt_vs_has_8 to no
        while cbt_vs_index < cbt_vs_limit
            set cbt_vs_char to text.slice(value, cbt_vs_index, 1)
            if cbt_vs_char is "m" then
                if _sgr_has_empty_param(text.slice(value, start, cbt_vs_index - start)) then
                    give back -1
                end
                if cbt_vs_has_colon or cbt_vs_has_7 or cbt_vs_has_8 then
                    set cbt_vs_params to text.slice(value, start, cbt_vs_index - start)
                    if _sgr_is_deceptive(cbt_vs_params) then
                        give back -1
                    end
                end
                give back cbt_vs_index + 1
            end
            if cbt_vs_char is ":" then
                set cbt_vs_has_colon to yes
                set cbt_vs_digit_run to 0
            else if cbt_vs_char is ";" then
                set cbt_vs_digit_run to 0
            else if cbt_vs_char is "0" or cbt_vs_char is "1" or cbt_vs_char is "2" or cbt_vs_char is "3" or cbt_vs_char is "4" or cbt_vs_char is "5" or cbt_vs_char is "6" or cbt_vs_char is "7" or cbt_vs_char is "8" or cbt_vs_char is "9" then
                if cbt_vs_char is "7" then
                    set cbt_vs_has_7 to yes
                end
                if cbt_vs_char is "8" then
                    set cbt_vs_has_8 to yes
                end
                set cbt_vs_digit_run to cbt_vs_digit_run + 1
                if cbt_vs_digit_run > 9 then
                    give back -1
                end
            else
                give back -1
            end
            set cbt_vs_index to cbt_vs_index + 1
        end
        give back -1
    end
    to _uri_has_forbidden(value)
        for each cbt_uf_bad in ["\\", "\"", "'", "<", ">", "`", "{", "}", "|", "^"]
            if text.index_of(value, cbt_uf_bad) is not nothing then
                give back yes
            end
        end
        give back no
    end
    to _uri_label_all_digits(label)
        if length(label) is 0 then
            give back no
        end
        set cbt_uld_index to 0
        while cbt_uld_index < length(label)
            if text.index_of(CBT_DIGITS, text.slice(label, cbt_uld_index, 1)) is nothing then
                give back no
            end
            set cbt_uld_index to cbt_uld_index + 1
        end
        give back yes
    end
    to _uri_host_ok(host)
        if length(host) is 0 or length(host) > 253 then
            give back no
        end
        if text.slice(host, 0, 1) is "." or text.slice(host, length(host) - 1, 1) is "." then
            give back no
        end
        set cbt_uh_labels to text.split(host, ".")
        set cbt_uh_all_numeric to yes
        for each cbt_uh_label in cbt_uh_labels
            if length(cbt_uh_label) is 0 or length(cbt_uh_label) > 63 then
                give back no
            end
            if text.slice(cbt_uh_label, 0, 1) is "-" or text.slice(cbt_uh_label, length(cbt_uh_label) - 1, 1) is "-" then
                give back no
            end
            set cbt_uh_index to 0
            while cbt_uh_index < length(cbt_uh_label)
                if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-", text.slice(cbt_uh_label, cbt_uh_index, 1)) is nothing then
                    give back no
                end
                set cbt_uh_index to cbt_uh_index + 1
            end
            if _uri_label_all_digits(cbt_uh_label) is no then
                set cbt_uh_all_numeric to no
            end
            // Reject hexadecimal integer/octal-style spoofed hosts such as 0x7f000001.
            if length(cbt_uh_label) > 1 and text.slice(cbt_uh_label, 0, 1) is "0" then
                set cbt_uh_rest to text.slice(cbt_uh_label, 1, length(cbt_uh_label) - 1)
                set cbt_uh_is_hex to yes
                if length(cbt_uh_rest) > 1 and (text.slice(cbt_uh_rest, 0, 1) is "x" or text.slice(cbt_uh_rest, 0, 1) is "X") then
                    set cbt_uh_hex_tail to text.slice(cbt_uh_rest, 1, length(cbt_uh_rest) - 1)
                    set cbt_uh_is_hex to yes
                    set cbt_uh_hindex to 0
                    while cbt_uh_hindex < length(cbt_uh_hex_tail)
                        if text.index_of("0123456789abcdefABCDEF", text.slice(cbt_uh_hex_tail, cbt_uh_hindex, 1)) is nothing then
                            set cbt_uh_is_hex to no
                        end
                        set cbt_uh_hindex to cbt_uh_hindex + 1
                    end
                    if cbt_uh_is_hex then
                        give back no
                    end
                end
            end
        end
        // Numeric-only hosts must be canonical dotted-quad IPv4 addresses.
        if cbt_uh_all_numeric then
            if _uri_ipv4_ok(host) is no then
                give back no
            end
        end
        // Reject single-label decimal integer hosts (e.g. 2130706433) which are non-canonical.
        if length(cbt_uh_labels) is 1 and _uri_label_all_digits(cbt_uh_labels[0]) then
            give back no
        end
        give back yes
    end
    to _uri_port_ok(port)
        if length(port) is 0 or length(port) > 5 then
            give back no
        end
        set cbt_up_index to 0
        while cbt_up_index < length(port)
            if text.index_of(CBT_DIGITS, text.slice(port, cbt_up_index, 1)) is nothing then
                give back no
            end
            set cbt_up_index to cbt_up_index + 1
        end
        if to_number(port) > 65535 then
            give back no
        end
        give back yes
    end
    to _uri_ipv4_ok(value)
        set cbt_u4_parts to text.split(value, ".")
        if length(cbt_u4_parts) is not 4 then
            give back no
        end
        for each cbt_u4_part in cbt_u4_parts
            if length(cbt_u4_part) is 0 or length(cbt_u4_part) > 3 then
                give back no
            end
            if length(cbt_u4_part) > 1 and text.slice(cbt_u4_part, 0, 1) is "0" then
                give back no
            end
            set cbt_u4_index to 0
            while cbt_u4_index < length(cbt_u4_part)
                if text.index_of(CBT_DIGITS, text.slice(cbt_u4_part, cbt_u4_index, 1)) is nothing then
                    give back no
                end
                set cbt_u4_index to cbt_u4_index + 1
            end
            if to_number(cbt_u4_part) > 255 then
                give back no
            end
        end
        give back yes
    end
    to _uri_ipv6_side_count(side)
        if length(side) is 0 then
            give back 0
        end
        set cbt_u6_parts to text.split(side, ":")
        set cbt_u6_count to 0
        set cbt_u6_index to 0
        while cbt_u6_index < length(cbt_u6_parts)
            set cbt_u6_part to cbt_u6_parts[cbt_u6_index]
            if length(cbt_u6_part) is 0 then
                give back -1
            end
            if contains(cbt_u6_part, ".") then
                if cbt_u6_index is not length(cbt_u6_parts) - 1 then
                    give back -1
                end
                if _uri_ipv4_ok(cbt_u6_part) is no then
                    give back -1
                end
                set cbt_u6_count to cbt_u6_count + 2
            else
                if length(cbt_u6_part) > 4 then
                    give back -1
                end
                set cbt_u6_pos to 0
                while cbt_u6_pos < length(cbt_u6_part)
                    if text.index_of("0123456789abcdefABCDEF", text.slice(cbt_u6_part, cbt_u6_pos, 1)) is nothing then
                        give back -1
                    end
                    set cbt_u6_pos to cbt_u6_pos + 1
                end
                set cbt_u6_count to cbt_u6_count + 1
            end
            set cbt_u6_index to cbt_u6_index + 1
        end
        give back cbt_u6_count
    end
    to _uri_ipv6_ok(inner)
        if length(inner) is 0 or length(inner) > 45 then
            give back no
        end
        if contains(inner, "::") then
            set cbt_u6_parts to text.split(inner, "::")
            if length(cbt_u6_parts) is not 2 then
                give back no
            end
            if contains(cbt_u6_parts[0], ".") then
                give back no
            end
            set cbt_u6_left to _uri_ipv6_side_count(cbt_u6_parts[0])
            if cbt_u6_left < 0 then
                give back no
            end
            set cbt_u6_right to _uri_ipv6_side_count(cbt_u6_parts[1])
            if cbt_u6_right < 0 then
                give back no
            end
            if cbt_u6_left + cbt_u6_right > 7 then
                give back no
            end
            give back yes
        end
        if not contains(inner, ":") then
            give back no
        end
        if _uri_ipv6_side_count(inner) is not 8 then
            give back no
        end
        give back yes
    end
    to _valid_uri(uri)
        if length(uri) > CBT_MAX_URI then
            give back no
        end
        set cbt_vu_colon to text.index_of(uri, ":")
        if cbt_vu_colon is nothing then
            give back no
        end
        if cbt_vu_colon <= 0 then
            give back no
        end
        set cbt_vu_scheme to text.lowercase(text.slice(uri, 0, cbt_vu_colon))
        set cbt_vu_rest to text.slice(uri, cbt_vu_colon + 1, length(uri) - cbt_vu_colon - 1)
        if cbt_vu_scheme is "https" or cbt_vu_scheme is "http" then
            if length(cbt_vu_rest) < 2 then
                give back no
            end
            if text.slice(cbt_vu_rest, 0, 2) is not "//" then
                give back no
            end
            if _uri_has_forbidden(cbt_vu_rest) then
                give back no
            end
            set cbt_vu_after to text.slice(cbt_vu_rest, 2, length(cbt_vu_rest) - 2)
            if length(cbt_vu_after) is 0 then
                give back no
            end
            set cbt_vu_auth_end to length(cbt_vu_after)
            for each cbt_vu_delim in ["/", "?", "#"]
                set cbt_vu_dpos to text.index_of(cbt_vu_after, cbt_vu_delim)
                if cbt_vu_dpos is not nothing then
                    if cbt_vu_dpos < cbt_vu_auth_end then
                        set cbt_vu_auth_end to cbt_vu_dpos
                    end
                end
            end
            set cbt_vu_authority to text.slice(cbt_vu_after, 0, cbt_vu_auth_end)
            if length(cbt_vu_authority) is 0 then
                give back no
            end
            // Reject userinfo entirely to avoid authority/path confusion.
            if contains(cbt_vu_authority, "@") then
                give back no
            end
            if text.slice(cbt_vu_authority, 0, 1) is "[" then
                set cbt_vu_close to text.index_of(cbt_vu_authority, "]")
                if cbt_vu_close is nothing then
                    give back no
                end
                if cbt_vu_close <= 1 then
                    give back no
                end
                set cbt_vu_inner to text.slice(cbt_vu_authority, 1, cbt_vu_close - 1)
                if _uri_ipv6_ok(cbt_vu_inner) is no then
                    give back no
                end
                set cbt_vu_tail to text.slice(cbt_vu_authority, cbt_vu_close + 1, length(cbt_vu_authority) - cbt_vu_close - 1)
                if length(cbt_vu_tail) is 0 then
                    give back yes
                end
                if text.slice(cbt_vu_tail, 0, 1) is not ":" then
                    give back no
                end
                if _uri_port_ok(text.slice(cbt_vu_tail, 1, length(cbt_vu_tail) - 1)) is no then
                    give back no
                end
                give back yes
            end
            if contains(cbt_vu_authority, "[") or contains(cbt_vu_authority, "]") then
                give back no
            end
            set cbt_vu_hostport to text.split(cbt_vu_authority, ":")
            if length(cbt_vu_hostport) > 2 then
                give back no
            end
            if _uri_host_ok(cbt_vu_hostport[0]) is no then
                give back no
            end
            if length(cbt_vu_hostport) is 2 then
                if _uri_port_ok(cbt_vu_hostport[1]) is no then
                    give back no
                end
            end
            give back yes
        end
        if cbt_vu_scheme is "mailto" then
            if length(cbt_vu_rest) is 0 then
                give back no
            end
            if _uri_has_forbidden(cbt_vu_rest) then
                give back no
            end
            set cbt_vu_mail to text.split(cbt_vu_rest, "@")
            if length(cbt_vu_mail) is not 2 then
                give back no
            end
            if length(cbt_vu_mail[0]) is 0 or length(cbt_vu_mail[1]) is 0 then
                give back no
            end
            set cbt_vu_li to 0
            while cbt_vu_li < length(cbt_vu_mail[0])
                if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._%+-", text.slice(cbt_vu_mail[0], cbt_vu_li, 1)) is nothing then
                    give back no
                end
                set cbt_vu_li to cbt_vu_li + 1
            end
            if _uri_host_ok(cbt_vu_mail[1]) is no then
                give back no
            end
            give back yes
        end
        give back no
    end
    to _parse_osc8(value, start)
        set cbt_po_total to length(value)
        if start + 2 > cbt_po_total then
            give back nothing
        end
        if text.slice(value, start, 2) is not "8;" then
            give back nothing
        end
        set cbt_po_params_start to start + 2
        set cbt_po_params_index to cbt_po_params_start
        set cbt_po_params_len to 0
        set cbt_po_semi to nothing
        while cbt_po_params_index < cbt_po_total and cbt_po_params_len <= CBT_MAX_PARAMS
            if text.slice(value, cbt_po_params_index, 1) is ";" then
                set cbt_po_semi to cbt_po_params_len
                break
            end
            set cbt_po_params_index to cbt_po_params_index + 1
            set cbt_po_params_len to cbt_po_params_len + 1
        end
        if cbt_po_semi is nothing then
            give back nothing
        end
        if cbt_po_semi > CBT_MAX_PARAMS then
            give back nothing
        end
        set cbt_po_params to text.slice(value, cbt_po_params_start, cbt_po_semi)
        if _ascii_visible_text(cbt_po_params) is no then
            give back nothing
        end
        set cbt_po_uri_start to cbt_po_params_start + cbt_po_semi + 1
        if cbt_po_uri_start - start > CBT_MAX_OSC then
            give back nothing
        end
        if cbt_po_uri_start > cbt_po_total then
            give back nothing
        end
        // Locate the first OSC terminator incrementally instead of slicing a
        // fixed 2051-char window for every hyperlink.
        set cbt_po_term to nothing
        set cbt_po_term_kind to ""
        set cbt_po_scan to cbt_po_uri_start
        set cbt_po_offset to 0
        set cbt_po_scan_limit to cbt_po_uri_start + CBT_MAX_URI + 2
        if cbt_po_scan_limit > cbt_po_total then
            set cbt_po_scan_limit to cbt_po_total
        end
        while cbt_po_scan < cbt_po_scan_limit
            set cbt_po_char to text.slice(value, cbt_po_scan, 1)
            if cbt_po_char is CBT_BEL then
                set cbt_po_term to cbt_po_offset
                set cbt_po_term_kind to "bel"
                break
            end
            if cbt_po_char is CBT_C1_ST then
                set cbt_po_term to cbt_po_offset
                set cbt_po_term_kind to "st"
                break
            end
            if cbt_po_char is CBT_ESC then
                set cbt_po_term to cbt_po_offset
                set cbt_po_term_kind to "esc"
                break
            end
            set cbt_po_scan to cbt_po_scan + 1
            set cbt_po_offset to cbt_po_offset + 1
        end
        if cbt_po_term is nothing then
            give back nothing
        end
        set cbt_po_term_abs to cbt_po_uri_start + cbt_po_term
        if cbt_po_term_abs - start > CBT_MAX_OSC then
            give back nothing
        end
        if cbt_po_term_abs - cbt_po_uri_start > CBT_MAX_URI then
            give back nothing
        end
        set cbt_po_end to -1
        if cbt_po_term_kind is "esc" then
            if cbt_po_term_abs + 1 >= cbt_po_total then
                give back nothing
            end
            if text.slice(value, cbt_po_term_abs + 1, 1) is not "\\" then
                give back nothing
            end
            set cbt_po_end to cbt_po_term_abs + 2
        else
            set cbt_po_end to cbt_po_term_abs + 1
        end
        set cbt_po_uri to text.slice(value, cbt_po_uri_start, cbt_po_term_abs - cbt_po_uri_start)
        if _ascii_visible_text(cbt_po_uri) is no then
            give back nothing
        end
        set cbt_po_close to no
        if length(cbt_po_uri) is 0 then
            // OSC-8 closing sequences must be exactly "8;;" with no params.
            if length(cbt_po_params) > 0 then
                give back nothing
            end
            set cbt_po_close to yes
        else
            if _valid_uri(cbt_po_uri) is no then
                give back nothing
            end
        end
        give back {stop: cbt_po_end, uri: cbt_po_uri, close: cbt_po_close}
    end
    to _default_policy()
        give back {sgr: no, links: no, strip: no, mismatch: no}
    end
    to _first_option(options, names, fallback)
        set cbt_fo_selected to fallback
        set cbt_fo_have to no
        for each cbt_fo_name in names
            if _has(options, cbt_fo_name) then
                set cbt_fo_raw to _field(options, cbt_fo_name, fallback)
                if cbt_fo_raw is not nothing then
                    set cbt_fo_value to _switch(cbt_fo_raw, fallback)
                    if not cbt_fo_have then
                        set cbt_fo_selected to cbt_fo_value
                        set cbt_fo_have to yes
                    end
                end
            end
        end
        give back cbt_fo_selected
    end
    to _policy(options)
        set cbt_pol_sgr to _first_option(options, ["allow_sgr", "allow_ansi", "allow_escape", "allow_escapes", "sgr", "ansi"], no)
        set cbt_pol_links to _first_option(options, ["allow_links", "allow_hyperlinks", "allow_osc8", "hyperlinks", "links", "osc8"], no)
        set cbt_pol_strip to _first_option(options, ["strip_ansi", "strip_escapes", "sanitize", "sanitize_ansi", "strip_controls"], no)
        set cbt_pol_mismatch to _first_option(options, ["allow_link_text_mismatch", "allow_mismatched_links", "link_text_mismatch"], no)
        give back {sgr: cbt_pol_sgr, links: cbt_pol_links, strip: cbt_pol_strip, mismatch: cbt_pol_mismatch}
    end
    to _osc8_update(record, policy, state)
        if record.close then
            if state.active is no then
                _fail("unmatched OSC-8 hyperlink close sequence")
            end
            if policy.strip is no then
                if policy.links is no then
                    _fail("hyperlinks are disabled; enable allow_links to preserve OSC-8" )
                end
                if policy.mismatch is no and state.text is not state.uri then
                    _fail("OSC-8 hyperlink text does not match its URI")
                end
            end
            give back {active: no, uri: "", text: ""}
        end
        if state.active then
            _fail("nested OSC-8 hyperlinks are not allowed")
        end
        if policy.strip is no and policy.links is no then
            _fail("hyperlinks are disabled; enable allow_links to preserve OSC-8" )
        end
        give back {active: yes, uri: record.uri, text: ""}
    end
    to _ascii_printable(value)
        give back regex.is_match(value, CBT_ASCII_PRINTABLE_PATTERN)
    end
    to _safe_osc8_strip(value)
        // Fast, bounded structural check for streams made only of printable
        // ASCII text and safe OSC-8 open/close sequences. Returns the text with
        // escape tokens removed, or nothing when detailed scanning is needed.
        // Markers ensure links are strictly paired and non-nested.
        if regex.is_match(value, CBT_SAFE_OVERLONG_OSC8_PATTERN) then
            give back nothing
        end
        set cbt_sos_stripped to regex.replace(value, CBT_SAFE_OSC8_OPEN_PATTERN, "")
        set cbt_sos_stripped to regex.replace(cbt_sos_stripped, CBT_SAFE_OSC8_CLOSE_PATTERN, "")
        if _ascii_printable(cbt_sos_stripped) is no then
            give back nothing
        end
        set cbt_sos_marked to regex.replace(value, CBT_SAFE_OSC8_OPEN_PATTERN, "\u0001")
        set cbt_sos_marked to regex.replace(cbt_sos_marked, CBT_SAFE_OSC8_CLOSE_PATTERN, "\u0002")
        set cbt_sos_markers to regex.replace(cbt_sos_marked, "[ -~]+", "")
        if regex.is_match(cbt_sos_markers, "\\A(?:\\u0001\\u0002)*\\z") is no then
            give back nothing
        end
        give back cbt_sos_stripped
    end
    to _sgr_has_empty_param(params_text)
        if length(params_text) is 0 then
            give back no
        end
        set cbt_hep_parts to text.split(params_text, ";")
        set cbt_hep_index to 0
        while cbt_hep_index < length(cbt_hep_parts)
            if length(cbt_hep_parts[cbt_hep_index]) is 0 then
                give back yes
            end
            set cbt_hep_index to cbt_hep_index + 1
        end
        give back no
    end
    to _sgr_state_after(params_text, was_open)
        // Parse SGR parameters sequentially so extended color arguments
        // (38/48/58;5;n and 38/48/58;2;r;g;b) are consumed as arguments and
        // cannot masquerade as a trailing reset code.
        if length(params_text) is 0 then
            give back no
        end
        // Empty top-level parameters are ambiguous across terminals; fail
        // closed by treating the style as still open.
        if _sgr_has_empty_param(params_text) then
            give back yes
        end
        // Fast path for ordinary SGR parameter lists with no extended color or
        // colon-form tokens: only the final semicolon token can decide reset.
        if text.index_of(params_text, ":") is nothing and text.index_of(params_text, "38") is nothing and text.index_of(params_text, "48") is nothing and text.index_of(params_text, "58") is nothing then
            set cbt_ss_last to text.last_index_of(params_text, ";")
            set cbt_ss_tail to params_text
            if cbt_ss_last is not nothing then
                set cbt_ss_tail to text.slice(params_text, cbt_ss_last + 1, length(params_text) - cbt_ss_last - 1)
            end
            if length(cbt_ss_tail) is 0 then
                give back yes
            end
            set cbt_ss_tail_code to _sgr_number(cbt_ss_tail)
            if cbt_ss_tail_code is 0 then
                give back no
            end
            give back yes
        end
        set cbt_ss_parts to text.split(params_text, ";")
        set cbt_ss_total to length(cbt_ss_parts)
        set cbt_ss_index to 0
        set cbt_ss_open to was_open
        while cbt_ss_index < cbt_ss_total
            set cbt_ss_token to cbt_ss_parts[cbt_ss_index]
            if text.index_of(cbt_ss_token, ":") is not nothing then
                // Valid colon-form extended color/underline tokens only set
                // attributes; fail closed if their leading code is ambiguous.
                set cbt_ss_colon_pos to text.index_of(cbt_ss_token, ":")
                set cbt_ss_colon_head to text.slice(cbt_ss_token, 0, cbt_ss_colon_pos)
                if length(cbt_ss_colon_head) is 0 then
                    give back yes
                end
                set cbt_ss_colon_code to _sgr_number(cbt_ss_colon_head)
                if cbt_ss_colon_code < 0 or cbt_ss_colon_code is 0 then
                    give back yes
                end
                set cbt_ss_open to yes
                set cbt_ss_index to cbt_ss_index + 1
            else
                if length(cbt_ss_token) is 0 then
                    give back yes
                end
                set cbt_ss_code to _sgr_number(cbt_ss_token)
                if cbt_ss_code < 0 then
                    give back yes
                end
                if cbt_ss_code is 38 or cbt_ss_code is 48 or cbt_ss_code is 58 then
                    if cbt_ss_index + 1 >= cbt_ss_total then
                        give back yes
                    end
                    set cbt_ss_mode_token to cbt_ss_parts[cbt_ss_index + 1]
                    if length(cbt_ss_mode_token) is 0 then
                        give back yes
                    end
                    set cbt_ss_mode to _sgr_number(cbt_ss_mode_token)
                    if cbt_ss_mode is 5 then
                        if cbt_ss_index + 2 >= cbt_ss_total then
                            give back yes
                        end
                        if length(cbt_ss_parts[cbt_ss_index + 2]) is 0 then
                            give back yes
                        end
                        set cbt_ss_advance to 3
                    else if cbt_ss_mode is 2 then
                        if cbt_ss_index + 4 >= cbt_ss_total then
                            give back yes
                        end
                        set cbt_ss_arg_index to 2
                        while cbt_ss_arg_index <= 4
                            if length(cbt_ss_parts[cbt_ss_index + cbt_ss_arg_index]) is 0 then
                                give back yes
                            end
                            set cbt_ss_arg_index to cbt_ss_arg_index + 1
                        end
                        set cbt_ss_advance to 5
                    else
                        give back yes
                    end
                    set cbt_ss_open to yes
                    set cbt_ss_index to cbt_ss_index + cbt_ss_advance
                else
                    if cbt_ss_code is 0 then
                        set cbt_ss_open to no
                    else
                        set cbt_ss_open to yes
                    end
                    set cbt_ss_index to cbt_ss_index + 1
                end
            end
        end
        give back cbt_ss_open
    end
    to _bytes_text_range(source, start, finish)
        set cbt_btr_bytes to []
        set cbt_btr_index to start
        while cbt_btr_index < finish
            set cbt_btr_bytes to push(cbt_btr_bytes, source[cbt_btr_index])
            set cbt_btr_index to cbt_btr_index + 1
        end
        give back bytes.text(cbt_btr_bytes)
    end
    to _ascii_sgr_end_bytes(source, start)
        set cbt_asb_total to length(source)
        if start >= cbt_asb_total then
            give back -1
        end
        set cbt_asb_limit to start + CBT_MAX_PARAMS + 1
        if cbt_asb_limit > cbt_asb_total then
            set cbt_asb_limit to cbt_asb_total
        end
        set cbt_asb_index to start
        set cbt_asb_digit_run to 0
        set cbt_asb_has_colon to no
        set cbt_asb_has_7 to no
        set cbt_asb_has_8 to no
        while cbt_asb_index < cbt_asb_limit
            set cbt_asb_byte to source[cbt_asb_index]
            if cbt_asb_byte is 109 then
                if _sgr_has_empty_param(_bytes_text_range(source, start, cbt_asb_index)) then
                    give back -1
                end
                if cbt_asb_has_colon or cbt_asb_has_7 or cbt_asb_has_8 then
                    if _sgr_is_deceptive(_bytes_text_range(source, start, cbt_asb_index)) then
                        give back -1
                    end
                end
                give back cbt_asb_index + 1
            end
            if cbt_asb_byte is 58 then
                set cbt_asb_has_colon to yes
                set cbt_asb_digit_run to 0
            else if cbt_asb_byte is 59 then
                set cbt_asb_digit_run to 0
            else if cbt_asb_byte >= 48 and cbt_asb_byte <= 57 then
                if cbt_asb_byte is 55 then
                    set cbt_asb_has_7 to yes
                end
                if cbt_asb_byte is 56 then
                    set cbt_asb_has_8 to yes
                end
                set cbt_asb_digit_run to cbt_asb_digit_run + 1
                if cbt_asb_digit_run > 9 then
                    give back -1
                end
            else
                give back -1
            end
            set cbt_asb_index to cbt_asb_index + 1
        end
        give back -1
    end
    to _ascii_osc_parse_bytes(source, start)
        set cbt_aob_total to length(source)
        if start + 2 > cbt_aob_total then
            give back nothing
        end
        if source[start] is not 56 or source[start + 1] is not 59 then
            give back nothing
        end
        set cbt_aob_params_start to start + 2
        set cbt_aob_index to cbt_aob_params_start
        set cbt_aob_params_len to 0
        set cbt_aob_semi to nothing
        while cbt_aob_index < cbt_aob_total and cbt_aob_params_len <= CBT_MAX_PARAMS
            set cbt_aob_byte to source[cbt_aob_index]
            if cbt_aob_byte is 59 then
                set cbt_aob_semi to cbt_aob_params_len
                break
            end
            if cbt_aob_byte < 33 or cbt_aob_byte > 126 then
                give back nothing
            end
            set cbt_aob_index to cbt_aob_index + 1
            set cbt_aob_params_len to cbt_aob_params_len + 1
        end
        if cbt_aob_semi is nothing then
            give back nothing
        end
        if cbt_aob_semi > CBT_MAX_PARAMS then
            give back nothing
        end
        set cbt_aob_uri_start to cbt_aob_params_start + cbt_aob_semi + 1
        if cbt_aob_uri_start - start > CBT_MAX_OSC then
            give back nothing
        end
        if cbt_aob_uri_start > cbt_aob_total then
            give back nothing
        end
        set cbt_aob_term to nothing
        set cbt_aob_term_kind to ""
        set cbt_aob_scan to cbt_aob_uri_start
        set cbt_aob_offset to 0
        set cbt_aob_scan_limit to cbt_aob_uri_start + CBT_MAX_URI + 2
        if cbt_aob_scan_limit > cbt_aob_total then
            set cbt_aob_scan_limit to cbt_aob_total
        end
        while cbt_aob_scan < cbt_aob_scan_limit
            set cbt_aob_byte to source[cbt_aob_scan]
            if cbt_aob_byte is 7 then
                set cbt_aob_term to cbt_aob_offset
                set cbt_aob_term_kind to "bel"
                break
            end
            if cbt_aob_byte is 156 then
                set cbt_aob_term to cbt_aob_offset
                set cbt_aob_term_kind to "st"
                break
            end
            if cbt_aob_byte is 27 then
                set cbt_aob_term to cbt_aob_offset
                set cbt_aob_term_kind to "esc"
                break
            end
            set cbt_aob_scan to cbt_aob_scan + 1
            set cbt_aob_offset to cbt_aob_offset + 1
        end
        if cbt_aob_term is nothing then
            give back nothing
        end
        set cbt_aob_term_abs to cbt_aob_uri_start + cbt_aob_term
        if cbt_aob_term_abs - start > CBT_MAX_OSC then
            give back nothing
        end
        if cbt_aob_term_abs - cbt_aob_uri_start > CBT_MAX_URI then
            give back nothing
        end
        set cbt_aob_end to -1
        if cbt_aob_term_kind is "esc" then
            if cbt_aob_term_abs + 1 >= cbt_aob_total then
                give back nothing
            end
            if source[cbt_aob_term_abs + 1] is not 92 then
                give back nothing
            end
            set cbt_aob_end to cbt_aob_term_abs + 2
        else
            set cbt_aob_end to cbt_aob_term_abs + 1
        end
        set cbt_aob_uri_index to cbt_aob_uri_start
        while cbt_aob_uri_index < cbt_aob_term_abs
            set cbt_aob_uri_byte to source[cbt_aob_uri_index]
            if cbt_aob_uri_byte < 33 or cbt_aob_uri_byte > 126 then
                give back nothing
            end
            set cbt_aob_uri_index to cbt_aob_uri_index + 1
        end
        set cbt_aob_uri_len to cbt_aob_term_abs - cbt_aob_uri_start
        set cbt_aob_close to no
        set cbt_aob_uri to ""
        if cbt_aob_uri_len is 0 then
            if cbt_aob_params_len > 0 then
                give back nothing
            end
            set cbt_aob_close to yes
        else
            set cbt_aob_uri to _bytes_text_range(source, cbt_aob_uri_start, cbt_aob_term_abs)
            if _valid_uri(cbt_aob_uri) is no then
                give back nothing
            end
        end
        give back {stop: cbt_aob_end, uri: cbt_aob_uri, close: cbt_aob_close}
    end
    to _ansi_skip_escape_bytes(source, index)
        set cbt_aseb_total to length(source)
        if index + 1 >= cbt_aseb_total then
            give back -1
        end
        set cbt_aseb_next to source[index + 1]
        if cbt_aseb_next is 91 then
            give back _ascii_sgr_end_bytes(source, index + 2)
        end
        if cbt_aseb_next is 93 then
            set cbt_aseb_rec to _ascii_osc_parse_bytes(source, index + 2)
            if cbt_aseb_rec is nothing then
                give back -1
            end
            give back cbt_aseb_rec.stop
        end
        give back -1
    end
    to _ascii_display_width_limit(value, limit)
        set cbt_adw_source to bytes.from_text(value)
        set cbt_adw_total to length(cbt_adw_source)
        set cbt_adw_index to 0
        set cbt_adw_width to 0
        while cbt_adw_index < cbt_adw_total
            set cbt_adw_byte to cbt_adw_source[cbt_adw_index]
            if cbt_adw_byte is 27 then
                set cbt_adw_next to _ansi_skip_escape_bytes(cbt_adw_source, cbt_adw_index)
                if cbt_adw_next < 0 then
                    _fail("text contains a malformed escape sequence")
                    give back 0
                end
                set cbt_adw_index to cbt_adw_next
            else
                if cbt_adw_byte >= 32 and cbt_adw_byte is not 127 then
                    set cbt_adw_width to cbt_adw_width + 1
                end
                set cbt_adw_index to cbt_adw_index + 1
                if limit is not nothing then
                    if cbt_adw_width > limit then
                        give back limit + 1
                    end
                end
            end
        end
        give back cbt_adw_width
    end
    to _validate_ascii_control_text(value, label, policy)
        set cbt_vac_source to bytes.from_text(value)
        set cbt_vac_total to length(cbt_vac_source)
        set cbt_vac_index to 0
        set cbt_vac_parts to []
        set cbt_vac_sgr_open to no
        set cbt_vac_active to no
        set cbt_vac_uri to ""
        set cbt_vac_text_bytes to []
        while cbt_vac_index < cbt_vac_total
            set cbt_vac_byte to cbt_vac_source[cbt_vac_index]
            if cbt_vac_byte is 27 then
                if cbt_vac_index + 1 >= cbt_vac_total then
                    _fail(label + " contains a truncated escape sequence")
                end
                set cbt_vac_next to cbt_vac_source[cbt_vac_index + 1]
                if cbt_vac_next is 91 then
                    set cbt_vac_end to _ascii_sgr_end_bytes(cbt_vac_source, cbt_vac_index + 2)
                    if cbt_vac_end < 0 then
                        _fail(label + " contains a malformed or deceptive SGR sequence")
                    end
                    if policy.strip is no and policy.sgr is no then
                        _fail(label + " contains escape sequences; enable allow_ansi to preserve SGR")
                    end
                    if cbt_vac_end is cbt_vac_index + 3 then
                        set cbt_vac_sgr_open to no
                    else
                        set cbt_vac_params to _bytes_text_range(cbt_vac_source, cbt_vac_index + 2, cbt_vac_end - 1)
                        set cbt_vac_sgr_open to _sgr_state_after(cbt_vac_params, cbt_vac_sgr_open)
                    end
                    set cbt_vac_index to cbt_vac_end
                else if cbt_vac_next is 93 then
                    set cbt_vac_rec to _ascii_osc_parse_bytes(cbt_vac_source, cbt_vac_index + 2)
                    if cbt_vac_rec is nothing then
                        _fail(label + " contains a malformed or unsafe OSC-8 sequence")
                    end
                    set cbt_vac_state to {active: cbt_vac_active, uri: cbt_vac_uri, text: ""}
                    if cbt_vac_active then
                        set cbt_vac_state.text to bytes.text(cbt_vac_text_bytes)
                    end
                    set cbt_vac_new to _osc8_update(cbt_vac_rec, policy, cbt_vac_state)
                    set cbt_vac_active to cbt_vac_new.active
                    set cbt_vac_uri to cbt_vac_new.uri
                    set cbt_vac_text_bytes to []
                    set cbt_vac_index to cbt_vac_rec.stop
                else
                    _fail(label + " contains an unsupported escape sequence")
                end
            else
                if cbt_vac_byte < 32 or cbt_vac_byte is 127 then
                    _fail(label + " must not contain line breaks or control characters")
                end
                if cbt_vac_active then
                    set cbt_vac_text_bytes to push(cbt_vac_text_bytes, cbt_vac_byte)
                end
                if policy.strip then
                    set cbt_vac_parts to push(cbt_vac_parts, cbt_vac_byte)
                end
                set cbt_vac_index to cbt_vac_index + 1
            end
        end
        if cbt_vac_active then
            _fail(label + " contains an unclosed OSC-8 hyperlink")
        end
        if policy.strip then
            give back bytes.text(cbt_vac_parts)
        end
        if cbt_vac_sgr_open then
            give back value + CBT_ESC + "[0m"
        end
        give back value
    end
    to _has_raw_control(value)
        give back regex.is_match(value, CBT_RAW_CONTROL_PATTERN)
    end
    to _has_invalid_utf8(value)
        set cbt_iu_len to length(value)
        set cbt_iu_index to 0
        while cbt_iu_index < cbt_iu_len
            if _char_code(text.slice(value, cbt_iu_index, 1)) < 0 then
                give back yes
            end
            set cbt_iu_index to cbt_iu_index + 1
        end
        give back no
    end
    to _has_invalid_format(value)
        set cbt_hf_len to length(value)
        set cbt_hf_index to 0
        while cbt_hf_index < cbt_hf_len
            set cbt_hf_code to _char_code(text.slice(value, cbt_hf_index, 1))
            if _is_invisible_format_code(cbt_hf_code) then
                give back yes
            end
            set cbt_hf_index to cbt_hf_index + 1
        end
        give back no
    end
    to _has_invalid_text(value)
        set cbt_it_len to length(value)
        set cbt_it_index to 0
        while cbt_it_index < cbt_it_len
            if _char_code(text.slice(value, cbt_it_index, 1)) < 0 then
                give back yes
            end
            set cbt_it_index to cbt_it_index + 1
        end
        give back no
    end
    to _validate_text(value, label, policy)
        if length(value) > CBT_MAX_TEXT then
            _fail(label + " must not exceed " + to_text(CBT_MAX_TEXT) + " characters")
        end
        if _ascii_printable(value) then
            give back value
        end
        if regex.is_match(value, CBT_CJK_PATTERN) then
            give back value
        end
        // ASCII-only text cannot contain malformed UTF-8 or non-ASCII format spoof characters.
        set cbt_vt_ascii_only to regex.is_match(value, CBT_ASCII_ONLY_PATTERN)
        if not cbt_vt_ascii_only then
            if _has_invalid_text(value) then
                _fail(label + " contains invalid UTF-8 text")
            end
            if _has_invalid_format(value) then
                _fail(label + " must not contain line breaks or control characters")
            end
        end
        // Plain non-control Unicode has no escape/control grammar to validate.
        if _has_raw_control(value) is no then
            give back value
        end
        if cbt_vt_ascii_only then
            if regex.is_match(value, CBT_LONG_SGR_PATTERN) is no then
                set cbt_vt_stripped_sgr to regex.replace(value, CBT_SAFE_SGR_SEQUENCE_PATTERN, "")
                if _ascii_printable(cbt_vt_stripped_sgr) then
                    if policy.strip then
                        give back cbt_vt_stripped_sgr
                    end
                    if policy.sgr is no then
                        _fail(label + " contains escape sequences; enable allow_ansi to preserve SGR")
                    end
                    // Determine whether the final safe SGR sequence leaves styling open.
                    set cbt_vt_last_esc to text.last_index_of(value, CBT_ESC)
                    set cbt_vt_tail to text.slice(value, cbt_vt_last_esc, length(value) - cbt_vt_last_esc)
                    set cbt_vt_tail_m to text.index_of(cbt_vt_tail, "m")
                    set cbt_vt_sgr_params to text.slice(cbt_vt_tail, 2, cbt_vt_tail_m - 2)
                    if _sgr_state_after(cbt_vt_sgr_params, no) then
                        give back value + CBT_ESC + "[0m"
                    end
                    give back value
                end
            end
            set cbt_vt_stripped_osc to _safe_osc8_strip(value)
            if cbt_vt_stripped_osc is not nothing then
                if policy.strip then
                    give back cbt_vt_stripped_osc
                end
                if policy.links is no then
                    _fail("hyperlinks are disabled; enable allow_links to preserve OSC-8")
                end
                if policy.mismatch then
                    give back value
                end
            end
            // Bounded linear scanner handles all remaining payloads.
            give back _validate_ascii_control_text(value, label, policy)
        end
        set cbt_vt_parts to []
        set cbt_vt_state_parts to []
        set cbt_vt_len to length(value)
        set cbt_vt_index to 0
        set cbt_vt_state to {active: no, uri: "", text: ""}
        set cbt_vt_sgr_open to no
        while cbt_vt_index < cbt_vt_len
            set cbt_vt_char to text.slice(value, cbt_vt_index, 1)
            set cbt_vt_code to _char_code(cbt_vt_char)
            if cbt_vt_char is CBT_ESC then
                if cbt_vt_index + 1 >= cbt_vt_len then
                    _fail(label + " contains a truncated escape sequence")
                end
                set cbt_vt_next to text.slice(value, cbt_vt_index + 1, 1)
                if cbt_vt_next is "[" then
                    set cbt_vt_end to _ansi_valid_sgr(value, cbt_vt_index + 2)
                    if cbt_vt_end < 0 then
                        _fail(label + " contains a malformed or deceptive SGR sequence")
                    end
                    if policy.strip is no and policy.sgr is no then
                        _fail(label + " contains escape sequences; enable allow_ansi to preserve SGR")
                    end
                    if cbt_vt_end is cbt_vt_index + 3 then
                        set cbt_vt_sgr_open to no
                    else
                        set cbt_vt_sgr_params to text.slice(value, cbt_vt_index + 2, cbt_vt_end - cbt_vt_index - 3)
                        set cbt_vt_sgr_open to _sgr_state_after(cbt_vt_sgr_params, cbt_vt_sgr_open)
                    end
                    set cbt_vt_index to cbt_vt_end
                else if cbt_vt_next is "]" then
                    set cbt_vt_rec to _parse_osc8(value, cbt_vt_index + 2)
                    if cbt_vt_rec is nothing then
                        _fail(label + " contains a malformed or unsafe OSC-8 sequence")
                    end
                    if cbt_vt_state.active then
                        set cbt_vt_state.text to text.join(cbt_vt_state_parts, "")
                    end
                    set cbt_vt_state to _osc8_update(cbt_vt_rec, policy, cbt_vt_state)
                    set cbt_vt_state_parts to []
                    set cbt_vt_index to cbt_vt_rec.stop
                else
                    _fail(label + " contains an unsupported escape sequence")
                end
            else if cbt_vt_char is CBT_C1_CSI then
                set cbt_vt_end to _ansi_valid_sgr(value, cbt_vt_index + 1)
                if cbt_vt_end < 0 then
                    _fail(label + " contains a malformed or deceptive C1 SGR sequence")
                end
                if policy.strip is no and policy.sgr is no then
                    _fail(label + " contains escape sequences; enable allow_ansi to preserve SGR")
                end
                if cbt_vt_end is cbt_vt_index + 2 then
                    set cbt_vt_sgr_open to no
                else
                    set cbt_vt_sgr_params to text.slice(value, cbt_vt_index + 1, cbt_vt_end - cbt_vt_index - 2)
                    set cbt_vt_sgr_open to _sgr_state_after(cbt_vt_sgr_params, cbt_vt_sgr_open)
                end
                set cbt_vt_index to cbt_vt_end
            else if cbt_vt_char is CBT_C1_OSC then
                set cbt_vt_rec to _parse_osc8(value, cbt_vt_index + 1)
                if cbt_vt_rec is nothing then
                    _fail(label + " contains a malformed or unsafe C1 OSC-8 sequence")
                end
                if cbt_vt_state.active then
                    set cbt_vt_state.text to text.join(cbt_vt_state_parts, "")
                end
                set cbt_vt_state to _osc8_update(cbt_vt_rec, policy, cbt_vt_state)
                set cbt_vt_state_parts to []
                set cbt_vt_index to cbt_vt_rec.stop
            else
                if _is_control_code(cbt_vt_code) then
                    _fail(label + " must not contain line breaks or control characters")
                end
                if cbt_vt_state.active then
                    set cbt_vt_state_parts to push(cbt_vt_state_parts, cbt_vt_char)
                end
                if policy.strip then
                    set cbt_vt_parts to push(cbt_vt_parts, cbt_vt_char)
                end
                set cbt_vt_index to cbt_vt_index + 1
            end
        end
        if cbt_vt_state.active then
            _fail(label + " contains an unclosed OSC-8 hyperlink")
        end
        if policy.strip then
            give back text.join(cbt_vt_parts, "")
        end
        if cbt_vt_sgr_open then
            // Contain stateful SGR inside the cell so styling cannot bleed.
            give back value + CBT_ESC + "[0m"
        end
        give back value
    end
    to _reject_controls(value, label)
        give back _validate_text(value, label, _default_policy())
    end
    to _display_width(value)
        give back _display_width_limit(value, nothing)
    end
    to _display_width_limit(value, limit)
        if _ascii_printable(value) then
            set cbt_dw_ascii to length(value)
            if limit is not nothing then
                if cbt_dw_ascii > limit then
                    give back limit + 1
                end
            end
            give back cbt_dw_ascii
        end
        if regex.is_match(value, CBT_CJK_PATTERN) then
            set cbt_dw_cjk to length(value) * 2
            if limit is not nothing then
                if cbt_dw_cjk > limit then
                    give back limit + 1
                end
            end
            give back cbt_dw_cjk
        end
        if regex.is_match(value, CBT_ASCII_ONLY_PATTERN) then
            if regex.is_match(value, CBT_LONG_SGR_PATTERN) is no then
                set cbt_dw_plain to regex.replace(value, CBT_SAFE_SGR_SEQUENCE_PATTERN, "")
                if _ascii_printable(cbt_dw_plain) then
                    set cbt_dw_plain_width to length(cbt_dw_plain)
                    if limit is not nothing then
                        if cbt_dw_plain_width > limit then
                            give back limit + 1
                        end
                    end
                    give back cbt_dw_plain_width
                end
            end
            set cbt_dw_link_plain to _safe_osc8_strip(value)
            if cbt_dw_link_plain is not nothing then
                set cbt_dw_link_width to length(cbt_dw_link_plain)
                if limit is not nothing then
                    if cbt_dw_link_width > limit then
                        give back limit + 1
                    end
                end
                give back cbt_dw_link_width
            end
            give back _ascii_display_width_limit(value, limit)
        end
        // Measure in place, skipping validated ANSI sequences without building
        // a stripped copy of the cell.
        set cbt_dw_total to 0
        set cbt_dw_index to 0
        set cbt_dw_prev_width to 0
        set cbt_dw_prev_code to 0
        set cbt_dw_join_next to no
        set cbt_dw_len to length(value)
        while cbt_dw_index < cbt_dw_len
            set cbt_dw_char to text.slice(value, cbt_dw_index, 1)
            if cbt_dw_char is CBT_ESC then
                set cbt_dw_next to _ansi_skip_escape(value, cbt_dw_index)
                if cbt_dw_next < 0 then
                    _fail("text contains a malformed escape sequence")
                    give back 0
                end
                set cbt_dw_index to cbt_dw_next
            else if cbt_dw_char is CBT_C1_CSI then
                set cbt_dw_next to _ansi_skip_csi(value, cbt_dw_index + 1)
                if cbt_dw_next < 0 then
                    _fail("text contains a malformed escape sequence")
                    give back 0
                end
                set cbt_dw_index to cbt_dw_next
            else if cbt_dw_char is CBT_C1_DCS or cbt_dw_char is CBT_C1_SOS or cbt_dw_char is CBT_C1_OSC or cbt_dw_char is CBT_C1_PM or cbt_dw_char is CBT_C1_APC then
                set cbt_dw_next to _ansi_skip_string(value, cbt_dw_index + 1)
                if cbt_dw_next < 0 then
                    _fail("text contains a malformed escape sequence")
                    give back 0
                end
                set cbt_dw_index to cbt_dw_next
            else
                set cbt_dw_code to _char_code(cbt_dw_char)
                if cbt_dw_code is 8205 then
                    set cbt_dw_join_next to yes
                    set cbt_dw_index to cbt_dw_index + 1
                else if cbt_dw_code >= 127995 and cbt_dw_code <= 127999 and _is_emoji_modifier_base(cbt_dw_prev_code) then
                    if cbt_dw_total > 0 and cbt_dw_prev_width < 2 then
                        set cbt_dw_total to cbt_dw_total + (2 - cbt_dw_prev_width)
                        set cbt_dw_prev_width to 2
                    end
                    set cbt_dw_join_next to no
                    set cbt_dw_index to cbt_dw_index + 1
                else if cbt_dw_code is 65038 then
                    // VS15 requests text presentation, narrowing emoji bases to 1 cell.
                    if _is_emoji_presentation(cbt_dw_prev_code) then
                        if cbt_dw_total > 0 and cbt_dw_prev_width > 1 then
                            set cbt_dw_total to cbt_dw_total - (cbt_dw_prev_width - 1)
                            set cbt_dw_prev_width to 1
                        end
                    end
                    set cbt_dw_join_next to no
                    set cbt_dw_index to cbt_dw_index + 1
                else if cbt_dw_code is 65039 or cbt_dw_code is 8419 then
                    if cbt_dw_code is 8419 then
                        if cbt_dw_total > 0 and cbt_dw_prev_width < 2 then
                            set cbt_dw_total to cbt_dw_total + (2 - cbt_dw_prev_width)
                            set cbt_dw_prev_width to 2
                        end
                    else if _is_emoji_presentation(cbt_dw_prev_code) then
                        if cbt_dw_total > 0 and cbt_dw_prev_width < 2 then
                            set cbt_dw_total to cbt_dw_total + (2 - cbt_dw_prev_width)
                            set cbt_dw_prev_width to 2
                        end
                    end
                    set cbt_dw_join_next to no
                    set cbt_dw_index to cbt_dw_index + 1
                else
                    set cbt_dw_width to _char_width(cbt_dw_code)
                    if cbt_dw_width is 0 then
                        set cbt_dw_index to cbt_dw_index + 1
                    else if cbt_dw_join_next and _is_emoji_zwj_base(cbt_dw_prev_code) and _is_emoji_zwj_base(cbt_dw_code) then
                        if cbt_dw_width > cbt_dw_prev_width then
                            set cbt_dw_total to cbt_dw_total + (cbt_dw_width - cbt_dw_prev_width)
                            set cbt_dw_prev_width to cbt_dw_width
                        end
                        set cbt_dw_prev_code to cbt_dw_code
                        set cbt_dw_join_next to no
                        set cbt_dw_index to cbt_dw_index + 1
                    else
                        set cbt_dw_total to cbt_dw_total + cbt_dw_width
                        set cbt_dw_prev_width to cbt_dw_width
                        set cbt_dw_prev_code to cbt_dw_code
                        set cbt_dw_join_next to no
                        set cbt_dw_index to cbt_dw_index + 1
                    end
                end
            end
            if limit is not nothing then
                if cbt_dw_total > limit then
                    give back limit + 1
                end
            end
        end
        give back cbt_dw_total
    end
    to _longest(lines)
        set cbt_long_max to 0
        for each cbt_long_line in lines
            set cbt_long_width to _display_width(cbt_long_line)
            if cbt_long_width > cbt_long_max then
                set cbt_long_max to cbt_long_width
            end
        end
        give back cbt_long_max
    end
    to _coarse_cell_width(value)
        if _ascii_printable(value) then
            give back length(value)
        end
        give back _display_width(value)
    end
    to _check_record_keys(value, allowed, api)
        for each cbt_crk_key in keys(value)
            if not is_text(cbt_crk_key) then
                _fail(api + " field names must be text")
            end
            if not contains(allowed, cbt_crk_key) then
                _fail("unknown " + api + " field '" + cbt_crk_key + "'")
            end
        end
        give back value
    end
    to _copy_record(value, allowed, api)
        set cbt_cr_names to []
        set cbt_cr_values to []
        for each cbt_cr_key in keys(value)
            if not is_text(cbt_cr_key) then
                _fail(api + " option names must be text")
            end
            if not contains(allowed, cbt_cr_key) then
                _fail("unknown " + api + " option '" + cbt_cr_key + "'")
            end
            set cbt_cr_names to push(cbt_cr_names, cbt_cr_key)
            set cbt_cr_values to push(cbt_cr_values, collections.field(value, cbt_cr_key))
        end
        give back collections.namedtuple(cbt_cr_names, cbt_cr_values)
    end
    to _options(value, allowed, api)
        if value is nothing then
            give back {}
        end
        if is_text(value) then
            give back {style: value}
        end
        if is_record(value) then
            give back _copy_record(value, allowed, api)
        end
        _fail("options must be a record or a style name")
        give back {}
    end
    to _align_name(value)
        if value is nothing then
            give back "left"
        end
        if not is_text(value) then
            _fail("alignment must be text")
        end
        if length(value) > CBT_MAX_ALIGN_CHARS then
            _fail("alignment must not exceed " + to_text(CBT_MAX_ALIGN_CHARS) + " characters")
        end
        set cbt_align_word to text.lowercase(text.trim(_reject_controls(value, "alignment")))
        if cbt_align_word is "left" or cbt_align_word is "start" or cbt_align_word is "l" then
            give back "left"
        end
        if cbt_align_word is "right" or cbt_align_word is "end" or cbt_align_word is "r" then
            give back "right"
        end
        if cbt_align_word is "center" or cbt_align_word is "centre" or cbt_align_word is "middle" or cbt_align_word is "c" then
            give back "center"
        end
        _fail("unknown alignment '" + value + "'")
        give back "left"
    end
    to _fill(value)
        if value is nothing then
            give back " "
        end
        if not is_text(value) then
            _fail("fill must be text")
        end
        _reject_controls(value, "fill")
        if length(value) is not 1 then
            _fail("fill must be exactly one character")
        end
        if _display_width(value) is not 1 then
            _fail("fill must occupy exactly one terminal column")
        end
        give back value
    end
    to _style_char(source, key, fallback)
        set cbt_sc_value to _field(source, key, fallback)
        if not is_text(cbt_sc_value) then
            _fail("style character '" + key + "' must be text")
        end
        _reject_controls(cbt_sc_value, "style character '" + key + "'")
        if length(cbt_sc_value) is not 1 then
            _fail("style character '" + key + "' must be exactly one character")
        end
        if _display_width(cbt_sc_value) is not 1 then
            _fail("style character '" + key + "' must occupy exactly one terminal column")
        end
        give back cbt_sc_value
    end
    to _style(value)
        if value is nothing then
            give back CBT_SINGLE
        end
        if is_record(value) then
            _check_record_keys(value, CBT_STYLE_KEYS, "style")
            give back {h: _style_char(value, "h", CBT_SINGLE.h), v: _style_char(value, "v", CBT_SINGLE.v), tl: _style_char(value, "tl", CBT_SINGLE.tl), tr: _style_char(value, "tr", CBT_SINGLE.tr), bl: _style_char(value, "bl", CBT_SINGLE.bl), br: _style_char(value, "br", CBT_SINGLE.br), ml: _style_char(value, "ml", CBT_SINGLE.ml), mr: _style_char(value, "mr", CBT_SINGLE.mr), tm: _style_char(value, "tm", CBT_SINGLE.tm), bm: _style_char(value, "bm", CBT_SINGLE.bm), mm: _style_char(value, "mm", CBT_SINGLE.mm)}
        end
        if not is_text(value) then
            _fail("style must be a name or a record")
        end
        set cbt_style_name to text.lowercase(text.trim(_reject_controls(value, "style")))
        set cbt_style_name to text.replace(cbt_style_name, "-", "_")
        set cbt_style_name to text.replace(cbt_style_name, " ", "_")
        if cbt_style_name is "single" or cbt_style_name is "plain" or cbt_style_name is "normal" or cbt_style_name is "light" or cbt_style_name is "default" then
            give back CBT_SINGLE
        end
        if cbt_style_name is "double" then
            give back CBT_DOUBLE
        end
        if cbt_style_name is "round" or cbt_style_name is "rounded" or cbt_style_name is "soft" then
            give back CBT_ROUND
        end
        if cbt_style_name is "heavy" or cbt_style_name is "bold" or cbt_style_name is "thick" then
            give back CBT_HEAVY
        end
        if cbt_style_name is "ascii" or cbt_style_name is "classic" then
            give back CBT_ASCII
        end
        if cbt_style_name is "none" or cbt_style_name is "blank" or cbt_style_name is "empty" or cbt_style_name is "hidden" then
            give back CBT_NONE
        end
        _fail("unknown style '" + value + "'")
        give back CBT_SINGLE
    end
    to _padding(value)
        give back _padding_with(value, {left: 0, right: 0, top: 0, bottom: 0})
    end
    to _padding_with(value, base)
        if value is nothing then
            give back base
        end
        if is_number(value) then
            set cbt_pad_uniform to _pad_index(value, "padding")
            give back {left: cbt_pad_uniform, right: cbt_pad_uniform, top: cbt_pad_uniform, bottom: cbt_pad_uniform}
        end
        if is_list(value) then
            if length(value) is 0 then
                give back {left: 0, right: 0, top: 0, bottom: 0}
            end
            if length(value) is 1 then
                set cbt_pad_one to _pad_index(value[0], "padding")
                give back {left: cbt_pad_one, right: cbt_pad_one, top: cbt_pad_one, bottom: cbt_pad_one}
            end
            if length(value) is 2 then
                set cbt_pad_vertical to _pad_index(value[0], "vertical padding")
                set cbt_pad_horizontal to _pad_index(value[1], "horizontal padding")
                give back {left: cbt_pad_horizontal, right: cbt_pad_horizontal, top: cbt_pad_vertical, bottom: cbt_pad_vertical}
            end
            if length(value) is 4 then
                give back {top: _pad_index(value[0], "top padding"), right: _pad_index(value[1], "right padding"), bottom: _pad_index(value[2], "bottom padding"), left: _pad_index(value[3], "left padding")}
            end
            _fail("padding list must contain 1, 2, or 4 values")
        end
        if not is_record(value) then
            _fail("padding must be a number, list, or record")
        end
        _check_record_keys(value, CBT_PADDING_KEYS, "padding")
        set cbt_pad_left to base.left
        set cbt_pad_right to base.right
        set cbt_pad_top to base.top
        set cbt_pad_bottom to base.bottom
        if _has(value, "x") then
            set cbt_pad_x to _pad_index(_field(value, "x", base.left), "horizontal padding")
            set cbt_pad_left to cbt_pad_x
            set cbt_pad_right to cbt_pad_x
        end
        if _has(value, "horizontal") then
            set cbt_pad_h to _pad_index(_field(value, "horizontal", base.left), "horizontal padding")
            set cbt_pad_left to cbt_pad_h
            set cbt_pad_right to cbt_pad_h
        end
        if _has(value, "y") then
            set cbt_pad_y to _pad_index(_field(value, "y", base.top), "vertical padding")
            set cbt_pad_top to cbt_pad_y
            set cbt_pad_bottom to cbt_pad_y
        end
        if _has(value, "vertical") then
            set cbt_pad_v to _pad_index(_field(value, "vertical", base.top), "vertical padding")
            set cbt_pad_top to cbt_pad_v
            set cbt_pad_bottom to cbt_pad_v
        end
        if _has(value, "left") then
            set cbt_pad_left to _pad_index(_field(value, "left", cbt_pad_left), "left padding")
        end
        if _has(value, "right") then
            set cbt_pad_right to _pad_index(_field(value, "right", cbt_pad_right), "right padding")
        end
        if _has(value, "top") then
            set cbt_pad_top to _pad_index(_field(value, "top", cbt_pad_top), "top padding")
        end
        if _has(value, "bottom") then
            set cbt_pad_bottom to _pad_index(_field(value, "bottom", cbt_pad_bottom), "bottom padding")
        end
        give back {left: cbt_pad_left, right: cbt_pad_right, top: cbt_pad_top, bottom: cbt_pad_bottom}
    end
    // Contract: width is a minimum column width. Values that already measure
    // at least `width` columns are returned unchanged (never truncated), while
    // narrower values are padded. Table explicit column_widths reject too-small
    // widths before reaching this helper; pad_cell/align_right expose this
    // documented minimum-width behavior directly.
    to _pad_measured(value, measured, width, alignment, fill)
        if measured >= width then
            give back value
        end
        set cbt_pad_total to width - measured
        if alignment is "right" then
            give back _repeat(fill, cbt_pad_total) + value
        end
        if alignment is "center" then
            set cbt_pad_left to math.floor(cbt_pad_total / 2)
            set cbt_pad_right_count to cbt_pad_total - cbt_pad_left
            give back _repeat(fill, cbt_pad_left) + value + _repeat(fill, cbt_pad_right_count)
        end
        give back value + _repeat(fill, cbt_pad_total)
    end
    to _pad(value, width, alignment, fill)
        set cbt_pad_len to _display_width(value)
        give back _pad_measured(value, cbt_pad_len, width, alignment, fill)
    end
    to _check_output_budget(chars, lines)
        if chars > CBT_MAX_OUTPUT_CHARS then
            _fail("rendered output must not exceed " + to_text(CBT_MAX_OUTPUT_CHARS) + " characters")
        end
        if lines > CBT_MAX_OUTPUT_LINES then
            _fail("rendered output must not exceed " + to_text(CBT_MAX_OUTPUT_LINES) + " lines")
        end
    end
    to _aligns(value, count, fallback)
        set cbt_aligns_out to []
        if value is nothing then
            set cbt_aligns_pos to 0
            while cbt_aligns_pos < count
                set cbt_aligns_out to push(cbt_aligns_out, fallback)
                set cbt_aligns_pos to cbt_aligns_pos + 1
            end
            give back cbt_aligns_out
        end
        if is_text(value) then
            set cbt_aligns_one to _align_name(value)
            set cbt_aligns_pos to 0
            while cbt_aligns_pos < count
                set cbt_aligns_out to push(cbt_aligns_out, cbt_aligns_one)
                set cbt_aligns_pos to cbt_aligns_pos + 1
            end
            give back cbt_aligns_out
        end
        if not is_list(value) then
            _fail("alignment must be text or a list")
        end
        if length(value) > CBT_MAX_COLUMNS then
            _fail("alignment list must not exceed " + to_text(CBT_MAX_COLUMNS) + " entries")
        end
        if length(value) > count then
            _fail("alignment list must not exceed " + to_text(count) + " columns")
        end
        set cbt_aligns_values to []
        set cbt_aligns_pos to 0
        while cbt_aligns_pos < length(value)
            set cbt_aligns_values to push(cbt_aligns_values, _align_name(value[cbt_aligns_pos]))
            set cbt_aligns_pos to cbt_aligns_pos + 1
        end
        set cbt_aligns_pos to 0
        while cbt_aligns_pos < count
            if cbt_aligns_pos < length(cbt_aligns_values) then
                set cbt_aligns_out to push(cbt_aligns_out, cbt_aligns_values[cbt_aligns_pos])
            else
                set cbt_aligns_out to push(cbt_aligns_out, fallback)
            end
            set cbt_aligns_pos to cbt_aligns_pos + 1
        end
        give back cbt_aligns_out
    end
    to _table_normalize_widths(value)
        if value is nothing then
            give back nothing
        end
        if not is_list(value) then
            _fail("column widths must be a list")
        end
        if length(value) > CBT_MAX_COLUMNS then
            _fail("column widths must not exceed " + to_text(CBT_MAX_COLUMNS) + " entries")
        end
        set cbt_tnw_out to []
        for each cbt_tnw_item in value
            set cbt_tnw_out to push(cbt_tnw_out, _index(cbt_tnw_item, "column width"))
        end
        give back cbt_tnw_out
    end
    to _table_requested_widths(options)
        set cbt_trw_selected to nothing
        set cbt_trw_have to no
        for each cbt_trw_name in ["column_widths", "widths"]
            if _has(options, cbt_trw_name) then
                set cbt_trw_raw to _field(options, cbt_trw_name, nothing)
                if cbt_trw_raw is not nothing then
                    set cbt_trw_norm to _table_normalize_widths(cbt_trw_raw)
                    if cbt_trw_norm is not nothing then
                        if not cbt_trw_have then
                            set cbt_trw_selected to cbt_trw_norm
                            set cbt_trw_have to yes
                        end
                    end
                end
            end
        end
        if cbt_trw_selected is nothing then
            give back []
        end
        give back cbt_trw_selected
    end
    to _align_option_chars(value)
        if is_text(value) then
            give back length(value)
        end
        if is_list(value) then
            set cbt_aoc_total to 0
            for each cbt_aoc_item in value
                if is_text(cbt_aoc_item) then
                    set cbt_aoc_total to cbt_aoc_total + length(cbt_aoc_item)
                end
            end
            give back cbt_aoc_total
        end
        give back 0
    end
    to _aligns_option(options, count, fallback)
        set cbt_ao_names to ["aligns", "align", "column_aligns"]
        set cbt_ao_selected to nothing
        set cbt_ao_have to no
        set cbt_ao_total to 0
        for each cbt_ao_name in cbt_ao_names
            if _has(options, cbt_ao_name) then
                set cbt_ao_raw to _field(options, cbt_ao_name, nothing)
                if cbt_ao_raw is not nothing then
                    set cbt_ao_value to _aligns(cbt_ao_raw, count, fallback)
                    set cbt_ao_total to cbt_ao_total + _align_option_chars(cbt_ao_raw)
                    if cbt_ao_total > CBT_MAX_ALIGN_OPTION_CHARS then
                        _fail("alignment option text must not exceed " + to_text(CBT_MAX_ALIGN_OPTION_CHARS) + " characters")
                    end
                    if not cbt_ao_have then
                        set cbt_ao_selected to cbt_ao_value
                        set cbt_ao_have to yes
                    end
                end
            end
        end
        if _has(options, "header_align") then
            set cbt_ao_header_raw to _field(options, "header_align", nothing)
            if cbt_ao_header_raw is not nothing then
                set cbt_ao_header_value to _aligns(cbt_ao_header_raw, count, fallback)
                set cbt_ao_total to cbt_ao_total + _align_option_chars(cbt_ao_header_raw)
                if cbt_ao_total > CBT_MAX_ALIGN_OPTION_CHARS then
                    _fail("alignment option text must not exceed " + to_text(CBT_MAX_ALIGN_OPTION_CHARS) + " characters")
                end
            end
        end
        if not cbt_ao_have then
            give back _aligns(nothing, count, fallback)
        end
        give back cbt_ao_selected
    end
    to _newlines(value)
        set cbt_nl_text to text.replace(value, "\r\n", "\n")
        set cbt_nl_text to text.replace(cbt_nl_text, "\r", "\n")
        set cbt_nl_text to text.replace(cbt_nl_text, "\u2028", "\n")
        set cbt_nl_text to text.replace(cbt_nl_text, "\u2029", "\n")
        give back cbt_nl_text
    end
    to _split_box_lines(value, label)
        if text.index_of(value, "\r") is nothing and text.index_of(value, "\n") is nothing and text.index_of(value, "\u2028") is nothing and text.index_of(value, "\u2029") is nothing then
            give back {lines: [value], count: 1}
        end
        set cbt_sbl_count to 1
        set cbt_sbl_len to length(value)
        set cbt_sbl_index to 0
        while cbt_sbl_index < cbt_sbl_len
            set cbt_sbl_char to text.slice(value, cbt_sbl_index, 1)
            if cbt_sbl_char is "\r" then
                if cbt_sbl_index + 1 < cbt_sbl_len then
                    if text.slice(value, cbt_sbl_index + 1, 1) is "\n" then
                        set cbt_sbl_index to cbt_sbl_index + 1
                    end
                end
                set cbt_sbl_count to cbt_sbl_count + 1
            else if cbt_sbl_char is "\n" or cbt_sbl_char is "\u2028" or cbt_sbl_char is "\u2029" then
                set cbt_sbl_count to cbt_sbl_count + 1
            end
            if cbt_sbl_count > CBT_MAX_OUTPUT_LINES then
                _fail(label + " must not exceed " + to_text(CBT_MAX_OUTPUT_LINES) + " lines")
            end
            set cbt_sbl_index to cbt_sbl_index + 1
        end
        give back {lines: text.split(_newlines(value), "\n"), count: cbt_sbl_count}
    end
    to _content_lines(value, policy)
        set cbt_lines_out to []
        if value is nothing then
            give back [""]
        end
        if is_text(value) then
            if length(value) > CBT_MAX_TEXT then
                _fail("box content must not exceed " + to_text(CBT_MAX_TEXT) + " characters")
            end
            set cbt_lines_split to _split_box_lines(value, "box content")
            for each cbt_lines_part in cbt_lines_split.lines
                set cbt_lines_out to push(cbt_lines_out, _validate_text(cbt_lines_part, "box line", policy))
            end
            give back cbt_lines_out
        end
        if is_list(value) then
            if length(value) > CBT_MAX_ROWS then
                _fail("box content list must not exceed " + to_text(CBT_MAX_ROWS) + " lines")
            end
            set cbt_lines_total to 0
            set cbt_lines_count to 0
            for each cbt_lines_item in value
                set cbt_lines_text to _cell_text(cbt_lines_item, "box line")
                set cbt_lines_total to cbt_lines_total + length(cbt_lines_text) + 1
                if cbt_lines_total > CBT_MAX_TEXT then
                    _fail("box content must not exceed " + to_text(CBT_MAX_TEXT) + " characters")
                end
                set cbt_lines_split to _split_box_lines(cbt_lines_text, "box content")
                set cbt_lines_count to cbt_lines_count + cbt_lines_split.count
                if cbt_lines_count > CBT_MAX_OUTPUT_LINES then
                    _fail("box content must not exceed " + to_text(CBT_MAX_OUTPUT_LINES) + " lines")
                end
                for each cbt_lines_part in cbt_lines_split.lines
                    set cbt_lines_out to push(cbt_lines_out, _validate_text(cbt_lines_part, "box line", policy))
                end
            end
            give back cbt_lines_out
        end
        if is_number(value) or value is yes or value is no then
            set cbt_lines_text to _cell_text(value, "box content")
            set cbt_lines_split to _split_box_lines(cbt_lines_text, "box content")
            for each cbt_lines_part in cbt_lines_split.lines
                set cbt_lines_out to push(cbt_lines_out, _validate_text(cbt_lines_part, "box line", policy))
            end
            give back cbt_lines_out
        end
        _fail("box content must be text, a number, yes/no, nothing, or a list of lines")
        give back []
    end
    to _rule_position(position)
        if position is nothing then
            give back "middle"
        end
        if not is_text(position) then
            _fail("divider position must be text")
        end
        set cbt_rp_pos to text.lowercase(text.trim(_reject_controls(position, "divider position")))
        if cbt_rp_pos is "top" or cbt_rp_pos is "header" or cbt_rp_pos is "head" then
            give back "top"
        end
        if cbt_rp_pos is "bottom" or cbt_rp_pos is "foot" or cbt_rp_pos is "footer" then
            give back "bottom"
        end
        if cbt_rp_pos is "middle" or cbt_rp_pos is "row" or cbt_rp_pos is "inner" then
            give back "middle"
        end
        _fail("unknown divider position '" + position + "'")
        give back "middle"
    end
    to _style_option(options)
        set cbt_so_selected to nothing
        set cbt_so_have to no
        for each cbt_so_name in ["style", "charset"]
            if _has(options, cbt_so_name) then
                set cbt_so_raw to _field(options, cbt_so_name, nothing)
                if cbt_so_raw is not nothing then
                    set cbt_so_value to _style(cbt_so_raw)
                    if not cbt_so_have then
                        set cbt_so_selected to cbt_so_value
                        set cbt_so_have to yes
                    end
                end
            end
        end
        if not cbt_so_have then
            give back _style(nothing)
        end
        give back cbt_so_selected
    end
    to _divider_position_option(options)
        set cbt_dpo_selected to "middle"
        set cbt_dpo_have to no
        for each cbt_dpo_name in ["position", "where"]
            if _has(options, cbt_dpo_name) then
                set cbt_dpo_raw to _field(options, cbt_dpo_name, nothing)
                if cbt_dpo_raw is not nothing then
                    set cbt_dpo_value to _rule_position(cbt_dpo_raw)
                    if not cbt_dpo_have then
                        set cbt_dpo_selected to cbt_dpo_value
                        set cbt_dpo_have to yes
                    end
                end
            end
        end
        give back cbt_dpo_selected
    end
    to _rule(widths, style, position)
        give back _rule_with_fill(widths, style, position, style.h)
    end
    to _rule_with_fill(widths, style, position, fill)
        set cbt_rule_pos to _rule_position(position)
        set cbt_rule_left to style.ml
        set cbt_rule_mid to style.mm
        set cbt_rule_right to style.mr
        if cbt_rule_pos is "top" then
            set cbt_rule_left to style.tl
            set cbt_rule_mid to style.tm
            set cbt_rule_right to style.tr
        else if cbt_rule_pos is "bottom" then
            set cbt_rule_left to style.bl
            set cbt_rule_mid to style.bm
            set cbt_rule_right to style.br
        end
        if length(widths) is 0 then
            give back ""
        end
        set cbt_rule_total to length(widths) + 1
        for each cbt_rule_width in widths
            set cbt_rule_total to cbt_rule_total + cbt_rule_width
        end
        _check_output_budget(cbt_rule_total, 1)
        set cbt_rule_parts to []
        set cbt_rule_parts to push(cbt_rule_parts, cbt_rule_left)
        set cbt_rule_index to 0
        while cbt_rule_index < length(widths)
            if cbt_rule_index > 0 then
                set cbt_rule_parts to push(cbt_rule_parts, cbt_rule_mid)
            end
            set cbt_rule_parts to push(cbt_rule_parts, _repeat(fill, widths[cbt_rule_index]))
            set cbt_rule_index to cbt_rule_index + 1
        end
        set cbt_rule_parts to push(cbt_rule_parts, cbt_rule_right)
        give back text.join(cbt_rule_parts, "")
    end
    to _check_option_keys(value, allowed, api)
        for each cbt_ck_key in keys(value)
            if not is_text(cbt_ck_key) then
                _fail(api + " option names must be text")
            end
            if not contains(allowed, cbt_ck_key) then
                _fail("unknown " + api + " option '" + cbt_ck_key + "'")
            end
        end
        give back value
    end
    to _policy_options(value)
        if value is nothing then
            give back {}
        end
        if is_record(value) then
            set cbt_po_names to []
            set cbt_po_values to []
            for each cbt_po_key in keys(value)
                if not is_text(cbt_po_key) then
                    _fail("pad_cell option names must be text")
                end
                if not contains(CBT_POLICY_KEYS, cbt_po_key) then
                    _fail("unknown pad_cell option '" + cbt_po_key + "'")
                end
                set cbt_po_names to push(cbt_po_names, cbt_po_key)
                set cbt_po_values to push(cbt_po_values, collections.field(value, cbt_po_key))
            end
            give back collections.namedtuple(cbt_po_names, cbt_po_values)
        end
        _fail("options must be a record")
        give back {}
    end
    to pad_cell(value, width, alignment, fill, options)
        set cbt_pc_options to options
        set cbt_pc_align_value to alignment
        if is_record(alignment) and options is nothing then
            if length(keys(alignment)) is 0 then
                _fail("alignment must be text, not an empty record")
            end
            set cbt_pc_options to alignment
            set cbt_pc_align_value to nothing
        end
        set cbt_pc_option_record to _policy_options(cbt_pc_options)
        set cbt_pc_policy to _policy(cbt_pc_option_record)
        set cbt_pc_text to _validate_text(_cell_text(value, "cell"), "cell", cbt_pc_policy)
        set cbt_pc_width to _index(width, "width")
        set cbt_pc_align to _align_name(cbt_pc_align_value)
        set cbt_pc_fill to _fill(fill)
        set cbt_pc_result to _pad(cbt_pc_text, cbt_pc_width, cbt_pc_align, cbt_pc_fill)
        _check_output_budget(length(cbt_pc_result), 1)
        give back cbt_pc_result
    end
    to align_right(value, width, fill, options)
        if is_record(fill) then
            if options is nothing then
                give back pad_cell(value, width, "right", nothing, fill)
            end
            _fail("align_right received conflicting policy option records")
        end
        give back pad_cell(value, width, "right", fill, options)
    end
    to divider(width, options)
        set cbt_div_options to _check_option_keys(_options(options, CBT_DIVIDER_KEYS, "divider"), CBT_DIVIDER_KEYS, "divider")
        set cbt_div_style to _style_option(cbt_div_options)
        if is_number(width) then
            set cbt_div_width to _index(width, "divider width")
            set cbt_div_fill_value to _field(cbt_div_options, "fill", cbt_div_style.h)
            if cbt_div_fill_value is nothing then
                set cbt_div_fill_value to cbt_div_style.h
            end
            set cbt_div_fill to _fill(cbt_div_fill_value)
            set cbt_div_position to _divider_position_option(cbt_div_options)
            set cbt_div_result to _repeat(cbt_div_fill, cbt_div_width)
            _check_output_budget(length(cbt_div_result), 1)
            give back cbt_div_result
        end
        if is_list(width) then
            if length(width) > CBT_MAX_COLUMNS then
                _fail("divider column widths must not exceed " + to_text(CBT_MAX_COLUMNS) + " entries")
            end
            set cbt_div_widths to []
            for each cbt_div_item in width
                set cbt_div_widths to push(cbt_div_widths, _index(cbt_div_item, "divider column width"))
            end
            set cbt_div_list_fill to cbt_div_style.h
            if _has(cbt_div_options, "fill") then
                set cbt_div_fill_value to _field(cbt_div_options, "fill", nothing)
                if cbt_div_fill_value is not nothing then
                    set cbt_div_list_fill to _fill(cbt_div_fill_value)
                end
            end
            set cbt_div_position to _divider_position_option(cbt_div_options)
            give back _rule_with_fill(cbt_div_widths, cbt_div_style, cbt_div_position, cbt_div_list_fill)
        end
        _fail("divider width must be a number or a list of column widths")
        give back ""
    end
    to render_box(content, options)
        set cbt_box_options to _check_option_keys(_options(options, CBT_BOX_KEYS, "render_box"), CBT_BOX_KEYS, "render_box")
        set cbt_box_policy to _policy(cbt_box_options)
        set cbt_box_style to _style_option(cbt_box_options)
        set cbt_box_padding to _padding(_field(cbt_box_options, "padding", 0))
        set cbt_box_align to _align_name(_field(cbt_box_options, "align", "left"))
        set cbt_box_fill to _fill(_field(cbt_box_options, "fill", " "))
        set cbt_box_lines to _content_lines(content, cbt_box_policy)
        if length(cbt_box_lines) is 0 then
            set cbt_box_lines to [""]
        end
        set cbt_box_natural to _longest(cbt_box_lines)
        set cbt_box_title to ""
        if _has(cbt_box_options, "title") then
            set cbt_box_title_value to _field(cbt_box_options, "title", nothing)
            if cbt_box_title_value is not nothing then
                set cbt_box_title to _validate_text(_cell_text(cbt_box_title_value, "title"), "title", cbt_box_policy)
            end
        end
        set cbt_box_inner to cbt_box_natural
        set cbt_box_width to nothing
        if _has(cbt_box_options, "width") then
            set cbt_box_width to _field(cbt_box_options, "width", nothing)
        end
        if cbt_box_width is not nothing then
            set cbt_box_inner to _index(cbt_box_width, "box width")
            if cbt_box_inner < cbt_box_natural then
                _fail("box width " + to_text(cbt_box_inner) + " is smaller than the content width " + to_text(cbt_box_natural))
            end
        else if length(cbt_box_title) > 0 then
            set cbt_box_label to " " + cbt_box_title + " "
            set cbt_box_min to _display_width(cbt_box_label) - cbt_box_padding.left - cbt_box_padding.right
            if cbt_box_min < 0 then
                set cbt_box_min to 0
            end
            if cbt_box_inner < cbt_box_min then
                set cbt_box_inner to cbt_box_min
            end
        end
        set cbt_box_total to cbt_box_inner + cbt_box_padding.left + cbt_box_padding.right
        set cbt_box_line_count to length(cbt_box_lines) + cbt_box_padding.top + cbt_box_padding.bottom + 2
        _check_output_budget(cbt_box_line_count * (cbt_box_total + 2), cbt_box_line_count)
        set cbt_box_top to cbt_box_style.tl + _repeat(cbt_box_style.h, cbt_box_total) + cbt_box_style.tr
        set cbt_box_title_align to _align_name(_field(cbt_box_options, "title_align", "left"))
        if length(cbt_box_title) > 0 then
            set cbt_box_label to " " + cbt_box_title + " "
            if _display_width(cbt_box_label) > cbt_box_total then
                _fail("title is wider than the box")
            end
            set cbt_box_top to cbt_box_style.tl + _pad(cbt_box_label, cbt_box_total, cbt_box_title_align, cbt_box_style.h) + cbt_box_style.tr
        end
        set cbt_box_out to []
        set cbt_box_index to 0
        while cbt_box_index < cbt_box_padding.top
            set cbt_box_out to push(cbt_box_out, cbt_box_style.v + _repeat(" ", cbt_box_total) + cbt_box_style.v)
            set cbt_box_index to cbt_box_index + 1
        end
        for each cbt_box_line in cbt_box_lines
            set cbt_box_aligned to _pad(cbt_box_line, cbt_box_inner, cbt_box_align, cbt_box_fill)
            set cbt_box_out to push(cbt_box_out, cbt_box_style.v + _repeat(" ", cbt_box_padding.left) + cbt_box_aligned + _repeat(" ", cbt_box_padding.right) + cbt_box_style.v)
        end
        set cbt_box_index to 0
        while cbt_box_index < cbt_box_padding.bottom
            set cbt_box_out to push(cbt_box_out, cbt_box_style.v + _repeat(" ", cbt_box_total) + cbt_box_style.v)
            set cbt_box_index to cbt_box_index + 1
        end
        set cbt_box_out to push(cbt_box_out, cbt_box_style.bl + _repeat(cbt_box_style.h, cbt_box_total) + cbt_box_style.br)
        set cbt_box_all to []
        set cbt_box_all to push(cbt_box_all, cbt_box_top)
        for each cbt_box_row in cbt_box_out
            set cbt_box_all to push(cbt_box_all, cbt_box_row)
        end
        set cbt_box_result to text.join(cbt_box_all, "\n")
        _check_output_budget(length(cbt_box_result), length(cbt_box_all))
        give back cbt_box_result
    end
    to _validate_table_header(header_raw, policy)
        set cbt_vth_out to []
        for each cbt_vth_text in header_raw
            set cbt_vth_out to push(cbt_vth_out, _validate_text(cbt_vth_text, "header cell", policy))
        end
        give back cbt_vth_out
    end
    to _validate_table_rows(rows_raw, policy)
        set cbt_vtr_out to []
        for each cbt_vtr_row in rows_raw
            set cbt_vtr_cells to []
            for each cbt_vtr_text in cbt_vtr_row
                set cbt_vtr_cells to push(cbt_vtr_cells, _validate_text(cbt_vtr_text, "cell", policy))
            end
            set cbt_vtr_out to push(cbt_vtr_out, cbt_vtr_cells)
        end
        give back cbt_vtr_out
    end
    to _table_text_limit(max_chars)
        if max_chars < CBT_MAX_TABLE_TEXT and max_chars >= 0 then
            give back max_chars
        end
        give back CBT_MAX_TABLE_TEXT
    end
    to _table_normalize_header(value, max_chars)
        if value is nothing then
            give back nothing
        end
        if not is_list(value) then
            _fail("table header must be a list")
        end
        if length(value) > CBT_MAX_COLUMNS then
            _fail("table header must not exceed " + to_text(CBT_MAX_COLUMNS) + " columns")
        end
        set cbt_tnh_cells to []
        set cbt_tnh_total to 0
        for each cbt_tnh_head in value
            set cbt_tnh_text to _cell_text(cbt_tnh_head, "header cell")
            set cbt_tnh_total to cbt_tnh_total + length(cbt_tnh_text)
            if cbt_tnh_total > max_chars then
                _fail("table text must not exceed " + to_text(_table_text_limit(max_chars)) + " characters")
            end
            set cbt_tnh_cells to push(cbt_tnh_cells, cbt_tnh_text)
        end
        give back {cells: cbt_tnh_cells, chars: cbt_tnh_total}
    end
    to _table_normalize_rows(value, max_chars, max_cells)
        if not is_list(value) then
            _fail("table rows must be a list")
        end
        if length(value) > CBT_MAX_ROWS then
            _fail("table rows must not exceed " + to_text(CBT_MAX_ROWS) + " entries")
        end
        set cbt_tnr_rows to []
        set cbt_tnr_cells to 0
        set cbt_tnr_total to 0
        for each cbt_tnr_row in value
            if not is_list(cbt_tnr_row) then
                _fail("each table row must be a list of cells")
            end
            if length(cbt_tnr_row) > CBT_MAX_COLUMNS then
                _fail("table row must not exceed " + to_text(CBT_MAX_COLUMNS) + " columns")
            end
            set cbt_tnr_out_row to []
            for each cbt_tnr_cell in cbt_tnr_row
                set cbt_tnr_cells to cbt_tnr_cells + 1
                if cbt_tnr_cells > max_cells then
                    _fail("table must not exceed " + to_text(CBT_MAX_CELLS) + " cells")
                end
                set cbt_tnr_text to _cell_text(cbt_tnr_cell, "cell")
                set cbt_tnr_total to cbt_tnr_total + length(cbt_tnr_text)
                if cbt_tnr_total > max_chars then
                    _fail("table text must not exceed " + to_text(_table_text_limit(max_chars)) + " characters")
                end
                set cbt_tnr_out_row to push(cbt_tnr_out_row, cbt_tnr_text)
            end
            set cbt_tnr_rows to push(cbt_tnr_rows, cbt_tnr_out_row)
        end
        give back {rows: cbt_tnr_rows, cells: cbt_tnr_cells, chars: cbt_tnr_total}
    end
    to _table_parts(table, options)
        set cbt_tp_header to nothing
        set cbt_tp_header_from_field to no
        set cbt_tp_all_headers to []
        set cbt_tp_rows to nothing
        set cbt_tp_extra_rows to []
        set cbt_tp_chars_left to CBT_MAX_TABLE_TEXT
        set cbt_tp_cells_left to CBT_MAX_CELLS
        if is_record(table) then
            _check_record_keys(table, CBT_TABLE_RECORD_KEYS, "table record")
            if _has(table, "rows") and _has(table, "data") then
                _fail("table record must not combine rows and data")
            end
            set cbt_tp_have_rows to no
            if _has(table, "rows") then
                set cbt_tp_norm to _table_normalize_rows(_field(table, "rows", []), cbt_tp_chars_left, cbt_tp_cells_left)
                set cbt_tp_rows to cbt_tp_norm.rows
                set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm.chars
                set cbt_tp_cells_left to cbt_tp_cells_left - cbt_tp_norm.cells
                set cbt_tp_have_rows to yes
            end
            if _has(table, "data") then
                set cbt_tp_norm_data to _table_normalize_rows(_field(table, "data", []), cbt_tp_chars_left, cbt_tp_cells_left)
                set cbt_tp_data_rows to cbt_tp_norm_data.rows
                set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_data.chars
                set cbt_tp_cells_left to cbt_tp_cells_left - cbt_tp_norm_data.cells
                if cbt_tp_have_rows then
                    set cbt_tp_extra_rows to push(cbt_tp_extra_rows, cbt_tp_data_rows)
                else
                    set cbt_tp_rows to cbt_tp_data_rows
                    set cbt_tp_have_rows to yes
                end
            end
            if cbt_tp_have_rows is no then
                _fail("table record needs a rows or data field")
            end
            set cbt_tp_table_header_set to no
            if _has(table, "headers") then
                set cbt_tp_headers_raw to _field(table, "headers", nothing)
                set cbt_tp_norm_header to _table_normalize_header(cbt_tp_headers_raw, cbt_tp_chars_left)
                if cbt_tp_norm_header is not nothing then
                    set cbt_tp_header to cbt_tp_norm_header.cells
                    set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_header.chars
                    set cbt_tp_header_from_field to yes
                    set cbt_tp_all_headers to push(cbt_tp_all_headers, cbt_tp_header)
                else
                    set cbt_tp_header to nothing
                    set cbt_tp_header_from_field to no
                end
                if cbt_tp_headers_raw is not nothing then
                    set cbt_tp_table_header_set to yes
                end
            end
            if _has(table, "header") then
                set cbt_tp_norm_table_alt to _table_normalize_header(_field(table, "header", nothing), cbt_tp_chars_left)
                set cbt_tp_table_alt to nothing
                if cbt_tp_norm_table_alt is not nothing then
                    set cbt_tp_table_alt to cbt_tp_norm_table_alt.cells
                    set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_table_alt.chars
                end
                if cbt_tp_table_header_set is no then
                    set cbt_tp_header to cbt_tp_table_alt
                    if cbt_tp_table_alt is not nothing then
                        set cbt_tp_header_from_field to yes
                    else
                        set cbt_tp_header_from_field to no
                    end
                    set cbt_tp_table_header_set to yes
                end
                if cbt_tp_table_alt is not nothing then
                    set cbt_tp_all_headers to push(cbt_tp_all_headers, cbt_tp_table_alt)
                end
            end
        else if is_list(table) then
            set cbt_tp_norm_table to _table_normalize_rows(table, cbt_tp_chars_left, cbt_tp_cells_left)
            set cbt_tp_rows to cbt_tp_norm_table.rows
            set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_table.chars
            set cbt_tp_cells_left to cbt_tp_cells_left - cbt_tp_norm_table.cells
        else
            _fail("table must be a list of rows or a record with rows")
        end
        set cbt_tp_option_header_set to no
        // Explicit nothing means "no override": keep any inherited table header.
        // A non-nothing list (including []) replaces or clears it.
        if _has(options, "headers") then
            set cbt_tp_opt_headers_raw to _field(options, "headers", nothing)
            if cbt_tp_opt_headers_raw is not nothing then
                set cbt_tp_norm_opt_header to _table_normalize_header(cbt_tp_opt_headers_raw, cbt_tp_chars_left)
                if cbt_tp_norm_opt_header is not nothing then
                    set cbt_tp_option_header to cbt_tp_norm_opt_header.cells
                    set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_opt_header.chars
                    set cbt_tp_header to cbt_tp_option_header
                    set cbt_tp_header_from_field to yes
                    set cbt_tp_all_headers to push(cbt_tp_all_headers, cbt_tp_option_header)
                end
                set cbt_tp_option_header_set to yes
            end
        end
        if _has(options, "header") then
            set cbt_tp_opt_alt_raw to _field(options, "header", nothing)
            if cbt_tp_opt_alt_raw is not nothing then
                set cbt_tp_norm_opt_alt to _table_normalize_header(cbt_tp_opt_alt_raw, cbt_tp_chars_left)
                if cbt_tp_norm_opt_alt is not nothing then
                    set cbt_tp_option_alt to cbt_tp_norm_opt_alt.cells
                    set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_opt_alt.chars
                    if cbt_tp_option_header_set is no then
                        set cbt_tp_header to cbt_tp_option_alt
                        set cbt_tp_header_from_field to yes
                    end
                    set cbt_tp_all_headers to push(cbt_tp_all_headers, cbt_tp_option_alt)
                end
                if cbt_tp_option_header_set is no then
                    set cbt_tp_option_header_set to yes
                end
            end
        end
        set cbt_tp_has_header to no
        if is_record(table) then
            set cbt_tp_has_header to _switch(_field(options, "has_header", no), no)
        else
            set cbt_tp_has_header to _switch(_field(options, "has_header", yes), yes)
        end
        set cbt_tp_show_header to _first_option(options, ["show_header", "include_header"], yes)
        set cbt_tp_source to cbt_tp_rows
        if cbt_tp_header is nothing and cbt_tp_has_header and cbt_tp_show_header then
            if length(cbt_tp_rows) > 0 then
                set cbt_tp_header to cbt_tp_rows[0]
                set cbt_tp_header_from_field to no
                set cbt_tp_source to []
                set cbt_tp_index to 1
                while cbt_tp_index < length(cbt_tp_rows)
                    set cbt_tp_source to push(cbt_tp_source, cbt_tp_rows[cbt_tp_index])
                    set cbt_tp_index to cbt_tp_index + 1
                end
            end
        else if cbt_tp_header is nothing and cbt_tp_has_header and cbt_tp_show_header is no then
            // Header display disabled with no explicit header: keep all rows as data.
            set cbt_tp_header to nothing
            set cbt_tp_header_from_field to no
            set cbt_tp_source to cbt_tp_rows
        end
        if cbt_tp_header is nothing then
            give back {header: [], header_from_field: no, all_headers: cbt_tp_all_headers, rows: cbt_tp_source, extra_rows: cbt_tp_extra_rows}
        end
        give back {header: cbt_tp_header, header_from_field: cbt_tp_header_from_field, all_headers: cbt_tp_all_headers, rows: cbt_tp_source, extra_rows: cbt_tp_extra_rows}
    end
    to _blank_row(widths, style)
        set cbt_blank_parts to []
        set cbt_blank_parts to push(cbt_blank_parts, style.v)
        set cbt_blank_index to 0
        while cbt_blank_index < length(widths)
            if cbt_blank_index > 0 then
                set cbt_blank_parts to push(cbt_blank_parts, style.v)
            end
            set cbt_blank_parts to push(cbt_blank_parts, _repeat(" ", widths[cbt_blank_index]))
            set cbt_blank_index to cbt_blank_index + 1
        end
        set cbt_blank_parts to push(cbt_blank_parts, style.v)
        give back text.join(cbt_blank_parts, "")
    end
    to _render_row(cells, cell_widths, widths, aligns, padding, style)
        set cbt_rr_parts to []
        set cbt_rr_parts to push(cbt_rr_parts, style.v)
        set cbt_rr_index to 0
        while cbt_rr_index < length(widths)
            if cbt_rr_index > 0 then
                set cbt_rr_parts to push(cbt_rr_parts, style.v)
            end
            set cbt_rr_cell to ""
            set cbt_rr_cell_width to 0
            if cbt_rr_index < length(cells) then
                set cbt_rr_cell to cells[cbt_rr_index]
                if cbt_rr_index < length(cell_widths) then
                    set cbt_rr_cell_width to cell_widths[cbt_rr_index]
                end
            end
            set cbt_rr_padded to _pad_measured(cbt_rr_cell, cbt_rr_cell_width, widths[cbt_rr_index], aligns[cbt_rr_index], " ")
            set cbt_rr_parts to push(cbt_rr_parts, _repeat(" ", padding.left))
            set cbt_rr_parts to push(cbt_rr_parts, cbt_rr_padded)
            set cbt_rr_parts to push(cbt_rr_parts, _repeat(" ", padding.right))
            set cbt_rr_index to cbt_rr_index + 1
        end
        set cbt_rr_parts to push(cbt_rr_parts, style.v)
        give back text.join(cbt_rr_parts, "")
    end
    to render_table(table, options)
        set cbt_tbl_options to _check_option_keys(_options(options, CBT_TABLE_KEYS, "render_table"), CBT_TABLE_KEYS, "render_table")
        set cbt_tbl_policy to _policy(cbt_tbl_options)
        set cbt_tbl_style to _style_option(cbt_tbl_options)
        set cbt_tbl_padding to _padding_with(_field(cbt_tbl_options, "padding", nothing), {left: 1, right: 1, top: 0, bottom: 0})
        set cbt_tbl_parts to _table_parts(table, cbt_tbl_options)
        set cbt_tbl_header_raw to cbt_tbl_parts.header
        set cbt_tbl_rows_raw to cbt_tbl_parts.rows
        set cbt_tbl_show_header to _first_option(cbt_tbl_options, ["show_header", "include_header"], yes)
        set cbt_tbl_strict to _switch(_field(cbt_tbl_options, "strict_width", no), no)
        set cbt_tbl_row_lines to _first_option(cbt_tbl_options, ["row_separators", "row_lines", "separators"], no)
        set cbt_tbl_requested_widths to _table_requested_widths(cbt_tbl_options)
        set cbt_tbl_header_shown to no
        if cbt_tbl_show_header and length(cbt_tbl_header_raw) > 0 then
            set cbt_tbl_header_shown to yes
        end
        set cbt_tbl_columns to 0
        if cbt_tbl_header_shown then
            set cbt_tbl_columns to length(cbt_tbl_header_raw)
        end
        for each cbt_tbl_scan in cbt_tbl_rows_raw
            if length(cbt_tbl_scan) > cbt_tbl_columns then
                set cbt_tbl_columns to length(cbt_tbl_scan)
            end
        end
        set cbt_tbl_aligns to _aligns_option(cbt_tbl_options, cbt_tbl_columns, "left")
        set cbt_tbl_header_aligns to _aligns(_field(cbt_tbl_options, "header_align", nothing), cbt_tbl_columns, "left")
        set cbt_tbl_line_count to 2 + length(cbt_tbl_rows_raw) * (cbt_tbl_padding.top + cbt_tbl_padding.bottom + 1)
        if cbt_tbl_header_shown then
            set cbt_tbl_line_count to cbt_tbl_line_count + cbt_tbl_padding.top + cbt_tbl_padding.bottom + 1
            if length(cbt_tbl_rows_raw) > 0 then
                set cbt_tbl_line_count to cbt_tbl_line_count + 1
            end
        end
        if cbt_tbl_row_lines and length(cbt_tbl_rows_raw) > 1 then
            set cbt_tbl_line_count to cbt_tbl_line_count + length(cbt_tbl_rows_raw) - 1
        end
        // Structural budget preflight uses requested widths before any cell scan.
        set cbt_tbl_floor_width to 1
        set cbt_tbl_floor_col to 0
        while cbt_tbl_floor_col < cbt_tbl_columns
            set cbt_tbl_floor_inner to 1
            if cbt_tbl_floor_col < length(cbt_tbl_requested_widths) then
                set cbt_tbl_floor_inner to cbt_tbl_requested_widths[cbt_tbl_floor_col]
            end
            set cbt_tbl_floor_width to cbt_tbl_floor_width + cbt_tbl_floor_inner + cbt_tbl_padding.left + cbt_tbl_padding.right + 1
            set cbt_tbl_floor_col to cbt_tbl_floor_col + 1
        end
        _check_output_budget(cbt_tbl_line_count * cbt_tbl_floor_width, cbt_tbl_line_count)
        if cbt_tbl_columns is 0 then
            if length(cbt_tbl_header_raw) > 0 then
                set cbt_tbl_dummy_zero_header to _validate_table_header(cbt_tbl_header_raw, cbt_tbl_policy)
            end
            for each cbt_tbl_zero_header in cbt_tbl_parts.all_headers
                set cbt_tbl_dummy_header to _validate_table_header(cbt_tbl_zero_header, cbt_tbl_policy)
            end
            for each cbt_tbl_zero_rows in cbt_tbl_parts.extra_rows
                set cbt_tbl_dummy_rows to _validate_table_rows(cbt_tbl_zero_rows, cbt_tbl_policy)
            end
            give back ""
        end
        // Validate all cell text before measuring any display width.
        set cbt_tbl_header to []
        if length(cbt_tbl_header_raw) > 0 then
            set cbt_tbl_header to _validate_table_header(cbt_tbl_header_raw, cbt_tbl_policy)
        end
        for each cbt_tbl_alt_header in cbt_tbl_parts.all_headers
            if cbt_tbl_alt_header is not cbt_tbl_header_raw then
                set cbt_tbl_dummy_header to _validate_table_header(cbt_tbl_alt_header, cbt_tbl_policy)
            end
        end
        set cbt_tbl_rows to _validate_table_rows(cbt_tbl_rows_raw, cbt_tbl_policy)
        for each cbt_tbl_extra_rows in cbt_tbl_parts.extra_rows
            set cbt_tbl_dummy_rows to _validate_table_rows(cbt_tbl_extra_rows, cbt_tbl_policy)
        end
        if cbt_tbl_strict then
            if cbt_tbl_header_shown and length(cbt_tbl_header) > 0 then
                for each cbt_tbl_check in cbt_tbl_rows
                    if length(cbt_tbl_check) is not length(cbt_tbl_header) then
                        _fail("row width " + to_text(length(cbt_tbl_check)) + " does not match header width " + to_text(length(cbt_tbl_header)))
                    end
                end
            else
                for each cbt_tbl_check in cbt_tbl_rows
                    if length(cbt_tbl_check) is not cbt_tbl_columns then
                        _fail("row width " + to_text(length(cbt_tbl_check)) + " does not match table width " + to_text(cbt_tbl_columns))
                    end
                end
            end
        end
        if cbt_tbl_header_shown is no and length(cbt_tbl_rows) is 0 then
            give back ""
        end
        // Measure validated cells with a hard cap on total display columns.
        set cbt_tbl_display_left to CBT_MAX_DISPLAY_COLUMNS
        set cbt_tbl_header_widths to []
        if cbt_tbl_header_shown then
            for each cbt_tbl_head_cell in cbt_tbl_header
                set cbt_tbl_head_width to _display_width_limit(cbt_tbl_head_cell, cbt_tbl_display_left)
                if cbt_tbl_head_width > cbt_tbl_display_left then
                    _fail("table cells must not exceed " + to_text(CBT_MAX_DISPLAY_COLUMNS) + " display columns")
                end
                set cbt_tbl_display_left to cbt_tbl_display_left - cbt_tbl_head_width
                set cbt_tbl_header_widths to push(cbt_tbl_header_widths, cbt_tbl_head_width)
            end
        end
        set cbt_tbl_row_widths to []
        for each cbt_tbl_width_row in cbt_tbl_rows
            set cbt_tbl_width_row_values to []
            for each cbt_tbl_width_cell in cbt_tbl_width_row
                set cbt_tbl_cell_width to _display_width_limit(cbt_tbl_width_cell, cbt_tbl_display_left)
                if cbt_tbl_cell_width > cbt_tbl_display_left then
                    _fail("table cells must not exceed " + to_text(CBT_MAX_DISPLAY_COLUMNS) + " display columns")
                end
                set cbt_tbl_display_left to cbt_tbl_display_left - cbt_tbl_cell_width
                set cbt_tbl_width_row_values to push(cbt_tbl_width_row_values, cbt_tbl_cell_width)
            end
            set cbt_tbl_row_widths to push(cbt_tbl_row_widths, cbt_tbl_width_row_values)
        end
        set cbt_tbl_floor_width to 1
        set cbt_tbl_floor_col to 0
        set cbt_tbl_widths to []
        while cbt_tbl_floor_col < cbt_tbl_columns
            set cbt_tbl_natural to 0
            if cbt_tbl_header_shown and cbt_tbl_floor_col < length(cbt_tbl_header_widths) then
                set cbt_tbl_natural to cbt_tbl_header_widths[cbt_tbl_floor_col]
            end
            for each cbt_tbl_scan_widths in cbt_tbl_row_widths
                if cbt_tbl_floor_col < length(cbt_tbl_scan_widths) then
                    if cbt_tbl_scan_widths[cbt_tbl_floor_col] > cbt_tbl_natural then
                        set cbt_tbl_natural to cbt_tbl_scan_widths[cbt_tbl_floor_col]
                    end
                end
            end
            set cbt_tbl_widths to push(cbt_tbl_widths, cbt_tbl_natural)
            set cbt_tbl_floor_inner to cbt_tbl_natural
            if cbt_tbl_floor_col < length(cbt_tbl_requested_widths) then
                set cbt_tbl_floor_inner to cbt_tbl_requested_widths[cbt_tbl_floor_col]
            end
            set cbt_tbl_floor_width to cbt_tbl_floor_width + cbt_tbl_floor_inner + cbt_tbl_padding.left + cbt_tbl_padding.right + 1
            set cbt_tbl_floor_col to cbt_tbl_floor_col + 1
        end
        _check_output_budget(cbt_tbl_line_count * cbt_tbl_floor_width, cbt_tbl_line_count)
        set cbt_tbl_final_widths to []
        set cbt_tbl_inner_widths to []
        set cbt_tbl_line_width to 1
        set cbt_tbl_col to 0
        while cbt_tbl_col < cbt_tbl_columns
            set cbt_tbl_final_width to cbt_tbl_widths[cbt_tbl_col]
            if cbt_tbl_col < length(cbt_tbl_requested_widths) then
                set cbt_tbl_width to cbt_tbl_requested_widths[cbt_tbl_col]
                if cbt_tbl_width < cbt_tbl_widths[cbt_tbl_col] then
                    _fail("column width " + to_text(cbt_tbl_width) + " is smaller than the content width " + to_text(cbt_tbl_widths[cbt_tbl_col]))
                end
                set cbt_tbl_final_width to cbt_tbl_width
            end
            set cbt_tbl_final_widths to push(cbt_tbl_final_widths, cbt_tbl_final_width)
            set cbt_tbl_inner_col to cbt_tbl_final_width + cbt_tbl_padding.left + cbt_tbl_padding.right
            set cbt_tbl_inner_widths to push(cbt_tbl_inner_widths, cbt_tbl_inner_col)
            set cbt_tbl_line_width to cbt_tbl_line_width + cbt_tbl_inner_col + 1
            set cbt_tbl_col to cbt_tbl_col + 1
        end
        set cbt_tbl_widths to cbt_tbl_final_widths
        set cbt_tbl_out to []
        set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "top"))
        if cbt_tbl_header_shown then
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.top
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            set cbt_tbl_out to push(cbt_tbl_out, _render_row(cbt_tbl_header, cbt_tbl_header_widths, cbt_tbl_widths, cbt_tbl_header_aligns, cbt_tbl_padding, cbt_tbl_style))
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.bottom
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            if length(cbt_tbl_rows) > 0 then
                set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "middle"))
            end
        end
        set cbt_tbl_row_index to 0
        for each cbt_tbl_row in cbt_tbl_rows
            if cbt_tbl_row_index > 0 and cbt_tbl_row_lines then
                set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "middle"))
            end
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.top
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            set cbt_tbl_out to push(cbt_tbl_out, _render_row(cbt_tbl_row, cbt_tbl_row_widths[cbt_tbl_row_index], cbt_tbl_widths, cbt_tbl_aligns, cbt_tbl_padding, cbt_tbl_style))
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.bottom
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            set cbt_tbl_row_index to cbt_tbl_row_index + 1
        end
        set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "bottom"))
        set cbt_tbl_result to text.join(cbt_tbl_out, "\n")
        _check_output_budget(length(cbt_tbl_result), length(cbt_tbl_out))
        give back cbt_tbl_result
    end
    export render_box, render_table, pad_cell, align_right, divider
end
