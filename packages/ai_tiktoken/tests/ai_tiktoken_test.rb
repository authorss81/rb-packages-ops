test "split_pattern uses the tiktoken pre-tokenization pattern"
    import ai_tiktoken to T
    expect T.split_pattern("hello world") to be ["hello", " world"]
    expect T.split_pattern("don't stop") to be ["don", "'t", " stop"]
    expect T.split_pattern("abc123!?") to be ["abc", "123", "!?"]
    expect T.split_pattern("日本語 test") to be ["日本語", " test"]
end

test "split_pattern supports literal and whitespace delimiters"
    import ai_tiktoken to T
    expect T.split_pattern("a,b,c", ",") to be ["a", "b", "c"]
    expect T.split_pattern("a,b,,c", ",") to be ["a", "b", "", "c"]
    expect T.split_pattern("  a  b  ", "\\s+") to be ["a", "b"]
    expect T.split_pattern(" a  b ", "[ ]+") to be ["a", "b"]
    expect T.split_pattern("", "\\s+") to be []
    expect T.split_pattern("ab", "") to be ["a", "b"]
end

test "split_pattern supports explicit match and split modes"
    import ai_tiktoken to T
    expect T.split_pattern("a1b22c333", "[0-9]+", {mode: "match"}) to be ["1", "22", "333"]
    expect T.split_pattern("a1b22c333", "[0-9]+", {mode: "split"}) to be ["a", "b", "c"]
    expect T.split_pattern("a1b2", ["[0-9]+", "[a-z]+"], {mode: "match"}) to be ["a", "1", "b", "2"]
    expect T.split_pattern("hello world", {mode: "match"}) to be ["hello", " world"]
end

test "encode_bpe applies the lowest ranked merge repeatedly"
    import ai_tiktoken to T
    set vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
    set merges to [["a", "b"], ["b", "c"], ["ab", "c"]]
    expect T.encode_bpe("abc", vocab, merges) to be [5]
    expect T.encode_bpe("ab", vocab, merges) to be [3]
    expect T.encode_bpe("cab", vocab, merges) to be [2, 3]
    expect T.encode_bpe("abcabc", vocab, merges) to be [5, 5]
    expect T.decode_bpe([5, 5], vocab) to be "abcabc"
    expect T.count_tokens("abcabc", vocab, merges) to be 2
end

test "encode_bpe can merge a newly formed lower ranked pair"
    import ai_tiktoken to T
    set vocab to {a: 0, b: 1, c: 2, ab: 3, abc: 5}
    set merges to [["ab", "c"], ["a", "b"]]
    expect T.encode_bpe("abc", vocab, merges) to be [5]
    expect T.decode_bpe([5], vocab) to be "abc"
end

test "encode_bpe accepts merge pairs strings records and lists"
    import ai_tiktoken to T
    set vocab to ["a", "b", "c", "ab", "bc", "abc"]
    expect T.encode_bpe("abc", vocab, [["a", "b"], ["b", "c"], ["ab", "c"]]) to be [5]
    expect T.encode_bpe("abc", vocab, ["a b", "b c", "ab c"]) to be [5]
    set record_merges to collections.namedtuple(["a b", "b c", "ab c"], [0, 1, 2])
    expect T.encode_bpe("abc", vocab, record_merges) to be [5]
    expect T.encode_bpe("abc", vocab, [{first: "a", second: "b"}, {first: "b", second: "c"}, {first: "ab", second: "c"}]) to be [5]
end

