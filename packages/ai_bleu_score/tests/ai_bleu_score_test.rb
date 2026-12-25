test "ngram_counts counts unigrams in first-appearance order"
    import ai_bleu_score to B
    set counts to B.ngram_counts("the cat the cat", 1)
    expect keys(counts) to be ["the", "cat"]
    expect collections.field(counts, "the") to be 2
    expect collections.field(counts, "cat") to be 2
end

test "ngram_counts counts higher-order ngrams over text and tokens"
    import ai_bleu_score to B
    set bigrams to B.ngram_counts("the cat the cat", 2)
    expect keys(bigrams) to be ["__ai_bleu_ngram__3:the|3:cat|", "__ai_bleu_ngram__3:cat|3:the|"]
    expect collections.field(bigrams, "__ai_bleu_ngram__3:the|3:cat|") to be 2
    expect collections.field(bigrams, "__ai_bleu_ngram__3:cat|3:the|") to be 1
    set tokens to B.ngram_counts(["a", "b", "c", "a", "b", "c"], 3)
    expect keys(tokens) to be ["__ai_bleu_ngram__1:a|1:b|1:c|", "__ai_bleu_ngram__1:b|1:c|1:a|", "__ai_bleu_ngram__1:c|1:a|1:b|"]
    expect collections.field(tokens, "__ai_bleu_ngram__1:a|1:b|1:c|") to be 2
end

test "ngram_counts handles lowercase separators and short input"
    import ai_bleu_score to B
    set folded to B.ngram_counts("The Cat The Cat", 1, {lowercase: yes})
    expect keys(folded) to be ["the", "cat"]
    expect collections.field(folded, "cat") to be 2
    set joined to B.ngram_counts("a b c", 2, {separator: "_"})
    expect keys(joined) to be ["a_b", "b_c"]
    set short to B.ngram_counts("a b", 3)
    expect length(keys(short)) to be 0
    set empty to B.ngram_counts("", 1)
    expect length(keys(empty)) to be 0
end

test "modified_precision matches unigram bigram and trigram windows"
    import ai_bleu_score to B
    set candidate to "the cat sat on the mat"
    set reference to "the cat is on the mat"
    expect math.abs(B.modified_precision(candidate, reference, 1) - 0.8333333333333334) < 0.000000001 to be yes
    expect math.abs(B.modified_precision(candidate, reference, 2) - 0.6) < 0.000000001 to be yes
    expect math.abs(B.modified_precision(candidate, reference, 3) - 0.25) < 0.000000001 to be yes
    expect B.modified_precision(candidate, reference, 4) to be 0
end

test "modified_precision clips repeated ngrams against multiple references"
    import ai_bleu_score to B
    expect B.modified_precision("the the the the", ["the cat", "the the"], 1) to be 0.5
    expect math.abs(B.modified_precision("the the the the", [["the", "cat"], ["the", "the"]], 2) - 0.3333333333333333) < 0.000000001 to be yes
    expect B.modified_precision("a b c", "a b c", 1) to be 1
end

test "modified_precision returns zero for empty or too short candidates"
    import ai_bleu_score to B
    expect B.modified_precision("", "a b", 1) to be 0
    expect B.modified_precision("a", "a b", 2) to be 0
    expect B.modified_precision([], ["a", "b"], 1) to be 0
end

test "brevity_penalty follows the exponential length ratio rule"
    import ai_bleu_score to B
    expect B.brevity_penalty(5, 5) to be 1
    expect B.brevity_penalty(10, 5) to be 1
    expect math.abs(B.brevity_penalty(5, 10) - 0.36787944117144233) < 0.000000001 to be yes
    expect B.brevity_penalty(0, 0) to be 0
    expect math.abs(B.brevity_penalty("one two three four five", "one two three four five six seven eight nine ten") - 0.36787944117144233) < 0.000000001 to be yes
end

test "brevity_penalty uses the closest reference length and ties go short"
    import ai_bleu_score to B
    expect math.abs(B.brevity_penalty("a b c d", ["a b c d e", "a b c d e f"]) - 0.7788007830714049) < 0.000000001 to be yes
    expect B.brevity_penalty("a b c d", ["a b c d e", "a b c"]) to be 1
end

