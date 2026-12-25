test "reference forms resolve deterministically for token lists and multi references"
    import ai_rouge_score to R
    expect R.rouge_l("a b", ["a b", "a c"]) to be 1
    expect R.rouge_l("a b", ["a", "b"]) to be 1
    set forced to R.rouge_l("a b", ["a", "b"], {multi_reference: yes, detail: yes})
    expect forced.reference_count to be 2
    expect math.abs(forced.per_reference[0].fmeasure - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(forced.per_reference[1].fmeasure - 0.6666666666666666) < 0.000000001 to be yes
    set single to R.rouge_l(["a b", "c"], ["a b", "c"], {multi_reference: no, detail: yes})
    expect single.reference_count to be 1
    expect single.fmeasure to be 1
end

test "multi reference summaries include empty reference members"
    import ai_rouge_score to R
    set n_result to R.rouge_n("a b", ["", "a b"], 1, {detail: yes})
    expect n_result.reference_count to be 2
    expect n_result.per_reference[0].fmeasure to be 0
    expect n_result.per_reference[1].fmeasure to be 1
    expect n_result.max.fmeasure to be 1
    expect n_result.mean.fmeasure to be 0.5
    set l_result to R.rouge_l("a b", ["", "a b"], {detail: yes})
    expect l_result.per_reference[0].precision to be 0
    expect l_result.per_reference[0].recall to be 0
    expect l_result.per_reference[0].fmeasure to be 0
    expect l_result.max.fmeasure to be 1
    expect l_result.mean.fmeasure to be 0.5
end

test "rouge_n clips repeated higher order ngrams against each reference"
    import ai_rouge_score to R
    set result to R.rouge_n("a a a", "a a a a", 2, {detail: yes})
    expect result.overlap to be 2
    expect result.candidate_ngrams to be 2
    expect result.reference_ngrams to be 3
    expect result.precision to be 1
    expect math.abs(result.recall - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(result.fmeasure - 0.8) < 0.000000001 to be yes
    set multi to R.rouge_n("a a a", ["a a", "a"], 1, {detail: yes})
    expect multi.per_reference[0].overlap to be 2
    expect multi.per_reference[1].overlap to be 1
    expect multi.per_reference[0].recall to be 1
    expect multi.per_reference[1].recall to be 1
    expect multi.per_reference[0].recall <= 1 to be yes
end

test "score works for single references and empty inputs"
    import ai_rouge_score to R
    set single to R.score("a b", "a b")
    expect single.reference_count to be 1
    expect single.rouge_n.fmeasure to be 1
    expect single.rouge_l.fmeasure to be 1
    set empty to R.score("", "")
    expect empty.reference_count to be 1
    expect empty.rouge_n.fmeasure to be 0
    expect empty.rouge_l.fmeasure to be 0
    set empty_l to R.rouge_l("a b", [], {detail: yes})
    expect empty_l.reference_count to be 0
    expect empty_l.max.fmeasure to be 0
    expect empty_l.mean.fmeasure to be 0
    set empty_n to R.rouge_n("a b", [], 1, {detail: yes})
    expect empty_n.reference_count to be 0
    expect empty_n.max.fmeasure to be 0
    expect empty_n.mean.fmeasure to be 0
end

test "tokenization handles control whitespace and preserves unicode scalars"
    import ai_rouge_score to R
    expect R.tokenize("a\r\nb\u000cc\u000bd") to be ["a", "b", "c", "d"]
    expect R.tokenize("ＡＢＣ") to be ["ＡＢＣ"]
    expect R.tokenize(["e\u0301", "é"]) to be ["e\u0301", "é"]
    expect R.tokenize(["e\u0301", "é"], {lowercase: yes}) to be ["e\u0301", "é"]
end

test "option aliases match their canonical names"
    import ai_rouge_score to R
    expect R.rouge_n("a b c", "a b c", {order: 2}) to be 1
    expect R.rouge_n("a b c", "a b c", {ngram: 2}) to be 1
    expect math.abs(R.rouge_l("a b c d", "a b", {b: 2}) - 0.8333333333333334) < 0.000000001 to be yes
    set detail_result to R.rouge_n("a b", "a b", 1, {details: yes})
    expect detail_result.fmeasure to be 1
    set full_result to R.rouge_l("a b", "a b", {full: yes})
    expect full_result.fmeasure to be 1
    set verbose_result to R.rouge_l("a b", "a b", {verbose: yes})
    expect verbose_result.fmeasure to be 1
end

test "multi reference aggregate components stay within zero and one"
    import ai_rouge_score to R
    set result to R.rouge_n("a b c", ["a b x", "a y c"], 1, {detail: yes})
    expect result.max.precision > 0 to be yes
    expect result.max.precision <= 1 to be yes
    expect result.max.recall > 0 to be yes
    expect result.max.recall <= 1 to be yes
    expect result.max.fmeasure > 0 to be yes
    expect result.max.fmeasure <= 1 to be yes
    expect result.mean.fmeasure > 0 to be yes
    expect result.mean.fmeasure <= 1 to be yes
end

test "score rejects invalid n and beta values"
    import ai_rouge_score to R
    set n_caught to no
    set beta_caught to no
    try
        R.score("a b", "a b", {n: 0})
    catch problem
        set n_caught to yes
    end
    try
        R.score("a b", "a b", {beta: -1})
    catch problem
        set beta_caught to yes
    end
    expect n_caught to be yes
    expect beta_caught to be yes
    expect R.score("a b", "a b").rouge_l.fmeasure to be 1
end

test "multi reference detail fields agree with the best f-measure reference"
    import ai_rouge_score to R
    set l_result to R.rouge_l("a b c d", ["a", "a b c d e f g h"], {detail: yes})
    expect l_result.reference_count to be 2
    expect l_result.per_reference[0].precision to be 0.25
    expect l_result.per_reference[0].recall to be 1
    expect l_result.per_reference[1].precision to be 1
    expect l_result.per_reference[1].recall to be 0.5
    expect l_result.max.precision to be 1
    expect l_result.max.recall to be 1
    expect l_result.precision to be 1
    expect l_result.recall to be 0.5
    expect math.abs(l_result.fmeasure - 0.6666666666666666) < 0.000000001 to be yes
    expect l_result.lcs to be 4
    expect l_result.candidate_length to be 4
    expect l_result.reference_length to be 8
    expect math.abs(l_result.lcs / l_result.reference_length - l_result.recall) < 0.000000001 to be yes
    set n_result to R.rouge_n("a b c d", ["a", "a b c d e f g h"], 1, {detail: yes})
    expect n_result.max.precision to be 1
    expect n_result.max.recall to be 1
    expect n_result.precision to be 1
    expect n_result.recall to be 0.5
    expect math.abs(n_result.fmeasure - 0.6666666666666666) < 0.000000001 to be yes
    expect n_result.overlap to be 4
    expect n_result.candidate_ngrams to be 4
    expect n_result.reference_ngrams to be 8
    expect math.abs(n_result.overlap / n_result.reference_ngrams - n_result.recall) < 0.000000001 to be yes
end

test "long tokens at the ngram work boundary are rejected by the key budget"
    import ai_rouge_score to R
    set token_parts to []
    set part_index to 0
    while part_index < 129
        set token_parts to push(token_parts, "x")
        set part_index to part_index + 1
    end
    set long_token to text.join(token_parts, "")
    set long_tokens to []
    set token_index to 0
    while token_index < 500
        set long_tokens to push(long_tokens, long_token)
        set token_index to token_index + 1
    end
    set caught to no
    set message to ""
    try
        R.rouge_n(long_tokens, long_tokens, 250)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "ngram key construction") to be yes
    expect R.rouge_n("a b", "a b", 1) to be 1
end

test "oversized raw inputs are rejected before full tokenization"
    import ai_rouge_score to R
    set empty_entries to []
    set empty_index to 0
    while empty_index < 5000
        set empty_entries to push(empty_entries, "")
        set empty_index to empty_index + 1
    end
    set empty_caught to no
    set empty_message to ""
    try
        R.tokenize(empty_entries)
    catch error of Runtime
        set empty_caught to yes
        set empty_message to to_text(error)
    end
    expect empty_caught to be yes
    expect text.contains(empty_message, "at most 1024 tokens") to be yes
    set text_parts to []
    set text_index to 0
    while text_index < 40000
        set text_parts to push(text_parts, "a ")
        set text_index to text_index + 1
    end
    set huge_text to text.join(text_parts, "")
    set text_caught to no
    set text_message to ""
    try
        R.tokenize(huge_text)
    catch error of Runtime
        set text_caught to yes
        set text_message to to_text(error)
    end
    expect text_caught to be yes
    expect text.contains(text_message, "at most 65536 characters") to be yes
    set long_parts to []
    set long_index to 0
    while long_index < 5000
        set long_parts to push(long_parts, "x")
        set long_index to long_index + 1
    end
    set one_long_token to text.join(long_parts, "")
    set token_caught to no
    set token_message to ""
    try
        R.tokenize([one_long_token])
    catch error of Runtime
        set token_caught to yes
        set token_message to to_text(error)
    end
    expect token_caught to be yes
    expect text.contains(token_message, "tokens must contain at most 4096 characters") to be yes
end

test "oversized reference lists are rejected before per-item tokenization"
    import ai_rouge_score to R
    set references to []
    set reference_index to 0
    while reference_index < 65
        set references to push(references, "a b")
        set reference_index to reference_index + 1
    end
    set caught to no
    set message to ""
    try
        R.rouge_l("a b", references)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "at most 64 references") to be yes
