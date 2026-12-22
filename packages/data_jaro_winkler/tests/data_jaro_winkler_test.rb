// Nominal, boundary, and failure coverage for data_jaro_winkler.

test "jaro and jaro_winkler match the classic reference pairs"
    import data_jaro_winkler to J

    expect math.abs(J.jaro("MARTHA", "MARHTA") - 0.9444444444444445) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
    expect math.abs(J.jaro("DWAYNE", "DUANE") - 0.8222222222222223) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("DWAYNE", "DUANE") - 0.8400000000000001) < 0.000000001 to be yes
    expect math.abs(J.jaro("CRATE", "TRACE") - 0.7333333333333334) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("CRATE", "TRACE") - 0.7333333333333334) < 0.000000001 to be yes
    expect math.abs(J.jaro("abcdef", "abcfde") - 0.9444444444444445) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("abcdef", "abcfde") - 0.9611111111111111) < 0.000000001 to be yes
end

test "empty and one-sided inputs follow the documented extremes"
    import data_jaro_winkler to J

    expect J.jaro("", "") to be 1
    expect J.jaro_winkler("", "") to be 1
    expect J.jaro("a", "") to be 0
    expect J.jaro("", "a") to be 0
    expect J.jaro_winkler("a", "") to be 0
    expect J.jaro_winkler("", "a") to be 0
    expect J.jaro_is_match("", "", 1) to be yes
    expect J.jaro_is_match("", "a", 0.000001) to be no
    expect J.jaro_is_match("", "a", 0) to be yes
    expect J.jaro_is_match("a", "", 0) to be yes
end

test "identical texts score one including Unicode and empty text"
    import data_jaro_winkler to J

    expect J.jaro("same", "same") to be 1
    expect J.jaro_winkler("same", "same") to be 1
    expect J.jaro("日本語", "日本語") to be 1
    expect J.jaro_winkler("日本語", "日本語") to be 1
    expect J.jaro("😀", "😀") to be 1
    expect J.jaro_winkler("👨‍👩‍👧‍👦", "👨‍👩‍👧‍👦") to be 1
end

test "texts with no shared characters score zero"
    import data_jaro_winkler to J

    expect J.jaro("a", "b") to be 0
    expect J.jaro("CA", "ABC") to be 0
    expect J.jaro("😀", "😁") to be 0
    expect J.jaro_winkler("abc", "xyz") to be 0
    expect J.jaro_winkler("😀😁", "😁😀") to be 0
end

test "scores are exactly symmetric"
    import data_jaro_winkler to J

    set sym_pairs to [["MARTHA", "MARHTA"], ["DWAYNE", "DUANE"], ["CRATE", "TRACE"], ["abcdef", "abcfde"], ["café", "cafe"], ["日本", "日本語"], ["👨‍👩‍👧‍👦", "👨‍👩‍👧"], ["", "abc"], ["a", "b"]]
    for each sym_pair in sym_pairs
        set sym_a to sym_pair[0]
        set sym_b to sym_pair[1]
        expect J.jaro(sym_a, sym_b) to be J.jaro(sym_b, sym_a)
        expect J.jaro_winkler(sym_a, sym_b) to be J.jaro_winkler(sym_b, sym_a)
        expect J.jaro_winkler_with_scaling(sym_a, sym_b, 0.25) to be J.jaro_winkler_with_scaling(sym_b, sym_a, 0.25)
    end
end

test "every score stays in the closed unit interval"
    import data_jaro_winkler to J

    set range_pairs to [["MARTHA", "MARHTA"], ["", ""], ["", "abc"], ["abc", ""], ["a", "abcdefgh"], ["😀😁", "😁😀"], ["日本語", "日本人"], ["prefixlong", "prefixXXXX"], ["Friedrich Nietzsche", "Fran-Paul Sartre"]]
    for each range_pair in range_pairs
        set range_a to range_pair[0]
        set range_b to range_pair[1]
        set range_j to J.jaro(range_a, range_b)
        set range_jw to J.jaro_winkler(range_a, range_b)
        set range_hi to J.jaro_winkler_with_scaling(range_a, range_b, 0.25)
        expect range_j >= 0 to be yes
        expect range_j <= 1 to be yes
        expect range_jw >= range_j to be yes
        expect range_jw <= 1 to be yes
        expect range_hi >= range_j to be yes
        expect range_hi <= 1 to be yes
    end
end