test "encode_bpe and decode_bpe accept several vocabulary shapes"
    import ai_tiktoken to T
    set merges to [["a", "b"], ["b", "c"], ["ab", "c"]]
    set text_vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
    set id_vocab to collections.namedtuple(["0", "1", "2", "3", "4", "5"], ["a", "b", "c", "ab", "bc", "abc"])
    set list_vocab to ["a", "b", "c", "ab", "bc", "abc"]
    set entry_vocab to [{token: "a", id: 0}, {token: "b", id: 1}, {token: "c", id: 2}, {token: "ab", id: 3}, {token: "bc", id: 4}, {token: "abc", id: 5}]
    set pair_vocab to [["a", 0], ["b", 1], ["c", 2], ["ab", 3], ["bc", 4], ["abc", 5]]
    set text_id_vocab to collections.namedtuple(["a", "b", "c", "ab", "bc", "abc"], ["0", "1", "2", "3", "4", "5"])
    expect T.encode_bpe("abc", text_vocab, merges) to be [5]
    expect T.encode_bpe("abc", id_vocab, merges) to be [5]
    expect T.encode_bpe("abc", list_vocab, merges) to be [5]
    expect T.encode_bpe("abc", entry_vocab, merges) to be [5]
    expect T.encode_bpe("abc", pair_vocab, merges) to be [5]
    expect T.encode_bpe("abc", text_id_vocab, merges) to be [5]
    expect T.decode_bpe([5], id_vocab) to be "abc"
    expect T.decode_bpe([5], list_vocab) to be "abc"
    expect T.decode_bpe([5], entry_vocab) to be "abc"
    expect T.decode_bpe([5], pair_vocab) to be "abc"
    expect T.decode_bpe([5], text_id_vocab) to be "abc"
end

test "decode_bpe accepts token text as well as token ids"
    import ai_tiktoken to T
    set vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
    expect T.decode_bpe(["abc"], vocab) to be "abc"
    expect T.decode_bpe(["a", "bc"], vocab) to be "abc"
    expect T.decode_bpe([5, "abc"], vocab) to be "abcabc"
end

test "the default vocabulary is byte level and reversible"
    import ai_tiktoken to T
    expect T.encode_bpe("hello") to be [104, 101, 108, 108, 111]
    expect T.decode_bpe([104, 101, 108, 108, 111]) to be "hello"
    expect T.count_tokens("hello") to be 5
    expect T.encode_bpe("") to be []
    expect T.decode_bpe([]) to be ""
    expect T.decode_bpe(["hello"]) to be "hello"
end

test "byte level round trips preserve Unicode and whitespace"
    import ai_tiktoken to T
    expect T.decode_bpe(T.encode_bpe("héllo")) to be "héllo"
    expect T.decode_bpe(T.encode_bpe("日本語")) to be "日本語"
    expect T.decode_bpe(T.encode_bpe("line\nbreak")) to be "line\nbreak"
    expect T.decode_bpe(T.encode_bpe("emoji 😀")) to be "emoji 😀"
    expect T.count_tokens("日本語") to be length(bytes.from_text("日本語"))
end

test "encode_bpe honors split and pattern options"
    import ai_tiktoken to T
    set vocab to collections.namedtuple(["a", "b", " ", "a ", "a b"], [0, 1, 2, 3, 4])
    set merges to [["a", " "], ["a ", "b"]]
    expect T.encode_bpe("a b", vocab, merges, {split: no}) to be [4]
    expect T.encode_bpe("a b", vocab, merges) to be [0, 2, 1]
    expect T.split_pattern("a b", "\\s+") to be ["a", "b"]
end

test "count_tokens accepts an existing token list"
    import ai_tiktoken to T
    expect T.count_tokens([1, 2, 3, 4]) to be 4
    expect T.count_tokens([]) to be 0
end