end

test "oversized n values fail with a package-controlled error"
    import ai_rouge_score to R
    set caught to no
    set message to ""
    try
        R.rouge_n("a b", "a b", 1e308)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "n must be at most") to be yes
    set score_caught to no
    try
        R.score("a b", "a b", {n: 1e308})
    catch error of Runtime
        set score_caught to yes
    end
    expect score_caught to be yes
    expect R.rouge_n("a b", "a b", 1) to be 1
end

test "forced multi reference mode still rejects mixed text and token lists"
    import ai_rouge_score to R
    set l_caught to no
    try
        R.rouge_l("a b", ["a b", ["a", "b"]], {multi_reference: yes, detail: yes})
    catch problem
        set l_caught to yes
    end
    expect l_caught to be yes
    set n_caught to no
    try
        R.rouge_n("a b", ["a b", ["a", "b"]], 1, {multi_reference: yes, detail: yes})
    catch problem
        set n_caught to yes
    end
    expect n_caught to be yes
    set score_caught to no
    try
        R.score("a b", ["a b", ["a", "b"]], {multi_reference: yes})
    catch problem
        set score_caught to yes
    end
    expect score_caught to be yes
    set valid to R.rouge_l("a b", [["a", "b"], ["a", "c"]], {multi_reference: yes, detail: yes})
    expect valid.reference_count to be 2
    set text_valid to R.rouge_l("a b", ["a b", "a c"], {multi_reference: yes, detail: yes})
    expect text_valid.reference_count to be 2
    expect text_valid.max.fmeasure to be 1
