// cli_progress_bar - pure Redblue deterministic progress bar, percentage,
// spinner and ETA formatting utilities.
//
// All functions are pure and deterministic: callers supply the current ratio,
// frame index or remaining seconds, and the module returns formatted text.
// No terminal I/O, time reads, or host FFI are used.
module cli_progress_bar
    constant VERSION to "0.1.0"
    constant DEFAULT_WIDTH to 20
    constant MAX_WIDTH to 10000
    constant MAX_DECIMALS to 20
    constant MAX_SPINNER_FRAMES to 10000
    constant MAX_SPINNER_TOTAL_CHARS to 100000
    constant MAX_EAGER_SPINNER_FRAMES to 32
    constant MAX_FORMAT_VALUE to 1.0e308
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant MAX_OPTION_KEYS to 64
    constant MAX_TEXT_LENGTH to 10000
    constant DEFAULT_FILL to "#"
    constant DEFAULT_EMPTY to "-"
    constant DEFAULT_HEAD to ""
    constant DEFAULT_LEFT to "["
    constant DEFAULT_RIGHT to "]"

    constant _ZERO_WIDTH_RANGES to [[173, 173], [768, 879], [1155, 1161], [1425, 1469], [1471, 1471], [1473, 1474], [1476, 1477], [1479, 1479], [1536, 1541], [1552, 1562], [1564, 1564], [1611, 1631], [1648, 1648], [1750, 1757], [1759, 1764], [1767, 1768], [1770, 1773], [1807, 1807], [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035], [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087], [2089, 2093], [2137, 2139], [2192, 2193], [2199, 2207], [2250, 2306], [2362, 2362], [2364, 2364], [2369, 2376], [2381, 2381], [2385, 2391], [2402, 2403], [2433, 2433], [2492, 2492], [2497, 2500], [2509, 2509], [2530, 2531], [2558, 2558], [2561, 2562], [2620, 2620], [2625, 2626], [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673], [2677, 2677], [2689, 2690], [2748, 2748], [2753, 2757], [2759, 2760], [2765, 2765], [2786, 2787], [2810, 2815], [2817, 2817], [2876, 2876], [2879, 2879], [2881, 2884], [2893, 2893], [2901, 2902], [2914, 2915], [2946, 2946], [3008, 3008], [3021, 3021], [3072, 3072], [3076, 3076], [3132, 3132], [3134, 3136], [3142, 3144], [3146, 3149], [3157, 3158], [3170, 3171], [3201, 3201], [3260, 3260], [3263, 3263], [3270, 3270], [3276, 3277], [3298, 3299], [3328, 3329], [3387, 3388], [3393, 3396], [3405, 3405], [3426, 3427], [3457, 3457], [3530, 3530], [3538, 3540], [3542, 3542], [3633, 3633], [3636, 3642], [3655, 3662], [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893], [3895, 3895], [3897, 3897], [3953, 3966], [3968, 3972], [3974, 3975], [3981, 3991], [3993, 4028], [4038, 4038], [4141, 4144], [4146, 4151], [4153, 4154], [4157, 4158], [4184, 4185], [4190, 4192], [4209, 4212], [4226, 4226], [4229, 4230], [4237, 4237], [4253, 4253], [4448, 4607], [4957, 4959], [5906, 5908], [5938, 5939], [5970, 5971], [6002, 6003], [6068, 6069], [6071, 6077], [6086, 6086], [6089, 6099], [6109, 6109], [6155, 6159], [6277, 6278], [6313, 6313], [6432, 6434], [6439, 6440], [6450, 6450], [6457, 6459], [6679, 6680], [6683, 6683], [6742, 6742], [6744, 6750], [6752, 6752], [6754, 6754], [6757, 6764], [6771, 6780], [6783, 6783], [6832, 6862], [6912, 6915], [6964, 6964], [6966, 6970], [6972, 6972], [6978, 6978], [7019, 7027], [7040, 7041], [7074, 7077], [7080, 7081], [7083, 7085], [7142, 7142], [7144, 7145], [7149, 7149], [7151, 7153], [7212, 7219], [7222, 7223], [7376, 7378], [7380, 7392], [7394, 7400], [7405, 7405], [7412, 7412], [7416, 7417], [7616, 7679], [8203, 8207], [8234, 8238], [8288, 8292], [8294, 8303], [8400, 8432], [11503, 11505], [11647, 11647], [11744, 11775], [12330, 12333], [12441, 12442], [42607, 42610], [42612, 42621], [42654, 42655], [42736, 42737], [43010, 43010], [43014, 43014], [43019, 43019], [43045, 43046], [43052, 43052], [43204, 43205], [43232, 43249], [43263, 43263], [43302, 43309], [43335, 43345], [43392, 43394], [43443, 43443], [43446, 43449], [43452, 43453], [43493, 43493], [43561, 43566], [43569, 43570], [43573, 43574], [43587, 43587], [43596, 43596], [43644, 43644], [43696, 43696], [43698, 43700], [43703, 43704], [43710, 43711], [43713, 43713], [43756, 43757], [43766, 43766], [44005, 44005], [44008, 44008], [44013, 44013], [64286, 64286], [65024, 65039], [65056, 65071], [65279, 65279], [65529, 65531], [66045, 66045], [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154], [68159, 68159], [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69372, 69375], [69446, 69456], [69506, 69509], [69633, 69633], [69688, 69702], [69744, 69744], [69747, 69748], [69759, 69761], [69811, 69814], [69817, 69818], [69821, 69821], [69826, 69826], [69837, 69837], [69888, 69890], [69927, 69931], [69933, 69940], [70003, 70003], [70016, 70017], [70070, 70078], [70089, 70092], [70095, 70095], [70191, 70193], [70196, 70196], [70198, 70199], [70206, 70206], [70209, 70209], [70367, 70367], [70371, 70378], [70400, 70401], [70459, 70460], [70464, 70464], [70502, 70508], [70512, 70516], [70587, 70592], [70606, 70606], [70608, 70608], [70610, 70610], [70625, 70626], [70712, 70719], [70722, 70724], [70726, 70726], [70750, 70750], [70835, 70840], [70842, 70842], [70847, 70848], [70850, 70851], [71090, 71093], [71100, 71101], [71103, 71104], [71132, 71133], [71219, 71226], [71229, 71229], [71231, 71232], [71339, 71339], [71341, 71341], [71344, 71349], [71351, 71351], [71453, 71453], [71455, 71455], [71458, 71461], [71463, 71467], [71727, 71735], [71737, 71738], [71995, 71996], [71998, 71998], [72003, 72003], [72148, 72151], [72154, 72155], [72160, 72160], [72193, 72202], [72243, 72248], [72251, 72254], [72263, 72263], [72273, 72278], [72281, 72283], [72330, 72342], [72344, 72345], [72752, 72758], [72760, 72765], [72767, 72767], [72850, 72871], [72874, 72880], [72882, 72883], [72885, 72886], [73009, 73014], [73018, 73018], [73020, 73021], [73023, 73029], [73031, 73031], [73104, 73105], [73109, 73109], [73111, 73111], [73459, 73460], [73472, 73473], [73526, 73530], [73536, 73536], [73538, 73538], [73562, 73562], [78896, 78912], [78919, 78933], [90398, 90409], [90413, 90415], [92912, 92916], [92976, 92982], [94031, 94031], [94095, 94098], [94180, 94180], [113821, 113822], [113824, 113827], [118528, 118573], [118576, 118598], [119143, 119145], [119155, 119170], [119173, 119179], [119210, 119213], [119362, 119364], [121344, 121398], [121403, 121452], [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886], [122888, 122904], [122907, 122913], [122915, 122916], [122918, 122922], [123023, 123023], [123184, 123190], [123566, 123566], [123628, 123631], [124140, 124143], [124398, 124399], [125136, 125142], [125252, 125258], [127995, 127999], [917505, 917505], [917536, 917631], [917760, 917999]]

    to _fail(cpb_fail_reason)
        assert(no, "cli_progress_bar: " + cpb_fail_reason)
        give back nothing
    end

    to _record_keys_bounded(cpb_rkb_record, cpb_rkb_label)
        set cpb_rkb_keys to keys(cpb_rkb_record)
        if length(cpb_rkb_keys) > MAX_OPTION_KEYS then
            _fail(cpb_rkb_label + " contains too many keys (max " + to_text(MAX_OPTION_KEYS) + ")")
        end
        give back cpb_rkb_keys
    end

    to _field(cpb_field_record, cpb_field_key, cpb_field_fallback)
        if is_record(cpb_field_record) then
            set cpb_field_keys to _record_keys_bounded(cpb_field_record, "options")
            if contains(cpb_field_keys, cpb_field_key) then
                give back collections.field(cpb_field_record, cpb_field_key)
            end
        end
        give back cpb_field_fallback
    end

    to _has_field(cpb_hf_record, cpb_hf_key)
        if not is_record(cpb_hf_record) then
            give back no
        end
        set cpb_hf_keys to _record_keys_bounded(cpb_hf_record, "options")
        give back contains(cpb_hf_keys, cpb_hf_key)
    end

    to _is_finite_number(cpb_fn_value)
        if not is_number(cpb_fn_value) then
            give back no
        end
        if cpb_fn_value is not cpb_fn_value then
            give back no
        end
        if cpb_fn_value - cpb_fn_value is not 0 then
            give back no
        end
        give back yes
    end

    to _require_number(cpb_rn_value, cpb_rn_label)
        if not is_number(cpb_rn_value) then
            _fail(cpb_rn_label + " must be a number")
        end
        if not _is_finite_number(cpb_rn_value) then
            _fail(cpb_rn_label + " must be a finite number")
        end
        give back cpb_rn_value
    end

    to _require_text(cpb_rt_value, cpb_rt_label)
        if not is_text(cpb_rt_value) then
            _fail(cpb_rt_label + " must be text")
        end
        give back cpb_rt_value
    end

    to _require_bool(cpb_rb_value, cpb_rb_label)
        if cpb_rb_value is yes or cpb_rb_value is no then
            give back cpb_rb_value
        end
        _fail(cpb_rb_label + " must be yes or no")
        give back no
    end

    to _require_int(cpb_ri_value, cpb_ri_label)
        set cpb_ri_n to _require_number(cpb_ri_value, cpb_ri_label)
        if cpb_ri_n is not math.floor(cpb_ri_n) then
            _fail(cpb_ri_label + " must be a whole number")
        end
        set cpb_ri_i to math.floor(cpb_ri_n)
        if cpb_ri_i > MAX_SAFE_INTEGER or cpb_ri_i < 0 - MAX_SAFE_INTEGER then
            _fail(cpb_ri_label + " is outside the safe integer range")
        end
        give back cpb_ri_i
    end

    to _require_options(cpb_ro_value)
        if cpb_ro_value is nothing then
            give back nothing
        end
        if is_record(cpb_ro_value) then
            _record_keys_bounded(cpb_ro_value, "options")
            give back cpb_ro_value
        end
        _fail("options must be a record or nothing")
        give back nothing
    end

    to _require_decimals(cpb_rd_value, cpb_rd_label)
        set cpb_rd_n to _require_int(cpb_rd_value, cpb_rd_label)
        if cpb_rd_n < 0 then
            _fail("decimals must not be negative")
        end
        if cpb_rd_n > MAX_DECIMALS then
            _fail("decimals must be at most " + to_text(MAX_DECIMALS))
        end
        give back cpb_rd_n
    end

    to _require_width(cpb_rw_value)
        set cpb_rw_n to _require_int(cpb_rw_value, "width")
        if cpb_rw_n < 1 then
            _fail("width must be at least 1")
        end
        if cpb_rw_n > MAX_WIDTH then
            _fail("width must be at most " + to_text(MAX_WIDTH))
        end
        give back cpb_rw_n
    end

    to _option_int(cpb_oi_options, cpb_oi_key, cpb_oi_fallback)
        if not is_record(cpb_oi_options) then
            give back cpb_oi_fallback
        end
        set cpb_oi_keys to _record_keys_bounded(cpb_oi_options, "options")
        if not contains(cpb_oi_keys, cpb_oi_key) then
            give back cpb_oi_fallback
        end
        give back _require_int(collections.field(cpb_oi_options, cpb_oi_key), cpb_oi_key)
    end

    to _option_text(cpb_ot_options, cpb_ot_key, cpb_ot_fallback)
        if not is_record(cpb_ot_options) then
            give back cpb_ot_fallback
        end
        set cpb_ot_keys to _record_keys_bounded(cpb_ot_options, "options")
        if not contains(cpb_ot_keys, cpb_ot_key) then
            give back cpb_ot_fallback
        end
        give back _require_text(collections.field(cpb_ot_options, cpb_ot_key), cpb_ot_key)
    end

    to _option_bool(cpb_ob_options, cpb_ob_key, cpb_ob_fallback)
        if not is_record(cpb_ob_options) then
            give back cpb_ob_fallback
        end
        set cpb_ob_keys to _record_keys_bounded(cpb_ob_options, "options")
        if not contains(cpb_ob_keys, cpb_ob_key) then
            give back cpb_ob_fallback
        end
        give back _require_bool(collections.field(cpb_ob_options, cpb_ob_key), cpb_ob_key)
    end

    to _pow10(cpb_p10_count)
        set cpb_p10_n to _require_int(cpb_p10_count, "exponent")
        if cpb_p10_n < 0 then
            _fail("exponent must not be negative")
        end
        if cpb_p10_n > MAX_DECIMALS then
            _fail("exponent must be at most " + to_text(MAX_DECIMALS))
        end
        set cpb_p10_result to 1
        set cpb_p10_index to 0
        while cpb_p10_index < cpb_p10_n
            set cpb_p10_result to cpb_p10_result * 10
            set cpb_p10_index to cpb_p10_index + 1
        end
        give back cpb_p10_result
    end

    to _in_ranges(cpb_ir_ranges, cpb_ir_code)
        set cpb_ir_low to 0
        set cpb_ir_high to length(cpb_ir_ranges) - 1
        while cpb_ir_low <= cpb_ir_high
            set cpb_ir_mid to math.floor((cpb_ir_low + cpb_ir_high) / 2)
            if cpb_ir_code < cpb_ir_ranges[cpb_ir_mid][0] then
                set cpb_ir_high to cpb_ir_mid - 1
            else if cpb_ir_code > cpb_ir_ranges[cpb_ir_mid][1] then
                set cpb_ir_low to cpb_ir_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to _char_code(cpb_cc_character)
        // Redblue text values are always valid UTF-8: bytes.text rejects
        // malformed sequences before they can become text. Decode one scalar
        // using the guaranteed-valid byte-width prefix and fail closed on
        // anything that is not exactly one character.
        if not is_text(cpb_cc_character) then
            _fail("character must be text")
        end
        set cpb_cc_safe to cpb_cc_character
        if length(cpb_cc_safe) is not 1 then
            _fail("text must be a single valid UTF-8 character")
        end
        set cpb_cc_bytes to bytes_from_text(cpb_cc_safe)
        set cpb_cc_len to length(cpb_cc_bytes)
        if cpb_cc_len is 1 then
            give back cpb_cc_bytes[0]
        end
        if cpb_cc_len is 2 then
            give back (cpb_cc_bytes[0] - 192) * 64 + (cpb_cc_bytes[1] - 128)
        end
        if cpb_cc_len is 3 then
            give back (cpb_cc_bytes[0] - 224) * 4096 + (cpb_cc_bytes[1] - 128) * 64 + (cpb_cc_bytes[2] - 128)
        end
        if cpb_cc_len is 4 then
            give back (cpb_cc_bytes[0] - 240) * 262144 + (cpb_cc_bytes[1] - 128) * 4096 + (cpb_cc_bytes[2] - 128) * 64 + (cpb_cc_bytes[3] - 128)
        end
        _fail("text must be a single valid UTF-8 character")
        give back -1
    end

    to _is_zero_width_code(cpb_zw_code)
        if cpb_zw_code is 173 or cpb_zw_code is 847 then
            give back yes
        end
        if cpb_zw_code is 4447 then
            give back yes
        end
        if cpb_zw_code >= 768 and cpb_zw_code <= 879 then
            give back yes
        end
        if cpb_zw_code >= 1155 and cpb_zw_code <= 1161 then
            give back yes
        end
        if cpb_zw_code >= 1425 and cpb_zw_code <= 1469 then
            give back yes
        end
        if cpb_zw_code >= 1536 and cpb_zw_code <= 1541 then
            give back yes
        end
        if cpb_zw_code >= 1552 and cpb_zw_code <= 1562 then
            give back yes
        end
        if cpb_zw_code >= 1611 and cpb_zw_code <= 1631 then
            give back yes
        end
        if cpb_zw_code >= 1750 and cpb_zw_code <= 1764 then
            give back yes
        end
        if cpb_zw_code >= 1840 and cpb_zw_code <= 1866 then
            give back yes
        end
        if cpb_zw_code >= 1958 and cpb_zw_code <= 1968 then
            give back yes
        end
        if cpb_zw_code >= 2027 and cpb_zw_code <= 2035 then
            give back yes
        end
        if cpb_zw_code >= 2070 and cpb_zw_code <= 2093 then
            give back yes
        end
        if cpb_zw_code >= 2250 and cpb_zw_code <= 2306 then
            give back yes
        end
        if cpb_zw_code >= 8203 and cpb_zw_code <= 8207 then
            give back yes
        end
        if cpb_zw_code >= 8234 and cpb_zw_code <= 8238 then
            give back yes
        end
        if cpb_zw_code >= 8288 and cpb_zw_code <= 8303 then
            give back yes
        end
        if cpb_zw_code >= 65024 and cpb_zw_code <= 65039 then
            give back yes
        end
        if cpb_zw_code is 65279 then
            give back yes
        end
        if cpb_zw_code >= 917760 and cpb_zw_code <= 917999 then
            give back yes
        end
        if _in_ranges(_ZERO_WIDTH_RANGES, cpb_zw_code) then
            give back yes
        end
        give back no
    end

    // Column width policy: East Asian Width W/F code points are counted as two
    // columns; Ambiguous (A) and Neutral (N) code points are counted as one.
    // The table below is pinned to the Unicode 15.1 East_Asian_Width ranges
    // (with the broad CJK and supplementary ideographic planes kept wide so
    // the column budget stays deterministic for terminals on older tables).
    to _is_wide_code(cpb_wc_code)
        if cpb_wc_code >= 4352 and cpb_wc_code <= 4447 then
            give back yes
        end
        if cpb_wc_code >= 8986 and cpb_wc_code <= 8987 then
            give back yes
        end
        if cpb_wc_code >= 9001 and cpb_wc_code <= 9002 then
            give back yes
        end
        if cpb_wc_code >= 9193 and cpb_wc_code <= 9196 then
            give back yes
        end
        if cpb_wc_code is 9200 or cpb_wc_code is 9203 then
            give back yes
        end
        if cpb_wc_code >= 9725 and cpb_wc_code <= 9726 then
            give back yes
        end
        if cpb_wc_code >= 9748 and cpb_wc_code <= 9749 then
            give back yes
        end
        if cpb_wc_code >= 9776 and cpb_wc_code <= 9783 then
            give back yes
        end
        if cpb_wc_code >= 9800 and cpb_wc_code <= 9811 then
            give back yes
        end
        if cpb_wc_code is 9855 or cpb_wc_code is 9875 or cpb_wc_code is 9889 then
            give back yes
        end
        if cpb_wc_code >= 9866 and cpb_wc_code <= 9871 then
            give back yes
        end
        if cpb_wc_code >= 9898 and cpb_wc_code <= 9899 then
            give back yes
        end
        if cpb_wc_code >= 9917 and cpb_wc_code <= 9918 then
            give back yes
        end
        if cpb_wc_code >= 9924 and cpb_wc_code <= 9925 then
            give back yes
        end
        if cpb_wc_code is 9934 or cpb_wc_code is 9940 then
            give back yes
        end
        if cpb_wc_code is 9962 then
            give back yes
        end
        if cpb_wc_code >= 9970 and cpb_wc_code <= 9971 then
            give back yes
        end
        if cpb_wc_code is 9973 or cpb_wc_code is 9978 or cpb_wc_code is 9981 then
            give back yes
        end
        if cpb_wc_code is 9989 then
            give back yes
        end
        if cpb_wc_code >= 9994 and cpb_wc_code <= 9995 then
            give back yes
        end
        if cpb_wc_code is 10024 or cpb_wc_code is 10060 or cpb_wc_code is 10062 then
            give back yes
        end
        if cpb_wc_code >= 10067 and cpb_wc_code <= 10069 then
            give back yes
        end
        if cpb_wc_code is 10071 then
            give back yes
        end
        if cpb_wc_code >= 10133 and cpb_wc_code <= 10135 then
            give back yes
        end
        if cpb_wc_code is 10160 or cpb_wc_code is 10175 then
            give back yes
        end
        if cpb_wc_code >= 11035 and cpb_wc_code <= 11036 then
            give back yes
        end
        if cpb_wc_code is 11088 or cpb_wc_code is 11093 then
            give back yes
        end
        if cpb_wc_code >= 11904 and cpb_wc_code <= 42182 then
            give back yes
        end
        if cpb_wc_code >= 43360 and cpb_wc_code <= 43388 then
            give back yes
        end
        if cpb_wc_code >= 44032 and cpb_wc_code <= 55203 then
            give back yes
        end
        if cpb_wc_code >= 63744 and cpb_wc_code <= 64255 then
            give back yes
        end
        if cpb_wc_code >= 65040 and cpb_wc_code <= 65049 then
            give back yes
        end
        if cpb_wc_code >= 65072 and cpb_wc_code <= 65131 then
            give back yes
        end
        if cpb_wc_code >= 65281 and cpb_wc_code <= 65376 then
            give back yes
        end
        if cpb_wc_code >= 65504 and cpb_wc_code <= 65510 then
            give back yes
        end
        if cpb_wc_code >= 94176 and cpb_wc_code <= 94193 then
            give back yes
        end
        if cpb_wc_code >= 94208 and cpb_wc_code <= 101589 then
            give back yes
        end
        if cpb_wc_code >= 101631 and cpb_wc_code <= 101640 then
            give back yes
        end
        if cpb_wc_code >= 110576 and cpb_wc_code <= 110951 then
            give back yes
        end
        if cpb_wc_code >= 110960 and cpb_wc_code <= 111355 then
            give back yes
        end
        if cpb_wc_code >= 119552 and cpb_wc_code <= 119670 then
            give back yes
        end
        if cpb_wc_code >= 126976 and cpb_wc_code <= 126979 then
            give back yes
        end
        if cpb_wc_code >= 126980 and cpb_wc_code <= 129784 then
            give back yes
        end
        if cpb_wc_code >= 129785 and cpb_wc_code <= 129791 then
            give back yes
        end
        if cpb_wc_code >= 131072 and cpb_wc_code <= 262141 then
            give back yes
        end
        give back no
    end

    to _is_regional_indicator_code(cpb_ri_code)
        if cpb_ri_code >= 127462 and cpb_ri_code <= 127487 then
            give back yes
        end
        give back no
    end

    // Text-presentation emoji bases that become two-column emoji when followed
    // by VS16 (U+FE0F). Bases already covered by the wide table are harmless
    // here because VS16 never upgrades a glyph that already measures two.
    // Text-presentation emoji bases that become two-column emoji when followed
    // by VS16 (U+FE0F). Bases already covered by the wide table are harmless
    // here because VS16 never upgrades a glyph that already measures two.
    to _is_emoji_vs16_base(cpb_evb_code)
        if _is_wide_code(cpb_evb_code) then
            give back yes
        end
        if _is_keycap_base(cpb_evb_code) then
            give back yes
        end
        if cpb_evb_code is 169 or cpb_evb_code is 174 then
            give back yes
        end
        if cpb_evb_code is 8252 or cpb_evb_code is 8265 or cpb_evb_code is 8482 or cpb_evb_code is 8505 then
            give back yes
        end
        if cpb_evb_code >= 8592 and cpb_evb_code <= 8599 then
            give back yes
        end
        if cpb_evb_code is 8617 or cpb_evb_code is 8618 then
            give back yes
        end
        if cpb_evb_code is 8984 or cpb_evb_code is 9167 then
            give back yes
        end
        if cpb_evb_code >= 9193 and cpb_evb_code <= 9210 then
            give back yes
        end
        if cpb_evb_code >= 9642 and cpb_evb_code <= 9643 then
            give back yes
        end
        if cpb_evb_code is 9654 or cpb_evb_code is 9664 then
            give back yes
        end
        if cpb_evb_code >= 9723 and cpb_evb_code <= 9732 then
            give back yes
        end
        if cpb_evb_code >= 9748 and cpb_evb_code <= 9757 then
            give back yes
        end
        if cpb_evb_code >= 9760 and cpb_evb_code <= 9775 then
            give back yes
        end
        if cpb_evb_code >= 9784 and cpb_evb_code <= 9794 then
            give back yes
        end
        if cpb_evb_code >= 9798 and cpb_evb_code <= 9832 then
            give back yes
        end
        if cpb_evb_code >= 9851 and cpb_evb_code <= 9855 then
            give back yes
        end
        if cpb_evb_code >= 9875 and cpb_evb_code <= 9889 then
            give back yes
        end
        if cpb_evb_code >= 9898 and cpb_evb_code <= 9899 then
            give back yes
        end
        if cpb_evb_code >= 9917 and cpb_evb_code <= 9940 then
            give back yes
        end
        if cpb_evb_code >= 9961 and cpb_evb_code <= 9962 then
            give back yes
        end
        if cpb_evb_code >= 9968 and cpb_evb_code <= 9981 then
            give back yes
        end
        if cpb_evb_code >= 9986 and cpb_evb_code <= 9999 then
            give back yes
        end
        if cpb_evb_code >= 10002 and cpb_evb_code <= 10071 then
            give back yes
        end
        if cpb_evb_code >= 10083 and cpb_evb_code <= 10084 then
            give back yes
        end
        if cpb_evb_code >= 10133 and cpb_evb_code <= 10135 then
            give back yes
        end
        if cpb_evb_code is 10145 or cpb_evb_code is 10160 or cpb_evb_code is 10175 then
            give back yes
        end
        if cpb_evb_code is 10548 or cpb_evb_code is 10549 then
            give back yes
        end
        if cpb_evb_code >= 11013 and cpb_evb_code <= 11015 then
            give back yes
        end
        if cpb_evb_code >= 11035 and cpb_evb_code <= 11036 then
            give back yes
        end
        if cpb_evb_code is 11088 or cpb_evb_code is 11093 then
            give back yes
        end
        if cpb_evb_code is 12336 or cpb_evb_code is 12349 then
            give back yes
        end
        if cpb_evb_code is 12951 or cpb_evb_code is 12953 then
            give back yes
        end
        give back no
    end

    to _is_keycap_base(cpb_kb_code)
        if cpb_kb_code >= 48 and cpb_kb_code <= 57 then
            give back yes
        end
        if cpb_kb_code is 35 or cpb_kb_code is 42 then
            give back yes
        end
        give back no
    end

    to _glyph_width(cpb_gw_glyph)
        set cpb_gw_code to _char_code(cpb_gw_glyph)
        if cpb_gw_code < 0 then
            give back 1
        end
        if cpb_gw_code < 32 or cpb_gw_code >= 127 and cpb_gw_code < 160 then
            _fail("glyph must not contain control characters")
        end
        if _is_zero_width_code(cpb_gw_code) then
            give back 0
        end
        if _is_wide_code(cpb_gw_code) then
            give back 2
        end
        give back 1
    end

    to _is_format_control(cpb_fc_code)
        if cpb_fc_code is 1564 then
            give back yes
        end
        if cpb_fc_code is 173 or cpb_fc_code is 847 then
            give back yes
        end
        if cpb_fc_code is 4447 then
            give back yes
        end
        if cpb_fc_code >= 1536 and cpb_fc_code <= 1541 then
            give back yes
        end
        if cpb_fc_code is 6068 or cpb_fc_code is 6069 then
            give back yes
        end
        if cpb_fc_code is 1757 or cpb_fc_code is 1807 or cpb_fc_code is 6158 then
            give back yes
        end
        if cpb_fc_code >= 2192 and cpb_fc_code <= 2193 then
            give back yes
        end
        if cpb_fc_code is 2274 then
            give back yes
        end
        if cpb_fc_code >= 8203 and cpb_fc_code <= 8207 then
            give back yes
        end
        if cpb_fc_code >= 8234 and cpb_fc_code <= 8238 then
            give back yes
        end
        if cpb_fc_code >= 8288 and cpb_fc_code <= 8292 then
            give back yes
        end
        if cpb_fc_code >= 8294 and cpb_fc_code <= 8297 then
            give back yes
        end
        if cpb_fc_code >= 8298 and cpb_fc_code <= 8303 then
            give back yes
        end
        if cpb_fc_code is 65279 then
            give back yes
        end
        if cpb_fc_code >= 65529 and cpb_fc_code <= 65531 then
            give back yes
        end
        if cpb_fc_code is 69821 or cpb_fc_code is 69837 then
            give back yes
        end
        if cpb_fc_code >= 78896 and cpb_fc_code <= 78912 then
            give back yes
        end
        if cpb_fc_code >= 78919 and cpb_fc_code <= 78933 then
            give back yes
        end
        if cpb_fc_code >= 113824 and cpb_fc_code <= 113827 then
            give back yes
        end
        if cpb_fc_code >= 119155 and cpb_fc_code <= 119162 then
            give back yes
        end
        if cpb_fc_code is 917505 then
            give back yes
        end
        if cpb_fc_code >= 917536 and cpb_fc_code <= 917631 then
            give back yes
        end
        give back no
    end

    to _has_forbidden_control(cpb_hfc_value, cpb_hfc_allow_esc)
        set cpb_hfc_text to _require_text(cpb_hfc_value, "text")
        set cpb_hfc_len to length(cpb_hfc_text)
        if cpb_hfc_len > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        set cpb_hfc_index to 0
        while cpb_hfc_index < cpb_hfc_len
            set cpb_hfc_char to text.slice(cpb_hfc_text, cpb_hfc_index, 1)
            set cpb_hfc_code to _char_code(cpb_hfc_char)
            if cpb_hfc_code < 32 and cpb_hfc_code is not 27 then
                give back yes
            end
            if cpb_hfc_code is 27 and not cpb_hfc_allow_esc then
                give back yes
            end
            if cpb_hfc_code is 127 or cpb_hfc_code >= 128 and cpb_hfc_code < 160 then
                give back yes
            end
            if cpb_hfc_code is 8232 or cpb_hfc_code is 8233 then
                give back yes
            end
            if _is_format_control(cpb_hfc_code) and cpb_hfc_code is not 8205 then
                give back yes
            end
            set cpb_hfc_index to cpb_hfc_index + 1
        end
        give back no
    end

    to _reject_controls(cpb_rc_value, cpb_rc_label)
        set cpb_rc_text to _require_text(cpb_rc_value, cpb_rc_label)
        if length(cpb_rc_text) > MAX_TEXT_LENGTH then
            _fail(cpb_rc_label + " is too large")
        end
        if _has_forbidden_control(cpb_rc_text, no) then
            _fail(cpb_rc_label + " must not contain line breaks or control characters")
        end
        give back cpb_rc_text
    end

    to _reject_zero_width_glyphs(cpb_rz_text, cpb_rz_label)
        // Combining marks, variation selectors and emoji modifiers are legal
        // only as continuations of a visible base glyph. Standalone zero-width
        // glyphs and all format controls remain forbidden.
        set cpb_rz_safe to _require_text(cpb_rz_text, "text")
        set cpb_rz_len to length(cpb_rz_safe)
        if cpb_rz_len > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        set cpb_rz_has_base to no
        set cpb_rz_index to 0
        while cpb_rz_index < cpb_rz_len
            set cpb_rz_glyph to text.slice(cpb_rz_safe, cpb_rz_index, 1)
            set cpb_rz_code to _char_code(cpb_rz_glyph)
            if cpb_rz_code >= 32 and cpb_rz_code <= 126 then
                // Printable ASCII is always a single-column visible base.
                set cpb_rz_has_base to yes
            else if _glyph_width(cpb_rz_glyph) < 1 then
                if cpb_rz_code is 8205 then
                    // ZWJ is legal only inside an emoji cluster joining two
                    // visible wide glyphs; ASCII or dangling joiners fail.
                    set cpb_rz_join_ok to no
                    if cpb_rz_index > 0 and cpb_rz_index + 1 < cpb_rz_len then
                        set cpb_rz_prev to text.slice(cpb_rz_safe, cpb_rz_index - 1, 1)
                        set cpb_rz_next to text.slice(cpb_rz_safe, cpb_rz_index + 1, 1)
                        if _glyph_width(cpb_rz_prev) is 2 and _glyph_width(cpb_rz_next) is 2 then
                            set cpb_rz_join_ok to yes
                        end
                    end
                    if not cpb_rz_join_ok then
                        _fail(cpb_rz_label + " must not contain zero-width glyphs")
                    end
                else
                    if _is_format_control(cpb_rz_code) then
                        _fail(cpb_rz_label + " must not contain zero-width glyphs")
                    end
                    if not cpb_rz_has_base then
                        _fail(cpb_rz_label + " must not contain zero-width glyphs")
                    end
                end
            else
                set cpb_rz_has_base to yes
            end
            set cpb_rz_index to cpb_rz_index + 1
        end
        give back cpb_rz_safe
    end

    to _reject_invisible_text(cpb_rit_text, cpb_rit_label)
        set cpb_rit_safe to _require_text(cpb_rit_text, "text")
        set cpb_rit_len to length(cpb_rit_safe)
        if cpb_rit_len > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        if cpb_rit_safe is "" then
            give back cpb_rit_safe
        end
        set cpb_rit_visible to 0
        set cpb_rit_index to 0
        while cpb_rit_index < cpb_rit_len
            set cpb_rit_glyph to text.slice(cpb_rit_safe, cpb_rit_index, 1)
            if _glyph_width(cpb_rit_glyph) >= 1 then
                set cpb_rit_visible to cpb_rit_visible + 1
            end
            set cpb_rit_index to cpb_rit_index + 1
        end
        if cpb_rit_visible < 1 then
            _fail(cpb_rit_label + " must contain at least one visible glyph")
        end
        give back cpb_rit_safe
    end

    to _display_width(cpb_dw_text)
        set cpb_dw_safe to _require_text(cpb_dw_text, "text")
        set cpb_dw_len to length(cpb_dw_safe)
        if cpb_dw_len > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        set cpb_dw_total to 0
        set cpb_dw_index to 0
        set cpb_dw_join_next to no
        set cpb_dw_flag_pending to no
        set cpb_dw_last_base to 0 - 1
        set cpb_dw_last_width to 0
        while cpb_dw_index < cpb_dw_len
            set cpb_dw_glyph to text.slice(cpb_dw_safe, cpb_dw_index, 1)
            set cpb_dw_code to _char_code(cpb_dw_glyph)
            if cpb_dw_code is 8205 then
                set cpb_dw_join_next to yes
                set cpb_dw_flag_pending to no
            else if cpb_dw_join_next then
                set cpb_dw_join_next to no
                set cpb_dw_flag_pending to no
                // A ZWJ joins the next glyph into the cluster only when that
                // glyph is wide (including regional indicators); a narrow
                // glyph after a joiner still occupies its own column.
                set cpb_dw_joined_width to _glyph_width(cpb_dw_glyph)
                if cpb_dw_joined_width is not 2 then
                    set cpb_dw_total to cpb_dw_total + cpb_dw_joined_width
                end
                set cpb_dw_last_base to cpb_dw_code
                set cpb_dw_last_width to cpb_dw_joined_width
            else if _is_regional_indicator_code(cpb_dw_code) then
                if cpb_dw_flag_pending then
                    set cpb_dw_flag_pending to no
                else
                    set cpb_dw_flag_pending to yes
                    set cpb_dw_total to cpb_dw_total + 2
                end
                set cpb_dw_last_base to cpb_dw_code
                set cpb_dw_last_width to 2
            else if cpb_dw_code is 65039 then
                // VS16 upgrades a text-presentation emoji base from one to two
                // columns (for example U+2764 U+FE0F and keycap sequences).
                set cpb_dw_flag_pending to no
                if cpb_dw_last_width is 1 and _is_emoji_vs16_base(cpb_dw_last_base) then
                    set cpb_dw_total to cpb_dw_total + 1
                    set cpb_dw_last_width to 2
                end
            else if cpb_dw_code is 8419 then
                // A keycap combining mark also upgrades a digit/#/* base to a
                // two-column emoji cluster.
                set cpb_dw_flag_pending to no
                if _is_keycap_base(cpb_dw_last_base) and cpb_dw_last_width < 2 then
                    set cpb_dw_total to cpb_dw_total + (2 - cpb_dw_last_width)
                    set cpb_dw_last_width to 2
                end
            else
                set cpb_dw_flag_pending to no
                set cpb_dw_glyph_width to _glyph_width(cpb_dw_glyph)
                set cpb_dw_total to cpb_dw_total + cpb_dw_glyph_width
                if cpb_dw_glyph_width >= 1 then
                    set cpb_dw_last_base to cpb_dw_code
                    set cpb_dw_last_width to cpb_dw_glyph_width
                end
            end
            set cpb_dw_index to cpb_dw_index + 1
        end
        give back cpb_dw_total
    end

    to _truncate_columns(cpb_tc_text, cpb_tc_max_cols)
        set cpb_tc_safe to _require_text(cpb_tc_text, "text")
        set cpb_tc_max to _require_int(cpb_tc_max_cols, "max_cols")
        if cpb_tc_max < 0 then
            _fail("max_cols must not be negative")
        end
        set cpb_tc_len to length(cpb_tc_safe)
        if cpb_tc_max is 0 or cpb_tc_len is 0 then
            give back ""
        end
        set cpb_tc_out to ""
        set cpb_tc_cols to 0
        set cpb_tc_index to 0
        set cpb_tc_flag_pending to no
        set cpb_tc_pending_join to ""
        set cpb_tc_truncated to no
        set cpb_tc_last_base to 0 - 1
        set cpb_tc_last_width to 0
        while cpb_tc_index < cpb_tc_len
            set cpb_tc_glyph to text.slice(cpb_tc_safe, cpb_tc_index, 1)
            if cpb_tc_glyph is "\u001b" then
                if cpb_tc_pending_join is not "" then
                    set cpb_tc_pending_join to ""
                end
                if cpb_tc_index + 1 < cpb_tc_len and text.slice(cpb_tc_safe, cpb_tc_index + 1, 1) is "[" then
                    set cpb_tc_scan to cpb_tc_index + 2
                    set cpb_tc_closed to no
                    while cpb_tc_scan < cpb_tc_len and not cpb_tc_closed
                        if text.slice(cpb_tc_safe, cpb_tc_scan, 1) is "m" then
                            set cpb_tc_closed to yes
                        end
                        set cpb_tc_scan to cpb_tc_scan + 1
                    end
                    if cpb_tc_closed then
                        set cpb_tc_out to cpb_tc_out + text.slice(cpb_tc_safe, cpb_tc_index, cpb_tc_scan - cpb_tc_index)
                        set cpb_tc_index to cpb_tc_scan
                    else
                        set cpb_tc_index to cpb_tc_len
                    end
                else
                    set cpb_tc_index to cpb_tc_index + 1
                end
            else
                set cpb_tc_code to _char_code(cpb_tc_glyph)
                if cpb_tc_code is 8205 then
                    // Defer emitting the joiner until the next glyph is known
                    // to fit, so truncation never leaves a dangling ZWJ.
                    set cpb_tc_pending_join to cpb_tc_pending_join + cpb_tc_glyph
                    set cpb_tc_flag_pending to no
                    set cpb_tc_index to cpb_tc_index + 1
                else
                    set cpb_tc_width to _glyph_width(cpb_tc_glyph)
                    set cpb_tc_effective to cpb_tc_width
                    if cpb_tc_code is 65039 then
                        // VS16 upgrades a text-presentation emoji base to two
                        // columns; charge the extra column here so truncation
                        // never emits an over-budget cluster.
                        if cpb_tc_pending_join is "" and cpb_tc_last_width is 1 and _is_emoji_vs16_base(cpb_tc_last_base) then
                            set cpb_tc_effective to 1
                        else
                            set cpb_tc_effective to 0
                        end
                        set cpb_tc_flag_pending to no
                    else if cpb_tc_code is 8419 then
                        // Keycap combining marks upgrade digit/#/* bases.
                        if cpb_tc_pending_join is "" and _is_keycap_base(cpb_tc_last_base) and cpb_tc_last_width < 2 then
                            set cpb_tc_effective to 2 - cpb_tc_last_width
                        else
                            set cpb_tc_effective to 0
                        end
                        set cpb_tc_flag_pending to no
                    else if cpb_tc_pending_join is not "" then
                        // Joined wide glyphs (including regional indicators)
                        // share the base cluster width; a narrow glyph after
                        // a joiner still consumes its own column.
                        if cpb_tc_width is 2 then
                            set cpb_tc_effective to 0
                        end
                        set cpb_tc_flag_pending to no
                        set cpb_tc_last_base to cpb_tc_code
                        set cpb_tc_last_width to cpb_tc_width
                    else if _is_regional_indicator_code(cpb_tc_code) then
                        if cpb_tc_flag_pending then
                            set cpb_tc_flag_pending to no
                            set cpb_tc_effective to 0
                        else
                            set cpb_tc_flag_pending to yes
                            set cpb_tc_effective to 2
                        end
                    else
                        set cpb_tc_flag_pending to no
                    end
                    if cpb_tc_effective > 0 and cpb_tc_cols + cpb_tc_effective > cpb_tc_max then
                        set cpb_tc_truncated to yes
                        set cpb_tc_pending_join to ""
                        set cpb_tc_index to cpb_tc_len
                    else
                        if cpb_tc_pending_join is not "" then
                            set cpb_tc_out to cpb_tc_out + cpb_tc_pending_join
                            set cpb_tc_pending_join to ""
                        end
                        set cpb_tc_out to cpb_tc_out + cpb_tc_glyph
                        set cpb_tc_cols to cpb_tc_cols + cpb_tc_effective
                        if cpb_tc_effective > 0 then
                            if cpb_tc_code is 65039 or cpb_tc_code is 8419 then
                                set cpb_tc_last_width to cpb_tc_last_width + cpb_tc_effective
                            else
                                set cpb_tc_last_base to cpb_tc_code
                                set cpb_tc_last_width to cpb_tc_effective
                            end
                        end
                        set cpb_tc_index to cpb_tc_index + 1
                    end
                end
            end
        end
        if cpb_tc_truncated and _sgr_reset_state(cpb_tc_out) is "color" then
            set cpb_tc_out to cpb_tc_out + "\u001b[0m"
        end
        give back cpb_tc_out
    end

    to _pad_left(cpb_pl_text, cpb_pl_width, cpb_pl_pad)
        set cpb_pl_out to _require_text(cpb_pl_text, "text")
        set cpb_pl_target to _require_int(cpb_pl_width, "width")
        set cpb_pl_pad_char to _require_text(cpb_pl_pad, "pad_char")
        if length(cpb_pl_pad_char) is not 1 then
            _fail("pad_char must be a single character")
        end
        _reject_controls(cpb_pl_out, "text")
        _reject_zero_width_glyphs(cpb_pl_out, "text")
        _reject_controls(cpb_pl_pad_char, "pad_char")
        if _glyph_width(cpb_pl_pad_char) is not 1 then
            _fail("pad_char must occupy exactly one terminal column")
        end
        if cpb_pl_target < 0 then
            _fail("width must not be negative")
        end
        if cpb_pl_target > MAX_TEXT_LENGTH or length(cpb_pl_out) > MAX_TEXT_LENGTH then
            _fail("width is too large")
        end
        set cpb_pl_cols to _display_width(cpb_pl_out)
        set cpb_pl_pad_count to cpb_pl_target - cpb_pl_cols
        if cpb_pl_pad_count > 0 then
            if length(cpb_pl_out) + cpb_pl_pad_count > MAX_TEXT_LENGTH then
                _fail("padded text is too large")
            end
            set cpb_pl_pad_text to ""
            set cpb_pl_piece to cpb_pl_pad_char
            set cpb_pl_remaining to cpb_pl_pad_count
            while cpb_pl_remaining > 0
                if cpb_pl_remaining % 2 is 1 then
                    set cpb_pl_pad_text to cpb_pl_pad_text + cpb_pl_piece
                end
                set cpb_pl_remaining to math.floor(cpb_pl_remaining / 2)
                if cpb_pl_remaining > 0 then
                    set cpb_pl_piece to cpb_pl_piece + cpb_pl_piece
                end
            end
            set cpb_pl_out to cpb_pl_pad_text + cpb_pl_out
        end
        if length(cpb_pl_out) > MAX_TEXT_LENGTH then
            _fail("padded text is too large")
        end
        give back cpb_pl_out
    end

    to _repeat_text(cpb_rep_text, cpb_rep_count)
        set cpb_rep_chunk to _require_text(cpb_rep_text, "text")
        set cpb_rep_total to _require_int(cpb_rep_count, "count")
        _reject_controls(cpb_rep_chunk, "text")
        _reject_zero_width_glyphs(cpb_rep_chunk, "text")
        if cpb_rep_total < 0 then
            _fail("count must not be negative")
        end
        if length(cpb_rep_chunk) > MAX_TEXT_LENGTH or cpb_rep_total > MAX_TEXT_LENGTH then
            _fail("count is too large")
        end
        if length(cpb_rep_chunk) * cpb_rep_total > MAX_TEXT_LENGTH then
            _fail("count is too large")
        end
        // Exponential doubling keeps large repeats logarithmic in steps.
        set cpb_rep_out to ""
        set cpb_rep_piece to cpb_rep_chunk
        set cpb_rep_remaining to cpb_rep_total
        while cpb_rep_remaining > 0
            if cpb_rep_remaining % 2 is 1 then
                set cpb_rep_out to cpb_rep_out + cpb_rep_piece
            end
            set cpb_rep_remaining to math.floor(cpb_rep_remaining / 2)
            if cpb_rep_remaining > 0 then
                set cpb_rep_piece to cpb_rep_piece + cpb_rep_piece
            end
        end
        give back cpb_rep_out
    end

    to _sgr_param_is_zero(cpb_spz_value)
        // A parameter resets all attributes only when it is empty or consists
        // exclusively of zeros ("0", "00", ...).
        if cpb_spz_value is "" then
            give back yes
        end
        set cpb_spz_i to 0
        while cpb_spz_i < length(cpb_spz_value)
            if text.slice(cpb_spz_value, cpb_spz_i, 1) is not "0" then
                give back no
            end
            set cpb_spz_i to cpb_spz_i + 1
        end
        give back yes
    end

    to _sgr_canonical_param(cpb_scp_value)
        // ECMA-48 SGR parameters are decimal integers and terminals ignore
        // leading zeros. Normalize padded introducers (0038), modes (005/002)
        // and reset values (000) so they classify identically to their
        // canonical forms.
        if not is_text(cpb_scp_value) then
            give back cpb_scp_value
        end
        if length(cpb_scp_value) < 2 then
            give back cpb_scp_value
        end
        set cpb_scp_index to 0
        while cpb_scp_index < length(cpb_scp_value) - 1 and text.slice(cpb_scp_value, cpb_scp_index, 1) is "0"
            set cpb_scp_index to cpb_scp_index + 1
        end
        if cpb_scp_index is 0 then
            give back cpb_scp_value
        end
        give back text.slice(cpb_scp_value, cpb_scp_index, length(cpb_scp_value) - cpb_scp_index)
    end

    to _sgr_apply_params(cpb_sap_body, cpb_sap_modified, cpb_sap_closed)
        // Statefully applies one SGR parameter list. Extended color
        // introducers (38/48/58) consume their following mode and operand
        // parameters so a trailing "0" channel (black) is never mistaken for
        // a full reset. Unterminated or ambiguous forms conservatively leave
        // terminal state modified.
        if not cpb_sap_closed then
            give back yes
        end
        set cpb_sap_params to text.split(cpb_sap_body, ";")
        if length(cpb_sap_params) < 1 then
            set cpb_sap_params to [""]
        end

        set cpb_sap_count to length(cpb_sap_params)
        set cpb_sap_i to 0
        while cpb_sap_i < cpb_sap_count
            set cpb_sap_param to _sgr_canonical_param(cpb_sap_params[cpb_sap_i])
            if contains(cpb_sap_param, ":") then
                // Colon subparameters belong to a single attribute. Extended
                // color forms (38/48/58) are colors; anything else with
                // subparameters is ambiguous and conservatively stays modified.
                set cpb_sap_modified to yes
                set cpb_sap_i to cpb_sap_i + 1
            else if cpb_sap_param is "38" or cpb_sap_param is "48" or cpb_sap_param is "58" then
                set cpb_sap_modified to yes
                set cpb_sap_mode to ""
                if cpb_sap_i + 1 < cpb_sap_count then
                    set cpb_sap_mode to _sgr_canonical_param(cpb_sap_params[cpb_sap_i + 1])
                end
                if cpb_sap_mode is "5" then
                    set cpb_sap_i to cpb_sap_i + 3
                else if cpb_sap_mode is "2" then
                    set cpb_sap_i to cpb_sap_i + 5
                else
                    // Unknown extended-color mode: consume the introducer and
                    // its mode, but keep the modified state.
                    set cpb_sap_i to cpb_sap_i + 2
                end
                if cpb_sap_i > cpb_sap_count then
                    set cpb_sap_i to cpb_sap_count
                end
            else if _sgr_param_is_zero(cpb_sap_param) then
                set cpb_sap_modified to no
                set cpb_sap_i to cpb_sap_i + 1
            else
                set cpb_sap_modified to yes
                set cpb_sap_i to cpb_sap_i + 1
            end
        end
        give back cpb_sap_modified
    end

    to _sgr_reset_state(cpb_srs_text)
        // Returns "none" when no SGR sequence is present, "reset" when the last
        // SGR sequence returns to default attributes, or "color" when terminal
        // state remains modified after the decoration. Scanning uses one
        // forward cursor with no tail slicing, keeping total work linear in
        // the decoration length even for thousands of SGR sequences.
        set cpb_srs_safe to _require_text(cpb_srs_text, "decoration")
        set cpb_srs_len to length(cpb_srs_safe)
        if cpb_srs_len > MAX_TEXT_LENGTH then
            _fail("decoration is too large")
        end
        set cpb_srs_saw to no
        set cpb_srs_modified to no
        set cpb_srs_index to 0
        while cpb_srs_index < cpb_srs_len
            set cpb_srs_is_start to no
            if cpb_srs_index + 1 < cpb_srs_len then
                if text.slice(cpb_srs_safe, cpb_srs_index, 1) is "\u001b" then
                    if text.slice(cpb_srs_safe, cpb_srs_index + 1, 1) is "[" then
                        set cpb_srs_is_start to yes
                    end
                end
            end
            if cpb_srs_is_start then
                set cpb_srs_saw to yes
                set cpb_srs_body_start to cpb_srs_index + 2
                set cpb_srs_scan to cpb_srs_body_start
                set cpb_srs_closed to no
                while cpb_srs_scan < cpb_srs_len and not cpb_srs_closed
                    if text.slice(cpb_srs_safe, cpb_srs_scan, 1) is "m" then
                        set cpb_srs_closed to yes
                    else
                        set cpb_srs_scan to cpb_srs_scan + 1
                    end
                end
                if cpb_srs_closed then
                    set cpb_srs_body to text.slice(cpb_srs_safe, cpb_srs_body_start, cpb_srs_scan - cpb_srs_body_start)
                    set cpb_srs_modified to _sgr_apply_params(cpb_srs_body, cpb_srs_modified, yes)
                    set cpb_srs_index to cpb_srs_scan + 1
                else
                    set cpb_srs_body_tail to text.slice(cpb_srs_safe, cpb_srs_body_start, cpb_srs_len - cpb_srs_body_start)
                    set cpb_srs_modified to _sgr_apply_params(cpb_srs_body_tail, cpb_srs_modified, no)
                    set cpb_srs_index to cpb_srs_len
                end
            else
                set cpb_srs_index to cpb_srs_index + 1
            end
        end
        if not cpb_srs_saw then
            give back "none"
        end
        if not cpb_srs_modified then
            give back "reset"
        end
        give back "color"
    end

    to _reject_decoration(cpb_rdc_value, cpb_rdc_label)
        set cpb_rdc_text to _require_text(cpb_rdc_value, cpb_rdc_label)
        if length(cpb_rdc_text) > MAX_TEXT_LENGTH then
            _fail(cpb_rdc_label + " is too large")
        end
        if _has_forbidden_control(cpb_rdc_text, yes) then
            _fail(cpb_rdc_label + " must not contain line breaks or control characters")
        end
        set cpb_rdc_has_base to no
        set cpb_rdc_index to 0
        while cpb_rdc_index < length(cpb_rdc_text)
            if text.slice(cpb_rdc_text, cpb_rdc_index, 1) is "\u001b" then
                set cpb_rdc_next to cpb_rdc_index + 1
                if cpb_rdc_next >= length(cpb_rdc_text) then
                    _fail(cpb_rdc_label + " contains an unsupported escape sequence")
                end
                if text.slice(cpb_rdc_text, cpb_rdc_next, 1) is not "[" then
                    _fail(cpb_rdc_label + " only supports SGR escape sequences")
                end
                set cpb_rdc_scan to cpb_rdc_next + 1
                set cpb_rdc_closed to no
                while cpb_rdc_scan < length(cpb_rdc_text) and not cpb_rdc_closed
                    set cpb_rdc_token to text.slice(cpb_rdc_text, cpb_rdc_scan, 1)
                    if cpb_rdc_token is "m" then
                        set cpb_rdc_closed to yes
                    else if cpb_rdc_token is ";" or cpb_rdc_token is ":" then
                        set cpb_rdc_scan to cpb_rdc_scan + 1
                    else
                        set cpb_rdc_code to _char_code(cpb_rdc_token)
                        if cpb_rdc_code < 48 or cpb_rdc_code > 57 then
                            _fail(cpb_rdc_label + " only supports SGR escape sequences")
                        end
                        set cpb_rdc_scan to cpb_rdc_scan + 1
                    end
                end
                if not cpb_rdc_closed then
                    _fail(cpb_rdc_label + " contains an incomplete escape sequence")
                end
                set cpb_rdc_index to cpb_rdc_scan + 1
            else
                set cpb_rdc_glyph to text.slice(cpb_rdc_text, cpb_rdc_index, 1)
                if _glyph_width(cpb_rdc_glyph) < 1 then
                    set cpb_rdc_code to _char_code(cpb_rdc_glyph)
                    if _is_format_control(cpb_rdc_code) then
                        _fail(cpb_rdc_label + " must not contain zero-width glyphs")
                    end
                    if not cpb_rdc_has_base then
                        _fail(cpb_rdc_label + " must not contain zero-width glyphs")
                    end
                else
                    set cpb_rdc_has_base to yes
                end
                set cpb_rdc_index to cpb_rdc_index + 1
            end
        end
        give back cpb_rdc_text
    end

    to _increment_digits(cpb_id_text)
        set cpb_id_safe to _require_text(cpb_id_text, "text")
        if length(cpb_id_safe) > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        if length(cpb_id_safe) < 1 then
            _fail("text must contain only digits")
        end
        set cpb_id_check to 0
        while cpb_id_check < length(cpb_id_safe)
            set cpb_id_code to _char_code(text.slice(cpb_id_safe, cpb_id_check, 1))
            if cpb_id_code < 48 or cpb_id_code > 57 then
                _fail("text must contain only digits")
            end
            set cpb_id_check to cpb_id_check + 1
        end
        set cpb_id_len to length(cpb_id_safe)
        set cpb_id_index to cpb_id_len - 1
        set cpb_id_scan to yes
        while cpb_id_scan
            if cpb_id_index < 0 then
                set cpb_id_scan to no
            else if text.slice(cpb_id_safe, cpb_id_index, 1) is "9" then
                set cpb_id_index to cpb_id_index - 1
            else
                set cpb_id_scan to no
            end
        end
        if cpb_id_index < 0 then
            give back "1" + _repeat_text("0", cpb_id_len)
        end
        set cpb_id_digit to _char_code(text.slice(cpb_id_safe, cpb_id_index, 1)) - 48 + 1
        set cpb_id_prefix to ""
        if cpb_id_index > 0 then
            set cpb_id_prefix to text.slice(cpb_id_safe, 0, cpb_id_index)
        end
        set cpb_id_zeros to _repeat_text("0", cpb_id_len - cpb_id_index - 1)
        give back cpb_id_prefix + to_text(cpb_id_digit) + cpb_id_zeros
    end

    to _decimal_div_small(cpb_dds_text, cpb_dds_divisor)
        set cpb_dds_safe to _require_text(cpb_dds_text, "text")
        if length(cpb_dds_safe) > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        set cpb_dds_div to _require_int(cpb_dds_divisor, "divisor")
        if cpb_dds_div < 1 then
            _fail("divisor must be at least 1")
        end
        if cpb_dds_div > math.floor(MAX_SAFE_INTEGER / 10) then
            _fail("divisor is too large")
        end
        set cpb_dds_remainder to 0
        set cpb_dds_started to no
        set cpb_dds_parts to []
        set cpb_dds_index to 0
        while cpb_dds_index < length(cpb_dds_safe)
            set cpb_dds_digit to _char_code(text.slice(cpb_dds_safe, cpb_dds_index, 1)) - 48
            if cpb_dds_digit < 0 or cpb_dds_digit > 9 then
                _fail("text must contain only digits")
            end
            set cpb_dds_value to cpb_dds_remainder * 10 + cpb_dds_digit
            set cpb_dds_quotient to math.floor(cpb_dds_value / cpb_dds_div)
            set cpb_dds_remainder to cpb_dds_value - cpb_dds_quotient * cpb_dds_div
            if cpb_dds_quotient > 0 or cpb_dds_started then
                set cpb_dds_started to yes
                set cpb_dds_parts to push(cpb_dds_parts, to_text(cpb_dds_quotient))
            end
            set cpb_dds_index to cpb_dds_index + 1
        end
        if not cpb_dds_started then
            give back "0"
        end
        give back text.join(cpb_dds_parts, "")
    end

    to _decimal_mod_small(cpb_dms_text, cpb_dms_divisor)
        set cpb_dms_safe to _require_text(cpb_dms_text, "text")
        if length(cpb_dms_safe) > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        set cpb_dms_div to _require_int(cpb_dms_divisor, "divisor")
        if cpb_dms_div < 1 then
            _fail("divisor must be at least 1")
        end
        if cpb_dms_div > math.floor(MAX_SAFE_INTEGER / 10) then
            _fail("divisor is too large")
        end
        set cpb_dms_remainder to 0
        set cpb_dms_index to 0
        while cpb_dms_index < length(cpb_dms_safe)
            set cpb_dms_digit to _char_code(text.slice(cpb_dms_safe, cpb_dms_index, 1)) - 48
            if cpb_dms_digit < 0 or cpb_dms_digit > 9 then
                _fail("text must contain only digits")
            end
            set cpb_dms_remainder to (cpb_dms_remainder * 10 + cpb_dms_digit) % cpb_dms_div
            set cpb_dms_index to cpb_dms_index + 1
        end
        give back cpb_dms_remainder
    end

    to _round_half(cpb_rh_value)
        set cpb_rh_n to _require_number(cpb_rh_value, "value")
        if cpb_rh_n is 0 then
            set cpb_rh_n to 0.0
        end
        set cpb_rh_sign to 1
        set cpb_rh_abs to cpb_rh_n
        if cpb_rh_n < 0 then
            set cpb_rh_sign to 0 - 1
            set cpb_rh_abs to 0 - cpb_rh_n
        end
        if cpb_rh_abs > MAX_FORMAT_VALUE then
            _fail("value is too large to format")
        end
        set cpb_rh_whole to math.floor(cpb_rh_abs)
        set cpb_rh_frac to cpb_rh_abs - cpb_rh_whole
        if cpb_rh_frac >= 0.5 then
            set cpb_rh_whole to cpb_rh_whole + 1
        end
        if cpb_rh_sign < 0 then
            give back 0 - cpb_rh_whole
        end
        give back cpb_rh_whole
    end

    to _validate_decimal_text(cpb_vdt_text, cpb_vdt_label)
        set cpb_vdt_safe to _require_text(cpb_vdt_text, cpb_vdt_label)
        if length(cpb_vdt_safe) < 1 then
            _fail(cpb_vdt_label + " must be a decimal number")
        end
        if length(cpb_vdt_safe) > MAX_TEXT_LENGTH then
            _fail(cpb_vdt_label + " is too large")
        end
        set cpb_vdt_dots to 0
        set cpb_vdt_digits to 0
        set cpb_vdt_index to 0
        while cpb_vdt_index < length(cpb_vdt_safe)
            set cpb_vdt_char to text.slice(cpb_vdt_safe, cpb_vdt_index, 1)
            if cpb_vdt_char is "e" or cpb_vdt_char is "E" then
                _fail(cpb_vdt_label + " must not use exponent notation")
            end
            if cpb_vdt_char is "." then
                set cpb_vdt_dots to cpb_vdt_dots + 1
                if cpb_vdt_dots > 1 then
                    _fail(cpb_vdt_label + " must be a decimal number")
                end
                if cpb_vdt_index is 0 or cpb_vdt_index is length(cpb_vdt_safe) - 1 then
                    _fail(cpb_vdt_label + " must be a decimal number")
                end
            else
                set cpb_vdt_code to _char_code(cpb_vdt_char)
                if cpb_vdt_code < 48 or cpb_vdt_code > 57 then
                    _fail(cpb_vdt_label + " must contain only digits and a decimal point")
                end
                set cpb_vdt_digits to cpb_vdt_digits + 1
            end
            set cpb_vdt_index to cpb_vdt_index + 1
        end
        if cpb_vdt_digits < 1 then
            _fail(cpb_vdt_label + " must be a decimal number")
        end
        give back cpb_vdt_safe
    end

    to _strip_leading_zeros(cpb_slz_text)
        set cpb_slz_safe to _require_text(cpb_slz_text, "text")
        if length(cpb_slz_safe) > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        if length(cpb_slz_safe) < 1 then
            _fail("text must contain only digits")
        end
        set cpb_slz_check to 0
        while cpb_slz_check < length(cpb_slz_safe)
            set cpb_slz_code to _char_code(text.slice(cpb_slz_safe, cpb_slz_check, 1))
            if cpb_slz_code < 48 or cpb_slz_code > 57 then
                _fail("text must contain only digits")
            end
            set cpb_slz_check to cpb_slz_check + 1
        end
        set cpb_slz_index to 0
        while cpb_slz_index < length(cpb_slz_safe) - 1 and text.slice(cpb_slz_safe, cpb_slz_index, 1) is "0"
            set cpb_slz_index to cpb_slz_index + 1
        end
        give back text.slice(cpb_slz_safe, cpb_slz_index, length(cpb_slz_safe) - cpb_slz_index)
    end

    to _scale_decimal_text(cpb_sdt_text, cpb_sdt_places)
        set cpb_sdt_safe to _validate_decimal_text(cpb_sdt_text, "decimal text")
        set cpb_sdt_shift to _require_int(cpb_sdt_places, "places")
        if cpb_sdt_shift < 0 then
            _fail("places must not be negative")
        end
        if cpb_sdt_shift > MAX_TEXT_LENGTH then
            _fail("places is too large")
        end
        if cpb_sdt_shift is 0 then
            give back cpb_sdt_safe
        end

        set cpb_sdt_dot to text.index_of(cpb_sdt_safe, ".")
        set cpb_sdt_int to cpb_sdt_safe
        set cpb_sdt_frac to ""
        if cpb_sdt_dot is not nothing then
            set cpb_sdt_int to text.slice(cpb_sdt_safe, 0, cpb_sdt_dot)
            set cpb_sdt_frac to text.slice(cpb_sdt_safe, cpb_sdt_dot + 1, length(cpb_sdt_safe) - cpb_sdt_dot - 1)
        end

        set cpb_sdt_combined to cpb_sdt_int + cpb_sdt_frac
        set cpb_sdt_pos to length(cpb_sdt_int) + cpb_sdt_shift
        set cpb_sdt_out_int to cpb_sdt_combined
        set cpb_sdt_out_frac to ""
        if cpb_sdt_pos >= length(cpb_sdt_combined) then
            set cpb_sdt_out_int to cpb_sdt_combined + _repeat_text("0", cpb_sdt_pos - length(cpb_sdt_combined))
        else
            set cpb_sdt_out_int to text.slice(cpb_sdt_combined, 0, cpb_sdt_pos)
            set cpb_sdt_out_frac to text.slice(cpb_sdt_combined, cpb_sdt_pos, length(cpb_sdt_combined) - cpb_sdt_pos)
        end

        set cpb_sdt_out_int to _strip_leading_zeros(cpb_sdt_out_int)
        if cpb_sdt_out_frac is "" then
            if length(cpb_sdt_out_int) > MAX_TEXT_LENGTH then
                _fail("scaled decimal text is too large")
            end
            give back cpb_sdt_out_int
        end
        if length(cpb_sdt_out_int) + 1 + length(cpb_sdt_out_frac) > MAX_TEXT_LENGTH then
            _fail("scaled decimal text is too large")
        end
        give back cpb_sdt_out_int + "." + cpb_sdt_out_frac
    end

    to _fixed_text_is_zero(cpb_ftz_text)
        set cpb_ftz_safe to _require_text(cpb_ftz_text, "text")
        if length(cpb_ftz_safe) > MAX_TEXT_LENGTH then
            _fail("text is too large")
        end
        set cpb_ftz_index to 0
        while cpb_ftz_index < length(cpb_ftz_safe)
            set cpb_ftz_char to text.slice(cpb_ftz_safe, cpb_ftz_index, 1)
            if cpb_ftz_char is not "0" and cpb_ftz_char is not "." then
                give back no
            end
            set cpb_ftz_index to cpb_ftz_index + 1
        end
        give back yes
    end

    to _expand_exponent_decimal(cpb_eed_text, cpb_eed_label)
        set cpb_eed_safe to _require_text(cpb_eed_text, cpb_eed_label)
        if length(cpb_eed_safe) < 1 then
            _fail(cpb_eed_label + " must be a decimal number")
        end
        if length(cpb_eed_safe) > MAX_TEXT_LENGTH then
            _fail(cpb_eed_label + " is too large")
        end
        set cpb_eed_sign to ""
        set cpb_eed_body to cpb_eed_safe
        set cpb_eed_first to text.slice(cpb_eed_safe, 0, 1)
        if cpb_eed_first is "-" then
            set cpb_eed_sign to "-"
            set cpb_eed_body to text.slice(cpb_eed_safe, 1, length(cpb_eed_safe) - 1)
        else if cpb_eed_first is "+" then
            set cpb_eed_body to text.slice(cpb_eed_safe, 1, length(cpb_eed_safe) - 1)
        end
        if length(cpb_eed_body) < 1 then
            _fail(cpb_eed_label + " must be a decimal number")
        end

        set cpb_eed_epos to text.index_of(cpb_eed_body, "e")
        if cpb_eed_epos is nothing then
            set cpb_eed_epos to text.index_of(cpb_eed_body, "E")
        end
        set cpb_eed_mantissa to cpb_eed_body
        set cpb_eed_exp_text to ""
        set cpb_eed_has_exp to no
        if cpb_eed_epos is not nothing then
            set cpb_eed_has_exp to yes
            set cpb_eed_mantissa to text.slice(cpb_eed_body, 0, cpb_eed_epos)
            set cpb_eed_exp_text to text.slice(cpb_eed_body, cpb_eed_epos + 1, length(cpb_eed_body) - cpb_eed_epos - 1)
        end
        set cpb_eed_mantissa to _validate_decimal_text(cpb_eed_mantissa, cpb_eed_label)

        set cpb_eed_exp to 0
        if cpb_eed_has_exp then
            if length(cpb_eed_exp_text) < 1 then
                _fail(cpb_eed_label + " has an invalid exponent")
            end
            set cpb_eed_exp_sign to 1
            set cpb_eed_exp_first to text.slice(cpb_eed_exp_text, 0, 1)
            if cpb_eed_exp_first is "-" then
                set cpb_eed_exp_sign to 0 - 1
                set cpb_eed_exp_text to text.slice(cpb_eed_exp_text, 1, length(cpb_eed_exp_text) - 1)
            else if cpb_eed_exp_first is "+" then
                set cpb_eed_exp_text to text.slice(cpb_eed_exp_text, 1, length(cpb_eed_exp_text) - 1)
            end
            if length(cpb_eed_exp_text) < 1 then
                _fail(cpb_eed_label + " has an invalid exponent")
            end
            set cpb_eed_ei to 0
            while cpb_eed_ei < length(cpb_eed_exp_text)
                set cpb_eed_ecode to _char_code(text.slice(cpb_eed_exp_text, cpb_eed_ei, 1))
                if cpb_eed_ecode < 48 or cpb_eed_ecode > 57 then
                    _fail(cpb_eed_label + " has an invalid exponent")
                end
                set cpb_eed_exp to cpb_eed_exp * 10 + (cpb_eed_ecode - 48)
                if cpb_eed_exp > MAX_TEXT_LENGTH then
                    _fail(cpb_eed_label + " is too large")
                end
                set cpb_eed_ei to cpb_eed_ei + 1
            end
            set cpb_eed_exp to cpb_eed_exp * cpb_eed_exp_sign
        end

        set cpb_eed_dot to text.index_of(cpb_eed_mantissa, ".")
        set cpb_eed_int to cpb_eed_mantissa
        set cpb_eed_frac to ""
        if cpb_eed_dot is not nothing then
            set cpb_eed_int to text.slice(cpb_eed_mantissa, 0, cpb_eed_dot)
            set cpb_eed_frac to text.slice(cpb_eed_mantissa, cpb_eed_dot + 1, length(cpb_eed_mantissa) - cpb_eed_dot - 1)
        end
        set cpb_eed_digits to cpb_eed_int + cpb_eed_frac
        set cpb_eed_point to length(cpb_eed_int) + cpb_eed_exp

        set cpb_eed_out to ""
        if cpb_eed_point <= 0 then
            set cpb_eed_zeros to 0 - cpb_eed_point
            if cpb_eed_zeros + length(cpb_eed_digits) + 2 > MAX_TEXT_LENGTH then
                _fail(cpb_eed_label + " is too large")
            end
            set cpb_eed_out to "0." + _repeat_text("0", cpb_eed_zeros) + cpb_eed_digits
        else if cpb_eed_point >= length(cpb_eed_digits) then
            if cpb_eed_point > MAX_TEXT_LENGTH then
                _fail(cpb_eed_label + " is too large")
            end
            set cpb_eed_out to cpb_eed_digits + _repeat_text("0", cpb_eed_point - length(cpb_eed_digits))
            set cpb_eed_out to _strip_leading_zeros(cpb_eed_out)
        else
            set cpb_eed_out_int to _strip_leading_zeros(text.slice(cpb_eed_digits, 0, cpb_eed_point))
            set cpb_eed_out_frac to text.slice(cpb_eed_digits, cpb_eed_point, length(cpb_eed_digits) - cpb_eed_point)
            set cpb_eed_out to cpb_eed_out_int + "." + cpb_eed_out_frac
        end

        if cpb_eed_sign is "-" and not _fixed_text_is_zero(cpb_eed_out) then
            give back "-" + cpb_eed_out
        end
        give back cpb_eed_out
    end

    to _decimal_text_from_number(cpb_dtn_value)
        set cpb_dtn_n to _require_number(cpb_dtn_value, "value")
        if cpb_dtn_n is 0 then
            give back "0"
        end
        give back _expand_exponent_decimal(to_text(cpb_dtn_n), "value")
    end

    to _format_decimal_text(cpb_fdt_text, cpb_fdt_decimals)
        set cpb_fdt_safe to _validate_decimal_text(cpb_fdt_text, "decimal text")
        set cpb_fdt_places to _require_int(cpb_fdt_decimals, "decimals")
        if cpb_fdt_places < 0 then
            _fail("decimals must not be negative")
        end
        if cpb_fdt_places > MAX_DECIMALS then
            _fail("decimals must be at most " + to_text(MAX_DECIMALS))
        end

        set cpb_fdt_dot to text.index_of(cpb_fdt_safe, ".")
        set cpb_fdt_int to cpb_fdt_safe
        set cpb_fdt_frac to ""
        if cpb_fdt_dot is not nothing then
            set cpb_fdt_int to text.slice(cpb_fdt_safe, 0, cpb_fdt_dot)
            set cpb_fdt_frac to text.slice(cpb_fdt_safe, cpb_fdt_dot + 1, length(cpb_fdt_safe) - cpb_fdt_dot - 1)
        end

        set cpb_fdt_kept to ""
        set cpb_fdt_index to 0
        while cpb_fdt_index < cpb_fdt_places
            if cpb_fdt_index < length(cpb_fdt_frac) then
                set cpb_fdt_kept to cpb_fdt_kept + text.slice(cpb_fdt_frac, cpb_fdt_index, 1)
            else
                set cpb_fdt_kept to cpb_fdt_kept + "0"
            end
            set cpb_fdt_index to cpb_fdt_index + 1
        end

        set cpb_fdt_round_digit to 0
        if cpb_fdt_places < length(cpb_fdt_frac) then
            set cpb_fdt_round_digit to _char_code(text.slice(cpb_fdt_frac, cpb_fdt_places, 1)) - 48
        end

        set cpb_fdt_combined to cpb_fdt_int + cpb_fdt_kept
        if cpb_fdt_round_digit >= 5 then
            set cpb_fdt_combined to _increment_digits(cpb_fdt_combined)
        end

        set cpb_fdt_out_int to cpb_fdt_combined
        set cpb_fdt_out_frac to ""
        if cpb_fdt_places > 0 then
            if length(cpb_fdt_combined) <= cpb_fdt_places then
                set cpb_fdt_out_frac to _pad_left(cpb_fdt_combined, cpb_fdt_places, "0")
                set cpb_fdt_out_int to "0"
            else
                set cpb_fdt_out_int to text.slice(cpb_fdt_combined, 0, length(cpb_fdt_combined) - cpb_fdt_places)
                set cpb_fdt_out_frac to text.slice(cpb_fdt_combined, length(cpb_fdt_combined) - cpb_fdt_places, cpb_fdt_places)
            end
        end

        if cpb_fdt_places is 0 then
            if length(cpb_fdt_out_int) > MAX_TEXT_LENGTH then
                _fail("formatted decimal text is too large")
            end
            give back cpb_fdt_out_int
        end
        if length(cpb_fdt_out_int) + 1 + length(cpb_fdt_out_frac) > MAX_TEXT_LENGTH then
            _fail("formatted decimal text is too large")
        end
        give back cpb_fdt_out_int + "." + cpb_fdt_out_frac
    end

    to _format_fixed(cpb_ff_value, cpb_ff_decimals)
        set cpb_ff_n to _require_number(cpb_ff_value, "value")
        if cpb_ff_n is 0 then
            set cpb_ff_n to 0.0
        end
        set cpb_ff_places to _require_decimals(cpb_ff_decimals, "decimals")
        set cpb_ff_sign to ""
        set cpb_ff_abs to cpb_ff_n
        if cpb_ff_abs < 0 then
            set cpb_ff_sign to "-"
            set cpb_ff_abs to 0 - cpb_ff_abs
        end
        set cpb_ff_factor to _pow10(cpb_ff_places)
        if cpb_ff_abs > MAX_FORMAT_VALUE / cpb_ff_factor then
            _fail("value is too large to format")
        end

        set cpb_ff_out to _format_decimal_text(_decimal_text_from_number(cpb_ff_abs), cpb_ff_places)
        if cpb_ff_sign is "-" and _fixed_text_is_zero(cpb_ff_out) then
            set cpb_ff_sign to ""
        end
        give back cpb_ff_sign + cpb_ff_out
    end

    to version()
        give back VERSION
    end

    to _clamp_ratio(cpb_cr_value)
        set cpb_cr_n to _require_number(cpb_cr_value, "ratio")
        if cpb_cr_n < 0 then
            give back 0.0
        end
        if cpb_cr_n > 1 then
            give back 1.0
        end
        give back cpb_cr_n + 0.0
    end

    // Public wrappers delegate to private helpers so co-imported modules that
    // define the same flat public names cannot hijack internal composition.
    to clamp_ratio(cpb_cr_value)
        give back _clamp_ratio(cpb_cr_value)
    end

    to _format_percent(cpb_fp_value, cpb_fp_options)
        _require_options(cpb_fp_options)
        set cpb_fp_n to _require_number(cpb_fp_value, "value")
        if cpb_fp_n is 0 then
            set cpb_fp_n to 0.0
        end
        set cpb_fp_decimals to _require_decimals(_option_int(cpb_fp_options, "decimals", 0), "decimals")
        set cpb_fp_clamp to _option_bool(cpb_fp_options, "clamp", no)
        set cpb_fp_ratio_mode to _option_bool(cpb_fp_options, "ratio", no)
        set cpb_fp_percent to cpb_fp_n
        if not cpb_fp_ratio_mode then
            if cpb_fp_clamp then
                if cpb_fp_percent < 0 then
                    set cpb_fp_percent to 0
                end
                if cpb_fp_percent > 100 then
                    set cpb_fp_percent to 100
                end
            end
            give back _format_fixed(cpb_fp_percent, cpb_fp_decimals) + "%"
        end

        set cpb_fp_abs to cpb_fp_n
        if cpb_fp_abs < 0 then
            set cpb_fp_abs to 0 - cpb_fp_abs
        end

        set cpb_fp_negative to cpb_fp_n < 0
        set cpb_fp_scaled_text to ""
        if cpb_fp_clamp and cpb_fp_n < 0 then
            set cpb_fp_scaled_text to "0"
            set cpb_fp_negative to no
        else if cpb_fp_clamp and cpb_fp_n > 1 then
            set cpb_fp_scaled_text to "100"
        else
            if cpb_fp_abs > MAX_FORMAT_VALUE / 100 then
                _fail("value is too large to format")
            end
            set cpb_fp_scaled_abs to cpb_fp_abs * 100
            set cpb_fp_factor to _pow10(cpb_fp_decimals)
            if cpb_fp_scaled_abs > MAX_FORMAT_VALUE / cpb_fp_factor then
                _fail("value is too large to format")
            end
            set cpb_fp_scaled_text to _scale_decimal_text(_decimal_text_from_number(cpb_fp_abs), 2)
        end

        set cpb_fp_out to _format_decimal_text(cpb_fp_scaled_text, cpb_fp_decimals)
        if cpb_fp_negative and not _fixed_text_is_zero(cpb_fp_out) then
            set cpb_fp_out to "-" + cpb_fp_out
        end
        give back cpb_fp_out + "%"
    end

    to format_percent(cpb_fp_value, cpb_fp_options)
        give back _format_percent(cpb_fp_value, cpb_fp_options)
    end

    to _repeat_glyph_fit(cpb_rgf_glyph, cpb_rgf_budget)
        // Choose how many copies of one glyph fit in a column budget. Wide
        // glyphs use their cell width; repeated regional indicators collapse
        // in pairs into single two-column flag clusters, so an even run of
        // N indicators occupies N columns, not 2N.
        if cpb_rgf_budget <= 0 then
            give back [0, 0]
        end
        set cpb_rgf_code to _char_code(cpb_rgf_glyph)
        if _is_regional_indicator_code(cpb_rgf_code) then
            if cpb_rgf_budget < 2 then
                give back [0, 0]
            end
            set cpb_rgf_ri_count to cpb_rgf_budget - (cpb_rgf_budget % 2)
            give back [cpb_rgf_ri_count, cpb_rgf_ri_count]
        end
        set cpb_rgf_width to _glyph_width(cpb_rgf_glyph)
        set cpb_rgf_count to math.floor(cpb_rgf_budget / cpb_rgf_width)
        give back [cpb_rgf_count, cpb_rgf_count * cpb_rgf_width]
    end

    to _render_bar(cpb_rb_progress, cpb_rb_options)
        _require_options(cpb_rb_options)
        set cpb_rb_p to _require_number(cpb_rb_progress, "progress")
        set cpb_rb_width to _require_width(_option_int(cpb_rb_options, "width", DEFAULT_WIDTH))
        set cpb_rb_fill to _option_text(cpb_rb_options, "fill", DEFAULT_FILL)
        set cpb_rb_empty to _option_text(cpb_rb_options, "empty", DEFAULT_EMPTY)
        set cpb_rb_head to _option_text(cpb_rb_options, "head", DEFAULT_HEAD)
        set cpb_rb_left to _option_text(cpb_rb_options, "left", DEFAULT_LEFT)
        set cpb_rb_right to _option_text(cpb_rb_options, "right", DEFAULT_RIGHT)
        set cpb_rb_ratio_mode to _option_bool(cpb_rb_options, "ratio", yes)

        if length(cpb_rb_fill) is not 1 then
            _fail("fill must be a single character")
        end
        if length(cpb_rb_empty) is not 1 then
            _fail("empty must be a single character")
        end
        if cpb_rb_head is not "" and length(cpb_rb_head) is not 1 then
            _fail("head must be empty or a single character")
        end
        _reject_controls(cpb_rb_fill, "fill")
        _reject_controls(cpb_rb_empty, "empty")
        _reject_controls(cpb_rb_head, "head")
        _reject_decoration(cpb_rb_left, "left")
        _reject_decoration(cpb_rb_right, "right")

        set cpb_rb_fill_width to _glyph_width(cpb_rb_fill)
        set cpb_rb_empty_width to _glyph_width(cpb_rb_empty)
        set cpb_rb_head_width to 0
        if cpb_rb_head is not "" then
            set cpb_rb_head_width to _glyph_width(cpb_rb_head)
        end
        if cpb_rb_fill_width < 1 then
            _fail("fill must occupy at least one terminal column")
        end
        if cpb_rb_empty_width < 1 then
            _fail("empty must occupy at least one terminal column")
        end
        if cpb_rb_head is not "" and cpb_rb_head_width < 1 then
            _fail("head must occupy at least one terminal column")
        end
        if cpb_rb_fill_width > cpb_rb_width then
            _fail("fill must fit within width")
        end
        // An empty glyph wider than width cannot fit any cell; the final
        // space-padding loop below clamps the remaining columns to spaces.
        if cpb_rb_head is not "" and cpb_rb_head_width > cpb_rb_width then
            set cpb_rb_head to ""
            set cpb_rb_head_width to 0
        end

        set cpb_rb_positive to cpb_rb_p > 0
        set cpb_rb_ratio to cpb_rb_p
        if not cpb_rb_ratio_mode then
            set cpb_rb_ratio to cpb_rb_p / 100
        end
        set cpb_rb_ratio to _clamp_ratio(cpb_rb_ratio)

        // Compute the cell count with plain floor semantics. IEEE underflow
        // of a tiny positive percentage ratio (p / 100) to zero preserves
        // partial progress through the positive-input flag rather than by
        // adding an absolute epsilon that would mis-round near cells.
        set cpb_rb_filled to math.floor(cpb_rb_ratio * cpb_rb_width)
        if cpb_rb_filled > cpb_rb_width then
            set cpb_rb_filled to cpb_rb_width
        end
        if cpb_rb_filled < 0 then
            set cpb_rb_filled to 0
        end
        if cpb_rb_positive and cpb_rb_filled is 0 then
            set cpb_rb_filled to 1
        end
        if cpb_rb_ratio < 1 and cpb_rb_filled >= cpb_rb_width then
            set cpb_rb_filled to cpb_rb_width - 1
        end
        if cpb_rb_filled < 0 then
            set cpb_rb_filled to 0
        end
        if cpb_rb_width is 1 and cpb_rb_positive then
            set cpb_rb_filled to 1
        end

        set cpb_rb_head_text to ""
        set cpb_rb_fill_cols to cpb_rb_filled
        if cpb_rb_head is not "" and cpb_rb_positive and cpb_rb_ratio < 1 then
            set cpb_rb_fill_cols to cpb_rb_filled - cpb_rb_head_width
            if cpb_rb_fill_cols < 0 then
                set cpb_rb_fill_cols to 0
            end
            set cpb_rb_head_text to cpb_rb_head
        end

        set cpb_rb_parts to []
        set cpb_rb_used to 0
        set cpb_rb_fill_fit to _repeat_glyph_fit(cpb_rb_fill, cpb_rb_fill_cols)
        set cpb_rb_fill_count to cpb_rb_fill_fit[0]
        if cpb_rb_fill_count > 0 then
            set cpb_rb_parts to push(cpb_rb_parts, _repeat_text(cpb_rb_fill, cpb_rb_fill_count))
            set cpb_rb_used to cpb_rb_fill_fit[1]
        end
        // A wide fill glyph never overspends the requested fill budget: any
        // remainder that cannot hold another complete glyph is padded with
        // spaces so empty/head glyphs still align to the requested columns.
        while cpb_rb_used < cpb_rb_fill_cols
            set cpb_rb_parts to push(cpb_rb_parts, " ")
            set cpb_rb_used to cpb_rb_used + 1
        end
        if cpb_rb_head_text is not "" and cpb_rb_used + cpb_rb_head_width <= cpb_rb_width then
            set cpb_rb_parts to push(cpb_rb_parts, cpb_rb_head_text)
            set cpb_rb_used to cpb_rb_used + cpb_rb_head_width
        end
        if cpb_rb_ratio < 1 then
            set cpb_rb_empty_fit to _repeat_glyph_fit(cpb_rb_empty, cpb_rb_width - cpb_rb_used)
            set cpb_rb_empty_count to cpb_rb_empty_fit[0]
            if cpb_rb_empty_count > 0 then
                set cpb_rb_parts to push(cpb_rb_parts, _repeat_text(cpb_rb_empty, cpb_rb_empty_count))
                set cpb_rb_used to cpb_rb_used + cpb_rb_empty_fit[1]
            end
        end
        if cpb_rb_used < cpb_rb_width then
            set cpb_rb_parts to push(cpb_rb_parts, _repeat_text(" ", cpb_rb_width - cpb_rb_used))
            set cpb_rb_used to cpb_rb_width
        end
        set cpb_rb_out to cpb_rb_left + text.join(cpb_rb_parts, "") + cpb_rb_right
        // Never let a non-reset SGR decoration bleed into subsequent output.
        set cpb_rb_left_state to _sgr_reset_state(cpb_rb_left)
        set cpb_rb_right_state to _sgr_reset_state(cpb_rb_right)
        set cpb_rb_needs_reset to no
        if cpb_rb_right_state is "color" then
            set cpb_rb_needs_reset to yes
        else if cpb_rb_right_state is "none" and cpb_rb_left_state is "color" then
            set cpb_rb_needs_reset to yes
        end
        if cpb_rb_needs_reset then
            set cpb_rb_out to cpb_rb_out + "\u001b[0m"
        end
        if length(cpb_rb_out) > MAX_TEXT_LENGTH then
            _fail("progress output is too large")
        end
        give back cpb_rb_out
    end

    to render_bar(cpb_rb_progress, cpb_rb_options)
        give back _render_bar(cpb_rb_progress, cpb_rb_options)
    end

    to _spinner_frames(cpb_sf_name)
        set cpb_sf_name_safe to _reject_controls(cpb_sf_name, "style")
        set cpb_sf_key to text.lowercase(text.trim(cpb_sf_name_safe))
        // Return fresh lists so callers can never alias or mutate the
        // built-in frame tables.
        if cpb_sf_key is "classic" or cpb_sf_key is "ascii" then
            give back ["|", "/", "-", "\\"]
        end
        if cpb_sf_key is "dots" or cpb_sf_key is "braille" then
            give back ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]
        end
        if cpb_sf_key is "line" or cpb_sf_key is "slash" then
            give back ["-", "\\", "|", "/"]
        end
        if cpb_sf_key is "bounce" then
            give back [".   ", " .  ", "  . ", "   .", "  . ", " .  "]
        end
        if cpb_sf_key is "arrows" or cpb_sf_key is "arrow" then
            give back ["←", "↖", "↑", "↗", "→", "↘", "↓", "↙"]
        end
        _fail("unknown spinner style: " + cpb_sf_name_safe)
        give back ["|", "/", "-", "\\"]
    end

    to spinner_frame(cpb_sp_index, cpb_sp_options)
        set cpb_sp_i to _require_int(cpb_sp_index, "index")
        set cpb_sp_frames to ["|", "/", "-", "\\"]
        if cpb_sp_options is nothing then
            set cpb_sp_frames to ["|", "/", "-", "\\"]
        else if is_text(cpb_sp_options) then
            set cpb_sp_frames to _spinner_frames(cpb_sp_options)
        else if is_list(cpb_sp_options) then
            if length(cpb_sp_options) < 1 then
                _fail("frames must not be empty")
            end
            set cpb_sp_frames to cpb_sp_options
        else if is_record(cpb_sp_options) then
            _record_keys_bounded(cpb_sp_options, "options")
            if _has_field(cpb_sp_options, "frames") then
                set cpb_sp_custom to _field(cpb_sp_options, "frames", nothing)
                if not is_list(cpb_sp_custom) or length(cpb_sp_custom) < 1 then
                    _fail("frames must be a non-empty list")
                end
                set cpb_sp_frames to cpb_sp_custom
            else
                set cpb_sp_style to _option_text(cpb_sp_options, "style", "classic")
                set cpb_sp_frames to _spinner_frames(cpb_sp_style)
            end
        else
            _fail("options must be text, list, record, or nothing")
        end

        set cpb_sp_total to length(cpb_sp_frames)
        if cpb_sp_total < 1 then
            _fail("frames must not be empty")
        end
        if cpb_sp_total > MAX_SPINNER_FRAMES then
            _fail("frames must contain at most " + to_text(MAX_SPINNER_FRAMES) + " entries")
        end
        set cpb_sp_pos to math.floor(cpb_sp_i % cpb_sp_total)
        if cpb_sp_pos < 0 then
            set cpb_sp_pos to cpb_sp_pos + cpb_sp_total
        end
        if cpb_sp_pos is 0 then
            set cpb_sp_pos to 0
        end
        if cpb_sp_pos < 0 then
            set cpb_sp_pos to 0
        end
        // Validate every frame so malformed custom lists are rejected
        // independently of the selected index. A cumulative character budget
        // bounds total work regardless of how entries are sized.
        set cpb_sp_validate_index to 0
        set cpb_sp_total_chars to 0
        while cpb_sp_validate_index < cpb_sp_total
            set cpb_sp_frame_value to cpb_sp_frames[cpb_sp_validate_index]
            if not is_text(cpb_sp_frame_value) then
                _fail("spinner frame must be text")
            end
            if length(cpb_sp_frame_value) < 1 then
                _fail("spinner frame must not be empty")
            end
            if length(cpb_sp_frame_value) > MAX_TEXT_LENGTH then
                _fail("spinner frame is too large")
            end
            set cpb_sp_total_chars to cpb_sp_total_chars + length(cpb_sp_frame_value)
            if cpb_sp_total_chars > MAX_SPINNER_TOTAL_CHARS then
                _fail("frames contain too many total characters (max " + to_text(MAX_SPINNER_TOTAL_CHARS) + ")")
            end
            _reject_controls(cpb_sp_frame_value, "spinner frame")
            _reject_zero_width_glyphs(cpb_sp_frame_value, "spinner frame")
            set cpb_sp_validate_index to cpb_sp_validate_index + 1
        end
        set cpb_sp_frame to cpb_sp_frames[cpb_sp_pos]
        give back cpb_sp_frame
    end

    to eta_label(cpb_eta_seconds, cpb_eta_options)
        _require_options(cpb_eta_options)
        set cpb_eta_value to _require_number(cpb_eta_seconds, "seconds")
        if cpb_eta_value < 0 then
            _fail("seconds must not be negative")
        end
        set cpb_eta_compact to _option_bool(cpb_eta_options, "compact", no)
        set cpb_eta_unit_style to _reject_controls(_option_text(cpb_eta_options, "unit_style", "short"), "unit_style")
        set cpb_eta_unit_key to text.lowercase(text.trim(cpb_eta_unit_style))
        if cpb_eta_unit_key is not "short" and cpb_eta_unit_key is not "long" then
            _fail("unit_style must be short or long")
        end

        if cpb_eta_value is 0 then
            set cpb_eta_value to 0.0
        end
        set cpb_eta_total to _round_half(cpb_eta_value)
        set cpb_eta_total_text to _strip_leading_zeros(_decimal_text_from_number(cpb_eta_total))
        set cpb_eta_hours_text to _decimal_div_small(cpb_eta_total_text, 3600)
        set cpb_eta_sec_rem to _decimal_mod_small(cpb_eta_total_text, 3600)
        set cpb_eta_minutes to math.floor(cpb_eta_sec_rem / 60)
        set cpb_eta_secs to cpb_eta_sec_rem - (cpb_eta_minutes * 60)
        if cpb_eta_minutes < 0 then
            set cpb_eta_minutes to 0
        end
        if cpb_eta_secs < 0 then
            set cpb_eta_secs to 0
        end

        if cpb_eta_compact then
            if cpb_eta_hours_text is not "0" then
                give back cpb_eta_hours_text + ":" + _pad_left(to_text(cpb_eta_minutes), 2, "0") + ":" + _pad_left(to_text(cpb_eta_secs), 2, "0")
            end
            give back to_text(cpb_eta_minutes) + ":" + _pad_left(to_text(cpb_eta_secs), 2, "0")
        end

        if cpb_eta_unit_key is "short" then
            if cpb_eta_hours_text is not "0" then
                give back cpb_eta_hours_text + "h " + to_text(cpb_eta_minutes) + "m " + to_text(cpb_eta_secs) + "s"
            end
            if cpb_eta_minutes > 0 then
                give back to_text(cpb_eta_minutes) + "m " + to_text(cpb_eta_secs) + "s"
            end
            give back to_text(cpb_eta_secs) + "s"
        end

        if cpb_eta_unit_key is "long" then
            set cpb_eta_hour_unit to "hours"
            if cpb_eta_hours_text is "1" then
                set cpb_eta_hour_unit to "hour"
            end
            set cpb_eta_minute_unit to "minutes"
            if cpb_eta_minutes is 1 then
                set cpb_eta_minute_unit to "minute"
            end
            set cpb_eta_second_unit to "seconds"
            if cpb_eta_secs is 1 then
                set cpb_eta_second_unit to "second"
            end
            if cpb_eta_hours_text is not "0" then
                give back cpb_eta_hours_text + " " + cpb_eta_hour_unit + " " + to_text(cpb_eta_minutes) + " " + cpb_eta_minute_unit + " " + to_text(cpb_eta_secs) + " " + cpb_eta_second_unit
            end
            if cpb_eta_minutes > 0 then
                give back to_text(cpb_eta_minutes) + " " + cpb_eta_minute_unit + " " + to_text(cpb_eta_secs) + " " + cpb_eta_second_unit
            end
            give back to_text(cpb_eta_secs) + " " + cpb_eta_second_unit
        end

        _fail("unit_style must be short or long")
        give back ""
    end

    // Exact decimal-string long division used to format count-based
    // percentages without discarding integer precision for large totals.
    to _dec_cmp(cpb_dc_left, cpb_dc_right)
        set cpb_dc_l to _strip_leading_zeros(cpb_dc_left)
        set cpb_dc_r to _strip_leading_zeros(cpb_dc_right)
        if length(cpb_dc_l) < length(cpb_dc_r) then
            give back 0 - 1
        end
        if length(cpb_dc_l) > length(cpb_dc_r) then
            give back 1
        end
        set cpb_dc_i to 0
        while cpb_dc_i < length(cpb_dc_l)
            set cpb_dc_a to _char_code(text.slice(cpb_dc_l, cpb_dc_i, 1))
            set cpb_dc_b to _char_code(text.slice(cpb_dc_r, cpb_dc_i, 1))
            if cpb_dc_a < cpb_dc_b then
                give back 0 - 1
            end
            if cpb_dc_a > cpb_dc_b then
                give back 1
            end
            set cpb_dc_i to cpb_dc_i + 1
        end
        give back 0
    end

    to _dec_mul_digit(cpb_dm_text, cpb_dm_digit)
        set cpb_dm_d to _require_int(cpb_dm_digit, "digit")
        if cpb_dm_d < 0 or cpb_dm_d > 9 then
            _fail("digit must be between 0 and 9")
        end
        if cpb_dm_d is 0 then
            give back "0"
        end
        set cpb_dm_safe to _strip_leading_zeros(_require_text(cpb_dm_text, "text"))
        set cpb_dm_out to ""
        set cpb_dm_carry to 0
        set cpb_dm_i to length(cpb_dm_safe) - 1
        while cpb_dm_i >= 0
            set cpb_dm_v to (_char_code(text.slice(cpb_dm_safe, cpb_dm_i, 1)) - 48) * cpb_dm_d + cpb_dm_carry
            set cpb_dm_out to to_text(cpb_dm_v - math.floor(cpb_dm_v / 10) * 10) + cpb_dm_out
            set cpb_dm_carry to math.floor(cpb_dm_v / 10)
            set cpb_dm_i to cpb_dm_i - 1
        end
        if cpb_dm_carry > 0 then
            set cpb_dm_out to to_text(cpb_dm_carry) + cpb_dm_out
        end
        give back _strip_leading_zeros(cpb_dm_out)
    end

    to _dec_sub(cpb_ds_left, cpb_ds_right)
        set cpb_ds_a to _strip_leading_zeros(cpb_ds_left)
        set cpb_ds_b to _strip_leading_zeros(cpb_ds_right)
        if _dec_cmp(cpb_ds_a, cpb_ds_b) < 0 then
            _fail("decimal subtraction underflow")
        end
        set cpb_ds_out to ""
        set cpb_ds_borrow to 0
        set cpb_ds_i to length(cpb_ds_a) - 1
        set cpb_ds_j to length(cpb_ds_b) - 1
        while cpb_ds_i >= 0
            set cpb_ds_da to _char_code(text.slice(cpb_ds_a, cpb_ds_i, 1)) - 48 - cpb_ds_borrow
            set cpb_ds_db to 0
            if cpb_ds_j >= 0 then
                set cpb_ds_db to _char_code(text.slice(cpb_ds_b, cpb_ds_j, 1)) - 48
            end
            if cpb_ds_da < cpb_ds_db then
                set cpb_ds_da to cpb_ds_da + 10
                set cpb_ds_borrow to 1
            else
                set cpb_ds_borrow to 0
            end
            set cpb_ds_out to to_text(cpb_ds_da - cpb_ds_db) + cpb_ds_out
            set cpb_ds_i to cpb_ds_i - 1
            set cpb_ds_j to cpb_ds_j - 1
        end
        give back _strip_leading_zeros(cpb_ds_out)
    end

    to _dec_div_step(cpb_dd_rem, cpb_dd_den, cpb_dd_digit)
        set cpb_dd_next to cpb_dd_rem + to_text(_require_int(cpb_dd_digit, "digit"))
        if cpb_dd_rem is "0" then
            set cpb_dd_next to to_text(_require_int(cpb_dd_digit, "digit"))
        end
        set cpb_dd_q to 9
        while cpb_dd_q > 0 and _dec_cmp(_dec_mul_digit(cpb_dd_den, cpb_dd_q), cpb_dd_next) > 0
            set cpb_dd_q to cpb_dd_q - 1
        end
        set cpb_dd_sub to _dec_mul_digit(cpb_dd_den, cpb_dd_q)
        set cpb_dd_newrem to _dec_sub(cpb_dd_next, cpb_dd_sub)
        give back [to_text(cpb_dd_q), cpb_dd_newrem]
    end

    to _percent_text_from_counts(cpb_pc_cur, cpb_pc_tot, cpb_pc_decimals)
        set cpb_pc_cur_n to _require_int(cpb_pc_cur, "current")
        set cpb_pc_tot_n to _require_int(cpb_pc_tot, "total")
        set cpb_pc_places to _require_decimals(cpb_pc_decimals, "decimals")
        if cpb_pc_tot_n < 1 then
            _fail("total must be greater than 0")
        end
        if cpb_pc_cur_n < 0 then
            set cpb_pc_cur_n to 0
        end
        if cpb_pc_cur_n > cpb_pc_tot_n then
            set cpb_pc_cur_n to cpb_pc_tot_n
        end
        set cpb_pc_num to _decimal_text_from_number(cpb_pc_cur_n) + "00"
        set cpb_pc_den to _decimal_text_from_number(cpb_pc_tot_n)
        set cpb_pc_rem to "0"
        set cpb_pc_int to ""
        set cpb_pc_started to no
        set cpb_pc_i to 0
        while cpb_pc_i < length(cpb_pc_num)
            set cpb_pc_digit to _char_code(text.slice(cpb_pc_num, cpb_pc_i, 1)) - 48
            set cpb_pc_step to _dec_div_step(cpb_pc_rem, cpb_pc_den, cpb_pc_digit)
            set cpb_pc_q to cpb_pc_step[0]
            set cpb_pc_rem to cpb_pc_step[1]
            if cpb_pc_q is not "0" or cpb_pc_started then
                set cpb_pc_started to yes
                set cpb_pc_int to cpb_pc_int + cpb_pc_q
            end
            set cpb_pc_i to cpb_pc_i + 1
        end
        if not cpb_pc_started then
            set cpb_pc_int to "0"
        end
        set cpb_pc_frac to ""
        set cpb_pc_fi to 0
        while cpb_pc_fi < cpb_pc_places + 1
            set cpb_pc_step to _dec_div_step(cpb_pc_rem, cpb_pc_den, 0)
            set cpb_pc_frac to cpb_pc_frac + cpb_pc_step[0]
            set cpb_pc_rem to cpb_pc_step[1]
            set cpb_pc_fi to cpb_pc_fi + 1
        end
        set cpb_pc_kept to ""
        if cpb_pc_places > 0 then
            set cpb_pc_kept to text.slice(cpb_pc_frac, 0, cpb_pc_places)
        end
        set cpb_pc_combined to cpb_pc_int + cpb_pc_kept
        set cpb_pc_round_digit to _char_code(text.slice(cpb_pc_frac, cpb_pc_places, 1)) - 48
        if cpb_pc_round_digit >= 5 then
            set cpb_pc_combined to _increment_digits(cpb_pc_combined)
        end
        if cpb_pc_places is 0 then
            give back cpb_pc_combined
        end
        if length(cpb_pc_combined) <= cpb_pc_places then
            give back "0." + _pad_left(cpb_pc_combined, cpb_pc_places, "0")
        end
        give back text.slice(cpb_pc_combined, 0, length(cpb_pc_combined) - cpb_pc_places) + "." + text.slice(cpb_pc_combined, length(cpb_pc_combined) - cpb_pc_places, cpb_pc_places)
    end

    to format_progress(cpb_fp2_current, cpb_fp2_total, cpb_fp2_options)
        _require_options(cpb_fp2_options)
        set cpb_fp2_cur to _require_int(cpb_fp2_current, "current")
        set cpb_fp2_tot to _require_int(cpb_fp2_total, "total")
        if cpb_fp2_tot <= 0 then
            _fail("total must be greater than 0")
        end
        if cpb_fp2_cur < 0 then
            _fail("current must not be negative")
        end
        set cpb_fp2_display_cur to cpb_fp2_cur
        if cpb_fp2_display_cur > cpb_fp2_tot then
            set cpb_fp2_display_cur to cpb_fp2_tot
        end
        set cpb_fp2_ratio to cpb_fp2_cur / cpb_fp2_tot
        set cpb_fp2_clamped to _clamp_ratio(cpb_fp2_ratio)
        set cpb_fp2_width to _require_width(_option_int(cpb_fp2_options, "width", DEFAULT_WIDTH))
        set cpb_fp2_percent_decimals to _require_decimals(_option_int(cpb_fp2_options, "decimals", 0), "decimals")
        set cpb_fp2_show_counts to _option_bool(cpb_fp2_options, "show_counts", yes)
        set cpb_fp2_show_percent to _option_bool(cpb_fp2_options, "show_percent", yes)
        set cpb_fp2_label to _reject_controls(_option_text(cpb_fp2_options, "label", ""), "label")
        _reject_zero_width_glyphs(cpb_fp2_label, "label")
        _reject_invisible_text(cpb_fp2_label, "label")

        set cpb_fp2_custom_bar to no
        if is_record(cpb_fp2_options) then
            set cpb_fp2_keys to _record_keys_bounded(cpb_fp2_options, "options")
            if contains(cpb_fp2_keys, "fill") or contains(cpb_fp2_keys, "empty") or contains(cpb_fp2_keys, "head") or contains(cpb_fp2_keys, "left") or contains(cpb_fp2_keys, "right") then
                set cpb_fp2_custom_bar to yes
            end
        end
        if cpb_fp2_custom_bar then
            set cpb_fp2_bar to _render_bar(cpb_fp2_clamped, {
                width: cpb_fp2_width,
                ratio: yes,
                fill: _option_text(cpb_fp2_options, "fill", DEFAULT_FILL),
                empty: _option_text(cpb_fp2_options, "empty", DEFAULT_EMPTY),
                head: _option_text(cpb_fp2_options, "head", DEFAULT_HEAD),
                left: _option_text(cpb_fp2_options, "left", DEFAULT_LEFT),
                right: _option_text(cpb_fp2_options, "right", DEFAULT_RIGHT)
            })
        else
            set cpb_fp2_bar to _render_bar(cpb_fp2_clamped, {width: cpb_fp2_width, ratio: yes})
        end

        set cpb_fp2_parts to []
        if cpb_fp2_label is not "" then
            set cpb_fp2_parts to push(cpb_fp2_parts, cpb_fp2_label)
        end
        set cpb_fp2_parts to push(cpb_fp2_parts, cpb_fp2_bar)
        if cpb_fp2_show_percent then
            set cpb_fp2_parts to push(cpb_fp2_parts, _percent_text_from_counts(cpb_fp2_display_cur, cpb_fp2_tot, cpb_fp2_percent_decimals) + "%")
        end
        if cpb_fp2_show_counts then
            set cpb_fp2_parts to push(cpb_fp2_parts, to_text(math.floor(cpb_fp2_display_cur)) + "/" + to_text(math.floor(cpb_fp2_tot)))
        end

        set cpb_fp2_out to text.join(cpb_fp2_parts, " ")
        if length(cpb_fp2_out) > MAX_TEXT_LENGTH then
            _fail("progress output is too large")
        end
        if is_record(cpb_fp2_options) then
            set cpb_fp2_final_keys to _record_keys_bounded(cpb_fp2_options, "options")
            if contains(cpb_fp2_final_keys, "ncols") then
                set cpb_fp2_ncols to _require_int(collections.field(cpb_fp2_options, "ncols"), "ncols")
                if cpb_fp2_ncols < 0 or cpb_fp2_ncols > MAX_WIDTH then
                    _fail("ncols must be between 0 and " + to_text(MAX_WIDTH))
                end
                set cpb_fp2_out to _truncate_columns(cpb_fp2_out, cpb_fp2_ncols)
                if length(cpb_fp2_out) > MAX_TEXT_LENGTH then
                    _fail("progress output is too large")
                end
            end
        end
        give back cpb_fp2_out
    end
end
