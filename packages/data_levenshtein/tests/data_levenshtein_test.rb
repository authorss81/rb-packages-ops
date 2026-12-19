test "levenshtein computes the classic reference distances"
    import data_levenshtein to D
    expect D.levenshtein("kitten", "sitting") to be 3
    expect D.levenshtein("flaw", "lawn") to be 2
    expect D.levenshtein("gumbo", "gambol") to be 2
    expect D.levenshtein("abc", "abc") to be 0
end

test "levenshtein returns zero for identical text including empty"
    import data_levenshtein to D
    expect D.levenshtein("", "") to be 0
    expect D.levenshtein("same", "same") to be 0
    expect D.levenshtein("日本語", "日本語") to be 0
end

test "levenshtein handles empty and one-sided text"
    import data_levenshtein to D
    expect D.levenshtein("", "abc") to be 3
    expect D.levenshtein("abc", "") to be 3
    expect D.levenshtein("", "日本語") to be 3
    expect D.levenshtein("日本語", "") to be 3
end

test "levenshtein counts insertions deletions and substitutions"
    import data_levenshtein to D
    expect D.levenshtein("abc", "ab") to be 1
    expect D.levenshtein("ab", "abc") to be 1
    expect D.levenshtein("abc", "axc") to be 1
    expect D.levenshtein("abc", "xyz") to be 3
end

test "levenshtein is symmetric and does not transpose for free"
    import data_levenshtein to D
    expect D.levenshtein("ca", "ac") to be 2
    expect D.levenshtein("ca", "ac") to be D.levenshtein("ac", "ca")
    expect D.levenshtein("abcdef", "badcfe") to be 4
end

test "levenshtein counts Unicode code points rather than bytes"
    import data_levenshtein to D
    expect D.levenshtein("日本", "日本語") to be 1
    expect D.levenshtein("café", "cafe") to be 1
    expect length("e\u0301") to be 2
    expect D.levenshtein("e\u0301", "é") to be 2
    expect D.levenshtein("e\u0301", "e") to be 1
end

test "levenshtein handles astral and joined emoji code points"
    import data_levenshtein to D
    expect length("😀") to be 1
    expect D.levenshtein("😀", "😁") to be 1
    expect D.levenshtein("👨‍👩‍👧‍👦", "👨‍👩‍👧") to be 2
end

test "levenshtein handles whitespace control NUL and combining text"
    import data_levenshtein to D
    expect D.levenshtein("a b", "ab") to be 1
    expect D.levenshtein("a\nb", "a\tb") to be 1
    expect D.levenshtein("a\r\nb", "a\nb") to be 1
    expect D.levenshtein("\u0000", "a") to be 1
    expect D.levenshtein("\u0000a", "\u0000b") to be 1
end

test "levenshtein stays within the longer-length bound and is symmetric"
    import data_levenshtein to D
    set lev_bound_pairs to [["kitten", "sitting"], ["", "abc"], ["abc", ""], ["CA", "ABC"], ["😀😁", "😁😀"]]
    for each lev_bound_pair in lev_bound_pairs
        set lev_bound_a to lev_bound_pair[0]
        set lev_bound_b to lev_bound_pair[1]
        set lev_bound_limit to length(lev_bound_a)
        if length(lev_bound_b) > lev_bound_limit then
            set lev_bound_limit to length(lev_bound_b)
        end
        set lev_bound_value to D.levenshtein(lev_bound_a, lev_bound_b)
        expect lev_bound_value >= 0 to be yes
        expect lev_bound_value <= lev_bound_limit to be yes
        expect lev_bound_value to be D.levenshtein(lev_bound_b, lev_bound_a)
    end
end

test "damerau_levenshtein counts adjacent transpositions as one edit"
    import data_levenshtein to D
    expect D.damerau_levenshtein("ca", "ac") to be 1
    expect D.damerau_levenshtein("ab", "ba") to be 1
    expect D.damerau_levenshtein("abcd", "acbd") to be 1
    expect D.damerau_levenshtein("日本", "本日") to be 1
    expect D.damerau_levenshtein("😀😁", "😁😀") to be 1
end

test "damerau_levenshtein is unrestricted rather than OSA"
    import data_levenshtein to D
    expect D.levenshtein("CA", "ABC") to be 3
    expect D.damerau_levenshtein("CA", "ABC") to be 2
end

test "damerau_levenshtein matches levenshtein without transpositions"
    import data_levenshtein to D
    expect D.damerau_levenshtein("kitten", "sitting") to be 3
    expect D.damerau_levenshtein("flaw", "lawn") to be 2
    expect D.damerau_levenshtein("", "abc") to be 3
    expect D.damerau_levenshtein("abc", "") to be 3
    expect D.damerau_levenshtein("", "") to be 0
    expect D.damerau_levenshtein("same", "same") to be 0
end