test "the Winkler boost uses at most a four-code-point prefix"
    import data_jaro_winkler to J

    set prefix_default to J.jaro_winkler("abcdefgh", "abcdefgX")
    expect math.abs(prefix_default - 0.95) < 0.000000001 to be yes
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 4) to be prefix_default
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 8) to be prefix_default
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 100) to be prefix_default
    expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", nothing) to be prefix_default
    expect J.jaro_winkler_with_prefix("MARTHA", "MARHTA", 0) to be J.jaro("MARTHA", "MARHTA")
end

test "prefix length rejects negative fractional and non-numeric values"
    import data_jaro_winkler to J

    set prefix_negative_caught to no
    set prefix_fraction_caught to no
    set prefix_text_caught to no
    try
        J.jaro_winkler_with_prefix("MARTHA", "MARHTA", -1)
    catch problem
        set prefix_negative_caught to yes
    end
    try
        J.jaro_winkler_with_prefix("MARTHA", "MARHTA", 1.5)
    catch problem
        set prefix_fraction_caught to yes
    end
    try
        J.jaro_winkler_with_prefix("MARTHA", "MARHTA", "2")
    catch problem
        set prefix_text_caught to yes
    end
    expect prefix_negative_caught to be yes
    expect prefix_fraction_caught to be yes
    expect prefix_text_caught to be yes
end

test "scaling controls the Winkler boost"
    import data_jaro_winkler to J

    set scaling_base to J.jaro("MARTHA", "MARHTA")
    expect J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0) to be scaling_base
    expect J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.1) to be J.jaro_winkler("MARTHA", "MARHTA")
    expect J.jaro_winkler_with_scaling("MARTHA", "MARHTA", nothing) to be J.jaro_winkler("MARTHA", "MARHTA")
    expect math.abs(J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.25) - 0.9861111111111112) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler_with_scaling("abcdefgh", "abcdefgX", 0.25) - 1) < 0.000000001 to be yes
end

test "scaling outside zero to one quarter raises explicit errors"
    import data_jaro_winkler to J

    set scaling_low_caught to no
    set scaling_high_caught to no
    set scaling_over_caught to no
    set scaling_text_caught to no
    try
        J.jaro_winkler_with_scaling("MARTHA", "MARHTA", -0.000001)
    catch problem
        set scaling_low_caught to yes
    end
    try
        J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.2500001)
    catch problem
        set scaling_high_caught to yes
    end
    try
        J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 1)
    catch problem
        set scaling_over_caught to yes
    end
    try
        J.jaro_winkler_with_scaling("MARTHA", "MARHTA", "0.1")
    catch problem
        set scaling_text_caught to yes
    end
    expect scaling_low_caught to be yes
    expect scaling_high_caught to be yes
    expect scaling_over_caught to be yes
    expect scaling_text_caught to be yes
end

test "jaro_is_match uses an inclusive threshold on jaro_winkler"
    import data_jaro_winkler to J

    set match_score to J.jaro_winkler("MARTHA", "MARHTA")
    expect J.jaro_is_match("MARTHA", "MARHTA", match_score) to be yes
    expect J.jaro_is_match("MARTHA", "MARHTA", match_score - 0.000001) to be yes
    expect J.jaro_is_match("MARTHA", "MARHTA", match_score + 0.000001) to be no
    expect J.jaro_is_match("MARTHA", "MARHTA", 1) to be no
    expect J.jaro_is_match("same", "same", 1) to be yes
    expect J.jaro_is_match("a", "b", 0.000001) to be no
    expect J.jaro_is_match("MARTHA", "MARHTA", nothing) to be yes

    set custom_base to J.jaro("abcdefgh", "abcdefgX")
    set custom_prefix3 to J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 3)
    set custom_scale05 to J.jaro_winkler_with_scaling("abcdefgh", "abcdefgX", 0.05)
    expect J.jaro_is_match_with_prefix("abcdefgh", "abcdefgX", 3, custom_prefix3) to be yes
    expect J.jaro_is_match_with_prefix("abcdefgh", "abcdefgX", 3, custom_prefix3 + 0.000001) to be no
    expect J.jaro_is_match_with_prefix("abcdefgh", "abcdefgX", 0, custom_base) to be yes
    expect J.jaro_is_match_with_prefix("abcdefgh", "abcdefgX", 0, custom_base + 0.000001) to be no
    expect J.jaro_is_match_with_prefix("abcdefgh", "abcdefgX", 3, nothing) to be J.jaro_is_match("abcdefgh", "abcdefgX", 0.7)
    expect J.jaro_is_match_with_scaling("abcdefgh", "abcdefgX", 0.05, custom_scale05) to be yes
    expect J.jaro_is_match_with_scaling("abcdefgh", "abcdefgX", 0.05, custom_scale05 + 0.000001) to be no
    expect J.jaro_is_match_with_scaling("abcdefgh", "abcdefgX", 0, custom_base) to be yes
    expect J.jaro_is_match_with_scaling("abcdefgh", "abcdefgX", 0.05, nothing) to be J.jaro_is_match("abcdefgh", "abcdefgX", 0.7)