test "invalid vocabularies merges and tokens raise catchable errors"
    import ai_tiktoken to T
    set unknown_token to no
    set unknown_id to no
    set bad_vocab to no
    set bad_merges to no
    set bad_pair to no
    set bad_pattern to no
    set bad_text to no
    set bad_token to no
    try
        T.encode_bpe("b", {a: 0}, [])
    catch problem
        set unknown_token to yes
    end
    try
        T.decode_bpe([9], {a: 0})
    catch problem
        set unknown_id to yes
    end
    try
        T.encode_bpe("a", 5, [])
    catch problem
        set bad_vocab to yes
    end
    try
        T.encode_bpe("a", {a: 0}, 5)
    catch problem
        set bad_merges to yes
    end
    try
        T.encode_bpe("a", {a: 0}, [["a"]])
    catch problem
        set bad_pair to yes
    end
    try
        T.split_pattern("abc", "[")
    catch problem
        set bad_pattern to yes
    end
    try
        T.split_pattern(5)
    catch problem
        set bad_text to yes
    end
    try
        T.decode_bpe([yes], {a: 0})
    catch problem
        set bad_token to yes
    end
    expect unknown_token to be yes
    expect unknown_id to be yes
    expect bad_vocab to be yes
    expect bad_merges to be yes
    expect bad_pair to be yes
    expect bad_pattern to be yes
    expect bad_text to be yes
    expect bad_token to be yes
end

