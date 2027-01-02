test "char_ngrams extracts every overlapping character window"
    import ai_ngram to N
    expect N.char_ngrams("hello", 2) to be ["he", "el", "ll", "lo"]
    expect N.char_ngrams("hello", 3) to be ["hel", "ell", "llo"]
    expect N.char_ngrams("hello", 1) to be ["h", "e", "l", "l", "o"]
end

test "char_ngrams handles windows at and beyond the text length"
    import ai_ngram to N
    expect N.char_ngrams("abc", 3) to be ["abc"]
    expect N.char_ngrams("abc", 4) to be []
    expect N.char_ngrams("", 1) to be []
end

test "char_ngrams supports Unicode text and optional lowercasing"
    import ai_ngram to N
    expect N.char_ngrams("日本語", 2) to be ["日本", "本語"]
    expect N.char_ngrams("ABC", 2, {lowercase: yes}) to be ["ab", "bc"]
    expect N.char_ngrams("ABC", 2) to be ["AB", "BC"]
end

test "char_ngrams rejects bad text and bad window sizes"
    import ai_ngram to N
    set text_caught to no
    set zero_caught to no
    set fractional_caught to no
    set text_n_caught to no
    try
        N.char_ngrams(42, 2)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set text_caught to yes
        end
    end
    try
        N.char_ngrams("abc", 0)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set zero_caught to yes
        end
    end
    try
        N.char_ngrams("abc", 1.5)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set fractional_caught to yes
        end
    end
    try
        N.char_ngrams("abc", "two")
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set text_n_caught to yes
        end
    end
    expect text_caught to be yes
    expect zero_caught to be yes
    expect fractional_caught to be yes
    expect text_n_caught to be yes
end

test "word_ngrams extracts every overlapping word window"
    import ai_ngram to N
    expect N.word_ngrams("the quick brown fox", 2) to be ["the quick", "quick brown", "brown fox"]
    expect N.word_ngrams("the quick brown fox", 3) to be ["the quick brown", "quick brown fox"]
    expect N.word_ngrams("the quick brown fox", 1) to be ["the", "quick", "brown", "fox"]
end

test "word_ngrams collapses irregular whitespace and accepts token lists"
    import ai_ngram to N
    expect N.word_ngrams("  alpha \t beta\n gamma  ", 2) to be ["alpha beta", "beta gamma"]
    expect N.word_ngrams(["alpha", "beta", "gamma"], 2) to be ["alpha beta", "beta gamma"]
    expect N.word_ngrams([], 1) to be []
end

test "word_ngrams handles windows beyond the token count"
    import ai_ngram to N
    expect N.word_ngrams("one two", 2) to be ["one two"]
    expect N.word_ngrams("one two", 3) to be []
    expect N.word_ngrams("", 1) to be []
end

test "word_ngrams supports lowercasing and custom separators"
    import ai_ngram to N
    expect N.word_ngrams("Alpha BETA", 2, {lowercase: yes}) to be ["alpha beta"]
    expect N.word_ngrams("a b c", 2, {separator: "_"}) to be ["a_b", "b_c"]
end

test "word_ngrams rejects bad text, tokens, and window sizes"
    import ai_ngram to N
    set value_caught to no
    set token_caught to no
    set empty_token_caught to no
    set size_caught to no
    set fractional_caught to no
    try
        N.word_ngrams(7, 2)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set value_caught to yes
        end
    end
    try
        N.word_ngrams(["a", 7], 2)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError: tokens must be text") then
            set token_caught to yes
        end
    end
    try
        N.word_ngrams(["a", ""], 2)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError: tokens must not be empty") then
            set empty_token_caught to yes
        end
    end
    try
        N.word_ngrams("a b", -1)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set size_caught to yes
        end
    end
    try
        N.word_ngrams("a b", 1.25)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set fractional_caught to yes
        end
    end
    expect value_caught to be yes
    expect token_caught to be yes
    expect empty_token_caught to be yes
    expect size_caught to be yes
    expect fractional_caught to be yes
