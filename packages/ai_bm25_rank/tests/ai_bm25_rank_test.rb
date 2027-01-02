test "tokenize splits words on punctuation and whitespace"
    import ai_bm25_rank to B
    expect B.tokenize("The quick, brown FOX!") to be ["the", "quick", "brown", "fox"]
    expect B.tokenize("  --Hello...world--  ") to be ["hello", "world"]
    expect B.tokenize("one\ttwo\nthree") to be ["one", "two", "three"]
end

test "tokenize keeps numbers and Unicode terms"
    import ai_bm25_rank to B
    expect B.tokenize("Hello, 世界 42!") to be ["hello", "世界", "42"]
    expect B.tokenize("café 日本語") to be ["café", "日本語"]
    expect B.tokenize("don't stop") to be ["don", "t", "stop"]
end

test "tokenize handles empty and punctuation-only text"
    import ai_bm25_rank to B
    expect B.tokenize("") to be []
    expect B.tokenize("   ") to be []
    expect B.tokenize("!!!...???") to be []
end

test "tokenize supports case preservation, minimum length, and stopwords"
    import ai_bm25_rank to B
    expect B.tokenize("A B C", {lowercase: no}) to be ["A", "B", "C"]
    expect B.tokenize("a bb ccc", {min_length: 2}) to be ["bb", "ccc"]
    expect B.tokenize("the cat and the dog", {stopwords: ["the", "and"]}) to be ["cat", "dog"]
    expect B.tokenize("the CAT", {stopwords: "the,and"}) to be ["cat"]
end

test "tokenize can drop numeric-only tokens"
    import ai_bm25_rank to B
    expect B.tokenize("abc 123 x1 世界", {keep_numbers: no}) to be ["abc", "x1", "世界"]
    expect B.tokenize("abc 123", {keep_numbers: yes}) to be ["abc", "123"]
end

test "tokenize accepts a list of tokens and trims entries"
    import ai_bm25_rank to B
    expect B.tokenize(["The", " CAT ", "", "dog"]) to be ["the", "cat", "dog"]
    expect B.tokenize(["The", "CAT"], {lowercase: no}) to be ["The", "CAT"]
end

test "tokenize rejects bad input and bad options"
    import ai_bm25_rank to B
    set value_caught to no
    set token_caught to no
    set options_caught to no
    set lower_caught to no
    set min_caught to no
    set stop_caught to no
    set numbers_caught to no
    try
        B.tokenize(42)
    catch problem
        set value_caught to yes
    end
    try
        B.tokenize(["ok", 42])
    catch problem
        set token_caught to yes
    end
    try
        B.tokenize("text", 5)
    catch problem
        set options_caught to yes
    end
    try
        B.tokenize("text", {lowercase: "maybe"})
    catch problem
        set lower_caught to yes
    end
    try
        B.tokenize("text", {min_length: -1})
    catch problem
        set min_caught to yes
    end
    try
        B.tokenize("text", {stopwords: [5]})
    catch problem
        set stop_caught to yes
    end
    try
        B.tokenize("text", {keep_numbers: "no"})
    catch problem
        set numbers_caught to yes
    end
    expect value_caught to be yes
    expect token_caught to be yes
    expect options_caught to be yes
    expect lower_caught to be yes
    expect min_caught to be yes
    expect stop_caught to be yes
    expect numbers_caught to be yes
end

test "term_freq counts lowercased terms in first-appearance order"
    import ai_bm25_rank to B
    set counts to B.term_freq("the cat the CAT")
    expect keys(counts) to be ["the", "cat"]
    expect collections.field(counts, "the") to be 2
    expect collections.field(counts, "cat") to be 2
end

test "term_freq counts terms from a token list"
    import ai_bm25_rank to B
    set counts to B.term_freq(["a", "b", "a", "c", "a", "b"])
    expect keys(counts) to be ["a", "b", "c"]
    expect collections.field(counts, "a") to be 3
    expect collections.field(counts, "b") to be 2
    expect collections.field(counts, "c") to be 1
end

test "term_freq preserves case when lowercasing is disabled"
    import ai_bm25_rank to B
    set counts to B.term_freq(["A", "a", "B"], {lowercase: no})
    expect keys(counts) to be ["A", "a", "B"]
    expect collections.field(counts, "A") to be 1
    expect collections.field(counts, "a") to be 1
end

test "term_freq handles empty input and numeric tokens"
    import ai_bm25_rank to B
    expect length(keys(B.term_freq(""))) to be 0
    expect length(keys(B.term_freq([]))) to be 0
    set numbers to B.term_freq("42 42")
    expect keys(numbers) to be ["x3432"]
    expect collections.field(numbers, "x3432") to be 2
end

test "term_freq rejects invalid input"
    import ai_bm25_rank to B
    set value_caught to no
    set options_caught to no
    try
        B.term_freq(5)
    catch problem
        set value_caught to yes
    end
    try
        B.term_freq("text", 5)
    catch problem
        set options_caught to yes
    end
    expect value_caught to be yes
    expect options_caught to be yes
end

test "idf uses smoothed inverse document frequency for a term"
    import ai_bm25_rank to B
    set corpus to ["the cat sat", "the dog sat", "the bird flew"]
    expect math.abs(B.idf("cat", corpus) - 0.9808292530117263) < 0.000000001 to be yes
    expect math.abs(B.idf("dog", corpus) - 0.9808292530117263) < 0.000000001 to be yes
    expect math.abs(B.idf("zebra", corpus) - 2.0794415416798357) < 0.000000001 to be yes
end

test "idf normalizes the query term with tokenization options"
    import ai_bm25_rank to B
    set corpus to ["CAT", "cat", "dog"]
    expect math.abs(B.idf("CAT", corpus) - 0.4700036292457356) < 0.000000001 to be yes
    expect math.abs(B.idf("CAT", corpus, {lowercase: no}) - 0.9808292530117263) < 0.000000001 to be yes
