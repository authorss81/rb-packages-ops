// Hardening coverage for data_jaro_winkler: omitted-argument defaults, numeric
// guard boundaries, inclusive size caps at every entry point, the documented
// empty-side and identical-input exemptions, odd transposition flooring,
// strsim reference pairs, and Unicode boundary code points.

test "omitted optional arguments use the documented defaults"
    import data_jaro_winkler to J

    expect J.jaro_winkler_with_prefix("MARTHA", "MARHTA") to be J.jaro_winkler("MARTHA", "MARHTA")
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX") to be J.jaro_winkler("abcdefgh", "abcdefgX")
    expect J.jaro_winkler_with_scaling("MARTHA", "MARHTA") to be J.jaro_winkler("MARTHA", "MARHTA")
    expect J.jaro_winkler_with_scaling("abcdefgh", "abcdefgX") to be J.jaro_winkler("abcdefgh", "abcdefgX")
    expect J.jaro_is_match("MARTHA", "MARHTA") to be J.jaro_is_match("MARTHA", "MARHTA", 0.7)
    expect J.jaro_is_match("MARTHA", "MARHTA") to be yes
    expect J.jaro_is_match("abc", "xyz") to be no
end

test "optional numeric arguments accept whole floats and inclusive limits"
    import data_jaro_winkler to J

    expect J.jaro_winkler_with_prefix("MARTHA", "MARHTA", 2.0) to be J.jaro_winkler_with_prefix("MARTHA", "MARHTA", 2)
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 4.0) to be J.jaro_winkler("abcdefgh", "abcdefgX")
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 100) to be J.jaro_winkler("abcdefgh", "abcdefgX")
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 1e308) to be J.jaro_winkler("abcdefgh", "abcdefgX")
    expect J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.0) to be J.jaro("MARTHA", "MARHTA")
    expect J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.25) to be J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.250)
    expect J.jaro_is_match("MARTHA", "MARHTA", 0.0) to be yes
    expect J.jaro_is_match("MARTHA", "MARHTA", 1.0) to be no
end

test "non-finite numeric constructions fail before reaching the API"
    import data_jaro_winkler to J

    // The runtime refuses to materialize non-finite numbers, so these guards
    // are defense in depth. Verify the constructions themselves fail rather
    // than pretending the API rejected a value that never existed.
    set djwh_overflow_caught to no
    set djwh_nan_caught to no
    set djwh_log_caught to no
    set djwh_literal_inf_caught to no
    try
        math.exp(1000)
    catch problem
        set djwh_overflow_caught to yes
    end
    try
        math.sqrt(-1)
    catch problem
        set djwh_nan_caught to yes
    end
    try
        math.log(0)
    catch problem
        set djwh_log_caught to yes
    end
    try
        set djwh_infinity to 1e309
    catch problem
        set djwh_literal_inf_caught to yes
    end
    expect djwh_overflow_caught to be yes
    expect djwh_nan_caught to be yes
    expect djwh_log_caught to be yes
    expect djwh_literal_inf_caught to be yes

    // Extreme finite values do reach the API and must be rejected by the
    // inclusive range guards instead of overflowing into the score.
    for each djwh_bad_scaling in [1e308, -1e308, 0.2500000001, -0.0000000001]
        set djwh_scaling_caught to no
        try
            J.jaro_winkler_with_scaling("MARTHA", "MARHTA", djwh_bad_scaling)
        catch problem
            set djwh_scaling_caught to yes
        end
        expect djwh_scaling_caught to be yes
    end
    for each djwh_bad_threshold in [1e308, -1e308, 1.0000000001, -0.0000000001]
        set djwh_threshold_caught to no
        try
            J.jaro_is_match("MARTHA", "MARHTA", djwh_bad_threshold)
        catch problem
            set djwh_threshold_caught to yes
        end
        expect djwh_threshold_caught to be yes
    end
    for each djwh_bad_prefix in [-1, -1e308, 4.5, 0.5]
        set djwh_prefix_caught to no
        try
            J.jaro_winkler_with_prefix("MARTHA", "MARHTA", djwh_bad_prefix)
        catch problem
            set djwh_prefix_caught to yes
        end
        expect djwh_prefix_caught to be yes
    end
    // The maximum finite value is a valid prefix length and clamps to four.
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 1.7976931348623157e308) to be J.jaro_winkler("abcdefgh", "abcdefgX")
end