end

test "jaro_is_match rejects thresholds outside the unit interval"
    import data_jaro_winkler to J

    set match_low_caught to no
    set match_high_caught to no
    set match_text_caught to no
    set match_zero_caught to no
    try
        J.jaro_is_match("MARTHA", "MARHTA", -0.1)
    catch problem
        set match_low_caught to yes
    end
    expect J.jaro_is_match("MARTHA", "MARHTA", 0) to be yes
    try
        J.jaro_is_match("MARTHA", "MARHTA", 1.1)
    catch problem
        set match_high_caught to yes
    end
    try
        J.jaro_is_match("MARTHA", "MARHTA", "0.7")
    catch problem
        set match_text_caught to yes
    end
    expect match_low_caught to be yes
    expect match_high_caught to be yes
    expect match_text_caught to be yes
end

test "public functions reject non-text arguments"
    import data_jaro_winkler to J

    set bad_jaro_first to no
    set bad_jaro_second to no
    set bad_jw_first to no
    set bad_jw_second to no
    set bad_prefix_text to no
    set bad_scaling_text to no
    set bad_match_text to no
    try
        J.jaro(1, "a")
    catch problem
        set bad_jaro_first to yes
    end
    try
        J.jaro("a", nothing)
    catch problem
        set bad_jaro_second to yes
    end
    try
        J.jaro_winkler([], "a")
    catch problem
        set bad_jw_first to yes
    end
    try
        J.jaro_winkler("a", {x: 1})
    catch problem
        set bad_jw_second to yes
    end
    try
        J.jaro_winkler_with_prefix(1, "b", 2)
    catch problem
        set bad_prefix_text to yes
    end
    try
        J.jaro_winkler_with_scaling(1, "b", 0.1)
    catch problem
        set bad_scaling_text to yes
    end
    try
        J.jaro_is_match("a", [], 0.5)
    catch problem
        set bad_match_text to yes
    end
    expect bad_jaro_first to be yes
    expect bad_jaro_second to be yes
    expect bad_jw_first to be yes
    expect bad_jw_second to be yes
    expect bad_prefix_text to be yes
    expect bad_scaling_text to be yes
    expect bad_match_text to be yes
end

test "scores are computed over Unicode code points"
    import data_jaro_winkler to J

    expect math.abs(J.jaro("日本", "日本語") - 0.8888888888888888) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("日本", "日本語") - 0.9111111111111111) < 0.000000001 to be yes
    expect math.abs(J.jaro("café", "cafe") - 0.8333333333333334) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("café", "cafe") - 0.8833333333333334) < 0.000000001 to be yes
    expect length("e\u0301") to be 2
    expect J.jaro("e\u0301", "é") to be 0
    expect J.jaro_winkler("e\u0301", "é") to be 0
    expect J.jaro("e\u0301", "e") to be J.jaro("e", "e\u0301")
end

test "control characters and combining text do not panic"
    import data_jaro_winkler to J

    expect J.jaro("a\nb", "a\tb") to be J.jaro("a\tb", "a\nb")
    expect math.abs(J.jaro("\u0000a", "\u0000b") - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("\u0000a", "\u0000b") - 0.6666666666666666) < 0.000000001 to be yes
    expect J.jaro("e\u0301", "e\u0301") to be 1
    expect J.jaro("👨‍👩‍👧‍👦", "👨‍👩‍👧") to be J.jaro("👨‍👩‍👧", "👨‍👩‍👧‍👦")
end

