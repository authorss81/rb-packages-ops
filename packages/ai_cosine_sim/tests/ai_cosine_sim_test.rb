// Tests for the ai_cosine_sim package.

test "dot_product multiplies matching components and adds them"
    import ai_cosine_sim to C
    expect C.dot_product([1, 2, 3], [4, 5, 6]) to be 32
end

test "dot_product handles negative and fractional values"
    import ai_cosine_sim to C
    expect C.dot_product([1.5, -2, 0], [-4, 0.5, 7]) to be -7
end

test "dot_product of orthogonal vectors is zero"
    import ai_cosine_sim to C
    expect C.dot_product([1, 0], [0, 1]) to be 0
    expect C.dot_product([1, 0, 0], [0, 0, 1]) to be 0
end

test "dot_product of a single component multiplies scalars"
    import ai_cosine_sim to C
    expect C.dot_product([7], [-3]) to be -21
end

test "dot_product is commutative"
    import ai_cosine_sim to C
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect C.dot_product(left, right) to be C.dot_product(right, left)
end

test "dot_product rejects malformed vectors"
    import ai_cosine_sim to C
    set mismatch to no
    try
        C.dot_product([1, 2], [1, 2, 3])
    catch problem
        set mismatch to yes
    end
    expect mismatch to be yes
    set non_list to no
    try
        C.dot_product("vector", [1, 2])
    catch problem
        set non_list to yes
    end
    expect non_list to be yes
    set bad_item to no
    try
        C.dot_product([1, "2"], [1, 2])
    catch problem
        set bad_item to yes
    end
    expect bad_item to be yes
    set empty to no
    try
        C.dot_product([], [])
    catch problem
        set empty to yes
    end
    expect empty to be yes
end

test "vector_norm of a 3-4-5 triangle is five"
    import ai_cosine_sim to C
    expect C.vector_norm([3, 4]) to be 5
    expect C.vector_norm([-3, -4]) to be 5
end

test "vector_norm of unit vectors is one and zero vector is zero"
    import ai_cosine_sim to C
    expect C.vector_norm([1, 0, 0]) to be 1
    expect C.vector_norm([0, 1, 0]) to be 1
    expect C.vector_norm([0, 0, 1]) to be 1
    expect C.vector_norm([0, 0, 0]) to be 0
end

test "vector_norm uses every component"
    import ai_cosine_sim to C
    expect C.vector_norm([2, 3, 6]) to be 7
    expect math.abs(C.vector_norm([1, 1, 1]) - math.sqrt(3)) < 0.000000001 to be yes
    expect C.vector_norm([-2, 3, -6]) to be 7
    expect C.vector_norm([-5]) to be 5
end

test "vector_norm rejects malformed vectors"
    import ai_cosine_sim to C
    set empty to no
    try
        C.vector_norm([])
    catch problem
        set empty to yes
    end
    expect empty to be yes
    set non_list to no
    try
        C.vector_norm(5)
    catch problem
        set non_list to yes
    end
    expect non_list to be yes
    set bad_item to no
    try
        C.vector_norm([1, yes])
    catch problem
        set bad_item to yes
    end
    expect bad_item to be yes
end

test "vector_norm is stable for very large and very small finite magnitudes"
    import ai_cosine_sim to C
    set large_expected to math.sqrt(2) * 1e200
    set large_actual to C.vector_norm([1e200, 1e200])
    expect math.abs(large_actual - large_expected) / large_expected < 0.000000000001 to be yes
    set small_expected to math.sqrt(2) * 1e-200
    set small_actual to C.vector_norm([1e-200, 1e-200])
    expect math.abs(small_actual - small_expected) / small_expected < 0.000000000001 to be yes
end

test "normalize_vector returns a unit vector and does not modify input"
    import ai_cosine_sim to C
    set original to [3, 4]
    set unit to C.normalize_vector(original)
    expect original[0] to be 3
    expect original[1] to be 4
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
    expect math.abs(unit[1] - 0.8) < 0.000000001 to be yes
    expect math.abs(C.vector_norm(unit) - 1) < 0.000000001 to be yes
end

test "normalize_vector preserves direction for negative vectors"
    import ai_cosine_sim to C
    set unit to C.normalize_vector([-3, 0])
    expect math.abs(unit[0] + 1) < 0.000000001 to be yes
    expect unit[1] to be 0