end

test "ngram_frequencies counts word unigrams in first-appearance order"
    import ai_ngram to N
    set counts to N.ngram_frequencies("a b a c a b", 1)
    expect keys(counts) to be ["~m1:1:61", "~m1:1:62", "~m1:1:63"]
    expect collections.field(counts, "~m1:1:61") to be 3
    expect collections.field(counts, "~m1:1:62") to be 2
    expect collections.field(counts, "~m1:1:63") to be 1
end

test "ngram_frequencies counts word bigrams in text"
    import ai_ngram to N
    set counts to N.ngram_frequencies("a b a b a", 2)
    expect keys(counts) to be ["~m2:1:61,1:62", "~m2:1:62,1:61"]
    expect collections.field(counts, "~m2:1:61,1:62") to be 2
    expect collections.field(counts, "~m2:1:62,1:61") to be 2
end

test "ngram_frequencies counts character ngrams when asked"
    import ai_ngram to N
    set counts to N.ngram_frequencies("banana", 2, "char")
    expect keys(counts) to be ["ba", "an", "na"]
    expect collections.field(counts, "ba") to be 1
    expect collections.field(counts, "an") to be 2
    expect collections.field(counts, "na") to be 2
end

test "ngram_frequencies counts precomputed ngram lists"
    import ai_ngram to N
    set counts to N.ngram_frequencies(["he", "el", "ll", "lo", "he"])
    expect keys(counts) to be ["~m1:2:6865", "~m1:2:656c", "~m1:2:6c6c", "~m1:2:6c6f"]
    expect collections.field(counts, "~m1:2:6865") to be 2
    expect collections.field(counts, "~m1:2:656c") to be 1
end

test "ngram_frequencies builds ngrams over token lists"
    import ai_ngram to N
    set counts to N.ngram_frequencies(["a", "b", "a", "b"], 2)
    expect keys(counts) to be ["~m2:1:61,1:62", "~m2:1:62,1:61"]
    expect collections.field(counts, "~m2:1:61,1:62") to be 2
    expect collections.field(counts, "~m2:1:62,1:61") to be 1
end

test "ngram_frequencies supports lowercase, separators, and empty input"
    import ai_ngram to N
    set counts to N.ngram_frequencies("A B A", 1, {lowercase: yes})
    expect keys(counts) to be ["~m1:1:61", "~m1:1:62"]
    expect collections.field(counts, "~m1:1:61") to be 2
    set joined to N.ngram_frequencies("a b c", 2, {separator: "+"})
    expect keys(joined) to be ["~m2:1:61,1:62", "~m2:1:62,1:63"]
    set empty to N.ngram_frequencies("", 1)
    expect length(keys(empty)) to be 0
    set empty_list to N.ngram_frequencies([], 1)
    expect length(keys(empty_list)) to be 0
end

test "ngram_frequencies rejects invalid input"
    import ai_ngram to N
    set value_caught to no
    set size_caught to no
    set separator_caught to no
    try
        N.ngram_frequencies(nothing, 1)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set value_caught to yes
        end
    end
    try
        N.ngram_frequencies("a b", 0)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set size_caught to yes
        end
    end
    try
        N.ngram_frequencies("a b", 2, {separator: 5})
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set separator_caught to yes
        end
    end
    expect value_caught to be yes
    expect size_caught to be yes
    expect separator_caught to be yes
end

test "a failed call leaves the module usable"
    import ai_ngram to N
    set caught to no
    try
        N.char_ngrams("abc", 0)
    catch error of Runtime failure
        if contains(failure.message, "ai_ngram: InvalidInputError:") then
            set caught to yes
        end
    end
    expect caught to be yes
    expect N.char_ngrams("abc", 2) to be ["ab", "bc"]
    expect N.word_ngrams("one two", 2) to be ["one two"]
end