test "bleu_score is one for an exact match"
    import ai_bleu_score to B
    expect math.abs(B.bleu_score("the cat sat on the mat", "the cat sat on the mat") - 1) < 0.000000001 to be yes
    expect math.abs(B.bleu_score(["a", "b", "c", "d"], [["a", "b", "c", "d"]]) - 1) < 0.000000001 to be yes
    expect math.abs(B.sentence_bleu("a b c d", "a b c d") - 1) < 0.000000001 to be yes
end

test "bleu_score combines modified precisions and the brevity penalty"
    import ai_bleu_score to B
    expect math.abs(B.bleu_score("the cat sat on the mat", "the cat is on the mat", {max_n: 3}) - 0.5) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("the cat sat", "the cat is", {max_n: 1}) - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("a b c d", "a b c d e", {max_n: 4, weights: [1, 0, 0, 0]}) - 0.7788007830714049) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("a b c d", "a b c d e f g", {max_n: 4}) - 0.4723665527410147) < 0.000000001 to be yes
end

test "bleu_score accepts multiple references and custom weights"
    import ai_bleu_score to B
    expect math.abs(B.bleu_score("the cat sat", ["the cat sat", "a cat sat"], {max_n: 3}) - 1) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("the cat sat on the mat", "the cat is on the mat", {max_n: 3, weights: [1, 0, 0]}) - 0.8333333333333334) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("the cat sat on the mat", "the cat is on the mat", {max_n: 3, weights: "0.5,0.25,0.25"}) - 0.5681096832337498) < 0.000000001 to be yes
end

test "bleu_score ignores orders whose weight is zero"
    import ai_bleu_score to B
    expect math.abs(B.bleu_score("a b c", "a b c", {max_n: 4, weights: [1, 0, 0, 0]}) - 1) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("the cat sat on the mat", "the cat is on the mat", {max_n: 4, weights: [1, 0, 0, 0]}) - 0.8333333333333334) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("a b c", "a b c", {max_n: 3, weights: [0.5, 0.5, 0]}) - 1) < 0.000000001 to be yes
    expect B.bleu_score("a b", "x y", {max_n: 2, weights: [1, 0]}) to be 0
end

test "bleu_score supports documented option aliases"
    import ai_bleu_score to B
    expect math.abs(B.bleu_score("a b c d", "a b c d", {max_order: 4}) - 1) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("the cat sat", "the cat is", {n: 1}) - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("the cat sat on the mat", "the cat is on the mat", {max_n: 3, weight: [1, 0, 0]}) - 0.8333333333333334) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("a b c", "a b c", {smooth: "add_one"}) - 1) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("A B C D", "a b c d", {lower: yes}) - 1) < 0.000000001 to be yes
end

test "bleu_score and ngram_counts honor documented defaults"
    import ai_bleu_score to B
    set counts to B.ngram_counts("the cat the cat")
    expect keys(counts) to be ["the", "cat"]
    expect collections.field(counts, "the") to be 2
    expect collections.field(counts, "cat") to be 2
    expect math.abs(B.bleu_score("a b c d", "a b c d") - 1) < 0.000000001 to be yes
    expect math.abs(B.bleu_score("the cat sat", "the cat is", {max_n: 1}) - B.bleu_score("the cat sat", "the cat is", {n: 1})) < 0.000000001 to be yes
end

test "bleu_score parses comma-separated weights containing spaces"
    import ai_bleu_score to B
    expect math.abs(B.bleu_score("the cat sat on the mat", "the cat is on the mat", {max_n: 3, weights: "0.5, 0.25, 0.25"}) - 0.5681096832337498) < 0.000000001 to be yes
end

test "bleu_score supports smoothing modes"
    import ai_bleu_score to B
    expect B.bleu_score("a b c", "a b c") to be 0
    expect math.abs(B.bleu_score("a b c", "a b c", {smoothing: "add_one"}) - 1) < 0.000000001 to be yes
    set floor_score to B.bleu_score("a b c d", "a b c x", {max_n: 4, smoothing: "floor"})
    expect floor_score > 0 to be yes
    expect floor_score < 0.01 to be yes
end

test "bleu_score returns zero for an empty candidate"
    import ai_bleu_score to B
    expect B.bleu_score("", "a b c d") to be 0
    expect B.bleu_score([], ["a", "b", "c", "d"]) to be 0
end