end

test "normalize_vector handles large and small finite magnitudes"
    import ai_cosine_sim to C
    set large to C.normalize_vector([1e200, 1e200])
    expect math.abs(large[0] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(large[1] - math.sqrt(0.5)) < 0.000000001 to be yes
    set small to C.normalize_vector([1e-200, 1e-200])
    expect math.abs(small[0] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(small[1] - math.sqrt(0.5)) < 0.000000001 to be yes
    set mixed to C.normalize_vector([0, 1e-200])
    expect mixed[0] to be 0
    expect math.abs(mixed[1] - 1) < 0.000000001 to be yes
end

test "normalize_vector handles finite vectors whose norm exceeds the number range"
    import ai_cosine_sim to C
    set unit to C.normalize_vector([1.7e308, 1.7e308])
    expect math.abs(unit[0] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(unit[1] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(C.vector_norm(unit) - 1) < 0.000000001 to be yes
end

test "normalize_vector rejects malformed and zero vectors"
    import ai_cosine_sim to C
    set zero to no
    try
        C.normalize_vector([0, 0])
    catch problem
        set zero to yes
    end
    expect zero to be yes
    set empty to no
    try
        C.normalize_vector([])
    catch problem
        set empty to yes
    end
    expect empty to be yes
    set non_list to no
    try
        C.normalize_vector(nothing)
    catch problem
        set non_list to yes
    end
    expect non_list to be yes
    set bad_item to no
    try
        C.normalize_vector([1, [2]])
    catch problem
        set bad_item to yes
    end
    expect bad_item to be yes
end

test "cosine_similarity handles identical orthogonal and opposite vectors"
    import ai_cosine_sim to C
    expect math.abs(C.cosine_similarity([1, 2, 3], [1, 2, 3]) - 1) < 0.000000001 to be yes
    expect C.cosine_similarity([1, 0], [0, 1]) to be 0
    expect math.abs(C.cosine_similarity([1, 2], [-1, -2]) + 1) < 0.000000001 to be yes
end

test "cosine_similarity ignores magnitude and is symmetric"
    import ai_cosine_sim to C
    expect math.abs(C.cosine_similarity([1, 1], [10, 10]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([2, 0], [1, 1]) - math.sqrt(0.5)) < 0.000000001 to be yes
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect math.abs(C.cosine_similarity(left, right) - C.cosine_similarity(right, left)) < 0.000000001 to be yes
end

test "cosine_similarity of a single component is its sign product"
    import ai_cosine_sim to C
    expect C.cosine_similarity([5], [9]) to be 1
    expect C.cosine_similarity([5], [-9]) to be -1
end

test "cosine_similarity stays within minus one and one"
    import ai_cosine_sim to C
    set score to C.cosine_similarity([0.1, 0.2, 0.3], [-0.3, 0.2, 0.1])
    expect score <= 1 to be yes
    expect score >= -1 to be yes
end

test "cosine_similarity is stable for extreme finite magnitudes"
    import ai_cosine_sim to C
    expect math.abs(C.cosine_similarity([1e200, 1e200], [1e200, 1e200]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e200, 1e200], [-1e200, -1e200]) + 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e200, 0], [0, 1e200])) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e-200, 1e-200], [-1e-200, -1e-200]) + 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e200, 1e200], [1e-200, 1e-200]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([0, 1e-200], [0, 2e-200]) - 1) < 0.000000001 to be yes
end

test "cosine_similarity rejects malformed and zero vectors"
    import ai_cosine_sim to C
    set zero_left to no
    try
        C.cosine_similarity([0, 0], [1, 2])
    catch problem
        set zero_left to yes
    end
    expect zero_left to be yes
    set zero_right to no
    try
        C.cosine_similarity([1, 2], [0, 0])
    catch problem
        set zero_right to yes
    end
    expect zero_right to be yes
    set mismatch to no
    try
        C.cosine_similarity([1, 2], [1, 2, 3])
    catch problem
        set mismatch to yes
    end
    expect mismatch to be yes
    set non_list to no
    try
        C.cosine_similarity({x: 1, y: 2}, [1, 2])
    catch problem
        set non_list to yes
    end
    expect non_list to be yes
    set bad_item to no
    try
        C.cosine_similarity([1, 2], [1, nothing])
    catch problem
        set bad_item to yes
    end
    expect bad_item to be yes
    set empty to no
    try
        C.cosine_similarity([], [])
    catch problem
        set empty to yes
    end
    expect empty to be yes