end

test "idf supports direct document frequency counts"
    import ai_bm25_rank to B
    expect math.abs(B.idf_from_counts(1, 3) - 0.9808292530117263) < 0.000000001 to be yes
    expect math.abs(B.idf_from_counts(2, 3) - 0.4700036292457356) < 0.000000001 to be yes
    expect math.abs(B.idf_from_counts(3, 3) - 0.13353139262452257) < 0.000000001 to be yes
    expect math.abs(B.idf(1, 3) - B.idf_from_counts(1, 3)) < 0.000000001 to be yes
    set zero_idf_caught to no
    try
        B.idf(0, 0)
    catch problem
        set zero_idf_caught to yes
    end
    expect zero_idf_caught to be yes
end

test "idf handles empty corpora and empty terms"
    import ai_bm25_rank to B
    expect B.idf("cat", []) to be 0
    expect B.idf("", ["cat"]) to be 0
    expect B.idf("the", ["cat"], {stopwords: ["the"]}) to be 0
end

test "idf validates the corpus even when the term filters to nothing"
    import ai_bm25_rank to B
    set non_list_caught to no
    set number_caught to no
    set bad_element_caught to no
    set filtered_caught to no
    try
        B.idf("", "not a corpus")
    catch problem
        set non_list_caught to yes
    end
    try
        B.idf("", 42)
    catch problem
        set number_caught to yes
    end
    try
        B.idf("", ["ok", 5])
    catch problem
        set bad_element_caught to yes
    end
    try
        B.idf("the", ["ok", 5], {stopwords: ["the"]})
    catch problem
        set filtered_caught to yes
    end
    expect non_list_caught to be yes
    expect number_caught to be yes
    expect bad_element_caught to be yes
    expect filtered_caught to be yes
end

test "idf accepts a corpus of token lists"
    import ai_bm25_rank to B
    set corpus to [["the", "cat", "sat"], ["the", "dog", "sat"], ["the", "bird", "flew"]]
    expect math.abs(B.idf("cat", corpus) - 0.9808292530117263) < 0.000000001 to be yes
    expect math.abs(B.idf(["cat"], corpus) - 0.9808292530117263) < 0.000000001 to be yes
end

test "idf rejects malformed inputs"
    import ai_bm25_rank to B
    set corpus_caught to no
    set term_caught to no
    set options_caught to no
    set df_caught to no
    set negative_caught to no
    set fraction_caught to no
    try
        B.idf("cat", "not a corpus")
    catch problem
        set corpus_caught to yes
    end
    try
        B.idf("two words", ["two words"])
    catch problem
        set term_caught to yes
    end
    try
        B.idf("cat", ["cat"], 5)
    catch problem
        set options_caught to yes
    end
    try
        B.idf_from_counts(4, 3)
    catch problem
        set df_caught to yes
    end
    try
        B.idf_from_counts(-1, 3)
    catch problem
        set negative_caught to yes
    end
    try
        B.idf_from_counts(1, 1.5)
    catch problem
        set fraction_caught to yes
    end
    expect corpus_caught to be yes
    expect term_caught to be yes
    expect options_caught to be yes
    expect df_caught to be yes
    expect negative_caught to be yes
    expect fraction_caught to be yes
end

test "score_doc gives a single matching document the smoothed idf"
    import ai_bm25_rank to B
    set corpus to ["the cat sat", "the dog sat", "the bird flew"]
    expect math.abs(B.score_doc("cat", "the cat sat", corpus) - 0.9808292530117263) < 0.000000001 to be yes
    expect B.score_doc("cat", "the dog sat", corpus) to be 0
end

test "score_doc rewards higher term frequency with saturation"
    import ai_bm25_rank to B
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    expect math.abs(B.score_doc("cat", "cat cat dog", corpus) - 0.6714337560653366) < 0.000000001 to be yes
    expect math.abs(B.score_doc("cat", "cat dog dog", corpus) - 0.4700036292457356) < 0.000000001 to be yes
    expect B.score_doc("cat", "bird bird bird", corpus) to be 0
end

test "score_doc counts repeated query terms only once"
    import ai_bm25_rank to B
    set corpus to ["the cat sat", "the dog sat"]
    set single to B.score_doc("cat", "the cat sat", corpus)
    set repeated to B.score_doc("cat cat cat", "the cat sat", corpus)
    expect math.abs(single - repeated) < 0.000000001 to be yes
end

test "score_doc honors k1, b, and use_idf options"
    import ai_bm25_rank to B
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    expect math.abs(B.score_doc("cat", "cat cat dog", corpus, {k1: 0, b: 0}) - 0.4700036292457356) < 0.000000001 to be yes
    expect math.abs(B.score_doc("cat", "cat cat dog", corpus, {use_idf: no}) - 1.4285714285714286) < 0.000000001 to be yes
end

test "score_doc handles empty queries, empty documents, and empty corpora"
    import ai_bm25_rank to B
    set corpus to ["the cat sat", "the dog sat"]
    expect B.score_doc("", "the cat sat", corpus) to be 0
    expect B.score_doc("cat", "", corpus) to be 0
    expect B.score_doc("cat", "the cat sat", []) to be 0
end

test "score_doc handles Unicode terms and token lists"
    import ai_bm25_rank to B
    set corpus to ["café 日本語", "café", "tea"]
    set score to B.score_doc("CAFÉ", ["café", "日本語"], corpus)
    expect score > 0 to be yes
    expect B.score_doc("café", "tea", corpus) to be 0
end

