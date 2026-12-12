test "acceptance levenshtein reference and identity"
    import data_levenshtein to D
    expect D.levenshtein("kitten", "sitting") to be 3
    expect D.levenshtein("same", "same") to be 0
    expect D.levenshtein("", "") to be 0
end

test "acceptance hamming reference and unequal length error"
    import data_levenshtein to D
    expect D.hamming("karolin", "kathrin") to be 3
    set ham_caught to no
    try
        D.hamming("abc", "ab")
    catch problem
        set ham_caught to yes
    end
    expect ham_caught to be yes
end

test "acceptance levenshtein_within agrees with full distance including empties"
    import data_levenshtein to D
    set cases to [["", "", 0], ["", "abc", 2], ["", "abc", 3], ["kitten", "sitting", 2], ["kitten", "sitting", 3], ["abc", "", 3]]
    for each pair in cases
        set a to pair[0]
        set b to pair[1]
        set k to pair[2]
        set dist to D.levenshtein(a, b)
        set expected to no
        if dist <= k then
            set expected to yes
        end
        expect D.levenshtein_within(a, b, k) to be expected
    end
end

test "acceptance normalized distance bounds and double-empty"
    import data_levenshtein to D
    expect D.levenshtein_normalized("", "") to be 0
    expect D.levenshtein_normalized("same", "same") to be 0
    set n to D.levenshtein_normalized("kitten", "sitting")
    expect n >= 0 to be yes
    expect n <= 1 to be yes
end
