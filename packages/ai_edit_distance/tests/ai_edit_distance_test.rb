test "levenshtein returns the classic kitten and sitting distance"
    import ai_edit_distance to D
    expect D.levenshtein("kitten", "sitting") to be 3
    expect D.levenshtein("flaw", "lawn") to be 2
    expect D.levenshtein("gumbo", "gambol") to be 2
end

test "levenshtein is zero for identical text"
    import ai_edit_distance to D
    expect D.levenshtein("", "") to be 0
    expect D.levenshtein("same", "same") to be 0
    expect D.levenshtein("日本語", "日本語") to be 0
end

test "levenshtein handles empty and one-sided text"
    import ai_edit_distance to D
    expect D.levenshtein("", "abc") to be 3
    expect D.levenshtein("abc", "") to be 3
    expect D.levenshtein("", "日本語") to be 3
end

test "levenshtein counts insertions, deletions and substitutions"
    import ai_edit_distance to D
    expect D.levenshtein("abc", "ab") to be 1
    expect D.levenshtein("ab", "abc") to be 1
    expect D.levenshtein("abc", "axc") to be 1
    expect D.levenshtein("abc", "xyz") to be 3
end

test "levenshtein is symmetric and does not transpose for free"
    import ai_edit_distance to D
    expect D.levenshtein("ca", "ac") to be 2
    expect D.levenshtein("ca", "ac") to be D.levenshtein("ac", "ca")
    expect D.levenshtein("abcdef", "badcfe") to be 4
end

test "levenshtein supports Unicode code points"
    import ai_edit_distance to D
    expect D.levenshtein("日本", "日本語") to be 1
    expect D.levenshtein("café", "cafe") to be 1
end

test "damerau_levenshtein counts adjacent transpositions as one edit"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("ca", "ac") to be 1
    expect D.damerau_levenshtein("ab", "ba") to be 1
    expect D.damerau_levenshtein("abcd", "acbd") to be 1
end

test "damerau_levenshtein is unrestricted rather than OSA"
    import ai_edit_distance to D
    expect D.levenshtein("CA", "ABC") to be 3
    expect D.damerau_levenshtein("CA", "ABC") to be 2
end

test "damerau_levenshtein matches levenshtein without transpositions"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("kitten", "sitting") to be 3
    expect D.damerau_levenshtein("flaw", "lawn") to be 2
    expect D.damerau_levenshtein("", "abc") to be 3
    expect D.damerau_levenshtein("abc", "") to be 3
    expect D.damerau_levenshtein("same", "same") to be 0
end

test "damerau_levenshtein is symmetric"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("abcdef", "abcfde") to be D.damerau_levenshtein("abcfde", "abcdef")
    expect D.damerau_levenshtein("ca", "abc") to be D.damerau_levenshtein("abc", "ca")
end

test "damerau_levenshtein handles Unicode transpositions"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("日本", "本日") to be 1
end

test "damerau_levenshtein handles long input within the step budget"
    import ai_edit_distance to D
    set aed_long_a to ""
    set aed_long_i to 0
    while aed_long_i < 30
        set aed_long_a to aed_long_a + "abcdefghij"
        set aed_long_i to aed_long_i + 1
    end
    set aed_long_b to ""
    set aed_long_i to 0
    while aed_long_i < 30
        set aed_long_b to aed_long_b + "badcfehgji"
        set aed_long_i to aed_long_i + 1
    end
    expect length(aed_long_a) to be 300
    expect D.damerau_levenshtein(aed_long_a, aed_long_b) to be 150
end

test "jaro_winkler scores identical text as one"
    import ai_edit_distance to D
    expect D.jaro_winkler("DIXON", "DIXON") to be 1
    expect D.jaro_winkler("", "") to be 1
    expect D.jaro_winkler("日本語", "日本語") to be 1
end

test "jaro_winkler scores classic reference pairs"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("DWAYNE", "DUANE") - 0.84) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("CRATE", "TRACE") - 0.7333333333333334) < 0.000000001 to be yes
end

test "jaro_winkler is zero for unrelated or one-sided text"
    import ai_edit_distance to D
    expect D.jaro_winkler("", "abc") to be 0
    expect D.jaro_winkler("abc", "") to be 0
    expect D.jaro_winkler("a", "b") to be 0
    expect D.jaro_winkler("CA", "ABC") to be 0
end

test "jaro_winkler is symmetric"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("MARTHA", "MARHTA") - D.jaro_winkler("MARHTA", "MARTHA")) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("DWAYNE", "DUANE") - D.jaro_winkler("DUANE", "DWAYNE")) < 0.000000001 to be yes
end

test "jaro_winkler caps the shared prefix at four characters"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("abcdefgh", "abcdefgX") - 0.95) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("prefixlong", "prefixXXXX") - 0.84) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("prefixlong", "prefixlong") - 1) < 0.000000001 to be yes
end

test "jaro_winkler skips the prefix boost at or below 0.7"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("ab", "ac") - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("Friedrich Nietzsche", "Fran-Paul Sartre") - 0.45248538011695905) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("ab", "ac", "jaro_winkler") - 0.3333333333333333) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("Friedrich Nietzsche", "Fran-Paul Sartre", "jaro_winkler") - 0.547514619883041) < 0.000000001 to be yes
end

