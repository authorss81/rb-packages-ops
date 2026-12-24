test "tokenize splits deterministically on unicode whitespace"
    import ai_rouge_score to R
    expect R.tokenize("  the   cat\tsat\non  the mat  ") to be ["the", "cat", "sat", "on", "the", "mat"]
    expect R.tokenize("") to be []
    expect R.tokenize(" \t\n ") to be []
end

test "tokenize accepts token lists and trims empty entries"
    import ai_rouge_score to R
    expect R.tokenize(["  The ", "CAT", "", "  "]) to be ["The", "CAT"]
    expect R.tokenize(["  The ", "CAT", "", "  "], {lowercase: yes}) to be ["the", "cat"]
    expect R.tokenize(["Héllo", "世界", "Über"]) to be ["Héllo", "世界", "Über"]
    expect R.tokenize(["Héllo", "世界", "Über"], {lower: yes}) to be ["héllo", "世界", "über"]
end

test "tokenize preserves case unless lowercasing is enabled"
    import ai_rouge_score to R
    expect R.tokenize("The CAT") to be ["The", "CAT"]
    expect R.tokenize("The CAT", {lowercase: yes}) to be ["the", "cat"]
    expect R.tokenize("The CAT", {casefold: yes}) to be ["the", "cat"]
end

test "lcs_length handles identical disjoint empty and reordered token lists"
    import ai_rouge_score to R
    expect R.lcs_length(["a", "b", "c"], ["a", "b", "c"]) to be 3
    expect R.lcs_length(["a", "b"], ["c", "d"]) to be 0
    expect R.lcs_length([], ["a", "b"]) to be 0
    expect R.lcs_length(["a", "b"], []) to be 0
    expect R.lcs_length("a b c", "a c b") to be 2
    expect R.lcs_length(["a", "a", "b"], ["a", "b", "a"]) to be 2
end

test "lcs_length honors tokenization options"
    import ai_rouge_score to R
    expect R.lcs_length("A B C", "a b c") to be 0
    expect R.lcs_length("A B C", "a b c", {lowercase: yes}) to be 3
end

test "rouge_l returns one for identical token lists and zero for disjoint lists"
    import ai_rouge_score to R
    expect R.rouge_l(["a", "b", "c"], ["a", "b", "c"]) to be 1
    expect R.rouge_l("the cat sat", "the cat sat") to be 1
    expect R.rouge_l(["a", "b"], ["c", "d"]) to be 0
    expect R.rouge_l("the cat", "a dog") to be 0
end

test "rouge_l computes precision recall and f-measure from the LCS"
    import ai_rouge_score to R
    set result to R.rouge_l("a b c d", "a c", {detail: yes})
    expect result.lcs to be 2
    expect result.precision to be 0.5
    expect result.recall to be 1
    expect math.abs(result.fmeasure - 0.6666666666666666) < 0.000000001 to be yes
    expect result.candidate_length to be 4
    expect result.reference_length to be 2
end

test "rouge_l handles empty references and candidates without dividing by zero"
    import ai_rouge_score to R
    expect R.rouge_l("a b", "") to be 0
    expect R.rouge_l("", "a b") to be 0
    expect R.rouge_l([], []) to be 0
    set empty_reference to R.rouge_l("a b", "", {detail: yes})
    expect empty_reference.precision to be 0
    expect empty_reference.recall to be 0
    expect empty_reference.fmeasure to be 0
    set empty_candidate to R.rouge_l("", "a b", {detail: yes})
    expect empty_candidate.precision to be 0
    expect empty_candidate.recall to be 0
    expect empty_candidate.fmeasure to be 0
    expect R.rouge_l("a b", []) to be 0
end

test "rouge_n returns one for an exact unigram match"
    import ai_rouge_score to R
    expect R.rouge_n("the cat sat", "the cat sat") to be 1
    expect R.rouge_n(["a", "b", "c"], ["a", "b", "c"], 1) to be 1
    set result to R.rouge_n("a b c", "a b c", 1, {detail: yes})
    expect result.precision to be 1
    expect result.recall to be 1
    expect result.fmeasure to be 1
end