test "exact inclusive size caps are accepted by every entry point"
    import data_jaro_winkler to J

    to djwh_cap_rep(unit, count)
        set djwh_cr to unit
        while length(djwh_cr) < count
            set djwh_cr to djwh_cr + djwh_cr
        end
        give back text.slice(djwh_cr, 0, count)
    end

    set djwh_cap_edge to djwh_cap_rep("a", 4096)
    expect length(djwh_cap_edge) to be 4096
    expect J.jaro(djwh_cap_edge, "b") to be 0
    expect J.jaro_winkler(djwh_cap_edge, "b") to be 0
    expect J.jaro_winkler_with_prefix(djwh_cap_edge, "b", 4) to be 0
    expect J.jaro_winkler_with_scaling(djwh_cap_edge, "b", 0.1) to be 0
    expect J.jaro_is_match(djwh_cap_edge, "b", 0) to be yes

    set djwh_cap_a to djwh_cap_rep("a", 1000)
    set djwh_cap_b to text.slice(djwh_cap_a, 0, 999) + "b"
    expect length(djwh_cap_a) * length(djwh_cap_b) to be 1000000
    expect math.abs(J.jaro(djwh_cap_a, djwh_cap_b) - 0.9993333333333334) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler(djwh_cap_a, djwh_cap_b) - 0.9996) < 0.000000001 to be yes
    expect J.jaro_winkler_with_prefix(djwh_cap_a, djwh_cap_b, 4) to be J.jaro_winkler(djwh_cap_a, djwh_cap_b)
    expect J.jaro_winkler_with_scaling(djwh_cap_a, djwh_cap_b, 0.1) to be J.jaro_winkler(djwh_cap_a, djwh_cap_b)
    expect J.jaro_is_match(djwh_cap_a, djwh_cap_b, 0) to be yes
end

test "every entry point rejects over-limit inputs catchably"
    import data_jaro_winkler to J

    to djwh_guard_rep(unit, count)
        set djwh_gr to unit
        while length(djwh_gr) < count
            set djwh_gr to djwh_gr + djwh_gr
        end
        give back text.slice(djwh_gr, 0, count)
    end

    set djwh_guard_long to djwh_guard_rep("a", 4097)
    set djwh_guard_wide_a to djwh_guard_rep("a", 1001)
    set djwh_guard_wide_b to text.slice(djwh_guard_wide_a, 0, 1000) + "b"
    expect length(djwh_guard_long) to be 4097
    expect length(djwh_guard_wide_a) * length(djwh_guard_wide_b) to be 1002001

    set djwh_jaro_length_caught to no
    set djwh_winkler_length_caught to no
    set djwh_prefix_length_caught to no
    set djwh_scaling_length_caught to no
    set djwh_match_length_caught to no
    try
        J.jaro(djwh_guard_long, "b")
    catch problem
        set djwh_jaro_length_caught to yes
    end
    try
        J.jaro_winkler(djwh_guard_long, "b")
    catch problem
        set djwh_winkler_length_caught to yes
    end
    try
        J.jaro_winkler_with_prefix(djwh_guard_long, "b", 4)
    catch problem
        set djwh_prefix_length_caught to yes
    end
    try
        J.jaro_winkler_with_scaling(djwh_guard_long, "b", 0.1)
    catch problem
        set djwh_scaling_length_caught to yes
    end
    try
        J.jaro_is_match(djwh_guard_long, "b", 0.5)
    catch problem
        set djwh_match_length_caught to yes
    end
    expect djwh_jaro_length_caught to be yes
    expect djwh_winkler_length_caught to be yes
    expect djwh_prefix_length_caught to be yes
    expect djwh_scaling_length_caught to be yes
    expect djwh_match_length_caught to be yes

    // The old product-cell cap was removed; only the 4096 code-point length cap
    // applies, so 1001-by-1001 inputs score normally through every entry point.
    expect J.jaro(djwh_guard_wide_a, djwh_guard_wide_b) <= 1 to be yes
    expect J.jaro(djwh_guard_wide_a, djwh_guard_wide_b) >= 0 to be yes
    expect J.jaro_winkler(djwh_guard_wide_a, djwh_guard_wide_b) <= 1 to be yes
    expect J.jaro_winkler_with_prefix(djwh_guard_wide_a, djwh_guard_wide_b, 4) to be J.jaro_winkler(djwh_guard_wide_a, djwh_guard_wide_b)
    expect J.jaro_winkler_with_scaling(djwh_guard_wide_a, djwh_guard_wide_b, 0.1) to be J.jaro_winkler(djwh_guard_wide_a, djwh_guard_wide_b)
    expect J.jaro_is_match(djwh_guard_wide_a, djwh_guard_wide_b, 0.5) to be yes