test "jaro_winkler floors odd transposition counts"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("abcdef", "abcfde") - 0.9611111111111111) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("abcdef", "abcfde", "jaro_winkler") - 0.0388888888888889) < 0.000000001 to be yes
end

test "hamming counts differing positions"
    import ai_edit_distance to D
    expect D.hamming("karolin", "kathrin") to be 3
    expect D.hamming("1011101", "1001001") to be 2
    expect D.hamming("abc", "abc") to be 0
    expect D.hamming("", "") to be 0
end

test "hamming supports Unicode text of equal length"
    import ai_edit_distance to D
    expect D.hamming("日本語", "日本人") to be 1
    expect D.hamming("café", "cafe") to be 1
end

test "hamming rejects text of different lengths"
    import ai_edit_distance to D
    set caught to no
    set message to ""
    try
        D.hamming("abc", "ab")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "ai_edit_distance:") to be yes
    expect contains(message, "hamming distance requires equal-length text") to be yes
end

test "normalized_distance defaults to normalized levenshtein"
    import ai_edit_distance to D
    expect D.normalized_distance("same", "same") to be 0
    expect D.normalized_distance("", "") to be 0
    expect D.normalized_distance("", "abc") to be 1
    expect math.abs(D.normalized_distance("kitten", "sitting") - (3 / 7)) < 0.000000001 to be yes
end

test "normalized_distance accepts metric names"
    import ai_edit_distance to D
    expect D.normalized_distance("ca", "ac") to be 1
    expect math.abs(D.normalized_distance("ca", "ac", "levenshtein") - 1) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("ca", "ac", "damerau") - 0.5) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("karolin", "kathrin", "hamming") - (3 / 7)) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler") - 0.0388888888888889) < 0.000000001 to be yes
end

test "normalized_distance accepts documented metric aliases"
    import ai_edit_distance to D
    expect D.normalized_distance("ca", "ac", "edit") to be D.normalized_distance("ca", "ac", "levenshtein")
    expect D.normalized_distance("ca", "ac", "damerau_levenshtein") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("ca", "ac", "damerau-levenshtein") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("ca", "ac", "dl") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("MARTHA", "MARHTA", "jaro-winkler") to be D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler")
    expect D.normalized_distance("MARTHA", "MARHTA", "jaro") to be D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler")
end

test "normalized_distance aliases are case-insensitive"
    import ai_edit_distance to D
    expect D.normalized_distance("ca", "ac", "DAMERAU") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("ca", "ac", "Levenshtein") to be D.normalized_distance("ca", "ac", "levenshtein")
    expect D.normalized_distance("MARTHA", "MARHTA", "Jaro-Winkler") to be D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler")
end

test "normalized_distance treats an explicit nothing metric as the default"
    import ai_edit_distance to D
    expect D.normalized_distance("kitten", "sitting", nothing) to be D.normalized_distance("kitten", "sitting")
    expect D.normalized_distance("", "", nothing) to be 0
    expect D.normalized_distance("", "abc", nothing) to be 1
end

test "normalized_distance handles empty text for every metric"
    import ai_edit_distance to D
    expect D.normalized_distance("", "", "levenshtein") to be 0
    expect D.normalized_distance("", "", "hamming") to be 0
    expect D.normalized_distance("", "", "damerau") to be 0
    expect D.normalized_distance("", "abc", "damerau") to be 1
    expect D.normalized_distance("abc", "", "damerau") to be 1
    expect D.normalized_distance("", "abc", "jaro_winkler") to be 1
    expect D.normalized_distance("abc", "", "jaro_winkler") to be 1
    expect D.normalized_distance("", "", "jaro_winkler") to be 0
end

test "normalized_distance rejects non-text text arguments"
    import ai_edit_distance to D
    set first_caught to no
    set second_caught to no
    set first_message to ""
    set second_message to ""
    try
        D.normalized_distance(1, "b")
    catch error of Runtime failure
        set first_caught to yes
        set first_message to failure.message
    end
    try
        D.normalized_distance("a", nothing)
    catch error of Runtime failure
        set second_caught to yes
        set second_message to failure.message
    end
    expect first_caught to be yes
    expect second_caught to be yes
    expect contains(first_message, "ai_edit_distance:") to be yes
    expect contains(first_message, "first must be text") to be yes
    expect contains(second_message, "ai_edit_distance:") to be yes
    expect contains(second_message, "second must be text") to be yes
end

test "normalized_distance rejects an unknown metric"
    import ai_edit_distance to D
    set caught to no
    set message to ""
    try
        D.normalized_distance("a", "b", "soundex")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "ai_edit_distance:") to be yes
    expect contains(message, "unknown distance metric: soundex") to be yes
end

test "normalized_distance rejects hamming on unequal lengths"
    import ai_edit_distance to D
    set caught to no
    set message to ""
    try
        D.normalized_distance("abc", "ab", "hamming")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "ai_edit_distance:") to be yes
    expect contains(message, "hamming distance requires equal-length text") to be yes
end

