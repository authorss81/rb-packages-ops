test "dot_product multiplies matching components and adds them"
    import ai_vector_sim to A
    expect A.dot_product([1, 2, 3], [4, 5, 6]) to be 32
end

test "dot_product handles negative and fractional values"
    import ai_vector_sim to A
    expect A.dot_product([1.5, -2, 0], [-4, 0.5, 7]) to be -7
end

test "dot_product of orthogonal vectors is zero"
    import ai_vector_sim to A
    expect A.dot_product([1, 0], [0, 1]) to be 0
    expect A.dot_product([1, 0, 0], [0, 0, 1]) to be 0
end

test "dot_product is commutative"
    import ai_vector_sim to A
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect A.dot_product(left, right) to be A.dot_product(right, left)
end

test "dot_product rejects vectors of different lengths"
    import ai_vector_sim to A
    set caught to no
    try
        A.dot_product([1, 2], [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects a non-list argument"
    import ai_vector_sim to A
    set caught to no
    try
        A.dot_product("vector", [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects a list with a non-number element"
    import ai_vector_sim to A
    set caught to no
    try
        A.dot_product([1, "2"], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects an empty vector"
    import ai_vector_sim to A
    set caught to no
    try
        A.dot_product([], [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "l2_distance of identical vectors is zero"
    import ai_vector_sim to A
    expect A.l2_distance([3, -4, 5], [3, -4, 5]) to be 0
end

test "l2_distance follows the euclidean formula"
    import ai_vector_sim to A
    expect A.l2_distance([0, 0], [3, 4]) to be 5
    expect A.l2_distance([1, 1], [4, 5]) to be 5
end

test "l2_distance is symmetric"
    import ai_vector_sim to A
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect A.l2_distance(left, right) to be A.l2_distance(right, left)
end

test "l2_distance handles fractional values approximately"
    import ai_vector_sim to A
    expect math.abs(A.l2_distance([0.5, 0.5], [1.5, 2.5]) - math.sqrt(5)) < 0.000000001 to be yes
end

test "l2_distance rejects vectors of different lengths"
    import ai_vector_sim to A
    set caught to no
    try
        A.l2_distance([1, 2, 3], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "l2_distance rejects a non-list argument"
    import ai_vector_sim to A
    set caught to no
    try
        A.l2_distance([1, 2], nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "l2_distance rejects a list with a non-number element"
    import ai_vector_sim to A
    set caught to no
    try
        A.l2_distance([1, 2], [1, yes])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vec scales a vector to unit length"
    import ai_vector_sim to A
    set unit to A.normalize_vec([3, 4])
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
    expect math.abs(unit[1] - 0.8) < 0.000000001 to be yes
end

test "normalize_vec returns a unit vector for a three dimensional input"
    import ai_vector_sim to A
    set unit to A.normalize_vec([0, 3, 4])
    expect unit[0] to be 0
    expect math.abs(unit[1] - 0.6) < 0.000000001 to be yes
    expect math.abs(unit[2] - 0.8) < 0.000000001 to be yes
end

test "normalize_vec keeps the direction of negative components"
    import ai_vector_sim to A
    set unit to A.normalize_vec([-3, 0])
    expect unit[0] to be -1
    expect unit[1] to be 0
end

test "normalize_vec leaves an already normalized vector unchanged"
    import ai_vector_sim to A
    set unit to A.normalize_vec([0, 0, 1])
    expect unit[0] to be 0
    expect unit[1] to be 0
    expect unit[2] to be 1
end

test "normalize_vec does not modify the input list"
    import ai_vector_sim to A
    set original to [3, 4]
    set unit to A.normalize_vec(original)
    expect original[0] to be 3
    expect original[1] to be 4
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
end

test "normalize_vec rejects the zero vector"
    import ai_vector_sim to A
    set caught to no
    try
        A.normalize_vec([0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vec rejects an empty vector"
    import ai_vector_sim to A
    set caught to no
    try
        A.normalize_vec([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vec rejects a non-list argument"
    import ai_vector_sim to A
    set caught to no
    try
        A.normalize_vec(5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vec rejects a list with a non-number element"
    import ai_vector_sim to A
    set caught to no
    try
        A.normalize_vec([1, "2"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_sim of identical vectors is one"
    import ai_vector_sim to A
    expect math.abs(A.cosine_sim([1, 2, 3], [1, 2, 3]) - 1) < 0.000000001 to be yes
end

test "cosine_sim of orthogonal vectors is zero"
    import ai_vector_sim to A
    expect A.cosine_sim([1, 0], [0, 1]) to be 0
    expect A.cosine_sim([1, 0, 0], [0, 1, 0]) to be 0
end

test "cosine_sim of opposite vectors is negative one"
    import ai_vector_sim to A
    expect math.abs(A.cosine_sim([1, 2], [-1, -2]) + 1) < 0.000000001 to be yes
end

test "cosine_sim ignores magnitude"
    import ai_vector_sim to A
    expect math.abs(A.cosine_sim([1, 1], [10, 10]) - 1) < 0.000000001 to be yes
    expect math.abs(A.cosine_sim([2, 0], [1, 1]) - math.sqrt(0.5)) < 0.000000001 to be yes
end

test "cosine_sim is symmetric"
    import ai_vector_sim to A
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect math.abs(A.cosine_sim(left, right) - A.cosine_sim(right, left)) < 0.000000001 to be yes
end

test "cosine_sim rejects a zero vector"
    import ai_vector_sim to A
    set caught to no
    try
        A.cosine_sim([0, 0], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_sim rejects vectors of different lengths"
    import ai_vector_sim to A
    set caught to no
    try
        A.cosine_sim([1, 2], [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_sim rejects a non-list argument"
    import ai_vector_sim to A
    set caught to no
    try
        A.cosine_sim({x: 1, y: 2}, [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_sim rejects a list with a non-number element"
    import ai_vector_sim to A
    set caught to no
    try
        A.cosine_sim([1, 2], [1, nothing])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k ranks cosine matches from most to least similar"
    import ai_vector_sim to A
    set results to A.top_k([1, 0], [[0, 1], [1, 0], [0.6, 0.8]], 2)
    expect length(results) to be 2
    expect results[0].index to be 1
    expect math.abs(results[0].score - 1) < 0.000000001 to be yes
    expect results[1].index to be 2
    expect math.abs(results[1].score - 0.6) < 0.000000001 to be yes
    expect results[1].vector[0] to be 0.6
end

test "top_k returns every match when k is larger than the corpus"
    import ai_vector_sim to A
    set results to A.top_k([1, 0], [[1, 0], [0, 1]], 10)
    expect length(results) to be 2
    expect results[0].index to be 0
    expect results[1].index to be 1
end

test "top_k with zero returns an empty list"
    import ai_vector_sim to A
    set results to A.top_k([1, 0], [[1, 0], [0, 1]], 0)
    expect length(results) to be 0
end

test "top_k with an empty corpus returns an empty list"
    import ai_vector_sim to A
    set results to A.top_k([1, 0], [], 3)
    expect length(results) to be 0
end

test "top_k keeps original order for tied scores"
    import ai_vector_sim to A
    set results to A.top_k([1, 0], [[1, 0], [1, 0], [0, 1]], 3)
    expect results[0].index to be 0
    expect results[1].index to be 1
    expect results[2].index to be 2
end

test "top_k can rank by euclidean distance"
    import ai_vector_sim to A
    set results to A.top_k([0, 0], [[3, 4], [1, 0], [0, 2]], 3, "l2")
    expect results[0].index to be 1
    expect results[0].score to be 1
    expect results[1].index to be 2
    expect results[1].score to be 2
    expect results[2].index to be 0
    expect results[2].score to be 5
end

test "top_k accepts a metric option record"
    import ai_vector_sim to A
    set results to A.top_k([0, 0], [[3, 4], [1, 0], [0, 2]], 2, {metric: "euclidean"})
    expect length(results) to be 2
    expect results[0].index to be 1
    expect results[1].index to be 2
end

test "top_k can rank by dot product"
    import ai_vector_sim to A
    set results to A.top_k([1, 0], [[1, 0], [0, 2], [2, 0]], 3, "dot")
    expect results[0].index to be 2
    expect results[1].index to be 0
    expect results[2].index to be 1
end

test "top_k metric names are case insensitive"
    import ai_vector_sim to A
    set results to A.top_k([0, 0], [[3, 4], [1, 0]], 1, "EUCLIDEAN")
    expect results[0].index to be 1
end

test "top_k rejects a negative k"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], [[1, 0]], -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k rejects a fractional k"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], [[1, 0]], 1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k rejects a non-number k"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], [[1, 0]], "one")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k rejects a non-list corpus"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], "corpus", 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k rejects a corpus with an invalid vector"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], [[1, 0], [1, "0"]], 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k rejects a zero vector in a cosine corpus"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], [[1, 0], [0, 0]], 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k rejects an unknown metric"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], [[1, 0]], 1, "manhattan")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "top_k rejects an invalid options value"
    import ai_vector_sim to A
    set caught to no
    try
        A.top_k([1, 0], [[1, 0]], 1, 5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "public aliases delegate to the canonical functions"
    import ai_vector_sim to A
    expect A.dot([1, 2], [3, 4]) to be 11
    expect A.euclidean_distance([0, 0], [3, 4]) to be 5
    expect math.abs(A.cosine_similarity([1, 0], [1, 0]) - 1) < 0.000000001 to be yes
    set unit to A.normalize([3, 4])
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
    set results to A.topk([1, 0], [[1, 0], [0, 1]], 1)
    expect results[0].index to be 0
end

test "a failed call leaves the module usable"
    import ai_vector_sim to A
    set caught to no
    try
        A.cosine_sim([0, 0], [1, 1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect A.dot_product([1, 2], [3, 4]) to be 11
    expect A.l2_distance([0, 0], [3, 4]) to be 5
end
