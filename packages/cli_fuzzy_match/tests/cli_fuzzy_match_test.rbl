test "fuzzy_match finds a simple subsequence and reports byte positions"
    import cli_fuzzy_match to M
    set result to M.fuzzy_match("fb", "foobar")
    expect result.matched to be yes
    expect result.score > 0 to be yes
    expect result.positions to be [0, 3]
    expect result.byte_positions to be [0, 3]
    expect result.char_positions to be [0, 3]
    expect result.start_bonus to be 5
    expect result.consecutive_bonus to be 0
end

test "fuzzy_match rewards consecutive runs over scattered matches"
    import cli_fuzzy_match to M
    set compact to M.fuzzy_match("ab", "xab")
    set scattered to M.fuzzy_match("ab", "xaxb")
    expect compact.matched to be yes
    expect scattered.matched to be yes
    expect compact.consecutive_bonus to be 5
    expect scattered.consecutive_bonus to be 0
    expect compact.score > scattered.score to be yes
end

test "fuzzy_match rewards word boundary starts"
    import cli_fuzzy_match to M
    set boundary to M.fuzzy_match("md", "my-data")
    expect boundary.matched to be yes
    expect boundary.boundary_bonus to be 3
    expect boundary.positions to be [0, 3]
    expect boundary.score > M.fuzzy_match("md", "mydata").score to be yes
end

test "fuzzy_match rewards start-of-candidate matches"
    import cli_fuzzy_match to M
    set at_start to M.fuzzy_match("fb", "foobar")
    set later to M.fuzzy_match("fb", "xxfab")
    expect at_start.start_bonus to be 5
    expect later.start_bonus to be 0
    expect at_start.score > later.score to be yes
end

test "empty patterns are neutral matches with score zero"
    import cli_fuzzy_match to M
    set result to M.fuzzy_match("", "anything")
    expect result.matched to be yes
    expect result.score to be 0
    expect result.positions to be []
    expect result.char_positions to be []
    expect M.fuzzy_score("", "") to be 0
    expect M.fuzzy_score("", "anything") to be 0
    expect M.match_positions("", "anything") to be []
end

test "non-subsequence patterns return no match without raising"
    import cli_fuzzy_match to M
    set result to M.fuzzy_match("zzz", "foobar")
    expect result.matched to be no
    expect result.score to be 0
    expect result.positions to be []
    expect M.fuzzy_score("zzz", "foobar") to be nothing
    expect M.match_positions("zzz", "foobar") to be []
    expect M.fuzzy_match("abc", "").matched to be no
    expect M.fuzzy_score("a", "") to be nothing
end

test "patterns longer than the candidate do not match"
    import cli_fuzzy_match to M
    expect M.fuzzy_match("abcdef", "abc").matched to be no
    expect M.fuzzy_score("abcdef", "abc") to be nothing
    expect M.fuzzy_match("ß", "s").matched to be no
end

test "match_positions reports UTF-8 byte offsets for non-ASCII text"
    import cli_fuzzy_match to M
    expect M.match_positions("é", "café") to be [3]
    expect M.match_positions("日", "a日b") to be [1]
    expect M.match_positions("😀", "a😀b") to be [1]
    expect M.match_positions("日😀", "x日y😀z") to be [1, 5]
end

test "case folding is Unicode aware"
    import cli_fuzzy_match to M
    expect M.fuzzy_match("CAFÉ", "café").matched to be yes
    expect M.fuzzy_match("café", "CAFÉ").matched to be yes
    expect M.fuzzy_match("STRASSE", "straße").matched to be yes
    expect M.fuzzy_match("straße", "STRASSE").matched to be yes
    expect M.fuzzy_match("ΣΟΦΟΣ", "σοφος").matched to be yes
    expect M.match_positions("ss", "straße") to be [4]
end

test "case-fold expansions map back to the original byte position"
    import cli_fuzzy_match to M
    set result to M.fuzzy_match("ss", "straße")
    expect result.matched to be yes
    expect result.positions to be [4]
    expect result.char_positions to be [4]
    expect result.match_length to be 2
end

test "optimal alignment is chosen for repeated characters"
    import cli_fuzzy_match to M
    expect M.fuzzy_match("ab", "aab").positions to be [1, 2]
    expect M.fuzzy_match("ab", "a----ab").positions to be [5, 6]
    expect M.fuzzy_match("aa", "banana").positions to be [1, 3]
    expect M.fuzzy_match("aaa", "banana").positions to be [1, 3, 5]
    expect M.fuzzy_match("aaaa", "banana").matched to be no
end

test "fuzzy_filter ranks matches and drops non-matches"
    import cli_fuzzy_match to M
    set ranked to M.fuzzy_filter("fb", ["foo-bar", "foobar", "fbar", "zzz"])
    expect length(ranked) to be 3
    expect ranked[0].candidate to be "fbar"
    expect ranked[1].candidate to be "foo-bar"
    expect ranked[2].candidate to be "foobar"
    expect ranked[0].score > ranked[1].score to be yes
    expect ranked[1].score > ranked[2].score to be yes
    expect ranked[0].positions to be [0, 1]