test "all metrics reject non-text arguments"
    import ai_edit_distance to D
    set lev_caught to no
    set dl_caught to no
    set jw_caught to no
    set ham_caught to no
    set norm_caught to no
    set lev_message to ""
    set dl_message to ""
    set jw_message to ""
    set ham_message to ""
    set norm_message to ""
    try
        D.levenshtein(1, "a")
    catch error of Runtime failure
        set lev_caught to yes
        set lev_message to failure.message
    end
    try
        D.damerau_levenshtein("a", nothing)
    catch error of Runtime failure
        set dl_caught to yes
        set dl_message to failure.message
    end
    try
        D.jaro_winkler([], "a")
    catch error of Runtime failure
        set jw_caught to yes
        set jw_message to failure.message
    end
    try
        D.hamming("a", {x: 1})
    catch error of Runtime failure
        set ham_caught to yes
        set ham_message to failure.message
    end
    try
        D.normalized_distance("a", "b", 5)
    catch error of Runtime failure
        set norm_caught to yes
        set norm_message to failure.message
    end
    expect lev_caught to be yes
    expect dl_caught to be yes
    expect jw_caught to be yes
    expect ham_caught to be yes
    expect norm_caught to be yes
    expect contains(lev_message, "ai_edit_distance:") to be yes
    expect contains(lev_message, "first must be text") to be yes
    expect contains(dl_message, "ai_edit_distance:") to be yes
    expect contains(dl_message, "second must be text") to be yes
    expect contains(jw_message, "ai_edit_distance:") to be yes
    expect contains(jw_message, "first must be text") to be yes
    expect contains(ham_message, "ai_edit_distance:") to be yes
    expect contains(ham_message, "second must be text") to be yes
    expect contains(norm_message, "ai_edit_distance:") to be yes
    expect contains(norm_message, "metric must be text") to be yes
end

test "a failed call leaves the module usable"
    import ai_edit_distance to D
    set caught to no
    set message to ""
    try
        D.hamming("abc", "ab")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "ai_edit_distance:") to be yes
    expect contains(message, "hamming distance requires equal-length text") to be yes
    expect D.levenshtein("kitten", "sitting") to be 3
    expect D.damerau_levenshtein("ca", "ac") to be 1
    expect math.abs(D.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
    expect D.hamming("abc", "abd") to be 1
    expect D.normalized_distance("", "abc") to be 1
end

test "empty input behaves consistently across every metric"
    import ai_edit_distance to D
    expect D.levenshtein("", "") to be 0
    expect D.damerau_levenshtein("", "") to be 0
    expect D.hamming("", "") to be 0
    expect D.jaro_winkler("", "") to be 1
    expect D.normalized_distance("", "") to be 0
    expect D.normalized_distance("", "", "levenshtein") to be 0
    expect D.normalized_distance("", "", "damerau") to be 0
    expect D.normalized_distance("", "", "hamming") to be 0
    expect D.normalized_distance("", "", "jaro_winkler") to be 0
end

test "levenshtein handles whitespace control NUL and combining text"
    import ai_edit_distance to D
    expect D.levenshtein("a b", "ab") to be 1
    expect D.levenshtein("a\nb", "a\tb") to be 1
    expect D.levenshtein("a\r\nb", "a\nb") to be 1
    expect D.levenshtein("\u0000", "a") to be 1
    expect D.levenshtein("\u0000a", "\u0000b") to be 1
    expect D.levenshtein("e\u0301", "é") to be 2
end

test "levenshtein handles astral and joined emoji code points"
    import ai_edit_distance to D
    expect length("😀") to be 1
    expect D.levenshtein("😀", "😁") to be 1
    expect D.levenshtein("👨‍👩‍👧‍👦", "👨‍👩‍👧") to be 2
end

test "levenshtein stays within the longer-length bound and is symmetric"
    import ai_edit_distance to D
    set aed_bound_pairs to [["kitten", "sitting"], ["", "abc"], ["abc", ""], ["CA", "ABC"], ["😀😁", "😁😀"]]
    for each aed_bound_pair in aed_bound_pairs
        set aed_bound_a to aed_bound_pair[0]
        set aed_bound_b to aed_bound_pair[1]
        set aed_bound_limit to length(aed_bound_a)
        if length(aed_bound_b) > aed_bound_limit then
            set aed_bound_limit to length(aed_bound_b)
        end
        set aed_bound_value to D.levenshtein(aed_bound_a, aed_bound_b)
        expect aed_bound_value >= 0 to be yes
        expect aed_bound_value <= aed_bound_limit to be yes
        expect aed_bound_value to be D.levenshtein(aed_bound_b, aed_bound_a)
    end
end

test "damerau_levenshtein handles repeated characters and larger transpositions"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("aab", "aba") to be 1
    expect D.damerau_levenshtein("ab", "aab") to be 1
    expect D.damerau_levenshtein("aabb", "abab") to be 1
    expect D.damerau_levenshtein("abcd", "badc") to be 2
    expect D.damerau_levenshtein("abcdef", "badcfe") to be 3
    expect D.damerau_levenshtein("banana", "ananas") to be 2
    expect D.damerau_levenshtein("abcabc", "acbacb") to be 2
end

test "damerau_levenshtein never exceeds levenshtein and is non-negative"
    import ai_edit_distance to D
    set aed_dl_pairs to [["abcdef", "badcfe"], ["CA", "ABC"], ["abcabc", "acbacb"], ["", "abc"], ["😀😁", "😁😀"]]
    for each aed_dl_pair in aed_dl_pairs
        set aed_dl_value to D.damerau_levenshtein(aed_dl_pair[0], aed_dl_pair[1])
        set aed_dl_lev to D.levenshtein(aed_dl_pair[0], aed_dl_pair[1])
        expect aed_dl_value >= 0 to be yes
        expect aed_dl_value <= aed_dl_lev to be yes
        expect aed_dl_value to be D.damerau_levenshtein(aed_dl_pair[1], aed_dl_pair[0])
    end
end

test "damerau_levenshtein handles whitespace control NUL and emoji"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("a\nb", "a\tb") to be 1
    expect D.damerau_levenshtein("\u0000a", "\u0000b") to be 1
    expect D.damerau_levenshtein("😀😁", "😁😀") to be 1
    expect D.damerau_levenshtein("👨‍👩‍👧‍👦", "👨‍👩‍👧") to be 2
end

test "jaro_winkler handles repeated and transposed short text"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("aa", "a") - 0.85) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("aaa", "a") - 0.8) < 0.000000001 to be yes
    expect D.jaro_winkler("ab", "ba") to be 0
    expect D.jaro_winkler("abc", "xyz") to be 0
    expect math.abs(D.jaro_winkler("a b", "ab") - 0.6111111111111111) < 0.000000001 to be yes
