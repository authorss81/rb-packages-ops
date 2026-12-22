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
    constant CBT_SGR_LONG_DIGITS_PATTERN to "[0-9]{10}"
    constant CBT_ASCII_CONTROLS to "\u0000\u0001\u0002\u0003\u0004\u0005\u0006\u0007\u0008\u0009\u000a\u000b\u000c\u000d\u000e\u000f\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b\u001c\u001d\u001e\u001f\u007f"
    constant CBT_MAX_WIDTH to 1000000
    constant CBT_MAX_PADDING to 10000
    constant CBT_MAX_ROWS to 10000
    constant CBT_MAX_COLUMNS to 1024
    constant CBT_MAX_CELLS to 200000
    constant CBT_MAX_TEXT to 1000000
    constant CBT_MAX_OUTPUT_CHARS to 4000000
    constant CBT_MAX_OUTPUT_LINES to 20000
    constant CBT_MAX_TABLE_TEXT to 4000000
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
    constant CBT_ZERO_RANGES to [[173, 173], [768, 879], [1155, 1161], [1425, 1469], [1471, 1471], [1473, 1474], [1476, 1477], [1479, 1479], [1536, 1541], [1552, 1562], [1564, 1564], [1611, 1631], [1648, 1648], [1750, 1757], [1759, 1764], [1767, 1768], [1770, 1773], [1807, 1807], [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035], [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087], [2089, 2093], [2137, 2139], [2192, 2193], [2199, 2207], [2250, 2306], [2362, 2362], [2364, 2364], [2369, 2376], [2381, 2381], [2385, 2391], [2402, 2403], [2433, 2433], [2492, 2492], [2497, 2500], [2509, 2509], [2530, 2531], [2558, 2558], [2561, 2562], [2620, 2620], [2625, 2626], [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673], [2677, 2677], [2689, 2690], [2748, 2748], [2753, 2757], [2759, 2760], [2765, 2765], [2786, 2787], [2810, 2815], [2817, 2817], [2876, 2876], [2879, 2879], [2881, 2884], [2893, 2893], [2901, 2902], [2914, 2915], [2946, 2946], [3008, 3008], [3021, 3021], [3072, 3072], [3076, 3076], [3132, 3132], [3134, 3136], [3142, 3144], [3146, 3149], [3157, 3158], [3170, 3171], [3201, 3201], [3260, 3260], [3263, 3263], [3270, 3270], [3276, 3277], [3298, 3299], [3328, 3329], [3387, 3388], [3393, 3396], [3405, 3405], [3426, 3427], [3457, 3457], [3530, 3530], [3538, 3540], [3542, 3542], [3633, 3633], [3636, 3642], [3655, 3662], [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893], [3895, 3895], [3897, 3897], [3953, 3966], [3968, 3972], [3974, 3975], [3981, 3991], [3993, 4028], [4038, 4038], [4141, 4144], [4146, 4151], [4153, 4154], [4157, 4158], [4184, 4185], [4190, 4192], [4209, 4212], [4226, 4226], [4229, 4230], [4237, 4237], [4253, 4253], [4448, 4607], [4957, 4959], [5906, 5908], [5938, 5939], [5970, 5971], [6002, 6003], [6068, 6069], [6071, 6077], [6086, 6086], [6089, 6099], [6109, 6109], [6155, 6159], [6277, 6278], [6313, 6313], [6432, 6434], [6439, 6440], [6450, 6450], [6457, 6459], [6679, 6680], [6683, 6683], [6742, 6742], [6744, 6750], [6752, 6752], [6754, 6754], [6757, 6764], [6771, 6780], [6783, 6783], [6832, 6862], [6912, 6915], [6964, 6964], [6966, 6970], [6972, 6972], [6978, 6978], [7019, 7027], [7040, 7041], [7074, 7077], [7080, 7081], [7083, 7085], [7142, 7142], [7144, 7145], [7149, 7149], [7151, 7153], [7212, 7219], [7222, 7223], [7376, 7378], [7380, 7392], [7394, 7400], [7405, 7405], [7412, 7412], [7416, 7417], [7616, 7679], [8203, 8207], [8234, 8238], [8288, 8292], [8294, 8303], [8400, 8432], [11503, 11505], [11647, 11647], [11744, 11775], [12330, 12333], [12441, 12442], [42607, 42610], [42612, 42621], [42654, 42655], [42736, 42737], [43010, 43010], [43014, 43014], [43019, 43019], [43045, 43046], [43052, 43052], [43204, 43205], [43232, 43249], [43263, 43263], [43302, 43309], [43335, 43345], [43392, 43394], [43443, 43443], [43446, 43449], [43452, 43453], [43493, 43493], [43561, 43566], [43569, 43570], [43573, 43574], [43587, 43587], [43596, 43596], [43644, 43644], [43696, 43696], [43698, 43700], [43703, 43704], [43710, 43711], [43713, 43713], [43756, 43757], [43766, 43766], [44005, 44005], [44008, 44008], [44013, 44013], [64286, 64286], [65024, 65039], [65056, 65071], [65279, 65279], [65529, 65531], [66045, 66045], [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154], [68159, 68159], [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69372, 69375], [69446, 69456], [69506, 69509], [69633, 69633], [69688, 69702], [69744, 69744], [69747, 69748], [69759, 69761], [69811, 69814], [69817, 69818], [69821, 69821], [69826, 69826], [69837, 69837], [69888, 69890], [69927, 69931], [69933, 69940], [70003, 70003], [70016, 70017], [70070, 70078], [70089, 70092], [70095, 70095], [70191, 70193], [70196, 70196], [70198, 70199], [70206, 70206], [70209, 70209], [70367, 70367], [70371, 70378], [70400, 70401], [70459, 70460], [70464, 70464], [70502, 70508], [70512, 70516], [70587, 70592], [70606, 70606], [70608, 70608], [70610, 70610], [70625, 70626], [70712, 70719], [70722, 70724], [70726, 70726], [70750, 70750], [70835, 70840], [70842, 70842], [70847, 70848], [70850, 70851], [71090, 71093], [71100, 71101], [71103, 71104], [71132, 71133], [71219, 71226], [71229, 71229], [71231, 71232], [71339, 71339], [71341, 71341], [71344, 71349], [71351, 71351], [71453, 71453], [71455, 71455], [71458, 71461], [71463, 71467], [71727, 71735], [71737, 71738], [71995, 71996], [71998, 71998], [72003, 72003], [72148, 72151], [72154, 72155], [72160, 72160], [72193, 72202], [72243, 72248], [72251, 72254], [72263, 72263], [72273, 72278], [72281, 72283], [72330, 72342], [72344, 72345], [72752, 72758], [72760, 72765], [72767, 72767], [72850, 72871], [72874, 72880], [72882, 72883], [72885, 72886], [73009, 73014], [73018, 73018], [73020, 73021], [73023, 73029], [73031, 73031], [73104, 73105], [73109, 73109], [73111, 73111], [73459, 73460], [73472, 73473], [73526, 73530], [73536, 73536], [73538, 73538], [73562, 73562], [78896, 78912], [78919, 78933], [90398, 90409], [90413, 90415], [92912, 92916], [92976, 92982], [94031, 94031], [94095, 94098], [94180, 94180], [113821, 113822], [113824, 113827], [118528, 118573], [118576, 118598], [119143, 119145], [119155, 119170], [119173, 119179], [119210, 119213], [119362, 119364], [121344, 121398], [121403, 121452], [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886], [122888, 122904], [122907, 122913], [122915, 122916], [122918, 122922], [123023, 123023], [123184, 123190], [123566, 123566], [123628, 123631], [124140, 124143], [124398, 124399], [125136, 125142], [125252, 125258], [127995, 127999], [917505, 917505], [917536, 917631], [917760, 917999]]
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
            if _is_control_code(cbt_sm_code) then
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
        set cbt_zr_low to 0
        set cbt_zr_high to length(CBT_ZERO_RANGES) - 1
        while cbt_zr_low <= cbt_zr_high
            set cbt_zr_mid to math.floor((cbt_zr_low + cbt_zr_high) / 2)
            if code < CBT_ZERO_RANGES[cbt_zr_mid][0] then
                set cbt_zr_high to cbt_zr_mid - 1
            else if code > CBT_ZERO_RANGES[cbt_zr_mid][1] then
                set cbt_zr_low to cbt_zr_mid + 1
            else
                give back yes
            end
        end
        give back no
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
        if code is 1564 then
            give back 0
        end
        if code >= 65529 and code <= 65531 then
            give back 0
        end
        if code >= 113824 and code <= 113827 then
            give back 0
        end
        if code >= 119155 and code <= 119162 then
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
        if code >= 768 and code <= 879 then
            give back 0
        end
        if code >= 1155 and code <= 1161 then
            give back 0
        end
        if code >= 1425 and code <= 1469 then
            give back 0
        end
        if code is 1471 or code is 1473 or code is 1474 or code is 1476 or code is 1477 or code is 1479 then
            give back 0
        end
        if code >= 1552 and code <= 1562 then
            give back 0
        end
        if code >= 1611 and code <= 1631 then
            give back 0
        end
        if code is 1648 then
            give back 0
        end
        if code >= 1750 and code <= 1756 then
            give back 0
        end
        if code >= 1759 and code <= 1764 then
            give back 0
        end
        if code >= 1767 and code <= 1768 then
            give back 0
        end
        if code >= 1770 and code <= 1773 then
            give back 0
        end
        if code is 1809 then
            give back 0
        end
        if code >= 1840 and code <= 1866 then
            give back 0
        end
        if code >= 1958 and code <= 1968 then
            give back 0
        end
        if code >= 2027 and code <= 2035 then
            give back 0
        end
        if code is 2045 then
            give back 0
        end
        if code >= 2070 and code <= 2073 then
            give back 0
        end
        if code >= 2075 and code <= 2083 then
            give back 0
        end
        if code >= 2085 and code <= 2087 then
            give back 0
        end
        if code >= 2089 and code <= 2093 then
            give back 0
        end
        if code >= 2137 and code <= 2139 then
            give back 0
        end
        if code >= 2199 and code <= 2207 then
            give back 0
        end
        if code >= 2250 and code <= 2273 then
            give back 0
        end
        if code >= 2275 and code <= 2306 then
            give back 0
        end
        if code is 2362 or code is 2364 then
            give back 0
        end
        if code >= 2369 and code <= 2376 then
            give back 0
        end
        if code is 2381 then
            give back 0
        end
        if code >= 2385 and code <= 2391 then
            give back 0
        end
        if code >= 2402 and code <= 2403 then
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
        if code is 94180 then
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
        // Ambiguous-width squared emoji letters render wide in terminals.
        if code >= 127344 and code <= 127359 then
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
    to _ansi_skip_csi(value, start)
        // Use the same strict SGR grammar as the validator so unvalidated
        // input cannot be silently skipped by a looser stripper.
        set cbt_ac_end to _ansi_valid_sgr(value, start)
        if cbt_ac_end >= 0 then
            give back cbt_ac_end
        end
        // Fail closed: do not skip an unrecognised CSI sequence.
        give back start
    end
    to _ansi_skip_string(value, start)
        set cbt_as_total to length(value)
        if start >= cbt_as_total then
            give back cbt_as_total
        end
        set cbt_as_window_len to cbt_as_total - start
        if cbt_as_window_len > CBT_MAX_OSC + 2 then
            set cbt_as_window_len to CBT_MAX_OSC + 2
        end
        set cbt_as_window to text.slice(value, start, cbt_as_window_len)
        set cbt_as_offset to 0
        while cbt_as_offset <= CBT_MAX_OSC
            if cbt_as_offset >= length(cbt_as_window) then
                give back cbt_as_total
            end
            set cbt_as_rest to text.slice(cbt_as_window, cbt_as_offset, length(cbt_as_window) - cbt_as_offset)
            set cbt_as_bel to text.index_of(cbt_as_rest, CBT_BEL)
            set cbt_as_st to text.index_of(cbt_as_rest, CBT_C1_ST)
            set cbt_as_esc to text.index_of(cbt_as_rest, CBT_ESC)
            set cbt_as_best to nothing
            if cbt_as_bel is not nothing then
                set cbt_as_best to cbt_as_bel
            end
            if cbt_as_st is not nothing then
                if cbt_as_best is nothing then
                    set cbt_as_best to cbt_as_st
                else if cbt_as_st < cbt_as_best then
                    set cbt_as_best to cbt_as_st
                end
            end
            if cbt_as_esc is not nothing then
                if cbt_as_best is nothing then
                    set cbt_as_best to cbt_as_esc
                else if cbt_as_esc < cbt_as_best then
                    set cbt_as_best to cbt_as_esc
                end
            end
            if cbt_as_best is nothing then
                give back cbt_as_total
            end
            set cbt_as_pos to cbt_as_offset + cbt_as_best
            if cbt_as_pos > CBT_MAX_OSC then
                give back cbt_as_total
            end
            set cbt_as_char to text.slice(cbt_as_window, cbt_as_pos, 1)
            if cbt_as_char is CBT_BEL or cbt_as_char is CBT_C1_ST then
                give back start + cbt_as_pos + 1
            end
            if cbt_as_pos + 1 < length(cbt_as_window) then
                if text.slice(cbt_as_window, cbt_as_pos + 1, 1) is "\\" then
                    give back start + cbt_as_pos + 2
                end
            end
            set cbt_as_offset to cbt_as_pos + 1
        end
        give back cbt_as_total
    end
    to _ansi_skip_escape(value, start)
        set cbt_ae_index to start + 1
        if cbt_ae_index >= length(value) then
            give back length(value)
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
                give back cbt_ae_total
            end
            set cbt_ae_char to text.slice(value, cbt_ae_index, 1)
            if not contains(CBT_INTERMEDIATES, cbt_ae_char) then
                give back cbt_ae_index + 1
            end
            set cbt_ae_index to cbt_ae_index + 1
            set cbt_ae_scanned to cbt_ae_scanned + 1
        end
        give back cbt_ae_total
    end
    to _strip_ansi(value)
        set cbt_sa_parts to []
        set cbt_sa_len to length(value)
        set cbt_sa_index to 0
        while cbt_sa_index < cbt_sa_len
            set cbt_sa_char to text.slice(value, cbt_sa_index, 1)
            if cbt_sa_char is CBT_ESC then
                set cbt_sa_index to _ansi_skip_escape(value, cbt_sa_index)
            else if cbt_sa_char is CBT_C1_CSI then
                set cbt_sa_index to _ansi_skip_csi(value, cbt_sa_index + 1)
            else if cbt_sa_char is CBT_C1_DCS or cbt_sa_char is CBT_C1_SOS or cbt_sa_char is CBT_C1_OSC or cbt_sa_char is CBT_C1_PM or cbt_sa_char is CBT_C1_APC then
                set cbt_sa_index to _ansi_skip_string(value, cbt_sa_index + 1)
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
    to _sgr_is_deceptive(params_text)
        if length(params_text) is 0 then
            give back no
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
            set cbt_sd_colon to text.index_of(cbt_sd_token, ":")
            if cbt_sd_colon is not nothing then
                set cbt_sd_head to text.slice(cbt_sd_token, 0, cbt_sd_colon)
                if length(cbt_sd_head) > 9 then
                    give back yes
                end
                if length(cbt_sd_head) is 0 then
                    set cbt_sd_code to 0
                else
                    set cbt_sd_code to to_number(cbt_sd_head)
                end
                if cbt_sd_code is 7 or cbt_sd_code is 8 then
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
                    set cbt_sd_code to to_number(cbt_sd_token)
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
                        set cbt_sd_mode to to_number(cbt_sd_next)
                    end
                    if cbt_sd_mode is 5 then
                        if cbt_sd_index + 2 >= cbt_sd_count then
                            give back yes
                        end
                        set cbt_sd_index to cbt_sd_index + 3
                    else if cbt_sd_mode is 2 then
                        if cbt_sd_index + 4 >= cbt_sd_count then
                            give back yes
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
        set cbt_vs_window_len to cbt_vs_total - start
        if cbt_vs_window_len > CBT_MAX_PARAMS + 1 then
            set cbt_vs_window_len to CBT_MAX_PARAMS + 1
        end
        set cbt_vs_window to text.slice(value, start, cbt_vs_window_len)
        set cbt_vs_mpos to text.index_of(cbt_vs_window, "m")
        if cbt_vs_mpos is nothing then
            give back -1
        end
        if cbt_vs_mpos > CBT_MAX_PARAMS then
            give back -1
        end
        set cbt_vs_params to text.slice(cbt_vs_window, 0, cbt_vs_mpos)
        if _sgr_chars_ok(cbt_vs_params) is no then
            give back -1
        end
        if _sgr_is_deceptive(cbt_vs_params) then
            give back -1
        end
        give back start + cbt_vs_mpos + 1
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
            set cbt_vu_authority to text.slice(cbt_vu_rest, 2, length(cbt_vu_rest) - 2)
            if length(cbt_vu_authority) is 0 then
                give back no
            end
            // Require a non-empty host between optional userinfo and port/path.
            set cbt_vu_host to cbt_vu_authority
            set cbt_vu_at to text.index_of(cbt_vu_host, "@")
            if cbt_vu_at is not nothing then
                set cbt_vu_host to text.slice(cbt_vu_host, cbt_vu_at + 1, length(cbt_vu_host) - cbt_vu_at - 1)
            end
            set cbt_vu_host_end to length(cbt_vu_host)
            for each cbt_vu_delim in ["/", "?", "#"]
                set cbt_vu_dpos to text.index_of(cbt_vu_host, cbt_vu_delim)
                if cbt_vu_dpos is not nothing then
                    if cbt_vu_dpos < cbt_vu_host_end then
                        set cbt_vu_host_end to cbt_vu_dpos
                    end
                end
            end
            set cbt_vu_host to text.slice(cbt_vu_host, 0, cbt_vu_host_end)
            if length(cbt_vu_host) is 0 then
                give back no
            end
            if text.slice(cbt_vu_host, 0, 1) is ":" then
                give back no
            end
            set cbt_vu_port_sep to text.index_of(cbt_vu_host, ":")
            if cbt_vu_port_sep is not nothing then
                if cbt_vu_port_sep is 0 then
                    give back no
                end
                if cbt_vu_port_sep + 1 >= length(cbt_vu_host) then
                    give back no
                end
            end
            give back yes
        end
        if cbt_vu_scheme is "mailto" then
            if length(cbt_vu_rest) is 0 then
                give back no
            end
            set cbt_vu_at to text.index_of(cbt_vu_rest, "@")
            if cbt_vu_at is nothing or cbt_vu_at <= 0 then
                give back no
            end
            if cbt_vu_at + 1 >= length(cbt_vu_rest) then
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
        set cbt_po_window_len to cbt_po_total - cbt_po_params_start
        if cbt_po_window_len > CBT_MAX_PARAMS + 1 then
            set cbt_po_window_len to CBT_MAX_PARAMS + 1
        end
        if cbt_po_window_len < 0 then
            give back nothing
        end
        set cbt_po_params_window to text.slice(value, cbt_po_params_start, cbt_po_window_len)
        set cbt_po_semi to text.index_of(cbt_po_params_window, ";")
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
        set cbt_po_uri_max to cbt_po_total - cbt_po_uri_start
        if cbt_po_uri_max > CBT_MAX_URI + 3 then
            set cbt_po_uri_max to CBT_MAX_URI + 3
        end
        set cbt_po_uri_window to text.slice(value, cbt_po_uri_start, cbt_po_uri_max)
        set cbt_po_bel to text.index_of(cbt_po_uri_window, CBT_BEL)
        set cbt_po_st to text.index_of(cbt_po_uri_window, CBT_C1_ST)
        set cbt_po_esc to text.index_of(cbt_po_uri_window, CBT_ESC)
        set cbt_po_term to nothing
        set cbt_po_term_kind to ""
        if cbt_po_bel is not nothing then
            set cbt_po_term to cbt_po_bel
            set cbt_po_term_kind to "bel"
        end
        if cbt_po_st is not nothing then
            if cbt_po_term is nothing then
                set cbt_po_term to cbt_po_st
                set cbt_po_term_kind to "st"
            else if cbt_po_st < cbt_po_term then
                set cbt_po_term to cbt_po_st
                set cbt_po_term_kind to "st"
            end
        end
        if cbt_po_esc is not nothing then
            if cbt_po_term is nothing then
                set cbt_po_term to cbt_po_esc
                set cbt_po_term_kind to "esc"
            else if cbt_po_esc < cbt_po_term then
                set cbt_po_term to cbt_po_esc
                set cbt_po_term_kind to "esc"
            end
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
                set cbt_fo_value to _switch(_field(options, cbt_fo_name, fallback), fallback)
                if not cbt_fo_have then
                    set cbt_fo_selected to cbt_fo_value
                    set cbt_fo_have to yes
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
    to _sgr_state_after(params_text, was_open)
        // Track SGR state conservatively: only a full reset (empty or 0 code)
        // closes styling; partial resets such as 39/49 leave other attributes open.
        if length(params_text) is 0 then
            give back no
        end
        // Each token overwrites the previous state, so only the final
        // semicolon-separated token decides whether styling is reset.
        set cbt_ss_last to text.last_index_of(params_text, ";")
        set cbt_ss_code to params_text
        if cbt_ss_last is not nothing then
            set cbt_ss_code to text.slice(params_text, cbt_ss_last + 1, length(params_text) - cbt_ss_last - 1)
        end
        set cbt_ss_colon to text.index_of(cbt_ss_code, ":")
        if cbt_ss_colon is not nothing then
            set cbt_ss_code to text.slice(cbt_ss_code, 0, cbt_ss_colon)
        end
        set cbt_ss_number to _sgr_number(cbt_ss_code)
        if cbt_ss_number is 0 then
            give back no
        end
        give back yes
    end
    to _validate_text(value, label, policy)
        if length(value) > CBT_MAX_TEXT then
            _fail(label + " must not exceed " + to_text(CBT_MAX_TEXT) + " characters")
        end
        if _ascii_printable(value) then
            give back value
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
                    set cbt_vt_sgr_params to text.slice(value, cbt_vt_index + 2, cbt_vt_end - cbt_vt_index - 3)
                    set cbt_vt_sgr_open to _sgr_state_after(cbt_vt_sgr_params, cbt_vt_sgr_open)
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
                set cbt_vt_sgr_params to text.slice(value, cbt_vt_index + 1, cbt_vt_end - cbt_vt_index - 2)
                set cbt_vt_sgr_open to _sgr_state_after(cbt_vt_sgr_params, cbt_vt_sgr_open)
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
        if _ascii_printable(value) then
            give back length(value)
        end
        set cbt_dw_text to _strip_ansi(value)
        set cbt_dw_total to 0
        set cbt_dw_index to 0
        set cbt_dw_prev_width to 0
        set cbt_dw_prev_code to 0
        set cbt_dw_join_next to no
        set cbt_dw_len to length(cbt_dw_text)
        while cbt_dw_index < cbt_dw_len
            set cbt_dw_char to text.slice(cbt_dw_text, cbt_dw_index, 1)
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
    to _copy_record(value)
        set cbt_cr_names to []
        set cbt_cr_values to []
        for each cbt_cr_key in keys(value)
            if not is_text(cbt_cr_key) then
                _fail("option field names must be text")
            end
            set cbt_cr_names to push(cbt_cr_names, cbt_cr_key)
            set cbt_cr_values to push(cbt_cr_values, collections.field(value, cbt_cr_key))
        end
        give back collections.namedtuple(cbt_cr_names, cbt_cr_values)
    end
    to _options(value)
        if value is nothing then
            give back {}
        end
        if is_text(value) then
            give back {style: value}
        end
        if is_record(value) then
            give back _copy_record(value)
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
        if _has(options, "column_widths") then
            set cbt_trw_selected to _table_normalize_widths(_field(options, "column_widths", nothing))
            set cbt_trw_have to yes
        end
        if _has(options, "widths") then
            set cbt_trw_alt to _table_normalize_widths(_field(options, "widths", nothing))
            if not cbt_trw_have then
                set cbt_trw_selected to cbt_trw_alt
                set cbt_trw_have to yes
            end
        end
        if cbt_trw_selected is nothing then
            give back []
        end
        give back cbt_trw_selected
    end
    to _aligns_option(options, count, fallback)
        set cbt_ao_names to ["aligns", "align", "column_aligns"]
        set cbt_ao_selected to nothing
        set cbt_ao_have to no
        for each cbt_ao_name in cbt_ao_names
            if _has(options, cbt_ao_name) then
                set cbt_ao_value to _aligns(_field(options, cbt_ao_name, nothing), count, fallback)
                if not cbt_ao_have then
                    set cbt_ao_selected to cbt_ao_value
                    set cbt_ao_have to yes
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
        if _has(options, "style") then
            set cbt_so_selected to _style(_field(options, "style", nothing))
            set cbt_so_have to yes
        end
        if _has(options, "charset") then
            set cbt_so_charset to _style(_field(options, "charset", nothing))
            if not cbt_so_have then
                set cbt_so_selected to cbt_so_charset
                set cbt_so_have to yes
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
        if _has(options, "position") then
            set cbt_dpo_selected to _rule_position(_field(options, "position", nothing))
            set cbt_dpo_have to yes
        end
        if _has(options, "where") then
            set cbt_dpo_where to _rule_position(_field(options, "where", nothing))
            if not cbt_dpo_have then
                set cbt_dpo_selected to cbt_dpo_where
                set cbt_dpo_have to yes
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
        if is_record(fill) and options is nothing then
            give back pad_cell(value, width, "right", nothing, fill)
        end
        give back pad_cell(value, width, "right", fill, options)
    end
    to divider(width, options)
        set cbt_div_options to _check_option_keys(_options(options), CBT_DIVIDER_KEYS, "divider")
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
        set cbt_box_options to _check_option_keys(_options(options), CBT_BOX_KEYS, "render_box")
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
        if _has(cbt_box_options, "width") then
            set cbt_box_inner to _index(_field(cbt_box_options, "width", cbt_box_natural), "box width")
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
                set cbt_tp_norm_header to _table_normalize_header(_field(table, "headers", nothing), cbt_tp_chars_left)
                if cbt_tp_norm_header is not nothing then
                    set cbt_tp_header to cbt_tp_norm_header.cells
                    set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_header.chars
                    set cbt_tp_header_from_field to yes
                    set cbt_tp_all_headers to push(cbt_tp_all_headers, cbt_tp_header)
                else
                    set cbt_tp_header to nothing
                    set cbt_tp_header_from_field to no
                end
                set cbt_tp_table_header_set to yes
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
        if _has(options, "headers") then
            set cbt_tp_norm_opt_header to _table_normalize_header(_field(options, "headers", nothing), cbt_tp_chars_left)
            set cbt_tp_option_header to nothing
            if cbt_tp_norm_opt_header is not nothing then
                set cbt_tp_option_header to cbt_tp_norm_opt_header.cells
                set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_opt_header.chars
            end
            set cbt_tp_header to cbt_tp_option_header
            if cbt_tp_option_header is not nothing then
                set cbt_tp_header_from_field to yes
                set cbt_tp_all_headers to push(cbt_tp_all_headers, cbt_tp_option_header)
            else
                set cbt_tp_header_from_field to no
            end
            set cbt_tp_option_header_set to yes
        end
        if _has(options, "header") then
            set cbt_tp_norm_opt_alt to _table_normalize_header(_field(options, "header", nothing), cbt_tp_chars_left)
            set cbt_tp_option_alt to nothing
            if cbt_tp_norm_opt_alt is not nothing then
                set cbt_tp_option_alt to cbt_tp_norm_opt_alt.cells
                set cbt_tp_chars_left to cbt_tp_chars_left - cbt_tp_norm_opt_alt.chars
            end
            if cbt_tp_option_header_set is no then
                set cbt_tp_header to cbt_tp_option_alt
                if cbt_tp_option_alt is not nothing then
                    set cbt_tp_header_from_field to yes
                else
                    set cbt_tp_header_from_field to no
                end
                set cbt_tp_option_header_set to yes
            end
            if cbt_tp_option_alt is not nothing then
                set cbt_tp_all_headers to push(cbt_tp_all_headers, cbt_tp_option_alt)
            end
        end
        set cbt_tp_has_header to no
        if is_record(table) then
            set cbt_tp_has_header to _switch(_field(options, "has_header", no), no)
        else
            set cbt_tp_has_header to _switch(_field(options, "has_header", yes), yes)
        end
        set cbt_tp_source to cbt_tp_rows
        if cbt_tp_header is nothing and cbt_tp_has_header then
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
        set cbt_tbl_options to _check_option_keys(_options(options), CBT_TABLE_KEYS, "render_table")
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
        set cbt_tbl_header_widths to []
        if cbt_tbl_header_shown then
            for each cbt_tbl_head_cell in cbt_tbl_header_raw
                set cbt_tbl_header_widths to push(cbt_tbl_header_widths, _display_width(cbt_tbl_head_cell))
            end
        end
        set cbt_tbl_row_widths to []
        for each cbt_tbl_width_row in cbt_tbl_rows_raw
            set cbt_tbl_width_row_values to []
            for each cbt_tbl_width_cell in cbt_tbl_width_row
                set cbt_tbl_width_row_values to push(cbt_tbl_width_row_values, _display_width(cbt_tbl_width_cell))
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