end

test "rank_by_score orders candidates by descending cosine score"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([1, 0], [[0, 1], [1, 0], [0.6, 0.8]])
    expect length(ranked) to be 3
    expect ranked[0].index to be 1
    expect math.abs(ranked[0].score - 1) < 0.000000001 to be yes
    expect ranked[1].index to be 2
    expect math.abs(ranked[1].score - 0.6) < 0.000000001 to be yes
    expect ranked[1].vector[0] to be 0.6
    expect ranked[2].index to be 0
    expect math.abs(ranked[2].score) < 0.000000001 to be yes
end

test "rank_by_score keeps the original order for tied scores"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([1, 0], [[1, 0], [1, 0], [0, 1]])
    expect ranked[0].index to be 0
    expect ranked[1].index to be 1
    expect ranked[2].index to be 2
end

test "rank_by_score supports a limit number and option record"
    import ai_cosine_sim to C
    set corpus to [[0, 1], [1, 0], [0.6, 0.8]]
    expect length(C.rank_by_score([1, 0], corpus, 2)) to be 2
    expect C.rank_by_score([1, 0], corpus, 2)[0].index to be 1
    expect length(C.rank_by_score([1, 0], corpus, {limit: 1})) to be 1
    expect length(C.rank_by_score([1, 0], corpus, {top_k: 2})) to be 2
    expect length(C.rank_by_score([1, 0], corpus, {k: 3})) to be 3
    expect length(C.rank_by_score([1, 0], corpus, {limit: 0})) to be 0
    expect length(C.rank_by_score([1, 0], corpus, {limit: 99})) to be 3
end

test "rank_by_score handles an empty corpus"
    import ai_cosine_sim to C
    expect C.rank_by_score([1, 0], []) to be []
    expect C.rank_by_score([1, 0], [], {limit: 5}) to be []
    set empty to no
    try
        C.rank_by_score([], [])
    catch problem
        set empty to yes
    end
    expect empty to be yes
    set empty_limited to no
    try
        C.rank_by_score([], [], {limit: 5})
    catch problem
        set empty_limited to yes
    end
    expect empty_limited to be yes
    set non_list to no
    try
        C.rank_by_score("query", [])
    catch problem
        set non_list to yes
    end
    expect non_list to be yes
    set zero to no
    try
        C.rank_by_score([0, 0], [])
    catch problem
        set zero to yes
    end
    expect zero to be yes
    set zero_limited to no
    try
        C.rank_by_score([0, 0], [], 2)
    catch problem
        set zero_limited to yes
    end
    expect zero_limited to be yes
    set bad_item to no
    try
        C.rank_by_score([1, "0"], [])
    catch problem
        set bad_item to yes
    end
    expect bad_item to be yes
end

test "rank_by_score validates limits even for an empty corpus"
    import ai_cosine_sim to C
    set negative to no
    try
        C.rank_by_score([1, 0], [], {limit: -1})
    catch problem
        set negative to yes
    end
    expect negative to be yes
    set fractional to no
    try
        C.rank_by_score([1, 0], [], 1.5)
    catch problem
        set fractional to yes
    end
    expect fractional to be yes
    set bad_options to no
    try
        C.rank_by_score([1, 0], [], "one")
    catch problem
        set bad_options to yes
    end
    expect bad_options to be yes
end

test "rank_by_score returns normalized vectors while preserving original values"
    import ai_cosine_sim to C
    set original to [10, 0]
    set ranked to C.rank_by_score([1, 0], [original])
    expect length(ranked) to be 1
    expect math.abs(ranked[0].score - 1) < 0.000000001 to be yes
    expect math.abs(C.vector_norm(ranked[0].vector) - 1) < 0.000000001 to be yes
    expect math.abs(ranked[0].vector[0] - 1) < 0.000000001 to be yes
    expect ranked[0].vector[1] to be 0
    expect ranked[0].value to be original
    expect ranked[0].value[0] to be 10
    expect original[0] to be 10
end