test "rouge_n clips duplicate candidate ngrams so recall never exceeds one"
    import ai_rouge_score to R
    set result to R.rouge_n("a a a a", "a a", 1, {detail: yes})
    expect result.overlap to be 2
    expect result.precision to be 0.5
    expect result.recall to be 1
    expect result.recall <= 1 to be yes
    expect math.abs(result.fmeasure - 0.6666666666666666) < 0.000000001 to be yes
    set repeated to R.rouge_n("the the the", "the", 1, {detail: yes})
    expect repeated.overlap to be 1
    expect repeated.recall to be 1
end

test "rouge_n supports higher order ngrams with clipped counts"
    import ai_rouge_score to R
    set result to R.rouge_n("the cat the cat", "the cat", 2, {detail: yes})
    expect result.overlap to be 1
    expect result.candidate_ngrams to be 3
    expect result.reference_ngrams to be 1
    expect math.abs(result.precision - 0.3333333333333333) < 0.000000001 to be yes
    expect result.recall to be 1
    expect math.abs(result.fmeasure - 0.5) < 0.000000001 to be yes
end

test "rouge_n uses the documented default order of one"
    import ai_rouge_score to R
    expect R.rouge_n("a b c", "a b c") to be R.rouge_n("a b c", "a b c", 1)
    set via_record to R.rouge_n("a b c", "a b c", {n: 1})
    expect via_record to be 1
end