end

test "over-limit identical and empty-side inputs are rejected before fast paths"
    import data_jaro_winkler to J

    to djwh_exempt_rep(unit, count)
        set djwh_er to unit
        while length(djwh_er) < count
            set djwh_er to djwh_er + djwh_er
        end
        give back text.slice(djwh_er, 0, count)
    end

    set djwh_exempt_long to djwh_exempt_rep("a", 5000)
    expect length(djwh_exempt_long) to be 5000
    set djwh_ident_caught to 0
    for each djwh_ident_call in ["jaro", "jaro_winkler", "jaro_winkler_with_prefix", "jaro_winkler_with_scaling", "jaro_is_match"]
        set djwh_ident_failed to no
        try
            if djwh_ident_call == "jaro" then
                J.jaro(djwh_exempt_long, djwh_exempt_long)
            else if djwh_ident_call == "jaro_winkler" then
                J.jaro_winkler(djwh_exempt_long, djwh_exempt_long)
            else if djwh_ident_call == "jaro_winkler_with_prefix" then
                J.jaro_winkler_with_prefix(djwh_exempt_long, djwh_exempt_long, 4)
            else if djwh_ident_call == "jaro_winkler_with_scaling" then
                J.jaro_winkler_with_scaling(djwh_exempt_long, djwh_exempt_long, 0.1)
            else
                J.jaro_is_match(djwh_exempt_long, djwh_exempt_long, 1)
            end
        catch problem
            set djwh_ident_failed to yes
        end
        if djwh_ident_failed then
            set djwh_ident_caught to djwh_ident_caught + 1
        end
    end
    expect djwh_ident_caught to be 5

    set djwh_empty_caught to no
    try
        J.jaro(djwh_exempt_long, "")
    catch problem
        set djwh_empty_caught to yes
    end
    expect djwh_empty_caught to be yes
    set djwh_empty_match_caught to no
    try
        J.jaro_is_match("", djwh_exempt_long, 0)
    catch problem
        set djwh_empty_match_caught to yes
    end
    expect djwh_empty_match_caught to be yes
end

test "odd transposition counts are floored before scoring"
    import data_jaro_winkler to J

    expect math.abs(J.jaro("abc", "bcaaaa") - 0.7222222222222222) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("abc", "bcaaaa") - 0.7222222222222222) < 0.000000001 to be yes
    expect J.jaro("abc", "bcaaaa") to be J.jaro("bcaaaa", "abc")
    expect J.jaro_winkler("abc", "bcaaaa") to be J.jaro_winkler("bcaaaa", "abc")
end

test "strsim reference pairs keep their documented scores"
    import data_jaro_winkler to J

    expect math.abs(J.jaro("dixon", "dicksonx") - 0.7666666666666666) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("dixon", "dicksonx") - 0.8133333333333332) < 0.000000001 to be yes
    expect math.abs(J.jaro("a jke", "jane a k") - 0.6) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("a jke", "jane a k") - 0.6) < 0.000000001 to be yes
    expect math.abs(J.jaro("Dinsdale", "D") - 0.7083333333333334) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("Dinsdale", "D") - 0.7375) < 0.000000001 to be yes
end

