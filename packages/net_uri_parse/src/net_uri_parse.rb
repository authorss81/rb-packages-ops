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
        [0, 31], [127, 159], [173, 173], [1536, 1541],
        [1564, 1564], [1757, 1757], [1807, 1807], [2192, 2193],
        [2274, 2274], [6158, 6158], [8203, 8207], [8232, 8238],
        [8288, 8292], [8294, 8303], [65279, 65279], [65529, 65531],
        [69821, 69821], [69837, 69837], [78896, 78911], [113824, 113827],
        [119155, 119162], [917505, 917505], [917536, 917631]
    ]
    constant NUP_SAFE_BARE_QUERY_KEYS to " a b c dup j k k0 k16 k499 k1999 k5999 other q tag x y z "
    constant NUP_BOUNDARY_LETTER_RANGES to [[170, 170], [181, 181], [186, 186], [192, 214], [216, 246], [248, 705], [710, 721], [736, 740], [748, 748], [750, 750], [880, 884], [886, 887], [890, 893], [895, 895], [902, 902], [904, 906], [908, 908], [910, 929], [931, 1013], [1015, 1153], [1162, 1327], [1329, 1366], [1369, 1369], [1376, 1416], [1488, 1514], [1519, 1522], [1568, 1610], [1646, 1647], [1649, 1747], [1749, 1749], [1765, 1766], [1774, 1775], [1786, 1788], [1791, 1791], [1808, 1808], [1810, 1839], [1869, 1957], [1969, 1969], [1994, 2026], [2036, 2037], [2042, 2042], [2048, 2069], [2074, 2074], [2084, 2084], [2088, 2088], [2112, 2136], [2144, 2154], [2160, 2183], [2185, 2190], [2208, 2249], [2308, 2361], [2365, 2365], [2384, 2384], [2392, 2401], [2417, 2432], [2437, 2444], [2447, 2448], [2451, 2472], [2474, 2480], [2482, 2482], [2486, 2489], [2493, 2493], [2510, 2510], [2524, 2525], [2527, 2529], [2544, 2545], [2556, 2556], [2565, 2570], [2575, 2576], [2579, 2600], [2602, 2608], [2610, 2611], [2613, 2614], [2616, 2617], [2649, 2652], [2654, 2654], [2674, 2676], [2693, 2701], [2703, 2705], [2707, 2728], [2730, 2736], [2738, 2739], [2741, 2745], [2749, 2749], [2768, 2768], [2784, 2785], [2809, 2809], [2821, 2828], [2831, 2832], [2835, 2856], [2858, 2864], [2866, 2867], [2869, 2873], [2877, 2877], [2908, 2909], [2911, 2913], [2929, 2929], [2947, 2947], [2949, 2954], [2958, 2960], [2962, 2965], [2969, 2970], [2972, 2972], [2974, 2975], [2979, 2980], [2984, 2986], [2990, 3001], [3024, 3024], [3077, 3084], [3086, 3088], [3090, 3112], [3114, 3129], [3133, 3133], [3160, 3162], [3165, 3165], [3168, 3169], [3200, 3200], [3205, 3212], [3214, 3216], [3218, 3240], [3242, 3251], [3253, 3257], [3261, 3261], [3293, 3294], [3296, 3297], [3313, 3314], [3332, 3340], [3342, 3344], [3346, 3386], [3389, 3389], [3406, 3406], [3412, 3414], [3423, 3425], [3450, 3455], [3461, 3478], [3482, 3505], [3507, 3515], [3517, 3517], [3520, 3526], [3585, 3632], [3634, 3635], [3648, 3654], [3713, 3714], [3716, 3716], [3718, 3722], [3724, 3747], [3749, 3749], [3751, 3760], [3762, 3763], [3773, 3773], [3776, 3780], [3782, 3782], [3804, 3807], [3840, 3840], [3904, 3911], [3913, 3948], [3976, 3980], [4096, 4138], [4159, 4159], [4176, 4181], [4186, 4189], [4193, 4193], [4197, 4198], [4206, 4208], [4213, 4225], [4238, 4238], [4256, 4293], [4295, 4295], [4301, 4301], [4304, 4346], [4348, 4680], [4682, 4685], [4688, 4694], [4696, 4696], [4698, 4701], [4704, 4744], [4746, 4749], [4752, 4784], [4786, 4789], [4792, 4798], [4800, 4800], [4802, 4805], [4808, 4822], [4824, 4880], [4882, 4885], [4888, 4954], [4992, 5007], [5024, 5109], [5112, 5117], [5121, 5740], [5743, 5759], [5761, 5786], [5792, 5866], [5873, 5880], [5888, 5905], [5919, 5937], [5952, 5969], [5984, 5996], [5998, 6000], [6016, 6067], [6103, 6103], [6108, 6108], [6176, 6264], [6272, 6276], [6279, 6312], [6314, 6314], [6320, 6389], [6400, 6430], [6480, 6509], [6512, 6516], [6528, 6571], [6576, 6601], [6656, 6678], [6688, 6740], [6823, 6823], [6917, 6963], [6981, 6988], [7043, 7072], [7086, 7087], [7098, 7141], [7168, 7203], [7245, 7247], [7258, 7293], [7296, 7306], [7312, 7354], [7357, 7359], [7401, 7404], [7406, 7411], [7413, 7414], [7418, 7418], [7424, 7615], [7680, 7957], [7960, 7965], [7968, 8005], [8008, 8013], [8016, 8023], [8025, 8025], [8027, 8027], [8029, 8029], [8031, 8061], [8064, 8116], [8118, 8124], [8126, 8126], [8130, 8132], [8134, 8140], [8144, 8147], [8150, 8155], [8160, 8172], [8178, 8180], [8182, 8188], [8305, 8305], [8319, 8319], [8336, 8348], [8450, 8450], [8455, 8455], [8458, 8467], [8469, 8469], [8473, 8477], [8484, 8484], [8486, 8486], [8488, 8488], [8490, 8493], [8495, 8505], [8508, 8511], [8517, 8521], [8526, 8526], [8579, 8580], [11264, 11492], [11499, 11502], [11506, 11507], [11520, 11557], [11559, 11559], [11565, 11565], [11568, 11623], [11631, 11631], [11648, 11670], [11680, 11686], [11688, 11694], [11696, 11702], [11704, 11710], [11712, 11718], [11720, 11726], [11728, 11734], [11736, 11742], [11823, 11823], [12293, 12294], [12337, 12341], [12347, 12348], [12353, 12438], [12445, 12447], [12449, 12538], [12540, 12543], [12549, 12591], [12593, 12686], [12704, 12735], [12784, 12799], [13312, 19903], [19968, 42124], [42192, 42237], [42240, 42508], [42512, 42527], [42538, 42539], [42560, 42606], [42623, 42653], [42656, 42725], [42775, 42783], [42786, 42888], [42891, 42957], [42960, 42961], [42963, 42963], [42965, 42972], [42994, 43009], [43011, 43013], [43015, 43018], [43020, 43042], [43072, 43123], [43138, 43187], [43250, 43255], [43259, 43259], [43261, 43262], [43274, 43301], [43312, 43334], [43360, 43388], [43396, 43442], [43471, 43471], [43488, 43492], [43494, 43503], [43514, 43518], [43520, 43560], [43584, 43586], [43588, 43595], [43616, 43638], [43642, 43642], [43646, 43695], [43697, 43697], [43701, 43702], [43705, 43709], [43712, 43712], [43714, 43714], [43739, 43741], [43744, 43754], [43762, 43764], [43777, 43782], [43785, 43790], [43793, 43798], [43808, 43814], [43816, 43822], [43824, 43866], [43868, 43881], [43888, 44002], [44032, 55203], [55216, 55238], [55243, 55291], [63744, 64109], [64112, 64217], [64256, 64262], [64275, 64279], [64285, 64285], [64287, 64296], [64298, 64310], [64312, 64316], [64318, 64318], [64320, 64321], [64323, 64324], [64326, 64433], [64467, 64829], [64848, 64911], [64914, 64967], [65008, 65019], [65136, 65140], [65142, 65276], [65313, 65338], [65345, 65370], [65382, 65470], [65474, 65479], [65482, 65487], [65490, 65495], [65498, 65500], [65536, 65547], [65549, 65574], [65576, 65594], [65596, 65597], [65599, 65613], [65616, 65629], [65664, 65786], [66176, 66204], [66208, 66256], [66304, 66335], [66349, 66368], [66370, 66377], [66384, 66421], [66432, 66461], [66464, 66499], [66504, 66511], [66560, 66717], [66736, 66771], [66776, 66811], [66816, 66855], [66864, 66915], [66928, 66938], [66940, 66954], [66956, 66962], [66964, 66965], [66967, 66977], [66979, 66993], [66995, 67001], [67003, 67004], [67008, 67059], [67072, 67382], [67392, 67413], [67424, 67431], [67456, 67461], [67463, 67504], [67506, 67514], [67584, 67589], [67592, 67592], [67594, 67637], [67639, 67640], [67644, 67644], [67647, 67669], [67680, 67702], [67712, 67742], [67808, 67826], [67828, 67829], [67840, 67861], [67872, 67897], [67968, 68023], [68030, 68031], [68096, 68096], [68112, 68115], [68117, 68119], [68121, 68149], [68192, 68220], [68224, 68252], [68288, 68295], [68297, 68324], [68352, 68405], [68416, 68437], [68448, 68466], [68480, 68497], [68608, 68680], [68736, 68786], [68800, 68850], [68864, 68899], [68938, 68965], [68975, 68997], [69248, 69289], [69296, 69297], [69314, 69316], [69376, 69404], [69415, 69415], [69424, 69445], [69488, 69505], [69552, 69572], [69600, 69622], [69635, 69687], [69745, 69746], [69749, 69749], [69763, 69807], [69840, 69864], [69891, 69926], [69956, 69956], [69959, 69959], [69968, 70002], [70006, 70006], [70019, 70066], [70081, 70084], [70106, 70106], [70108, 70108], [70144, 70161], [70163, 70187], [70207, 70208], [70272, 70278], [70280, 70280], [70282, 70285], [70287, 70301], [70303, 70312], [70320, 70366], [70405, 70412], [70415, 70416], [70419, 70440], [70442, 70448], [70450, 70451], [70453, 70457], [70461, 70461], [70480, 70480], [70493, 70497], [70528, 70537], [70539, 70539], [70542, 70542], [70544, 70581], [70583, 70583], [70609, 70609], [70611, 70611], [70656, 70708], [70727, 70730], [70751, 70753], [70784, 70831], [70852, 70853], [70855, 70855], [71040, 71086], [71128, 71131], [71168, 71215], [71236, 71236], [71296, 71338], [71352, 71352], [71424, 71450], [71488, 71494], [71680, 71723], [71840, 71903], [71935, 71942], [71945, 71945], [71948, 71955], [71957, 71958], [71960, 71983], [71999, 71999], [72001, 72001], [72096, 72103], [72106, 72144], [72161, 72161], [72163, 72163], [72192, 72192], [72203, 72242], [72250, 72250], [72272, 72272], [72284, 72329], [72349, 72349], [72368, 72440], [72640, 72672], [72704, 72712], [72714, 72750], [72768, 72768], [72818, 72847], [72960, 72966], [72968, 72969], [72971, 73008], [73030, 73030], [73056, 73061], [73063, 73064], [73066, 73097], [73112, 73112], [73440, 73458], [73474, 73474], [73476, 73488], [73490, 73523], [73648, 73648], [73728, 74649], [74880, 75075], [77712, 77808], [77824, 78895], [78913, 78918], [78944, 82938], [82944, 83526], [90368, 90397], [92160, 92728], [92736, 92766], [92784, 92862], [92880, 92909], [92928, 92975], [92992, 92995], [93027, 93047], [93053, 93071], [93504, 93548], [93760, 93823], [93952, 94026], [94032, 94032], [94099, 94111], [94176, 94177], [94179, 94179], [94208, 100343], [100352, 101589], [101631, 101640], [110576, 110579], [110581, 110587], [110589, 110590], [110592, 110882], [110898, 110898], [110928, 110930], [110933, 110933], [110948, 110951], [110960, 111355], [113664, 113770], [113776, 113788], [113792, 113800], [113808, 113817], [119808, 119892], [119894, 119964], [119966, 119967], [119970, 119970], [119973, 119974], [119977, 119980], [119982, 119993], [119995, 119995], [119997, 120003], [120005, 120069], [120071, 120074], [120077, 120084], [120086, 120092], [120094, 120121], [120123, 120126], [120128, 120132], [120134, 120134], [120138, 120144], [120146, 120485], [120488, 120512], [120514, 120538], [120540, 120570], [120572, 120596], [120598, 120628], [120630, 120654], [120656, 120686], [120688, 120712], [120714, 120744], [120746, 120770], [120772, 120779], [122624, 122654], [122661, 122666], [122928, 122989], [123136, 123180], [123191, 123197], [123214, 123214], [123536, 123565], [123584, 123627], [124112, 124139], [124368, 124397], [124400, 124400], [124896, 124902], [124904, 124907], [124909, 124910], [124912, 124926], [124928, 125124], [125184, 125251], [125259, 125259], [126464, 126467], [126469, 126495], [126497, 126498], [126500, 126500], [126503, 126503], [126505, 126514], [126516, 126519], [126521, 126521], [126523, 126523], [126530, 126530], [126535, 126535], [126537, 126537], [126539, 126539], [126541, 126543], [126545, 126546], [126548, 126548], [126551, 126551], [126553, 126553], [126555, 126555], [126557, 126557], [126559, 126559], [126561, 126562], [126564, 126564], [126567, 126570], [126572, 126578], [126580, 126583], [126585, 126588], [126590, 126590], [126592, 126601], [126603, 126619], [126625, 126627], [126629, 126633], [126635, 126651], [131072, 173791], [173824, 177977], [177984, 178205], [178208, 183969], [183984, 191456], [191472, 192093], [194560, 195101], [196608, 201546], [201552, 205743]]
    // Additional explicit forbidden ranges (whitespace, lookalike delimiters,
    // presentation/compatibility blocks, and per-plane noncharacters) from
    // is_forbidden_code_point minus the category table above. Sorted and
    // disjoint from NUP_FORBIDDEN_CATEGORY_RANGES so regex classes stay exact.
    constant NUP_FORBIDDEN_EXTRA_RANGES to [
        [32, 32], [160, 160], [760, 760], [847, 847], [894, 894], [1417, 1417],
        [1475, 1475], [5760, 5760], [6155, 6157], [6159, 6159], [8192, 8202], [8228, 8231],
        [8239, 8239], [8260, 8260], [8264, 8264], [8287, 8287], [8725, 8725],
        [8758, 8758], [9585, 9586], [10744, 10744], [11904, 12255], [12288, 12351], [12800, 13055],
        [42889, 42889], [64976, 65007], [65024, 65151], [65280, 65519], [65534, 65535], [131070, 131071],
        [196606, 196607], [262142, 262143], [327678, 327679], [393214, 393215], [458750, 458751], [524286, 524287],
        [589822, 589823], [655358, 655359], [720894, 720895], [786430, 786431], [851966, 851967], [917502, 917503],
        [917760, 917999], [983038, 983039], [1048574, 1048575], [1114110, 1114111]
    ]
    constant NUP_NFKC_COMPATIBILITY_RANGES to [
        [160, 160], [168, 168], [170, 170], [175, 175], [178, 181], [184, 186],
        [188, 190], [306, 307], [319, 320], [329, 329], [383, 383], [452, 460],
        [497, 499], [688, 696], [728, 733], [736, 740], [832, 833], [835, 836],
        [884, 884], [890, 890], [894, 894], [900, 901], [903, 903], [976, 982],
        [1008, 1010], [1012, 1013], [1017, 1017], [1415, 1415], [1653, 1656], [2392, 2399],
        [2524, 2525], [2527, 2527], [2611, 2611], [2614, 2614], [2649, 2651], [2654, 2654],
        [2908, 2909], [3635, 3635], [3763, 3763], [3804, 3805], [3852, 3852], [3907, 3907],
        [3917, 3917], [3922, 3922], [3927, 3927], [3932, 3932], [3945, 3945], [3955, 3955],
        [3957, 3961], [3969, 3969], [3987, 3987], [3997, 3997], [4002, 4002], [4007, 4007],
        [4012, 4012], [4025, 4025], [4348, 4348], [7468, 7470], [7472, 7482], [7484, 7501],
        [7503, 7530], [7544, 7544], [7579, 7615], [7834, 7835], [8049, 8049], [8051, 8051],
        [8053, 8053], [8055, 8055], [8057, 8057], [8059, 8059], [8061, 8061], [8123, 8123],
        [8125, 8129], [8137, 8137], [8139, 8139], [8141, 8143], [8147, 8147], [8155, 8155],
        [8157, 8159], [8163, 8163], [8171, 8171], [8173, 8175], [8185, 8185], [8187, 8187],
        [8189, 8190], [8192, 8202], [8209, 8209], [8215, 8215], [8228, 8230], [8239, 8239],
        [8243, 8244], [8246, 8247], [8252, 8252], [8254, 8254], [8263, 8265], [8279, 8279],
        [8287, 8287], [8304, 8305], [8308, 8334], [8336, 8348], [8360, 8360], [8448, 8451],
        [8453, 8455], [8457, 8467], [8469, 8470], [8473, 8477], [8480, 8482], [8484, 8484],
        [8486, 8486], [8488, 8488], [8490, 8493], [8495, 8497], [8499, 8505], [8507, 8512],
        [8517, 8521], [8528, 8575], [8585, 8585], [8748, 8749], [8751, 8752], [9001, 9002],
        [9312, 9450], [10764, 10764], [10868, 10870], [10972, 10972], [11388, 11389], [11631, 11631],
        [11935, 11935], [12019, 12019], [12032, 12245], [12288, 12288], [12342, 12342], [12344, 12346],
        [12443, 12444], [12447, 12447], [12543, 12543], [12593, 12686], [12690, 12703], [12800, 12830],
        [12832, 12871], [12880, 12926], [12928, 13311], [42652, 42653], [42864, 42864], [42994, 42996],
        [43000, 43001], [43868, 43871], [43881, 43881], [63744, 64013], [64016, 64016], [64018, 64018],
        [64021, 64030], [64032, 64032], [64034, 64034], [64037, 64038], [64042, 64109], [64112, 64217],
        [64256, 64262], [64275, 64279], [64285, 64285], [64287, 64310], [64312, 64316], [64318, 64318],
        [64320, 64321], [64323, 64324], [64326, 64433], [64467, 64829], [64848, 64911], [64914, 64967],
        [65008, 65020], [65040, 65049], [65072, 65092], [65095, 65106], [65108, 65126], [65128, 65131],
        [65136, 65138], [65140, 65140], [65142, 65276], [65281, 65470], [65474, 65479], [65482, 65487],
        [65490, 65495], [65498, 65500], [65504, 65510], [65512, 65518], [67457, 67461], [67463, 67504],
        [67506, 67514], [117974, 118009], [119134, 119140], [119227, 119232], [119808, 119892], [119894, 119964],
        [119966, 119967], [119970, 119970], [119973, 119974], [119977, 119980], [119982, 119993], [119995, 119995],
        [119997, 120003], [120005, 120069], [120071, 120074], [120077, 120084], [120086, 120092], [120094, 120121],
        [120123, 120126], [120128, 120132], [120134, 120134], [120138, 120144], [120146, 120485], [120488, 120779],
        [120782, 120831], [122928, 122989], [126464, 126467], [126469, 126495], [126497, 126498], [126500, 126500],
        [126503, 126503], [126505, 126514], [126516, 126519], [126521, 126521], [126523, 126523], [126530, 126530],
        [126535, 126535], [126537, 126537], [126539, 126539], [126541, 126543], [126545, 126546], [126548, 126548],
        [126551, 126551], [126553, 126553], [126555, 126555], [126557, 126557], [126559, 126559], [126561, 126562],
        [126564, 126564], [126567, 126570], [126572, 126578], [126580, 126583], [126585, 126588], [126590, 126590],
        [126592, 126601], [126603, 126619], [126625, 126627], [126629, 126633], [126635, 126651], [127232, 127242],
        [127248, 127278], [127280, 127311], [127338, 127340], [127376, 127376], [127488, 127490], [127504, 127547],
        [127552, 127560], [127568, 127569], [130032, 130041], [194560, 195101]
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


    to refuse(reason)
        // Unconditional fail-closed abort. Use an explicit assertion failure
        // carrying the package-prefixed reason, followed by a structural
        // non-returning fallback in case assertions are disabled by a host.
        set nup_refuse_prefix to "net_uri_parse: "
        set nup_refuse_prefix_length to length(bytes.from_text(nup_refuse_prefix))
        set nup_refuse_reason_cap to NUP_MAX_DIAGNOSTIC_MESSAGE_LENGTH - nup_refuse_prefix_length
        set nup_refuse_text to to_text(reason)
        set nup_refuse_data to bytes.from_text(nup_refuse_text)
        set nup_refuse_total to length(nup_refuse_data)
        // Reserve bytes for the fixed package prefix and the optional "..."
        // suffix before truncating so the final message (prefix + bounded
        // reason + ellipsis) is strictly capped at the documented byte limit.
        set nup_refuse_limit to nup_refuse_reason_cap - 3
        set nup_refuse_truncated to no
        if nup_refuse_total is greater than nup_refuse_limit then
            set nup_refuse_truncated to yes
        end
        set nup_refuse_output to []
        set nup_refuse_index to 0
        // Truncate only on UTF-8 code-point boundaries so bytes.text never
        // sees a split multi-byte sequence and the documented failure reason
        // survives intact instead of raising an unrelated UTF-8 error. The
        // sequence length is computed inline so this early helper has no
        // forward dependency on later module functions.
        while nup_refuse_index is less than nup_refuse_total
            set nup_refuse_b0 to nup_refuse_data[nup_refuse_index]
            set nup_refuse_cp_length to 1
            if nup_refuse_b0 is greater than or equal to 194 and nup_refuse_b0 is less than or equal to 223 then
                set nup_refuse_cp_length to 2
            else if nup_refuse_b0 is greater than or equal to 224 and nup_refuse_b0 is less than or equal to 239 then
                set nup_refuse_cp_length to 3
            else if nup_refuse_b0 is greater than or equal to 240 and nup_refuse_b0 is less than or equal to 244 then
                set nup_refuse_cp_length to 4
            end
            set nup_refuse_next to nup_refuse_index + nup_refuse_cp_length
            if nup_refuse_next is greater than nup_refuse_limit or nup_refuse_next is greater than nup_refuse_total then
                break
            end
            set nup_refuse_byte_index to nup_refuse_index
            while nup_refuse_byte_index is less than nup_refuse_next
                append("nup_refuse_output", nup_refuse_data[nup_refuse_byte_index])
                set nup_refuse_byte_index to nup_refuse_byte_index + 1
            end
            set nup_refuse_index to nup_refuse_next
        end
        if nup_refuse_index is less than nup_refuse_total then
            set nup_refuse_truncated to yes
        end
        set nup_refuse_bounded to bytes.text(nup_refuse_output)
        if nup_refuse_truncated then
            set nup_refuse_bounded to nup_refuse_bounded + "..."
        end
        set nup_refuse_message to nup_refuse_prefix + nup_refuse_bounded
        // Runtime-independent fail-closed abort. Numeric coercion first raises
        // the normal catchable Runtime failure carrying the package-prefixed
        // message, preserving historical diagnostic formatting. If a host
        // coerces permissively or disables assertions, the assertion and then
        // missing-field lookup still fail closed; unlike an unconditional
        // loop, a permissive host cannot stall here.
        set nup_refuse_trigger to to_number(nup_refuse_message)
        assert(no, nup_refuse_message)
        give back collections.field({}, nup_refuse_message)
    end

    to byte_length(value)
        if not is_text(value) then
            refuse("byte_length expects text")
        end
        give back length(bytes.from_text(value))
    end

    to byte_length_exceeds(value, limit)
        // Precheck code-point length before materialising UTF-8 bytes so an
        // oversized input fails without an O(n) host-buffer copy for every
        // byte beyond the cap. A text with more code points than limit bytes
        // necessarily exceeds limit UTF-8 bytes; only values already within
        // the code-point cap are converted for the exact byte comparison.
        if not is_text(value) then
            refuse("byte_length expects text")
        end
        if limit is less than 0 then
            give back yes
        end
        if length(value) is greater than limit then
            give back yes
        end
        give back length(bytes.from_text(value)) is greater than limit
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

    to text_equal(left, right)
        // Non-secret compatibility equality helper. Credential and authority
        // consistency checks use fixed_work_text_equal instead.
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
            if mode is NUP_DECODE_MODE_URI_QUERY or (mode is NUP_DECODE_MODE_URI_ASCII and component is "query") then
                append("nup_dfap_parts", "\\x27")
            end
            if component is "userinfo" or component is "username" or component is "password" then
                append("nup_dfap_parts", "\\x23")
                append("nup_dfap_parts", "\\x40")
            end
        end
        give back "[" + join(nup_dfap_parts, "") + "]"
    end

    to validate_byte_list(value, error_message)
        // Validate public byte-list inputs before native hex/arithmetic calls so
        // malformed elements fail closed with a stable package-prefixed error
        // instead of surfacing an interpreter TypeError or coercing silently.
        // The loop is 4-way unrolled so 1 MiB public byte lists stay below the
        // interpreter per-loop iteration cap.
        if not is_list(value) then
            refuse(error_message)
        end
        set nup_vbl_total to length(value)
        set nup_vbl_index to 0
        set nup_vbl_full to math.floor(nup_vbl_total / 4) * 4
        while nup_vbl_index is less than nup_vbl_full
            set nup_vbl_i0 to value[nup_vbl_index]
            set nup_vbl_i1 to value[nup_vbl_index + 1]
            set nup_vbl_i2 to value[nup_vbl_index + 2]
            set nup_vbl_i3 to value[nup_vbl_index + 3]
            if not is_number(nup_vbl_i0) or not is_number(nup_vbl_i1) or not is_number(nup_vbl_i2) or not is_number(nup_vbl_i3) then
                refuse(error_message)
            end
            if nup_vbl_i0 is not math.floor(nup_vbl_i0) or nup_vbl_i1 is not math.floor(nup_vbl_i1) or nup_vbl_i2 is not math.floor(nup_vbl_i2) or nup_vbl_i3 is not math.floor(nup_vbl_i3) then
                refuse(error_message)
            end
            if nup_vbl_i0 is less than 0 or nup_vbl_i0 is greater than 255 or nup_vbl_i1 is less than 0 or nup_vbl_i1 is greater than 255 or nup_vbl_i2 is less than 0 or nup_vbl_i2 is greater than 255 or nup_vbl_i3 is less than 0 or nup_vbl_i3 is greater than 255 then
                refuse(error_message)
            end
            set nup_vbl_index to nup_vbl_index + 4
        end
        while nup_vbl_index is less than nup_vbl_total
            set nup_vbl_item to value[nup_vbl_index]
            if not is_number(nup_vbl_item) then
                refuse(error_message)
            end
            if nup_vbl_item is not math.floor(nup_vbl_item) then
                refuse(error_message)
            end
            if nup_vbl_item is less than 0 or nup_vbl_item is greater than 255 then
                refuse(error_message)
            end
            set nup_vbl_index to nup_vbl_index + 1
        end
        give back value
    end

    to fixed_work_byte_lists_equal_impl(left, right)
        // Fixed-work comparison for already-equal-length byte lists. This is
        // structural hardening only, NOT a cryptographic secret primitive:
        // length/type validation is variable-time, allocation happens in
        // callers, and interpreter loops are not a timing oracle guarantee.
        // Equal-length validation is enforced here (unequal inputs return no
        // immediately); the equal-length scan visits every byte with no early
        // exit, no host-native equality fast path, and no per-lane operand
        // length branches. The 4-byte unroll keeps 1 MiB comparisons within
        // the interpreter step budget. Use a host crypto primitive for secrets.
        set nup_fwble_total to length(left)
        if nup_fwble_total is not length(right) then
            give back no
        end
        set nup_fwble_accumulator to 0
        set nup_fwble_full to math.floor(nup_fwble_total / 4) * 4
        set nup_fwble_index to 0
        while nup_fwble_index is less than nup_fwble_full
            set nup_fwble_d0 to left[nup_fwble_index] - right[nup_fwble_index]
            set nup_fwble_d1 to left[nup_fwble_index + 1] - right[nup_fwble_index + 1]
            set nup_fwble_d2 to left[nup_fwble_index + 2] - right[nup_fwble_index + 2]
            set nup_fwble_d3 to left[nup_fwble_index + 3] - right[nup_fwble_index + 3]
            set nup_fwble_accumulator to nup_fwble_accumulator + nup_fwble_d0 * nup_fwble_d0 + nup_fwble_d1 * nup_fwble_d1 + nup_fwble_d2 * nup_fwble_d2 + nup_fwble_d3 * nup_fwble_d3
            set nup_fwble_index to nup_fwble_index + 4
        end
        while nup_fwble_index is less than nup_fwble_total
            set nup_fwble_d0 to left[nup_fwble_index] - right[nup_fwble_index]
            set nup_fwble_accumulator to nup_fwble_accumulator + nup_fwble_d0 * nup_fwble_d0
            set nup_fwble_index to nup_fwble_index + 1
        end
        if nup_fwble_accumulator is 0 then
            give back yes
        end
        give back no
    end

    to fixed_work_byte_lists_equal(left, right)
        if not is_list(left) or not is_list(right) then
            refuse("fixed_work_byte_lists_equal expects byte lists")
        end
        validate_byte_list(left, "fixed_work_byte_lists_equal expects byte lists")
        validate_byte_list(right, "fixed_work_byte_lists_equal expects byte lists")
        give back fixed_work_byte_lists_equal_impl(left, right)
    end

    to fixed_work_text_equal(left, right)
        // Equal-length fixed-work text comparison used for structural
        // credential/authority consistency checks. Not a secret primitive.
        if not is_text(left) or not is_text(right) then
            refuse("fixed_work_text_equal expects text operands")
        end
        give back fixed_work_byte_lists_equal_impl(bytes.from_text(left), bytes.from_text(right))
    end

    to validate_credential_consistency(userinfo, username, password)
        // Refuse every non-text credential field before any coercion, length
        // check, or early return. This keeps validation independent of which
        // other credential fields happen to be present.
        if userinfo is not nothing and not is_text(userinfo) then
            refuse("userinfo must be text")
        end
        if username is not nothing and not is_text(username) then
            refuse("username must be text")
        end
        if password is not nothing and not is_text(password) then
            refuse("password must be text")
        end
        // Bound each field and the combined serialized credential before any
        // concatenation or comparison. Callers can otherwise request a 2 MiB
        // username+password concatenation and a long best-effort scan merely
        // to discover that the URI limit rejects the result.
        if userinfo is not nothing then
            if byte_length_exceeds(userinfo, NUP_MAX_URI_LENGTH) then
                refuse("userinfo exceeds maximum length")
            end
        end
        if username is not nothing then
            if byte_length_exceeds(username, NUP_MAX_URI_LENGTH) then
                refuse("username exceeds maximum length")
            end
        end
        if password is not nothing then
            if byte_length_exceeds(password, NUP_MAX_URI_LENGTH) then
                refuse("password exceeds maximum length")
            end
        end
        // Reject conflicting combinations before any serialization can drop
        // a supplied credential field. A password always requires username;
        // supplying both userinfo and username+password requires agreement.
        if password is not nothing and username is nothing then
            refuse("password requires a username")
        end
        if userinfo is not nothing and username is nothing then
            give back nothing
        end
        if userinfo is nothing or username is nothing then
            give back nothing
        end
        set nup_vcc_expected_length to byte_length(username)
        set nup_vcc_has_password to no
        if password is not nothing then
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
        if fixed_work_text_equal(userinfo, nup_vcc_expected) is no then
            refuse("userinfo conflicts with username or password")
        end
        give back nothing
    end

    to best_effort_text_equal(left, right)
        // Deprecated compatibility wrapper around the non-secret fixed-work
        // byte comparison.
        if not is_text(left) or not is_text(right) then
            refuse("best_effort_text_equal expects text operands")
        end
        give back fixed_work_byte_lists_equal_impl(bytes.from_text(left), bytes.from_text(right))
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
        if byte_length_exceeds(value, 256) then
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
        if byte_length_exceeds(value, 256) then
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
        validate_byte_list(data, "is_boundary_reserved_device_name expects a byte list")
        // Windows strips trailing spaces/dots from a filename basename and
        // reserves CON, PRN, AUX, NUL, COM1..COM9, and LPT1..LPT9 regardless
        // of extension or ASCII case. Boundary mode fails closed on all of
        // them, including forms with a trailing-space basename before a dot.
        // One byte-level ASCII-only hex regex handles every length so the
        // security decision cannot change across the 256-byte threshold and
        // never applies Unicode lowercasing (which can expand code points
        // such as U+0130) before matching Windows basenames.
        set nup_brdn_hex to hex.encode(data)
        // Include legacy console/clock devices CONIN$, CONOUT$, CLOCK$ and
        // Windows superscript-digit COM/LPT variants (UTF-8 C2 B9/B2/B3).
        set nup_brdn_pattern to "\\A([46]3[46]f[46]e|[57]0[57]2[46]e|[46]1[57]5[57]8|[46]e[57]5[46]c|[46]3[46]f[46]e[46]9[46]e24|[46]3[46]f[46]e[46]f[57]5[57]424|[46]3[46]c[46]f[46]3[46]b24|(([46]3[46]f[46]d|[46]c[57]0[57]4)(3[1-9]|c2b[239])))(20)*(2e[0-9a-f]*|3a[0-9a-f]*|\\z)"
        if regex.is_match(nup_brdn_hex, nup_brdn_pattern) then
            give back yes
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
        // Match the regex fast-path table exactly (explicit whitespace,
        // lookalike delimiters, compatibility blocks, noncharacters, and the
        // preserved default-ignorable/variation-selector ranges).
        if is_in_sorted_ranges(code_point, NUP_FORBIDDEN_EXTRA_RANGES) then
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
        if code_point is greater than or equal to 8288 and code_point is less than or equal to 8292 then
            give back yes
        end
        if code_point is greater than or equal to 8294 and code_point is less than or equal to 8303 then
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
        // Complete NFKC-compatibility membership table derived over every
        // Unicode scalar value whose NFKC form differs from itself. Keeping
        // this exhaustive avoids partial range lists that miss modifier
        // letters or spacing modifier symbols usable to build reserved names.
        give back is_in_sorted_ranges(code_point, NUP_NFKC_COMPATIBILITY_RANGES)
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
    to percent_decode_valid_grammar_text(value)
        // Batch decoder for values already validated as well-formed percent
        // grammar (every '%' is followed by two ASCII hex digits). Byte tokens
        // are separated with ':' so every regex match is byte-aligned, and
        // decoded tokens are prefixed with '!' so a decoded '%' can never be
        // matched again as the start of another escape in a later pass.
        set nup_pdvgt_tokens to ":" + regex.replace(hex.encode(bytes.from_text(value)), "([0-9a-f][0-9a-f])", "$1:")
        // ASCII hex digit tokens: '0'-'9' = 30-39, 'A'-'F' = 41-46,
        // 'a'-'f' = 61-66. Both letter cases share low-nibble 1..6.
        set nup_pdvgt_tokens to regex.replace(nup_pdvgt_tokens, ":25:3([0-9]):3([0-9])", ":!$1$2")
        set nup_pdvgt_tokens to regex.replace(nup_pdvgt_tokens, ":25:3([0-9]):[46]([1-6])", ":!$1~$2")
        set nup_pdvgt_tokens to regex.replace(nup_pdvgt_tokens, ":25:[46]([1-6]):3([0-9])", ":!~$1$2")
        set nup_pdvgt_tokens to regex.replace(nup_pdvgt_tokens, ":25:[46]([1-6]):[46]([1-6])", ":!~$1~$2")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, "~1", "a")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, "~2", "b")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, "~3", "c")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, "~4", "d")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, "~5", "e")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, "~6", "f")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, "!", "")
        set nup_pdvgt_tokens to text.replace(nup_pdvgt_tokens, ":", "")
        give back hex.decode(nup_pdvgt_tokens)
    end

    // Fast path for large mixed text whose percent escapes are all valid and
    // decode to ASCII bytes (< 0x80). Host-batched decode; returns nothing
    // when the text contains a stray/invalid escape or a non-ASCII escape so
    // callers fall back to the byte-accurate slow path.
    to percent_decode_lax_ascii_text(value)
        if text.index_of(value, "%") is nothing then
            give back value
        end
        if not regex.is_match(value, "\\A([^%]|%[0-7][0-9A-Fa-f])*\\z") then
            give back nothing
        end
        give back bytes.text(percent_decode_valid_grammar_text(value))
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
                if regex.is_match(nup_pdlb_text, "\\A(%[0-9A-Fa-f][0-9A-Fa-f]|[^%])*\\z") then
                    give back percent_decode_valid_grammar_text(nup_pdlb_text)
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
            set nup_sedl_tokens to regex.replace(hex.encode(data), "([0-9a-f][0-9a-f])", ":$1")
            if uri_mode is yes then
                if regex.is_match(nup_sedl_tokens, ":25:32:33|:25:33:(46|66)") then
                    refuse("unsafe decoded delimiter in " + component)
                end
                give back data
            else
                if regex.is_match(nup_sedl_tokens, ":25:32:33") then
                    refuse("unsafe decoded delimiter in fragment")
                end
                give back data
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

    to validate_percent_encoding(value, component)
        if not is_text(value) then
            give back value
        end
        if byte_length_exceeds(value, 256) then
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
        if text.count(path, "/") is greater than or equal to NUP_MAX_PATH_SEGMENTS then
            refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        end
        if text.index_of(path, ".") is nothing then
            give back path
        end
        if not regex.is_match(path, "(^|/)\\.\\.?(/|$)") then
            give back path
        end
        set nup_dots_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS - 1, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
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
        if text.count(path, "/") is greater than or equal to NUP_MAX_PATH_SEGMENTS then
            refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        end
        if text.index_of(path, ".") is nothing then
            give back path
        end
        if not regex.is_match(path, "(^|/)\\.\\.?(/|$)") then
            give back path
        end
        set nup_dots_absolute to starts_with(path, "/")
        set nup_dots_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS - 1, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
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

    to validate_decoded_bytes_layer(data, component, mode, raw_has_percent)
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
            if nup_vdbl_fast_text_ok is no then
                refuse("invalid UTF-8 lead byte")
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
                    if regex.is_match(nup_vdbl_fast_text, "[^A-Za-z0-9._/" + "\\x2d]") then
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
                    if regex.is_match(nup_vdbl_fast_text, "(^|/)\\.(/|\\z)") then
                        refuse("path traversal segment in decoded " + component)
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
                            if (mode is NUP_DECODE_MODE_URI_QUERY or (mode is NUP_DECODE_MODE_URI_ASCII and component is "query")) and nup_vdbl_byte is 39 then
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
                            if is_dot_segment_at(data, nup_vdbl_index) then
                                refuse("path traversal segment in decoded " + component)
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

    to decode_validate_pipeline(value, component, mode, max_passes, raw_validate, uri_delims, strict_frag_delims, path_check, has_authority, credential_check, allow_colon)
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
                    set nup_dvp_cred_tokens to regex.replace(hex.encode(nup_dvp_layer), "([0-9a-f][0-9a-f])", ":$1")
                    if allow_colon is no then
                        if regex.is_match(nup_dvp_cred_tokens, ":(2f|3f|23|40|3a)") then
                            refuse("unsafe character in serialized " + component)
                        end
                    else
                        if regex.is_match(nup_dvp_cred_tokens, ":(2f|3f|23|40)") then
                            refuse("unsafe character in serialized " + component)
                        end
                    end
                    set nup_dvp_cred_done to yes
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
            validate_decoded_bytes_layer(nup_dvp_layer, component, mode, nup_dvp_encoded_traversal)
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
                    if has_authority is no then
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

    to percent_decode_depth(value, limit)
        // Number of percent-decode passes this component would consume under
        // the same bounded loop as decode_validate_pipeline. limit + 1 signals
        // input that the pipeline would refuse as too deeply nested. Direct
        // callers cannot bypass the URI byte cap or raise the pass ceiling.
        if not is_text(value) then
            give back 0
        end
        if byte_length_exceeds(value, NUP_MAX_URI_LENGTH) then
            refuse("percent-decode depth input exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end
        set nup_pdd_limit to NUP_MAX_PERCENT_DECODE_PASSES
        if is_number(limit) and limit is limit and limit is less than nup_pdd_limit then
            set nup_pdd_limit to math.floor(limit)
        end
        if nup_pdd_limit is less than 0 then
            set nup_pdd_limit to 0
        end
        set nup_pdd_layer to bytes.from_text(value)
        set nup_pdd_passes to 0
        set nup_pdd_has_percent to text.index_of(value, "%") is not nothing
        while nup_pdd_has_percent
            if nup_pdd_passes is greater than or equal to nup_pdd_limit then
                give back nup_pdd_limit + 1
            end
            set nup_pdd_decoded to percent_decode_lax_bytes(nup_pdd_layer)
            if byte_lists_equal(nup_pdd_decoded, nup_pdd_layer) then
                give back nup_pdd_passes
            end
            set nup_pdd_layer to nup_pdd_decoded
            set nup_pdd_passes to nup_pdd_passes + 1
            set nup_pdd_has_percent to yes
            try
                if text.index_of(bytes.text(nup_pdd_layer), "%") is nothing then
                    set nup_pdd_has_percent to no
                end
            catch error of Runtime
                set nup_pdd_has_percent to yes
            end
        end
        give back nup_pdd_passes
    end

    to percent_normalize_large(value, component)
        // Linear-time host-batched normalization for large components.
        // Tokenize every UTF-8 byte as ':xx:' so all regex matches are byte
        // aligned, collapse each valid %HH escape into ':!HH:' with canonical
        // uppercase hex value characters, decode unreserved escapes to raw
        // byte tokens, and expand reserved escapes to '%HH' ASCII byte tokens.
        // Every intermediate scan is host-native and bounded to a constant
        // number of passes.
        set nup_pnl_tokens to ":" + regex.replace(hex.encode(bytes.from_text(value)), "([0-9a-f][0-9a-f])", "$1:")
        set nup_pnl_tokens to regex.replace(nup_pnl_tokens, ":25:3([0-9]):3([0-9])", ":!$1$2")
        set nup_pnl_tokens to regex.replace(nup_pnl_tokens, ":25:3([0-9]):[46]([1-6])", ":!$1~$2")
        set nup_pnl_tokens to regex.replace(nup_pnl_tokens, ":25:[46]([1-6]):3([0-9])", ":!~$1$2")
        set nup_pnl_tokens to regex.replace(nup_pnl_tokens, ":25:[46]([1-6]):[46]([1-6])", ":!~$1~$2")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "~1", "A")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "~2", "B")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "~3", "C")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "~4", "D")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "~5", "E")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "~6", "F")
        set nup_pnl_unreserved to "2[D-E]|3[0-9]|4[1-9A-F]|5[0-9A]|5F|6[1-9A-F]|7[0-9A]|7E"
        if component is "path" then
            // Path dots stay encoded as %2E so normalization cannot create or
            // remove dot segments that parse_uri still sees escaped.
            set nup_pnl_unreserved to "2D|3[0-9]|4[1-9A-F]|5[0-9A]|5F|6[1-9A-F]|7[0-9A]|7E"
        end
        set nup_pnl_tokens to regex.replace(nup_pnl_tokens, ":!(" + nup_pnl_unreserved + ")", ":$1")
        set nup_pnl_tokens to regex.replace(nup_pnl_tokens, ":!([0-9A-F])([0-9A-F])", ":25:<$1><$2>")
        set nup_pnl_tokens to regex.replace(nup_pnl_tokens, "<([0-9])>", "3$1")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "<A>", "41")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "<B>", "42")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "<C>", "43")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "<D>", "44")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "<E>", "45")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, "<F>", "46")
        set nup_pnl_tokens to text.replace(nup_pnl_tokens, ":", "")
        give back bytes.text(hex.decode(nup_pnl_tokens))
    end

    to percent_normalize(value, component)
        if not is_text(value) then
            give back value
        end
        validate_percent_encoding(value, component)
        if text.index_of(value, "%") is nothing then
            give back value
        end
        if byte_length_exceeds(value, 256) then
            give back percent_normalize_large(value, component)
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
            if nup_ci6_zero_count is less than 1 then
                refuse("invalid IPv6 literal")
            end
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
        if byte_length_exceeds(host, NUP_MAX_HOST_LENGTH) then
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
            if byte_length_exceeds(nup_rhp_part, NUP_MAX_HOST_LABEL_LENGTH) then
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

    to normalize_host_raw(value)
        if not is_text(value) then
            refuse("normalize_host_raw expects a text host")
        end
        if byte_length_exceeds(value, NUP_MAX_HOST_LENGTH) then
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
                if not regex.is_match(nup_nh_interior, "\\A[vV][0-9A-Fa-f]+\\.[A-Za-z0-9._~!$&'()*+,;=:-]+\\z") then
                    refuse("invalid IPvFuture host literal")
                end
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
            if nup_nh_byte is 37 then
                // Fail closed on truncated or malformed percent tails here too,
                // not only in validate_host, so direct/internal callers can
                // never emit a literal or partially escaped malformed host.
                if nup_nh_index + 2 is greater than or equal to nup_nh_total then
                    refuse("invalid percent-encoding in host")
                end
                set nup_nh_high to hex_byte_value(nup_nh_data[nup_nh_index + 1])
                set nup_nh_low to hex_byte_value(nup_nh_data[nup_nh_index + 2])
                if nup_nh_high is nothing or nup_nh_low is nothing then
                    refuse("invalid percent-encoding in host")
                end
                set nup_nh_decoded to nup_nh_high * 16 + nup_nh_low
                if not is_host_percent_byte(nup_nh_decoded) then
                    refuse("invalid percent-encoded byte in host")
                end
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
            else if is_unreserved_byte(nup_nh_byte) then
                append("nup_nh_output", lowercase_byte(nup_nh_byte))
                set nup_nh_index to nup_nh_index + 1
            else if is_reg_name_byte(nup_nh_byte) then
                // Encode raw reg-name sub-delims to one canonical spelling.
                append("nup_nh_output", 37)
                append("nup_nh_output", hex_digit_byte(math.floor(nup_nh_byte / 16)))
                append("nup_nh_output", hex_digit_byte(nup_nh_byte % 16))
                set nup_nh_index to nup_nh_index + 1
            else
                refuse("invalid character in host")
            end
        end
        set nup_nh_normalized to bytes.text(nup_nh_output)
        if byte_length_exceeds(nup_nh_normalized, NUP_MAX_HOST_LENGTH) then
            refuse("a host exceeds maximum length of " + to_text(NUP_MAX_HOST_LENGTH))
        end
        validate_reg_name_host_policy(nup_nh_normalized)
        give back nup_nh_normalized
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
        if byte_length_exceeds(value, NUP_MAX_HOST_LENGTH) then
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
        if byte_length_exceeds(value, NUP_MAX_HOST_LENGTH) then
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
        if byte_length_exceeds(host, NUP_MAX_HOST_LENGTH) then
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
            give back normalize_host_raw(host)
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
        set nup_vh_normalized to normalize_host_raw(host)
        validate_reg_name_host_policy(nup_vh_normalized)
        give back nup_vh_normalized
    end

    to normalize_host(value)
        if not is_text(value) then
            refuse("normalize_host expects a text host")
        end
        give back validate_host(value)
    end

    to normalize_path(path, relative, absolute, has_host)
        if path is "" then
            give back ""
        end
        if text.count(path, "/") is greater than or equal to NUP_MAX_PATH_SEGMENTS then
            refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        end
        if text.index_of(path, ".") is nothing then
            give back path
        end
        if not regex.is_match(path, "(^|/)\\.\\.?(/|$)") then
            give back path
        end
        set nup_np_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS - 1, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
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
        if byte_length_exceeds(value, NUP_MAX_PORT_LENGTH) then
            if regex.is_match(value, "\\A[0-9]+\\z") then
                refuse("port exceeds maximum length of " + to_text(NUP_MAX_PORT_LENGTH))
            end
            refuse("invalid port '" + escape_diagnostic(text.slice(value, 0, NUP_MAX_DIAGNOSTIC_LENGTH)) + "'")
        end
        // Validate digits and strip arbitrary leading-zero runs with native,
        // host-bounded scans before any numeric conversion. This removes the
        // per-byte interpreter loops that a near-cap 64 KiB port could use to
        // burn VM iterations while preserving canonical leading-zero parsing.
        if not regex.is_match(value, "\\A[0-9]+\\z") then
            refuse("invalid port '" + escape_diagnostic(value) + "'")
        end
        set nup_port_digits to regex.replace(value, "\\A0+", "")
        if nup_port_digits is "" then
            give back 0
        end
        if length(nup_port_digits) is greater than 5 then
            refuse("port is outside 0 to 65535")
        end
        set nup_port_number to to_number(nup_port_digits)
        if nup_port_number is greater than 65535 then
            refuse("port is outside 0 to 65535")
        end
        give back nup_port_number
    end

    to parse_authority(authority)
        if not is_text(authority) then
            refuse("authority must be text")
        end
        if byte_length_exceeds(authority, NUP_MAX_URI_LENGTH) then
            refuse("authority exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end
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

    to validate_serialized_userinfo_bounded(value, component, allow_colon, max_passes)
        if not is_text(value) then
            refuse(component + " must be text")
        end
        if byte_length_exceeds(value, NUP_MAX_URI_LENGTH) then
            refuse(component + " exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end
        give back decode_validate_pipeline(value, component, NUP_DECODE_MODE_URI_COMPONENT, max_passes, yes, no, no, no, no, yes, allow_colon)
    end

    to validate_serialized_userinfo(value, component, allow_colon)
        give back validate_serialized_userinfo_bounded(value, component, allow_colon, NUP_MAX_PERCENT_DECODE_PASSES)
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

    to checked_add_length(current, addition)
        // Running serialized-component cap checked before every concatenation
        // so hostile multi-megabyte field records cannot allocate or validate
        // repeatedly only to fail at the final URI length check.
        if addition is greater than NUP_MAX_URI_LENGTH - current then
            refuse("formatted URI exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end
        give back current + addition
    end

    to reject_trailing_empty_port(authority)
        if authority is not nothing and authority is not "" then
            if text.slice(authority, length(authority) - 1, 1) is ":" then
                refuse("invalid port ''")
            end
        end
        give back nothing
    end

    to canonical_authority_parts(parts, max_passes)
        // Empty-port compatibility policy: parse_authority treats a trailing
        // empty port ("host:") as no port, so canonical_authority and
        // format_uri drop the empty delimiter in compatibility mode.
        // Strict parse/format callers reject trailing empty ports before
        // invoking this helper so strict consumers never canonicalize a
        // refused authority. The caller supplies the shared decode-pass
        // budget and every concatenation is bounded before allocation.
        set nup_cap_output to ""
        set nup_cap_length to 0
        // Reserve the bounded userinfo/host/port slots before validating or
        // escaping any component so direct callers cannot bypass the aggregate
        // URI budget with an oversized authority record.
        if parts.userinfo is not nothing then
            if byte_length_exceeds(parts.userinfo, NUP_MAX_URI_LENGTH) then
                refuse("userinfo exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
            end
            set nup_cap_length to checked_add_length(nup_cap_length, byte_length(parts.userinfo) + 1)
        end
        if parts.host is not nothing then
            if byte_length_exceeds(parts.host, NUP_MAX_URI_LENGTH) then
                refuse("host exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
            end
            set nup_cap_length to checked_add_length(nup_cap_length, byte_length(parts.host))
        end
        if parts.port is not nothing then
            set nup_cap_port_check to to_text(parts.port)
            if byte_length_exceeds(nup_cap_port_check, NUP_MAX_URI_LENGTH) then
                refuse("port exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
            end
            set nup_cap_length to checked_add_length(nup_cap_length, 1 + byte_length(nup_cap_port_check))
        end
        set nup_cap_length to 0
        if parts.userinfo is not nothing then
            set nup_cap_userinfo to validate_serialized_userinfo_bounded(parts.userinfo, "userinfo", yes, max_passes)
            if parts.username is not nothing then
                validate_serialized_userinfo_bounded(parts.username, "username", no, max_passes)
            end
            if parts.password is not nothing then
                validate_serialized_userinfo_bounded(parts.password, "password", yes, max_passes)
            end
            set nup_cap_length to checked_add_length(nup_cap_length, byte_length(nup_cap_userinfo))
            set nup_cap_output to nup_cap_output + nup_cap_userinfo
            set nup_cap_length to checked_add_length(nup_cap_length, 1)
            set nup_cap_output to nup_cap_output + "@"
        else
            if parts.username is not nothing then
                validate_serialized_userinfo_bounded(parts.username, "username", no, max_passes)
            end
            if parts.password is not nothing then
                validate_serialized_userinfo_bounded(parts.password, "password", yes, max_passes)
            end
        end
        set nup_cap_host to parts.host
        if nup_cap_host is nothing then
            set nup_cap_host to ""
        end
        set nup_cap_length to checked_add_length(nup_cap_length, byte_length(nup_cap_host))
        set nup_cap_output to nup_cap_output + nup_cap_host
        if parts.port is not nothing then
            set nup_cap_port_text to to_text(parts.port)
            set nup_cap_length to checked_add_length(nup_cap_length, 1 + byte_length(nup_cap_port_text))
            set nup_cap_output to nup_cap_output + ":" + nup_cap_port_text
        end
        give back nup_cap_output
    end

    to canonical_authority(authority)
        give back canonical_authority_parts(parse_authority(authority), NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to canonical_component_authority(userinfo, username, password, host, port, max_passes)
        // Credential consistency is validated early by format_uri_impl before
        // component serialization, so it is not repeated here.
        if (username is not nothing or userinfo is not nothing or password is not nothing or port is not nothing) and (host is nothing or host is "") then
            refuse("an empty host cannot have userinfo or port")
        end
        set nup_cca_output to ""
        set nup_cca_length to 0
        if username is not nothing then
            set nup_cca_piece to validate_serialized_userinfo_bounded(username, "username", no, max_passes)
            set nup_cca_length to checked_add_length(nup_cca_length, byte_length(nup_cca_piece))
            set nup_cca_output to nup_cca_output + nup_cca_piece
            if password is not nothing then
                set nup_cca_length to checked_add_length(nup_cca_length, 1)
                set nup_cca_output to nup_cca_output + ":"
                set nup_cca_piece to validate_serialized_userinfo_bounded(password, "password", yes, max_passes)
                set nup_cca_length to checked_add_length(nup_cca_length, byte_length(nup_cca_piece))
                set nup_cca_output to nup_cca_output + nup_cca_piece
            end
            set nup_cca_length to checked_add_length(nup_cca_length, 1)
            set nup_cca_output to nup_cca_output + "@"
        else if userinfo is not nothing then
            set nup_cca_piece to validate_serialized_userinfo_bounded(userinfo, "userinfo", yes, max_passes)
            set nup_cca_length to checked_add_length(nup_cca_length, byte_length(nup_cca_piece) + 1)
            set nup_cca_output to nup_cca_output + nup_cca_piece + "@"
        end
        if host is not nothing then
            set nup_cca_host_text to validate_host(host)
            set nup_cca_length to checked_add_length(nup_cca_length, byte_length(nup_cca_host_text))
            set nup_cca_output to nup_cca_output + nup_cca_host_text
        end
        if port is not nothing then
            set nup_cca_port_text to require_port_field(port)
            set nup_cca_port_number to parse_port(nup_cca_port_text)
            if nup_cca_port_number is nothing then
                refuse("invalid port '" + escape_diagnostic(nup_cca_port_text) + "'")
            end
            set nup_cca_port_number_text to to_text(nup_cca_port_number)
            set nup_cca_length to checked_add_length(nup_cca_length, 1 + byte_length(nup_cca_port_number_text))
            set nup_cca_output to nup_cca_output + ":" + nup_cca_port_number_text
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
        if byte_length_exceeds(query_text, NUP_MAX_QUERY_LENGTH) then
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
            refuse("percent_decode expects text")
        end
        set nup_pd_text to value
        if text.index_of(nup_pd_text, "%") is nothing then
            if text.index_of(nup_pd_text, "+") is nothing then
                give back nup_pd_text
            end
            give back text.replace(nup_pd_text, "+", " ")
        end
        if byte_length_exceeds(nup_pd_text, 256) then
            if text.index_of(nup_pd_text, "+") is nothing then
                if regex.is_match(nup_pd_text, "\\A(%[0-9A-Fa-f][0-9A-Fa-f])+\\z") then
                    give back bytes_text_strict(hex.decode(text.replace(nup_pd_text, "%", "")))
                end
            end
            set nup_pd_fast_input to nup_pd_text
            if text.index_of(nup_pd_text, "+") is not nothing then
                set nup_pd_fast_input to text.replace(nup_pd_text, "+", " ")
            end
            if regex.is_match(nup_pd_fast_input, "\\A(%[0-9A-Fa-f][0-9A-Fa-f]|[^%])*\\z") then
                give back bytes_text_strict(percent_decode_valid_grammar_text(nup_pd_fast_input))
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

    to hex_escape_query_key_text_selective(key)
        // Host-native bulk transform for large non-alphanumeric keys: keep
        // ASCII alphanumerics literal and escape every other byte as %XX.
        // Tokenize hex pairs, rewrite alnum bytes as %HH and non-alnum bytes
        // as %25HH, then let the batch percent decoder produce the mixed
        // literal/escaped text in a constant number of interpreter steps.
        set nup_hqkts_tokens to regex.replace(hex.encode(bytes.from_text(key)), "([0-9a-f][0-9a-f])", ":$1")
        set nup_hqkts_tokens to uppercase(nup_hqkts_tokens)
        set nup_hqkts_tokens to regex.replace(nup_hqkts_tokens, ":(3[0-9]|4[1-9A-F]|5[0-9A]|6[1-9A-F]|7[0-9A])", "%$1")
        set nup_hqkts_tokens to regex.replace(nup_hqkts_tokens, ":([0-9A-F][0-9A-F])", "%25$1")
        give back bytes.text(percent_decode_valid_grammar_text(nup_hqkts_tokens))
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
        if not byte_length_exceeds(key, 256) then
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
        if byte_length_exceeds(key, NUP_MAX_COMPONENT_LENGTH) then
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
        if byte_length_exceeds(key, 256) then
            if regex.is_match(key, "\\A[A-Za-z0-9]+\\z") then
                give back key
            end
            give back hex_escape_query_key_text_selective(key)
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

    to query_pairs_from_checked_text(query_text)
        if not is_text(query_text) then
            refuse("query_pairs expects a text query string")
        end
        if byte_length_exceeds(query_text, NUP_MAX_QUERY_LENGTH) then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        if query_text is "" then
            give back []
        end
        // Enforce the separator/pair caps before text.split so a direct or
        // internal caller bypassing query_pairs_from_text cannot force an
        // unbounded split allocation with a giant '&' run.
        query_pair_count_bounded(query_text)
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

    to query_text_without_leading_delimiter(query_text)
        if starts_with(query_text, "?") then
            give back text.slice(query_text, 1, length(query_text) - 1)
        end
        give back query_text
    end

    to query_pairs_from_text(query_text)
        if not is_text(query_text) then
            refuse("query_pairs expects a text query string")
        end
        if byte_length_exceeds(query_text, NUP_MAX_QUERY_LENGTH) then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        if query_text is "" then
            give back []
        end
        validate_query_text(query_text)
        give back query_pairs_from_checked_text(query_text)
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
        set nup_qp_text to query_text_without_leading_delimiter(nup_qp_text)
        give back query_pairs_from_text(nup_qp_text)
    end

    to validate_query_record_pair(pair)
        if not is_list(pair) then
            refuse("query pair must be a list")
        end
        if length(pair) is not 2 then
            refuse("query pair must have exactly two elements")
        end
        if not is_text(pair[0]) then
            refuse("query key must be text")
        end
        if not is_text(pair[1]) then
            refuse("query value must be text")
        end
        if byte_length_exceeds(pair[0], NUP_MAX_COMPONENT_LENGTH) then
            refuse("query key exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        if byte_length_exceeds(pair[1], NUP_MAX_QUERY_LENGTH) then
            refuse("query value exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        give back pair
    end

    to validate_query_record_pair_decoded(pair)
        decode_validate_pipeline(pair[0], "query name", NUP_DECODE_MODE_CONTROL_ONLY, NUP_MAX_PERCENT_DECODE_PASSES - 1, no, no, no, no, no, no, yes)
        decode_validate_pipeline(pair[1], "query value", NUP_DECODE_MODE_CONTROL_ONLY, NUP_MAX_PERCENT_DECODE_PASSES - 1, no, no, no, no, no, no, yes)
        give back pair
    end

    to prepare_query_record_pairs(pairs, escape_all_keys)
        // Enforce shape/bounds and the aggregate serialized-size budget before
        // any decode validation or key escaping. Shared aliased references can
        // otherwise force repeated decoding/validation of the same bytes
        // before the aggregate cap is reached.
        if not is_list(pairs) then
            refuse("query pairs must be a list")
        end
        set nup_pqrp_total to length(pairs)
        if nup_pqrp_total is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        set nup_pqrp_aggregate_length to 0
        set nup_pqrp_index to 0
        while nup_pqrp_index is less than nup_pqrp_total
            set nup_pqrp_pair to validate_query_record_pair(pairs[nup_pqrp_index])
            set nup_pqrp_aggregate_length to checked_add_length(nup_pqrp_aggregate_length, byte_length(nup_pqrp_pair[0]))
            set nup_pqrp_aggregate_length to checked_add_length(nup_pqrp_aggregate_length, byte_length(nup_pqrp_pair[1]))
            set nup_pqrp_index to nup_pqrp_index + 1
        end
        set nup_pqrp_keys to []
        set nup_pqrp_index to 0
        while nup_pqrp_index is less than nup_pqrp_total
            set nup_pqrp_pair to pairs[nup_pqrp_index]
            if escape_all_keys is yes then
                set nup_pqrp_key to sanitize_query_record_key_strict(nup_pqrp_pair[0])
            else
                set nup_pqrp_key to sanitize_query_record_key(nup_pqrp_pair[0])
            end
            set nup_pqrp_escaped_extra to byte_length(nup_pqrp_key) - byte_length(nup_pqrp_pair[0])
            if nup_pqrp_escaped_extra is greater than 0 then
                set nup_pqrp_aggregate_length to checked_add_length(nup_pqrp_aggregate_length, nup_pqrp_escaped_extra)
            end
            append("nup_pqrp_keys", nup_pqrp_key)
            set nup_pqrp_index to nup_pqrp_index + 1
        end
        give back {keys: nup_pqrp_keys}
    end

    to query_record_from_public_pairs(pairs, escape_all_keys)
        if not is_list(pairs) then
            refuse("query pairs must be a list")
        end
        set nup_qrpp_prepared to prepare_query_record_pairs(pairs, escape_all_keys)
        set nup_qrpp_keys to nup_qrpp_prepared.keys
        set nup_qrpp_total to length(pairs)
        set nup_qrpp_index to 0
        while nup_qrpp_index is less than nup_qrpp_total
            validate_query_record_pair_decoded(pairs[nup_qrpp_index])
            set nup_qrpp_index to nup_qrpp_index + 1
        end
        if nup_qrpp_total is 0 then
            give back entries_to_record([])
        end
        set nup_qrpp_seen to collections.defaultdict(nothing)
        set nup_qrpp_last_values to collections.defaultdict(nothing)
        set nup_qrpp_names to []
        set nup_qrpp_index to 0
        while nup_qrpp_index is less than nup_qrpp_total
            set nup_qrpp_key to nup_qrpp_keys[nup_qrpp_index]
            if collections.get(nup_qrpp_seen, nup_qrpp_key).value is nothing then
                append("nup_qrpp_names", nup_qrpp_key)
                set nup_qrpp_seen to collections.put(nup_qrpp_seen, nup_qrpp_key, yes)
            end
            set nup_qrpp_last_values to collections.put(nup_qrpp_last_values, nup_qrpp_key, pairs[nup_qrpp_index][1])
            set nup_qrpp_index to nup_qrpp_index + 1
        end
        set nup_qrpp_values to []
        for each nup_qrpp_name in nup_qrpp_names
            append("nup_qrpp_values", collections.get(nup_qrpp_last_values, nup_qrpp_name).value)
        end
        give back collections.namedtuple(nup_qrpp_names, nup_qrpp_values)
    end

    to query_record_from_validated_pairs(pairs)
        if not is_list(pairs) then
            refuse("query pairs must be a list")
        end
        set nup_qr_total to length(pairs)
        if nup_qr_total is 0 then
            give back entries_to_record([])
        end
        if nup_qr_total is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        set nup_qr_seen to collections.defaultdict(nothing)
        set nup_qr_last_values to collections.defaultdict(nothing)
        set nup_qr_names to []
        set nup_qr_aggregate_length to 0
        set nup_qr_index to 0
        while nup_qr_index is less than nup_qr_total
            set nup_qr_pair to validate_query_record_pair(pairs[nup_qr_index])
            set nup_qr_raw_key_length to byte_length(nup_qr_pair[0])
            set nup_qr_aggregate_length to checked_add_length(nup_qr_aggregate_length, nup_qr_raw_key_length)
            set nup_qr_aggregate_length to checked_add_length(nup_qr_aggregate_length, byte_length(nup_qr_pair[1]))
            set nup_qr_key to sanitize_query_record_key(nup_qr_pair[0])
            set nup_qr_escaped_extra to byte_length(nup_qr_key) - nup_qr_raw_key_length
            if nup_qr_escaped_extra is greater than 0 then
                set nup_qr_aggregate_length to checked_add_length(nup_qr_aggregate_length, nup_qr_escaped_extra)
            end
            if collections.get(nup_qr_seen, nup_qr_key).value is nothing then
                append("nup_qr_names", nup_qr_key)
                set nup_qr_seen to collections.put(nup_qr_seen, nup_qr_key, yes)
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

    to query_record_from_pairs(pairs)
        give back query_record_from_public_pairs(pairs, no)
    end

    to query_key_duplicate_fingerprint(key)
        // Pair keys arrive after query_pairs decoded one layer. Fingerprint the
        // fully recursively decoded key bytes so multi-encoded aliases such as
        // a and %2561 (decoding to a, %61, then a) cannot bypass uniqueness.
        // Match the remaining decode budget used by validate_decoded_query_pairs.
        set nup_qkdf_layer to bytes.from_text(key)
        set nup_qkdf_limit to NUP_MAX_PERCENT_DECODE_PASSES - 1
        set nup_qkdf_passes to 0
        set nup_qkdf_has_percent to text.index_of(key, "%") is not nothing
        while nup_qkdf_has_percent
            set nup_qkdf_decoded to percent_decode_lax_bytes(nup_qkdf_layer)
            if byte_lists_equal(nup_qkdf_decoded, nup_qkdf_layer) then
                set nup_qkdf_has_percent to no
            else
                if nup_qkdf_passes is greater than or equal to nup_qkdf_limit then
                    refuse("percent-encoding nesting too deep in query name")
                end
                set nup_qkdf_layer to nup_qkdf_decoded
                set nup_qkdf_passes to nup_qkdf_passes + 1
                try
                    set nup_qkdf_text to bytes.text(nup_qkdf_layer)
                    if text.index_of(nup_qkdf_text, "%") is nothing then
                        set nup_qkdf_has_percent to no
                    end
                catch error of Runtime
                    set nup_qkdf_has_percent to yes
                end
            end
        end
        give back hex.encode(nup_qkdf_layer)
    end

    to validate_unique_query_pairs(pairs)
        set nup_vuqp_seen to collections.defaultdict(nothing)
        for each nup_vuqp_pair in pairs
            set nup_vuqp_key to nup_vuqp_pair[0]
            if not is_text(nup_vuqp_key) then
                refuse("query key must be text")
            end
            set nup_vuqp_fingerprint to query_key_duplicate_fingerprint(nup_vuqp_key)
            if collections.get(nup_vuqp_seen, nup_vuqp_fingerprint).value is not nothing then
                refuse("duplicate query key '" + escape_diagnostic(nup_vuqp_key) + "'")
            end
            set nup_vuqp_seen to collections.put(nup_vuqp_seen, nup_vuqp_fingerprint, yes)
        end
        give back pairs
    end

    to sanitize_query_record_key_strict(key)
        if not is_text(key) then
            refuse("query key must be text")
        end
        if byte_length_exceeds(key, NUP_MAX_COMPONENT_LENGTH) then
            refuse("query key exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        if key is "" then
            give back "%"
        end
        give back hex_escape_query_key_bytes(bytes.from_text(key))
    end

    to query_record_from_validated_pairs_escaped(pairs, escape_all_keys)
        if not is_list(pairs) then
            refuse("query pairs must be a list")
        end
        set nup_qrfe_total to length(pairs)
        if nup_qrfe_total is 0 then
            give back entries_to_record([])
        end
        if nup_qrfe_total is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        set nup_qrfe_seen to collections.defaultdict(nothing)
        set nup_qrfe_last_values to collections.defaultdict(nothing)
        set nup_qrfe_names to []
        set nup_qrfe_aggregate_length to 0
        set nup_qrfe_index to 0
        while nup_qrfe_index is less than nup_qrfe_total
            set nup_qrfe_pair to validate_query_record_pair(pairs[nup_qrfe_index])
            set nup_qrfe_raw_key_length to byte_length(nup_qrfe_pair[0])
            set nup_qrfe_aggregate_length to checked_add_length(nup_qrfe_aggregate_length, nup_qrfe_raw_key_length)
            set nup_qrfe_aggregate_length to checked_add_length(nup_qrfe_aggregate_length, byte_length(nup_qrfe_pair[1]))
            if escape_all_keys is yes then
                set nup_qrfe_key to sanitize_query_record_key_strict(nup_qrfe_pair[0])
            else
                set nup_qrfe_key to sanitize_query_record_key(nup_qrfe_pair[0])
            end
            set nup_qrfe_escaped_extra to byte_length(nup_qrfe_key) - nup_qrfe_raw_key_length
            if nup_qrfe_escaped_extra is greater than 0 then
                set nup_qrfe_aggregate_length to checked_add_length(nup_qrfe_aggregate_length, nup_qrfe_escaped_extra)
            end
            if collections.get(nup_qrfe_seen, nup_qrfe_key).value is nothing then
                append("nup_qrfe_names", nup_qrfe_key)
                set nup_qrfe_seen to collections.put(nup_qrfe_seen, nup_qrfe_key, yes)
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

    to query_record_from_pairs_escaped(pairs, escape_all_keys)
        give back query_record_from_public_pairs(pairs, escape_all_keys)
    end

    to require_strict_query_text(query, entry_name)
        if not is_text(query) then
            refuse(entry_name + " expects a text query string")
        end
        give back query
    end

    to query_pairs_unique(query)
        set nup_qpu_query to require_strict_query_text(query, "query_pairs_unique")
        set nup_qpu_pairs to query_pairs(nup_qpu_query)
        give back validate_unique_query_pairs(nup_qpu_pairs)
    end

    to query_record(query)
        set nup_qr_legacy_pairs to query_pairs(query)
        for each nup_qr_legacy_pair in nup_qr_legacy_pairs
            validate_query_record_pair(nup_qr_legacy_pair)
        end
        give back query_record_from_validated_pairs(nup_qr_legacy_pairs)
    end

    to percent_decode_component_bytes(value)
        if byte_length_exceeds(value, 256) then
            if regex.is_match(value, "\\A(%[0-9A-Fa-f][0-9A-Fa-f]|[^%])*\\z") then
                give back bytes_text_strict(percent_decode_valid_grammar_text(value))
            end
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
        if byte_length_exceeds(value, 256) then
            if text.index_of(value, "%") is nothing then
                give back value
            end
            if regex.is_match(value, "\\A(%[0-9A-Fa-f][0-9A-Fa-f]|[^%])*\\z") then
                give back bytes_text_strict(percent_decode_valid_grammar_text(value))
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
    to reject_raw_literal_whitespace_or_hash(value, component)
        // Literal ASCII whitespace and a raw '#' are never valid inside a
        // URI component, even in permissive/default mode: surrounding SP/HTAB/
        // CR/LF is trimmed once at the URI boundary by parse_uri, while any
        // interior literal whitespace or fragment introducer would either
        // split the URI or emit a malformed non-interoperable reference.
        // Percent-encoded printable spaces such as %20 remain valid payload.
        if not is_text(value) then
            give back value
        end
        if text.index_of(value, " ") is not nothing then
            refuse("invalid character in " + component)
        end
        if text.index_of(value, "\t") is not nothing then
            refuse("invalid character in " + component)
        end
        if text.index_of(value, "\n") is not nothing then
            refuse("invalid character in " + component)
        end
        if text.index_of(value, "\r") is not nothing then
            refuse("invalid character in " + component)
        end
        if text.index_of(value, bytes.text([11])) is not nothing then
            refuse("invalid character in " + component)
        end
        if text.index_of(value, bytes.text([12])) is not nothing then
            refuse("invalid character in " + component)
        end
        if text.index_of(value, "#") is not nothing then
            refuse("invalid character in " + component)
        end
        give back value
    end

    to validate_decoded_uri_component_bounded(value, component, has_authority, max_passes)
        if not is_text(value) then
            refuse(component + " must be text")
        end
        reject_raw_literal_whitespace_or_hash(value, component)
        set nup_vduc_uri_delims to no
        if component is "path" or component is "query" then
            set nup_vduc_uri_delims to yes
        end
        set nup_vduc_path_check to no
        if component is "path" then
            set nup_vduc_path_check to yes
        end
        give back decode_validate_pipeline(value, component, NUP_DECODE_MODE_URI_COMPONENT, max_passes, yes, nup_vduc_uri_delims, no, nup_vduc_path_check, has_authority, no, yes)
    end

    to validate_decoded_uri_component(value, component, has_authority)
        give back validate_decoded_uri_component_bounded(value, component, has_authority, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to validate_decoded_fragment_component_bounded(value, max_passes)
        if not is_text(value) then
            refuse("fragment must be text")
        end
        reject_raw_literal_whitespace_or_hash(value, "fragment")
        give back decode_validate_pipeline(value, "fragment", NUP_DECODE_MODE_CONTROL_ONLY, max_passes, yes, no, no, no, no, no, yes)
    end

    to validate_decoded_fragment_component(value)
        give back validate_decoded_fragment_component_bounded(value, NUP_MAX_PERCENT_DECODE_PASSES)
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

    to validate_recursive_decoded_bytes_bounded(value, component, mode, max_passes)
        give back decode_validate_pipeline(value, component, mode, max_passes, no, no, no, no, no, no, yes)
    end

    to validate_recursive_decoded_bytes(value, component, mode)
        give back validate_recursive_decoded_bytes_bounded(value, component, mode, NUP_MAX_PERCENT_DECODE_PASSES)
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

    to validate_uri_ascii_component_impl_ex_bounded(value, component, has_authority, strict_fragment, max_passes)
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
        if byte_length_exceeds(value, NUP_MAX_COMPONENT_LENGTH) then
            refuse(nup_vuac_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        reject_raw_literal_whitespace_or_hash(value, nup_vuac_label)
        validate_percent_encoding(value, nup_vuac_label)
        // Component-specific raw grammar runs identically at every input
        // length (including <=256 bytes) before the decoded pipeline. Large
        // values use host-native regex scans instead of a per-byte loop.
        if byte_length_exceeds(value, 256) then
            set nup_vuac_fast_text to value
            if text.index_of(value, "%") is not nothing then
                set nup_vuac_fast_text to text.replace(value, "%", "")
            end
            if regex.is_match(nup_vuac_fast_text, "[^\\x00-\\x7F]") then
                refuse("non-ASCII character in " + nup_vuac_label)
            end
            set nup_vuac_allowed to "\\A[A-Za-z0-9._~!$&'()*+,;=-]*\\z"
            if component is "userinfo" or component is "password" then
                set nup_vuac_allowed to "\\A[A-Za-z0-9._~!$&'()*+,;=:-]*\\z"
            else if component is "path" then
                set nup_vuac_allowed to "\\A[A-Za-z0-9._~!$&'()*+,;=:@/-]*\\z"
            else if component is "query" or component is "fragment" then
                set nup_vuac_allowed to "\\A[A-Za-z0-9._~!$&'()*+,;=:@/?-]*\\z"
            end
            if not regex.is_match(nup_vuac_fast_text, nup_vuac_allowed) then
                refuse("invalid ASCII character in " + nup_vuac_label)
            end
        else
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
        give back decode_validate_pipeline(value, nup_vuac_label, NUP_DECODE_MODE_URI_ASCII, max_passes, no, nup_vuac_uri_delims, nup_vuac_strict_frag, nup_vuac_path_check, has_authority, nup_vuac_credential_check, nup_vuac_allow_colon)
    end

    to validate_uri_ascii_component_impl_ex(value, component, has_authority, strict_fragment)
        give back validate_uri_ascii_component_impl_ex_bounded(value, component, has_authority, strict_fragment, NUP_MAX_PERCENT_DECODE_PASSES)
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
        if byte_length_exceeds(value, NUP_MAX_COMPONENT_LENGTH) then
            refuse(nup_vdbc_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        give back validate_recursive_decoded_bytes_bounded(value, nup_vdbc_label, NUP_DECODE_MODE_SAFE_BOUNDARY, max_passes)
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
        if byte_length_exceeds(value, NUP_MAX_COMPONENT_LENGTH) then
            refuse(nup_vdcls_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        give back validate_recursive_decoded_bytes_bounded(value, nup_vdcls_label, NUP_DECODE_MODE_CLI_SAFE, max_passes)
    end

    to validate_decoded_cli_safe_component(value, component)
        give back validate_decoded_cli_safe_component_bounded(value, component, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to query_pairs_cli_safe(query)
        set nup_qpcs_query to require_strict_query_text(query, "query_pairs_cli_safe")
        set nup_qpcs_pairs to query_pairs(nup_qpcs_query)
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

    to validate_decoded_query_pairs_uri_bounded(pairs, max_passes)
        set nup_vdqpu_remaining to 0
        if max_passes is greater than 1 then
            set nup_vdqpu_remaining to max_passes - 1
        end
        for each nup_vdqpu_pair in pairs
            if not is_text(nup_vdqpu_pair[0]) then
                refuse("query name must be text")
            end
            validate_recursive_decoded_bytes_bounded(nup_vdqpu_pair[0], "query name", NUP_DECODE_MODE_URI_QUERY, nup_vdqpu_remaining)
            if not is_text(nup_vdqpu_pair[1]) then
                refuse("query value must be text")
            end
            validate_recursive_decoded_bytes_bounded(nup_vdqpu_pair[1], "query value", NUP_DECODE_MODE_URI_QUERY, nup_vdqpu_remaining)
        end
        give back pairs
    end

    to validate_decoded_query_pairs_uri(pairs)
        give back validate_decoded_query_pairs_uri_bounded(pairs, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to validate_decoded_query_component_bounded(value, component, max_passes)
        if not is_text(component) then
            refuse("component label must be text")
        end
        set nup_dqc_label to escape_diagnostic(component)
        if not is_text(value) then
            refuse(nup_dqc_label + " must be text")
        end
        if byte_length_exceeds(value, NUP_MAX_COMPONENT_LENGTH) then
            refuse(nup_dqc_label + " exceeds maximum length of " + to_text(NUP_MAX_COMPONENT_LENGTH))
        end
        // Recursive control/Unicode validation runs in one linear traversal
        // over decoded layers instead of re-entering recursion per layer.
        give back decode_validate_pipeline(value, nup_dqc_label, NUP_DECODE_MODE_CONTROL_ONLY, max_passes, no, no, no, no, no, no, yes)
    end

    to validate_decoded_query_component(value, component)
        give back validate_decoded_query_component_bounded(value, component, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to query_pairs_boundary(query)
        set nup_qpb_query to require_strict_query_text(query, "query_pairs_boundary")
        set nup_qpb_pairs to query_pairs(nup_qpb_query)
        give back validate_decoded_query_pairs_boundary(nup_qpb_pairs)
    end

    to validate_recursively_decoded_text(value, component)
        // Pair values arrive one layer already decoded by query_pairs, so the
        // remaining budget shares the same 8-pass total nesting ceiling.
        give back validate_decoded_query_component_bounded(value, component, NUP_MAX_PERCENT_DECODE_PASSES - 1)
    end

    // Control/Unicode filter only. Duplicate-key refusal belongs to
    // validate_unique_query_pairs/query_pairs_unique/query_record_strict, and
    // record-key escaping belongs to query_record_strict; this helper keeps
    // the ordered duplicate-preserving pair contract of query_pairs_strict.
    to validate_decoded_query_pairs(pairs)
        for each nup_vdqp_pair in pairs
            validate_recursively_decoded_text(nup_vdqp_pair[0], "query name")
            validate_recursively_decoded_text(nup_vdqp_pair[1], "query value")
        end
        give back pairs
    end

    // Public exported boundary: unlike the internal checked helper used by
    // permissive query_pairs/parse_uri compatibility paths, this entry point
    // enforces both raw character validation and decoded control/Unicode
    // validation so direct callers cannot smuggle CRLF/headers.
    to query_pairs_from_prevalidated_text(query_text)
        if not is_text(query_text) then
            refuse("query_pairs expects a text query string")
        end
        if byte_length_exceeds(query_text, NUP_MAX_QUERY_LENGTH) then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        if query_text is "" then
            give back []
        end
        validate_query_text(query_text)
        set nup_qpfp_pairs to query_pairs_from_checked_text(query_text)
        give back validate_decoded_query_pairs(nup_qpfp_pairs)
    end

    to query_record_strict(query)
        set nup_qrs_query to require_strict_query_text(query, "query_record_strict")
        set nup_qrs_pairs to query_pairs(nup_qrs_query)
        validate_unique_query_pairs(nup_qrs_pairs)
        validate_decoded_query_pairs(nup_qrs_pairs)
        give back query_record_from_pairs_escaped(nup_qrs_pairs, yes)
    end

    to query_pairs_strict(query)
        set nup_qps_query to require_strict_query_text(query, "query_pairs_strict")
        set nup_qps_pairs to query_pairs(nup_qps_query)
        // Strict query validation is the recursive control/Unicode filter.
        // It preserves duplicate names as ordered [name, value] pairs; use
        // query_pairs_unique to refuse duplicates and query_record_strict for
        // the escaped-key record contract. Delimiter and traversal boundaries
        // live in query_pairs_safe.
        give back validate_decoded_query_pairs(nup_qps_pairs)
    end

    to query_pairs_safe(query)
        set nup_qpsafe_query to require_strict_query_text(query, "query_pairs_safe")
        set nup_qpsafe_pairs to query_pairs(nup_qpsafe_query)
        give back validate_decoded_query_pairs_boundary(nup_qpsafe_pairs)
    end

    to format_uri_impl(parts, revalidate, allow_ambiguous_path, max_passes, reject_empty_port, reject_duplicate_query_keys)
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
        set nup_fmt_output_length to 0

        validate_credential_consistency(nup_fmt_userinfo, nup_fmt_username, nup_fmt_password)
        if nup_fmt_scheme is not nothing then
            if byte_length_exceeds(nup_fmt_scheme, NUP_MAX_URI_LENGTH) then
                refuse("scheme exceeds maximum length")
            end
        end
        if nup_fmt_authority is not nothing then
            if byte_length_exceeds(nup_fmt_authority, NUP_MAX_URI_LENGTH) then
                refuse("authority exceeds maximum length")
            end
        end
        if nup_fmt_userinfo is not nothing then
            if byte_length_exceeds(nup_fmt_userinfo, NUP_MAX_URI_LENGTH) then
                refuse("userinfo exceeds maximum length")
            end
        end
        if nup_fmt_username is not nothing then
            if byte_length_exceeds(nup_fmt_username, NUP_MAX_URI_LENGTH) then
                refuse("username exceeds maximum length")
            end
        end
        if nup_fmt_password is not nothing then
            if byte_length_exceeds(nup_fmt_password, NUP_MAX_URI_LENGTH) then
                refuse("password exceeds maximum length")
            end
        end
        if nup_fmt_host is not nothing then
            if byte_length_exceeds(nup_fmt_host, NUP_MAX_URI_LENGTH) then
                refuse("host exceeds maximum length")
            end
        end
        if nup_fmt_port is not nothing then
            if is_text(nup_fmt_port) then
                if byte_length_exceeds(nup_fmt_port, NUP_MAX_URI_LENGTH) then
                    refuse("port exceeds maximum length")
                end
            end
        end
        if nup_fmt_path is not nothing then
            if byte_length_exceeds(nup_fmt_path, NUP_MAX_URI_LENGTH) then
                refuse("path exceeds maximum length")
            end
            if text.count(nup_fmt_path, "/") is greater than or equal to NUP_MAX_PATH_SEGMENTS then
                refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
            end
        end
        if nup_fmt_query is not nothing then
            if byte_length_exceeds(nup_fmt_query, NUP_MAX_QUERY_LENGTH) then
                refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
            end
        end
        if nup_fmt_fragment is not nothing then
            if byte_length_exceeds(nup_fmt_fragment, NUP_MAX_URI_LENGTH) then
                refuse("fragment exceeds maximum length")
            end
        end

        if nup_fmt_password is not nothing and nup_fmt_username is nothing then
            refuse("password requires a username")
        end

        set nup_fmt_has_scheme to no
        set nup_fmt_scheme_lower to nothing
        if nup_fmt_scheme is not nothing and nup_fmt_scheme is not "" then
            if not is_scheme(nup_fmt_scheme) then
                refuse("invalid scheme '" + escape_diagnostic(nup_fmt_scheme) + "'")
            end
            set nup_fmt_has_scheme to yes
            set nup_fmt_scheme_lower to lowercase(nup_fmt_scheme)
            set nup_fmt_scheme_piece to nup_fmt_scheme_lower + ":"
            set nup_fmt_output_length to checked_add_length(nup_fmt_output_length, byte_length(nup_fmt_scheme_piece))
            set nup_fmt_output to nup_fmt_output + nup_fmt_scheme_piece
        end

        set nup_fmt_has_authority_parts to no
        if nup_fmt_username is not nothing or nup_fmt_userinfo is not nothing or nup_fmt_host is not nothing or nup_fmt_port is not nothing then
            set nup_fmt_has_authority_parts to yes
        end
        set nup_fmt_has_authority to nup_fmt_authority is not nothing or nup_fmt_has_authority_parts
        set nup_fmt_authority_parts to nothing
        set nup_fmt_authority_canonical to nothing
        if reject_empty_port is yes then
            // Strict formatting rejects a trailing empty port in either the
            // raw authority or the serialized component authority before any
            // canonicalization can silently drop the delimiter.
            if nup_fmt_authority is not nothing then
                reject_trailing_empty_port(nup_fmt_authority)
            end
            if nup_fmt_port is not nothing and is_text(nup_fmt_port) and nup_fmt_port is "" then
                refuse("invalid port ''")
            end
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
                set nup_fmt_authority_parts to parse_authority(nup_fmt_authority)
                if nup_fmt_authority_parts.host is nothing or nup_fmt_authority_parts.host is "" then
                    refuse("scheme '" + nup_fmt_scheme_lower + "' requires a non-empty host")
                end
            end
        end
        if nup_fmt_authority is not nothing then
            if nup_fmt_authority_parts is nothing then
                set nup_fmt_authority_parts to parse_authority(nup_fmt_authority)
            end
            // Canonicalize and validate the raw authority exactly once under
            // the shared decode-pass budget instead of reparsing it for the
            // output, component conflict check, path checks, and scheme check.
            set nup_fmt_authority_canonical to canonical_authority_parts(nup_fmt_authority_parts, max_passes)
        end

        if nup_fmt_has_authority then
            set nup_fmt_output_length to checked_add_length(nup_fmt_output_length, 2)
            set nup_fmt_output to nup_fmt_output + "//"
            if nup_fmt_has_authority_parts is no then
                set nup_fmt_output_length to checked_add_length(nup_fmt_output_length, byte_length(nup_fmt_authority_canonical))
                set nup_fmt_output to nup_fmt_output + nup_fmt_authority_canonical
            else
                set nup_fmt_component_authority to canonical_component_authority(nup_fmt_userinfo, nup_fmt_username, nup_fmt_password, nup_fmt_host, nup_fmt_port, max_passes)
                if nup_fmt_authority is not nothing then
                    set nup_fmt_has_credentials to no
                    if nup_fmt_userinfo is not nothing or nup_fmt_username is not nothing or nup_fmt_password is not nothing or text.index_of(nup_fmt_authority, "@") is not nothing then
                        set nup_fmt_has_credentials to yes
                    end
                    if nup_fmt_has_credentials is yes then
                        if fixed_work_text_equal(nup_fmt_authority_canonical, nup_fmt_component_authority) is no then
                            refuse("authority conflicts with component fields")
                        end
                    else if nup_fmt_authority_canonical is not nup_fmt_component_authority then
                        refuse("authority conflicts with component fields")
                    end
                end
                set nup_fmt_output_length to checked_add_length(nup_fmt_output_length, byte_length(nup_fmt_component_authority))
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
                else if nup_fmt_authority_parts is not nothing then
                    if nup_fmt_authority_parts.host is not nothing and nup_fmt_authority_parts.host is not "" then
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
                validate_decoded_uri_component_bounded(nup_fmt_path_text, "path", nup_fmt_effective_authority, max_passes)
            end
            if text.index_of(nup_fmt_path_text, "?") is not nothing then
                refuse("invalid character in path")
            end
            if text.index_of(nup_fmt_path_text, "#") is not nothing then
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
                        if nup_fmt_authority_parts is not nothing and nup_fmt_authority_parts.host is "" then
                            refuse("an empty authority cannot have a path beginning with '//'")
                        end
                    end
                end
            end
            set nup_fmt_output_length to checked_add_length(nup_fmt_output_length, byte_length(nup_fmt_path_text))
            set nup_fmt_output to nup_fmt_output + nup_fmt_path_text
        end

        if nup_fmt_query is not nothing then
            set nup_fmt_query_text to nup_fmt_query
            if revalidate is yes then
                set nup_fmt_query_effective to query_text_without_leading_delimiter(nup_fmt_query_text)
                validate_query_structure(nup_fmt_query_effective)
                validate_decoded_uri_component_bounded(nup_fmt_query_effective, "query", nup_fmt_has_authority, max_passes)
                set nup_fmt_query_pairs to query_pairs_from_checked_text(nup_fmt_query_effective)
                validate_decoded_query_pairs_uri_bounded(nup_fmt_query_pairs, max_passes)
                if reject_duplicate_query_keys is yes then
                    validate_unique_query_pairs(nup_fmt_query_pairs)
                end
            end
            if text.index_of(nup_fmt_query_text, "#") is not nothing then
                refuse("invalid character in query")
            end
            set nup_fmt_output_length to checked_add_length(nup_fmt_output_length, 1 + byte_length(nup_fmt_query_text))
            set nup_fmt_output to nup_fmt_output + "?" + nup_fmt_query_text
        end

        if nup_fmt_fragment is not nothing then
            set nup_fmt_fragment_text to nup_fmt_fragment
            if revalidate is yes then
                validate_decoded_fragment_component_bounded(nup_fmt_fragment_text, max_passes)
            end
            set nup_fmt_output_length to checked_add_length(nup_fmt_output_length, 1 + byte_length(nup_fmt_fragment_text))
            set nup_fmt_output to nup_fmt_output + "#" + nup_fmt_fragment_text
        end

        give back nup_fmt_output
    end

    to format_uri(parts)
        give back format_uri_impl(parts, yes, no, NUP_MAX_PERCENT_DECODE_PASSES, no, no)
    end

    to parse_uri_impl(raw, strict_ascii, normalize_dots, canonicalize_authority, reject_duplicate_keys, reject_empty_port, escape_all_keys, allow_ambiguous_path, build_href, max_passes)
        if not is_text(raw) then
            refuse("parse_uri expects a text URI")
        end
        if byte_length_exceeds(raw, NUP_MAX_URI_LENGTH) then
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
                validate_uri_ascii_component_impl_ex_bounded(nup_parse_fragment, "fragment", no, yes, max_passes)
            else
                validate_decoded_fragment_component_bounded(nup_parse_fragment, max_passes)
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
            set nup_parse_canonical_authority to canonical_authority_parts(nup_parse_authority_parts, max_passes)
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
            validate_serialized_userinfo_bounded(nup_parse_userinfo, "userinfo", yes, max_passes)
        end
        if nup_parse_username is not nothing then
            validate_serialized_userinfo_bounded(nup_parse_username, "username", no, max_passes)
        end
        if nup_parse_password is not nothing then
            validate_serialized_userinfo_bounded(nup_parse_password, "password", yes, max_passes)
        end
        if strict_ascii is yes then
            if nup_parse_userinfo is not nothing then
                validate_uri_ascii_component_impl_ex_bounded(nup_parse_userinfo, "userinfo", no, no, max_passes)
            end
            if nup_parse_username is not nothing then
                validate_uri_ascii_component_impl_ex_bounded(nup_parse_username, "username", no, no, max_passes)
            end
            if nup_parse_password is not nothing then
                validate_uri_ascii_component_impl_ex_bounded(nup_parse_password, "password", no, no, max_passes)
            end
        end

        set nup_parse_has_authority to no
        if nup_parse_authority is not nothing and nup_parse_host is not nothing and nup_parse_host is not "" then
            set nup_parse_has_authority to yes
        end
        if strict_ascii is yes then
            validate_uri_ascii_component_impl_ex_bounded(nup_parse_text, "path", nup_parse_has_authority, no, max_passes)
        else
            validate_decoded_uri_component_bounded(nup_parse_text, "path", nup_parse_has_authority, max_passes)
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
            set nup_parse_query_effective to query_text_without_leading_delimiter(nup_parse_query)
            if strict_ascii is yes then
                validate_uri_ascii_component_impl_ex_bounded(nup_parse_query_effective, "query", no, no, max_passes)
            else
                validate_decoded_uri_component_bounded(nup_parse_query_effective, "query", nup_parse_authority is not nothing, max_passes)
            end
            validate_query_structure(nup_parse_query_effective)
            set nup_parse_pairs to query_pairs_from_checked_text(nup_parse_query_effective)
            validate_decoded_query_pairs_uri_bounded(nup_parse_pairs, max_passes)
            if reject_duplicate_keys is yes then
                validate_unique_query_pairs(nup_parse_pairs)
            end
            set nup_parse_params to query_record_from_validated_pairs_escaped(nup_parse_pairs, escape_all_keys)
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
        // Public parse boundary revalidates a transformed or budget-limited
        // final serialized href under the same decode-pass budget. In plain
        // default parse the serialized components are the exact already
        // validated values, so avoid a redundant second decode pass across
        // the compatibility matrix while strict/ascii/format-reparse paths
        // still fully revalidate the assembled string.
        if build_href is yes then
            set nup_parse_revalidate to no
            if strict_ascii is yes or normalize_dots is yes or canonicalize_authority is yes or max_passes is not NUP_MAX_PERCENT_DECODE_PASSES then
                set nup_parse_revalidate to yes
            end
            set nup_parse_result.href to format_uri_impl(nup_parse_result, nup_parse_revalidate, allow_ambiguous_path, max_passes, reject_empty_port, reject_duplicate_keys)
        end
        give back nup_parse_result
    end

    to parse_uri(raw)
        give back parse_uri_impl(raw, no, no, no, no, no, no, no, yes, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to parse_uri_strict(raw)
        give back parse_uri_impl(raw, yes, yes, yes, yes, yes, yes, no, yes, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to parse_uri_ascii(raw)
        give back parse_uri_impl(raw, yes, yes, yes, yes, yes, yes, no, yes, NUP_MAX_PERCENT_DECODE_PASSES)
    end

    to format_uri_strict(parts)
        // Strict formatter: output must be accepted unchanged by
        // parse_uri_strict, so encoded fragment '#' (%23/%2523), non-ASCII
        // raw bytes, trailing empty ports, and permissive-only syntax fail
        // closed at format time. Each bounded traversal keeps its own 8-pass
        // per-component ceiling so every input strict parsing accepts is also
        // format-strict accepted; running serialized-output caps and bounded
        // per-component traversals bound total work without subtracting one
        // component's depth from an unrelated component's budget.
        set nup_fmt_strict_output to format_uri_impl(parts, yes, no, NUP_MAX_PERCENT_DECODE_PASSES, yes, yes)
        // Reparse the emitted text through the full strict parser and return
        // the canonical serialization it produces. This guarantees the
        // documented contract that format_uri_strict output is accepted
        // unchanged by parse_uri_strict, including dot-segment removal and
        // authority canonicalization.
        set nup_fmt_strict_reparsed to parse_uri_impl(nup_fmt_strict_output, yes, yes, yes, yes, yes, yes, no, yes, NUP_MAX_PERCENT_DECODE_PASSES)
        give back nup_fmt_strict_reparsed.href
    end

    to default_port(scheme)
        if scheme is nothing then
            give back nothing
        end
        if not is_text(scheme) then
            refuse("default_port expects a text scheme or nothing")
        end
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

        set nup_norm_parsed to parse_uri_impl(nup_norm_input, no, no, no, no, no, no, no, no, NUP_MAX_PERCENT_DECODE_PASSES)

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
        give back format_uri_impl(nup_norm_result, yes, no, NUP_MAX_PERCENT_DECODE_PASSES, no, no)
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
        set nup_rrp_base_parts to split_bounded(base_path, "/", NUP_MAX_PATH_SEGMENTS - 1, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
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
            set nup_rrp_segments to split_bounded(reference_path, "/", NUP_MAX_PATH_SEGMENTS - 1, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        else
            set nup_rrp_base_index to 0
            while nup_rrp_base_index is less than nup_rrp_base_limit
                append("nup_rrp_segments", nup_rrp_base_parts[nup_rrp_base_index])
                set nup_rrp_base_index to nup_rrp_base_index + 1
            end
            set nup_rrp_base_segment_count to length(nup_rrp_segments)
            set nup_rrp_reference_parts to split_bounded(reference_path, "/", NUP_MAX_PATH_SEGMENTS - 1, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
            set nup_rrp_reference_total to length(nup_rrp_reference_parts)
            set nup_rrp_reference_index to 0
            while nup_rrp_reference_index is less than nup_rrp_reference_total
                append("nup_rrp_segments", nup_rrp_reference_parts[nup_rrp_reference_index])
                set nup_rrp_reference_index to nup_rrp_reference_index + 1
            end
            set nup_rrp_combined_total to length(nup_rrp_segments)
            set nup_rrp_filtered_base_count to 0
            set nup_rrp_count_index to 0
            while nup_rrp_count_index is less than nup_rrp_combined_total
                if nup_rrp_count_index is less than nup_rrp_base_segment_count then
                    if nup_rrp_count_index is 0 or nup_rrp_count_index is nup_rrp_combined_total - 1 or nup_rrp_segments[nup_rrp_count_index] is not "" then
                        set nup_rrp_filtered_base_count to nup_rrp_filtered_base_count + 1
                    end
                end
                set nup_rrp_count_index to nup_rrp_count_index + 1
            end
            set nup_rrp_segments to filter_empty_middle(nup_rrp_segments)
            // Track exactly how many surviving segments came from the base so
            // empty segments removed across the base/reference boundary cannot
            // shift reference '..' segments into the base side.
            set nup_rrp_base_segment_count to nup_rrp_filtered_base_count
            // The base and reference paths are each bounded, but their
            // concatenation is not. Enforce the combined segment cap here so
            // join_uri cannot emit a URI that normalize_uri later refuses.
            if length(nup_rrp_segments) is greater than NUP_MAX_PATH_SEGMENTS then
                refuse("path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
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

        set nup_join_base to parse_uri_impl(base_text, no, no, no, no, no, no, no, no, NUP_MAX_PERCENT_DECODE_PASSES)
        set nup_join_ref to parse_uri_impl(reference_text, no, no, no, no, no, no, no, no, NUP_MAX_PERCENT_DECODE_PASSES)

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
            give back format_uri_impl(nup_join_absolute, yes, no, NUP_MAX_PERCENT_DECODE_PASSES, no, no)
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

        give back format_uri_impl(nup_join_target, yes, no, NUP_MAX_PERCENT_DECODE_PASSES, no, no)
    end

    export parse_uri, parse_uri_strict, parse_uri_ascii, normalize_uri, normalize_host, normalize_host_raw, is_boundary_reserved_device_name, join_uri, query_pairs, query_pairs_strict, query_pairs_from_prevalidated_text, query_record_from_pairs, query_record_from_pairs_escaped, query_pairs_safe, query_pairs_unique, query_pairs_cli_safe, query_record, query_record_strict, validate_decoded_query_component, validate_decoded_boundary_component, validate_decoded_cli_safe_component, validate_uri_ascii_component, format_uri, format_uri_strict, sanitize_query_record_key, sanitize_query_record_key_strict, fixed_work_text_equal, fixed_work_byte_lists_equal, best_effort_text_equal
end