test "a failed call leaves the module usable"
    import data_jaro_winkler to J

    set recover_caught to no
    try
        J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.5)
    catch problem
        set recover_caught to yes
    end
    expect recover_caught to be yes
    expect math.abs(J.jaro("MARTHA", "MARHTA") - 0.9444444444444445) < 0.000000001 to be yes
    expect math.abs(J.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
    expect J.jaro_is_match("same", "same", 1) to be yes
end

test "pseudo-random pairs match an independent reference and stay symmetric"
    import data_jaro_winkler to J

    to rnd_ref_jaro(rnd_ra, rnd_rb)
        if rnd_ra == rnd_rb then
            give back 1.0
        end
        set rrj_la to length(rnd_ra)
        set rrj_lb to length(rnd_rb)
        if rrj_la == 0 or rrj_lb == 0 then
            give back 0.0
        end
        set rrj_span to rrj_lb
        if rrj_la > rrj_span then
            set rrj_span to rrj_la
        end
        set rrj_window to math.floor(rrj_span / 2) - 1
        if rrj_window < 0 then
            set rrj_window to 0
        end
        set rrj_used to collections.defaultdict(0)
        set rrj_ma to []
        set rrj_i to 0
        while rrj_i < rrj_la
            set rrj_start to rrj_i - rrj_window
            if rrj_start < 0 then
                set rrj_start to 0
            end
            set rrj_stop to rrj_i + rrj_window + 1
            if rrj_stop > rrj_lb then
                set rrj_stop to rrj_lb
            end
            set rrj_j to rrj_start
            set rrj_found to no
            while rrj_j < rrj_stop and rrj_found == no
                if collections.get(rrj_used, rrj_j).value == 0 and text.slice(rnd_ra, rrj_i, 1) == text.slice(rnd_rb, rrj_j, 1) then
                    set rrj_used to collections.put(rrj_used, rrj_j, 1)
                    append("rrj_ma", rrj_i)
                    set rrj_found to yes
                end
                set rrj_j to rrj_j + 1
            end
            set rrj_i to rrj_i + 1
        end
        set rrj_matches to length(rrj_ma)
        if rrj_matches == 0 then
            give back 0.0
        end
        set rrj_mb to []
        set rrj_j to 0
        while rrj_j < rrj_lb
            if collections.get(rrj_used, rrj_j).value == 1 then
                append("rrj_mb", rrj_j)
            end
            set rrj_j to rrj_j + 1
        end
        set rrj_trans to 0
        set rrj_k to 0
        while rrj_k < rrj_matches
            if text.slice(rnd_ra, rrj_ma[rrj_k], 1) != text.slice(rnd_rb, rrj_mb[rrj_k], 1) then
                set rrj_trans to rrj_trans + 1
            end
            set rrj_k to rrj_k + 1
        end
        set rrj_trans to math.floor(rrj_trans / 2)
        give back ((rrj_matches / rrj_la) + (rrj_matches / rrj_lb) + ((rrj_matches - rrj_trans) / rrj_matches)) / 3
    end

    to rnd_ref_winkler(rnd_ra, rnd_rb)
        set rrw_base to rnd_ref_jaro(rnd_ra, rnd_rb)
        if rrw_base <= 0.7 then
            give back rrw_base
        end
        set rrw_prefix to 0
        while rrw_prefix < 4 and rrw_prefix < length(rnd_ra) and rrw_prefix < length(rnd_rb)
            if text.slice(rnd_ra, rrw_prefix, 1) != text.slice(rnd_rb, rrw_prefix, 1) then
                give back rrw_base + rrw_prefix * 0.1 * (1 - rrw_base)
            end
            set rrw_prefix to rrw_prefix + 1
        end
        give back rrw_base + rrw_prefix * 0.1 * (1 - rrw_base)
    end

    set rnd_seed to 987654321
    set rnd_iteration to 0
    while rnd_iteration < 30
        set rnd_seed to rnd_seed * 16807 % 2147483647
        set rnd_length_a to rnd_seed % 8
        set rnd_seed to rnd_seed * 16807 % 2147483647
        set rnd_length_b to rnd_seed % 8
        set rnd_a to ""
        set rnd_index_a to 0
        while rnd_index_a < rnd_length_a
            set rnd_seed to rnd_seed * 16807 % 2147483647
            set rnd_code_a to rnd_seed % 3
            if rnd_code_a is 0 then
                set rnd_a to rnd_a + "a"
            else if rnd_code_a is 1 then
                set rnd_a to rnd_a + "b"
            else
                set rnd_a to rnd_a + "c"
            end
            set rnd_index_a to rnd_index_a + 1
        end
        set rnd_b to ""
        set rnd_index_b to 0
        while rnd_index_b < rnd_length_b
            set rnd_seed to rnd_seed * 16807 % 2147483647
            set rnd_code_b to rnd_seed % 3
            if rnd_code_b is 0 then
                set rnd_b to rnd_b + "a"
            else if rnd_code_b is 1 then
                set rnd_b to rnd_b + "b"
            else
                set rnd_b to rnd_b + "c"
            end
            set rnd_index_b to rnd_index_b + 1
        end
        set rnd_j to J.jaro(rnd_a, rnd_b)
        set rnd_jw to J.jaro_winkler(rnd_a, rnd_b)
        set rnd_expected_j to rnd_ref_jaro(rnd_a, rnd_b)
        set rnd_expected_jw to rnd_ref_winkler(rnd_a, rnd_b)
        expect math.abs(rnd_j - rnd_expected_j) < 0.000000001 to be yes
        expect math.abs(rnd_jw - rnd_expected_jw) < 0.000000001 to be yes
        expect rnd_j >= 0 to be yes
        expect rnd_j <= 1 to be yes
        expect rnd_jw >= rnd_j to be yes
        expect rnd_jw <= 1 to be yes
        expect J.jaro(rnd_a, rnd_b) to be J.jaro(rnd_b, rnd_a)
        expect J.jaro_winkler(rnd_a, rnd_b) to be J.jaro_winkler(rnd_b, rnd_a)
        set rnd_thresholds to [0.000001, 0.25, 0.5, 0.875, 1]
        for each rnd_threshold in rnd_thresholds
            if math.abs(rnd_expected_jw - rnd_threshold) > 0.000001 then
                set rnd_expected to no
                if rnd_expected_jw >= rnd_threshold then
                    set rnd_expected to yes
                end
                expect J.jaro_is_match(rnd_a, rnd_b, rnd_threshold) to be rnd_expected
            end
        end
        set rnd_iteration to rnd_iteration + 1
    end
end

test "over-limit non-identical inputs raise catchable errors"
    import data_jaro_winkler to J

    to djw_rep(unit, count)
        set djw_r to unit
        while length(djw_r) < count
            set djw_r to djw_r + djw_r
        end
        give back text.slice(djw_r, 0, count)
    end

    set djw_long to djw_rep("a", 4097)
    set djw_edge to djw_rep("a", 4096)
    set djw_long_b to text.slice(djw_edge, 0, 4095) + "b"
    expect length(djw_long) to be 4097
    expect length(djw_edge) to be 4096

    set djw_length_caught to no
    try
        J.jaro(djw_long, djw_long_b)
    catch problem
        set djw_length_caught to yes
    end
    expect djw_length_caught to be yes

    // The former product cap is gone: two 1001-code-point inputs under the
    // authoritative 4096-code-point cap must score normally.
    set djw_cell_a to djw_rep("a", 1001)
    set djw_cell_b to text.slice(djw_cell_a, 0, 1000) + "b"
    expect length(djw_cell_a) * length(djw_cell_b) to be 1002001
    expect math.abs(J.jaro_winkler(djw_cell_a, djw_cell_b) - 0.9996003996003996) < 0.000000001 to be yes
end

test "over-limit identical and empty-side inputs are rejected"
    import data_jaro_winkler to J

    to djw_ident_rep(unit, count)
        set djw_ir to unit
        while length(djw_ir) < count
            set djw_ir to djw_ir + djw_ir
        end
        give back text.slice(djw_ir, 0, count)
    end

    set djw_ident to djw_ident_rep("a", 5000)
    expect length(djw_ident) to be 5000
    set djw_ident_jaro_caught to no
    set djw_ident_winkler_caught to no
    set djw_ident_match_caught to no
    set djw_empty_jaro_caught to no
    set djw_empty_match_caught to no
    try
        J.jaro(djw_ident, djw_ident)
    catch problem
        set djw_ident_jaro_caught to yes
    end
    try
        J.jaro_winkler(djw_ident, djw_ident)
    catch problem
        set djw_ident_winkler_caught to yes
    end
    try
        J.jaro_is_match(djw_ident, djw_ident, 1)
    catch problem
        set djw_ident_match_caught to yes
    end
    try
        J.jaro(djw_ident, "")
    catch problem
        set djw_empty_jaro_caught to yes
    end
    try
        J.jaro_is_match("", djw_ident, 0.5)
    catch problem
        set djw_empty_match_caught to yes
    end
    expect djw_ident_jaro_caught to be yes
    expect djw_ident_winkler_caught to be yes
    expect djw_ident_match_caught to be yes
    expect djw_empty_jaro_caught to be yes
    expect djw_empty_match_caught to be yes
end