test "rank_by_score normalizes finite candidates whose norm exceeds the number range"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([1.7e308, 1.7e308], [[1.7e308, 1.7e308]])
    expect length(ranked) to be 1
    expect math.abs(ranked[0].score - 1) < 0.000000001 to be yes
    expect math.abs(ranked[0].vector[0] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(ranked[0].vector[1] - math.sqrt(0.5)) < 0.000000001 to be yes
end

test "rank_by_score normalizes non-unit record vectors and keeps metadata"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([1, 0], [{id: "big", vector: [5, 0], tag: "t"}])
    expect ranked[0].value.id to be "big"
    expect ranked[0].value.tag to be "t"
    expect ranked[0].value.vector[0] to be 5
    expect math.abs(ranked[0].vector[0] - 1) < 0.000000001 to be yes
    expect ranked[0].vector[1] to be 0
    expect math.abs(C.vector_norm(ranked[0].vector) - 1) < 0.000000001 to be yes
end

test "rank_by_score ranks non-unit candidates by direction not magnitude"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([1, 0], [[100, 0], [0, 1], [6, 8]])
    expect ranked[0].index to be 0
    expect ranked[1].index to be 2
    expect ranked[2].index to be 1
    expect math.abs(ranked[0].vector[0] - 1) < 0.000000001 to be yes
    expect math.abs(ranked[1].vector[0] - 0.6) < 0.000000001 to be yes
    expect math.abs(ranked[1].vector[1] - 0.8) < 0.000000001 to be yes
end

test "rank_by_score accepts records that carry a vector"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([1, 0], [{id: "a", vector: [0, 1]}, {id: "b", vector: [1, 0]}])
    expect ranked[0].index to be 1
    expect math.abs(ranked[0].score - 1) < 0.000000001 to be yes
    expect ranked[0].vector[0] to be 1
    expect ranked[1].index to be 0
end

test "rank_by_score can rank a list of raw scores"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([0.2, 0.9, 0.5])
    expect ranked[0].index to be 1
    expect ranked[0].score to be 0.9
    expect ranked[1].index to be 2
    expect ranked[1].score to be 0.5
    expect ranked[2].index to be 0
    expect ranked[2].score to be 0.2
    expect length(C.rank_by_score([0.2, 0.9, 0.5], nothing, 2)) to be 2
end

test "rank_by_score can rank records that already carry a score"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([{id: "a", score: 0.3}, {id: "b", score: 0.8}])
    expect ranked[0].index to be 1
    expect ranked[0].score to be 0.8
    expect ranked[0].value.id to be "b"
    expect ranked[1].index to be 0
    expect math.abs(ranked[1].score - 0.3) < 0.000000001 to be yes
end

test "rank_by_score rejects malformed candidates and limits"
    import ai_cosine_sim to C
    set non_list to no
    try
        C.rank_by_score([1, 0], "corpus")
    catch problem
        set non_list to yes
    end
    expect non_list to be yes
    set bad_vector to no
    try
        C.rank_by_score([1, 0], [[1, 0], [1, "0"]])
    catch problem
        set bad_vector to yes
    end
    expect bad_vector to be yes
    set zero_vector to no
    try
        C.rank_by_score([1, 0], [[1, 0], [0, 0]])
    catch problem
        set zero_vector to yes
    end
    expect zero_vector to be yes
    set malformed_record to no
    try
        C.rank_by_score([1, 0], [{id: "a"}])
    catch problem
        set malformed_record to yes
    end
    expect malformed_record to be yes
    set negative_limit to no
    try
        C.rank_by_score([1, 0], [[1, 0]], -1)
    catch problem
        set negative_limit to yes
    end
    expect negative_limit to be yes
    set fractional_limit to no
    try
        C.rank_by_score([1, 0], [[1, 0]], 1.5)
    catch problem
        set fractional_limit to yes
    end
    expect fractional_limit to be yes
    set bad_options to no
    try
        C.rank_by_score([1, 0], [[1, 0]], "one")
    catch problem
        set bad_options to yes
    end
    expect bad_options to be yes
    set bad_score to no
    try
        C.rank_by_score([0.1, "high"])
    catch problem
        set bad_score to yes
    end
    expect bad_score to be yes
end

test "rank_by_score rejects dimension mismatch and empty candidate vectors"
    import ai_cosine_sim to C
    set mismatch to no
    try
        C.rank_by_score([1, 0], [[1, 0, 0]])
    catch problem
        set mismatch to yes
    end
    expect mismatch to be yes
    set empty_candidate to no
    try
        C.rank_by_score([1, 0], [[]])
    catch problem
        set empty_candidate to yes
    end
    expect empty_candidate to be yes
end

test "rank_by_score rejects score records without a numeric score"
    import ai_cosine_sim to C
    set missing to no
    try
        C.rank_by_score([{id: "a"}])
    catch problem
        set missing to yes
    end
    expect missing to be yes
    set non_numeric to no
    try
        C.rank_by_score([{id: "a", score: "high"}])
    catch problem
        set non_numeric to yes
    end
    expect non_numeric to be yes
end

test "aliases delegate to the canonical functions"
    import ai_cosine_sim to C
    expect C.dot([1, 2], [3, 4]) to be 11
    expect C.norm([3, 4]) to be 5
    expect math.abs(C.cosine([1, 0], [1, 0]) - 1) < 0.000000001 to be yes
    set unit to C.normalize([3, 4])
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
    set ranked to C.rank([1, 0], [[0, 1], [1, 0]])
    expect ranked[0].index to be 1
end

test "a failed call leaves the module usable"
    import ai_cosine_sim to C
    set caught to no
    try
        C.cosine_similarity([0, 0], [1, 1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.dot_product([1, 2], [3, 4]) to be 11
    expect C.vector_norm([3, 4]) to be 5
    set ranked to C.rank_by_score([1, 0], [[0, 1], [1, 0]])
    expect ranked[0].index to be 1
end

test "rank_by_score limit aliases skip nothing and support topk"
    import ai_cosine_sim to C
    set corpus to [[0, 1], [1, 0], [0.6, 0.8]]
    set skipped to C.rank_by_score([1, 0], corpus, {limit: nothing, top_k: 1})
    expect length(skipped) to be 1
    expect skipped[0].index to be 1
    expect length(C.rank_by_score([1, 0], corpus, {topk: 2})) to be 2
    expect length(C.rank_by_score([1, 0], corpus, {limit: nothing, topk: 1})) to be 1
    expect length(C.rank_by_score([1, 0], corpus, {limit: nothing})) to be 3
    expect length(C.rank_by_score([1, 0], corpus, {unknown: 1})) to be 3
end

test "rank_by_score rejects invalid limit aliases"
    import ai_cosine_sim to C
    set corpus to [[1, 0]]
    set bad_text to no
    try
        C.rank_by_score([1, 0], corpus, {limit: "x"})
    catch problem
        set bad_text to yes
    end
    expect bad_text to be yes
    set negative to no
    try
        C.rank_by_score([1, 0], corpus, {top_k: -1})
    catch problem
        set negative to yes
    end
    expect negative to be yes
    set fractional to no
    try
        C.rank_by_score([1, 0], corpus, {topk: 1.5})
    catch problem
        set fractional to yes
    end
    expect fractional to be yes
end

test "rank_by_score accepts embedding and vec candidate aliases"
    import ai_cosine_sim to C
    set by_embedding to C.rank_by_score([1, 0], [{id: "a", embedding: [0, 1]}, {id: "b", embedding: [1, 0]}])
    expect by_embedding[0].index to be 1
    expect by_embedding[0].value.id to be "b"
    expect by_embedding[0].vector[0] to be 1
    expect by_embedding[1].value.id to be "a"
    set by_vec to C.rank_by_score([1, 0], [{id: "a", vec: [0, 1]}, {id: "b", vec: [1, 0]}])
    expect by_vec[0].index to be 1
    expect by_vec[0].value.id to be "b"
    expect by_vec[0].vector[0] to be 1
end

test "rank_by_score falls through nothing candidate aliases"
    import ai_cosine_sim to C
    set ranked to C.rank_by_score([1, 0], [{id: "a", vector: nothing, embedding: [1, 0]}, {id: "b", vector: nothing, vec: [0, 1]}])
    expect ranked[0].value.id to be "a"
    expect ranked[0].vector[0] to be 1
    expect ranked[1].value.id to be "b"
end

test "rank_by_score rejects missing or invalid candidate aliases"
    import ai_cosine_sim to C
    set missing to no
    try
        C.rank_by_score([1, 0], [{id: "a", vector: nothing}])
    catch problem
        set missing to yes
    end
    expect missing to be yes
    set invalid_text to no
    try
        C.rank_by_score([1, 0], [{id: "a", embedding: "nope"}])
    catch problem
        set invalid_text to yes
    end
    expect invalid_text to be yes
    set invalid_item to no
    try
        C.rank_by_score([1, 0], [{id: "a", vec: [1, nothing]}])
    catch problem
        set invalid_item to yes
    end
    expect invalid_item to be yes
end

test "rank_by_score preserves the original record on the vector path"
    import ai_cosine_sim to C
    set corpus to [{id: "a", vector: [0, 1], tag: "left"}, {id: "b", vector: [1, 0], tag: "right"}]
    set ranked to C.rank_by_score([1, 0], corpus)
    expect ranked[0].index to be 1
    expect ranked[0].value.id to be "b"
    expect ranked[0].value.tag to be "right"
    expect ranked[0].value.vector[0] to be 1
    expect ranked[0].vector[0] to be 1
    expect ranked[1].index to be 0
    expect ranked[1].value.id to be "a"
    expect ranked[1].value.tag to be "left"
end

test "rank_by_score rejects malformed queries"
    import ai_cosine_sim to C
    set non_list to no
    try
        C.rank_by_score("query", [[1, 0]])
    catch problem
        set non_list to yes
    end
    expect non_list to be yes
    set empty to no
    try
        C.rank_by_score([], [[1, 0]])
    catch problem
        set empty to yes
    end
    expect empty to be yes
    set bad_item to no
    try
        C.rank_by_score([1, "0"], [[1, 0]])
    catch problem
        set bad_item to yes
    end
    expect bad_item to be yes
end

test "rank_by_score scores path handles negatives ties and record limits"
    import ai_cosine_sim to C
    set negatives to C.rank_by_score([-0.2, -0.9, -0.5])
    expect negatives[0].index to be 0
    expect negatives[1].index to be 2
    expect negatives[2].index to be 1
    set ties to C.rank_by_score([0.5, 0.5, 0.5])
    expect ties[0].index to be 0
    expect ties[1].index to be 1
    expect ties[2].index to be 2
    expect C.rank_by_score([], nothing) to be []
    expect length(C.rank_by_score([0.1, 0.9], nothing, {limit: 1})) to be 1
    expect C.rank_by_score([0.1, 0.9], nothing, {top_k: 1})[0].index to be 1
end

test "dot_product cosine_similarity and vector_norm do not mutate inputs"
    import ai_cosine_sim to C
    set left to [3, 4]
    set right to [0, 1]
    set dot to C.dot_product(left, right)
    set cos to C.cosine_similarity(left, right)
    set norm to C.vector_norm(left)
    expect dot to be 4
    expect math.abs(cos - 0.8) < 0.000000001 to be yes
    expect norm to be 5
    expect left[0] to be 3
    expect left[1] to be 4
    expect right[0] to be 0
    expect right[1] to be 1
    expect length(left) to be 2
    expect length(right) to be 2
end

test "normalize_vector accepts an already unit vector"
    import ai_cosine_sim to C
    set unit to C.normalize_vector([1, 0, 0])
    expect unit[0] to be 1
    expect unit[1] to be 0
    expect unit[2] to be 0
end

test "high dimensional metrics stay stable"
    import ai_cosine_sim to C
    set left to []
    set right to []
    set index to 0
    while index < 256
        set left to push(left, index + 1)
        set right to push(right, (index + 1) * 2)
        set index to index + 1
    end
    expect math.abs(C.cosine_similarity(left, right) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity(left, left) - 1) < 0.000000001 to be yes
    set unit to C.normalize_vector(left)
    expect math.abs(C.vector_norm(unit) - 1) < 0.000000001 to be yes
end

test "rank_by_score scales to thousands of candidates with stable ties"
    import ai_cosine_sim to C
    set corpus to []
    set index to 0
    while index < 2000
        if index % 2 is 0 then
            set corpus to push(corpus, [1, 0])
        else
            set corpus to push(corpus, [0, 1])
        end
        set index to index + 1
    end
    set ranked to C.rank_by_score([1, 0], corpus)
    expect length(ranked) to be 2000
    expect ranked[0].index to be 0
    expect ranked[1].index to be 2
    expect ranked[999].index to be 1998
    expect ranked[1000].index to be 1
    expect ranked[1999].index to be 1999
    expect length(C.rank_by_score([1, 0], corpus, {top_k: 10})) to be 10
end