end

test "jaro_winkler stays inside the unit interval"
    import ai_edit_distance to D
    set aed_jw_pairs to [["", ""], ["", "abc"], ["a", "b"], ["MARTHA", "MARHTA"], ["😀😁", "😁😀"], ["prefixlong", "prefixXXXX"], ["aaaaaaaaaa", "aaaaaaaaab"]]
    for each aed_jw_pair in aed_jw_pairs
        set aed_jw_value to D.jaro_winkler(aed_jw_pair[0], aed_jw_pair[1])
        expect aed_jw_value >= 0 to be yes
        expect aed_jw_value <= 1 to be yes
    end
end

test "jaro_winkler handles control NUL and combining text"
    import ai_edit_distance to D
    expect D.jaro_winkler("\u0000", "a") to be 0
    expect math.abs(D.jaro_winkler("\u0000a", "\u0000b") - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("e\u0301", "e") - 0.85) < 0.000000001 to be yes
    expect D.jaro_winkler("e\u0301", "é") to be 0
    expect D.jaro_winkler("😀😁", "😁😀") to be 0
end

test "jaro_winkler symmetry holds across varied pairs"
    import ai_edit_distance to D
    set aed_jw_sym_pairs to [["DWAYNE", "DUANE"], ["CRATE", "TRACE"], ["a b", "ab"], ["", "abc"], ["😀😁", "😁😀"], ["prefixlong", "prefixXXXX"], ["abca", "aabc"], ["aabc", "abca"], ["abcabc", "aabbcc"], ["aab", "aba"], ["aabb", "abab"], ["aaab", "baaa"], ["abcd", "dcba"], ["aabca", "abaca"]]
    for each aed_jw_sym_pair in aed_jw_sym_pairs
        set aed_jw_forward to D.jaro_winkler(aed_jw_sym_pair[0], aed_jw_sym_pair[1])
        set aed_jw_reverse to D.jaro_winkler(aed_jw_sym_pair[1], aed_jw_sym_pair[0])
        expect math.abs(aed_jw_forward - aed_jw_reverse) < 0.000000001 to be yes
        expect aed_jw_forward >= 0 to be yes
        expect aed_jw_forward <= 1 to be yes
        set aed_jw_norm_forward to D.normalized_distance(aed_jw_sym_pair[0], aed_jw_sym_pair[1], "jaro_winkler")
        set aed_jw_norm_reverse to D.normalized_distance(aed_jw_sym_pair[1], aed_jw_sym_pair[0], "jaro_winkler")
        expect math.abs(aed_jw_norm_forward - aed_jw_norm_reverse) < 0.000000001 to be yes
        expect aed_jw_norm_forward >= 0 to be yes
        expect aed_jw_norm_forward <= 1 to be yes
        expect math.abs(aed_jw_norm_forward - (1 - aed_jw_forward)) < 0.000000001 to be yes
    end
end

test "jaro_winkler repeated-window permutations are symmetric and in range"
    import ai_edit_distance to D
    set aed_jw_perm_chars to ["a", "b", "c"]
    set aed_jw_perm_pairs to []
    for each aed_jw_pc_a in aed_jw_perm_chars
        for each aed_jw_pc_b in aed_jw_perm_chars
            for each aed_jw_pc_c in aed_jw_perm_chars
                set aed_jw_perm_pairs to push(aed_jw_perm_pairs, [aed_jw_pc_a + aed_jw_pc_b + aed_jw_pc_c + aed_jw_pc_a, aed_jw_pc_a + aed_jw_pc_a + aed_jw_pc_b + aed_jw_pc_c])
            end
        end
    end
    for each aed_jw_perm_pair in aed_jw_perm_pairs
        set aed_jw_perm_forward to D.jaro_winkler(aed_jw_perm_pair[0], aed_jw_perm_pair[1])
        set aed_jw_perm_reverse to D.jaro_winkler(aed_jw_perm_pair[1], aed_jw_perm_pair[0])
        expect math.abs(aed_jw_perm_forward - aed_jw_perm_reverse) < 0.000000001 to be yes
        expect aed_jw_perm_forward >= 0 to be yes
        expect aed_jw_perm_forward <= 1 to be yes
        set aed_jw_perm_norm_a to D.normalized_distance(aed_jw_perm_pair[0], aed_jw_perm_pair[1], "jaro_winkler")
        set aed_jw_perm_norm_b to D.normalized_distance(aed_jw_perm_pair[1], aed_jw_perm_pair[0], "jaro_winkler")
        expect math.abs(aed_jw_perm_norm_a - aed_jw_perm_norm_b) < 0.000000001 to be yes
        expect aed_jw_perm_norm_a >= 0 to be yes
        expect aed_jw_perm_norm_a <= 1 to be yes
    end