test "damerau_levenshtein handles repeated characters and larger transpositions"
    import data_levenshtein to D
    expect D.damerau_levenshtein("aab", "aba") to be 1
    expect D.damerau_levenshtein("ab", "aab") to be 1
    expect D.damerau_levenshtein("aabb", "abab") to be 1
    expect D.damerau_levenshtein("abcd", "badc") to be 2
    expect D.damerau_levenshtein("abcdef", "badcfe") to be 3
    expect D.damerau_levenshtein("banana", "ananas") to be 2
    expect D.damerau_levenshtein("abcabc", "acbacb") to be 2
end

test "damerau_levenshtein never exceeds levenshtein and is symmetric"
    import data_levenshtein to D
    set dam_pairs to [["abcdef", "badcfe"], ["CA", "ABC"], ["abcabc", "acbacb"], ["", "abc"], ["😀😁", "😁😀"]]
    for each dam_pair in dam_pairs
        set dam_value to D.damerau_levenshtein(dam_pair[0], dam_pair[1])
        set dam_lev to D.levenshtein(dam_pair[0], dam_pair[1])
        expect dam_value >= 0 to be yes
        expect dam_value <= dam_lev to be yes
        expect dam_value to be D.damerau_levenshtein(dam_pair[1], dam_pair[0])
    end
end

test "damerau_levenshtein handles control NUL combining and joined emoji"
    import data_levenshtein to D
    expect D.damerau_levenshtein("a\nb", "a\tb") to be 1
    expect D.damerau_levenshtein("\u0000a", "\u0000b") to be 1
    expect D.damerau_levenshtein("e\u0301", "é") to be 2
    expect D.damerau_levenshtein("👨‍👩‍👧‍👦", "👨‍👩‍👧") to be 2
end

test "hamming counts differing positions"
    import data_levenshtein to D
    expect D.hamming("karolin", "kathrin") to be 3
    expect D.hamming("1011101", "1001001") to be 2
    expect D.hamming("abc", "abc") to be 0
    expect D.hamming("", "") to be 0
end

test "hamming supports Unicode text of equal code-point length"
    import data_levenshtein to D
    expect D.hamming("日本語", "日本人") to be 1
    expect D.hamming("café", "cafe") to be 1
    expect D.hamming("😀😁", "😁😀") to be 2
    expect D.hamming("e\u0301", "e\u0301") to be 0
end

test "hamming rejects unequal lengths in both directions"
    import data_levenshtein to D
    set ham_short_caught to no
    set ham_long_caught to no
    set ham_empty_caught to no
    try
        D.hamming("abc", "ab")
    catch problem
        set ham_short_caught to yes
    end
    try
        D.hamming("ab", "abc")
    catch problem
        set ham_long_caught to yes
    end
    try
        D.hamming("", "a")
    catch problem
        set ham_empty_caught to yes
    end
    expect ham_short_caught to be yes
    expect ham_long_caught to be yes
    expect ham_empty_caught to be yes
end

test "levenshtein_normalized matches the documented ratio"
    import data_levenshtein to D
    expect D.levenshtein_normalized("same", "same") to be 0
    expect D.levenshtein_normalized("", "") to be 0
    expect D.levenshtein_normalized("", "abc") to be 1
    expect D.levenshtein_normalized("abc", "") to be 1
    expect math.abs(D.levenshtein_normalized("kitten", "sitting") - (3 / 7)) < 0.000000001 to be yes
end

test "levenshtein_normalized stays inside the unit interval"
    import data_levenshtein to D
    set nrm_pairs to [["kitten", "sitting"], ["", "abc"], ["abc", ""], ["", ""], ["same", "same"], ["😀😁", "😁😀"], ["a", "abcdefgh"]]
    for each nrm_pair in nrm_pairs
        set nrm_value to D.levenshtein_normalized(nrm_pair[0], nrm_pair[1])
        expect nrm_value >= 0 to be yes
        expect nrm_value <= 1 to be yes
    end
end

test "levenshtein_within matches the full distance around the threshold"
    import data_levenshtein to D
    expect D.levenshtein_within("kitten", "sitting", 2) to be no
    expect D.levenshtein_within("kitten", "sitting", 3) to be yes
    expect D.levenshtein_within("kitten", "sitting", 4) to be yes
    expect D.levenshtein_within("same", "same", 0) to be yes
    expect D.levenshtein_within("same", "same", -1) to be no
    expect D.levenshtein_within("", "", 0) to be yes
    expect D.levenshtein_within("", "abc", 2) to be no
    expect D.levenshtein_within("", "abc", 3) to be yes
    expect D.levenshtein_within("abc", "", 2) to be no
    expect D.levenshtein_within("abc", "", 3) to be yes
end