end

test "fuzzy_filter preserves original order for equal scores"
    import cli_fuzzy_match to M
    set filtered to M.fuzzy_filter("x", ["ax", "bx", "cx", "zzz"])
    expect length(filtered) to be 3
    expect filtered[0].index to be 0
    expect filtered[1].index to be 1
    expect filtered[2].index to be 2
    expect filtered[0].score to be filtered[1].score
    expect filtered[1].score to be filtered[2].score
end

test "fuzzy_filter is deterministic for repeated calls"
    import cli_fuzzy_match to M
    set first to M.fuzzy_filter("ab", ["a-b", "a/b", "ab", "a---b"])
    set second to M.fuzzy_filter("ab", ["a-b", "a/b", "ab", "a---b"])
    expect first[0].index to be second[0].index
    expect first[1].index to be second[1].index
    expect first[2].index to be second[2].index
    expect first[3].index to be second[3].index
    expect first[0].score to be second[0].score
end

test "fuzzy_filter returns matched byte positions"
    import cli_fuzzy_match to M
    set filtered to M.fuzzy_filter("é", ["café", "CAFÉ", "tea"])
    expect length(filtered) to be 2
    expect filtered[0].positions to be [3]
    expect filtered[1].positions to be [3]
    expect filtered[0].byte_positions to be [3]
end

test "fuzzy_filter keeps original order for an empty pattern"
    import cli_fuzzy_match to M
    set filtered to M.fuzzy_filter("", ["b", "a", "c"])
    expect length(filtered) to be 3
    expect filtered[0].index to be 0
    expect filtered[1].index to be 1
    expect filtered[2].index to be 2
    expect filtered[0].score to be 0
    expect filtered[2].score to be 0
end

test "fuzzy_filter supports a limit"
    import cli_fuzzy_match to M
    expect length(M.fuzzy_filter("x", ["ax", "bx", "cx"], 2)) to be 2
    expect length(M.fuzzy_filter("x", ["ax", "bx", "cx"], {limit: 1})) to be 1
    expect length(M.fuzzy_filter("", ["a", "b"], 0)) to be 0
end

test "fuzzy_filter accepts records with a text field"
    import cli_fuzzy_match to M
    set filtered to M.fuzzy_filter("x", [{text: "ax"}, {value: "bx"}, {candidate: "zzz"}])
    expect length(filtered) to be 2
    expect filtered[0].candidate to be "ax"
    expect filtered[0].index to be 0
    expect filtered[1].candidate to be "bx"
    expect filtered[1].index to be 1
end

test "non-ASCII control and combining text never panics"
    import cli_fuzzy_match to M
    expect M.fuzzy_match("\u0000", "\u0000").matched to be yes
    expect M.fuzzy_match("e\u0301", "e\u0301").matched to be yes
    expect M.fuzzy_match("😀😁", "a😀b😁").matched to be yes
    expect M.fuzzy_match("👨‍👩‍👧‍👦", "x👨‍👩‍👧‍👦").matched to be yes
    expect M.match_positions("👨", "x👨‍👩‍👧‍👦") to be [1]
    expect M.match_positions("👨‍👩‍👧‍👦", "x👨‍👩‍👧‍👦")[0] to be 1
end

test "long candidates remain deterministic and bounded"
    import cli_fuzzy_match to M
    set long_text to ""
    set long_index to 0
    while long_index < 300
        set long_text to long_text + "a"
        set long_index to long_index + 1
    end
    set long_text to long_text + "b"
    set result to M.fuzzy_match("ab", long_text)
    expect result.matched to be yes
    expect length(result.positions) to be 2
    expect result.char_positions[1] to be 300
    expect M.fuzzy_match("ab", long_text).score to be result.score
end

test "invalid argument types raise catchable errors"
    import cli_fuzzy_match to M
    set match_caught to no
    set score_caught to no
    set positions_caught to no
    set filter_caught to no
    set item_caught to no
    set limit_caught to no
    try
        M.fuzzy_match(1, "abc")
    catch problem
        set match_caught to yes
    end
    try
        M.fuzzy_score("a", nothing)
    catch problem
        set score_caught to yes
    end
    try
        M.match_positions([], "abc")
    catch problem
        set positions_caught to yes
    end
    try
        M.fuzzy_filter("a", "not a list")
    catch problem
        set filter_caught to yes
    end
    try
        M.fuzzy_filter("a", [1, 2])
    catch problem
        set item_caught to yes
    end
    try
        M.fuzzy_filter("a", ["a"], {limit: -1})
    catch problem
        set limit_caught to yes
    end
    expect match_caught to be yes
    expect score_caught to be yes
    expect positions_caught to be yes
    expect filter_caught to be yes
    expect item_caught to be yes
    expect limit_caught to be yes
end

test "a failed call leaves the module usable"
    import cli_fuzzy_match to M
    set caught to no
    try
        M.fuzzy_match("a", 5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect M.fuzzy_match("fb", "foobar").matched to be yes
    expect M.fuzzy_score("", "abc") to be 0
    expect M.match_positions("é", "café") to be [3]
end