end

test "internal ngram key helper enforces the key budget"
    import ai_rouge_score to R
    set key_unit_parts to []
    set key_unit_index to 0
    while key_unit_index < 1000
        set key_unit_parts to push(key_unit_parts, "x")
        set key_unit_index to key_unit_index + 1
    end
    set key_unit to text.join(key_unit_parts, "")
    set key_chunks to []
    set key_chunk_index to 0
    while key_chunk_index < 2100
        set key_chunks to push(key_chunks, key_unit)
        set key_chunk_index to key_chunk_index + 1
    end
    set oversized_key_part to text.join(key_chunks, "")
    set caught to no
    set message to ""
    try
        R._ars_ngram_key([oversized_key_part])
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "ngram key construction requires more than 2000000 characters") to be yes
    expect R.rouge_n("a b", "a b", 1) to be 1
end

test "token length is rechecked after lowercasing"
    import ai_rouge_score to R
    set dotted_parts to []
    set dotted_index to 0
    while dotted_index < 2049
        set dotted_parts to push(dotted_parts, "İ")
        set dotted_index to dotted_index + 1
    end
    set dotted_token to text.join(dotted_parts, "")
    expect length(R.tokenize([dotted_token])) to be 1
    set caught to no
    set message to ""
    try
        R.tokenize([dotted_token], {lowercase: yes})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "tokens must contain at most 4096 characters") to be yes
end