test "levenshtein_within agrees with the full distance on deterministic pseudo-random text"
    import data_levenshtein to D
    set rnd_seed to 123456789
    set rnd_iteration to 0
    set rnd_limits to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
    while rnd_iteration < 40
        set rnd_seed to rnd_seed * 16807 % 2147483647
        set rnd_length_a to rnd_seed % 9
        set rnd_seed to rnd_seed * 16807 % 2147483647
        set rnd_length_b to rnd_seed % 9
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
        set rnd_distance to D.levenshtein(rnd_a, rnd_b)
        for each rnd_limit in rnd_limits
            set rnd_expected to no
            if rnd_distance <= rnd_limit then
                set rnd_expected to yes
            end
            expect D.levenshtein_within(rnd_a, rnd_b, rnd_limit) to be rnd_expected
        end
        set rnd_iteration to rnd_iteration + 1
    end
end

test "levenshtein_within enforces the size guard for all inputs"
    import data_levenshtein to D
    set wth_long_a to ""
    set wth_long_i to 0
    while wth_long_i < 5000
        set wth_long_a to wth_long_a + "a"
        set wth_long_i to wth_long_i + 1
    end
    set wth_long_b to ""
    set wth_long_i to 0
    while wth_long_i < 5000
        set wth_long_b to wth_long_b + "b"
        set wth_long_i to wth_long_i + 1
    end
    set wth_short to text.slice(wth_long_a, 0, 4999)
    expect length(wth_long_a) to be 5000
    set wth_ident_caught to no
    try
        D.levenshtein_within(wth_long_a, wth_long_a, 0)
    catch problem
        set wth_ident_caught to yes
    end
    expect wth_ident_caught to be yes

    set wth_short_caught to no
    try
        D.levenshtein_within(wth_long_a, wth_short, 0)
    catch problem
        set wth_short_caught to yes
    end
    expect wth_short_caught to be yes

    set wth_wide_caught to no
    try
        D.levenshtein_within(wth_long_a, wth_long_b, 5000)
    catch problem
        set wth_wide_caught to yes
    end
    expect wth_wide_caught to be yes
end

test "public functions reject non-text arguments"
    import data_levenshtein to D
    set bad_lev to no
    set bad_dam to no
    set bad_ham to no
    set bad_nrm to no
    set bad_wth to no
    try
        D.levenshtein(1, "a")
    catch problem
        set bad_lev to yes
    end
    try
        D.damerau_levenshtein("a", nothing)
    catch problem
        set bad_dam to yes
    end
    try
        D.hamming([], "a")
    catch problem
        set bad_ham to yes
    end
    try
        D.levenshtein_normalized("a", {x: 1})
    catch problem
        set bad_nrm to yes
    end
    try
        D.levenshtein_within("a", "b", "3")
    catch problem
        set bad_wth to yes
    end
    expect bad_lev to be yes
    expect bad_dam to be yes
    expect bad_ham to be yes
    expect bad_nrm to be yes
    expect bad_wth to be yes
end

test "levenshtein_within rejects a non-numeric limit even for identical text"
    import data_levenshtein to D
    set wth_bad_limit_caught to no
    try
        D.levenshtein_within("same", "same", nothing)
    catch problem
        set wth_bad_limit_caught to yes
    end
    expect wth_bad_limit_caught to be yes
end

test "a failed call leaves the module usable"
    import data_levenshtein to D
    set recover_caught to no
    try
        D.hamming("abc", "ab")
    catch problem
        set recover_caught to yes
    end
    expect recover_caught to be yes
    expect D.levenshtein("kitten", "sitting") to be 3
    expect D.damerau_levenshtein("ca", "ac") to be 1
    expect D.hamming("abc", "abd") to be 1
    expect D.levenshtein_normalized("", "abc") to be 1
    expect D.levenshtein_within("kitten", "sitting", 3) to be yes
end

test "repeat character worst cases remain correct within the limits"
    import data_levenshtein to D
    set worst_a to ""
    set worst_i to 0
    while worst_i < 400
        set worst_a to worst_a + "a"
        set worst_i to worst_i + 1
    end
    set worst_b to text.slice(worst_a, 0, 399) + "b"
    expect length(worst_a) to be 400
    expect D.levenshtein(worst_a, worst_b) to be 1
    expect D.damerau_levenshtein(worst_a, worst_b) to be 1
    expect D.levenshtein(worst_a, worst_a) to be 0
    expect D.damerau_levenshtein(worst_a, worst_a) to be 0
    expect D.levenshtein_within(worst_a, worst_b, 1) to be yes
    expect D.levenshtein_within(worst_a, worst_b, 0) to be no
end

test "damerau_levenshtein handles long repeated input with rolling rows"
    import data_levenshtein to D
    set dam_long_a to ""
    set dam_long_i to 0
    while dam_long_i < 998
        set dam_long_a to dam_long_a + "a"
        set dam_long_i to dam_long_i + 1
    end
    set dam_long_b to text.slice(dam_long_a, 0, 997) + "b"
    expect length(dam_long_a) to be 998
    expect D.damerau_levenshtein(dam_long_a, dam_long_b) to be 1
    expect D.damerau_levenshtein(dam_long_a, dam_long_a) to be 0
end