test "rouge_n and rouge_l support beta weighting"
    import ai_rouge_score to R
    set f1 to R.rouge_n("a b c d", "a b", 1)
    set f_half to R.rouge_n("a b c d", "a b", {n: 1, beta: 0.5})
    set f_two to R.rouge_n("a b c d", "a b", {n: 1, beta: 2})
    expect math.abs(f1 - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(f_half - 0.5555555555555556) < 0.000000001 to be yes
    expect math.abs(f_two - 0.8333333333333334) < 0.000000001 to be yes
    set l_half to R.rouge_l("a b c d", "a b", {beta: 0.5})
    expect math.abs(l_half - 0.5555555555555556) < 0.000000001 to be yes
    set l_number to R.rouge_l("a b c d", "a b", 2)
    expect math.abs(l_number - 0.8333333333333334) < 0.000000001 to be yes
end

test "multi reference rouge_l reports per-reference and max/mean aggregates"
    import ai_rouge_score to R
    set result to R.rouge_l("a b", ["a b", "a c"], {detail: yes})
    expect result.reference_count to be 2
    expect length(result.per_reference) to be 2
    expect result.per_reference[0].precision to be 1
    expect result.per_reference[0].recall to be 1
    expect result.per_reference[0].fmeasure to be 1
    expect result.per_reference[1].precision to be 0.5
    expect result.per_reference[1].recall to be 0.5
    expect result.max.precision to be 1
    expect result.max.recall to be 1
    expect result.max.fmeasure to be 1
    expect math.abs(result.mean.precision - 0.75) < 0.000000001 to be yes
    expect math.abs(result.mean.recall - 0.75) < 0.000000001 to be yes
    expect math.abs(result.mean.fmeasure - 0.75) < 0.000000001 to be yes
end

test "multi reference rouge_n reports per-reference and max/mean aggregates"
    import ai_rouge_score to R
    set result to R.rouge_n("a b", ["a b", "a c"], 1, {detail: yes})
    expect result.reference_count to be 2
    expect length(result.per_reference) to be 2
    expect result.per_reference[0].precision to be 1
    expect result.per_reference[1].precision to be 0.5
    expect result.max.fmeasure to be 1
    expect math.abs(result.mean.fmeasure - 0.75) < 0.000000001 to be yes
end

test "multi reference input accepts token lists without explicit flags"
    import ai_rouge_score to R
    set result to R.rouge_l(["a", "b"], [["a", "b"], ["a", "c"]], {detail: yes})
    expect result.reference_count to be 2
    expect result.max.fmeasure to be 1
    expect result.per_reference[1].fmeasure to be 0.5
end

test "score returns rouge_n and rouge_l details for multiple references"
    import ai_rouge_score to R
    set result to R.score("a b", ["a b", "a c"])
    expect result.n to be 1
    expect result.candidate_length to be 2
    expect result.reference_count to be 2
    expect length(result.references) to be 2
    expect result.references[0].rouge_n.fmeasure to be 1
    expect result.references[0].rouge_l.fmeasure to be 1
    expect result.references[1].rouge_n.precision to be 0.5
    expect result.references[1].rouge_l.precision to be 0.5
    expect result.max.rouge_n.fmeasure to be 1
    expect result.max.rouge_l.fmeasure to be 1
    expect math.abs(result.mean.rouge_n.fmeasure - 0.75) < 0.000000001 to be yes
    expect math.abs(result.mean.rouge_l.fmeasure - 0.75) < 0.000000001 to be yes
end

test "score honors n beta and lowercase options"
    import ai_rouge_score to R
    set result to R.score("A B C D", ["a b", "a b c d"], {n: 2, beta: 0.5, lowercase: yes})
    expect result.n to be 2
    expect result.beta to be 0.5
    expect result.candidate_length to be 4
    expect result.reference_count to be 2
    expect result.references[1].rouge_n.recall to be 1
    expect result.references[1].rouge_l.recall to be 1
end

test "duplicate ngrams cannot inflate multi reference recall above one"
    import ai_rouge_score to R
    set result to R.score("a a a a", ["a a", "a"])
    expect result.rouge_n.per_reference[0].recall <= 1 to be yes
    expect result.rouge_n.per_reference[1].recall <= 1 to be yes
    expect result.rouge_n.per_reference[1].overlap to be 1
    expect result.rouge_n.per_reference[1].recall to be 1
end

test "score handles an empty reference list without exceptions"
    import ai_rouge_score to R
    set result to R.score("a b", [])
    expect result.reference_count to be 0
    expect length(result.references) to be 0
    expect result.rouge_n.precision to be 0
    expect result.rouge_n.recall to be 0
    expect result.rouge_n.fmeasure to be 0
    expect result.rouge_l.precision to be 0
    expect result.rouge_l.recall to be 0
    expect result.rouge_l.fmeasure to be 0
end

test "tokenize rejects unsupported input types"
    import ai_rouge_score to R
    set number_caught to no
    set mixed_caught to no
    try
        R.tokenize(42)
    catch problem
        set number_caught to yes
    end
    try
        R.tokenize(["a", 1])
    catch problem
        set mixed_caught to yes
    end
    expect number_caught to be yes
    expect mixed_caught to be yes
end

test "rouge_n rejects bad orders betas and options"
    import ai_rouge_score to R
    set zero_caught to no
    set fractional_caught to no
    set beta_caught to no
    set options_caught to no
    try
        R.rouge_n("a b", "a b", 0)
    catch problem
        set zero_caught to yes
    end
    try
        R.rouge_n("a b", "a b", 1.5)
    catch problem
        set fractional_caught to yes
    end
    try
        R.rouge_n("a b", "a b", {n: 1, beta: -1})
    catch problem
        set beta_caught to yes
    end
    try
        R.rouge_n("a b", "a b", 1, 5)
    catch problem
        set options_caught to yes
    end
    expect zero_caught to be yes
    expect fractional_caught to be yes
    expect beta_caught to be yes
    expect options_caught to be yes
end

test "rouge_l rejects malformed candidates references and betas"
    import ai_rouge_score to R
    set candidate_caught to no
    set reference_caught to no
    set beta_caught to no
    try
        R.rouge_l(42, "a b")
    catch problem
        set candidate_caught to yes
    end
    try
        R.rouge_l("a b", [1, 2])
    catch problem
        set reference_caught to yes
    end
    try
        R.rouge_l("a b", "a b", {beta: -1})
    catch problem
        set beta_caught to yes
    end
    expect candidate_caught to be yes
    expect reference_caught to be yes
    expect beta_caught to be yes
end

test "references reject mixed text and token list entries"
    import ai_rouge_score to R
    set mixed_caught to no
    try
        R.rouge_l("a b", ["a b", ["a", "b"]], {detail: yes})
    catch problem
        set mixed_caught to yes
    end
    expect mixed_caught to be yes
end

test "a failed call leaves the module usable"
    import ai_rouge_score to R
    set caught to no
    try
        R.rouge_n("a b", "a b", 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect R.rouge_l(["a", "b", "c"], ["a", "b", "c"]) to be 1
    expect R.rouge_n("a b", "a b", 1) to be 1
    expect R.tokenize("A B") to be ["A", "B"]
end

test "tokenize treats unicode spaces as separators"
    import ai_rouge_score to R
    expect R.tokenize("a\u00a0b\u2003c\u3000d") to be ["a", "b", "c", "d"]
    expect R.tokenize("a\u00a0\u2003\u3000b") to be ["a", "b"]
    expect R.tokenize("\u00a0\u2003\u3000") to be []
end

test "casefold is a lowercase alias rather than full unicode case folding"
    import ai_rouge_score to R
    expect R.tokenize(["ß", "İ", "Σ", "ς"], {casefold: yes}) to be ["ß", "i\u0307", "σ", "ς"]
    expect R.tokenize(["ß", "İ", "Σ", "ς"], {casefold: yes}) to be R.tokenize(["ß", "İ", "Σ", "ς"], {lowercase: yes})
end

test "ngram keys do not collide when tokens contain the separator control character"
    import ai_rouge_score to R
    set result to R.rouge_n(["a\u0001b", "c"], ["a", "b\u0001c"], 2, {detail: yes})
    expect result.overlap to be 0
    expect result.precision to be 0
    expect result.recall to be 0
    expect result.fmeasure to be 0
    set identical to R.rouge_n(["a\u0001b", "c"], ["a\u0001b", "c"], 2, {detail: yes})
    expect identical.overlap to be 1
    expect identical.fmeasure to be 1
end

test "multi reference raw detail fields come from the best reference"
    import ai_rouge_score to R
    set n_result to R.rouge_n("a b", ["a c", "a b"], 1, {detail: yes})
    expect n_result.precision to be 1
    expect n_result.overlap to be 2
    expect n_result.candidate_ngrams to be 2
    expect n_result.reference_ngrams to be 2
    expect n_result.overlap to be n_result.per_reference[1].overlap
    set l_result to R.rouge_l("a b c d", ["a c", "a b c d"], {detail: yes})
    expect l_result.precision to be 1
    expect l_result.lcs to be 4
    expect l_result.candidate_length to be 4
    expect l_result.reference_length to be 4
    expect l_result.lcs to be l_result.per_reference[1].lcs
end

test "beta zero uses precision and an out of range beta is rejected"
    import ai_rouge_score to R
    expect R.rouge_n("a b c d", "a b", {n: 1, beta: 0}) to be 0.5
    expect R.rouge_l("a b", "a b", {beta: 1000000}) to be 1
    set huge_caught to no
    try
        R.rouge_n("a b", "a b", {n: 1, beta: 1e308})
    catch problem
        set huge_caught to yes
    end
    expect huge_caught to be yes
    set l_huge_caught to no
    try
        R.rouge_l("a b", "a b", {beta: 1e308})
    catch problem
        set l_huge_caught to yes
    end
    expect l_huge_caught to be yes
end

test "large token work and reference counts are rejected before quadratic work"
    import ai_rouge_score to R
    set too_many_tokens to []
    set token_index to 0
    while token_index < 1025
        set too_many_tokens to push(too_many_tokens, "x")
        set token_index to token_index + 1
    end
    set token_caught to no
    try
        R.tokenize(too_many_tokens)
    catch problem
        set token_caught to yes
    end
    expect token_caught to be yes
    set work_tokens to []
    set work_index to 0
    while work_index < 600
        set work_tokens to push(work_tokens, "x")
        set work_index to work_index + 1
    end
    set lcs_caught to no
    try
        R.lcs_length(work_tokens, work_tokens)
    catch problem
        set lcs_caught to yes
    end
    expect lcs_caught to be yes
    set ngram_caught to no
    try
        R.rouge_n(work_tokens, work_tokens, 500)
    catch problem
        set ngram_caught to yes
    end
    expect ngram_caught to be yes
    set too_many_references to []
    set reference_index to 0
    while reference_index < 65
        set too_many_references to push(too_many_references, ["x"])
        set reference_index to reference_index + 1
    end
    set reference_caught to no
    try
        R.rouge_l("x", too_many_references)
    catch problem
        set reference_caught to yes
    end
    expect reference_caught to be yes
end

test "rouge_n rejects options passed twice through the record overload"
    import ai_rouge_score to R
    set caught to no
    try
        R.rouge_n("A B", "a b", {n: 1}, {lowercase: yes})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect R.rouge_n("A B", "a b", 1, {lowercase: yes}) to be 1
end