test "a failed call leaves the module usable"
    import ai_tiktoken to T
    set caught to no
    try
        T.encode_bpe("b", {a: 0}, [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect T.encode_bpe("hello") to be [104, 101, 108, 108, 111]
    expect T.split_pattern("hello world") to be ["hello", " world"]
    set vocab to {a: 0, b: 1, ab: 2}
    expect T.encode_bpe("ab", vocab, [["a", "b"]]) to be [2]
end

test "split_pattern follows GPT-2 whitespace splitting"
    import ai_tiktoken to T
    expect T.split_pattern("a   b") to be ["a", "  ", " b"]
    expect T.split_pattern("a\n\nb") to be ["a", "\n", "\n", "b"]
    expect T.split_pattern("  leading") to be [" ", " leading"]
    expect T.split_pattern("trailing   ") to be ["trailing", "   "]
    expect T.split_pattern("   ") to be ["   "]
    expect T.split_pattern("a \n\t b") to be ["a", " \n\t", " b"]
    expect T.split_pattern("a  \tb") to be ["a", "  ", "\t", "b"]
    expect T.split_pattern("a  's") to be ["a", " ", " '", "s"]
    expect T.split_pattern("a   't") to be ["a", "  ", " '", "t"]
    set vocab to collections.namedtuple(["a", " ", "b", "  ", " b"], [0, 1, 2, 3, 4])
    set merges to [[" ", " "], [" ", "b"]]
    expect T.encode_bpe("a   b", vocab, merges) to be [0, 3, 4]
end

test "decode_bpe replaces incomplete and invalid UTF-8"
    import ai_tiktoken to T
    expect T.decode_bpe([195]) to be "\uFFFD"
    expect T.decode_bpe([240, 159, 152]) to be "\uFFFD"
    expect T.decode_bpe([226, 130]) to be "\uFFFD"
    expect T.decode_bpe([195, 169]) to be "é"
    expect T.decode_bpe([226, 130, 172]) to be "€"
    expect T.decode_bpe([240, 159, 152, 128]) to be "😀"
    expect T.decode_bpe([195, 169, 128]) to be "é\uFFFD"
    expect T.decode_bpe([195, 195, 169]) to be "\uFFFDé"
    expect T.decode_bpe([255]) to be "\uFFFD"
    expect T.decode_bpe([128]) to be "\uFFFD"
end

test "duplicate and empty tokens keep the last mapping"
    import ai_tiktoken to T
    set vocab to ["", "a", "a", "b"]
    expect T.encode_bpe("a", vocab, [], {split: no, byte_level: no}) to be [2]
    expect T.decode_bpe([2], vocab) to be "a"
    expect T.decode_bpe([0], vocab) to be ""
    set merge_vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4}
    set duplicate_merges to [["a", "b"], ["b", "c"], ["a", "b"]]
    expect T.encode_bpe("abc", merge_vocab, duplicate_merges, {split: no}) to be [3, 2]
end

test "large vocabularies and merge tables encode and decode through real lookups"
    import ai_tiktoken to T
    set size to 10000
    set vocab to []
    set merges to []
    set b to 0
    while b < 256
        append("vocab", T.decode_bpe([b], nothing, {byte_level: no}))
        set b to b + 1
    end
    set i to 0
    while i < size
        append("vocab", "token" + to_text(i))
        if i > 0 then
            append("merges", ["token" + to_text(i - 1), "token" + to_text(i)])
        end
        set i to i + 1
    end
    append("vocab", "hi")
    append("merges", ["h", "i"])
    set hi_id to length(vocab) - 1
    expect T.encode_bpe("", vocab, merges) to be []
    expect T.count_tokens("", vocab, merges) to be 0
    expect T.encode_bpe("hi", vocab, merges) to be [hi_id]
    expect T.count_tokens("hi", vocab, merges) to be 1
    expect T.decode_bpe([hi_id], vocab) to be "hi"
    expect T.decode_bpe(T.encode_bpe("hi", vocab, merges), vocab) to be "hi"
    expect T.decode_bpe([256 + size - 1], vocab) to be "token" + to_text(size - 1)
end

test "split_pattern handles empty whitespace unicode and contraction edges"
    import ai_tiktoken to T
    expect T.split_pattern("") to be []
    expect T.split_pattern(" \t\n ") to be [" \t\n "]
    expect T.split_pattern("a\u00a0b") to be ["a", "\u00a0", "b"]
    expect T.split_pattern("😀a") to be ["😀", "a"]
    expect T.split_pattern("e\u0301x") to be ["e", "\u0301", "x"]
    expect T.split_pattern("it's we're they've I'm you'll he'd") to be ["it", "'s", " we", "'re", " they", "'ve", " I", "'m", " you", "'ll", " he", "'d"]
    expect T.split_pattern("don't") to be ["don", "'t"]
    expect T.split_pattern("'s") to be ["'s"]
end

test "split_pattern honors explicit modes aliases and escaped literal delimiters"
    import ai_tiktoken to T
    expect T.split_pattern("a1b22c333", "[0-9]+", {mode: "delimiter"}) to be ["a", "b", "c"]
    expect T.split_pattern("a1b22c333", "[0-9]+", {mode: "separator"}) to be ["a", "b", "c"]
    expect T.split_pattern("a1b22c333", "[0-9]+", {by: "findall"}) to be ["1", "22", "333"]
    expect T.split_pattern("a1b22c333", "[0-9]+", {mode: "tokens"}) to be ["1", "22", "333"]
    expect T.split_pattern("a.b.c", "\\.", {mode: "split"}) to be ["a", "b", "c"]
    expect T.split_pattern("a.b.c", "\\.", {mode: "match"}) to be [".", "."]
end

test "encode_bpe supports empty patterns pattern lists and text patterns"
    import ai_tiktoken to T
    expect T.encode_bpe("abc", {a: 0, b: 1, c: 2}, [], {pattern: ""}) to be [0, 1, 2]
    set mixed_vocab to collections.namedtuple(["a", "b", "1", "2"], [0, 1, 2, 3])
    expect T.encode_bpe("a1b2", mixed_vocab, [], {pattern: ["[0-9]+", "[a-z]+"]}) to be [0, 2, 1, 3]
    expect T.encode_bpe("a1b2", mixed_vocab, [], "[0-9]+|[a-z]+") to be [0, 2, 1, 3]
    expect T.encode_bpe("a1b2", mixed_vocab, [], {token_pattern: ["[a-z]+", "[0-9]+"]}) to be [0, 2, 1, 3]
end

test "malformed options and patterns raise catchable errors"
    import ai_tiktoken to T
    set bad_encode_options to no
    set bad_decode_options to no
    set bad_count_options to no
    set bad_split_options to no
    set bad_mode to no
    set bad_by to no
    set bad_pattern to no
    set bad_pattern_entry to no
    try
        T.encode_bpe("a", {a: 0}, [], 5)
    catch problem
        set bad_encode_options to yes
    end
    try
        T.decode_bpe([0], {a: 0}, 5)
    catch problem
        set bad_decode_options to yes
    end
    try
        T.count_tokens([1, 2], nothing, nothing, 5)
    catch problem
        set bad_count_options to yes
    end
    try
        T.split_pattern("abc", nothing, 5)
    catch problem
        set bad_split_options to yes
    end
    try
        T.split_pattern("abc", {mode: 5})
    catch problem
        set bad_mode to yes
    end
    try
        T.split_pattern("abc", {by: no})
    catch problem
        set bad_by to yes
    end
    try
        T.encode_bpe("a", {a: 0}, [], {pattern: 5})
    catch problem
        set bad_pattern to yes
    end
    try
        T.encode_bpe("a", {a: 0}, [], {pattern: [5]})
    catch problem
        set bad_pattern_entry to yes
    end
    expect bad_encode_options to be yes
    expect bad_decode_options to be yes
    expect bad_count_options to be yes
    expect bad_split_options to be yes
    expect bad_mode to be yes
    expect bad_by to be yes
    expect bad_pattern to be yes
    expect bad_pattern_entry to be yes
end

test "vocabulary and merge validation rejects bad ids and pair keys"
    import ai_tiktoken to T
    set negative_id to no
    set fractional_id to no
    set text_id to no
    set mixed_values to no
    set negative_rank to no
    set bad_merge_key to no
    set no_vocab_token to no
    try
        T.encode_bpe("a", {a: -1}, [])
    catch problem
        set negative_id to yes
    end
    try
        T.encode_bpe("a", {a: 1.5}, [])
    catch problem
        set fractional_id to yes
    end
    try
        T.encode_bpe("a", {a: "not-an-id"}, [])
    catch problem
        set text_id to yes
    end
    try
        T.encode_bpe("a", {a: 1, b: "x"}, [])
    catch problem
        set mixed_values to yes
    end
    try
        T.encode_bpe("ab", {a: 0, b: 1, ab: 2}, collections.namedtuple(["a b"], [-1]))
    catch problem
        set negative_rank to yes
    end
    try
        T.encode_bpe("ab", {a: 0, b: 1, ab: 2}, collections.namedtuple(["ab"], [0]))
    catch problem
        set bad_merge_key to yes
    end
    try
        T.encode_bpe("z", {a: 0}, [])
    catch problem
        set no_vocab_token to yes
    end
    expect negative_id to be yes
    expect fractional_id to be yes
    expect text_id to be yes
    expect mixed_values to be yes
    expect negative_rank to be yes
    expect bad_merge_key to be yes
    expect no_vocab_token to be yes
end

test "vocabularies support unusual token text empty tokens and duplicate ids"
    import ai_tiktoken to T
    set weird_vocab to collections.namedtuple(["a", " ", "b", "a b", "a\tb", "", "é"], [0, 1, 2, 3, 4, 5, 6])
    expect T.encode_bpe("a b", weird_vocab, [["a", " "], ["a ", "b"]], {split: no, byte_level: no}) to be [3]
    expect T.encode_bpe("a\tb", weird_vocab, [["a", "\t"], ["a\t", "b"]], {split: no, byte_level: no}) to be [4]
    expect T.decode_bpe([3], weird_vocab, {byte_level: no}) to be "a b"
    expect T.decode_bpe([4], weird_vocab, {byte_level: no}) to be "a\tb"
    expect T.decode_bpe([5], weird_vocab, {byte_level: no}) to be ""
    expect T.decode_bpe([6], weird_vocab, {byte_level: no}) to be "é"
    set duplicate_id_vocab to [["a", 0], ["b", 0], ["c", 1]]
    expect T.decode_bpe([0], duplicate_id_vocab, {byte_level: no}) to be "b"
    expect T.decode_bpe([1], duplicate_id_vocab, {byte_level: no}) to be "c"
end

test "merge specifications accept space tab and NUL separated pair keys"
    import ai_tiktoken to T
    set vocab to {a: 0, b: 1, ab: 2}
    set space_merges to collections.namedtuple(["a b"], [0])
    set tab_merges to collections.namedtuple(["a\tb"], [0])
    set nul_merges to collections.namedtuple(["a\u0000b"], [0])
    expect T.encode_bpe("ab", vocab, space_merges, {split: no, byte_level: no}) to be [2]
    expect T.encode_bpe("ab", vocab, tab_merges, {split: no, byte_level: no}) to be [2]
    expect T.encode_bpe("ab", vocab, nul_merges, {split: no, byte_level: no}) to be [2]
    expect T.encode_bpe("ab", vocab, [{first: "a", left: "ignored", second: "b"}], {split: no, byte_level: no}) to be [2]
end

test "decode_bpe handles invalid UTF-8 boundaries empty tokens and join mode"
    import ai_tiktoken to T
    expect T.decode_bpe([0, 65, 255]) to be "\u0000A\uFFFD"
    expect T.decode_bpe([237, 191, 191]) to be "\uFFFD\uFFFD\uFFFD"
    expect T.decode_bpe([246, 128, 128, 128]) to be "\uFFFD\uFFFD\uFFFD\uFFFD"
    expect T.decode_bpe([226, 130, 172, 195]) to be "€\uFFFD"
    expect T.decode_bpe([""]) to be ""
    expect T.decode_bpe(["", "a", ""]) to be "a"
    expect T.decode_bpe(["a", "b"], nothing, {byte_level: no}) to be "ab"
end

test "pair keys remain distinct when tokens contain NUL bytes"
    import ai_tiktoken to T
    set first to T._tk_pair_key("a\u0000b", "c")
    set second to T._tk_pair_key("a", "b\u0000c")
    expect first is not second to be yes
    set ranks to T._tk_merge_ranks([["a\u0000b", "c"], ["a", "b\u0000c"]])
    expect T._tk_lookup(ranks, first) to be 0
    expect T._tk_lookup(ranks, second) to be 1
end

test "byte level detection accepts full pair and record vocabularies"
    import ai_tiktoken to T
    set pairs to []
    set records to []
    set b to 0
    while b < 256
        set token to T.decode_bpe([b], nothing, {byte_level: no})
        append("pairs", [token, b])
        append("records", {token: token, id: b})
        set b to b + 1
    end
    expect T.encode_bpe(" ", pairs, [], {split: no}) to be [32]
    expect T.decode_bpe([32], pairs) to be " "
    expect T.encode_bpe(" ", records, [], {split: no}) to be [32]
    expect T.decode_bpe([32], records) to be " "
end

test "merge pair keys with more than two components are refused"
    import ai_tiktoken to T
    set spaced to no
    set tabbed to no
    set padded to no
    try
        T.encode_bpe("ab", {a: 0, b: 1, ab: 2}, collections.namedtuple(["a b c"], [0]), {split: no, byte_level: no})
    catch problem
        set spaced to yes
    end
    try
        T.encode_bpe("ab", {a: 0, b: 1, ab: 2}, collections.namedtuple(["a\tb\tc"], [0]), {split: no, byte_level: no})
    catch problem
        set tabbed to yes
    end
    try
        T.encode_bpe("ab", {a: 0, b: 1, ab: 2}, collections.namedtuple(["a\u0000b\u0000c"], [0]), {split: no, byte_level: no})
    catch problem
        set padded to yes
    end
    expect spaced to be yes
    expect tabbed to be yes
    expect padded to be yes
end

test "lossy decode handles large invalid byte runs"
    import ai_tiktoken to T
    set ids to []
    set i to 0
    while i < 20000
        append("ids", 255)
        set i to i + 1
    end
    set out to T.decode_bpe(ids)
    expect text.count(out, "\uFFFD") to be 20000
end

test "oversized inputs are refused with a catchable error"
    import ai_tiktoken to T
    set parts to []
    set unit to ""
    set i to 0
    while i < 1000
        set unit to unit + "a"
        set i to i + 1
    end
    set i to 0
    while i < 1001
        append("parts", unit)
        set i to i + 1
    end
    set body to join(parts, "")
    set caught to no
    try
        T.split_pattern(body)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set bad_encode to no
    try
        T.encode_bpe(body)
    catch problem
        set bad_encode to yes
    end
    expect bad_encode to be yes
    set bad_decode_text to no
    try
        T.decode_bpe(body, nothing, {byte_level: no})
    catch problem
        set bad_decode_text to yes
    end
    expect bad_decode_text to be yes
    set huge_tokens to []
    set j to 0
    while j < 250001
        append("huge_tokens", 0)
        set j to j + 1
    end
    set bad_decode_list to no
    try
        T.decode_bpe(huge_tokens, nothing, {byte_level: no})
    catch problem
        set bad_decode_list to yes
    end
    expect bad_decode_list to be yes
    set bad_count_list to no
    try
        T.count_tokens(huge_tokens, nothing, [])
    catch problem
        set bad_count_list to yes
    end
    expect bad_count_list to be yes
    set long_pattern to ""
    set k to 0
    while k < 1025
        set long_pattern to long_pattern + "a"
        set k to k + 1
    end
    set bad_pattern to no
    try
        T.split_pattern("aaa", long_pattern)
    catch problem
        set bad_pattern to yes
    end
    expect bad_pattern to be yes
    set bad_encode_pattern to no
    try
        T.encode_bpe("a", nothing, [], {pattern: long_pattern})
    catch problem
        set bad_encode_pattern to yes
    end
    expect bad_encode_pattern to be yes
    set bad_count_pattern to no
    try
        T.count_tokens([1], nothing, [], {pattern: long_pattern})
    catch problem
        set bad_count_pattern to yes
    end
    expect bad_count_pattern to be yes
    expect T.encode_bpe("hello") to be [104, 101, 108, 108, 111]
end

test "count_tokens handles whitespace unicode and mixed token lists"
    import ai_tiktoken to T
    expect T.count_tokens("\n") to be 1
    expect T.count_tokens("\t \n") to be 3
    expect T.count_tokens("😀") to be 4
    expect T.count_tokens(["a", "b", 3]) to be 3
    expect T.count_tokens([], nothing, nothing, {split: no}) to be 0
    set vocab to {a: 0, b: 1, ab: 2}
    expect T.count_tokens("abab", vocab, [["a", "b"]], {split: no, byte_level: no}) to be 2
end

test "stress long text round trips preserve content and counts"
    import ai_tiktoken to T
    set unit to "The quick brown fox jumps over the lazy dog. "
    set parts to []
    set i to 0
    while i < 120
        append("parts", unit)
        set i to i + 1
    end
    set body to join(parts, "")
    set ids to T.encode_bpe(body)
    expect length(ids) to be 5400
    expect ids[0] to be 84
    expect ids[length(ids) - 1] to be 32
    expect T.decode_bpe(ids) to be body
    expect T.count_tokens(body) to be 5400
    set pieces to T.split_pattern(body)
    expect pieces[0] to be "The"
    expect pieces[length(pieces) - 1] to be " "
    expect join(pieces, "") to be body
    expect length(pieces) > 100 to be yes
end

test "stress long merge chains apply iteratively"
    import ai_tiktoken to T
    set vocab to ["a", "b"]
    set merges to []
    set current to "a"
    set i to 0
    while i < 1000
        set next to current + "b"
        append("vocab", next)
        append("merges", [current, "b"])
        set current to next
        set i to i + 1
    end
    set ids to T.encode_bpe(current, vocab, merges, {split: no, byte_level: no})
    expect ids to be [length(vocab) - 1]
    expect T.decode_bpe(ids, vocab, {byte_level: no}) to be current
end

test "hardened validation leaves the module usable after failures"
    import ai_tiktoken to T
    set caught to no
    try
        T.encode_bpe("abc", {a: 0}, [], {pattern: 5})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect T.encode_bpe("hello") to be [104, 101, 108, 108, 111]
    expect T.decode_bpe(T.encode_bpe("héllo 😀")) to be "héllo 😀"
    expect T.split_pattern("hello world") to be ["hello", " world"]
end