test "score_doc rejects malformed inputs and bad parameters"
    import ai_bm25_rank to B
    set corpus to ["the cat sat"]
    set query_caught to no
    set document_caught to no
    set corpus_caught to no
    set options_caught to no
    set k1_caught to no
    set b_caught to no
    set idf_caught to no
    try
        B.score_doc(5, "the cat", corpus)
    catch problem
        set query_caught to yes
    end
    try
        B.score_doc("cat", 5, corpus)
    catch problem
        set document_caught to yes
    end
    try
        B.score_doc("cat", "the cat", "not a corpus")
    catch problem
        set corpus_caught to yes
    end
    try
        B.score_doc("cat", "the cat", corpus, 5)
    catch problem
        set options_caught to yes
    end
    try
        B.score_doc("cat", "the cat", corpus, {k1: -1})
    catch problem
        set k1_caught to yes
    end
    try
        B.score_doc("cat", "the cat", corpus, {b: 2})
    catch problem
        set b_caught to yes
    end
    try
        B.score_doc("cat", "the cat", corpus, {use_idf: "maybe"})
    catch problem
        set idf_caught to yes
    end
    expect query_caught to be yes
    expect document_caught to be yes
    expect corpus_caught to be yes
    expect options_caught to be yes
    expect k1_caught to be yes
    expect b_caught to be yes
    expect idf_caught to be yes
end

test "rank_corpus orders documents by descending BM25 score"
    import ai_bm25_rank to B
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    set ranked to B.rank_corpus("cat", corpus)
    expect length(ranked) to be 3
    expect ranked[0].index to be 0
    expect math.abs(ranked[0].score - 0.6714337560653366) < 0.000000001 to be yes
    expect ranked[0].document to be "cat cat dog"
    expect ranked[1].index to be 1
    expect math.abs(ranked[1].score - 0.4700036292457356) < 0.000000001 to be yes
    expect ranked[2].index to be 2
    expect ranked[2].score to be 0
end

test "rank_corpus keeps the original order for tied scores"
    import ai_bm25_rank to B
    set ranked to B.rank_corpus("cat", ["cat", "cat", "dog"])
    expect ranked[0].index to be 0
    expect ranked[1].index to be 1
    expect ranked[2].index to be 2
    expect math.abs(ranked[0].score - ranked[1].score) < 0.000000001 to be yes
end

test "rank_corpus with an empty query keeps document order"
    import ai_bm25_rank to B
    set ranked to B.rank_corpus("", ["alpha beta", "gamma", "delta"])
    expect ranked[0].index to be 0
    expect ranked[1].index to be 1
    expect ranked[2].index to be 2
    expect ranked[0].score to be 0
    expect ranked[1].score to be 0
    expect ranked[2].score to be 0
end

test "rank_corpus handles an empty corpus"
    import ai_bm25_rank to B
    expect B.rank_corpus("cat", []) to be []
end

test "rank_corpus supports a result limit"
    import ai_bm25_rank to B
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    expect length(B.rank_corpus("cat", corpus, {limit: 2})) to be 2
    expect length(B.rank_corpus("cat", corpus, {top_k: 1})) to be 1
    expect B.rank_corpus("cat", corpus, {limit: 0}) to be []
    expect length(B.rank_corpus("cat", corpus, {limit: 99})) to be 3
end

test "rank_corpus honors k1 and b options"
    import ai_bm25_rank to B
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    set ranked to B.rank_corpus("cat", corpus, {k1: 0, b: 0})
    expect ranked[0].index to be 0
    expect math.abs(ranked[0].score - 0.4700036292457356) < 0.000000001 to be yes
    expect math.abs(ranked[1].score - 0.4700036292457356) < 0.000000001 to be yes
    expect ranked[2].score to be 0
end

test "rank_corpus can disable idf"
    import ai_bm25_rank to B
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    set ranked to B.rank_corpus("cat", corpus, {use_idf: no})
    expect ranked[0].index to be 0
    expect math.abs(ranked[0].score - 1.4285714285714286) < 0.000000001 to be yes
    expect ranked[1].index to be 1
    expect math.abs(ranked[1].score - 1) < 0.000000001 to be yes
    expect ranked[2].score to be 0
end

test "rank_corpus accepts a corpus of token lists"
    import ai_bm25_rank to B
    set corpus to [["the", "cat", "sat"], ["the", "dog", "sat"], ["the", "bird", "flew"]]
    set ranked to B.rank_corpus(["cat"], corpus)
    expect length(ranked) to be 3
    expect ranked[0].index to be 0
    expect math.abs(ranked[0].score - 0.9808292530117263) < 0.000000001 to be yes
    expect ranked[1].score to be 0
    expect ranked[2].score to be 0
end

test "rank_corpus ranks Unicode documents"
    import ai_bm25_rank to B
    set corpus to ["café 日本語", "café", "tea"]
    set ranked to B.rank_corpus("CAFÉ", corpus)
    expect ranked[0].index to be 1
    expect ranked[0].score > ranked[1].score to be yes
    expect ranked[1].score > 0 to be yes
    expect ranked[2].score to be 0
end

test "rank_corpus rejects malformed inputs and bad limits"
    import ai_bm25_rank to B
    set query_caught to no
    set corpus_caught to no
    set options_caught to no
    set negative_caught to no
    set fraction_caught to no
    set text_caught to no
    try
        B.rank_corpus(5, ["cat"])
    catch problem
        set query_caught to yes
    end
    try
        B.rank_corpus("cat", "not a corpus")
    catch problem
        set corpus_caught to yes
    end
    try
        B.rank_corpus("cat", ["cat"], 5)
    catch problem
        set options_caught to yes
    end
    try
        B.rank_corpus("cat", ["cat"], {limit: -1})
    catch problem
        set negative_caught to yes
    end
    try
        B.rank_corpus("cat", ["cat"], {limit: 1.5})
    catch problem
        set fraction_caught to yes
    end
    try
        B.rank_corpus("cat", ["cat"], {limit: "one"})
    catch problem
        set text_caught to yes
    end
    expect query_caught to be yes
    expect corpus_caught to be yes
    expect options_caught to be yes
    expect negative_caught to be yes
    expect fraction_caught to be yes
    expect text_caught to be yes
end