end

test "hamming rejects unequal lengths in both directions"
    import ai_edit_distance to D
    set aed_h_short_caught to no
    set aed_h_long_caught to no
    set aed_h_empty_caught to no
    try
        D.hamming("abc", "ab")
    catch error of Runtime failure
        set aed_h_short_caught to yes
    end
    try
        D.hamming("ab", "abc")
    catch error of Runtime failure
        set aed_h_long_caught to yes
    end
    try
        D.hamming("", "a")
    catch error of Runtime failure
        set aed_h_empty_caught to yes
    end
    expect aed_h_short_caught to be yes
    expect aed_h_long_caught to be yes
    expect aed_h_empty_caught to be yes
end

test "hamming handles control characters and astral code points"
    import ai_edit_distance to D
    expect D.hamming("a\nb", "a\tb") to be 1
    expect D.hamming("\u0000a", "\u0000b") to be 1
    expect D.hamming("a\r", "a\n") to be 1
    expect D.hamming("😀😁", "😁😀") to be 2
    expect D.hamming("e\u0301", "e\u0301") to be 0
end

test "normalized hamming rejects unequal lengths and supports emoji"
    import ai_edit_distance to D
    set aed_nh_short_caught to no
    set aed_nh_long_caught to no
    set aed_nh_empty_caught to no
    try
        D.normalized_distance("abc", "ab", "hamming")
    catch error of Runtime failure
        set aed_nh_short_caught to yes
    end
    try
        D.normalized_distance("ab", "abc", "hamming")
    catch error of Runtime failure
        set aed_nh_long_caught to yes
    end
    try
        D.normalized_distance("", "a", "hamming")
    catch error of Runtime failure
        set aed_nh_empty_caught to yes
    end
    expect aed_nh_short_caught to be yes
    expect aed_nh_long_caught to be yes
    expect aed_nh_empty_caught to be yes
    expect D.normalized_distance("😀😁", "😁😀", "hamming") to be 1
    expect math.abs(D.normalized_distance("abcabc", "acbacb", "hamming") - (4 / 6)) < 0.000000001 to be yes
end

test "normalized_distance stays inside the unit interval for every metric"
    import ai_edit_distance to D
    set aed_range_metrics to ["levenshtein", "damerau", "hamming", "jaro_winkler"]
    set aed_range_pairs to [["kitten", "sitting"], ["", "abc"], ["abc", ""], ["", ""], ["same", "same"], ["😀😁", "😁😀"]]
    for each aed_range_pair in aed_range_pairs
        for each aed_range_metric in aed_range_metrics
            set aed_range_skip to no
            if aed_range_metric is "hamming" then
                if length(aed_range_pair[0]) is not length(aed_range_pair[1]) then
                    set aed_range_skip to yes
                end
            end
            if aed_range_skip is no then
                set aed_range_value to D.normalized_distance(aed_range_pair[0], aed_range_pair[1], aed_range_metric)
                expect aed_range_value >= 0 to be yes
                expect aed_range_value <= 1 to be yes
            end
        end
    end
end

test "normalized_distance rejects blank and padded metric names"
    import ai_edit_distance to D
    set aed_bad_metrics to ["", " ", "\t", " lev", "lev ", "levenshtein\n", " damerau ", "jaro_winkler "]
    for each aed_bad_metric in aed_bad_metrics
        set aed_bad_metric_caught to no
        try
            D.normalized_distance("a", "b", aed_bad_metric)
        catch error of Runtime failure
            set aed_bad_metric_caught to yes
        end
        expect aed_bad_metric_caught to be yes
    end
end

test "normalized_distance rejects every malformed metric value"
    import ai_edit_distance to D
    set aed_bad_metric_values to [0, 1.5, yes, no, [], {x: 1}]
    for each aed_bad_metric_value in aed_bad_metric_values
        set aed_bad_metric_value_caught to no
        try
            D.normalized_distance("a", "b", aed_bad_metric_value)
        catch error of Runtime failure
            set aed_bad_metric_value_caught to yes
        end
        expect aed_bad_metric_value_caught to be yes
    end
end