test "Unicode boundary code points decode and compare correctly"
    import data_jaro_winkler to J

    set djwh_cp_007f to bytes.text([127])
    set djwh_cp_0080 to bytes.text([194, 128])
    set djwh_cp_07ff to bytes.text([223, 191])
    set djwh_cp_0800 to bytes.text([224, 160, 128])
    set djwh_cp_ffff to bytes.text([239, 191, 191])
    set djwh_cp_10000 to bytes.text([240, 144, 128, 128])
    set djwh_cp_10001 to bytes.text([240, 144, 128, 129])
    set djwh_cp_10ffff to bytes.text([244, 143, 191, 191])
    expect length(djwh_cp_007f) to be 1
    expect length(djwh_cp_0080) to be 1
    expect length(djwh_cp_07ff) to be 1
    expect length(djwh_cp_0800) to be 1
    expect length(djwh_cp_ffff) to be 1
    expect length(djwh_cp_10000) to be 1
    expect length(djwh_cp_10ffff) to be 1
    expect J.jaro(djwh_cp_007f, djwh_cp_007f) to be 1
    expect J.jaro(djwh_cp_0080, djwh_cp_0080) to be 1
    expect J.jaro(djwh_cp_07ff, djwh_cp_0800) to be 0
    expect J.jaro(djwh_cp_ffff, djwh_cp_ffff) to be 1
    expect J.jaro(djwh_cp_10000, djwh_cp_10ffff) to be 0
    expect J.jaro(djwh_cp_10000, djwh_cp_10001) to be 0
    expect math.abs(J.jaro("a" + djwh_cp_10000 + "b", "a" + djwh_cp_10001 + "b") - 0.7777777777777777) < 0.000000001 to be yes

    expect J.jaro("e\u0301", "é") to be 0
    expect math.abs(J.jaro("e\u0301", "e\u0301x") - 0.8888888888888888) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("e\u0301", "e\u0301x") - 0.9111111111111111) < 0.000000001 to be yes
end

test "the exported decoder rejects malformed bytes and non-integer entries"
    import data_jaro_winkler to J

    // bytes.text refuses malformed input at construction, so exercise the
    // exported decoder directly to pin every rejection branch.
    set djwh_bad_bytes to [
        [255],
        [192, 128],
        [226, 130],
        [128],
        [237, 160, 128],
        [237, 191, 191],
        [244, 144, 128, 128],
        [245, 128, 128, 128],
        [192, 175],
        [224, 159, 191],
        [240, 143, 191, 191],
        [226, "x", 130],
        [226, 130.5, 130],
        [226, 300, 130],
        [240, 159, 152, yes],
        [240, 159, 152, -1],
        [195, nothing],
        [226, 130, "a"]
    ]
    for each djwh_bad in djwh_bad_bytes
        set djwh_one_caught to no
        try
            J._djw_decode_bytes(djwh_bad)
        catch problem
            set djwh_one_caught to yes
        end
        expect djwh_one_caught to be yes
    end

    // The decoder input itself must be a list, not text or a record.
    for each djwh_non_list in ["abc", 42, nothing]
        set djwh_non_list_caught to no
        try
            J._djw_decode_bytes(djwh_non_list)
        catch problem
            set djwh_non_list_caught to yes
        end
        expect djwh_non_list_caught to be yes
    end

    // Valid byte lists still decode to the documented code points.
    expect J._djw_decode_bytes([0]) to be [0]
    expect J._djw_decode_bytes([127]) to be [127]
    expect J._djw_decode_bytes([194, 128]) to be [128]
    expect J._djw_decode_bytes([223, 191]) to be [2047]
    expect J._djw_decode_bytes([224, 160, 128]) to be [2048]
    expect J._djw_decode_bytes([237, 159, 191]) to be [55295]
    expect J._djw_decode_bytes([238, 128, 128]) to be [57344]
    expect J._djw_decode_bytes([239, 191, 191]) to be [65535]
    expect J._djw_decode_bytes([240, 144, 128, 128]) to be [65536]
    expect J._djw_decode_bytes([244, 143, 191, 191]) to be [1114111]
    expect J._djw_decode_bytes([97, 0, 98]) to be [97, 0, 98]
end