test "public aliases delegate to the canonical functions"
    import ai_bm25_rank to B
    expect B.tokenise("Hello World") to be ["hello", "world"]
    set counts to B.term_frequencies("a a b")
    expect collections.field(counts, "a") to be 2
    expect math.abs(B.inverse_document_frequency("cat", ["cat", "dog"]) - B.idf("cat", ["cat", "dog"])) < 0.000000001 to be yes
    expect math.abs(B.score_document("cat", "cat dog", ["cat dog", "dog"]) - B.score_doc("cat", "cat dog", ["cat dog", "dog"])) < 0.000000001 to be yes
    expect math.abs(B.bm25_score("cat", "cat dog", ["cat dog", "dog"]) - B.score_doc("cat", "cat dog", ["cat dog", "dog"])) < 0.000000001 to be yes
    set ranked to B.rank_documents("cat", ["dog", "cat"])
    expect ranked[0].index to be 1
    set alias_ranked to B.rank("cat", ["dog", "cat"])
    expect alias_ranked[0].index to be 1
end

test "a failed call leaves the module usable"
    import ai_bm25_rank to B
    set caught to no
    try
        B.tokenize("text", {min_length: -1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect B.tokenize("Hello World") to be ["hello", "world"]
    set counts to B.term_freq("a a b")
    expect collections.field(counts, "a") to be 2
    expect math.abs(B.score_doc("cat", "cat dog", ["cat dog", "dog"]) - 0.6027366787477785) < 0.000000001 to be yes
end

test "idf validates options for the numeric count form"
    import ai_bm25_rank to B
    set options_caught to no
    set lower_caught to no
    set min_caught to no
    set fraction_caught to no
    set numbers_caught to no
    set stop_caught to no
    try
        B.idf(1, 3, 5)
    catch problem
        set options_caught to yes
    end
    try
        B.idf(1, 3, {lowercase: "maybe"})
    catch problem
        set lower_caught to yes
    end
    try
        B.idf(1, 3, {min_length: -1})
    catch problem
        set min_caught to yes
    end
    try
        B.idf(1, 3, {min_length: 1.5})
    catch problem
        set fraction_caught to yes
    end
    try
        B.idf(1, 3, {keep_numbers: "no"})
    catch problem
        set numbers_caught to yes
    end
    try
        B.idf(1, 3, {stopwords: [5]})
    catch problem
        set stop_caught to yes
    end
    expect options_caught to be yes
    expect lower_caught to be yes
    expect min_caught to be yes
    expect fraction_caught to be yes
    expect numbers_caught to be yes
    expect stop_caught to be yes
    expect math.abs(B.idf(1, 3, {lowercase: no}) - B.idf_from_counts(1, 3)) < 0.000000001 to be yes
end

test "tokenize rejects a fractional min_length"
    import ai_bm25_rank to B
    set caught to no
    try
        B.tokenize("text", {min_length: 1.5})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "idf rejects a negative document count"
    import ai_bm25_rank to B
    set from_counts_caught to no
    set numeric_caught to no
    try
        B.idf_from_counts(1, -1)
    catch problem
        set from_counts_caught to yes
    end
    try
        B.idf(1, -1)
    catch problem
        set numeric_caught to yes
    end
    expect from_counts_caught to be yes
    expect numeric_caught to be yes
end

test "score_doc accepts b at both valid boundaries"
    import ai_bm25_rank to B
    set corpus to ["cat cat dog", "cat", "dog dog dog dog dog dog"]
    expect math.abs(B.score_doc("cat", "cat cat dog", corpus, {b: 0}) - 0.6714337560653366) < 0.000000001 to be yes
    expect math.abs(B.score_doc("cat", "cat cat dog", corpus, {b: 1}) - 0.7014979540981129) < 0.000000001 to be yes
end

test "score_doc validates parameters even with an empty corpus"
    import ai_bm25_rank to B
    set k1_caught to no
    set b_caught to no
    set idf_caught to no
    try
        B.score_doc("cat", "cat", [], {k1: -1})
    catch problem
        set k1_caught to yes
    end
    try
        B.score_doc("cat", "cat", [], {b: 2})
    catch problem
        set b_caught to yes
    end
    try
        B.score_doc("cat", "cat", [], {use_idf: "no"})
    catch problem
        set idf_caught to yes
    end
    expect k1_caught to be yes
    expect b_caught to be yes
    expect idf_caught to be yes
end

test "rank_corpus validates parameters even with an empty corpus"
    import ai_bm25_rank to B
    set limit_negative_caught to no
    set limit_fraction_caught to no
    set k1_caught to no
    set b_caught to no
    set idf_caught to no
    try
        B.rank_corpus("cat", [], {limit: -1})
    catch problem
        set limit_negative_caught to yes
    end
    try
        B.rank_corpus("cat", [], {limit: 1.5})
    catch problem
        set limit_fraction_caught to yes
    end
    try
        B.rank_corpus("cat", [], {k1: -1})
    catch problem
        set k1_caught to yes
    end
    try
        B.rank_corpus("cat", [], {b: 2})
    catch problem
        set b_caught to yes
    end
    try
        B.rank_corpus("cat", [], {use_idf: "no"})
    catch problem
        set idf_caught to yes
    end
    expect limit_negative_caught to be yes
    expect limit_fraction_caught to be yes
    expect k1_caught to be yes
    expect b_caught to be yes
    expect idf_caught to be yes
end

test "rank_corpus rejects a malformed corpus element"
    import ai_bm25_rank to B
    set caught to no
    try
        B.rank_corpus("cat", ["cat", 5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rank_corpus skips nothing limit aliases"
    import ai_bm25_rank to B
    set corpus to ["cat", "dog", "cat"]
    set limited to B.rank_corpus("cat", corpus, {top_k: 2})
    expect length(limited) to be 2
    expect limited[0].index to be 0
    expect limited[1].index to be 2
    set topk to B.rank_corpus("cat", corpus, {topk: 1})
    expect length(topk) to be 1
    expect topk[0].index to be 0
    set chained to B.rank_corpus("cat", corpus, {topk: 2})
    expect length(chained) to be 2
    set unlimited to B.rank_corpus("cat", corpus, {})
    expect length(unlimited) to be 3
end

test "ranking helpers do not mutate their inputs"
    import ai_bm25_rank to B
    set tokens to ["The", " CAT ", "dog"]
    set tokens_copy to ["The", " CAT ", "dog"]
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    set corpus_copy to ["cat cat dog", "cat dog dog", "bird bird bird"]
    set stopwords to ["the"]
    set options to {lowercase: yes, stopwords: stopwords}
    B.tokenize(tokens)
    B.idf("CAT", corpus)
    set ranked to B.rank_corpus("cat", corpus, options)
    expect tokens to be tokens_copy
    expect corpus to be corpus_copy
    expect stopwords to be ["the"]
    expect collections.field(options, "stopwords") to be ["the"]
    expect length(ranked) to be 3
end

test "rank_corpus keeps stable order across mixed and duplicate scores"
    import ai_bm25_rank to B
    set corpus to ["cat cat cat", "dog", "cat cat", "cat", "cat dog dog", "cat", "bird bird", "cat cat", "cat dog", "cat"]
    set ranked to B.rank_corpus("cat", corpus)
    expect length(ranked) to be 10
    expect ranked[0].index to be 0
    expect ranked[1].index to be 2
    expect ranked[2].index to be 7
    expect ranked[3].index to be 3
    expect ranked[4].index to be 5
    expect ranked[5].index to be 9
    expect ranked[6].index to be 8
    expect ranked[7].index to be 4
    expect ranked[8].index to be 1
    expect ranked[9].index to be 6
    expect math.abs(ranked[1].score - ranked[2].score) < 0.000000001 to be yes
    expect math.abs(ranked[3].score - ranked[4].score) < 0.000000001 to be yes
    expect math.abs(ranked[4].score - ranked[5].score) < 0.000000001 to be yes
    expect ranked[8].score to be 0
    expect ranked[9].score to be 0
end

test "explicit nothing option values fail closed"
    import ai_bm25_rank to B
    set caught to 0
    try
        B.tokenize("A B", {lowercase: nothing})
    catch problem
        set caught to caught + 1
    end
    try
        B.tokenize("a bb", {min_length: nothing})
    catch problem
        set caught to caught + 1
    end
    set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
    try
        B.score_doc("cat", "cat cat dog", corpus, {k1: nothing})
    catch problem
        set caught to caught + 1
    end
    try
        B.score_doc("cat", "cat cat dog", corpus, {b: nothing})
    catch problem
        set caught to caught + 1
    end
    try
        B.score_doc("cat", "cat cat dog", corpus, {use_idf: nothing})
    catch problem
        set caught to caught + 1
    end
    expect caught to be 5
    expect B.tokenize("the cat") to be ["the", "cat"]
    expect length(B.rank_corpus("cat", corpus, {})) to be 3
end

test "extreme k1 stays finite and out of range k1 is rejected"
    import ai_bm25_rank to B
    set corpus to ["cat cat", "cat", "dog"]
    set score to B.score_doc("cat", "cat cat", corpus, {k1: 1000000, b: 1})
    expect score > 0 to be yes
    expect score < 100 to be yes
    expect math.abs(score - B.score_doc("cat", "cat cat", corpus, {k1: 1000000, b: 1})) < 0.000000001 to be yes
    set high_caught to no
    set huge_caught to no
    try
        B.score_doc("cat", "cat", corpus, {k1: 1000001})
    catch problem
        set high_caught to yes
    end
    try
        B.score_doc("cat", "cat", corpus, {k1: 1e308})
    catch problem
        set huge_caught to yes
    end
    expect high_caught to be yes
    expect huge_caught to be yes
end

test "oversized text tokens and token lists are rejected before splitting"
    import ai_bm25_rank to B
    set long_text to "x"
    while length(long_text) <= 200000
        set long_text to long_text + long_text
    end
    set text_caught to no
    try
        B.tokenize(long_text)
    catch problem
        set text_caught to yes
    end
    set token_text to text.slice(long_text, 0, 4097)
    set token_caught to no
    try
        B.tokenize(token_text)
    catch problem
        set token_caught to yes
    end
    set token_list_caught to no
    try
        B.tokenize([token_text])
    catch problem
        set token_list_caught to yes
    end
    set too_many to []
    set index to 0
    while index < 20001
        append("too_many", "x")
        set index to index + 1
    end
    set list_caught to no
    try
        B.tokenize(too_many)
    catch problem
        set list_caught to yes
    end
    expect text_caught to be yes
    expect token_caught to be yes
    expect token_list_caught to be yes
    expect list_caught to be yes
end

test "oversized stopword lists and stopwords are rejected"
    import ai_bm25_rank to B
    set too_many to []
    set index to 0
    while index < 10001
        append("too_many", "x")
        set index to index + 1
    end
    set list_caught to no
    try
        B.tokenize("x", {stopwords: too_many})
    catch problem
        set list_caught to yes
    end
    set token to "x"
    while length(token) < 4096
        set token to token + token
    end
    set token to token + "x"
    set token_caught to no
    try
        B.tokenize("x", {stopwords: [token]})
    catch problem
        set token_caught to yes
    end
    expect list_caught to be yes
    expect token_caught to be yes
end

test "oversized corpora and queries are rejected"
    import ai_bm25_rank to B
    set docs to []
    set index to 0
    while index < 20001
        append("docs", "x")
        set index to index + 1
    end
    set docs_caught to no
    try
        B.rank_corpus("x", docs)
    catch problem
        set docs_caught to yes
    end
    set query to []
    set index to 0
    while index < 1025
        append("query", "q" + to_text(index))
        set index to index + 1
    end
    set query_caught to no
    try
        B.rank_corpus(query, ["x"])
    catch problem
        set query_caught to yes
    end
    expect docs_caught to be yes
    expect query_caught to be yes
end

test "oversized corpus token volume is rejected"
    import ai_bm25_rank to B
    set doc to []
    set index to 0
    while index < 10000
        append("doc", "x")
        set index to index + 1
    end
    set corpus to []
    set index to 0
    while index < 21
        append("corpus", doc)
        set index to index + 1
    end
    set caught to no
    try
        B.rank_corpus("x", corpus)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "stopword-filtered oversized corpus is rejected before per-token filtering"
    import ai_bm25_rank to B
    set doc to []
    set index to 0
    while index < 10000
        append("doc", "a")
        set index to index + 1
    end
    set corpus to []
    set index to 0
    while index < 21
        append("corpus", doc)
        set index to index + 1
    end
    set caught to no
    try
        B.rank_corpus("b", corpus, {stopwords: ["a"]})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect B.tokenize("still usable", {stopwords: ["a"]}) to be ["still", "usable"]
end

test "punctuation-only oversized corpus is rejected before regex splitting"
    import ai_bm25_rank to B
    set chunk to "!"
    while length(chunk) < 200000
        set chunk to chunk + chunk
    end
    set chunk to text.slice(chunk, 0, 200000)
    set corpus to []
    set index to 0
    while index < 11
        append("corpus", chunk)
        set index to index + 1
    end
    set caught to no
    try
        B.rank_corpus("cat", corpus)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect B.tokenize("still usable") to be ["still", "usable"]
end

test "excessive query and corpus work is rejected"
    import ai_bm25_rank to B
    set doc to []
    set index to 0
    while index < 10
        append("doc", "x")
        set index to index + 1
    end
    set corpus to []
    set index to 0
    while index < 401
        append("corpus", doc)
        set index to index + 1
    end
    set query to []
    set index to 0
    while index < 1024
        append("query", "z" + to_text(index))
        set index to index + 1
    end
    set caught to no
    try
        B.rank_corpus(query, corpus)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "tokenizer handles emoji and non-ASCII digits"
    import ai_bm25_rank to B
    expect B.tokenize("👋 hello 🌍") to be ["hello"]
    expect B.tokenize("١٢٣ abc") to be ["١٢٣", "abc"]
    expect B.tokenize("١٢٣ abc", {keep_numbers: no}) to be ["abc"]
end

test "token length boundary is inclusive"
    import ai_bm25_rank to B
    set chunk to "x"
    while length(chunk) < 4096
        set chunk to chunk + chunk
    end
    set exact to text.slice(chunk, 0, 4096)
    set tokens to B.tokenize(exact)
    expect length(tokens) to be 1
    expect length(tokens[0]) to be 4096
end

test "idf counts document frequency directly after tokenization"
    import ai_bm25_rank to B
    set corpus to ["cat dog", "cat bird", "cat", "dog"]
    expect math.abs(B.idf("cat", corpus) - B.idf_from_counts(3, 4)) < 0.000000001 to be yes
    expect math.abs(B.idf("dog", corpus) - B.idf_from_counts(2, 4)) < 0.000000001 to be yes
    expect math.abs(B.idf("zebra", corpus) - B.idf_from_counts(0, 4)) < 0.000000001 to be yes
end

test "term_freq handles a large token stream with stable counts and order"
    import ai_bm25_rank to B
    set tokens to []
    set index to 0
    while index < 2000
        append("tokens", "t" + to_text(index % 50))
        set index to index + 1
    end
    set counts to B.term_freq(tokens)
    set names to keys(counts)
    expect length(names) to be 50
    expect names[0] to be "t0"
    expect collections.field(counts, "t0") to be 40
    expect collections.field(counts, "t49") to be 40
    set total to 0
    for each name in names
        set total to total + collections.field(counts, name)
    end
    expect total to be 2000
end

test "rank_corpus scores long documents with repeated terms"
    import ai_bm25_rank to B
    set base to []
    set index to 0
    while index < 3000
        append("base", "cat")
        set index to index + 1
    end
    set other to []
    set index to 0
    while index < 3000
        append("other", "dog")
        set index to index + 1
    end
    set ranked to B.rank_corpus("cat", [base, other])
    expect ranked[0].index to be 0
    expect ranked[0].score > 0 to be yes
    expect ranked[1].score to be 0
end

test "rank_corpus scales to thousands of documents with stable ties"
    import ai_bm25_rank to B
    set corpus to []
    set index to 0
    while index < 2000
        if index % 2 is 0 then
            append("corpus", "cat cat dog alpha beta")
        else
            append("corpus", "cat dog dog alpha beta")
        end
        set index to index + 1
    end
    set ranked to B.rank_corpus("cat", corpus)
    expect length(ranked) to be 2000
    expect ranked[0].index to be 0
    expect math.abs(ranked[0].score - ranked[999].score) < 0.000000001 to be yes
    expect ranked[0].score > ranked[1000].score to be yes
    set position to 0
    while position < length(ranked) - 1
        expect ranked[position].score >= ranked[position + 1].score to be yes
        set position to position + 1
    end
end

test "duplicate, Unicode, and record-like stopwords are deduplicated safely"
    import ai_bm25_rank to B
    expect B.tokenize("The 世界 the THE", {stopwords: ["the", "THE", "世界", "the"]}) to be []
    expect B.tokenize("the cat", {stopwords: ["the", "the"]}) to be ["cat"]
    expect B.tokenize(["42", "keep", "a b"], {stopwords: ["42", "a b", "42"]}) to be ["keep"]
end

test "max-document corpus with stopwords completes inside the budget"
    import ai_bm25_rank to B
    set stopwords to []
    set index to 0
    while index < 200
        append("stopwords", "stop" + to_text(index))
        set index to index + 1
    end
    set corpus to []
    set index to 0
    while index < 20000
        append("corpus", "a")
        set index to index + 1
    end
    set ranked to B.rank_corpus("a", corpus, {stopwords: stopwords})
    expect length(ranked) to be 20000
    expect ranked[0].index to be 0
    expect ranked[19999].index to be 19999
    expect ranked[0].score > 0 to be yes
end

test "large stopword lists do not multiply per-token cost"
    import ai_bm25_rank to B
    set stopwords to []
    set index to 0
    while index < 600
        append("stopwords", "stop" + to_text(index))
        set index to index + 1
    end
    set corpus to []
    set index to 0
    while index < 2000
        append("corpus", "a a a a a a a a a a")
        set index to index + 1
    end
    set caught to no
    set ranked to []
    try
        set ranked to B.rank_corpus("a", corpus, {stopwords: stopwords})
    catch problem
        set caught to yes
    end
    expect caught to be no
    expect length(ranked) to be 2000
    expect ranked[0].score > 0 to be yes
    expect B.tokenize("still usable") to be ["still", "usable"]
end

test "idf rejects counts above the documented finite maximum"
    import ai_bm25_rank to B
    set huge_n_caught to no
    set huge_df_caught to no
    set numeric_caught to no
    try
        B.idf_from_counts(0, 1e308)
    catch problem
        set huge_n_caught to yes
    end
    try
        B.idf_from_counts(1e308, 1e308)
    catch problem
        set huge_df_caught to yes
    end
    try
        B.idf(0, 1e308)
    catch problem
        set numeric_caught to yes
    end
    expect huge_n_caught to be yes
    expect huge_df_caught to be yes
    expect numeric_caught to be yes
    expect B.idf_from_counts(1, 3) > 0 to be yes
end

test "idf stays finite for counts at the documented maximum"
    import ai_bm25_rank to B
    set value to B.idf_from_counts(0, 4503599627370495)
    expect is_number(value) to be yes
    expect value > 0 to be yes
    expect value < 1000 to be yes
    expect math.abs(B.idf_from_counts(3, 3) - 0.13353139262452257) < 0.000000001 to be yes
end

test "corpus token boundary at exactly 20000 tokens is accepted"
    import ai_bm25_rank to B
    set doc to []
    set index to 0
    while index < 19999
        append("doc", "cat")
        set index to index + 1
    end
    append("doc", "dog")
    set ranked to B.rank_corpus("cat", [doc])
    expect length(ranked) to be 1
    expect ranked[0].score > 0 to be yes
end

test "idf rejects a multi-token term"
    import ai_bm25_rank to B
    set caught to no
    try
        B.idf("two words", ["two words here"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set list_caught to no
    try
        B.idf(["two", "words"], ["two words here"])
    catch problem
        set list_caught to yes
    end
    expect list_caught to be yes
end

test "term_freq respects stopwords min_length and keep_numbers options"
    import ai_bm25_rank to B
    set counts to B.term_freq("the cat and 123 dogs", {stopwords: ["the", "and"], min_length: 3, keep_numbers: no})
    expect keys(counts) to be ["cat", "dogs"]
    expect collections.field(counts, "cat") to be 1
    expect collections.field(counts, "dogs") to be 1
end

test "score_doc returns zero when query is fully filtered by stopwords"
    import ai_bm25_rank to B
    set corpus to ["cat dog", "dog bird"]
    expect B.score_doc("the and", "cat dog", corpus, {stopwords: ["the", "and"]}) to be 0
    expect B.score_doc(["the"], "cat dog", corpus, {stopwords: ["the"]}) to be 0
end

test "rank_corpus returns zero scores in corpus order when query is fully filtered"
    import ai_bm25_rank to B
    set corpus to ["alpha", "beta", "gamma"]
    set ranked to B.rank_corpus("the", corpus, {stopwords: ["the"]})
    expect length(ranked) to be 3
    expect ranked[0].index to be 0
    expect ranked[1].index to be 1
    expect ranked[2].index to be 2
    expect ranked[0].score to be 0
    expect ranked[1].score to be 0
    expect ranked[2].score to be 0
end

test "score_doc and rank_corpus handle empty token-list documents in corpus"
    import ai_bm25_rank to B
    set corpus to [[], ["cat"], []]
    expect B.score_doc("cat", [], corpus) to be 0
    expect B.score_doc("cat", ["cat"], corpus) > 0 to be yes
    set ranked to B.rank_corpus("cat", corpus)
    expect length(ranked) to be 3
    expect ranked[0].index to be 1
    expect ranked[1].score to be 0
    expect ranked[2].score to be 0
    expect ranked[1].index to be 0
    expect ranked[2].index to be 2
end

test "rank_corpus handles mixed text and token-list documents"
    import ai_bm25_rank to B
    set corpus to ["dog runs", ["cat", "runs"], "bird flies"]
    set ranked to B.rank_corpus("cat", corpus)
    expect ranked[0].index to be 1
    expect ranked[0].document to be ["cat", "runs"]
    expect ranked[0].score > 0 to be yes
end

test "tokenize min_length zero keeps empty-string-free tokens and boundary is inclusive"
    import ai_bm25_rank to B
    expect B.tokenize("a bb ccc", {min_length: 0}) to be ["a", "bb", "ccc"]
    expect B.tokenize("a bb ccc", {min_length: 1}) to be ["a", "bb", "ccc"]
    expect B.tokenize("a bb ccc", {min_length: 3}) to be ["ccc"]
end

test "tokenize rejects non-boolean keep_numbers and malformed numeric options"
    import ai_bm25_rank to B
    set keep_caught to no
    set min_text_caught to no
    try
        B.tokenize("abc 123", {keep_numbers: 1})
    catch problem
        set keep_caught to yes
    end
    try
        B.tokenize("abc 123", {min_length: "1"})
    catch problem
        set min_text_caught to yes
    end
    expect keep_caught to be yes
    expect min_text_caught to be yes
end

test "score_doc rejects malformed corpus elements and token items"
    import ai_bm25_rank to B
    set corpus_item_caught to no
    set doc_token_caught to no
    set query_token_caught to no
    try
        B.score_doc("cat", "cat", ["ok", 5])
    catch problem
        set corpus_item_caught to yes
    end
    try
        B.score_doc("cat", ["ok", 5], ["ok"])
    catch problem
        set doc_token_caught to yes
    end
    try
        B.score_doc(["ok", 5], "ok", ["ok"])
    catch problem
        set query_token_caught to yes
    end
    expect corpus_item_caught to be yes
    expect doc_token_caught to be yes
    expect query_token_caught to be yes
end

test "rank_corpus rejects malformed query token items"
    import ai_bm25_rank to B
    set caught to no
    try
        B.rank_corpus(["cat", 5], ["cat"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "idf handles a corpus of only empty documents"
    import ai_bm25_rank to B
    set expected to B.idf_from_counts(0, 3)
    expect math.abs(B.idf("cat", ["", "", ""]) - expected) < 0.000000001 to be yes
    expect math.abs(B.idf("cat", [[], []]) - B.idf_from_counts(0, 2)) < 0.000000001 to be yes
end

test "score_doc with all-zero-length corpus documents stays finite"
    import ai_bm25_rank to B
    set corpus to ["", "", ""]
    expect B.score_doc("cat", "", corpus) to be 0
    expect B.score_doc("cat", "cat", corpus) > 0 to be yes
end

test "aliases accept options and preserve behavior"
    import ai_bm25_rank to B
    expect B.tokenise("The CAT", {lowercase: no}) to be ["The", "CAT"]
    set counts to B.term_frequencies("the the cat", {stopwords: ["the"]})
    expect keys(counts) to be ["cat"]
    expect math.abs(B.inverse_document_frequency("CAT", ["cat", "dog"], {lowercase: yes}) - B.idf("CAT", ["cat", "dog"], {lowercase: yes})) < 0.000000001 to be yes
    expect math.abs(B.bm25_score("cat", "cat cat dog", ["cat cat dog", "cat dog dog", "bird bird bird"], {k1: 0, b: 0}) - B.score_doc("cat", "cat cat dog", ["cat cat dog", "cat dog dog", "bird bird bird"], {k1: 0, b: 0})) < 0.000000001 to be yes
    set ranked to B.rank("cat", ["dog", "cat", "cat"], {limit: 1})
    expect length(ranked) to be 1
    expect ranked[0].index to be 1
end

test "numeric idf rejects non-integer and negative document_frequency"
    import ai_bm25_rank to B
    set frac_caught to no
    set neg_caught to no
    try
        B.idf_from_counts(1.2, 3)
    catch problem
        set frac_caught to yes
    end
    try
        B.idf(-1, 3)
    catch problem
        set neg_caught to yes
    end
    expect frac_caught to be yes
    expect neg_caught to be yes
end

test "score_doc rejects non-number k1 and non-number b types distinctly"
    import ai_bm25_rank to B
    set k1_text_caught to no
    set b_text_caught to no
    try
        B.score_doc("cat", "cat", ["cat"], {k1: "1.5"})
    catch problem
        set k1_text_caught to yes
    end
    try
        B.score_doc("cat", "cat", ["cat"], {b: "0.75"})
    catch problem
        set b_text_caught to yes
    end
    expect k1_text_caught to be yes
    expect b_text_caught to be yes
end

test "tokenize handles empty stopwords string and whitespace-only stopwords"
    import ai_bm25_rank to B
    expect B.tokenize("the cat", {stopwords: ""}) to be ["the", "cat"]
    expect B.tokenize("the cat", {stopwords: "  ,  , the "}) to be ["cat"]
    expect B.tokenize("the cat", {stopwords: ["", "  ", "the"]}) to be ["cat"]
end

test "idf returns zero when single-token list term is filtered by stopwords"
    import ai_bm25_rank to B
    expect B.idf(["the"], ["the cat", "dog"], {stopwords: ["the"]}) to be 0
    expect B.idf("the", ["the cat", "dog"], {stopwords: ["the"]}) to be 0
end

test "term_freq on a list with only empty or whitespace tokens returns empty record"
    import ai_bm25_rank to B
    set counts to B.term_freq(["", "  ", "\t"])
    expect length(keys(counts)) to be 0
end

test "score_doc with k1 zero treats any presence as full term saturation"
    import ai_bm25_rank to B
    set corpus to ["cat", "cat cat cat", "dog"]
    set one to B.score_doc("cat", "cat", corpus, {k1: 0, b: 0})
    set many to B.score_doc("cat", "cat cat cat", corpus, {k1: 0, b: 0})
    expect math.abs(one - many) < 0.000000001 to be yes
    expect one > 0 to be yes
end

test "rank_corpus with limit larger than corpus returns full ranking"
    import ai_bm25_rank to B
    set ranked to B.rank_corpus("cat", ["dog", "cat"], {limit: 100})
    expect length(ranked) to be 2
    expect ranked[0].index to be 1
end

test "score_doc handles corpus with mixed empty and non-empty docs for avg length"
    import ai_bm25_rank to B
    set corpus to ["", "cat", ""]
    set score to B.score_doc("cat", "cat", corpus)
    expect score > 0 to be yes
    expect is_number(score) to be yes
end

test "tokenize accepts numeric-only text when keep_numbers defaults to yes"
    import ai_bm25_rank to B
    expect B.tokenize("123 456") to be ["123", "456"]
    set counts to B.term_freq("123 123")
    expect collections.field(counts, "x313233") to be 2
end

test "rank_corpus does not mutate query or corpus token lists"
    import ai_bm25_rank to B
    set query to ["Cat", "DOG"]
    set query_copy to ["Cat", "DOG"]
    set doc to ["Cat", "sat"]
    set doc_copy to ["Cat", "sat"]
    set corpus to [doc, ["dog", "ran"]]
    B.rank_corpus(query, corpus)
    expect query to be query_copy
    expect doc to be doc_copy
end