test "all metrics reject malformed first arguments"
    import ai_edit_distance to D
    set aed_bad_first_values to [0, 1.5, yes, no, nothing, [], {x: 1}]
    for each aed_bad_first in aed_bad_first_values
        set aed_bad_first_lev to no
        set aed_bad_first_dl to no
        set aed_bad_first_jw to no
        set aed_bad_first_ham to no
        set aed_bad_first_norm to no
        try
            D.levenshtein(aed_bad_first, "a")
        catch error of Runtime failure
            set aed_bad_first_lev to yes
        end
        try
            D.damerau_levenshtein(aed_bad_first, "a")
        catch error of Runtime failure
            set aed_bad_first_dl to yes
        end
        try
            D.jaro_winkler(aed_bad_first, "a")
        catch error of Runtime failure
            set aed_bad_first_jw to yes
        end
        try
            D.hamming(aed_bad_first, "a")
        catch error of Runtime failure
            set aed_bad_first_ham to yes
        end
        try
            D.normalized_distance(aed_bad_first, "a")
        catch error of Runtime failure
            set aed_bad_first_norm to yes
        end
        expect aed_bad_first_lev to be yes
        expect aed_bad_first_dl to be yes
        expect aed_bad_first_jw to be yes
        expect aed_bad_first_ham to be yes
        expect aed_bad_first_norm to be yes
    end
end

test "all metrics reject malformed second arguments"
    import ai_edit_distance to D
    set aed_bad_second_values to [0, 1.5, yes, no, nothing, [], {x: 1}]
    for each aed_bad_second in aed_bad_second_values
        set aed_bad_second_lev to no
        set aed_bad_second_dl to no
        set aed_bad_second_jw to no
        set aed_bad_second_ham to no
        set aed_bad_second_norm to no
        try
            D.levenshtein("a", aed_bad_second)
        catch error of Runtime failure
            set aed_bad_second_lev to yes
        end
        try
            D.damerau_levenshtein("a", aed_bad_second)
        catch error of Runtime failure
            set aed_bad_second_dl to yes
        end
        try
            D.jaro_winkler("a", aed_bad_second)
        catch error of Runtime failure
            set aed_bad_second_jw to yes
        end
        try
            D.hamming("a", aed_bad_second)
        catch error of Runtime failure
            set aed_bad_second_ham to yes
        end
        try
            D.normalized_distance("a", aed_bad_second)
        catch error of Runtime failure
            set aed_bad_second_norm to yes
        end
        expect aed_bad_second_lev to be yes
        expect aed_bad_second_dl to be yes
        expect aed_bad_second_jw to be yes
        expect aed_bad_second_ham to be yes
        expect aed_bad_second_norm to be yes
    end
end

test "missing second argument raises catchable errors"
    import ai_edit_distance to D
    set aed_missing_lev to no
    set aed_missing_dl to no
    set aed_missing_jw to no
    set aed_missing_ham to no
    set aed_missing_norm to no
    try
        D.levenshtein("a")
    catch error of Runtime failure
        set aed_missing_lev to yes
    end
    try
        D.damerau_levenshtein("a")
    catch error of Runtime failure
        set aed_missing_dl to yes
    end
    try
        D.jaro_winkler("a")
    catch error of Runtime failure
        set aed_missing_jw to yes
    end
    try
        D.hamming("a")
    catch error of Runtime failure
        set aed_missing_ham to yes
    end
    try
        D.normalized_distance("a")
    catch error of Runtime failure
        set aed_missing_norm to yes
    end
    expect aed_missing_lev to be yes
    expect aed_missing_dl to be yes
    expect aed_missing_jw to be yes
    expect aed_missing_ham to be yes
    expect aed_missing_norm to be yes
end

test "levenshtein handles long patterned input"
    import ai_edit_distance to D
    set aed_stress_a to ""
    set aed_stress_b to ""
    set aed_stress_i to 0
    while aed_stress_i < 20
        set aed_stress_a to aed_stress_a + "abcdefghij"
        set aed_stress_b to aed_stress_b + "badcfehgji"
        set aed_stress_i to aed_stress_i + 1
    end
    expect length(aed_stress_a) to be 200
    expect D.levenshtein(aed_stress_a, aed_stress_b) to be 101
    expect D.levenshtein(aed_stress_a, aed_stress_a) to be 0
end

test "damerau_levenshtein handles long patterned input"
    import ai_edit_distance to D
    set aed_dl_stress_a to ""
    set aed_dl_stress_b to ""
    set aed_dl_stress_i to 0
    while aed_dl_stress_i < 15
        set aed_dl_stress_a to aed_dl_stress_a + "abcdefghij"
        set aed_dl_stress_b to aed_dl_stress_b + "badcfehgji"
        set aed_dl_stress_i to aed_dl_stress_i + 1
    end
    expect length(aed_dl_stress_a) to be 150
    expect D.levenshtein(aed_dl_stress_a, aed_dl_stress_b) to be 76
    expect D.damerau_levenshtein(aed_dl_stress_a, aed_dl_stress_b) to be 75
    expect D.damerau_levenshtein(aed_dl_stress_a, aed_dl_stress_a) to be 0
end

test "jaro_winkler and hamming handle long input"
    import ai_edit_distance to D
    set aed_jh_stress_a to ""
    set aed_jh_stress_b to ""
    set aed_jh_stress_i to 0
    while aed_jh_stress_i < 100
        set aed_jh_stress_a to aed_jh_stress_a + "abcdefghij"
        set aed_jh_stress_b to aed_jh_stress_b + "badcfehgji"
        set aed_jh_stress_i to aed_jh_stress_i + 1
    end
    expect length(aed_jh_stress_a) to be 1000
    expect math.abs(D.jaro_winkler(aed_jh_stress_a, aed_jh_stress_b) - 0.8333333333333334) < 0.000000001 to be yes
    expect D.hamming(aed_jh_stress_a, aed_jh_stress_b) to be 1000
    expect D.hamming(aed_jh_stress_a, aed_jh_stress_a) to be 0