test "ngram_counts rejects bad values and orders"
    import ai_bleu_score to B
    set text_caught to no
    set order_caught to no
    set fractional_caught to no
    try
        B.ngram_counts(42, 1)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set text_caught to yes
    end
    try
        B.ngram_counts("a b", 0)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set order_caught to yes
    end
    try
        B.ngram_counts("a b", 1.5)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set fractional_caught to yes
    end
    expect text_caught to be yes
    expect order_caught to be yes
    expect fractional_caught to be yes
end

test "modified_precision rejects malformed candidates references and orders"
    import ai_bleu_score to B
    set candidate_caught to no
    set empty_caught to no
    set order_caught to no
    set mixed_caught to no
    try
        B.modified_precision(42, "a b", 1)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set candidate_caught to yes
    end
    try
        B.modified_precision("a b", [], 1)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set empty_caught to yes
    end
    try
        B.modified_precision("a b", "a b", 0)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set order_caught to yes
    end
    try
        B.modified_precision("a b", ["a", ["b"]], 1)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set mixed_caught to yes
    end
    expect candidate_caught to be yes
    expect empty_caught to be yes
    expect order_caught to be yes
    expect mixed_caught to be yes
end

test "brevity_penalty rejects negative lengths"
    import ai_bleu_score to B
    set caught to no
    try
        B.brevity_penalty(-1, 2)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set caught to yes
    end
    expect caught to be yes
end

test "bleu_score rejects bad options weights and smoothing"
    import ai_bleu_score to B
    set options_caught to no
    set order_caught to no
    set weights_caught to no
    set negative_caught to no
    set smoothing_caught to no
    try
        B.bleu_score("a b", "a b", 5)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set options_caught to yes
    end
    try
        B.bleu_score("a b", "a b", {max_n: 0})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set order_caught to yes
    end
    try
        B.bleu_score("a b", "a b", {max_n: 2, weights: [1]})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set weights_caught to yes
    end
    try
        B.bleu_score("a b", "a b", {max_n: 2, weights: [1, -1]})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set negative_caught to yes
    end
    try
        B.bleu_score("a b", "a b", {max_n: 2, smoothing: "bogus"})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set smoothing_caught to yes
    end
    expect options_caught to be yes
    expect order_caught to be yes
    expect weights_caught to be yes
    expect negative_caught to be yes
    expect smoothing_caught to be yes
end

test "bleu_score rejects malformed references and candidates"
    import ai_bleu_score to B
    set empty_refs to no
    set mixed_refs to no
    set bad_candidate to no
    try
        B.bleu_score("a b", [], {max_n: 2})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set empty_refs to yes
    end
    try
        B.bleu_score("a b", ["a b", ["a", "b"]], {max_n: 2})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set mixed_refs to yes
    end
    try
        B.bleu_score(["a", 1], "a b", {max_n: 2})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set bad_candidate to yes
    end
    expect empty_refs to be yes
    expect mixed_refs to be yes
    expect bad_candidate to be yes
end

test "brevity_penalty rejects malformed references and candidates"
    import ai_bleu_score to B
    set empty_refs to no
    set mixed_refs to no
    set bad_candidate to no
    set negative_ref to no
    try
        B.brevity_penalty("a b", [], {})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set empty_refs to yes
    end
    try
        B.brevity_penalty("a b", ["a b", ["a", "b"]], {})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set mixed_refs to yes
    end
    try
        B.brevity_penalty(["a", 1], "a b", {})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set bad_candidate to yes
    end
    try
        B.brevity_penalty(2, -1)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set negative_ref to yes
    end
    expect empty_refs to be yes
    expect mixed_refs to be yes
    expect bad_candidate to be yes
    expect negative_ref to be yes
end

test "bleu_score rejects non-positive total weights"
    import ai_bleu_score to B
    set zero_caught to no
    try
        B.bleu_score("a b", "a b", {max_n: 2, weights: [0, 0]})
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set zero_caught to yes
    end
    expect zero_caught to be yes
end

test "a failed call leaves the module usable"
    import ai_bleu_score to B
    set caught to no
    try
        B.modified_precision("a b", [], 1)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "ai_bleu_score:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect math.abs(B.bleu_score("a b c d", "a b c d") - 1) < 0.000000001 to be yes
    expect B.modified_precision("a b", "a b", 1) to be 1
end
