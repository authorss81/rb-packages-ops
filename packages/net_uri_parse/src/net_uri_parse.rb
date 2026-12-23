import hex
import regex

module net_uri_parse
    constant NUP_MAX_URI_LENGTH to 1048576
    constant NUP_MAX_QUERY_LENGTH to 1048576
    constant NUP_MAX_QUERY_PAIRS to 10000
    constant NUP_MAX_QUERY_SEPARATORS to 10000
    constant NUP_MAX_PATH_SEGMENTS to 65536
    constant NUP_MAX_HOST_LABELS to 128
    constant NUP_MAX_IPV6_LENGTH to 64
    constant NUP_MAX_HOST_LENGTH to 253
    constant NUP_MAX_HOST_LABEL_LENGTH to 63
    constant NUP_MAX_PORT_LENGTH to 65536
    constant NUP_MAX_DIAGNOSTIC_LENGTH to 128
    constant NUP_MAX_DIAGNOSTIC_MESSAGE_LENGTH to 256
    constant NUP_MAX_PERCENT_DECODE_PASSES to 8
    constant NUP_MAX_COMPONENT_LENGTH to 1048576
    constant NUP_DECODE_MODE_CONTROL_ONLY to 0
    constant NUP_DECODE_MODE_URI_COMPONENT to 1
    constant NUP_DECODE_MODE_URI_QUERY to 2
    constant NUP_DECODE_MODE_SAFE_BOUNDARY to 3
    constant NUP_DECODE_MODE_URI_ASCII to 4
    constant NUP_DECODE_MODE_CLI_SAFE to 5
    // Query record fields are kept as flat text names for caller ergonomics.
    // Structural escaping protects every underscore/dunder/private and
    // upper-case/prototype-shaped name without enumerating dunder methods.
    // Lowercase identifier-shaped keys fail closed: only an explicit safe
    // compatibility allowlist stays unescaped. Any runtime builtin, keyword,
    // module, or prototype token added in a future release therefore emits an
    // escaped field instead of relying on a hand-maintained denylist snapshot.
    // Punctuation/non-ASCII keys keep their injective per-byte percent form.
    // Unicode general-category Cc/Cf/Zl/Zp controls, derived from the
    // complete category table (including the U+2066..U+2069 bidi isolates),
    // kept sorted and non-overlapping for binary search. These are refused on
    // every raw, decoded, and boundary validation layer.
    constant NUP_HEX_UPPER_TEXT to "0123456789ABCDEF"
    constant NUP_FORBIDDEN_CATEGORY_RANGES to [
        [0, 31], [127, 159], [173, 173], [847, 847], [1536, 1541],
        [1564, 1564], [1757, 1758], [1807, 1807], [1809, 1809],
        [2192, 2193], [2274, 2275], [6155, 6159], [8203, 8207],
        [8232, 8238], [8288, 8293], [8294, 8297], [8298, 8303],
        [13430, 13463], [65024, 65039], [65279, 65279], [65529, 65531],
        [69821, 69821], [69837, 69837], [78896, 78912], [113824, 113827],
        [119155, 119170], [119210, 119213], [123023, 123023],
        [123184, 123190], [124140, 124143], [125136, 125142],
        [917505, 917505], [917536, 917631], [917760, 917999]
    ]
    constant NUP_SAFE_BARE_QUERY_KEYS to " a b c dup j k k0 k16 k499 k1999 k5999 other q tag x y z "
    constant NUP_BOUNDARY_LETTER_RANGES to [[170, 170], [181, 181], [186, 186], [192, 214], [216, 246], [248, 705], [710, 721], [736, 740], [748, 748], [750, 750], [880, 884], [886, 887], [890, 893], [895, 895], [902, 902], [904, 906], [908, 908], [910, 929], [931, 1013], [1015, 1153], [1162, 1327], [1329, 1366], [1369, 1369], [1376, 1416], [1488, 1514], [1519, 1522], [1568, 1610], [1646, 1647], [1649, 1747], [1749, 1749], [1765, 1766], [1774, 1775], [1786, 1788], [1791, 1791], [1808, 1808], [1810, 1839], [1869, 1957], [1969, 1969], [1994, 2026], [2036, 2037], [2042, 2042], [2048, 2069], [2074, 2074], [2084, 2084], [2088, 2088], [2112, 2136], [2144, 2154], [2160, 2183], [2185, 2190], [2208, 2249], [2308, 2361], [2365, 2365], [2384, 2384], [2392, 2401], [2417, 2432], [2437, 2444], [2447, 2448], [2451, 2472], [2474, 2480], [2482, 2482], [2486, 2489], [2493, 2493], [2510, 2510], [2524, 2525], [2527, 2529], [2544, 2545], [2556, 2556], [2565, 2570], [2575, 2576], [2579, 2600], [2602, 2608], [2610, 2611], [2613, 2614], [2616, 2617], [2649, 2652], [2654, 2654], [2674, 2676], [2693, 2701], [2703, 2705], [2707, 2728], [2730, 2736], [2738, 2739], [2741, 2745], [2749, 2749], [2768, 2768], [2784, 2785], [2809, 2809], [2821, 2828], [2831, 2832], [2835, 2856], [2858, 2864], [2866, 2867], [2869, 2873], [2877, 2877], [2908, 2909], [2911, 2913], [2929, 2929], [2947, 2947], [2949, 2954], [2958, 2960], [2962, 2965], [2969, 2970], [2972, 2972], [2974, 2975], [2979, 2980], [2984, 2986], [2990, 3001], [3024, 3024], [3077, 3084], [3086, 3088], [3090, 3112], [3114, 3129], [3133, 3133], [3160, 3162], [3165, 3165], [3168, 3169], [3200, 3200], [3205, 3212], [3214, 3216], [3218, 3240], [3242, 3251], [3253, 3257], [3261, 3261], [3293, 3294], [3296, 3297], [3313, 3314], [3332, 3340], [3342, 3344], [3346, 3386], [3389, 3389], [3406, 3406], [3412, 3414], [3423, 3425], [3450, 3455], [3461, 3478], [3482, 3505], [3507, 3515], [3517, 3517], [3520, 3526], [3585, 3632], [3634, 3635], [3648, 3654], [3713, 3714], [3716, 3716], [3718, 3722], [3724, 3747], [3749, 3749], [3751, 3760], [3762, 3763], [3773, 3773], [3776, 3780], [3782, 3782], [3804, 3807], [3840, 3840], [3904, 3911], [3913, 3948], [3976, 3980], [4096, 4138], [4159, 4159], [4176, 4181], [4186, 4189], [4193, 4193], [4197, 4198], [4206, 4208], [4213, 4225], [4238, 4238], [4256, 4293], [4295, 4295], [4301, 4301], [4304, 4346], [4348, 4680], [4682, 4685], [4688, 4694], [4696, 4696], [4698, 4701], [4704, 4744], [4746, 4749], [4752, 4784], [4786, 4789], [4792, 4798], [4800, 4800], [4802, 4805], [4808, 4822], [4824, 4880], [4882, 4885], [4888, 4954], [4992, 5007], [5024, 5109], [5112, 5117], [5121, 5740], [5743, 5759], [5761, 5786], [5792, 5866], [5873, 5880], [5888, 5905], [5919, 5937], [5952, 5969], [5984, 5996], [5998, 6000], [6016, 6067], [6103, 6103], [6108, 6108], [6176, 6264], [6272, 6276], [6279, 6312], [6314, 6314], [6320, 6389], [6400, 6430], [6480, 6509], [6512, 6516], [6528, 6571], [6576, 6601], [6656, 6678], [6688, 6740], [6823, 6823], [6917, 6963], [6981, 6988], [7043, 7072], [7086, 7087], [7098, 7141], [7168, 7203], [7245, 7247], [7258, 7293], [7296, 7306], [7312, 7354], [7357, 7359], [7401, 7404], [7406, 7411], [7413, 7414], [7418, 7418], [7424, 7615], [7680, 7957], [7960, 7965], [7968, 8005], [8008, 8013], [8016, 8023], [8025, 8025], [8027, 8027], [8029, 8029], [8031, 8061], [8064, 8116], [8118, 8124], [8126, 8126], [8130, 8132], [8134, 8140], [8144, 8147], [8150, 8155], [8160, 8172], [8178, 8180], [8182, 8188], [8305, 8305], [8319, 8319], [8336, 8348], [8450, 8450], [8455, 8455], [8458, 8467], [8469, 8469], [8473, 8477], [8484, 8484], [8486, 8486], [8488, 8488], [8490, 8493], [8495, 8505], [8508, 8511], [8517, 8521], [8526, 8526], [8579, 8580], [11264, 11492], [11499, 11502], [11506, 11507], [11520, 11557], [11559, 11559], [11565, 11565], [11568, 11623], [11631, 11631], [11648, 11670], [11680, 11686], [11688, 11694], [11696, 11702], [11704, 11710], [11712, 11718], [11720, 11726], [11728, 11734], [11736, 11742], [11823, 11823], [12293, 12294], [12337, 12341], [12347, 12348], [12353, 12438], [12445, 12447], [12449, 12538], [12540, 12543], [12549, 12591], [12593, 12686], [12704, 12735], [12784, 12799], [13312, 19903], [19968, 42124], [42192, 42237], [42240, 42508], [42512, 42527], [42538, 42539], [42560, 42606], [42623, 42653], [42656, 42725], [42775, 42783], [42786, 42888], [42891, 42957], [42960, 42961], [42963, 42963], [42965, 42972], [42994, 43009], [43011, 43013], [43015, 43018], [43020, 43042], [43072, 43123], [43138, 43187], [43250, 43255], [43259, 43259], [43261, 43262], [43274, 43301], [43312, 43334], [43360, 43388], [43396, 43442], [43471, 43471], [43488, 43492], [43494, 43503], [43514, 43518], [43520, 43560], [43584, 43586], [43588, 43595], [43616, 43638], [43642, 43642], [43646, 43695], [43697, 43697], [43701, 43702], [43705, 43709], [43712, 43712], [43714, 43714], [43739, 43741], [43744, 43754], [43762, 43764], [43777, 43782], [43785, 43790], [43793, 43798], [43808, 43814], [43816, 43822], [43824, 43866], [43868, 43881], [43888, 44002], [44032, 55203], [55216, 55238], [55243, 55291], [63744, 64109], [64112, 64217], [64256, 64262], [64275, 64279], [64285, 64285], [64287, 64296], [64298, 64310], [64312, 64316], [64318, 64318], [64320, 64321], [64323, 64324], [64326, 64433], [64467, 64829], [64848, 64911], [64914, 64967], [65008, 65019], [65136, 65140], [65142, 65276], [65313, 65338], [65345, 65370], [65382, 65470], [65474, 65479], [65482, 65487], [65490, 65495], [65498, 65500], [65536, 65547], [65549, 65574], [65576, 65594], [65596, 65597], [65599, 65613], [65616, 65629], [65664, 65786], [66176, 66204], [66208, 66256], [66304, 66335], [66349, 66368], [66370, 66377], [66384, 66421], [66432, 66461], [66464, 66499], [66504, 66511], [66560, 66717], [66736, 66771], [66776, 66811], [66816, 66855], [66864, 66915], [66928, 66938], [66940, 66954], [66956, 66962], [66964, 66965], [66967, 66977], [66979, 66993], [66995, 67001], [67003, 67004], [67008, 67059], [67072, 67382], [67392, 67413], [67424, 67431], [67456, 67461], [67463, 67504], [67506, 67514], [67584, 67589], [67592, 67592], [67594, 67637], [67639, 67640], [67644, 67644], [67647, 67669], [67680, 67702], [67712, 67742], [67808, 67826], [67828, 67829], [67840, 67861], [67872, 67897], [67968, 68023], [68030, 68031], [68096, 68096], [68112, 68115], [68117, 68119], [68121, 68149], [68192, 68220], [68224, 68252], [68288, 68295], [68297, 68324], [68352, 68405], [68416, 68437], [68448, 68466], [68480, 68497], [68608, 68680], [68736, 68786], [68800, 68850], [68864, 68899], [68938, 68965], [68975, 68997], [69248, 69289], [69296, 69297], [69314, 69316], [69376, 69404], [69415, 69415], [69424, 69445], [69488, 69505], [69552, 69572], [69600, 69622], [69635, 69687], [69745, 69746], [69749, 69749], [69763, 69807], [69840, 69864], [69891, 69926], [69956, 69956], [69959, 69959], [69968, 70002], [70006, 70006], [70019, 70066], [70081, 70084], [70106, 70106], [70108, 70108], [70144, 70161], [70163, 70187], [70207, 70208], [70272, 70278], [70280, 70280], [70282, 70285], [70287, 70301], [70303, 70312], [70320, 70366], [70405, 70412], [70415, 70416], [70419, 70440], [70442, 70448], [70450, 70451], [70453, 70457], [70461, 70461], [70480, 70480], [70493, 70497], [70528, 70537], [70539, 70539], [70542, 70542], [70544, 70581], [70583, 70583], [70609, 70609], [70611, 70611], [70656, 70708], [70727, 70730], [70751, 70753], [70784, 70831], [70852, 70853], [70855, 70855], [71040, 71086], [71128, 71131], [71168, 71215], [71236, 71236], [71296, 71338], [71352, 71352], [71424, 71450], [71488, 71494], [71680, 71723], [71840, 71903], [71935, 71942], [71945, 71945], [71948, 71955], [71957, 71958], [71960, 71983], [71999, 71999], [72001, 72001], [72096, 72103], [72106, 72144], [72161, 72161], [72163, 72163], [72192, 72192], [72203, 72242], [72250, 72250], [72272, 72272], [72284, 72329], [72349, 72349], [72368, 72440], [72640, 72672], [72704, 72712], [72714, 72750], [72768, 72768], [72818, 72847], [72960, 72966], [72968, 72969], [72971, 73008], [73030, 73030], [73056, 73061], [73063, 73064], [73066, 73097], [73112, 73112], [73440, 73458], [73474, 73474], [73476, 73488], [73490, 73523], [73648, 73648], [73728, 74649], [74880, 75075], [77712, 77808], [77824, 78895], [78913, 78918], [78944, 82938], [82944, 83526], [90368, 90397], [92160, 92728], [92736, 92766], [92784, 92862], [92880, 92909], [92928, 92975], [92992, 92995], [93027, 93047], [93053, 93071], [93504, 93548], [93760, 93823], [93952, 94026], [94032, 94032], [94099, 94111], [94176, 94177], [94179, 94179], [94208, 100343], [100352, 101589], [101631, 101640], [110576, 110579], [110581, 110587], [110589, 110590], [110592, 110882], [110898, 110898], [110928, 110930], [110933, 110933], [110948, 110951], [110960, 111355], [113664, 113770], [113776, 113788], [113792, 113800], [113808, 113817], [119808, 119892], [119894, 119964], [119966, 119967], [119970, 119970], [119973, 119974], [119977, 119980], [119982, 119993], [119995, 119995], [119997, 120003], [120005, 120069], [120071, 120074], [120077, 120084], [120086, 120092], [120094, 120121], [120123, 120126], [120128, 120132], [120134, 120134], [120138, 120144], [120146, 120485], [120488, 120512], [120514, 120538], [120540, 120570], [120572, 120596], [120598, 120628], [120630, 120654], [120656, 120686], [120688, 120712], [120714, 120744], [120746, 120770], [120772, 120779], [122624, 122654], [122661, 122666], [122928, 122989], [123136, 123180], [123191, 123197], [123214, 123214], [123536, 123565], [123584, 123627], [124112, 124139], [124368, 124397], [124400, 124400], [124896, 124902], [124904, 124907], [124909, 124910], [124912, 124926], [124928, 125124], [125184, 125251], [125259, 125259], [126464, 126467], [126469, 126495], [126497, 126498], [126500, 126500], [126503, 126503], [126505, 126514], [126516, 126519], [126521, 126521], [126523, 126523], [126530, 126530], [126535, 126535], [126537, 126537], [126539, 126539], [126541, 126543], [126545, 126546], [126548, 126548], [126551, 126551], [126553, 126553], [126555, 126555], [126557, 126557], [126559, 126559], [126561, 126562], [126564, 126564], [126567, 126570], [126572, 126578], [126580, 126583], [126585, 126588], [126590, 126590], [126592, 126601], [126603, 126619], [126625, 126627], [126629, 126633], [126635, 126651], [131072, 173791], [173824, 177977], [177984, 178205], [178208, 183969], [183984, 191456], [191472, 192093], [194560, 195101], [196608, 201546], [201552, 205743]]
    // Additional explicit forbidden ranges (whitespace, lookalike delimiters,
    // presentation/compatibility blocks, and per-plane noncharacters) from
    // is_forbidden_code_point minus the category table above. Sorted and
    // disjoint from NUP_FORBIDDEN_CATEGORY_RANGES so regex classes stay exact.
    constant NUP_FORBIDDEN_EXTRA_RANGES to [
        [32, 32], [160, 160], [760, 760], [894, 894], [1417, 1417], [1475, 1475],
        [5760, 5760], [8192, 8202], [8228, 8231], [8239, 8239], [8260, 8260], [8264, 8264],
        [8287, 8287], [8725, 8725], [8758, 8758], [9585, 9586], [10744, 10744], [11904, 12255],
        [12288, 12351], [12800, 13055], [42889, 42889], [64976, 65007], [65040, 65151], [65280, 65519],
        [65534, 65535], [131070, 131071], [196606, 196607], [262142, 262143], [327678, 327679], [393214, 393215],
        [458750, 458751], [524286, 524287], [589822, 589823], [655358, 655359], [720894, 720895], [786430, 786431],
        [851966, 851967], [917502, 917503], [983038, 983039], [1048574, 1048575], [1114110, 1114111]
    ]
    constant NUP_NFKC_COMPATIBILITY_RANGES to [
        [688, 767], [306, 306], [307, 307], [329, 329], [383, 383],
        [452, 460], [496, 498], [8304, 8351], [8448, 8527],
        [12592, 12687], [12800, 13055], [63744, 64255],
        [64256, 64335], [65136, 65279], [119808, 120831]
    ]
    constant NUP_DECODED_CONTROL_PATTERN to "[\\x00-\\x1f\\x7f\\x80-\\x9f" + "\u005c" + "x" + "{" + "2028" + "}" + "\u005c" + "x" + "{" + "2029" + "}" + "]"
    constant NUP_NON_ASCII_PATTERN to "[^\\x00-\\x7F]"
    constant NUP_BOUNDARY_ASCII_DISALLOWED_PATTERN to "[\\x21-\\x2c\\x2f\\x3a-\\x40\\x5b-\\x5e\\x60\\x7b-\\x7d]"
    set _nup_forbidden_raw_pattern to nothing
    set _nup_forbidden_decoded_pattern to nothing
    set _nup_nfkc_pattern to nothing
    set _nup_boundary_allowed_pattern to nothing
    set _nup_boundary_not_allowed_pattern to nothing
    set _nup_boundary_letter_class to nothing


    to byte_length(value)
        give back length(bytes.from_text(value))
    end

    to split_bounded(value, delimiter, max_separators, reason)
        if byte_length(delimiter) is not 1 then
            refuse("internal delimiter must be one byte")
        end
        if text.count(value, delimiter) is greater than max_separators then
            refuse(reason)
        end
        give back text.split(value, delimiter)
    end

    to refuse(reason)
        // Unconditional fail-closed abort. Never depend on assert() because
        // hosts may compile assertions out. to_number on a non-numeric text
        // raises a catchable Runtime failure carrying the reason; indexing an
        // empty list is a structural non-returning fallback.
        set nup_refuse_text to to_text(reason)
        set nup_refuse_data to bytes.from_text(nup_refuse_text)
        set nup_refuse_total to length(nup_refuse_data)
        set nup_refuse_limit to NUP_MAX_DIAGNOSTIC_MESSAGE_LENGTH - 3
        set nup_refuse_truncated to no
        if nup_refuse_total is greater than nup_refuse_limit then
            set nup_refuse_truncated to yes
        end
        set nup_refuse_output to []
        set nup_refuse_index to 0
        // Truncate only on UTF-8 code-point boundaries so bytes.text never
        // sees a split multi-byte sequence and the documented failure reason
        // survives intact instead of raising an unrelated UTF-8 error.
        while nup_refuse_index is less than nup_refuse_total
            set nup_refuse_cp to utf8_code_point_at(nup_refuse_data, nup_refuse_index)
            if nup_refuse_cp[1] is greater than nup_refuse_limit then
                break
            end
            set nup_refuse_byte_index to nup_refuse_index
            while nup_refuse_byte_index is less than nup_refuse_cp[1]
                append("nup_refuse_output", nup_refuse_data[nup_refuse_byte_index])
                set nup_refuse_byte_index to nup_refuse_byte_index + 1
            end
            set nup_refuse_index to nup_refuse_cp[1]
        end
        if nup_refuse_index is less than nup_refuse_total then
            set nup_refuse_truncated to yes
        end
        set nup_refuse_bounded to bytes.text(nup_refuse_output)
        if nup_refuse_truncated then
            set nup_refuse_bounded to nup_refuse_bounded + "..."
        end
        set nup_refuse_ignored to to_number("net_uri_parse: " + nup_refuse_bounded)
        set nup_refuse_impossible to [][0]
        give back nup_refuse_impossible
    end

    to text_equal(left, right)
        // Ordinary structural equality for userinfo/authority consistency
        // checks. This is intentionally NOT constant-time and must not be
        // used to protect cryptographic secrets or passwords.
        if to_text(left) is to_text(right) then
            give back yes
        end
        give back no
    end

    to is_hex_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefABCDEF", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_ascii_trim_space(character)
        if character is "" then
            give back no
        end
        if text.index_of(" \t\n\r", character) is nothing then
            give back no
        end
        give back yes
    end

    to trim_ascii(value)
        if length(value) is 0 then
            give back value
        end
        // Large inputs use host-native regex trimming so an at-cap 1 MiB
        // whitespace prefix/suffix cannot burn per-byte interpreter loops.
        if length(value) is greater than 256 then
            set nup_trim_text to value
            if regex.is_match(nup_trim_text, "\\A[ \\t\\r\\n]") then
                set nup_trim_text to regex.replace(nup_trim_text, "\\A[ \\t\\r\\n]+", "")
            end
            if regex.is_match(nup_trim_text, "[ \\t\\r\\n]\\z") then
                set nup_trim_text to regex.replace(nup_trim_text, "[ \\t\\r\\n]+\\z", "")
            end
            give back nup_trim_text
        end
        set nup_trim_start to 0
        set nup_trim_end to length(value)
        while nup_trim_start is less than nup_trim_end
            if not is_ascii_trim_space(text.slice(value, nup_trim_start, 1)) then
                break
            end
            set nup_trim_start to nup_trim_start + 1
        end
        while nup_trim_end is greater than nup_trim_start
            if not is_ascii_trim_space(text.slice(value, nup_trim_end - 1, 1)) then
                break
            end
            set nup_trim_end to nup_trim_end - 1
        end
        give back text.slice(value, nup_trim_start, nup_trim_end - nup_trim_start)
    end

    to has_ascii_boundary_space(value)
        if value is "" then
            give back no
        end
        if is_ascii_trim_space(text.slice(value, 0, 1)) then
            give back yes
        end
        if is_ascii_trim_space(text.slice(value, length(value) - 1, 1)) then
            give back yes
        end
        give back no
    end

    to codepoint_hex_upper(value)
        set nup_chu_digits to NUP_HEX_UPPER_TEXT
        set nup_chu_n to value
        if nup_chu_n is 0 then
            give back "0"
        end
        set nup_chu_out to ""
        while nup_chu_n is greater than 0
            set nup_chu_rem to nup_chu_n - floor(nup_chu_n / 16) * 16
            set nup_chu_out to text.slice(nup_chu_digits, nup_chu_rem, 1) + nup_chu_out
            set nup_chu_n to floor(nup_chu_n / 16)
        end
        give back nup_chu_out
    end

    to codepoint_range_regex(lo, hi)
        set nup_crr_backslash to "\u005c"
        set nup_crr_open to bytes.text([123])
        set nup_crr_close to bytes.text([125])
        set nup_crr_start to nup_crr_backslash + "x" + nup_crr_open + codepoint_hex_upper(lo) + nup_crr_close
        if lo is hi then
            give back nup_crr_start
        end
        give back nup_crr_start + "-" + nup_crr_backslash + "x" + nup_crr_open + codepoint_hex_upper(hi) + nup_crr_close
    end

    to codepoint_ranges_class_body(ranges, min_code_point)
        set nup_crcb_parts to []
        for each nup_crcb_range in ranges
            set nup_crcb_lo to nup_crcb_range[0]
            set nup_crcb_hi to nup_crcb_range[1]
            if nup_crcb_lo is less than min_code_point then
                set nup_crcb_lo to min_code_point
            end
            if nup_crcb_lo is less than or equal to nup_crcb_hi then
                append("nup_crcb_parts", codepoint_range_regex(nup_crcb_lo, nup_crcb_hi))
            end
        end
        give back join(nup_crcb_parts, "")
    end

    to build_forbidden_unicode_pattern(allow_nbsp)
        set nup_bfup_all to []
        for each nup_bfup_range in NUP_FORBIDDEN_CATEGORY_RANGES
            append("nup_bfup_all", nup_bfup_range)
        end
        for each nup_bfup_range in NUP_FORBIDDEN_EXTRA_RANGES
            append("nup_bfup_all", nup_bfup_range)
        end
        set nup_bfup_parts to []
        for each nup_bfup_range in nup_bfup_all
            set nup_bfup_lo to nup_bfup_range[0]
            set nup_bfup_hi to nup_bfup_range[1]
            if nup_bfup_lo is less than 128 then
                set nup_bfup_lo to 128
            end
            if allow_nbsp is yes and nup_bfup_lo is less than or equal to 160 and nup_bfup_hi is greater than or equal to 160 then
                if nup_bfup_lo is less than 160 then
                    append("nup_bfup_parts", codepoint_range_regex(nup_bfup_lo, 159))
                end
                set nup_bfup_lo to 161
            end
            if nup_bfup_lo is less than or equal to nup_bfup_hi then
                append("nup_bfup_parts", codepoint_range_regex(nup_bfup_lo, nup_bfup_hi))
            end
        end
        give back "[" + join(nup_bfup_parts, "") + "]"
    end

    to forbidden_raw_unicode_pattern()
        if _nup_forbidden_raw_pattern is nothing then
            set _nup_forbidden_raw_pattern to build_forbidden_unicode_pattern(no)
        end
        give back _nup_forbidden_raw_pattern
    end

    to forbidden_decoded_unicode_pattern()
        if _nup_forbidden_decoded_pattern is nothing then
            set _nup_forbidden_decoded_pattern to build_forbidden_unicode_pattern(yes)
        end
        give back _nup_forbidden_decoded_pattern
    end

    to nfkc_compatibility_pattern()
        if _nup_nfkc_pattern is nothing then
            set _nup_nfkc_pattern to "[" + codepoint_ranges_class_body(NUP_NFKC_COMPATIBILITY_RANGES, 0) + "]"
        end
        give back _nup_nfkc_pattern
    end

    to boundary_allowed_pattern()
        if _nup_boundary_allowed_pattern is nothing then
            set nup_bap_backslash to "\u005c"
            set nup_bap_entries to "A-Za-z0-9 ._~" + nup_bap_backslash + "x2d" + codepoint_ranges_class_body(NUP_BOUNDARY_LETTER_RANGES, 0)
            set _nup_boundary_allowed_pattern to "\\A[" + nup_bap_entries + "]*\\z"
        end
        give back _nup_boundary_allowed_pattern
    end

    to boundary_nonletter_nonascii_pattern()
        if _nup_boundary_not_allowed_pattern is nothing then
            set _nup_boundary_not_allowed_pattern to "[^\\x00-\\x7F" + codepoint_ranges_class_body(NUP_BOUNDARY_LETTER_RANGES, 128) + "]"
        end
        give back _nup_boundary_not_allowed_pattern
    end

    to forbidden_raw_ascii_pattern(component)
        set nup_frap_parts to ["\\x00-\\x20", "\\x7f", "\\x22", "\\x23", "\\x3c", "\\x3e", "\\x5c", "\\x5e", "\\x60", "\\x7b", "\\x7c", "\\x7d"]
        if component is not "path" and component is not "query" and component is not "fragment" then
            append("nup_frap_parts", "\\x5b")
            append("nup_frap_parts", "\\x5d")
        end
        if component is "userinfo" then
            append("nup_frap_parts", "\\x40")
        end
        give back "[" + join(nup_frap_parts, "") + "]"
    end

    to decoded_forbidden_ascii_pattern(mode, component)
        set nup_dfap_parts to ["\\x22", "\\x3c", "\\x3e", "\\x5c", "\\x5e", "\\x60", "\\x7b", "\\x7c", "\\x7d"]
        if component is not "fragment" then
            if mode is NUP_DECODE_MODE_URI_QUERY then
                append("nup_dfap_parts", "\\x27")
            end
            if component is "userinfo" or component is "username" or component is "password" then
                append("nup_dfap_parts", "\\x23")
                append("nup_dfap_parts", "\\x40")
            end
        end
        give back "[" + join(nup_dfap_parts, "") + "]"
    end

    to validate_credential_consistency(userinfo, username, password)
        // Bound each field and the combined serialized credential before any
        // concatenation or comparison. Callers can otherwise request a 2 MiB
        // username+password concatenation and a long best-effort scan merely
        // to discover that the URI limit rejects the result.
        if userinfo is not nothing and is_text(userinfo) then
            if byte_length(userinfo) is greater than NUP_MAX_URI_LENGTH then
                refuse("userinfo exceeds maximum length")
            end
        end
        if username is not nothing and is_text(username) then
            if byte_length(username) is greater than NUP_MAX_URI_LENGTH then
                refuse("username exceeds maximum length")
            end
        end
        if password is not nothing and is_text(password) then
            if byte_length(password) is greater than NUP_MAX_URI_LENGTH then
                refuse("password exceeds maximum length")
            end
        end
        if userinfo is nothing or username is nothing then
            give back nothing
        end
        if not is_text(userinfo) then
            refuse("userinfo must be text")
        end
        if not is_text(username) then
            refuse("username must be text")
        end
        set nup_vcc_expected_length to byte_length(username)
        set nup_vcc_has_password to no
        if password is not nothing then
            if not is_text(password) then
                refuse("password must be text")
            end
            set nup_vcc_has_password to yes
            set nup_vcc_expected_length to nup_vcc_expected_length + 1 + byte_length(password)
        end
        if nup_vcc_expected_length is greater than NUP_MAX_URI_LENGTH then
            refuse("userinfo conflicts with username or password")
        end
        if byte_length(userinfo) is not nup_vcc_expected_length then
            refuse("userinfo conflicts with username or password")
        end
        set nup_vcc_expected to username
        if nup_vcc_has_password is yes then
            set nup_vcc_expected to username + ":" + password
        end
        if constant_time_text_equal(userinfo, nup_vcc_expected) is no then
            refuse("userinfo conflicts with username or password")
        end
        give back nothing
    end

    // Best-effort byte comparison for structural credential/authority
    // consistency checks. It is NOT a cryptographic constant-time primitive:
    // lengths and branches can leak timing, and large inputs use host-native
    // equality so untrusted 1 MiB credential fields cannot burn a per-byte
    // interpreter loop. Never use it (or URIs) to protect passwords, API keys,
    // or other secrets; use a real secret comparison primitive for those.
    to constant_time_text_equal(left, right)
        set nup_ctte_left to bytes.from_text(to_text(left))
        set nup_ctte_right to bytes.from_text(to_text(right))
        set nup_ctte_left_total to length(nup_ctte_left)
        set nup_ctte_right_total to length(nup_ctte_right)
        if nup_ctte_left_total is greater than 4096 or nup_ctte_right_total is greater than 4096 then
            if nup_ctte_left_total is not nup_ctte_right_total then
                give back no
            end
            if hex.encode(nup_ctte_left) is hex.encode(nup_ctte_right) then
                give back yes
            end
            give back no
        end
        set nup_ctte_length_diff to nup_ctte_left_total - nup_ctte_right_total
        set nup_ctte_accumulator to nup_ctte_length_diff * nup_ctte_length_diff
        set nup_ctte_limit to nup_ctte_left_total
        if nup_ctte_right_total is greater than nup_ctte_limit then
            set nup_ctte_limit to nup_ctte_right_total
        end
        set nup_ctte_index to 0
        while nup_ctte_index is less than nup_ctte_limit
            set nup_ctte_chunk_end to nup_ctte_index + 65536
            if nup_ctte_chunk_end is greater than nup_ctte_limit then
                set nup_ctte_chunk_end to nup_ctte_limit
            end
            while nup_ctte_index is less than nup_ctte_chunk_end
                set nup_ctte_left_byte to 0
                set nup_ctte_right_byte to 0
                if nup_ctte_index is less than nup_ctte_left_total then
                    set nup_ctte_left_byte to nup_ctte_left[nup_ctte_index]
                end
                if nup_ctte_index is less than nup_ctte_right_total then
                    set nup_ctte_right_byte to nup_ctte_right[nup_ctte_index]
                end
                set nup_ctte_byte_diff to nup_ctte_left_byte - nup_ctte_right_byte
                set nup_ctte_accumulator to nup_ctte_accumulator + nup_ctte_byte_diff * nup_ctte_byte_diff
                set nup_ctte_index to nup_ctte_index + 1
            end
        end
        if nup_ctte_accumulator is 0 then
            give back yes
        end
        give back no
    end

    to is_hex_byte(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 70 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 102 then
            give back yes
        end
        give back no
    end

    to hex_byte_value(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back byte - 48
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 70 then
            give back byte - 55
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 102 then
            give back byte - 87
        end
        give back nothing
    end

    to hex_digit_byte(value)
        if value is less than 10 then
            give back 48 + value
        end
        give back 55 + value
    end

    to escape_diagnostic(value)
        set nup_esc_text to to_text(value)
        set nup_esc_data to bytes.from_text(nup_esc_text)
        set nup_esc_output to []
        set nup_esc_index to 0
        set nup_esc_total to length(nup_esc_data)
        set nup_esc_emitted to 0
        set nup_esc_limit to NUP_MAX_DIAGNOSTIC_LENGTH - 3
        set nup_esc_truncated to no
        while nup_esc_index is less than nup_esc_total
            if nup_esc_emitted is greater than or equal to nup_esc_limit then
                set nup_esc_truncated to yes
                break
            end
            set nup_esc_byte to nup_esc_data[nup_esc_index]
            if nup_esc_byte is greater than or equal to 32 and nup_esc_byte is less than 127 and nup_esc_byte is not 39 and nup_esc_byte is not 92 then
                append("nup_esc_output", nup_esc_byte)
                set nup_esc_emitted to nup_esc_emitted + 1
            else
                if nup_esc_emitted + 5 is greater than nup_esc_limit then
                    set nup_esc_truncated to yes
                    break
                end
                set nup_esc_high to 0
                set nup_esc_rem to nup_esc_byte
                while nup_esc_rem is greater than or equal to 16
                    set nup_esc_high to nup_esc_high + 1
                    set nup_esc_rem to nup_esc_rem - 16
                end
                // Emit a doubled backslash to match the quoted Text repr used
                // by historical diagnostic messages and keep escape spelling
                // unambiguous in bounded single-line output.
                append("nup_esc_output", 92)
                append("nup_esc_output", 92)
                append("nup_esc_output", 120)
                append("nup_esc_output", hex_digit_byte(nup_esc_high))
                append("nup_esc_output", hex_digit_byte(nup_esc_rem))
                set nup_esc_emitted to nup_esc_emitted + 5
            end
            set nup_esc_index to nup_esc_index + 1
        end
        if nup_esc_truncated then
            append("nup_esc_output", 46)
            append("nup_esc_output", 46)
            append("nup_esc_output", 46)
        end
        give back bytes.text(nup_esc_output)
    end

    to lowercase_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back byte + 32
        end
        give back byte
    end

    to is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if byte_length(value) is greater than 256 then
            if regex.is_match(value, "\\A[0-9]+\\z") then
                give back yes
            end
            give back no
        end
        set nup_digits_data to bytes.from_text(value)
        if length(nup_digits_data) is 0 then
            give back no
        end
        for each nup_digits_byte in nup_digits_data
            if nup_digits_byte is less than 48 or nup_digits_byte is greater than 57 then
                give back no
            end
        end
        give back yes
    end

    to is_scheme(value)
        if not is_text(value) then
            give back no
        end
        if byte_length(value) is greater than 256 then
            if regex.is_match(value, "\\A[A-Za-z][A-Za-z0-9+.-]*\\z") then
                give back yes
            end
            give back no
        end
        set nup_scheme_data to bytes.from_text(value)
        set nup_scheme_total to length(nup_scheme_data)
        if nup_scheme_total is 0 then
            give back no
        end
        set nup_scheme_first to nup_scheme_data[0]
        if not ((nup_scheme_first is greater than or equal to 65 and nup_scheme_first is less than or equal to 90) or (nup_scheme_first is greater than or equal to 97 and nup_scheme_first is less than or equal to 122)) then
            give back no
        end
        set nup_scheme_index to 1
        while nup_scheme_index is less than nup_scheme_total
            set nup_scheme_byte to nup_scheme_data[nup_scheme_index]
            set nup_scheme_ok to nup_scheme_byte is 43 or nup_scheme_byte is 45 or nup_scheme_byte is 46 or (nup_scheme_byte is greater than or equal to 48 and nup_scheme_byte is less than or equal to 57) or (nup_scheme_byte is greater than or equal to 65 and nup_scheme_byte is less than or equal to 90) or (nup_scheme_byte is greater than or equal to 97 and nup_scheme_byte is less than or equal to 122)
            if nup_scheme_ok is no then
                give back no
            end
            set nup_scheme_index to nup_scheme_index + 1
        end
        give back yes
    end

    to is_unreserved_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        give back no
    end

    to is_sub_delim_byte(byte)
        if byte is 33 or byte is 36 or byte is 38 or byte is 39 or byte is 40 or byte is 41 or byte is 42 then
            give back yes
        end
        if byte is 43 or byte is 44 or byte is 59 or byte is 61 then
            give back yes
        end
        give back no
    end

    to is_pchar_byte(byte)
        if is_unreserved_byte(byte) or is_sub_delim_byte(byte) then
            give back yes
        end
        if byte is 58 or byte is 64 then
            give back yes
        end
        give back no
    end

    to is_uri_ascii_raw_byte(byte, component)
        if component is "username" then
            if is_unreserved_byte(byte) or is_sub_delim_byte(byte) then
                give back yes
            end
            give back no
        end
        if component is "userinfo" or component is "password" then
            if is_unreserved_byte(byte) or is_sub_delim_byte(byte) or byte is 58 then
                give back yes
            end
            give back no
        end
        if component is "path" or component is "query" or component is "fragment" then
            if is_pchar_byte(byte) then
                give back yes
            end
            if component is "path" then
                if byte is 47 then
                    give back yes
                end
                give back no
            end
            if byte is 47 or byte is 63 then
                give back yes
            end
            give back no
        end
        give back no
    end

    to is_ascii_alnum_byte(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        give back no
    end

    to is_boundary_allowed_byte(byte)
        if is_ascii_alnum_byte(byte) then
            give back yes
        end
        if byte is 32 or byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        give back no
    end

    to ascii_lowercase_byte_value(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back byte + 32
        end
        give back byte
    end

    to boundary_ascii_ci_matches(data, limit, expected)
        if limit is not byte_length(expected) then
            give back no
        end
        set nup_bacm_expected to bytes.from_text(expected)
        set nup_bacm_index to 0
        while nup_bacm_index is less than limit
            if ascii_lowercase_byte_value(data[nup_bacm_index]) is not nup_bacm_expected[nup_bacm_index] then
                give back no
            end
            set nup_bacm_index to nup_bacm_index + 1
        end
        give back yes
    end

    to is_boundary_reserved_device_name(data)
        // Windows strips trailing spaces/dots from a filename basename and
        // reserves CON, PRN, AUX, NUL, COM1..COM9, and LPT1..LPT9 regardless
        // of extension or ASCII case. Boundary mode fails closed on all of
        // them, including forms with a trailing-space basename before a dot.
        set nup_brdn_total to length(data)
        if nup_brdn_total is greater than 256 then
            set nup_brdn_text to ""
            set nup_brdn_text_ok to no
            try
                set nup_brdn_text to bytes.text(data)
                set nup_brdn_text_ok to yes
            catch error of Runtime
                set nup_brdn_text_ok to no
            end
            if nup_brdn_text_ok is yes then
                set nup_brdn_base_text to nup_brdn_text
                set nup_brdn_dot_at to text.index_of(nup_brdn_text, ".")
                if nup_brdn_dot_at is not nothing then
                    set nup_brdn_base_text to text.slice(nup_brdn_text, 0, nup_brdn_dot_at)
                end
                set nup_brdn_base_text to lowercase(nup_brdn_base_text)
                if regex.is_match(nup_brdn_base_text, "\\A(con|prn|aux|nul|com[1-9]|lpt[1-9]) *\\z") then
                    give back yes
                end
                give back no
            end
        end
        set nup_brdn_base_len to 0
        set nup_brdn_scanning to yes
        while nup_brdn_scanning is yes and nup_brdn_base_len is less than nup_brdn_total
            if data[nup_brdn_base_len] is 46 then
                set nup_brdn_scanning to no
            else
                set nup_brdn_base_len to nup_brdn_base_len + 1
            end
        end
        set nup_brdn_trimming to yes
        while nup_brdn_trimming is yes and nup_brdn_base_len is greater than 0
            if data[nup_brdn_base_len - 1] is 32 then
                set nup_brdn_base_len to nup_brdn_base_len - 1
            else
                set nup_brdn_trimming to no
            end
        end
        if nup_brdn_base_len is 3 then
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "con") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "prn") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "aux") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "nul") then
                give back yes
            end
        end
        if nup_brdn_base_len is 4 then
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com1") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com2") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com3") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com4") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com5") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com6") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com7") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com8") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "com9") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt1") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt2") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt3") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt4") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt5") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt6") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt7") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt8") then
                give back yes
            end
            if boundary_ascii_ci_matches(data, nup_brdn_base_len, "lpt9") then
                give back yes
            end
        end
        give back no
    end

    to is_cli_safe_byte(byte)
        if is_ascii_alnum_byte(byte) then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 47 then
            give back yes
        end
        give back no
    end

    to is_boundary_unicode_letter_code_point(code_point)
        // Actual Unicode Letter (L*) ranges only. Symbols, punctuation, marks,
        // digits, presentation forms, and homoglyph blocks stay refused rather
        // than relying on broad blocks that contain punctuation such as Arabic
        // comma U+060C or Katakana middle dot U+30FB.
        // The table is sorted and non-overlapping, so binary search keeps this
        // O(log n) per code point instead of a linear scan that a large
        // non-ASCII payload could turn into an algorithmic CPU DoS.
        // Fast paths for the largest common letter blocks in the sorted
        // table. They match table entries exactly and keep large CJK/Hangul
        // payloads linear without per-code-point binary search overhead.
        if code_point is greater than or equal to 13312 and code_point is less than or equal to 19903 then
            give back yes
        end
        if code_point is greater than or equal to 19968 and code_point is less than or equal to 42124 then
            give back yes
        end
        if code_point is greater than or equal to 44032 and code_point is less than or equal to 55203 then
            give back yes
        end
        if code_point is greater than or equal to 131072 and code_point is less than or equal to 173791 then
            give back yes
        end
        if code_point is greater than or equal to 65313 and code_point is less than or equal to 65338 then
            give back yes
        end
        if code_point is greater than or equal to 65345 and code_point is less than or equal to 65370 then
            give back yes
        end
        set nup_bul_low to 0
        set nup_bul_high to length(NUP_BOUNDARY_LETTER_RANGES) - 1
        while nup_bul_low is less than or equal to nup_bul_high
            set nup_bul_mid to floor((nup_bul_low + nup_bul_high) / 2)
            set nup_bul_range to NUP_BOUNDARY_LETTER_RANGES[nup_bul_mid]
            if code_point is less than nup_bul_range[0] then
                set nup_bul_high to nup_bul_mid - 1
            else if code_point is greater than nup_bul_range[1] then
                set nup_bul_low to nup_bul_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to is_forbidden_ascii_byte(byte, component)
        if byte is less than 32 or byte is 32 or byte is 127 then
            give back yes
        end
        if byte is 34 or byte is 60 or byte is 62 or byte is 92 or byte is 94 or byte is 96 or byte is 123 or byte is 124 or byte is 125 then
            give back yes
        end
        if byte is 35 then
            give back yes
        end
        if byte is 91 or byte is 93 then
            if component is "path" or component is "query" or component is "fragment" then
                give back no
            end
            give back yes
        end
        if component is "userinfo" and byte is 64 then
            give back yes
        end
        give back no
    end

    to is_in_sorted_ranges(code_point, ranges)
        set nup_aisr_low to 0
        set nup_aisr_high to length(ranges) - 1
        while nup_aisr_low is less than or equal to nup_aisr_high
            set nup_aisr_mid to floor((nup_aisr_low + nup_aisr_high) / 2)
            set nup_aisr_range to ranges[nup_aisr_mid]
            if code_point is less than nup_aisr_range[0] then
                set nup_aisr_high to nup_aisr_mid - 1
            else if code_point is greater than nup_aisr_range[1] then
                set nup_aisr_low to nup_aisr_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to is_lookalike_delimiter_code_point(code_point)
        // Reject Unicode compatibility/skeleton lookalikes for URI delimiters
        // and punctuation so downstream normalization cannot turn them into
        // '/', ':', '@', '?', '#', '\', '.', or markup delimiters.
        if code_point is greater than or equal to 65072 and code_point is less than or equal to 65123 then
            give back yes
        end
        if code_point is greater than or equal to 65281 and code_point is less than or equal to 65295 then
            give back yes
        end
        if code_point is greater than or equal to 65306 and code_point is less than or equal to 65312 then
            give back yes
        end
        if code_point is greater than or equal to 65339 and code_point is less than or equal to 65344 then
            give back yes
        end
        if code_point is greater than or equal to 65371 and code_point is less than or equal to 65374 then
            give back yes
        end
        if code_point is 894 or code_point is 8228 or code_point is 8229 or code_point is 8230 or code_point is 8231 or code_point is 8260 or code_point is 8264 or code_point is 8725 or code_point is 10744 or code_point is 12290 or code_point is 42889 then
            give back yes
        end
        // Additional NFKC/confusable dot, ellipsis, slash, and colon
        // lookalikes (for example U+2025/U+2026/U+FE19 normalize toward
        // traversal dots; U+2571/U+2572/U+2236/U+A789 are slash/colon shapes).
        if code_point is 65049 or code_point is 9585 or code_point is 9586 or code_point is 8758 or code_point is 760 or code_point is 1417 or code_point is 1475 then
            give back yes
        end
        give back no
    end

    to is_forbidden_code_point(code_point)
        // Category-derived Cc/Cf/Zl/Zp control set first (includes
        // U+2066..U+2069 bidi isolates and all format controls).
        if is_in_sorted_ranges(code_point, NUP_FORBIDDEN_CATEGORY_RANGES) then
            give back yes
        end
        // Explicit bidi isolate coverage (U+2066 LRI .. U+2069 PDI) alongside
        // the full category-derived range table above.
        if code_point is greater than or equal to 8294 and code_point is less than or equal to 8297 then
            give back yes
        end
        if code_point is 32 then
            give back yes
        end
        if code_point is greater than or equal to 128 and code_point is less than or equal to 159 then
            give back yes
        end
        if code_point is 160 or code_point is 5760 or code_point is 8239 or code_point is 8287 or code_point is 12288 then
            give back yes
        end
        if code_point is greater than or equal to 8192 and code_point is less than or equal to 8202 then
            give back yes
        end
        if code_point is 173 or code_point is 1564 or code_point is 1757 or code_point is 1807 or code_point is 2274 or code_point is 6158 then
            give back yes
        end
        if code_point is greater than or equal to 1536 and code_point is less than or equal to 1541 then
            give back yes
        end
        if code_point is greater than or equal to 2192 and code_point is less than or equal to 2193 then
            give back yes
        end
        if code_point is greater than or equal to 8203 and code_point is less than or equal to 8207 then
            give back yes
        end
        if code_point is greater than or equal to 8232 and code_point is less than or equal to 8238 then
            give back yes
        end
        if code_point is greater than or equal to 8288 and code_point is less than or equal to 8303 then
            give back yes
        end
        if code_point is 65279 then
            give back yes
        end
        if code_point is greater than or equal to 65529 and code_point is less than or equal to 65531 then
            give back yes
        end
        if code_point is greater than or equal to 64976 and code_point is less than or equal to 65007 then
            give back yes
        end
        if code_point % 65536 is greater than or equal to 65534 then
            give back yes
        end
        if code_point is 69821 or code_point is 69837 then
            give back yes
        end
        if code_point is greater than or equal to 78896 and code_point is less than or equal to 78911 then
            give back yes
        end
        if code_point is greater than or equal to 113824 and code_point is less than or equal to 113827 then
            give back yes
        end
        if code_point is greater than or equal to 119155 and code_point is less than or equal to 119162 then
            give back yes
        end
        if code_point is 917505 then
            give back yes
        end
        if code_point is greater than or equal to 917536 and code_point is less than or equal to 917631 then
            give back yes
        end
        // Whole presentation/fullwidth/radical compatibility blocks are
        // refused instead of enumerating individual homoglyphs. This covers
        // U+FE68 SMALL REVERSE SOLIDUS and other gaps outside the older windows.
        if code_point is greater than or equal to 65024 and code_point is less than or equal to 65151 then
            give back yes
        end
        if code_point is greater than or equal to 65280 and code_point is less than or equal to 65519 then
            give back yes
        end
        if code_point is greater than or equal to 11904 and code_point is less than or equal to 12255 then
            give back yes
        end
        if code_point is greater than or equal to 12288 and code_point is less than or equal to 12351 then
            give back yes
        end
        if code_point is greater than or equal to 12800 and code_point is less than or equal to 13055 then
            give back yes
        end
        if is_lookalike_delimiter_code_point(code_point) then
            give back yes
        end
        give back no
    end

    to is_nfkc_compatibility_code_point(code_point)
        // Reject Unicode compatibility decompositions whose NFKC fold can
        // collapse toward ASCII letters, digits, or punctuation. Otherwise a
        // compatibility homoglyph such as U+1D41C (mathematical bold small c)
        // would pass boundary validation and normalize to ASCII later,
        // bypassing both delimiter checks and reserved device-name checks.
        if code_point is greater than or equal to 688 and code_point is less than or equal to 767 then
            give back yes
        end
        if code_point is 306 or code_point is 307 or code_point is 329 or code_point is 383 then
            give back yes
        end
        if code_point is greater than or equal to 452 and code_point is less than or equal to 460 then
            give back yes
        end
        if code_point is greater than or equal to 496 and code_point is less than or equal to 498 then
            give back yes
        end
        if code_point is greater than or equal to 8304 and code_point is less than or equal to 8351 then
            give back yes
        end
        if code_point is greater than or equal to 8448 and code_point is less than or equal to 8527 then
            give back yes
        end
        if code_point is greater than or equal to 12592 and code_point is less than or equal to 12687 then
            give back yes
        end
        if code_point is greater than or equal to 12800 and code_point is less than or equal to 13055 then
            give back yes
        end
        if code_point is greater than or equal to 63744 and code_point is less than or equal to 64255 then
            give back yes
        end
        if code_point is greater than or equal to 64256 and code_point is less than or equal to 64335 then
            give back yes
        end
        if code_point is greater than or equal to 65136 and code_point is less than or equal to 65279 then
            give back yes
        end
        if code_point is greater than or equal to 119808 and code_point is less than or equal to 120831 then
            give back yes
        end
        give back no
    end

    to utf8_code_point_at(data, index)
        set nup_utf8_b0 to data[index]
        if nup_utf8_b0 is less than 128 then
            give back [nup_utf8_b0, index + 1]
        end
        set nup_utf8_needed to 0
        set nup_utf8_code_point to 0
        if nup_utf8_b0 is greater than or equal to 194 and nup_utf8_b0 is less than or equal to 223 then
            set nup_utf8_needed to 2
            set nup_utf8_code_point to nup_utf8_b0 - 192
        else if nup_utf8_b0 is greater than or equal to 224 and nup_utf8_b0 is less than or equal to 239 then
            set nup_utf8_needed to 3
            set nup_utf8_code_point to nup_utf8_b0 - 224
        else if nup_utf8_b0 is greater than or equal to 240 and nup_utf8_b0 is less than or equal to 244 then
            set nup_utf8_needed to 4
            set nup_utf8_code_point to nup_utf8_b0 - 240
        else
            refuse("invalid UTF-8 lead byte")
        end
        set nup_utf8_index to index + 1
        set nup_utf8_seen to 1
        while nup_utf8_seen is less than nup_utf8_needed
            if nup_utf8_index is greater than or equal to length(data) then
                refuse("truncated UTF-8 sequence")
            end
            set nup_utf8_byte to data[nup_utf8_index]
            if nup_utf8_byte is less than 128 or nup_utf8_byte is greater than 191 then
                refuse("invalid UTF-8 continuation byte")
            end
            set nup_utf8_code_point to nup_utf8_code_point * 64 + nup_utf8_byte - 128
            set nup_utf8_index to nup_utf8_index + 1
            set nup_utf8_seen to nup_utf8_seen + 1
        end
        if nup_utf8_needed is 2 and nup_utf8_code_point is less than 128 then
            refuse("overlong UTF-8 sequence")
        end
        if nup_utf8_needed is 3 and nup_utf8_code_point is less than 2048 then
            refuse("overlong UTF-8 sequence")
        end
        if nup_utf8_needed is 4 and nup_utf8_code_point is less than 65536 then
            refuse("overlong UTF-8 sequence")
        end
        if nup_utf8_code_point is greater than or equal to 55296 and nup_utf8_code_point is less than or equal to 57343 then
            refuse("UTF-8 surrogate code point")
        end
        if nup_utf8_code_point is greater than 1114111 then
            refuse("UTF-8 code point above U+10FFFF")
        end
        give back [nup_utf8_code_point, nup_utf8_index]
    end

    // Fast path for large mixed text whose percent escapes are all valid and
    // decode to ASCII bytes (< 0x80). Single-pass segment traversal: validate
    // the whole text once, split on '%' once, then translate the literal byte
    // runs and leading hex pairs in order through one batch hex decode. Returns
    // nothing when the text contains a stray/invalid escape or a non-ASCII
    // escape so callers fall back to the byte-accurate slow path.
    to percent_decode_lax_ascii_text(value)
        if text.index_of(value, "%") is nothing then
            give back value
        end
        if not regex.is_match(value, "\\A([^%]|%[0-7][0-9A-Fa-f])*\\z") then
            give back nothing
        end
        // Host-native replacement of each valid ASCII escape spelling. Every
        // '%' is grammar-valid here, so replacement of one escape can never
        // overlap another. Decode '%25' last: it emits a literal '%' and could
        // otherwise manufacture a new escape for a later replacement pass.
        set nup_pdlat_out to value
        set nup_pdlat_byte to 0
        while nup_pdlat_byte is less than 128
            if nup_pdlat_byte is not 37 then
                set nup_pdlat_hi to floor(nup_pdlat_byte / 16)
                set nup_pdlat_lo to nup_pdlat_byte - nup_pdlat_hi * 16
                set nup_pdlat_hi_char to text.slice(NUP_HEX_UPPER_TEXT, nup_pdlat_hi, 1)
                set nup_pdlat_lo_upper to text.slice(NUP_HEX_UPPER_TEXT, nup_pdlat_lo, 1)
                set nup_pdlat_lo_lower to lowercase(nup_pdlat_lo_upper)
                set nup_pdlat_esc_upper to "%" + nup_pdlat_hi_char + nup_pdlat_lo_upper
                if text.index_of(nup_pdlat_out, nup_pdlat_esc_upper) is not nothing then
                    set nup_pdlat_out to text.replace(nup_pdlat_out, nup_pdlat_esc_upper, bytes.text([nup_pdlat_byte]))
                end
                if nup_pdlat_lo_lower is not nup_pdlat_lo_upper then
                    set nup_pdlat_esc_lower to "%" + nup_pdlat_hi_char + nup_pdlat_lo_lower
                    if text.index_of(nup_pdlat_out, nup_pdlat_esc_lower) is not nothing then
                        set nup_pdlat_out to text.replace(nup_pdlat_out, nup_pdlat_esc_lower, bytes.text([nup_pdlat_byte]))
                    end
                end
            end
            set nup_pdlat_byte to nup_pdlat_byte + 1
        end
        if text.index_of(nup_pdlat_out, "%25") is not nothing then
            set nup_pdlat_out to text.replace(nup_pdlat_out, "%25", "%")
        end
        give back nup_pdlat_out
    end

    to percent_decode_lax_bytes(data)
        set nup_pdlb_total to length(data)
        if nup_pdlb_total is greater than 256 then
            set nup_pdlb_text to ""
            set nup_pdlb_text_ok to no
            try
                set nup_pdlb_text to bytes.text(data)
                set nup_pdlb_text_ok to yes
            catch error of Runtime
                set nup_pdlb_text_ok to no
            end
            if nup_pdlb_text_ok is yes then
                if text.index_of(nup_pdlb_text, "%") is nothing then
                    give back data
                end
                if regex.is_match(nup_pdlb_text, "\\A(%[0-9A-Fa-f][0-9A-Fa-f])+\\z") then
                    give back hex.decode(text.replace(nup_pdlb_text, "%", ""))
                end
                set nup_pdlb_fast_text to percent_decode_lax_ascii_text(nup_pdlb_text)
                if nup_pdlb_fast_text is not nothing then
                    give back bytes.from_text(nup_pdlb_fast_text)
                end
            end
        end
        set nup_pdlb_output to []
        set nup_pdlb_index to 0
        while nup_pdlb_index is less than nup_pdlb_total
            set nup_pdlb_chunk_end to nup_pdlb_index + 65536
            if nup_pdlb_chunk_end is greater than nup_pdlb_total then
                set nup_pdlb_chunk_end to nup_pdlb_total
            end
            while nup_pdlb_index is less than nup_pdlb_chunk_end
                set nup_pdlb_byte to data[nup_pdlb_index]
                if nup_pdlb_byte is 37 and nup_pdlb_index + 2 is less than nup_pdlb_total then
                    set nup_pdlb_high to hex_byte_value(data[nup_pdlb_index + 1])
                    set nup_pdlb_low to hex_byte_value(data[nup_pdlb_index + 2])
                    if nup_pdlb_high is not nothing and nup_pdlb_low is not nothing then
                        append("nup_pdlb_output", nup_pdlb_high * 16 + nup_pdlb_low)
                        set nup_pdlb_index to nup_pdlb_index + 3
                    else
                        append("nup_pdlb_output", nup_pdlb_byte)
                        set nup_pdlb_index to nup_pdlb_index + 1
                    end
                else
                    append("nup_pdlb_output", nup_pdlb_byte)
                    set nup_pdlb_index to nup_pdlb_index + 1
                end
            end
        end
        give back nup_pdlb_output
    end

    to byte_lists_equal(left, right)
        if length(left) is not length(right) then
            give back no
        end
        if length(left) is greater than 256 then
            if hex.encode(left) is hex.encode(right) then
                give back yes
            end
            give back no
        end
        set nup_ble_index to 0
        while nup_ble_index is less than length(left)
            if left[nup_ble_index] is not right[nup_ble_index] then
                give back no
            end
            set nup_ble_index to nup_ble_index + 1
        end
        give back yes
    end

    to scan_encoded_delimiters_layer(data, component, uri_mode)
        // Percent-encoded '#'/'?' (or '%23' in strict fragments) are rejected
        // on every decode layer in the same traversal that validates decoded
        // bytes so nesting depth is accounted for exactly once.
        set nup_sedl_total to length(data)
        if nup_sedl_total is greater than 256 then
            set nup_sedl_text to ""
            set nup_sedl_text_ok to no
            try
                set nup_sedl_text to bytes.text(data)
                set nup_sedl_text_ok to yes
            catch error of Runtime
                set nup_sedl_text_ok to no
            end
            if nup_sedl_text_ok is yes then
                if uri_mode is yes then
                    if regex.is_match(nup_sedl_text, "%(23|3[fF])") then
                        refuse("unsafe decoded delimiter in " + component)
                    end
                    give back data
                else
                    if regex.is_match(nup_sedl_text, "%23") then
                        refuse("unsafe decoded delimiter in fragment")
                    end
                    give back data
                end
            end
        end
        set nup_sedl_index to 0
        while nup_sedl_index + 2 is less than nup_sedl_total
            set nup_sedl_chunk_end to nup_sedl_index + 65536
            if nup_sedl_chunk_end is greater than nup_sedl_total then
                set nup_sedl_chunk_end to nup_sedl_total
            end
            while nup_sedl_index + 2 is less than nup_sedl_total and nup_sedl_index is less than nup_sedl_chunk_end
                if data[nup_sedl_index] is 37 then
                    set nup_sedl_first to data[nup_sedl_index + 1]
                    set nup_sedl_second to data[nup_sedl_index + 2]
                    if uri_mode is yes then
                        if (nup_sedl_first is 50 and nup_sedl_second is 51) or (nup_sedl_first is 51 and (nup_sedl_second is 70 or nup_sedl_second is 102)) then
                            refuse("unsafe decoded delimiter in " + component)
                        end
                    else
                        if nup_sedl_first is 50 and nup_sedl_second is 51 then
                            refuse("unsafe decoded delimiter in fragment")
                        end
                    end
                end
                set nup_sedl_index to nup_sedl_index + 1
            end
        end
        give back data
    end

    to decode_validate_pipeline(value, component, mode, reject_invalid_utf8, max_passes, raw_validate, uri_delims, strict_frag_delims, path_check, has_authority, credential_check, allow_colon)
        // Single fail-closed traversal for raw-syntax validation, decoded-byte
        // validation, encoded delimiter hiding, path ambiguity checks, and
        // credential delimiter checks. Callers pass the remaining decode
        // budget so parse -> query pair -> format stages share one depth
        // accounting model instead of restarting NUP_MAX_PERCENT_DECODE_PASSES
        // at every layer.
        if not is_text(value) then
            refuse(component + " must be text")
        end
        if max_passes is nothing then
            set nup_dvp_limit to NUP_MAX_PERCENT_DECODE_PASSES
        else
            set nup_dvp_limit to max_passes
        end
        if raw_validate is yes then
            validate_percent_encoding(value, component)
        end
        set nup_dvp_raw_path_scheme to no
        if path_check is yes then
            if path_starts_with_scheme(value) then
                set nup_dvp_raw_path_scheme to yes
            else if text.index_of(value, ":") is not nothing then
                if path_starts_with_scheme(rfc_remove_dot_segments(value)) or path_starts_with_scheme(remove_dot_segments(value)) then
                    set nup_dvp_raw_path_scheme to yes
                end
            end
        end
        set nup_dvp_layer to bytes.from_text(value)
        set nup_dvp_encoded_traversal to no
        set nup_dvp_passes to 0
        set nup_dvp_layer_has_percent to text.index_of(value, "%") is not nothing
        while yes
            if credential_check is yes then
                set nup_dvp_cred_done to no
                set nup_dvp_cred_total to length(nup_dvp_layer)
                if nup_dvp_cred_total is greater than 256 then
                    set nup_dvp_cred_text to ""
                    set nup_dvp_cred_text_ok to no
                    try
                        set nup_dvp_cred_text to bytes.text(nup_dvp_layer)
                        set nup_dvp_cred_text_ok to yes
                    catch error of Runtime
                        set nup_dvp_cred_text_ok to no
                    end
                    if nup_dvp_cred_text_ok is yes then
                        if allow_colon is no then
                            if regex.is_match(nup_dvp_cred_text, "[/?#@:]") then
                                refuse("unsafe character in serialized " + component)
                            end
                        else
                            if regex.is_match(nup_dvp_cred_text, "[/?#@]") then
                                refuse("unsafe character in serialized " + component)
                            end
                        end
                        set nup_dvp_cred_done to yes
                    end
                end
                if nup_dvp_cred_done is no then
                    set nup_dvp_cred_index to 0
                    while nup_dvp_cred_index is less than nup_dvp_cred_total
                        set nup_dvp_cred_chunk_end to nup_dvp_cred_index + 65536
                        if nup_dvp_cred_chunk_end is greater than nup_dvp_cred_total then
                            set nup_dvp_cred_chunk_end to nup_dvp_cred_total
                        end
                        while nup_dvp_cred_index is less than nup_dvp_cred_chunk_end
                            set nup_dvp_cred_byte to nup_dvp_layer[nup_dvp_cred_index]
                            if nup_dvp_cred_byte is 47 or nup_dvp_cred_byte is 63 or nup_dvp_cred_byte is 35 or nup_dvp_cred_byte is 64 then
                                refuse("unsafe character in serialized " + component)
                            end
                            if allow_colon is no and nup_dvp_cred_byte is 58 then
                                refuse("unsafe character in serialized " + component)
                            end
                            set nup_dvp_cred_index to nup_dvp_cred_index + 1
                        end
                    end
                end
            end
            if nup_dvp_layer_has_percent then
                if uri_delims is yes then
                    scan_encoded_delimiters_layer(nup_dvp_layer, component, yes)
                end
                if strict_frag_delims is yes then
                    scan_encoded_delimiters_layer(nup_dvp_layer, component, no)
                end
            end
            validate_decoded_bytes_layer(nup_dvp_layer, component, mode, nup_dvp_encoded_traversal, reject_invalid_utf8)
            if path_check is yes and nup_dvp_passes is greater than 0 then
                set nup_dvp_layer_text to ""
                set nup_dvp_layer_valid to no
                try
                    set nup_dvp_layer_text to bytes.text(nup_dvp_layer)
                    set nup_dvp_layer_valid to yes
                catch error of Runtime
                    set nup_dvp_layer_valid to no
                end
                if nup_dvp_layer_valid is no then
                    refuse("invalid UTF-8 in decoded path")
                end
                set nup_dvp_ambiguous to no
                set nup_dvp_norm to rfc_remove_dot_segments(nup_dvp_layer_text)
                if starts_with(nup_dvp_layer_text, "//") or starts_with(nup_dvp_norm, "//") or starts_with(remove_dot_segments(nup_dvp_layer_text), "//") then
                    set nup_dvp_ambiguous to yes
                end
                if nup_dvp_ambiguous is yes then
                    if has_authority is no and not starts_with(value, "//") then
                        refuse("decoded path begins with an authority introducer")
                    end
                end
                if text.index_of(nup_dvp_layer_text, ":") is not nothing then
                    set nup_dvp_decoded_scheme to no
                    if path_starts_with_scheme(nup_dvp_layer_text) or path_starts_with_scheme(nup_dvp_norm) or path_starts_with_scheme(remove_dot_segments(nup_dvp_layer_text)) then
                        set nup_dvp_decoded_scheme to yes
                    end
                    if nup_dvp_decoded_scheme is yes and nup_dvp_raw_path_scheme is no then
                        refuse("decoded path begins with a scheme")
                    end
                end
            end
            if nup_dvp_layer_has_percent is no then
                give back value
            end
            set nup_dvp_next_encoded to bytes_has_encoded_dot_or_slash(nup_dvp_layer)
            set nup_dvp_decoded to percent_decode_lax_bytes(nup_dvp_layer)
            if byte_lists_equal(nup_dvp_decoded, nup_dvp_layer) then
                give back value
            end
            if nup_dvp_passes is greater than or equal to nup_dvp_limit then
                refuse("percent-encoding nesting too deep in " + component)
            end
            set nup_dvp_layer to nup_dvp_decoded
            set nup_dvp_encoded_traversal to nup_dvp_next_encoded
            set nup_dvp_passes to nup_dvp_passes + 1
            set nup_dvp_next_has_percent to yes
            try
                set nup_dvp_next_text to bytes.text(nup_dvp_layer)
                if text.index_of(nup_dvp_next_text, "%") is nothing then
                    set nup_dvp_next_has_percent to no
                end
            catch error of Runtime
                set nup_dvp_next_has_percent to yes
            end
            set nup_dvp_layer_has_percent to nup_dvp_next_has_percent
        end
    end

    to validate_percent_encoding(value, component)
        if not is_text(value) then
            give back value
        end
        if byte_length(value) is greater than 256 then
            // Large-input fast path: host regex confirms percent grammar and
            // then rejects any forbidden raw character or Unicode code point
            // in one scan. Strip only the '%' markers after grammar validation
            // (hex digits are always allowed) so escaped bytes stay unchecked
            // by the raw character filter, matching the byte loop below.
            set nup_vpe_fast_text to value
            if text.index_of(value, "%") is not nothing then
                if not regex.is_match(value, "\\A(%[0-9A-Fa-f][0-9A-Fa-f]|[^%])*\\z") then
                    refuse("invalid percent-encoding in " + component)
                end
                set nup_vpe_fast_text to text.replace(value, "%", "")
            end
            if regex.is_match(nup_vpe_fast_text, forbidden_raw_ascii_pattern(component)) then
                refuse("invalid character in " + component)
            end
            if regex.is_match(nup_vpe_fast_text, forbidden_raw_unicode_pattern()) then
                refuse("invalid character in " + component)
            end
            give back value
        end
        set nup_vpe_data to bytes.from_text(value)
        set nup_vpe_index to 0
        set nup_vpe_total to length(nup_vpe_data)
        while nup_vpe_index is less than nup_vpe_total
            set nup_vpe_chunk_end to nup_vpe_index + 65536
            if nup_vpe_chunk_end is greater than nup_vpe_total then
                set nup_vpe_chunk_end to nup_vpe_total
            end
            while nup_vpe_index is less than nup_vpe_chunk_end
                set nup_vpe_byte to nup_vpe_data[nup_vpe_index]
                if nup_vpe_byte is 37 then
                    if nup_vpe_index + 2 is greater than or equal to nup_vpe_total then
                        refuse("invalid percent-encoding in " + component)
                    end
                    if not (is_hex_byte(nup_vpe_data[nup_vpe_index + 1]) and is_hex_byte(nup_vpe_data[nup_vpe_index + 2])) then
                        refuse("invalid percent-encoding in " + component)
                    end
                    set nup_vpe_index to nup_vpe_index + 3
                else if nup_vpe_byte is less than 128 then
                    if is_forbidden_ascii_byte(nup_vpe_byte, component) then
                        refuse("invalid character in " + component)
                    end
                    set nup_vpe_index to nup_vpe_index + 1
                else
                    set nup_vpe_decoded to utf8_code_point_at(nup_vpe_data, nup_vpe_index)
                    if is_forbidden_code_point(nup_vpe_decoded[0]) then
                        refuse("invalid character in " + component)
                    end
                    set nup_vpe_index to nup_vpe_decoded[1]
                end
            end
        end
        give back value
    end

    to percent_normalize(value, component)
        if not is_text(value) then
            give back value
        end
        validate_percent_encoding(value, component)
        if text.index_of(value, "%") is nothing then
            give back value
        end
        set nup_pn_parts to text.split(value, "%")
        set nup_pn_total to length(nup_pn_parts)
        if nup_pn_total is 0 then
            give back value
        end
        set nup_pn_output to [nup_pn_parts[0]]
        set nup_pn_index to 1
        while nup_pn_index is less than nup_pn_total
            set nup_pn_part to nup_pn_parts[nup_pn_index]
            set nup_pn_rest_len to length(nup_pn_part) - 2
            set nup_pn_piece to "%" + nup_pn_part
            if nup_pn_rest_len is greater than or equal to 0 then
                set nup_pn_pair to bytes.from_text(text.slice(nup_pn_part, 0, 2))
                set nup_pn_high to hex_byte_value(nup_pn_pair[0])
                set nup_pn_low to hex_byte_value(nup_pn_pair[1])
                if nup_pn_high is not nothing and nup_pn_low is not nothing then
                    set nup_pn_decoded to nup_pn_high * 16 + nup_pn_low
                    if is_unreserved_byte(nup_pn_decoded) and not (component is "path" and nup_pn_decoded is 46) then
                        set nup_pn_piece to bytes.text([nup_pn_decoded])
                    else
                        set nup_pn_piece to "%" + text.slice(NUP_HEX_UPPER_TEXT, nup_pn_high, 1) + text.slice(NUP_HEX_UPPER_TEXT, nup_pn_low, 1)
                    end
                    if nup_pn_rest_len is greater than 0 then
                        set nup_pn_piece to nup_pn_piece + text.slice(nup_pn_part, 2, nup_pn_rest_len)
                    end
                end
            end
            append("nup_pn_output", nup_pn_piece)
            set nup_pn_index to nup_pn_index + 1
        end
        give back text.join(nup_pn_output, "")
    end

    // Percent-encoded reg-name bytes must stay inside the host grammar once
    // decoded. Use the same allowlist as a raw reg-name byte so escaped
    // controls, delimiters, unwise punctuation, and '%' can never smuggle a
    // byte that a raw host would reject.
    to is_host_percent_byte(byte)
        give back is_reg_name_byte(byte)
    end

    to hex_group_text(value)
        if value is 0 then
            give back "0"
        end
        set nup_hgt_digits to "0123456789abcdef"
        set nup_hgt_output to []
        set nup_hgt_rem to value
        while nup_hgt_rem is greater than 0
            set nup_hgt_nibble to nup_hgt_rem % 16
            append("nup_hgt_output", nup_hgt_nibble)
            set nup_hgt_rem to math.floor(nup_hgt_rem / 16)
        end
        set nup_hgt_text to []
        set nup_hgt_index to length(nup_hgt_output) - 1
        while nup_hgt_index is greater than or equal to 0
            set nup_hgt_character to text.slice(nup_hgt_digits, nup_hgt_output[nup_hgt_index], 1)
            append("nup_hgt_text", nup_hgt_character)
            set nup_hgt_index to nup_hgt_index - 1
        end
        give back join(nup_hgt_text, "")
    end

    to parse_ipv6_hextet_groups(value)
        set nup_pihg_groups to []
        if value is "" then
            give back nup_pihg_groups
        end
        for each nup_pihg_part in text.split(value, ":")
            if not is_hextet(nup_pihg_part) then
                refuse("invalid IPv6 literal")
            end
            set nup_pihg_data to bytes.from_text(nup_pihg_part)
            set nup_pihg_value to 0
            for each nup_pihg_byte in nup_pihg_data
                set nup_pihg_digit to hex_byte_value(nup_pihg_byte)
                if nup_pihg_digit is nothing then
                    refuse("invalid IPv6 literal")
                end
                set nup_pihg_value to nup_pihg_value * 16 + nup_pihg_digit
            end
            if nup_pihg_value is greater than 65535 then
                refuse("invalid IPv6 literal")
            end
            append("nup_pihg_groups", nup_pihg_value)
        end
        give back nup_pihg_groups
    end

    to canonicalize_ipv6_literal(interior)
        set nup_ci6_body to interior
        if text.index_of(nup_ci6_body, ".") is not nothing then
            set nup_ci6_last_colon to text.last_index_of(nup_ci6_body, ":")
            if nup_ci6_last_colon is nothing then
                refuse("invalid IPv6 literal")
            end
            set nup_ci6_tail to text.slice(nup_ci6_body, nup_ci6_last_colon + 1, length(nup_ci6_body) - nup_ci6_last_colon - 1)
            if not is_ipv4_tail(nup_ci6_tail) then
                refuse("invalid IPv6 literal")
            end
            set nup_ci6_octets to text.split(nup_ci6_tail, ".")
            if length(nup_ci6_octets) is not 4 then
                refuse("invalid IPv6 literal")
            end
            set nup_ci6_o0 to to_number(nup_ci6_octets[0])
            set nup_ci6_o1 to to_number(nup_ci6_octets[1])
            set nup_ci6_o2 to to_number(nup_ci6_octets[2])
            set nup_ci6_o3 to to_number(nup_ci6_octets[3])
            set nup_ci6_h1 to nup_ci6_o0 * 256 + nup_ci6_o1
            set nup_ci6_h2 to nup_ci6_o2 * 256 + nup_ci6_o3
            set nup_ci6_prefix to text.slice(nup_ci6_body, 0, nup_ci6_last_colon)
            set nup_ci6_body to nup_ci6_prefix + ":" + hex_group_text(nup_ci6_h1) + ":" + hex_group_text(nup_ci6_h2)
        end
        set nup_ci6_double_at to text.index_of(nup_ci6_body, "::")
        set nup_ci6_groups to []
        if nup_ci6_double_at is nothing then
            set nup_ci6_groups to parse_ipv6_hextet_groups(nup_ci6_body)
        else
            set nup_ci6_left_text to text.slice(nup_ci6_body, 0, nup_ci6_double_at)
            set nup_ci6_right_text to text.slice(nup_ci6_body, nup_ci6_double_at + 2, length(nup_ci6_body) - nup_ci6_double_at - 2)
            set nup_ci6_left to parse_ipv6_hextet_groups(nup_ci6_left_text)
            set nup_ci6_right to parse_ipv6_hextet_groups(nup_ci6_right_text)
            for each nup_ci6_group in nup_ci6_left
                append("nup_ci6_groups", nup_ci6_group)
            end
            set nup_ci6_zero_count to 8 - length(nup_ci6_left) - length(nup_ci6_right)
            set nup_ci6_zero_index to 0
            while nup_ci6_zero_index is less than nup_ci6_zero_count
                append("nup_ci6_groups", 0)
                set nup_ci6_zero_index to nup_ci6_zero_index + 1
            end
            for each nup_ci6_group in nup_ci6_right
                append("nup_ci6_groups", nup_ci6_group)
            end
        end
        if length(nup_ci6_groups) is not 8 then
            refuse("invalid IPv6 literal")
        end
        // Canonical form: lowercase, strip hextet leading zeros, longest zero
        // run compressed with "::" (first on tie). Mixed dotted-quad notation
        // is determined purely from the parsed 128-bit value (IPv4-mapped
        // ::ffff:a.b.c.d), never from the input spelling, so equivalent dotted
        // and hexadecimal embedded forms converge to the same canonical host.
        set nup_ci6_mapped to yes
        set nup_ci6_upper_index to 0
        while nup_ci6_upper_index is less than 5
            if nup_ci6_groups[nup_ci6_upper_index] is not 0 then
                set nup_ci6_mapped to no
            end
            set nup_ci6_upper_index to nup_ci6_upper_index + 1
        end
        if nup_ci6_groups[5] is not 65535 then
            set nup_ci6_mapped to no
        end
        set nup_ci6_use_mixed to no
        if nup_ci6_mapped is yes then
            set nup_ci6_use_mixed to yes
        end
        set nup_ci6_display to []
        set nup_ci6_hex_count to 8
        if nup_ci6_use_mixed is yes then
            set nup_ci6_hex_count to 6
        end
        set nup_ci6_display_index to 0
        while nup_ci6_display_index is less than nup_ci6_hex_count
            append("nup_ci6_display", hex_group_text(nup_ci6_groups[nup_ci6_display_index]))
            set nup_ci6_display_index to nup_ci6_display_index + 1
        end
        if nup_ci6_use_mixed is yes then
            set nup_ci6_high_octet to math.floor(nup_ci6_groups[6] / 256)
            set nup_ci6_low_octet to nup_ci6_groups[6] % 256
            set nup_ci6_high2_octet to math.floor(nup_ci6_groups[7] / 256)
            set nup_ci6_low2_octet to nup_ci6_groups[7] % 256
            append("nup_ci6_display", to_text(nup_ci6_high_octet) + "." + to_text(nup_ci6_low_octet) + "." + to_text(nup_ci6_high2_octet) + "." + to_text(nup_ci6_low2_octet))
        end
        set nup_ci6_best_start to -1
        set nup_ci6_best_len to 0
        set nup_ci6_scan to 0
        while nup_ci6_scan is less than nup_ci6_hex_count
            if nup_ci6_groups[nup_ci6_scan] is 0 then
                set nup_ci6_run_start to nup_ci6_scan
                set nup_ci6_run_len to 0
                while nup_ci6_scan is less than nup_ci6_hex_count
                    if nup_ci6_groups[nup_ci6_scan] is not 0 then
                        break
                    end
                    set nup_ci6_run_len to nup_ci6_run_len + 1
                    set nup_ci6_scan to nup_ci6_scan + 1
                end
                if nup_ci6_run_len is greater than nup_ci6_best_len then
                    set nup_ci6_best_len to nup_ci6_run_len
                    set nup_ci6_best_start to nup_ci6_run_start
                end
            else
                set nup_ci6_scan to nup_ci6_scan + 1
            end
        end
        if nup_ci6_best_len is less than 2 then
            // RFC 5952 forbids compressing a single zero group regardless of
            // whether the input spelling used "::", so canonicalization is
            // independent of the input spelling.
            set nup_ci6_best_start to -1
            set nup_ci6_best_len to 0
        end
        set nup_ci6_total_display to length(nup_ci6_display)
        if nup_ci6_best_start is less than 0 then
            give back join(nup_ci6_display, ":")
        end
        set nup_ci6_prefix_parts to []
        set nup_ci6_prefix_index to 0
        while nup_ci6_prefix_index is less than nup_ci6_best_start
            append("nup_ci6_prefix_parts", nup_ci6_display[nup_ci6_prefix_index])
            set nup_ci6_prefix_index to nup_ci6_prefix_index + 1
        end
        set nup_ci6_suffix_parts to []
        set nup_ci6_suffix_index to nup_ci6_best_start + nup_ci6_best_len
        while nup_ci6_suffix_index is less than nup_ci6_total_display
            append("nup_ci6_suffix_parts", nup_ci6_display[nup_ci6_suffix_index])
            set nup_ci6_suffix_index to nup_ci6_suffix_index + 1
        end
        set nup_ci6_prefix_text to join(nup_ci6_prefix_parts, ":")
        set nup_ci6_suffix_text to join(nup_ci6_suffix_parts, ":")
        if nup_ci6_prefix_text is "" and nup_ci6_suffix_text is "" then
            give back "::"
        end
        if nup_ci6_prefix_text is "" then
            give back "::" + nup_ci6_suffix_text
        end
        if nup_ci6_suffix_text is "" then
            give back nup_ci6_prefix_text + "::"
        end
        give back nup_ci6_prefix_text + "::" + nup_ci6_suffix_text
    end

    to normalize_host(value)
        if not is_text(value) then
            give back value
        end
        if byte_length(value) is greater than NUP_MAX_HOST_LENGTH then
            refuse("a host exceeds maximum length of " + to_text(NUP_MAX_HOST_LENGTH))
        end
        if starts_with(value, "[") then
            if length(value) is less than 2 then
                refuse("an IPv6 host needs a closing ']'")
            end
            set nup_nh_close to text.index_of(value, "]")
            if nup_nh_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            if nup_nh_close + 1 is not length(value) then
                refuse("unexpected text after an IPv6 host")
            end
            if nup_nh_close is 1 then
                refuse("an IPv6 host literal cannot be empty")
            end
            set nup_nh_interior to text.slice(value, 1, nup_nh_close - 1)
            if text.index_of(nup_nh_interior, "[") is not nothing then
                refuse("invalid character in an IPv6 host")
            end
            set nup_nh_interior_data to bytes.from_text(nup_nh_interior)
            set nup_nh_interior_index to 0
            while nup_nh_interior_index is less than length(nup_nh_interior_data)
                set nup_nh_interior_byte to nup_nh_interior_data[nup_nh_interior_index]
                if nup_nh_interior_byte is 37 or nup_nh_interior_byte is 91 or nup_nh_interior_byte is 93 or nup_nh_interior_byte is less than 32 or nup_nh_interior_byte is 32 or nup_nh_interior_byte is 127 then
                    refuse("invalid character in an IPv6 host")
                end
                set nup_nh_interior_index to nup_nh_interior_index + 1
            end
            if lowercase(text.slice(nup_nh_interior, 0, 1)) is "v" then
                give back lowercase(value)
            end
            give back "[" + canonicalize_ipv6_literal(nup_nh_interior) + "]"
        end
        set nup_nh_data to bytes.from_text(value)
        set nup_nh_output to []
        set nup_nh_index to 0
        set nup_nh_total to length(nup_nh_data)
        while nup_nh_index is less than nup_nh_total
            set nup_nh_byte to nup_nh_data[nup_nh_index]
            if nup_nh_byte is 37 and nup_nh_index + 2 is less than nup_nh_total then
                set nup_nh_high to hex_byte_value(nup_nh_data[nup_nh_index + 1])
                set nup_nh_low to hex_byte_value(nup_nh_data[nup_nh_index + 2])
                if nup_nh_high is not nothing and nup_nh_low is not nothing then
                    set nup_nh_decoded to nup_nh_high * 16 + nup_nh_low
                    if is_unreserved_byte(nup_nh_decoded) then
                        append("nup_nh_output", lowercase_byte(nup_nh_decoded))
                    else
                        // Canonical percent form for reg-name sub-delims:
                        // uppercase hex digits, matching raw-byte encoding
                        // below so raw '!' and '%21' normalize identically.
                        append("nup_nh_output", 37)
                        append("nup_nh_output", hex_digit_byte(math.floor(nup_nh_decoded / 16)))
                        append("nup_nh_output", hex_digit_byte(nup_nh_decoded % 16))
                    end
                    set nup_nh_index to nup_nh_index + 3
                else
                    append("nup_nh_output", lowercase_byte(nup_nh_byte))
                    set nup_nh_index to nup_nh_index + 1
                end
            else if is_unreserved_byte(nup_nh_byte) then
                append("nup_nh_output", lowercase_byte(nup_nh_byte))
                set nup_nh_index to nup_nh_index + 1
            else
                // Encode raw reg-name sub-delims to one canonical spelling.
                append("nup_nh_output", 37)
                append("nup_nh_output", hex_digit_byte(math.floor(nup_nh_byte / 16)))
                append("nup_nh_output", hex_digit_byte(nup_nh_byte % 16))
                set nup_nh_index to nup_nh_index + 1
            end
        end
        give back bytes.text(nup_nh_output)
    end

    to is_reg_name_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        if byte is 33 or byte is 36 or byte is 38 or byte is 39 or byte is 40 or byte is 41 or byte is 42 or byte is 43 or byte is 44 or byte is 59 or byte is 61 then
            give back yes
        end
        give back no
    end

    to is_hextet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 4 then
            give back no
        end
        set nup_hex_index to 0
        while nup_hex_index is less than length(value)
            if not is_hex_digit(text.slice(value, nup_hex_index, 1)) then
                give back no
            end
            set nup_hex_index to nup_hex_index + 1
        end
        give back yes
    end

    to is_ipv4_octet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 3 then
            give back no
        end
        if length(value) is greater than 1 and starts_with(value, "0") then
            give back no
        end
        if not is_all_digits(value) then
            give back no
        end
        if to_number(value) is greater than 255 then
            give back no
        end
        give back yes
    end

    to is_ipv4_tail(value)
        if length(value) is greater than 15 then
            give back no
        end
        set nup_ipv4_parts to text.split(value, ".")
        if length(nup_ipv4_parts) is not 4 then
            give back no
        end
        for each nup_ipv4_part in nup_ipv4_parts
            if not is_ipv4_octet(nup_ipv4_part) then
                give back no
            end
        end
        give back yes
    end

    to is_prefixed_hex_digits(value)
        if length(value) is less than 3 then
            give back no
        end
        set nup_phd_prefix to text.slice(value, 0, 2)
        if nup_phd_prefix is not "0x" and nup_phd_prefix is not "0X" then
            give back no
        end
        set nup_phd_index to 2
        while nup_phd_index is less than length(value)
            if not is_hex_digit(text.slice(value, nup_phd_index, 1)) then
                give back no
            end
            set nup_phd_index to nup_phd_index + 1
        end
        give back yes
    end

    to is_ipv4_number_label(value)
        if is_all_digits(value) then
            give back yes
        end
        if is_prefixed_hex_digits(value) then
            give back yes
        end
        give back no
    end

    // Explicit reg-name host policy. Browsers and system resolvers disagree
    // about shorthand/legacy IPv4 (127.1, 2130706433, 0177.0.0.1, 0x7f.0.0.1)
    // and trailing-dot names, so accepting them as opaque reg-names creates a
    // host-confusion boundary. Only canonical dotted-quad IPv4 is allowed for
    // numeric hosts; every other numeric-looking host is rejected. DNS names
    // must not contain empty labels or a trailing root dot.
    to validate_reg_name_host_policy(host)
        if host is "" then
            give back host
        end
        if byte_length(host) is greater than NUP_MAX_HOST_LENGTH then
            refuse("a host exceeds maximum length of " + to_text(NUP_MAX_HOST_LENGTH))
        end
        if text.slice(host, length(host) - 1, 1) is "." then
            refuse("a host cannot end with a trailing dot")
        end
        set nup_rhp_parts to split_bounded(host, ".", NUP_MAX_HOST_LABELS - 1, "a host has too many labels (maximum " + to_text(NUP_MAX_HOST_LABELS) + ")")
        for each nup_rhp_part in nup_rhp_parts
            if nup_rhp_part is "" then
                refuse("a host cannot contain an empty label")
            end
            if byte_length(nup_rhp_part) is greater than NUP_MAX_HOST_LABEL_LENGTH then
                refuse("a host label exceeds maximum length of " + to_text(NUP_MAX_HOST_LABEL_LENGTH))
            end
        end
        set nup_rhp_last to nup_rhp_parts[length(nup_rhp_parts) - 1]
        if is_ipv4_number_label(nup_rhp_last) then
            if length(nup_rhp_parts) is not 4 then
                refuse("noncanonical numeric host")
            end
            for each nup_rhp_part in nup_rhp_parts
                if not is_ipv4_octet(nup_rhp_part) then
                    refuse("noncanonical IPv4 host")
                end
            end
        end
        give back host
    end

    to is_ipv6_groups(value)
        if length(value) is greater than NUP_MAX_IPV6_LENGTH then
            give back no
        end
        set nup_groups_colons to 0
        for each nup_groups_scan_byte in bytes.from_text(value)
            if nup_groups_scan_byte is 58 then
                set nup_groups_colons to nup_groups_colons + 1
                if nup_groups_colons is greater than 8 then
                    give back no
                end
            end
        end
        set nup_groups_double_at to text.index_of(value, "::")
        if nup_groups_double_at is nothing then
            set nup_groups_parts to text.split(value, ":")
            if length(nup_groups_parts) is not 8 then
                give back no
            end
            for each nup_groups_part in nup_groups_parts
                if not is_hextet(nup_groups_part) then
                    give back no
                end
            end
            give back yes
        end

        set nup_groups_after to text.slice(value, nup_groups_double_at + 2, length(value) - nup_groups_double_at - 2)
        if text.index_of(nup_groups_after, "::") is not nothing then
            give back no
        end
        set nup_groups_left to text.slice(value, 0, nup_groups_double_at)
        set nup_groups_explicit to 0
        if nup_groups_left is not "" then
            for each nup_groups_left_part in text.split(nup_groups_left, ":")
                if not is_hextet(nup_groups_left_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_after is not "" then
            for each nup_groups_right_part in text.split(nup_groups_after, ":")
                if not is_hextet(nup_groups_right_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_explicit is greater than or equal to 8 then
            give back no
        end
        give back yes
    end

    to is_ipv6_literal(value)
        if value is "" then
            give back no
        end
        if byte_length(value) is greater than NUP_MAX_HOST_LENGTH then
            give back no
        end
        if text.index_of(value, "/") is not nothing then
            give back no
        end
        // URL-standard hosts refuse IPv6 zone identifiers and any percent
        // escape inside a bracketed literal. Checking here as well as inside
        // validate_host keeps the helper safe if it is called directly.
        if text.index_of(value, "%") is not nothing then
            give back no
        end
        set nup_ipv6_body to value
        if nup_ipv6_body is "" then
            give back no
        end
        if text.index_of(nup_ipv6_body, ".") is not nothing then
            set nup_ipv6_last_colon to text.last_index_of(nup_ipv6_body, ":")
            if nup_ipv6_last_colon is nothing then
                give back no
            end
            set nup_ipv6_tail to text.slice(nup_ipv6_body, nup_ipv6_last_colon + 1, length(nup_ipv6_body) - nup_ipv6_last_colon - 1)
            if not is_ipv4_tail(nup_ipv6_tail) then
                give back no
            end
            set nup_ipv6_body to text.slice(nup_ipv6_body, 0, nup_ipv6_last_colon + 1) + "0:0"
        end
        give back is_ipv6_groups(nup_ipv6_body)
    end

    to is_ipvfuture_literal(value)
        if byte_length(value) is greater than NUP_MAX_HOST_LENGTH then
            give back no
        end
        if length(value) is less than 4 then
            give back no
        end
        if lowercase(text.slice(value, 0, 1)) is not "v" then
            give back no
        end
        set nup_future_dot_at to text.index_of(value, ".")
        if nup_future_dot_at is nothing then
            give back no
        end
        if nup_future_dot_at is less than 2 then
            give back no
        end
        set nup_future_index to 1
        while nup_future_index is less than nup_future_dot_at
            if not is_hex_digit(text.slice(value, nup_future_index, 1)) then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        if nup_future_dot_at is length(value) - 1 then
            give back no
        end
        set nup_future_index to nup_future_dot_at + 1
        while nup_future_index is less than length(value)
            set nup_future_character to text.slice(value, nup_future_index, 1)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=:", nup_future_character) is nothing then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        give back yes
    end

    to validate_host(host)
        if host is "" then
            give back ""
        end
        // Enforce the reg-name/IP-literal length cap before any per-byte scan
        // or normalization so a 1 MiB URI host fails in constant interpreter
        // work rather than after scanning the whole component.
        if byte_length(host) is greater than NUP_MAX_HOST_LENGTH then
            refuse("a host exceeds maximum length of " + to_text(NUP_MAX_HOST_LENGTH))
        end
        if starts_with(host, "[") then
            set nup_vh_close to text.index_of(host, "]")
            if nup_vh_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            if nup_vh_close + 1 is not length(host) then
                refuse("unexpected text after an IPv6 host")
            end
            set nup_vh_interior to text.slice(host, 1, nup_vh_close - 1)
            if nup_vh_interior is "" then
                refuse("an IPv6 host literal cannot be empty")
            end
            set nup_vh_interior_data to bytes.from_text(nup_vh_interior)
            set nup_vh_index to 0
            while nup_vh_index is less than length(nup_vh_interior_data)
                set nup_vh_byte to nup_vh_interior_data[nup_vh_index]
                if nup_vh_byte is 37 or nup_vh_byte is 91 or nup_vh_byte is 93 or nup_vh_byte is less than 32 or nup_vh_byte is 32 or nup_vh_byte is 127 then
                    refuse("invalid character in an IPv6 host")
                end
                set nup_vh_index to nup_vh_index + 1
            end
            if not (is_ipv6_literal(nup_vh_interior) or is_ipvfuture_literal(nup_vh_interior)) then
                refuse("invalid IP literal in host")
            end
            give back normalize_host(host)
        end
        if text.index_of(host, ":") is not nothing then
            refuse("an unbracketed host cannot contain ':'")
        end
        set nup_vh_data to bytes.from_text(host)
        set nup_vh_total to length(nup_vh_data)
        set nup_vh_index to 0
        while nup_vh_index is less than nup_vh_total
            set nup_vh_byte to nup_vh_data[nup_vh_index]
            if nup_vh_byte is 37 then
                if nup_vh_index + 2 is greater than or equal to nup_vh_total then
                    refuse("invalid percent-encoding in host")
                end
                if not (is_hex_byte(nup_vh_data[nup_vh_index + 1]) and is_hex_byte(nup_vh_data[nup_vh_index + 2])) then
                    refuse("invalid percent-encoding in host")
                end
                set nup_vh_decoded to hex_byte_value(nup_vh_data[nup_vh_index + 1]) * 16 + hex_byte_value(nup_vh_data[nup_vh_index + 2])
                if not is_host_percent_byte(nup_vh_decoded) then
                    refuse("invalid percent-encoded byte in host")
                end
                set nup_vh_index to nup_vh_index + 3
            else if is_reg_name_byte(nup_vh_byte) then
                set nup_vh_index to nup_vh_index + 1
            else
                refuse("invalid character in host")
            end
        end
        set nup_vh_normalized to normalize_host(host)
        validate_reg_name_host_policy(nup_vh_normalized)
        give back nup_vh_normalized
    end

    to reconstruct_segments(segments, parents, top)
        set nup_rs_chain to []
        set nup_rs_cursor to top
        while nup_rs_cursor is greater than or equal to 0
            append("nup_rs_chain", segments[nup_rs_cursor])
            set nup_rs_cursor to parents[nup_rs_cursor]
        end
        set nup_rs_output to []
        set nup_rs_index to length(nup_rs_chain) - 1
        while nup_rs_index is greater than or equal to 0
            append("nup_rs_output", nup_rs_chain[nup_rs_index])
            set nup_rs_index to nup_rs_index - 1
        end
        give back nup_rs_output
    end

    to remove_last_output_segment(output)
        set nup_rlos_slash to text.last_index_of(output, "/")
        if nup_rlos_slash is nothing then
            give back ""
        end
        give back text.slice(output, 0, nup_rlos_slash)
    end

    to rfc_remove_dot_segments(path)
        // RFC 3986 section 5.2.4 algorithm, implemented in linear time with a
        // segment stack so bounded length/segment limits cannot be defeated by
        // quadratic tail slicing and string concatenation. Keeping the literal
        // slash structure (including empty segments) is essential: a
        // dot-segment "guard" that disappears under RFC normalization cannot
        // make a path safe, so ambiguity checks must use this exact transform.
        if path is "" then
            give back ""
        end
        if text.count(path, "/") is greater than NUP_MAX_PATH_SEGMENTS then
            refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        end
        if text.index_of(path, ".") is nothing then
            give back path
        end
        if not regex.is_match(path, "(^|/)\\.\\.?(/|$)") then
            give back path
        end
        set nup_dots_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        set nup_dots_absolute to starts_with(path, "/")
        set nup_dots_index to 0
        if nup_dots_absolute then
            set nup_dots_index to 1
        end
        set nup_dots_output to []
        set nup_dots_parents to []
        set nup_dots_top to -1
        set nup_dots_strip_slash to no
        set nup_dots_total to length(nup_dots_parts)
        while nup_dots_index is less than nup_dots_total
            set nup_dots_segment to nup_dots_parts[nup_dots_index]
            set nup_dots_is_last to nup_dots_index is nup_dots_total - 1
            set nup_dots_has_slash to no
            if nup_dots_absolute then
                set nup_dots_has_slash to yes
            else if nup_dots_index is greater than 0 then
                set nup_dots_has_slash to yes
            end
            if nup_dots_strip_slash then
                set nup_dots_has_slash to no
                set nup_dots_strip_slash to no
            end
            if nup_dots_segment is "." or nup_dots_segment is ".." then
                if nup_dots_has_slash is no then
                    if nup_dots_is_last is no then
                        // Rule A removes a leading "../" or "./" prefix,
                        // including the slash before the next segment.
                        set nup_dots_strip_slash to yes
                    end
                else if nup_dots_segment is "." then
                    if nup_dots_is_last then
                        // Rule B replaces a trailing "/." with "/".
                        append("nup_dots_output", [47])
                        append("nup_dots_parents", nup_dots_top)
                        set nup_dots_top to length(nup_dots_output) - 1
                    end
                else
                    // Rule C removes the preceding output segment and, for a
                    // trailing "/..", leaves a trailing "/".
                    if nup_dots_top is greater than or equal to 0 then
                        set nup_dots_top to nup_dots_parents[nup_dots_top]
                    end
                    if nup_dots_is_last then
                        append("nup_dots_output", [47])
                        append("nup_dots_parents", nup_dots_top)
                        set nup_dots_top to length(nup_dots_output) - 1
                    end
                end
            else
                // Rule E moves one path segment to the output.
                set nup_dots_token to []
                if nup_dots_has_slash then
                    append("nup_dots_token", 47)
                end
                set nup_dots_segment_data to bytes.from_text(nup_dots_segment)
                set nup_dots_segment_total to length(nup_dots_segment_data)
                set nup_dots_segment_index to 0
                while nup_dots_segment_index is less than nup_dots_segment_total
                    set nup_dots_segment_chunk_end to nup_dots_segment_index + 65536
                    if nup_dots_segment_chunk_end is greater than nup_dots_segment_total then
                        set nup_dots_segment_chunk_end to nup_dots_segment_total
                    end
                    while nup_dots_segment_index is less than nup_dots_segment_chunk_end
                        append("nup_dots_token", nup_dots_segment_data[nup_dots_segment_index])
                        set nup_dots_segment_index to nup_dots_segment_index + 1
                    end
                end
                append("nup_dots_output", nup_dots_token)
                append("nup_dots_parents", nup_dots_top)
                set nup_dots_top to length(nup_dots_output) - 1
            end
            set nup_dots_index to nup_dots_index + 1
        end
        set nup_dots_chain to reconstruct_segments(nup_dots_output, nup_dots_parents, nup_dots_top)
        set nup_dots_result to []
        for each nup_dots_token in nup_dots_chain
            set nup_dots_token_total to length(nup_dots_token)
            set nup_dots_token_index to 0
            while nup_dots_token_index is less than nup_dots_token_total
                set nup_dots_token_chunk_end to nup_dots_token_index + 65536
                if nup_dots_token_chunk_end is greater than nup_dots_token_total then
                    set nup_dots_token_chunk_end to nup_dots_token_total
                end
                while nup_dots_token_index is less than nup_dots_token_chunk_end
                    append("nup_dots_result", nup_dots_token[nup_dots_token_index])
                    set nup_dots_token_index to nup_dots_token_index + 1
                end
            end
        end
        give back bytes.text(nup_dots_result)
    end

    to remove_dot_segments(path)
        if path is "" then
            give back ""
        end
        if text.count(path, "/") is greater than NUP_MAX_PATH_SEGMENTS then
            refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        end
        if text.index_of(path, ".") is nothing then
            give back path
        end
        if not regex.is_match(path, "(^|/)\\.\\.?(/|$)") then
            give back path
        end
        set nup_dots_absolute to starts_with(path, "/")
        set nup_dots_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        set nup_dots_index to 0
        if nup_dots_absolute then
            set nup_dots_index to 1
        end
        set nup_dots_segments to []
        set nup_dots_parents to []
        set nup_dots_top to -1
        set nup_dots_rooted to nup_dots_absolute
        set nup_dots_total to length(nup_dots_parts)
        while nup_dots_index is less than nup_dots_total
            set nup_dots_segment to nup_dots_parts[nup_dots_index]
            set nup_dots_is_last to nup_dots_index is nup_dots_total - 1
            if nup_dots_segment is "." then
                if nup_dots_is_last then
                    append("nup_dots_segments", "")
                    append("nup_dots_parents", nup_dots_top)
                    set nup_dots_top to length(nup_dots_segments) - 1
                end
            else if nup_dots_segment is ".." then
                if nup_dots_top is greater than or equal to 0 then
                    set nup_dots_top to nup_dots_parents[nup_dots_top]
                end
                if nup_dots_is_last then
                    append("nup_dots_segments", "")
                    append("nup_dots_parents", nup_dots_top)
                    set nup_dots_top to length(nup_dots_segments) - 1
                end
            else
                append("nup_dots_segments", nup_dots_segment)
                append("nup_dots_parents", nup_dots_top)
                set nup_dots_top to length(nup_dots_segments) - 1
            end
            set nup_dots_index to nup_dots_index + 1
        end
        set nup_dots_output to reconstruct_segments(nup_dots_segments, nup_dots_parents, nup_dots_top)
        set nup_dots_joined to join(nup_dots_output, "/")
        if nup_dots_rooted then
            give back "/" + nup_dots_joined
        end
        give back nup_dots_joined
    end

    to normalize_path(path, relative, absolute, has_host)
        if path is "" then
            give back ""
        end
        if text.count(path, "/") is greater than NUP_MAX_PATH_SEGMENTS then
            refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        end
        if text.index_of(path, ".") is nothing then
            give back path
        end
        if not regex.is_match(path, "(^|/)\\.\\.?(/|$)") then
            give back path
        end
        set nup_np_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        set nup_np_index to 0
        if absolute is yes then
            set nup_np_index to 1
        end
        set nup_np_values to []
        set nup_np_parents to []
        set nup_np_top to -1
        set nup_np_count to 0
        set nup_np_total to length(nup_np_parts)
        while nup_np_index is less than nup_np_total
            set nup_np_segment to nup_np_parts[nup_np_index]
            set nup_np_is_last to nup_np_index is nup_np_total - 1
            set nup_np_push to nothing
            if nup_np_segment is "." then
                set nup_np_keep to no
                if nup_np_count is 0 and nup_np_is_last is no then
                    set nup_np_next to nup_np_parts[nup_np_index + 1]
                    if nup_np_next is "" and has_host is no then
                        set nup_np_keep to yes
                    else if relative is yes then
                        if text.index_of(nup_np_next, ":") is not nothing then
                            set nup_np_keep to yes
                        end
                    end
                end
                if nup_np_keep is yes then
                    set nup_np_push to "."
                else if nup_np_is_last then
                    set nup_np_push to ""
                end
            else if nup_np_segment is ".." then
                set nup_np_remove to yes
                if relative is yes then
                    if nup_np_count is 0 then
                        set nup_np_remove to no
                    else if nup_np_values[nup_np_top] is ".." then
                        set nup_np_remove to no
                    end
                end
                if nup_np_remove is yes then
                    if nup_np_count is greater than 0 then
                        set nup_np_top to nup_np_parents[nup_np_top]
                        set nup_np_count to nup_np_count - 1
                    end
                    if nup_np_is_last then
                        set nup_np_push to ""
                    end
                else
                    set nup_np_push to ".."
                end
            else
                set nup_np_push to nup_np_segment
            end
            if nup_np_push is not nothing then
                append("nup_np_values", nup_np_push)
                append("nup_np_parents", nup_np_top)
                set nup_np_top to length(nup_np_values) - 1
                set nup_np_count to nup_np_count + 1
            end
            set nup_np_index to nup_np_index + 1
        end
        set nup_np_output to reconstruct_segments(nup_np_values, nup_np_parents, nup_np_top)
        // A guard dot kept before an empty segment can become unnecessary after
        // later parent segments pop that empty segment. Drop such leading dot
        // segments so normalization is idempotent; format_uri still inserts a
        // guard whenever the final path would be scheme- or authority-like.
        if length(nup_np_output) is greater than 0 then
            if nup_np_output[0] is "." then
                if absolute is yes then
                    set nup_np_cleaned to []
                    set nup_np_clean_index to 1
                    while nup_np_clean_index is less than length(nup_np_output)
                        append("nup_np_cleaned", nup_np_output[nup_np_clean_index])
                        set nup_np_clean_index to nup_np_clean_index + 1
                    end
                    set nup_np_output to nup_np_cleaned
                end
            end
        end
        if absolute is yes then
            give back "/" + join(nup_np_output, "/")
        end
        if length(nup_np_output) is 1 then
            if nup_np_output[0] is "" and has_host is no then
                set nup_np_output to []
            end
        end
        if length(nup_np_output) is greater than 0 then
            if relative is yes and nup_np_output[0] is "" then
                // Preserve relativeness: joining ["", "evil"] with "/" would
                // otherwise become the rooted "/evil".
                set nup_np_guarded to ["."]
                for each nup_np_guard_segment in nup_np_output
                    append("nup_np_guarded", nup_np_guard_segment)
                end
                set nup_np_output to nup_np_guarded
            end
        end
        give back join(nup_np_output, "/")
    end

    to parse_port(value)
        if value is "" then
            give back nothing
        end
        if byte_length(value) is greater than NUP_MAX_PORT_LENGTH then
            if regex.is_match(value, "\\A[0-9]+\\z") then
                refuse("port exceeds maximum length of " + to_text(NUP_MAX_PORT_LENGTH))
            end
            refuse("invalid port '" + escape_diagnostic(text.slice(value, 0, NUP_MAX_DIAGNOSTIC_LENGTH)) + "'")
        end
        set nup_port_data to bytes.from_text(value)
        set nup_port_total to length(nup_port_data)
        set nup_port_index to 0
        while nup_port_index is less than nup_port_total
            if nup_port_data[nup_port_index] is less than 48 or nup_port_data[nup_port_index] is greater than 57 then
                refuse("invalid port '" + escape_diagnostic(value) + "'")
            end
            set nup_port_index to nup_port_index + 1
        end
        set nup_port_first to 0
        while nup_port_first is less than nup_port_total
            if nup_port_data[nup_port_first] is not 48 then
                break
            end
            set nup_port_first to nup_port_first + 1
        end
        if nup_port_first is nup_port_total then
            give back 0
        end
        set nup_port_significant to nup_port_total - nup_port_first
        if nup_port_significant is greater than 5 then
            refuse("port is outside 0 to 65535")
        end
        set nup_port_digits to text.slice(value, nup_port_first, nup_port_significant)
        set nup_port_number to to_number(nup_port_digits)
        if nup_port_number is greater than 65535 then
            refuse("port is outside 0 to 65535")
        end
        give back nup_port_number
    end

    to parse_authority(authority)
        set nup_auth_userinfo to nothing
        set nup_auth_hostport to authority
        // Split userinfo at the first '@' to match mainstream URI parsers;
        // any remaining '@' is then rejected as an invalid host character.
        set nup_auth_at to text.index_of(authority, "@")
        if nup_auth_at is not nothing then
            set nup_auth_userinfo to text.slice(authority, 0, nup_auth_at)
            set nup_auth_hostport to text.slice(authority, nup_auth_at + 1, length(authority) - nup_auth_at - 1)
        end

        set nup_auth_username to nothing
        set nup_auth_password to nothing
        if nup_auth_userinfo is not nothing then
            set nup_auth_colon to text.index_of(nup_auth_userinfo, ":")
            if nup_auth_colon is nothing then
                set nup_auth_username to nup_auth_userinfo
            else
                set nup_auth_username to text.slice(nup_auth_userinfo, 0, nup_auth_colon)
                set nup_auth_password to text.slice(nup_auth_userinfo, nup_auth_colon + 1, length(nup_auth_userinfo) - nup_auth_colon - 1)
            end
        end

        set nup_auth_host to ""
        set nup_auth_port to nothing
        if starts_with(nup_auth_hostport, "[") then
            set nup_auth_close to text.index_of(nup_auth_hostport, "]")
            if nup_auth_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            set nup_auth_host to text.slice(nup_auth_hostport, 0, nup_auth_close + 1)
            set nup_auth_rest to text.slice(nup_auth_hostport, nup_auth_close + 1, length(nup_auth_hostport) - nup_auth_close - 1)
            if nup_auth_rest is not "" then
                if not starts_with(nup_auth_rest, ":") then
                    refuse("unexpected text after an IPv6 host")
                end
                set nup_auth_port to parse_port(text.slice(nup_auth_rest, 1, length(nup_auth_rest) - 1))
            end
        else
            set nup_auth_colon to text.last_index_of(nup_auth_hostport, ":")
            if nup_auth_colon is nothing then
                set nup_auth_host to nup_auth_hostport
            else
                set nup_auth_maybe_host to text.slice(nup_auth_hostport, 0, nup_auth_colon)
                set nup_auth_maybe_port to text.slice(nup_auth_hostport, nup_auth_colon + 1, length(nup_auth_hostport) - nup_auth_colon - 1)
                if nup_auth_maybe_port is "" then
                    set nup_auth_host to nup_auth_maybe_host
                else
                    set nup_auth_host to nup_auth_maybe_host
                    set nup_auth_port to parse_port(nup_auth_maybe_port)
                end
            end
        end

        set nup_auth_validated_host to validate_host(nup_auth_host)
        if nup_auth_validated_host is "" then
            if nup_auth_userinfo is not nothing or nup_auth_port is not nothing or text.index_of(nup_auth_hostport, ":") is not nothing then
                refuse("an empty host cannot have userinfo or port")
            end
        end
        give back {
            userinfo: nup_auth_userinfo,
            username: nup_auth_username,
            password: nup_auth_password,
            host: nup_auth_validated_host,
            port: nup_auth_port
        }
    end

    to path_starts_with_scheme(path)
        if path is "" then
            give back no
        end
        set nup_pss_first to path
        set nup_pss_slash to text.index_of(path, "/")
        if nup_pss_slash is not nothing then
            set nup_pss_first to text.slice(path, 0, nup_pss_slash)
        end
        set nup_pss_colon to text.index_of(nup_pss_first, ":")
        if nup_pss_colon is nothing or nup_pss_colon is 0 then
            give back no
        end
        give back is_scheme(text.slice(nup_pss_first, 0, nup_pss_colon))
    end

    to is_authority_requiring_scheme(scheme)
        // Hierarchical network schemes must carry an explicit authority with a
        // non-empty host. This closes parser differentials such as
        // http:evil.com, http:/evil.com, and http:////evil.com.
        if scheme is "http" or scheme is "https" or scheme is "ws" or scheme is "wss" or scheme is "ftp" then
            give back yes
        end
        give back no
    end

    to path_would_be_ambiguous(path, has_scheme, has_authority)
        // Raw dot-segment removal is the standard normalization every
        // downstream consumer applies. Reject no-authority paths whose RFC
        // 3986 normalized form would be reparsed as an authority ("//host")
        // or as an absolute scheme. Decoded-layer ambiguity is checked in the
        // shared decode validation pipeline so depth accounting is unified.
        if has_authority then
            give back no
        end
        if path is nothing or path is "" then
            give back no
        end
        set nup_pwa_normalized to rfc_remove_dot_segments(path)
        set nup_pwa_legacy_normalized to remove_dot_segments(path)
        if starts_with(nup_pwa_normalized, "//") or starts_with(nup_pwa_legacy_normalized, "//") then
            give back yes
        end
        if has_scheme is no and (path_starts_with_scheme(nup_pwa_normalized) or path_starts_with_scheme(nup_pwa_legacy_normalized)) then
            give back yes
        end
        give back no
    end

    to validate_serialized_userinfo(value, component, allow_colon)
        set nup_vsu_text to to_text(value)
        give back decode_validate_pipeline(nup_vsu_text, component, NUP_DECODE_MODE_URI_COMPONENT, yes, NUP_MAX_PERCENT_DECODE_PASSES, yes, no, no, no, no, yes, allow_colon)
    end

    to require_text_field(value, component)
        if value is not nothing and not is_text(value) then
            refuse(component + " must be text")
        end
        give back value
    end

    to require_port_field(value)
        if value is nothing then
            give back nothing
        end
        if is_text(value) then
            give back value
        end
        if not is_number(value) then
            refuse("port must be text or an integer")
        end
        if value is not value then
            refuse("port must be text or an integer")
        end
        if value - value is not 0 then
            refuse("port must be text or an integer")
        end
        if math.floor(value) is not value then
            refuse("port must be text or an integer")
        end
        if value is less than 0 or value is greater than 65535 then
            refuse("numeric port is outside 0 to 65535")
        end
        give back to_text(math.floor(value))
    end

    to canonical_authority(authority)
        // Empty-port compatibility policy: parse_authority treats a trailing
        // empty port ("host:") as no port, so canonical_authority and
        // format_uri drop the empty delimiter. parse_uri_strict rejects
        // trailing empty ports before this helper runs, so strict/downstream
        // consumers never canonicalize an authority that strict validation
        // would have refused.
        set nup_ca_parts to parse_authority(authority)
        set nup_ca_output to ""
        if nup_ca_parts.userinfo is not nothing then
            set nup_ca_output to nup_ca_output + validate_serialized_userinfo(nup_ca_parts.userinfo, "userinfo", yes) + "@"
        end
        set nup_ca_output to nup_ca_output + nup_ca_parts.host
        if nup_ca_parts.port is not nothing then
            set nup_ca_output to nup_ca_output + ":" + to_text(nup_ca_parts.port)
        end
        give back nup_ca_output
    end

    to canonical_component_authority(userinfo, username, password, host, port)
        validate_credential_consistency(userinfo, username, password)
        if (username is not nothing or userinfo is not nothing or password is not nothing or port is not nothing) and (host is nothing or host is "") then
            refuse("an empty host cannot have userinfo or port")
        end
        set nup_cca_output to ""
        if username is not nothing then
            set nup_cca_output to nup_cca_output + validate_serialized_userinfo(username, "username", no)
            if password is not nothing then
                set nup_cca_output to nup_cca_output + ":" + validate_serialized_userinfo(password, "password", yes)
            end
            set nup_cca_output to nup_cca_output + "@"
        else if userinfo is not nothing then
            set nup_cca_output to nup_cca_output + validate_serialized_userinfo(userinfo, "userinfo", yes) + "@"
        end
        if host is not nothing then
            set nup_cca_output to nup_cca_output + validate_host(host)
        end
        if port is not nothing then
            set nup_cca_port_text to require_port_field(port)
            set nup_cca_port_number to parse_port(nup_cca_port_text)
            if nup_cca_port_number is nothing then
                refuse("invalid port '" + escape_diagnostic(nup_cca_port_text) + "'")
            end
            set nup_cca_output to nup_cca_output + ":" + to_text(nup_cca_port_number)
        end
        give back nup_cca_output
    end

    // Shared query contract for parse_uri, query_pairs, and format_uri.
    // The separator scan runs before text.split so a query made only of '&'
    // cannot allocate a million split parts while the non-empty pair counter
    // stays at zero.
    to query_pair_count_bounded(query_text)
        set nup_qpc_total to length(query_text)
        if nup_qpc_total is 0 then
            give back 0
        end
        if nup_qpc_total is greater than 256 then
            set nup_qpc_separators to text.count(query_text, "&")
            if nup_qpc_separators is greater than NUP_MAX_QUERY_SEPARATORS then
                refuse("query has too many separators (maximum " + to_text(NUP_MAX_QUERY_SEPARATORS) + ")")
            end
            set nup_qpc_pairs to 0
            for each nup_qpc_part in text.split(query_text, "&")
                if nup_qpc_part is not "" then
                    set nup_qpc_pairs to nup_qpc_pairs + 1
                end
            end
            if nup_qpc_pairs is greater than NUP_MAX_QUERY_PAIRS then
                refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
            end
            give back nup_qpc_pairs
        end
        set nup_qpc_separators to 0
        set nup_qpc_pairs to 0
        set nup_qpc_part_has_chars to no
        for each nup_qpc_byte in bytes.from_text(query_text)
            if nup_qpc_byte is 38 then
                if nup_qpc_part_has_chars then
                    set nup_qpc_pairs to nup_qpc_pairs + 1
                end
                set nup_qpc_part_has_chars to no
                set nup_qpc_separators to nup_qpc_separators + 1
                if nup_qpc_separators is greater than NUP_MAX_QUERY_SEPARATORS then
                    refuse("query has too many separators (maximum " + to_text(NUP_MAX_QUERY_SEPARATORS) + ")")
                end
                if nup_qpc_pairs is greater than NUP_MAX_QUERY_PAIRS then
                    refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
                end
            else
                set nup_qpc_part_has_chars to yes
            end
        end
        if nup_qpc_part_has_chars then
            set nup_qpc_pairs to nup_qpc_pairs + 1
        end
        if nup_qpc_pairs is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        give back nup_qpc_pairs
    end

    to validate_query_structure(query_text)
        if not is_text(query_text) then
            refuse("query expects a text query string")
        end
        if byte_length(query_text) is greater than NUP_MAX_QUERY_LENGTH then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        query_pair_count_bounded(query_text)
    end

    to validate_query_text(query_text)
        validate_query_structure(query_text)
        validate_percent_encoding(query_text, "query")
    end

    // Percent-decoded query data is a security boundary. Fail closed on any
    // byte sequence that is not valid UTF-8 instead of inventing a textual
    // "%NN" representation: a preserved invalid escape would be identical to
    // a literal percent escape (for example %FF versus %25FF), enabling query
    // parameter smuggling and cross-form key/value collisions.
    to bytes_text_strict(data)
        set nup_bts_text to ""
        set nup_bts_ok to no
        try
            set nup_bts_text to bytes.text(data)
            set nup_bts_ok to yes
        catch error of Runtime
            set nup_bts_ok to no
        end
        if nup_bts_ok is no then
            refuse("invalid UTF-8 sequence")
        end
        give back nup_bts_text
    end

    to percent_decode(value)
        if not is_text(value) then
            set nup_pd_text to to_text(value)
        else
            set nup_pd_text to value
        end
        if text.index_of(nup_pd_text, "%") is nothing then
            if text.index_of(nup_pd_text, "+") is nothing then
                give back nup_pd_text
            end
            give back text.replace(nup_pd_text, "+", " ")
        end
        if byte_length(nup_pd_text) is greater than 256 then
            if text.index_of(nup_pd_text, "+") is nothing then
                if regex.is_match(nup_pd_text, "\\A(%[0-9A-Fa-f][0-9A-Fa-f])+\\z") then
                    give back bytes_text_strict(hex.decode(text.replace(nup_pd_text, "%", "")))
                end
            end
            set nup_pd_fast_input to nup_pd_text
            if text.index_of(nup_pd_text, "+") is not nothing then
                set nup_pd_fast_input to text.replace(nup_pd_text, "+", " ")
            end
            set nup_pd_fast_text to percent_decode_lax_ascii_text(nup_pd_fast_input)
            if nup_pd_fast_text is not nothing then
                give back nup_pd_fast_text
            end
        end
        set nup_pd_data to bytes.from_text(nup_pd_text)
        set nup_pd_output to []
        set nup_pd_index to 0
        set nup_pd_total to length(nup_pd_data)
        while nup_pd_index is less than nup_pd_total
            set nup_pd_chunk_end to nup_pd_index + 65536
            if nup_pd_chunk_end is greater than nup_pd_total then
                set nup_pd_chunk_end to nup_pd_total
            end
            while nup_pd_index is less than nup_pd_chunk_end
                set nup_pd_byte to nup_pd_data[nup_pd_index]
                if nup_pd_byte is 43 then
                    append("nup_pd_output", 32)
                    set nup_pd_index to nup_pd_index + 1
                else if nup_pd_byte is 37 then
                    if nup_pd_index + 2 is greater than or equal to nup_pd_total then
                        refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                    end
                    set nup_pd_high to hex_byte_value(nup_pd_data[nup_pd_index + 1])
                    set nup_pd_low to hex_byte_value(nup_pd_data[nup_pd_index + 2])
                    if nup_pd_high is nothing or nup_pd_low is nothing then
                        refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                    end
                    append("nup_pd_output", nup_pd_high * 16 + nup_pd_low)
                    set nup_pd_index to nup_pd_index + 3
                else
                    append("nup_pd_output", nup_pd_byte)
                    set nup_pd_index to nup_pd_index + 1
                end
            end
        end
        give back bytes_text_strict(nup_pd_output)
    end

    to hex_escape_query_key_bytes(nup_sqk_data)
        if length(nup_sqk_data) is less than or equal to 256 then
            set nup_hqkb_output to []
            set nup_hqkb_index to 0
            set nup_hqkb_total to length(nup_sqk_data)
            while nup_hqkb_index is less than nup_hqkb_total
                set nup_hqkb_byte to nup_sqk_data[nup_hqkb_index]
                set nup_hqkb_high to 0
                set nup_hqkb_rem to nup_hqkb_byte
                while nup_hqkb_rem is greater than or equal to 16
                    set nup_hqkb_high to nup_hqkb_high + 1
                    set nup_hqkb_rem to nup_hqkb_rem - 16
                end
                append("nup_hqkb_output", 37)
                append("nup_hqkb_output", hex_digit_byte(nup_hqkb_high))
                append("nup_hqkb_output", hex_digit_byte(nup_hqkb_rem))
                set nup_hqkb_index to nup_hqkb_index + 1
            end
            give back bytes.text(nup_hqkb_output)
        end
        // Host-native bulk transform: bytes -> lowercase hex -> uppercase ->
        // insert '%' before each byte pair. Constant interpreter steps keep
        // 1 MiB inputs inside the step budget.
        set nup_sqk_hex to uppercase(hex.encode(nup_sqk_data))
        set nup_sqk_escaped to regex.replace(nup_sqk_hex, "([0-9A-F][0-9A-F])", "%$1")
        give back nup_sqk_escaped
    end

    to hex_escape_query_key_text(key)
        give back hex_escape_query_key_bytes(bytes.from_text(key))
    end

    to is_safe_bare_query_key_token(lower_key)
        // Exact token match against the explicit safe bare-key allowlist.
        // Substring matching allowed keys containing spaces (for example
        // "key constructor") to be mistaken for an allowlisted token.
        if lower_key is "" then
            give back no
        end
        if text.index_of(lower_key, " ") is not nothing then
            give back no
        end
        if text.index_of(NUP_SAFE_BARE_QUERY_KEYS, " " + lower_key + " ") is nothing then
            give back no
        end
        give back yes
    end

    to query_key_requires_full_escape(key)
        if key is "" then
            give back no
        end
        if byte_length(key) is less than or equal to 256 then
            set nup_qkrfe_data to bytes.from_text(key)
            set nup_qkrfe_identifier to yes
            set nup_qkrfe_index to 0
            set nup_qkrfe_total to length(nup_qkrfe_data)
            while nup_qkrfe_index is less than nup_qkrfe_total
                set nup_qkrfe_byte to nup_qkrfe_data[nup_qkrfe_index]
                if nup_qkrfe_byte is 95 then
                    give back yes
                end
                if nup_qkrfe_byte is greater than or equal to 65 and nup_qkrfe_byte is less than or equal to 90 then
                    give back yes
                end
                if nup_qkrfe_index is 0 then
                    if nup_qkrfe_byte is less than 97 or nup_qkrfe_byte is greater than 122 then
                        set nup_qkrfe_identifier to no
                    end
                else
                    if not ((nup_qkrfe_byte is greater than or equal to 97 and nup_qkrfe_byte is less than or equal to 122) or (nup_qkrfe_byte is greater than or equal to 48 and nup_qkrfe_byte is less than or equal to 57)) then
                        set nup_qkrfe_identifier to no
                    end
                end
                set nup_qkrfe_index to nup_qkrfe_index + 1
            end
            if nup_qkrfe_identifier then
                if is_safe_bare_query_key_token(key) then
                    give back no
                end
                give back yes
            end
            give back no
        end
        // Native regex checks keep large keys O(n) inside the host instead of
        // a per-byte interpreter loop that a 1 MiB key would blow past the
        // per-loop iteration and step budgets.
        if text.index_of(key, "_") is not nothing then
            give back yes
        end
        if regex.is_match(key, "[A-Z]") then
            give back yes
        end
        if regex.is_match(key, "\\A[a-z][a-z0-9]*\\z") then
            if is_safe_bare_query_key_token(key) then
                give back no
            end
            give back yes
        end
        give back no
    end

    to sanitize_query_record_key(key)
        if not is_text(key) then
            refuse("query key must be text")
        end
        if byte_length(key) is greater than NUP_MAX_COMPONENT_LENGTH then
            refuse("query key exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        if key is "" then
            give back "%"
        end
        if query_key_requires_full_escape(key) then
            give back hex_escape_query_key_text(key)
        end
        // All-alphanumeric large keys need no per-byte rewrite; returning the
        // original text preserves case and avoids interpreter loops for
        // multi-megabyte keys that fit the component length cap.
        if byte_length(key) is greater than 256 then
            if regex.is_match(key, "\\A[A-Za-z0-9]+\\z") then
                give back key
            end
        end
        set nup_sqk_data to bytes.from_text(key)
        // Record-key grammar is strictly [A-Za-z0-9]+ plus injective
        // %HH escapes for every other byte. Escaping '%' as %25 keeps
        // collisions impossible between raw key text and escaped forms,
        // including punctuation, spaces, and non-ASCII UTF-8 bytes.
        set nup_sqk_output to []
        set nup_sqk_index to 0
        set nup_sqk_total to length(nup_sqk_data)
        while nup_sqk_index is less than nup_sqk_total
            set nup_sqk_end to nup_sqk_index + 65536
            if nup_sqk_end is greater than nup_sqk_total then
                set nup_sqk_end to nup_sqk_total
            end
            while nup_sqk_index is less than nup_sqk_end
                set nup_sqk_byte to nup_sqk_data[nup_sqk_index]
                set nup_sqk_is_alnum to no
                if nup_sqk_byte is greater than or equal to 48 and nup_sqk_byte is less than or equal to 57 then
                    set nup_sqk_is_alnum to yes
                end
                if nup_sqk_byte is greater than or equal to 65 and nup_sqk_byte is less than or equal to 90 then
                    set nup_sqk_is_alnum to yes
                end
                if nup_sqk_byte is greater than or equal to 97 and nup_sqk_byte is less than or equal to 122 then
                    set nup_sqk_is_alnum to yes
                end
                if nup_sqk_is_alnum then
                    append("nup_sqk_output", nup_sqk_byte)
                else
                    set nup_sqk_high to 0
                    set nup_sqk_rem to nup_sqk_byte
                    while nup_sqk_rem is greater than or equal to 16
                        set nup_sqk_high to nup_sqk_high + 1
                        set nup_sqk_rem to nup_sqk_rem - 16
                    end
                    append("nup_sqk_output", 37)
                    append("nup_sqk_output", hex_digit_byte(nup_sqk_high))
                    append("nup_sqk_output", hex_digit_byte(nup_sqk_rem))
                end
                set nup_sqk_index to nup_sqk_index + 1
            end
        end
        give back bytes.text(nup_sqk_output)
    end

    to entries_to_record(entries)
        set nup_record_names to []
        set nup_record_values to []
        for each nup_record_entry in entries
            append("nup_record_names", nup_record_entry.key)
            append("nup_record_values", nup_record_entry.value)
        end
        give back collections.namedtuple(nup_record_names, nup_record_values)
    end

    to query_pairs_from_prevalidated_text(query_text)
        if query_text is "" then
            give back []
        end
        set nup_qp_result to []
        for each nup_qp_part in text.split(query_text, "&")
            if nup_qp_part is not "" then
                if length(nup_qp_result) is greater than or equal to NUP_MAX_QUERY_PAIRS then
                    refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
                end
                set nup_qp_equals to text.index_of(nup_qp_part, "=")
                if nup_qp_equals is nothing then
                    set nup_qp_key to percent_decode(nup_qp_part)
                    set nup_qp_value to ""
                else
                    set nup_qp_key to percent_decode(text.slice(nup_qp_part, 0, nup_qp_equals))
                    set nup_qp_value to percent_decode(text.slice(nup_qp_part, nup_qp_equals + 1, length(nup_qp_part) - nup_qp_equals - 1))
                end
                append("nup_qp_result", [nup_qp_key, nup_qp_value])
            end
        end
        give back nup_qp_result
    end

    to query_pairs_from_text(query_text)
        if not is_text(query_text) then
            refuse("query_pairs expects a text query string")
        end
        if byte_length(query_text) is greater than NUP_MAX_QUERY_LENGTH then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        if query_text is "" then
            give back []
        end
        validate_query_text(query_text)
        give back query_pairs_from_prevalidated_text(query_text)
    end

    to query_pairs(query)
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            refuse("query_pairs expects a text query string")
        end

        set nup_qp_text to query
        set nup_qp_effective_length to byte_length(nup_qp_text)
        if starts_with(nup_qp_text, "?") then
            set nup_qp_effective_length to nup_qp_effective_length - 1
        end
        // Enforce the bound before slicing so an oversized leading '?' cannot
        // force a near-full-size copy ahead of rejection.
        if nup_qp_effective_length is greater than NUP_MAX_QUERY_LENGTH then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        if starts_with(nup_qp_text, "?") then
            set nup_qp_text to text.slice(nup_qp_text, 1, length(nup_qp_text) - 1)
        end
        give back query_pairs_from_text(nup_qp_text)
    end

    to query_record_from_pairs(pairs)
        set nup_qr_total to length(pairs)
        if nup_qr_total is 0 then
            give back entries_to_record([])
        end
        if nup_qr_total is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        set nup_qr_last_values to collections.defaultdict(nothing)
        set nup_qr_names to []
        set nup_qr_index to 0
        while nup_qr_index is less than nup_qr_total
            set nup_qr_pair to pairs[nup_qr_index]
            set nup_qr_key to sanitize_query_record_key(nup_qr_pair[0])
            if collections.get(nup_qr_last_values, nup_qr_key).value is nothing then
                append("nup_qr_names", nup_qr_key)
            end
            set nup_qr_last_values to collections.put(nup_qr_last_values, nup_qr_key, nup_qr_pair[1])
            set nup_qr_index to nup_qr_index + 1
        end
        set nup_qr_values to []
        for each nup_qr_name in nup_qr_names
            append("nup_qr_values", collections.get(nup_qr_last_values, nup_qr_name).value)
        end
        give back collections.namedtuple(nup_qr_names, nup_qr_values)
    end

    to validate_unique_query_pairs(pairs)
        set nup_vuqp_seen to collections.defaultdict(nothing)
        for each nup_vuqp_pair in pairs
            set nup_vuqp_key to nup_vuqp_pair[0]
            if collections.get(nup_vuqp_seen, nup_vuqp_key).value is not nothing then
                refuse("duplicate query key '" + escape_diagnostic(nup_vuqp_key) + "'")
            end
            set nup_vuqp_seen to collections.put(nup_vuqp_seen, nup_vuqp_key, yes)
        end
        give back pairs
    end

    to sanitize_query_record_key_strict(key)
        if not is_text(key) then
            refuse("query key must be text")
        end
        if byte_length(key) is greater than NUP_MAX_COMPONENT_LENGTH then
            refuse("query key exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        if key is "" then
            give back "%"
        end
        give back hex_escape_query_key_bytes(bytes.from_text(key))
    end

    to query_record_from_pairs_escaped(pairs, escape_all_keys)
        set nup_qrfe_total to length(pairs)
        if nup_qrfe_total is 0 then
            give back entries_to_record([])
        end
        if nup_qrfe_total is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        set nup_qrfe_last_values to collections.defaultdict(nothing)
        set nup_qrfe_names to []
        set nup_qrfe_index to 0
        while nup_qrfe_index is less than nup_qrfe_total
            set nup_qrfe_pair to pairs[nup_qrfe_index]
            if escape_all_keys is yes then
                set nup_qrfe_key to sanitize_query_record_key_strict(nup_qrfe_pair[0])
            else
                set nup_qrfe_key to sanitize_query_record_key(nup_qrfe_pair[0])
            end
            if collections.get(nup_qrfe_last_values, nup_qrfe_key).value is nothing then
                append("nup_qrfe_names", nup_qrfe_key)
            end
            set nup_qrfe_last_values to collections.put(nup_qrfe_last_values, nup_qrfe_key, nup_qrfe_pair[1])
            set nup_qrfe_index to nup_qrfe_index + 1
        end
        set nup_qrfe_values to []
        for each nup_qrfe_name in nup_qrfe_names
            append("nup_qrfe_values", collections.get(nup_qrfe_last_values, nup_qrfe_name).value)
        end
        give back collections.namedtuple(nup_qrfe_names, nup_qrfe_values)
    end

    to query_pairs_unique(query)
        set nup_qpu_pairs to query_pairs(query)
        give back validate_unique_query_pairs(nup_qpu_pairs)
    end

    to query_record(query)
        give back query_record_from_pairs(query_pairs(query))
    end

    // Control/Unicode validation filter for decoded query data. query_pairs
    // keeps its historical permissive decoding contract; query_pairs_strict
    // and parse/format decoded validation refuse decoded C0, DEL, C1, and
    // Unicode line/paragraph separators plus format/bidi/noncharacters.
    // Boundary-safe validation additionally rejects decoded ASCII delimiters
    // and traversal sequences; use validate_decoded_boundary_component or
    // query_pairs_safe when values cross filename/header/HTML boundaries.
    // SAFE_BOUNDARY is NOT command/CLI safe (spaces and leading hyphens are
    // allowed); use validate_decoded_cli_safe_component or
    // query_pairs_cli_safe before passing values to command execution.
    to is_decoded_control_code_point(code_point)
        if code_point is less than 32 or code_point is 127 then
            give back yes
        end
        if code_point is greater than or equal to 128 and code_point is less than or equal to 159 then
            give back yes
        end
        if code_point is 8232 or code_point is 8233 then
            give back yes
        end
        give back no
    end

    // Strict decoded validation mirrors the dangerous format, bidi, tag,
    // whitespace, and noncharacter ranges rejected by raw URI validation while
    // still allowing ordinary printable Unicode plus space and NBSP (which are
    // intentional decoded query text).
    to is_decoded_forbidden_unicode(code_point)
        if code_point is 32 or code_point is 160 then
            give back no
        end
        if is_forbidden_code_point(code_point) then
            give back yes
        end
        give back no
    end

    to percent_decode_component_bytes(value)
        if byte_length(value) is greater than 256 then
            if regex.is_match(value, "\\A(%[0-9A-Fa-f][0-9A-Fa-f])+\\z") then
                give back bytes_text_strict(hex.decode(text.replace(value, "%", "")))
            end
            set nup_pdcb_fast_text to percent_decode_lax_ascii_text(value)
            if nup_pdcb_fast_text is not nothing then
                give back nup_pdcb_fast_text
            end
        end
        set nup_pdcb_data to bytes.from_text(value)
        set nup_pdcb_output to []
        set nup_pdcb_index to 0
        set nup_pdcb_total to length(nup_pdcb_data)
        while nup_pdcb_index is less than nup_pdcb_total
            set nup_pdcb_chunk_end to nup_pdcb_index + 65536
            if nup_pdcb_chunk_end is greater than nup_pdcb_total then
                set nup_pdcb_chunk_end to nup_pdcb_total
            end
            while nup_pdcb_index is less than nup_pdcb_chunk_end
                set nup_pdcb_byte to nup_pdcb_data[nup_pdcb_index]
                if nup_pdcb_byte is 37 then
                    if nup_pdcb_index + 2 is greater than or equal to nup_pdcb_total then
                        refuse("invalid percent-encoding at position " + to_text(nup_pdcb_index))
                    end
                    set nup_pdcb_high to hex_byte_value(nup_pdcb_data[nup_pdcb_index + 1])
                    set nup_pdcb_low to hex_byte_value(nup_pdcb_data[nup_pdcb_index + 2])
                    if nup_pdcb_high is nothing or nup_pdcb_low is nothing then
                        refuse("invalid percent-encoding at position " + to_text(nup_pdcb_index))
                    end
                    append("nup_pdcb_output", nup_pdcb_high * 16 + nup_pdcb_low)
                    set nup_pdcb_index to nup_pdcb_index + 3
                else
                    append("nup_pdcb_output", nup_pdcb_byte)
                    set nup_pdcb_index to nup_pdcb_index + 1
                end
            end
        end
        give back bytes_text_strict(nup_pdcb_output)
    end

    to percent_decode_lax_component_bytes(value)
        // Decode only well-formed %HH sequences and leave stray percent bytes
        // literal. Used on already-decoded inner layers so a literal '%' from
        // single-encoded %25 is not mistaken for a fresh malformed escape.
        if byte_length(value) is greater than 256 then
            if text.index_of(value, "%") is nothing then
                give back value
            end
            if regex.is_match(value, "\\A(%[0-9A-Fa-f][0-9A-Fa-f])+\\z") then
                set nup_pdl_fast_bytes to hex.decode(text.replace(value, "%", ""))
                give back bytes_text_strict(nup_pdl_fast_bytes)
            end
            set nup_pdl_fast_text to percent_decode_lax_ascii_text(value)
            if nup_pdl_fast_text is not nothing then
                give back nup_pdl_fast_text
            end
        end
        set nup_pdl_data to bytes.from_text(value)
        set nup_pdl_output to []
        set nup_pdl_index to 0
        set nup_pdl_total to length(nup_pdl_data)
        while nup_pdl_index is less than nup_pdl_total
            set nup_pdl_chunk_end to nup_pdl_index + 65536
            if nup_pdl_chunk_end is greater than nup_pdl_total then
                set nup_pdl_chunk_end to nup_pdl_total
            end
            while nup_pdl_index is less than nup_pdl_chunk_end
                set nup_pdl_byte to nup_pdl_data[nup_pdl_index]
                if nup_pdl_byte is 37 and nup_pdl_index + 2 is less than nup_pdl_total then
                    set nup_pdl_high to hex_byte_value(nup_pdl_data[nup_pdl_index + 1])
                    set nup_pdl_low to hex_byte_value(nup_pdl_data[nup_pdl_index + 2])
                    if nup_pdl_high is not nothing and nup_pdl_low is not nothing then
                        append("nup_pdl_output", nup_pdl_high * 16 + nup_pdl_low)
                        set nup_pdl_index to nup_pdl_index + 3
                    else
                        append("nup_pdl_output", nup_pdl_byte)
                        set nup_pdl_index to nup_pdl_index + 1
                    end
                else
                    append("nup_pdl_output", nup_pdl_byte)
                    set nup_pdl_index to nup_pdl_index + 1
                end
            end
        end
        give back bytes_text_strict(nup_pdl_output)
    end

    // Strict decoded boundary shared by parse_uri and format_uri for path,
    // fragment, and query data. Percent escapes are decoded as bytes (without
    // query '+' conversion) and any invalid UTF-8, C0/DEL/C1 control, format,
    // bidi, line-separator, or noncharacter payload is refused fail-closed.
    to validate_decoded_uri_component(value, component, has_authority)
        if not is_text(value) then
            refuse(component + " must be text")
        end
        set nup_vduc_uri_delims to no
        if component is "path" or component is "query" then
            set nup_vduc_uri_delims to yes
        end
        set nup_vduc_path_check to no
        if component is "path" then
            set nup_vduc_path_check to yes
        end
        give back decode_validate_pipeline(value, component, NUP_DECODE_MODE_URI_COMPONENT, yes, NUP_MAX_PERCENT_DECODE_PASSES, yes, nup_vduc_uri_delims, no, nup_vduc_path_check, has_authority, no, yes)
    end

    to validate_decoded_fragment_component(value)
        if not is_text(value) then
            refuse("fragment must be text")
        end
        give back decode_validate_pipeline(value, "fragment", NUP_DECODE_MODE_CONTROL_ONLY, yes, NUP_MAX_PERCENT_DECODE_PASSES, yes, no, no, no, no, no, yes)
    end

    to is_decoded_uri_forbidden_byte(byte)
        // ASCII delimiters/metacharacters unsafe in decoded URI components.
        // Apostrophe is a legal RFC 3986 sub-delim in paths; the stricter
        // query/safe-boundary checks below still reject it where needed.
        if byte is 92 or byte is 60 or byte is 62 or byte is 34 then
            give back yes
        end
        if byte is 123 or byte is 125 or byte is 124 or byte is 94 or byte is 96 then
            give back yes
        end
        give back no
    end

    to is_decoded_boundary_forbidden_byte(byte)
        // ASCII delimiters/metacharacters unsafe across filename/header/HTML
        // boundaries after decoding. This is not a CLI/command allowlist.
        if is_decoded_uri_forbidden_byte(byte) then
            give back yes
        end
        if byte is 39 then
            give back yes
        end
        if byte is 47 or byte is 59 or byte is 36 or byte is 38 then
            give back yes
        end
        if byte is 40 or byte is 41 or byte is 63 then
            give back yes
        end
        if byte is 35 or byte is 37 or byte is 58 or byte is 61 or byte is 64 then
            give back yes
        end
        give back no
    end

    to is_dot_segment_at(data, index)
        // Detect a '.' path segment bounded by separators or string ends.
        set nup_dsa_total to length(data)
        if data[index] is not 46 then
            give back no
        end
        if index is greater than 0 then
            if data[index - 1] is not 47 then
                give back no
            end
        end
        if index + 1 is less than nup_dsa_total then
            if data[index + 1] is not 47 then
                give back no
            end
        end
        give back yes
    end

    to is_double_dot_segment_at(data, index)
        // Detect a '..' path segment bounded by separators or string ends.
        set nup_dds_total to length(data)
        if data[index] is not 46 then
            give back no
        end
        if index + 1 is greater than or equal to nup_dds_total then
            give back no
        end
        if data[index + 1] is not 46 then
            give back no
        end
        // Avoid composite conditions that index past the slice: Redblue's
        // `and` is not a guaranteed short-circuit here, so bound each lookup.
        if index is greater than 0 then
            if data[index - 1] is not 47 then
                give back no
            end
        end
        if index + 2 is less than nup_dds_total then
            if data[index + 2] is not 47 then
                give back no
            end
        end
        give back yes
    end

    to validate_decoded_bytes_layer(data, component, mode, raw_has_percent, reject_invalid_utf8)
        set nup_vdbl_index to 0
        set nup_vdbl_prev_dot to no
        set nup_vdbl_total to length(data)
        if nup_vdbl_total is greater than 256 then
            // Large-input fast path: convert valid UTF-8 to host text once and
            // run exact character-class scans instead of an interpreter loop
            // per byte/codepoint across decode passes. Invalid UTF-8 falls back
            // to the byte loop so existing UTF-8 diagnostics stay unchanged.
            set nup_vdbl_fast_text to ""
            set nup_vdbl_fast_text_ok to no
            try
                set nup_vdbl_fast_text to bytes.text(data)
                set nup_vdbl_fast_text_ok to yes
            catch error of Runtime
                set nup_vdbl_fast_text_ok to no
            end
            if nup_vdbl_fast_text_ok is yes then
                set nup_vdbl_fast_has_nonascii to no
                if regex.is_match(nup_vdbl_fast_text, NUP_NON_ASCII_PATTERN) then
                    set nup_vdbl_fast_has_nonascii to yes
                end
                if mode is NUP_DECODE_MODE_URI_ASCII or mode is NUP_DECODE_MODE_CLI_SAFE then
                    if nup_vdbl_fast_has_nonascii is yes then
                        refuse("non-ASCII character in decoded " + component)
                    end
                end
                if regex.is_match(nup_vdbl_fast_text, NUP_DECODED_CONTROL_PATTERN) then
                    refuse("control character in decoded " + component)
                end
                if mode is not NUP_DECODE_MODE_URI_ASCII and mode is not NUP_DECODE_MODE_CLI_SAFE then
                    if nup_vdbl_fast_has_nonascii is yes then
                        if regex.is_match(nup_vdbl_fast_text, forbidden_decoded_unicode_pattern()) then
                            refuse("forbidden Unicode character in decoded " + component)
                        end
                    end
                end
                if mode is NUP_DECODE_MODE_CLI_SAFE then
                    if regex.is_match(nup_vdbl_fast_text, "[^A-Za-z0-9._~/" + "\\x2d]") then
                        refuse("unsafe character for CLI in decoded " + component)
                    end
                    if regex.is_match(nup_vdbl_fast_text, "(^|/)\\x2d") then
                        refuse("option-like value in decoded " + component)
                    end
                    if regex.is_match(nup_vdbl_fast_text, "(^|/)\\.\\.(/|\\z)") then
                        refuse("path traversal sequence in decoded " + component)
                    end
                    if regex.is_match(nup_vdbl_fast_text, "(^|/)\\.(/|\\z)") then
                        refuse("path traversal segment in decoded " + component)
                    end
                    give back data
                end
                if mode is NUP_DECODE_MODE_SAFE_BOUNDARY then
                    if nup_vdbl_fast_has_nonascii is yes then
                        if regex.is_match(nup_vdbl_fast_text, nfkc_compatibility_pattern()) then
                            refuse("forbidden Unicode character in decoded " + component)
                        end
                        if regex.is_match(nup_vdbl_fast_text, boundary_nonletter_nonascii_pattern()) then
                            refuse("unsafe non-ASCII character in decoded " + component)
                        end
                    end
                    if regex.is_match(nup_vdbl_fast_text, NUP_BOUNDARY_ASCII_DISALLOWED_PATTERN) then
                        refuse("unsafe decoded delimiter in decoded " + component)
                    end
                    if nup_vdbl_total is 1 then
                        if nup_vdbl_fast_text is "." then
                            refuse("path traversal segment in decoded " + component)
                        end
                    end
                    if regex.is_match(nup_vdbl_fast_text, "(^|/)\\.\\.(/|\\z)") then
                        refuse("path traversal sequence in decoded " + component)
                    end
                    if data[0] is 46 then
                        refuse("unsafe boundary leading character in decoded " + component)
                    end
                    if data[nup_vdbl_total - 1] is 46 or data[nup_vdbl_total - 1] is 32 then
                        refuse("unsafe boundary trailing character in decoded " + component)
                    end
                    if is_boundary_reserved_device_name(data) then
                        refuse("reserved device name in decoded " + component)
                    end
                    give back data
                end
                if mode is NUP_DECODE_MODE_URI_COMPONENT or mode is NUP_DECODE_MODE_URI_QUERY or mode is NUP_DECODE_MODE_URI_ASCII or (mode is NUP_DECODE_MODE_CONTROL_ONLY and component is "fragment") then
                    if regex.is_match(nup_vdbl_fast_text, decoded_forbidden_ascii_pattern(mode, component)) then
                        refuse("unsafe decoded delimiter in decoded " + component)
                    end
                    if component is not "fragment" then
                        if raw_has_percent is yes and (mode is NUP_DECODE_MODE_URI_COMPONENT or mode is NUP_DECODE_MODE_URI_QUERY or mode is NUP_DECODE_MODE_URI_ASCII) then
                            if component is "path" then
                                if regex.is_match(nup_vdbl_fast_text, "(^|/)\\.\\.(/|\\z)") then
                                    refuse("path traversal sequence in decoded " + component)
                                end
                            else
                                if text.index_of(nup_vdbl_fast_text, "..") is not nothing then
                                    refuse("path traversal sequence in decoded " + component)
                                end
                            end
                        end
                    end
                end
                give back data
            end
        end
        while nup_vdbl_index is less than nup_vdbl_total
            set nup_vdbl_chunk_end to nup_vdbl_index + 65536
            if nup_vdbl_chunk_end is greater than nup_vdbl_total then
                set nup_vdbl_chunk_end to nup_vdbl_total
            end
            while nup_vdbl_index is less than nup_vdbl_total and nup_vdbl_index is less than nup_vdbl_chunk_end
                set nup_vdbl_byte to data[nup_vdbl_index]
                if nup_vdbl_byte is less than 128 then
                    if nup_vdbl_byte is less than 32 or nup_vdbl_byte is 127 then
                        refuse("control character in decoded " + component)
                    end
                    if mode is NUP_DECODE_MODE_URI_COMPONENT or mode is NUP_DECODE_MODE_URI_QUERY or mode is NUP_DECODE_MODE_URI_ASCII or (mode is NUP_DECODE_MODE_CONTROL_ONLY and component is "fragment") then
                        // '/' is not forbidden in URI data: encoded slashes (%2F)
                        // are valid path/query bytes and existing behavior keeps
                        // them encoded during normalization.
                        if is_decoded_uri_forbidden_byte(nup_vdbl_byte) then
                            refuse("unsafe decoded delimiter in " + component)
                        end
                        if component is not "fragment" then
                            if mode is NUP_DECODE_MODE_URI_QUERY and nup_vdbl_byte is 39 then
                                refuse("unsafe decoded delimiter in " + component)
                            end
                            // Decoded '#'/'@' in credentials can smuggle a fragment or
                            // authority boundary through a downstream decode, so they
                            // are refused for userinfo/username/password on every layer.
                            if component is "userinfo" or component is "username" or component is "password" then
                                if nup_vdbl_byte is 35 or nup_vdbl_byte is 64 then
                                    refuse("unsafe decoded delimiter in " + component)
                                end
                            end
                            // Encoded traversal smuggling: reject dot-dot when the
                            // original component contained percent-encoding, so
                            // literal relative references like "../a" remain
                            // parseable but encoded/double-encoded traversal is
                            // blocked. Path checks are segment-bounded so benign
                            // names such as "a..b" or "file..name" are not refused;
                            // query/userinfo keep the stricter any-dot-dot policy.
                            if raw_has_percent is yes then
                                if component is "path" then
                                    if nup_vdbl_byte is 46 then
                                        if is_double_dot_segment_at(data, nup_vdbl_index) then
                                            refuse("path traversal sequence in decoded " + component)
                                        end
                                    end
                                    set nup_vdbl_prev_dot to no
                                else
                                    if nup_vdbl_byte is 46 then
                                        if nup_vdbl_prev_dot then
                                            refuse("path traversal sequence in decoded " + component)
                                        end
                                        set nup_vdbl_prev_dot to yes
                                    else
                                        set nup_vdbl_prev_dot to no
                                    end
                                end
                            else
                                set nup_vdbl_prev_dot to no
                            end
                        end
                    end
                    if mode is NUP_DECODE_MODE_SAFE_BOUNDARY then
                        if not is_boundary_allowed_byte(nup_vdbl_byte) then
                            refuse("unsafe decoded delimiter in " + component)
                        end
                        if nup_vdbl_byte is 46 then
                            if nup_vdbl_total is 1 then
                                refuse("path traversal segment in decoded " + component)
                            end
                            if is_double_dot_segment_at(data, nup_vdbl_index) then
                                refuse("path traversal sequence in decoded " + component)
                            end
                        end
                    end
                    if mode is NUP_DECODE_MODE_CLI_SAFE then
                        if not is_cli_safe_byte(nup_vdbl_byte) then
                            refuse("unsafe character for CLI in " + component)
                        end
                        if nup_vdbl_byte is 45 then
                            if nup_vdbl_index is 0 then
                                refuse("option-like value in " + component)
                            end
                            if data[nup_vdbl_index - 1] is 47 then
                                refuse("option-like value in " + component)
                            end
                        end
                        if nup_vdbl_byte is 46 then
                            if is_double_dot_segment_at(data, nup_vdbl_index) then
                                refuse("path traversal sequence in decoded " + component)
                            end
                            if is_dot_segment_at(data, nup_vdbl_index) then
                                refuse("path traversal segment in decoded " + component)
                            end
                        end
                    end
                    set nup_vdbl_index to nup_vdbl_index + 1
                else
                    set nup_vdbl_prev_dot to no
                    if mode is NUP_DECODE_MODE_URI_ASCII or mode is NUP_DECODE_MODE_CLI_SAFE then
                        refuse("non-ASCII character in decoded " + component)
                    end
                    // Invalid UTF-8 escapes fail closed unconditionally at every
                    // decode depth. Do not wrap utf8_code_point_at in a broad
                    // catch: refuse() itself raises a Runtime failure that must
                    // propagate instead of being swallowed as invalid UTF-8.
                    set nup_vdbl_cp to utf8_code_point_at(data, nup_vdbl_index)
                    if is_decoded_control_code_point(nup_vdbl_cp[0]) then
                        refuse("control character in decoded " + component)
                    end
                    if is_decoded_forbidden_unicode(nup_vdbl_cp[0]) then
                        refuse("forbidden Unicode character in decoded " + component)
                    end
                    if mode is NUP_DECODE_MODE_SAFE_BOUNDARY then
                        // NFKC compatibility decompositions stay rejected at
                        // the boundary layer even though the general decoded
                        // filter keeps them legal for strict query text.
                        if is_nfkc_compatibility_code_point(nup_vdbl_cp[0]) then
                            refuse("forbidden Unicode character in decoded " + component)
                        end
                        if not is_boundary_unicode_letter_code_point(nup_vdbl_cp[0]) then
                            refuse("unsafe non-ASCII character in decoded " + component)
                        end
                    end
                    set nup_vdbl_index to nup_vdbl_cp[1]
                end
            end
        end
        if mode is NUP_DECODE_MODE_SAFE_BOUNDARY then
            if nup_vdbl_total is greater than 0 then
                if data[0] is 46 then
                    refuse("unsafe boundary leading character in decoded " + component)
                end
                if data[nup_vdbl_total - 1] is 46 or data[nup_vdbl_total - 1] is 32 then
                    // Windows strips trailing spaces and then trailing dots, so
                    // any trailing run of either aliases another on-disk name.
                    refuse("unsafe boundary trailing character in decoded " + component)
                end
                if is_boundary_reserved_device_name(data) then
                    refuse("reserved device name in decoded " + component)
                end
            end
        end
        give back data
    end

    to bytes_has_encoded_dot_or_slash(data)
        // Detect %2e/%2E (dot) or %2f/%2F (slash) anywhere in this layer so
        // traversal checks trigger on the decoded layer that produced them,
        // not on unrelated escapes elsewhere in the component.
        set nup_bhed_total to length(data)
        if nup_bhed_total is greater than 256 then
            set nup_bhed_text to ""
            set nup_bhed_text_ok to no
            try
                set nup_bhed_text to bytes.text(data)
                set nup_bhed_text_ok to yes
            catch error of Runtime
                set nup_bhed_text_ok to no
            end
            if nup_bhed_text_ok is yes then
                if regex.is_match(nup_bhed_text, "%2[eEfF]") then
                    give back yes
                end
                give back no
            end
        end
        set nup_bhed_index to 0
        while nup_bhed_index + 2 is less than nup_bhed_total
            set nup_bhed_chunk_end to nup_bhed_index + 65536
            if nup_bhed_chunk_end is greater than nup_bhed_total then
                set nup_bhed_chunk_end to nup_bhed_total
            end
            while nup_bhed_index + 2 is less than nup_bhed_total and nup_bhed_index is less than nup_bhed_chunk_end
                if data[nup_bhed_index] is 37 and data[nup_bhed_index + 1] is 50 then
                    set nup_bhed_third to data[nup_bhed_index + 2]
                    if nup_bhed_third is 101 or nup_bhed_third is 69 or nup_bhed_third is 102 or nup_bhed_third is 70 then
                        give back yes
                    end
                end
                set nup_bhed_index to nup_bhed_index + 1
            end
        end
        give back no
    end

    to validate_recursive_decoded_bytes_bounded(value, component, mode, reject_invalid_utf8, max_passes)
        give back decode_validate_pipeline(value, component, mode, reject_invalid_utf8, max_passes, no, no, no, no, no, no, yes)
    end

    to validate_recursive_decoded_bytes(value, component, mode, reject_invalid_utf8)
        give back validate_recursive_decoded_bytes_bounded(value, component, mode, reject_invalid_utf8, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to is_uri_ascii_component_label(component)
        if component is "username" or component is "userinfo" or component is "password" then
            give back yes
        end
        if component is "path" or component is "query" or component is "fragment" then
            give back yes
        end
        give back no
    end

    to validate_uri_ascii_component_impl_ex(value, component, has_authority, strict_fragment)
        if not is_text(component) then
            refuse("component label must be text")
        end
        set nup_vuac_label to escape_diagnostic(component)
        if is_uri_ascii_component_label(component) is no then
            refuse("unknown component label '" + nup_vuac_label + "'")
        end
        if not is_text(value) then
            refuse(nup_vuac_label + " must be text")
        end
        if byte_length(value) is greater than NUP_MAX_COMPONENT_LENGTH then
            refuse(nup_vuac_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        validate_percent_encoding(value, nup_vuac_label)
        // Component-specific raw grammar runs identically at every input
        // length (including <=256 bytes) before the decoded pipeline.
        set nup_vuac_data to bytes.from_text(value)
        set nup_vuac_index to 0
        set nup_vuac_total to length(nup_vuac_data)
        while nup_vuac_index is less than nup_vuac_total
            set nup_vuac_chunk_end to nup_vuac_index + 65536
            if nup_vuac_chunk_end is greater than nup_vuac_total then
                set nup_vuac_chunk_end to nup_vuac_total
            end
            while nup_vuac_index is less than nup_vuac_chunk_end
                set nup_vuac_byte to nup_vuac_data[nup_vuac_index]
                if nup_vuac_byte is 37 then
                    if nup_vuac_index + 2 is greater than or equal to nup_vuac_total then
                        refuse("invalid percent-encoding in " + nup_vuac_label)
                    end
                    set nup_vuac_index to nup_vuac_index + 3
                else if nup_vuac_byte is greater than or equal to 128 then
                    refuse("non-ASCII character in " + nup_vuac_label)
                else if is_uri_ascii_raw_byte(nup_vuac_byte, nup_vuac_label) then
                    set nup_vuac_index to nup_vuac_index + 1
                else
                    refuse("invalid ASCII character in " + nup_vuac_label)
                end
            end
        end
        set nup_vuac_uri_delims to no
        if component is "path" or component is "query" then
            set nup_vuac_uri_delims to yes
        end
        set nup_vuac_path_check to no
        if component is "path" then
            set nup_vuac_path_check to yes
        end
        set nup_vuac_strict_frag to no
        if component is "fragment" and strict_fragment is yes then
            set nup_vuac_strict_frag to yes
        end
        set nup_vuac_credential_check to no
        set nup_vuac_allow_colon to yes
        if component is "username" or component is "userinfo" or component is "password" then
            set nup_vuac_credential_check to yes
        end
        if component is "username" then
            set nup_vuac_allow_colon to no
        end
        give back decode_validate_pipeline(value, nup_vuac_label, NUP_DECODE_MODE_URI_ASCII, yes, NUP_MAX_PERCENT_DECODE_PASSES, no, nup_vuac_uri_delims, nup_vuac_strict_frag, nup_vuac_path_check, has_authority, nup_vuac_credential_check, nup_vuac_allow_colon)
    end

    to validate_uri_ascii_component_impl(value, component, has_authority)
        give back validate_uri_ascii_component_impl_ex(value, component, has_authority, no)
    end

    to validate_uri_ascii_component(value, component)
        set nup_vuac_strict_fragment to no
        if component is "fragment" then
            // Exported fragment validation must match strict parse_uri_strict
            // policy and reject encoded '#' (%23 / %2523) at every layer.
            set nup_vuac_strict_fragment to yes
        end
        set nup_vuac_exported to validate_uri_ascii_component_impl_ex(value, component, no, nup_vuac_strict_fragment)
        if component is "path" then
            // Exported standalone path validation has no authority context, so
            // reject paths whose dot-segment-normalized form would become an
            // authority introducer or absolute scheme downstream.
            if path_would_be_ambiguous(nup_vuac_exported, no, no) then
                refuse("path would become ambiguous after dot-segment normalization")
            end
        end
        give back nup_vuac_exported
    end

    to validate_decoded_boundary_component_bounded(value, component, max_passes)
        if not is_text(component) then
            refuse("component label must be text")
        end
        set nup_vdbc_label to escape_diagnostic(component)
        if not is_text(value) then
            refuse(nup_vdbc_label + " must be text")
        end
        if byte_length(value) is greater than NUP_MAX_COMPONENT_LENGTH then
            refuse(nup_vdbc_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        give back validate_recursive_decoded_bytes_bounded(value, nup_vdbc_label, NUP_DECODE_MODE_SAFE_BOUNDARY, yes, max_passes)
    end

    to validate_decoded_boundary_component(value, component)
        give back validate_decoded_boundary_component_bounded(value, component, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to validate_decoded_cli_safe_component_bounded(value, component, max_passes)
        if not is_text(component) then
            refuse("component label must be text")
        end
        set nup_vdcls_label to escape_diagnostic(component)
        if not is_text(value) then
            refuse(nup_vdcls_label + " must be text")
        end
        if byte_length(value) is greater than NUP_MAX_COMPONENT_LENGTH then
            refuse(nup_vdcls_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        give back validate_recursive_decoded_bytes_bounded(value, nup_vdcls_label, NUP_DECODE_MODE_CLI_SAFE, yes, max_passes)
    end

    to validate_decoded_cli_safe_component(value, component)
        give back validate_decoded_cli_safe_component_bounded(value, component, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to query_pairs_cli_safe(query)
        set nup_qpcs_pairs to query_pairs(query)
        // query_pairs already performed the first raw percent-decode layer, so
        // pair validation continues with one fewer remaining decode pass.
        for each nup_qpcs_pair in nup_qpcs_pairs
            validate_decoded_cli_safe_component_bounded(nup_qpcs_pair[0], "query name", NUP_MAX_PERCENT_DECODE_PASSES - 1)
            validate_decoded_cli_safe_component_bounded(nup_qpcs_pair[1], "query value", NUP_MAX_PERCENT_DECODE_PASSES - 1)
        end
        give back nup_qpcs_pairs
    end

    to validate_decoded_query_pairs_boundary(pairs)
        for each nup_vdqpb_pair in pairs
            validate_decoded_boundary_component_bounded(nup_vdqpb_pair[0], "query name", NUP_MAX_PERCENT_DECODE_PASSES - 1)
            validate_decoded_boundary_component_bounded(nup_vdqpb_pair[1], "query value", NUP_MAX_PERCENT_DECODE_PASSES - 1)
        end
        give back pairs
    end

    to validate_decoded_query_pairs_uri(pairs)
        for each nup_vdqpu_pair in pairs
            if not is_text(nup_vdqpu_pair[0]) then
                refuse("query name must be text")
            end
            validate_recursive_decoded_bytes_bounded(nup_vdqpu_pair[0], "query name", NUP_DECODE_MODE_URI_QUERY, yes, NUP_MAX_PERCENT_DECODE_PASSES - 1)
            if not is_text(nup_vdqpu_pair[1]) then
                refuse("query value must be text")
            end
            validate_recursive_decoded_bytes_bounded(nup_vdqpu_pair[1], "query value", NUP_DECODE_MODE_URI_QUERY, yes, NUP_MAX_PERCENT_DECODE_PASSES - 1)
        end
        give back pairs
    end

    to validate_decoded_query_component_bounded(value, component, max_passes)
        if not is_text(component) then
            refuse("component label must be text")
        end
        set nup_dqc_label to escape_diagnostic(component)
        if not is_text(value) then
            refuse(nup_dqc_label + " must be text")
        end
        if byte_length(value) is greater than NUP_MAX_COMPONENT_LENGTH then
            refuse(nup_dqc_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        // Recursive control/Unicode validation runs in one linear traversal
        // over decoded layers instead of re-entering recursion per layer.
        give back decode_validate_pipeline(value, nup_dqc_label, NUP_DECODE_MODE_CONTROL_ONLY, yes, max_passes, no, no, no, no, no, no, yes)
    end

    to validate_decoded_query_component(value, component)
        give back validate_decoded_query_component_bounded(value, component, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to query_pairs_boundary(query)
        set nup_qpb_pairs to query_pairs(query)
        give back validate_decoded_query_pairs_boundary(nup_qpb_pairs)
    end

    to validate_recursively_decoded_text(value, component)
        // Pair values arrive one layer already decoded by query_pairs, so the
        // remaining budget shares the same 8-pass total nesting ceiling.
        give back validate_decoded_query_component_bounded(value, component, NUP_MAX_PERCENT_DECODE_PASSES - 1)
    end

    to validate_decoded_query_pairs(pairs)
        for each nup_vdqp_pair in pairs
            validate_recursively_decoded_text(nup_vdqp_pair[0], "query name")
            validate_recursively_decoded_text(nup_vdqp_pair[1], "query value")
        end
        give back pairs
    end

    to query_record_strict(query)
        set nup_qrs_pairs to query_pairs(query)
        validate_unique_query_pairs(nup_qrs_pairs)
        validate_decoded_query_pairs(nup_qrs_pairs)
        give back query_record_from_pairs_escaped(nup_qrs_pairs, yes)
    end

    to query_pairs_strict(query)
        set nup_qps_pairs to query_pairs(query)
        // Strict query validation is the recursive control/Unicode filter.
        // Delimiter and traversal boundaries live in query_pairs_safe.
        give back validate_decoded_query_pairs(nup_qps_pairs)
    end

    to query_pairs_safe(query)
        set nup_qpsafe_pairs to query_pairs(query)
        give back validate_decoded_query_pairs_boundary(nup_qpsafe_pairs)
    end

    to format_uri_impl(parts, revalidate, allow_ambiguous_path)
        if not is_record(parts) then
            refuse("format_uri expects a URI record")
        end

        set nup_fmt_scheme to require_text_field(parts.scheme, "scheme")
        set nup_fmt_authority to require_text_field(parts.authority, "authority")
        set nup_fmt_userinfo to require_text_field(parts.userinfo, "userinfo")
        set nup_fmt_username to require_text_field(parts.username, "username")
        set nup_fmt_password to require_text_field(parts.password, "password")
        set nup_fmt_host to require_text_field(parts.host, "host")
        set nup_fmt_port to parts.port
        set nup_fmt_path to require_text_field(parts.path, "path")
        set nup_fmt_query to require_text_field(parts.query, "query")
        set nup_fmt_fragment to require_text_field(parts.fragment, "fragment")

        set nup_fmt_output to ""

        validate_credential_consistency(nup_fmt_userinfo, nup_fmt_username, nup_fmt_password)
        if nup_fmt_scheme is not nothing then
            if byte_length(nup_fmt_scheme) is greater than NUP_MAX_URI_LENGTH then
                refuse("scheme exceeds maximum length")
            end
        end
        if nup_fmt_authority is not nothing then
            if byte_length(nup_fmt_authority) is greater than NUP_MAX_URI_LENGTH then
                refuse("authority exceeds maximum length")
            end
        end
        if nup_fmt_userinfo is not nothing then
            if byte_length(nup_fmt_userinfo) is greater than NUP_MAX_URI_LENGTH then
                refuse("userinfo exceeds maximum length")
            end
        end
        if nup_fmt_username is not nothing then
            if byte_length(nup_fmt_username) is greater than NUP_MAX_URI_LENGTH then
                refuse("username exceeds maximum length")
            end
        end
        if nup_fmt_password is not nothing then
            if byte_length(nup_fmt_password) is greater than NUP_MAX_URI_LENGTH then
                refuse("password exceeds maximum length")
            end
        end
        if nup_fmt_host is not nothing then
            if byte_length(nup_fmt_host) is greater than NUP_MAX_URI_LENGTH then
                refuse("host exceeds maximum length")
            end
        end
        if nup_fmt_port is not nothing then
            if is_text(nup_fmt_port) then
                if byte_length(nup_fmt_port) is greater than NUP_MAX_URI_LENGTH then
                    refuse("port exceeds maximum length")
                end
            end
        end
        if nup_fmt_path is not nothing then
            if byte_length(nup_fmt_path) is greater than NUP_MAX_URI_LENGTH then
                refuse("path exceeds maximum length")
            end
        end
        if nup_fmt_fragment is not nothing then
            if byte_length(nup_fmt_fragment) is greater than NUP_MAX_URI_LENGTH then
                refuse("fragment exceeds maximum length")
            end
        end

        if nup_fmt_password is not nothing and nup_fmt_username is nothing then
            refuse("password requires a username")
        end

        set nup_fmt_has_scheme to no
        if nup_fmt_scheme is not nothing and nup_fmt_scheme is not "" then
            if not is_scheme(nup_fmt_scheme) then
                refuse("invalid scheme '" + escape_diagnostic(nup_fmt_scheme) + "'")
            end
            set nup_fmt_has_scheme to yes
            set nup_fmt_output to nup_fmt_output + lowercase(nup_fmt_scheme) + ":"
        end

        set nup_fmt_has_authority_parts to no
        if nup_fmt_username is not nothing or nup_fmt_userinfo is not nothing or nup_fmt_host is not nothing or nup_fmt_port is not nothing then
            set nup_fmt_has_authority_parts to yes
        end
        set nup_fmt_has_authority to nup_fmt_authority is not nothing or nup_fmt_has_authority_parts
        set nup_fmt_scheme_lower to nothing
        set nup_fmt_scheme_authority_parts to nothing
        if nup_fmt_has_scheme then
            set nup_fmt_scheme_lower to lowercase(nup_fmt_scheme)
        end
        if nup_fmt_scheme_lower is not nothing and is_authority_requiring_scheme(nup_fmt_scheme_lower) then
            if nup_fmt_has_authority is no then
                refuse("scheme '" + nup_fmt_scheme_lower + "' requires an authority")
            end
            if nup_fmt_has_authority_parts is yes then
                if nup_fmt_host is nothing or nup_fmt_host is "" then
                    refuse("scheme '" + nup_fmt_scheme_lower + "' requires a non-empty host")
                end
            else
                set nup_fmt_scheme_authority_parts to parse_authority(nup_fmt_authority)
                if nup_fmt_scheme_authority_parts.host is nothing or nup_fmt_scheme_authority_parts.host is "" then
                    refuse("scheme '" + nup_fmt_scheme_lower + "' requires a non-empty host")
                end
            end
        end

        if nup_fmt_has_authority then
            set nup_fmt_output to nup_fmt_output + "//"
            if nup_fmt_has_authority_parts is no then
                set nup_fmt_output to nup_fmt_output + canonical_authority(nup_fmt_authority)
            else
                set nup_fmt_component_authority to canonical_component_authority(nup_fmt_userinfo, nup_fmt_username, nup_fmt_password, nup_fmt_host, nup_fmt_port)
                if nup_fmt_authority is not nothing then
                    set nup_fmt_authority_canonical to canonical_authority(nup_fmt_authority)
                    set nup_fmt_has_credentials to no
                    if nup_fmt_userinfo is not nothing or nup_fmt_username is not nothing or nup_fmt_password is not nothing or text.index_of(nup_fmt_authority, "@") is not nothing then
                        set nup_fmt_has_credentials to yes
                    end
                    if nup_fmt_has_credentials is yes then
                        if constant_time_text_equal(nup_fmt_authority_canonical, nup_fmt_component_authority) is no then
                            refuse("authority conflicts with component fields")
                        end
                    else if nup_fmt_authority_canonical is not nup_fmt_component_authority then
                        refuse("authority conflicts with component fields")
                    end
                end
                set nup_fmt_output to nup_fmt_output + nup_fmt_component_authority
            end
        end

        if nup_fmt_path is not nothing then
            set nup_fmt_effective_authority to no
            if nup_fmt_has_authority is yes then
                if nup_fmt_has_authority_parts is yes then
                    if nup_fmt_host is not nothing and nup_fmt_host is not "" then
                        set nup_fmt_effective_authority to yes
                    end
                else if nup_fmt_authority is not nothing then
                    set nup_fmt_authority_check to parse_authority(nup_fmt_authority)
                    if nup_fmt_authority_check.host is not nothing and nup_fmt_authority_check.host is not "" then
                        set nup_fmt_effective_authority to yes
                    end
                end
            end
            if nup_fmt_effective_authority is no then
                if path_would_be_ambiguous(nup_fmt_path, nup_fmt_has_scheme, no) then
                    if allow_ambiguous_path is no then
                        refuse("path would become ambiguous after dot-segment normalization")
                    end
                end
            end
            set nup_fmt_path_text to nup_fmt_path
            if revalidate is yes then
                validate_decoded_uri_component(nup_fmt_path_text, "path", nup_fmt_effective_authority)
            end
            if text.index_of(nup_fmt_path_text, "?") is not nothing then
                refuse("invalid character in path")
            end
            if nup_fmt_has_authority then
                if nup_fmt_path_text is not "" and not starts_with(nup_fmt_path_text, "/") then
                    refuse("a URI with an authority must have an empty or absolute path")
                end
                if starts_with(nup_fmt_path_text, "//") then
                    if nup_fmt_has_authority_parts is yes then
                        if nup_fmt_host is nothing or nup_fmt_host is "" then
                            refuse("an empty authority cannot have a path beginning with '//'")
                        end
                    else
                        if nup_fmt_authority is not nothing then
                            set nup_fmt_path_authority_parts to parse_authority(nup_fmt_authority)
                            if nup_fmt_path_authority_parts.host is "" then
                                refuse("an empty authority cannot have a path beginning with '//'")
                            end
                        end
                    end
                end
            end
            set nup_fmt_output to nup_fmt_output + nup_fmt_path_text
        end

        if nup_fmt_query is not nothing then
            set nup_fmt_query_text to nup_fmt_query
            if revalidate is yes then
                validate_query_structure(nup_fmt_query_text)
                validate_decoded_uri_component(nup_fmt_query_text, "query", nup_fmt_has_authority)
                validate_decoded_query_pairs_uri(query_pairs_from_prevalidated_text(nup_fmt_query_text))
            end
            set nup_fmt_output to nup_fmt_output + "?" + nup_fmt_query_text
        end

        if nup_fmt_fragment is not nothing then
            set nup_fmt_fragment_text to nup_fmt_fragment
            if revalidate is yes then
                validate_decoded_fragment_component(nup_fmt_fragment_text)
            end
            set nup_fmt_output to nup_fmt_output + "#" + nup_fmt_fragment_text
        end

        if byte_length(nup_fmt_output) is greater than NUP_MAX_URI_LENGTH then
            refuse("formatted URI exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end
        give back nup_fmt_output
    end

    to format_uri(parts)
        give back format_uri_impl(parts, yes, no)
    end

    to parse_uri_impl(raw, strict_ascii, normalize_dots, canonicalize_authority, reject_duplicate_keys, reject_empty_port, escape_all_keys, allow_ambiguous_path, build_href)
        if not is_text(raw) then
            refuse("parse_uri expects a text URI")
        end
        if byte_length(raw) is greater than NUP_MAX_URI_LENGTH then
            refuse("URI exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end

        // Intentional compatibility choice: surrounding ASCII whitespace
        // (space, tab, CR, LF) is trimmed in default mode; strict mode fails
        // closed instead so a request-smuggling-shaped trailing CRLF is never
        // silently normalized away. Interior and non-ASCII boundary
        // whitespace remains rejected in every mode.
        set nup_parse_text to trim_ascii(raw)
        if strict_ascii is yes and has_ascii_boundary_space(raw) then
            refuse("surrounding whitespace is not allowed in strict mode")
        end
        if strict_ascii is yes then
            if regex.is_match(nup_parse_text, "[^\\x00-\\x7F]") then
                refuse("non-ASCII character in URI")
            end
        end

        set nup_parse_fragment to nothing
        set nup_parse_hash_at to text.index_of(nup_parse_text, "#")
        if nup_parse_hash_at is not nothing then
            set nup_parse_fragment to text.slice(nup_parse_text, nup_parse_hash_at + 1, length(nup_parse_text) - nup_parse_hash_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_hash_at)
        end
        if nup_parse_fragment is not nothing then
            if strict_ascii is yes then
                validate_uri_ascii_component_impl_ex(nup_parse_fragment, "fragment", no, yes)
            else
                validate_decoded_fragment_component(nup_parse_fragment)
            end
        end

        set nup_parse_query to nothing
        set nup_parse_question_at to text.index_of(nup_parse_text, "?")
        if nup_parse_question_at is not nothing then
            set nup_parse_query to text.slice(nup_parse_text, nup_parse_question_at + 1, length(nup_parse_text) - nup_parse_question_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_question_at)
        end

        set nup_parse_scheme to nothing
        set nup_parse_colon_at to text.index_of(nup_parse_text, ":")
        if nup_parse_colon_at is not nothing then
            set nup_parse_possible_scheme to text.slice(nup_parse_text, 0, nup_parse_colon_at)
            if is_scheme(nup_parse_possible_scheme) then
                set nup_parse_scheme to lowercase(nup_parse_possible_scheme)
                set nup_parse_text to text.slice(nup_parse_text, nup_parse_colon_at + 1, length(nup_parse_text) - nup_parse_colon_at - 1)
            end
        end

        set nup_parse_authority to nothing
        set nup_parse_canonical_authority to nothing
        set nup_parse_userinfo to nothing
        set nup_parse_username to nothing
        set nup_parse_password to nothing
        set nup_parse_host to nothing
        set nup_parse_port to nothing

        if starts_with(nup_parse_text, "//") then
            set nup_parse_after to text.slice(nup_parse_text, 2, length(nup_parse_text) - 2)
            set nup_parse_slash_at to text.index_of(nup_parse_after, "/")
            if nup_parse_slash_at is nothing then
                set nup_parse_authority to nup_parse_after
                set nup_parse_text to ""
            else
                set nup_parse_authority to text.slice(nup_parse_after, 0, nup_parse_slash_at)
                set nup_parse_text to text.slice(nup_parse_after, nup_parse_slash_at, length(nup_parse_after) - nup_parse_slash_at)
            end
            if reject_empty_port is yes and nup_parse_authority is not "" then
                if text.slice(nup_parse_authority, length(nup_parse_authority) - 1, 1) is ":" then
                    refuse("invalid port ''")
                end
            end
            set nup_parse_authority_parts to parse_authority(nup_parse_authority)
            set nup_parse_canonical_authority to canonical_authority(nup_parse_authority)
            if canonicalize_authority is yes then
                set nup_parse_authority to nup_parse_canonical_authority
            end
            set nup_parse_userinfo to nup_parse_authority_parts.userinfo
            set nup_parse_username to nup_parse_authority_parts.username
            set nup_parse_password to nup_parse_authority_parts.password
            set nup_parse_host to nup_parse_authority_parts.host
            set nup_parse_port to nup_parse_authority_parts.port
        end
        if nup_parse_userinfo is not nothing then
            validate_serialized_userinfo(nup_parse_userinfo, "userinfo", yes)
        end
        if nup_parse_username is not nothing then
            validate_serialized_userinfo(nup_parse_username, "username", no)
        end
        if nup_parse_password is not nothing then
            validate_serialized_userinfo(nup_parse_password, "password", yes)
        end
        if strict_ascii is yes then
            if nup_parse_userinfo is not nothing then
                validate_uri_ascii_component(nup_parse_userinfo, "userinfo")
            end
            if nup_parse_username is not nothing then
                validate_uri_ascii_component(nup_parse_username, "username")
            end
            if nup_parse_password is not nothing then
                validate_uri_ascii_component(nup_parse_password, "password")
            end
        end

        set nup_parse_has_authority to no
        if nup_parse_authority is not nothing and nup_parse_host is not nothing and nup_parse_host is not "" then
            set nup_parse_has_authority to yes
        end
        if strict_ascii is yes then
            validate_uri_ascii_component_impl(nup_parse_text, "path", nup_parse_has_authority)
        else
            validate_decoded_uri_component(nup_parse_text, "path", nup_parse_has_authority)
        end
        set nup_parse_path to nup_parse_text
        if nup_parse_authority is not nothing then
            if nup_parse_path is not "" and not starts_with(nup_parse_path, "/") then
                refuse("a URI with an authority must have an empty or absolute path")
            end
            if nup_parse_authority is "" and starts_with(nup_parse_path, "//") then
                refuse("an empty authority cannot have a path beginning with '//'")
            end
        end
        if nup_parse_authority is nothing and starts_with(nup_parse_path, "//") then
            refuse("a URI without an authority cannot start its path with '//'")
        end
        if allow_ambiguous_path is no then
            if path_would_be_ambiguous(nup_parse_path, nup_parse_scheme is not nothing, nup_parse_has_authority) then
                refuse("path would become ambiguous after dot-segment normalization")
            end
        end
        if nup_parse_scheme is not nothing and is_authority_requiring_scheme(nup_parse_scheme) then
            if nup_parse_authority is nothing then
                refuse("scheme '" + nup_parse_scheme + "' requires an authority")
            end
            if nup_parse_host is nothing or nup_parse_host is "" then
                refuse("scheme '" + nup_parse_scheme + "' requires a non-empty host")
            end
        end
        if normalize_dots is yes then
            set nup_parse_path_absolute to starts_with(nup_parse_path, "/")
            set nup_parse_path_relative to no
            if nup_parse_scheme is nothing and nup_parse_authority is nothing then
                if nup_parse_path_absolute is no then
                    set nup_parse_path_relative to yes
                end
            end
            set nup_parse_path to normalize_path(nup_parse_path, nup_parse_path_relative, nup_parse_path_absolute, nup_parse_authority is not nothing)
        end
        if nup_parse_query is nothing then
            set nup_parse_pairs to []
            set nup_parse_params to entries_to_record([])
        else
            if strict_ascii is yes then
                validate_uri_ascii_component(nup_parse_query, "query")
            else
                validate_decoded_uri_component(nup_parse_query, "query", nup_parse_authority is not nothing)
            end
            validate_query_structure(nup_parse_query)
            set nup_parse_pairs to query_pairs_from_prevalidated_text(nup_parse_query)
            validate_decoded_query_pairs_uri(nup_parse_pairs)
            if reject_duplicate_keys is yes then
                validate_unique_query_pairs(nup_parse_pairs)
            end
            set nup_parse_params to query_record_from_pairs_escaped(nup_parse_pairs, escape_all_keys)
        end

        // Explicit path exposure: `path` remains the raw (optionally
        // dot-normalized in strict mode) component, `normalized_path` always
        // applies RFC 3986 dot-segment removal, and `decoded_path` applies one
        // bounded percent-decode layer. Neither derived field is a filesystem
        // or authorization decision; callers that cross such a boundary must
        // use the decoded boundary helpers.
        set nup_parse_normalized_path to nothing
        set nup_parse_decoded_path to nothing
        if nup_parse_path is not nothing then
            set nup_parse_normalized_path to rfc_remove_dot_segments(nup_parse_path)
            if text.index_of(nup_parse_path, "%") is nothing then
                set nup_parse_decoded_path to nup_parse_path
            else
                set nup_parse_decoded_path to percent_decode_lax_component_bytes(nup_parse_path)
            end
        end

        set nup_parse_result to {
            scheme: nup_parse_scheme,
            authority: nup_parse_authority,
            canonical_authority: nup_parse_canonical_authority,
            userinfo: nup_parse_userinfo,
            username: nup_parse_username,
            password: nup_parse_password,
            host: nup_parse_host,
            port: nup_parse_port,
            path: nup_parse_path,
            normalized_path: nup_parse_normalized_path,
            decoded_path: nup_parse_decoded_path,
            query: nup_parse_query,
            fragment: nup_parse_fragment,
            query_params: nup_parse_params,
            query_pairs: nup_parse_pairs,
            href: ""
        }
        // Internal callers (normalize_uri/join_uri) only consume the parsed
        // fields and build their own formatted output, so they skip the
        // otherwise discarded href formatting pass.
        if build_href is yes then
            set nup_parse_result.href to format_uri_impl(nup_parse_result, no, allow_ambiguous_path)
        end
        give back nup_parse_result
    end

    to parse_uri(raw)
        give back parse_uri_impl(raw, no, no, no, no, no, no, no, yes)
    end

    to parse_uri_strict(raw)
        give back parse_uri_impl(raw, yes, yes, yes, yes, yes, yes, no, yes)
    end

    to parse_uri_ascii(raw)
        give back parse_uri_impl(raw, yes, yes, yes, yes, yes, yes, no, yes)
    end

    to default_port(scheme)
        if scheme is "http" or scheme is "ws" then
            give back 80
        end
        if scheme is "https" or scheme is "wss" then
            give back 443
        end
        if scheme is "ftp" then
            give back 21
        end
        give back nothing
    end

    to normalize_uri(value)
        if is_record(value) then
            set nup_norm_input to format_uri(value)
        else if is_text(value) then
            set nup_norm_input to value
        else
            refuse("normalize_uri expects a text URI or a parsed URI record")
        end

        set nup_norm_parsed to parse_uri_impl(nup_norm_input, no, no, no, no, no, no, no, no)

        set nup_norm_username to nup_norm_parsed.username
        set nup_norm_password to nup_norm_parsed.password
        set nup_norm_userinfo to nup_norm_parsed.userinfo
        if nup_norm_username is not nothing then
            set nup_norm_username to percent_normalize(nup_norm_username, "userinfo")
            if nup_norm_password is not nothing then
                set nup_norm_password to percent_normalize(nup_norm_password, "userinfo")
            end
            if nup_norm_userinfo is not nothing then
                if nup_norm_password is not nothing then
                    set nup_norm_userinfo to nup_norm_username + ":" + nup_norm_password
                else
                    set nup_norm_userinfo to nup_norm_username
                end
            end
        else
            if nup_norm_password is not nothing then
                set nup_norm_password to percent_normalize(nup_norm_password, "userinfo")
            end
            if nup_norm_userinfo is not nothing then
                set nup_norm_userinfo to percent_normalize(nup_norm_userinfo, "userinfo")
            end
        end

        set nup_norm_host to nup_norm_parsed.host
        if nup_norm_host is not nothing then
            set nup_norm_host to normalize_host(nup_norm_host)
        end

        set nup_norm_port to nup_norm_parsed.port
        set nup_norm_default to default_port(nup_norm_parsed.scheme)
        if nup_norm_port is not nothing and nup_norm_default is not nothing and nup_norm_port is nup_norm_default then
            set nup_norm_port to nothing
        end

        set nup_norm_path to nup_norm_parsed.path
        if nup_norm_path is not nothing then
            set nup_norm_path to percent_normalize(nup_norm_path, "path")
            set nup_norm_path_absolute to starts_with(nup_norm_path, "/")
            set nup_norm_path_relative to no
            if nup_norm_parsed.scheme is nothing and nup_norm_parsed.authority is nothing then
                if nup_norm_path_absolute is no then
                    set nup_norm_path_relative to yes
                end
            end
            set nup_norm_path_has_host to nup_norm_parsed.authority is not nothing
            set nup_norm_path to normalize_path(nup_norm_path, nup_norm_path_relative, nup_norm_path_absolute, nup_norm_path_has_host)
        end

        set nup_norm_query to nup_norm_parsed.query
        if nup_norm_query is not nothing then
            set nup_norm_query to percent_normalize(nup_norm_query, "query")
        end

        set nup_norm_fragment to nup_norm_parsed.fragment
        if nup_norm_fragment is not nothing then
            set nup_norm_fragment to percent_normalize(nup_norm_fragment, "fragment")
        end

        set nup_norm_result to {
            scheme: nup_norm_parsed.scheme,
            authority: nothing,
            userinfo: nup_norm_userinfo,
            username: nup_norm_username,
            password: nup_norm_password,
            host: nup_norm_host,
            port: nup_norm_port,
            path: nup_norm_path,
            query: nup_norm_query,
            fragment: nup_norm_fragment
        }
        give back format_uri_impl(nup_norm_result, no, no)
    end

    to filter_empty_middle(items)
        set nup_fem_result to []
        set nup_fem_index to 0
        set nup_fem_total to length(items)
        while nup_fem_index is less than nup_fem_total
            set nup_fem_item to items[nup_fem_index]
            if nup_fem_index is 0 or nup_fem_index is nup_fem_total - 1 or nup_fem_item is not "" then
                append("nup_fem_result", nup_fem_item)
            end
            set nup_fem_index to nup_fem_index + 1
        end
        give back nup_fem_result
    end

    to resolve_relative_base_path(base_path, reference_path)
        set nup_rrp_base_parts to split_bounded(base_path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        set nup_rrp_base_total to length(nup_rrp_base_parts)
        set nup_rrp_base_limit to nup_rrp_base_total
        if nup_rrp_base_total is greater than 0 then
            if nup_rrp_base_parts[nup_rrp_base_total - 1] is not "" then
                set nup_rrp_base_limit to nup_rrp_base_total - 1
            end
        end

        if base_path is "" then
            set nup_rrp_base_limit to 0
        end

        set nup_rrp_rooted to no
        if starts_with(reference_path, "/") or starts_with(base_path, "/") then
            set nup_rrp_rooted to yes
        end

        set nup_rrp_segments to []
        set nup_rrp_base_segment_count to 0
        if starts_with(reference_path, "/") then
            set nup_rrp_segments to split_bounded(reference_path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        else
            set nup_rrp_base_index to 0
            while nup_rrp_base_index is less than nup_rrp_base_limit
                append("nup_rrp_segments", nup_rrp_base_parts[nup_rrp_base_index])
                set nup_rrp_base_index to nup_rrp_base_index + 1
            end
            set nup_rrp_base_segment_count to length(nup_rrp_segments)
            set nup_rrp_reference_parts to split_bounded(reference_path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
            set nup_rrp_reference_total to length(nup_rrp_reference_parts)
            set nup_rrp_reference_index to 0
            while nup_rrp_reference_index is less than nup_rrp_reference_total
                append("nup_rrp_segments", nup_rrp_reference_parts[nup_rrp_reference_index])
                set nup_rrp_reference_index to nup_rrp_reference_index + 1
            end
            set nup_rrp_segments to filter_empty_middle(nup_rrp_segments)
            // The base and reference paths are each bounded, but their
            // concatenation is not. Enforce the combined segment cap here so
            // join_uri cannot emit a URI that normalize_uri later refuses.
            if length(nup_rrp_segments) is greater than NUP_MAX_PATH_SEGMENTS then
                refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
            end
            if length(nup_rrp_segments) is less than nup_rrp_base_segment_count then
                set nup_rrp_base_segment_count to length(nup_rrp_segments)
            end
        end

        set nup_rrp_segments_store to []
        set nup_rrp_parents to []
        set nup_rrp_top to -1
        set nup_rrp_segment_index to 0
        for each nup_rrp_segment in nup_rrp_segments
            set nup_rrp_is_reference to nup_rrp_segment_index is greater than or equal to nup_rrp_base_segment_count
            if nup_rrp_segment is ".." then
                if nup_rrp_top is greater than or equal to 0 then
                    if nup_rrp_rooted is yes and nup_rrp_top is 0 then
                        // Clamp parent traversal at the absolute root.
                    else if nup_rrp_segments_store[nup_rrp_top] is ".." and nup_rrp_is_reference is no then
                        // Preserve leading parent segments inherited from the
                        // base path itself; reference traversal beyond the
                        // root is clamped below.
                        append("nup_rrp_segments_store", "..")
                        append("nup_rrp_parents", nup_rrp_top)
                        set nup_rrp_top to length(nup_rrp_segments_store) - 1
                    else
                        set nup_rrp_top to nup_rrp_parents[nup_rrp_top]
                    end
                else if nup_rrp_rooted is no and nup_rrp_is_reference is no then
                    append("nup_rrp_segments_store", "..")
                    append("nup_rrp_parents", nup_rrp_top)
                    set nup_rrp_top to length(nup_rrp_segments_store) - 1
                end
                // Reference '..' beyond the root is clamped, matching the
                // documented relative-base join behavior.
            else if nup_rrp_segment is not "." then
                append("nup_rrp_segments_store", nup_rrp_segment)
                append("nup_rrp_parents", nup_rrp_top)
                set nup_rrp_top to length(nup_rrp_segments_store) - 1
            end
            set nup_rrp_segment_index to nup_rrp_segment_index + 1
        end

        set nup_rrp_output to reconstruct_segments(nup_rrp_segments_store, nup_rrp_parents, nup_rrp_top)
        set nup_rrp_segment_total to length(nup_rrp_segments)
        if nup_rrp_segment_total is greater than 0 then
            set nup_rrp_last to nup_rrp_segments[nup_rrp_segment_total - 1]
            if nup_rrp_last is "." or nup_rrp_last is ".." then
                append("nup_rrp_output", "")
            end
        end

        set nup_rrp_joined to join(nup_rrp_output, "/")
        if nup_rrp_joined is "" then
            if nup_rrp_rooted is yes then
                give back "/"
            end
            if nup_rrp_segment_total is greater than 0 then
                if nup_rrp_last is "." or nup_rrp_last is ".." then
                    give back "/"
                end
            end
            give back ""
        end
        if nup_rrp_rooted is yes and not starts_with(nup_rrp_joined, "/") then
            give back "/" + nup_rrp_joined
        end
        give back nup_rrp_joined
    end

    to merge_path(base, reference_path)
        if base.authority is not nothing and base.path is "" then
            give back "/" + reference_path
        end
        set nup_merge_slash to text.last_index_of(base.path, "/")
        if nup_merge_slash is nothing then
            give back reference_path
        end
        give back text.slice(base.path, 0, nup_merge_slash + 1) + reference_path
    end

    to join_uri(base_text, reference_text)
        if not is_text(base_text) then
            refuse("join_uri expects a text base URI")
        end
        if not is_text(reference_text) then
            refuse("join_uri expects a text reference URI")
        end

        set nup_join_base to parse_uri_impl(base_text, no, no, no, no, no, no, no, no)
        set nup_join_ref to parse_uri_impl(reference_text, no, no, no, no, no, no, no, no)

        if nup_join_ref.scheme is not nothing then
            set nup_join_absolute to {
                scheme: nup_join_ref.scheme,
                authority: nup_join_ref.authority,
                userinfo: nup_join_ref.userinfo,
                username: nup_join_ref.username,
                password: nup_join_ref.password,
                host: nup_join_ref.host,
                port: nup_join_ref.port,
                path: remove_dot_segments(nup_join_ref.path),
                query: nup_join_ref.query,
                fragment: nup_join_ref.fragment
            }
            give back format_uri_impl(nup_join_absolute, no, no)
        end

        set nup_join_target to {
            scheme: nup_join_base.scheme,
            authority: nup_join_base.authority,
            userinfo: nup_join_base.userinfo,
            username: nup_join_base.username,
            password: nup_join_base.password,
            host: nup_join_base.host,
            port: nup_join_base.port,
            path: nup_join_base.path,
            query: nup_join_base.query,
            fragment: nup_join_ref.fragment
        }

        if nup_join_ref.authority is not nothing then
            set nup_join_target.authority to nup_join_ref.authority
            set nup_join_target.userinfo to nup_join_ref.userinfo
            set nup_join_target.username to nup_join_ref.username
            set nup_join_target.password to nup_join_ref.password
            set nup_join_target.host to nup_join_ref.host
            set nup_join_target.port to nup_join_ref.port
            set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
            set nup_join_target.query to nup_join_ref.query
        else
            if nup_join_ref.path is "" then
                if nup_join_ref.query is not nothing then
                    set nup_join_target.query to nup_join_ref.query
                end
            else
                if nup_join_base.scheme is nothing and nup_join_base.authority is nothing then
                    set nup_join_target.path to resolve_relative_base_path(nup_join_base.path, nup_join_ref.path)
                else if starts_with(nup_join_ref.path, "/") then
                    set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
                else
                    set nup_join_target.path to remove_dot_segments(merge_path(nup_join_base, nup_join_ref.path))
                end
                set nup_join_target.query to nup_join_ref.query
            end
        end

        give back format_uri_impl(nup_join_target, no, no)
    end

    export parse_uri, parse_uri_strict, parse_uri_ascii, normalize_uri, join_uri, query_pairs, query_pairs_strict, query_pairs_safe, query_pairs_unique, query_pairs_cli_safe, query_record, query_record_strict, validate_decoded_query_component, validate_decoded_boundary_component, validate_decoded_cli_safe_component, validate_uri_ascii_component, format_uri, sanitize_query_record_key, sanitize_query_record_key_strict
end