end

test "identical large text returns the identity result"
    import ai_edit_distance to D
    set aed_ident_text to ""
    set aed_ident_i to 0
    while aed_ident_i < 400
        set aed_ident_text to aed_ident_text + "x"
        set aed_ident_i to aed_ident_i + 1
    end
    expect length(aed_ident_text) to be 400
    expect D.levenshtein(aed_ident_text, aed_ident_text) to be 0
    expect D.damerau_levenshtein(aed_ident_text, aed_ident_text) to be 0
    expect D.jaro_winkler(aed_ident_text, aed_ident_text) to be 1
    expect D.hamming(aed_ident_text, aed_ident_text) to be 0
    expect D.normalized_distance(aed_ident_text, aed_ident_text) to be 0
    expect D.normalized_distance(aed_ident_text, aed_ident_text, "jaro_winkler") to be 0
end

test "normalized_distance handles long patterned input"
    import ai_edit_distance to D
    set aed_norm_stress_a to ""
    set aed_norm_stress_b to ""
    set aed_norm_stress_i to 0
    while aed_norm_stress_i < 10
        set aed_norm_stress_a to aed_norm_stress_a + "abcdefghij"
        set aed_norm_stress_b to aed_norm_stress_b + "badcfehgji"
        set aed_norm_stress_i to aed_norm_stress_i + 1
    end
    expect math.abs(D.normalized_distance(aed_norm_stress_a, aed_norm_stress_b) - (51 / 100)) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance(aed_norm_stress_a, aed_norm_stress_b, "damerau") - (50 / 100)) < 0.000000001 to be yes
end

test "levenshtein and damerau handle repeated-character worst cases within limits"
    import ai_edit_distance to D
    set aed_worst_a to ""
    set aed_worst_i to 0
    while aed_worst_i < 400
        set aed_worst_a to aed_worst_a + "a"
        set aed_worst_i to aed_worst_i + 1
    end
    set aed_worst_b to text.slice(aed_worst_a, 0, 399) + "b"
    expect length(aed_worst_a) to be 400
    expect D.levenshtein(aed_worst_a, aed_worst_b) to be 1
    expect D.damerau_levenshtein(aed_worst_a, aed_worst_b) to be 1
    expect D.levenshtein(aed_worst_a, aed_worst_a) to be 0
    expect D.damerau_levenshtein(aed_worst_a, aed_worst_a) to be 0
end

test "jaro_winkler handles repeated-character worst cases within limits"
    import ai_edit_distance to D
    set aed_jw_worst_a to ""
    set aed_jw_worst_i to 0
    while aed_jw_worst_i < 1000
        set aed_jw_worst_a to aed_jw_worst_a + "a"
        set aed_jw_worst_i to aed_jw_worst_i + 1
    end
    set aed_jw_worst_b to text.slice(aed_jw_worst_a, 0, 999) + "b"
    set aed_jw_worst_value to D.jaro_winkler(aed_jw_worst_a, aed_jw_worst_b)
    expect length(aed_jw_worst_a) to be 1000
    expect aed_jw_worst_value >= 0 to be yes
    expect aed_jw_worst_value <= 1 to be yes
    expect math.abs(aed_jw_worst_value - D.jaro_winkler(aed_jw_worst_b, aed_jw_worst_a)) < 0.000000001 to be yes
end

test "levenshtein rejects over-limit input with a catchable error"
    import ai_edit_distance to D
    set aed_lev_limit_a to ""
    set aed_lev_limit_i to 0
    while aed_lev_limit_i < 2000
        set aed_lev_limit_a to aed_lev_limit_a + "a"
        set aed_lev_limit_i to aed_lev_limit_i + 1
    end
    set aed_lev_limit_b to text.slice(aed_lev_limit_a, 0, 1999) + "b"
    set aed_lev_limit_caught to no
    set aed_lev_limit_message to ""
    try
        D.levenshtein(aed_lev_limit_a, aed_lev_limit_b)
    catch error of Runtime failure
        set aed_lev_limit_caught to yes
        set aed_lev_limit_message to failure.message
    end
    expect aed_lev_limit_caught to be yes
    expect contains(aed_lev_limit_message, "ai_edit_distance:") to be yes
    expect contains(aed_lev_limit_message, "levenshtein input must be at most 1024 codepoints") to be yes
end

test "damerau_levenshtein rejects over-limit input with a catchable error"
    import ai_edit_distance to D
    set aed_dl_limit_a to ""
    set aed_dl_limit_i to 0
    while aed_dl_limit_i < 2000
        set aed_dl_limit_a to aed_dl_limit_a + "a"
        set aed_dl_limit_i to aed_dl_limit_i + 1
    end
    set aed_dl_limit_b to text.slice(aed_dl_limit_a, 0, 1999) + "b"
    set aed_dl_limit_caught to no
    set aed_dl_limit_message to ""
    try
        D.damerau_levenshtein(aed_dl_limit_a, aed_dl_limit_b)
    catch error of Runtime failure
        set aed_dl_limit_caught to yes
        set aed_dl_limit_message to failure.message
    end
    expect aed_dl_limit_caught to be yes
    expect contains(aed_dl_limit_message, "ai_edit_distance:") to be yes
    expect contains(aed_dl_limit_message, "damerau_levenshtein input must be at most 1024 codepoints") to be yes