test "whitespace-only oversized token lists are rejected before trimming"
    import ai_rouge_score to R
    set space_unit_parts to []
    set space_unit_index to 0
    while space_unit_index < 1000
        set space_unit_parts to push(space_unit_parts, " ")
        set space_unit_index to space_unit_index + 1
    end
    set space_unit to text.join(space_unit_parts, "")
    set space_chunks to []
    set space_chunk_index to 0
    while space_chunk_index < 1000
        set space_chunks to push(space_chunks, space_unit)
        set space_chunk_index to space_chunk_index + 1
    end
    set whitespace_token to text.join(space_chunks, "")
    expect length(whitespace_token) to be 1000000
    expect R.tokenize(["   "]) to be []
    set caught to no
    set message to ""
    try
        R.tokenize([whitespace_token])
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "at most 65536 characters") to be yes
    set modest_parts to []
    set modest_index to 0
    while modest_index < 4097
        set modest_parts to push(modest_parts, " ")
        set modest_index to modest_index + 1
    end
    set modest_whitespace to text.join(modest_parts, "")
    set modest_caught to no
    set modest_message to ""
    try
        R.tokenize([modest_whitespace])
    catch error of Runtime
        set modest_caught to yes
        set modest_message to to_text(error)
    end
    expect modest_caught to be yes
    expect text.contains(modest_message, "tokens must contain at most 4096 characters") to be yes
end

test "forced single empty reference lists report no references"
    import ai_rouge_score to R
    set l_result to R.rouge_l("a b", [], {multi_reference: no, detail: yes})
    expect l_result.reference_count to be 0
    expect length(l_result.per_reference) to be 0
    expect l_result.max.fmeasure to be 0
    set n_result to R.rouge_n("a b", [], 1, {multi_reference: no, detail: yes})
    expect n_result.reference_count to be 0
    expect length(n_result.per_reference) to be 0
    set score_result to R.score("a b", [], {multi_reference: no})
    expect score_result.reference_count to be 0
    expect length(score_result.references) to be 0
end

test "lcs_length and score validate all shared options"
    import ai_rouge_score to R
    set lcs_beta_caught to no
    set lcs_n_caught to no
    set lcs_detail_caught to no
    set lcs_multi_caught to no
    set score_detail_caught to no
    set rouge_l_n_caught to no
    try
        R.lcs_length("a b", "a b", {beta: -1})
    catch problem
        set lcs_beta_caught to yes
    end
    try
        R.lcs_length("a b", "a b", {n: 0})
    catch problem
        set lcs_n_caught to yes
    end
    try
        R.lcs_length("a b", "a b", {detail: 123})
    catch problem
        set lcs_detail_caught to yes
    end
    try
        R.lcs_length("a b", "a b", {multi_reference: 1})
    catch problem
        set lcs_multi_caught to yes
    end
    try
        R.score("a b", "a b", {detail: 123})
    catch problem
        set score_detail_caught to yes
    end
    try
        R.rouge_l("a b", "a b", {n: 0})
    catch problem
        set rouge_l_n_caught to yes
    end
    expect lcs_beta_caught to be yes
    expect lcs_n_caught to be yes
    expect lcs_detail_caught to be yes
    expect lcs_multi_caught to be yes
    expect score_detail_caught to be yes
    expect rouge_l_n_caught to be yes
    expect R.lcs_length("A B", "a b", {lowercase: yes, beta: 2, detail: no, multi_reference: no}) to be 2
end

test "option aliases skip nothing values and continue scanning"
    import ai_rouge_score to R
    set order_result to R.rouge_n("a b c d", "a b c d", {n: nothing, order: 2, detail: yes})
    expect order_result.n to be 2
    expect R.tokenize("A B", {lowercase: nothing, lower: yes}) to be ["a", "b"]
    set beta_result to R.rouge_l("a b c d", "a b", {beta: nothing, b: 2})
    expect math.abs(beta_result - 0.8333333333333334) < 0.000000001 to be yes
    set detail_result to R.rouge_n("a b", "a b", 1, {detail: nothing, details: yes})
    expect detail_result.fmeasure to be 1
    set multi_result to R.rouge_l("a b", ["a", "b"], {multi_reference: nothing, multiple: yes, detail: yes})
    expect multi_result.reference_count to be 2
end