end

test "jaro_winkler rejects over-limit input with a catchable error"
    import ai_edit_distance to D
    set aed_jw_limit_a to ""
    set aed_jw_limit_i to 0
    while aed_jw_limit_i < 2000
        set aed_jw_limit_a to aed_jw_limit_a + "a"
        set aed_jw_limit_i to aed_jw_limit_i + 1
    end
    set aed_jw_limit_b to text.slice(aed_jw_limit_a, 0, 1999) + "b"
    set aed_jw_limit_direct to no
    set aed_jw_limit_normalized to no
    set aed_jw_limit_direct_message to ""
    set aed_jw_limit_normalized_message to ""
    try
        D.jaro_winkler(aed_jw_limit_a, aed_jw_limit_b)
    catch error of Runtime failure
        set aed_jw_limit_direct to yes
        set aed_jw_limit_direct_message to failure.message
    end
    try
        D.normalized_distance(aed_jw_limit_a, aed_jw_limit_b, "jaro_winkler")
    catch error of Runtime failure
        set aed_jw_limit_normalized to yes
        set aed_jw_limit_normalized_message to failure.message
    end
    expect aed_jw_limit_direct to be yes
    expect aed_jw_limit_normalized to be yes
    expect contains(aed_jw_limit_direct_message, "ai_edit_distance:") to be yes
    expect contains(aed_jw_limit_direct_message, "jaro_winkler input must be at most 1024 codepoints") to be yes
    expect contains(aed_jw_limit_normalized_message, "ai_edit_distance:") to be yes
    expect contains(aed_jw_limit_normalized_message, "jaro_winkler input must be at most 1024 codepoints") to be yes
end

test "levenshtein and damerau reject over-limit work budgets"
    import ai_edit_distance to D
    set aed_cell_limit_a to ""
    set aed_cell_limit_b to ""
    set aed_cell_limit_i to 0
    while aed_cell_limit_i < 600
        set aed_cell_limit_a to aed_cell_limit_a + "a"
        set aed_cell_limit_b to aed_cell_limit_b + "b"
        set aed_cell_limit_i to aed_cell_limit_i + 1
    end
    set aed_cell_limit_lev to no
    set aed_cell_limit_dl to no
    set aed_cell_limit_norm to no
    set aed_cell_limit_lev_message to ""
    set aed_cell_limit_dl_message to ""
    set aed_cell_limit_norm_message to ""
    try
        D.levenshtein(aed_cell_limit_a, aed_cell_limit_b)
    catch error of Runtime failure
        set aed_cell_limit_lev to yes
        set aed_cell_limit_lev_message to failure.message
    end
    try
        D.damerau_levenshtein(aed_cell_limit_a, aed_cell_limit_b)
    catch error of Runtime failure
        set aed_cell_limit_dl to yes
        set aed_cell_limit_dl_message to failure.message
    end
    try
        D.normalized_distance(aed_cell_limit_a, aed_cell_limit_b, "damerau")
    catch error of Runtime failure
        set aed_cell_limit_norm to yes
        set aed_cell_limit_norm_message to failure.message
    end
    expect aed_cell_limit_lev to be yes
    expect aed_cell_limit_dl to be yes
    expect aed_cell_limit_norm to be yes
    expect contains(aed_cell_limit_lev_message, "ai_edit_distance:") to be yes
    expect contains(aed_cell_limit_lev_message, "levenshtein input requires more than 250000 comparison cells") to be yes
    expect contains(aed_cell_limit_dl_message, "ai_edit_distance:") to be yes
    expect contains(aed_cell_limit_dl_message, "damerau_levenshtein input requires more than 250000 comparison cells") to be yes
    expect contains(aed_cell_limit_norm_message, "ai_edit_distance:") to be yes
    expect contains(aed_cell_limit_norm_message, "damerau_levenshtein input requires more than 250000 comparison cells") to be yes
end

test "normalized_distance rejects metrics containing control characters"
    import ai_edit_distance to D
    set aed_control_metrics to ["levenshtein\nforged", "damerau\rforged", "jaro\twinkler", "bad\u0000metric", "bad\u001bmetric"]
    for each aed_control_metric in aed_control_metrics
        set aed_control_metric_caught to no
        set aed_control_metric_message to ""
        try
            D.normalized_distance("a", "b", aed_control_metric)
        catch error of Runtime failure
            set aed_control_metric_caught to yes
            set aed_control_metric_message to failure.message
        end
        expect aed_control_metric_caught to be yes
        expect contains(aed_control_metric_message, "ai_edit_distance:") to be yes
        expect contains(aed_control_metric_message, "unknown distance metric") to be yes
        expect contains(aed_control_metric_message, "\n") to be no
        expect contains(aed_control_metric_message, "\r") to be no
        expect contains(aed_control_metric_message, "\t") to be no
        expect contains(aed_control_metric_message, "\u0000") to be no
        expect contains(aed_control_metric_message, "\u001b") to be no
    end
end
