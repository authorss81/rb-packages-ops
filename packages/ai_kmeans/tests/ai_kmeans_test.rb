// Tests for the ai_kmeans package.
test "euclidean_dist computes the classic 3-4-5 distance"
    import ai_kmeans to K
    expect K.euclidean_dist([0, 0], [3, 4]) to be 5
    expect K.euclidean_dist([-1, -2], [2, 2]) to be 5
end
test "euclidean_dist of a point with itself is zero"
    import ai_kmeans to K
    expect K.euclidean_dist([1, 2, 3], [1, 2, 3]) to be 0
    expect K.euclidean_dist([0, 0, 0, 0], [0, 0, 0, 0]) to be 0
end
test "euclidean_dist uses every dimension"
    import ai_kmeans to K
    expect K.euclidean_dist([2, 3, 6], [0, 0, 0]) to be 7
    expect math.abs(K.euclidean_dist([1, 1, 1], [0, 0, 0]) - math.sqrt(3)) < 0.000000001 to be yes
end
test "euclidean_dist is symmetric"
    import ai_kmeans to K
    set first to [2, -3, 5.5]
    set second to [-7, 11, 13]
    expect math.abs(K.euclidean_dist(first, second) - K.euclidean_dist(second, first)) < 0.000000001 to be yes
end
test "euclidean_dist rejects mismatched, empty, and non-numeric vectors"
    import ai_kmeans to K
    set length_caught to no
    set empty_caught to no
    set text_caught to no
    try
        K.euclidean_dist([1, 2], [1, 2, 3])
    catch problem
        set length_caught to yes
    end
    try
        K.euclidean_dist([], [])
    catch problem
        set empty_caught to yes
    end
    try
        K.euclidean_dist([1, "2"], [1, 2])
    catch problem
        set text_caught to yes
    end
    expect length_caught to be yes
    expect empty_caught to be yes
    expect text_caught to be yes
end
test "assign_cluster picks the nearest centroid"
    import ai_kmeans to K
    set centroids to [[0, 0], [10, 10]]
    expect K.assign_cluster([0, 0], centroids) to be 0
    expect K.assign_cluster([1, 1], centroids) to be 0
    expect K.assign_cluster([9, 9], centroids) to be 1
    expect K.assign_cluster([10, 10], centroids) to be 1
end
test "assign_cluster breaks ties with the lowest index"
    import ai_kmeans to K
    expect K.assign_cluster([5, 0], [[0, 0], [10, 0]]) to be 0
    expect K.assign_cluster([0, 5], [[0, 0], [0, 10]]) to be 0
end
test "assign_cluster works in three dimensions"
    import ai_kmeans to K
    set centroids to [[0, 0, 0], [0, 0, 10], [10, 10, 10]]
    expect K.assign_cluster([1, 1, 1], centroids) to be 0
    expect K.assign_cluster([1, 1, 9], centroids) to be 1
    expect K.assign_cluster([9, 9, 9], centroids) to be 2
end
test "assign_clusters labels a whole data set"
    import ai_kmeans to K
    set points to [[0, 0], [0, 1], [10, 10], [10, 11]]
    expect K.assign_clusters(points, [[0, 0], [10, 10]]) to be [0, 0, 1, 1]
end
test "assign_cluster rejects bad points and centroids"
    import ai_kmeans to K
    set point_caught to no
    set centroid_caught to no
    set dimension_caught to no
    try
        K.assign_cluster([], [[0, 0]])
    catch problem
        set point_caught to yes
    end
    try
        K.assign_cluster([0, 0], [])
    catch problem
        set centroid_caught to yes
    end
    try
        K.assign_cluster([0, 0], [[0, 0, 0]])
    catch problem
        set dimension_caught to yes
    end
    expect point_caught to be yes
    expect centroid_caught to be yes
    expect dimension_caught to be yes
end
test "compute_centroids averages each cluster"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0], [10, 10], [12, 10]]
    set centroids to K.compute_centroids(points, [0, 0, 1, 1], 2)
    expect length(centroids) to be 2
    expect centroids[0][0] to be 1
    expect centroids[0][1] to be 0
    expect centroids[1][0] to be 11
    expect centroids[1][1] to be 10
end
test "compute_centroids handles singleton clusters"
    import ai_kmeans to K
    set points to [[1, 2], [3, 4], [5, 6]]
    set centroids to K.compute_centroids(points, [0, 1, 2], 3)
    expect centroids[0] to be [1, 2]
    expect centroids[1] to be [3, 4]
    expect centroids[2] to be [5, 6]
end
test "compute_centroids accepts k before the assignments"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0], [10, 10], [12, 10]]
    set centroids to K.compute_centroids(points, 2, [0, 0, 1, 1])
    expect centroids[0][0] to be 1
    expect centroids[1][0] to be 11
end
test "compute_centroids infers k when it is omitted"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0], [10, 10], [12, 10]]
    set centroids to K.compute_centroids(points, [0, 0, 1, 1])
    expect length(centroids) to be 2
    expect centroids[0][0] to be 1
    expect centroids[1][0] to be 11
end
test "compute_centroids keeps previous centroids for empty clusters"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0]]
    set previous to [[1, 0], [50, 50]]
    set centroids to K.compute_centroids(points, [0, 0], 2, previous)
    expect centroids[0][0] to be 1
    expect centroids[0][1] to be 0
    expect centroids[1] to be [50, 50]
end
test "compute_centroids supplies a deterministic fallback for empty clusters"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0]]
    set centroids to K.compute_centroids(points, [0, 0], 2)
    expect centroids[0][0] to be 1
    expect centroids[1] to be [2, 0]
end
test "compute_centroids rejects malformed assignments and k"
    import ai_kmeans to K
    set length_caught to no
    set range_caught to no
    set fraction_caught to no
    set k_caught to no
    try
        K.compute_centroids([[0, 0], [1, 1]], [0], 2)
    catch problem
        set length_caught to yes
    end
    try
        K.compute_centroids([[0, 0], [1, 1]], [0, 2], 2)
    catch problem
        set range_caught to yes
    end
    try
        K.compute_centroids([[0, 0], [1, 1]], [0, 0.5], 2)
    catch problem
        set fraction_caught to yes
    end
    try
        K.compute_centroids([[0, 0], [1, 1]], [0, 0], 3)
    catch problem
        set k_caught to yes
    end
    expect length_caught to be yes
    expect range_caught to be yes
    expect fraction_caught to be yes
    expect k_caught to be yes
end
test "inertia is the sum of squared distances to assigned centroids"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0]]
    expect K.inertia(points, [[1, 0]], [0, 0]) to be 2
end
test "inertia is zero when every point is its centroid"
    import ai_kmeans to K
    set points to [[0, 0], [10, 10]]
    expect K.inertia(points, [[0, 0], [10, 10]], [0, 1]) to be 0
end
test "inertia accepts assignments before centroids"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0]]
    expect K.inertia(points, [0, 0], [[1, 0]]) to be 2
end
test "inertia auto-assigns when assignments are omitted"
    import ai_kmeans to K
    set points to [[0, 0], [10, 10]]
    expect K.inertia(points, [[0, 0], [10, 10]]) to be 0
end
test "inertia rejects out-of-range assignments and missing centroids"
    import ai_kmeans to K
    set range_caught to no
    set missing_caught to no
    try
        K.inertia([[0, 0]], [[0, 0]], [1])
    catch problem
        set range_caught to yes
    end
    try
        K.inertia([[0, 0]], nothing, nothing)
    catch problem
        set missing_caught to yes
    end
    expect range_caught to be yes
    expect missing_caught to be yes
end
test "kmeans_fit separates two clear blobs"
    import ai_kmeans to K
    set points to [[0, 0], [0, 1], [1, 0], [1, 1], [10, 10], [10, 11], [11, 10], [11, 11]]
    set model to K.kmeans_fit(points, 2)
    expect length(model.centroids) to be 2
    expect length(model.assignments) to be 8
    expect model.assignments[0] to be model.assignments[1]
    expect model.assignments[0] to be model.assignments[2]
    expect model.assignments[0] to be model.assignments[3]
    expect model.assignments[4] to be model.assignments[5]
    expect model.assignments[4] to be model.assignments[6]
    expect model.assignments[4] to be model.assignments[7]
    expect model.assignments[0] is not model.assignments[4] to be yes
    expect math.abs(model.inertia - 4) < 0.000000001 to be yes
    expect model.converged to be yes
end
test "kmeans_fit with one cluster learns the global mean"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [2, 0], [4, 0]], 1)
    expect length(model.centroids) to be 1
    expect model.centroids[0][0] to be 2
    expect model.centroids[0][1] to be 0
    expect model.assignments to be [0, 0, 0]
    expect model.inertia to be 8
end
test "kmeans_fit with k equal to the point count has zero inertia"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [5, 5], [9, 1]], 3)
    expect length(model.centroids) to be 3
    expect model.inertia to be 0
end
test "kmeans_fit is deterministic for the same input"
    import ai_kmeans to K
    set points to [[0, 0], [1, 0], [9, 9], [10, 9]]
    set first to K.kmeans_fit(points, 2)
    set second to K.kmeans_fit(points, 2)
    expect first.assignments to be second.assignments
    expect first.centroids[0] to be second.centroids[0]
    expect first.centroids[1] to be second.centroids[1]
    expect first.inertia to be second.inertia
end
test "kmeans_fit exposes cluster_centers and labels aliases"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 10]], 2)
    expect model.cluster_centers[0] to be model.centroids[0]
    expect model.labels to be model.assignments
    expect model.k to be 2
end
test "kmeans_fit accepts explicit initial centroids"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 0]], 2, {centroids: [[0, 0], [10, 0]]})
    expect model.assignments to be [0, 1]
    expect model.inertia to be 0
    expect model.iterations to be 1
    expect model.converged to be yes
end
test "kmeans_fit accepts init as a centroid list"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 0]], 2, {init: [[0, 0], [10, 0]]})
    expect model.assignments to be [0, 1]
    expect model.inertia to be 0
end
test "kmeans_fit honours max_iterations"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [2, 0], [10, 0], [12, 0]], 2, {max_iterations: 1})
    expect model.iterations to be 1
end
test "kmeans_fit honours a large tolerance"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [2, 0], [10, 0], [12, 0]], 2, {tolerance: 1000})
    expect model.iterations to be 1
    expect model.converged to be yes
end
test "predict assigns points with a model or a centroid list"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 10]], 2)
    expect K.predict([9, 9], model) to be K.assign_cluster([9, 9], model.centroids)
    expect K.predict([0, 1], [[0, 0], [10, 10]]) to be 0
end
test "kmeans_fit rejects invalid k values"
    import ai_kmeans to K
    set zero_caught to no
    set negative_caught to no
    set fraction_caught to no
    set text_caught to no
    set too_large_caught to no
    try
        K.kmeans_fit([[0, 0]], 0)
    catch problem
        set zero_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], -1)
    catch problem
        set negative_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], 1.5)
    catch problem
        set fraction_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], "one")
    catch problem
        set text_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], 2)
    catch problem
        set too_large_caught to yes
    end
    expect zero_caught to be yes
    expect negative_caught to be yes
    expect fraction_caught to be yes
    expect text_caught to be yes
    expect too_large_caught to be yes
end
test "kmeans_fit rejects malformed data sets"
    import ai_kmeans to K
    set empty_caught to no
    set ragged_caught to no
    set text_caught to no
    set scalar_caught to no
    try
        K.kmeans_fit([], 1)
    catch problem
        set empty_caught to yes
    end
    try
        K.kmeans_fit([[0, 0], [1, 1, 1]], 1)
    catch problem
        set ragged_caught to yes
    end
    try
        K.kmeans_fit([[0, "0"]], 1)
    catch problem
        set text_caught to yes
    end
    try
        K.kmeans_fit([1, 2, 3], 1)
    catch problem
        set scalar_caught to yes
    end
    expect empty_caught to be yes
    expect ragged_caught to be yes
    expect text_caught to be yes
    expect scalar_caught to be yes
end
test "kmeans_fit rejects invalid options"
    import ai_kmeans to K
    set record_caught to no
    set iterations_caught to no
    set tolerance_caught to no
    set init_caught to no
    try
        K.kmeans_fit([[0, 0]], 1, "options")
    catch problem
        set record_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], 1, {max_iterations: 0})
    catch problem
        set iterations_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], 1, {tolerance: -1})
    catch problem
        set tolerance_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], 1, {init: "mystery"})
    catch problem
        set init_caught to yes
    end
    expect record_caught to be yes
    expect iterations_caught to be yes
    expect tolerance_caught to be yes
    expect init_caught to be yes
end
test "kmeans_fit rejects explicit centroids with the wrong size or dimension"
    import ai_kmeans to K
    set size_caught to no
    set dimension_caught to no
    try
        K.kmeans_fit([[0, 0], [1, 1]], 2, {centroids: [[0, 0]]})
    catch problem
        set size_caught to yes
    end
    try
        K.kmeans_fit([[0, 0], [1, 1]], 2, {centroids: [[0, 0], [1, 1, 1]]})
    catch problem
        set dimension_caught to yes
    end
    expect size_caught to be yes
    expect dimension_caught to be yes
end
test "assign_cluster requires the documented point-first order"
    import ai_kmeans to K
    set caught to no
    try
        K.assign_cluster([[0, 0], [10, 10]], [9, 9])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "assign_cluster_reversed accepts centroids before the point"
    import ai_kmeans to K
    expect K.assign_cluster_reversed([[0, 0], [10, 10]], [9, 9]) to be 1
end
test "assign_cluster rejects ambiguous vector-list arguments"
    import ai_kmeans to K
    set caught to no
    try
        K.assign_cluster([[0, 0], [10, 10]], [[0, 0], [10, 10]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "inertia can derive centroids from assignments alone"
    import ai_kmeans to K
    expect K.inertia([[0, 0], [2, 0]], [0, 0]) to be 2
end
test "kmeans_fit exposes scikit-learn style aliases"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 10]], 2)
    expect model.cluster_centers_[0] to be model.centroids[0]
    expect model.labels_ to be model.assignments
    expect model.inertia_ to be model.inertia
    expect model.n_iter to be model.iterations
    expect model.n_iter_ to be model.iterations
end
test "kmeans_fit init modes choose the expected seeds"
    import ai_kmeans to K
    set points to [[0, 0], [1, 0], [100, 0], [101, 0]]
    set first_model to K.kmeans_fit(points, 2, {init: "first", max_iterations: 1})
    expect first_model.centroids[0] to be [0, 0]
    expect math.abs(first_model.centroids[1][0] - 67.33333333333333) < 0.000000001 to be yes
    expect math.abs(first_model.centroids[1][1]) < 0.000000001 to be yes
    set pp_model to K.kmeans_fit(points, 2, {init: "kmeans++", max_iterations: 1})
    expect pp_model.centroids[0] to be [0.5, 0]
    expect pp_model.centroids[1] to be [100.5, 0]
    expect pp_model.converged to be no
    set pp_alias to K.kmeans_fit(points, 2, {init: "kmeanspp", max_iterations: 1})
    expect pp_alias.centroids[0] to be pp_model.centroids[0]
    expect pp_alias.centroids[1] to be pp_model.centroids[1]
end
test "kmeans_fit kmeans++ seeding is not an alias for farthest-first"
    import ai_kmeans to K
    set points to [[0, 0], [0.5, 0], [10, 0]]
    set pp_model to K.kmeans_fit(points, 2, {init: "kmeans++", max_iterations: 1})
    expect pp_model.centroids[0] to be [0, 0]
    expect pp_model.centroids[1] to be [5.25, 0]
    set farthest_model to K.kmeans_fit(points, 2, {init: "farthest", max_iterations: 1})
    expect farthest_model.centroids[0] to be [0.25, 0]
    expect farthest_model.centroids[1] to be [10, 0]
end
test "kmeans_fit accepts the initial_centroids alias"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 0]], 2, {initial_centroids: [[0, 0], [10, 0]]})
    expect model.assignments to be [0, 1]
    expect model.inertia to be 0
    expect model.iterations to be 1
    expect model.converged to be yes
end
test "kmeans_fit supports deterministic random and auto init modes"
    import ai_kmeans to K
    set points to [[0, 0], [1, 0], [100, 0], [101, 0]]
    set random_first to K.kmeans_fit(points, 2, {init: "random"})
    set random_second to K.kmeans_fit(points, 2, {init: "random"})
    expect random_first.centroids to be random_second.centroids
    expect random_first.assignments to be random_second.assignments
    set auto_model to K.kmeans_fit(points, 2, {init: "auto"})
    set farthest_model to K.kmeans_fit(points, 2, {init: "farthest"})
    expect auto_model.centroids to be farthest_model.centroids
    expect auto_model.assignments to be farthest_model.assignments
end
test "compute_centroids rejects malformed previous centroids"
    import ai_kmeans to K
    set length_caught to no
    set type_caught to no
    try
        K.compute_centroids([[0, 0], [2, 0]], [0, 0], 2, [[1, 0]])
    catch problem
        set length_caught to yes
    end
    try
        K.compute_centroids([[0, 0], [2, 0]], [0, 0], 2, "previous")
    catch problem
        set type_caught to yes
    end
    expect length_caught to be yes
    expect type_caught to be yes
end
test "silhouette_nearest returns the nearest other-centroid distance"
    import ai_kmeans to K
    expect K.silhouette_nearest([0, 0], [[0, 0], [10, 0], [0, 20]]) to be 10
    expect K.silhouette_nearest([9, 0], [[0, 0], [10, 0], [0, 20]]) to be 9
end
test "silhouette_nearest rejects fewer than two centroids"
    import ai_kmeans to K
    set caught to no
    try
        K.silhouette_nearest([0, 0], [[0, 0]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "empty data sets are rejected by every data-set API"
    import ai_kmeans to K
    set clusters_caught to no
    set centroids_caught to no
    set inertia_caught to no
    try
        K.assign_clusters([], [[0, 0]])
    catch problem
        set clusters_caught to yes
    end
    try
        K.compute_centroids([], [], 1)
    catch problem
        set centroids_caught to yes
    end
    try
        K.inertia([], [[0, 0]], [])
    catch problem
        set inertia_caught to yes
    end
    expect clusters_caught to be yes
    expect centroids_caught to be yes
    expect inertia_caught to be yes
end
test "kmeans_fit supports one dimensional points"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0], [2], [10], [12]], 2)
    expect length(model.centroids[0]) to be 1
    expect model.assignments[0] to be model.assignments[1]
    expect model.assignments[2] to be model.assignments[3]
    expect model.assignments[0] is not model.assignments[2] to be yes
    expect model.inertia to be 4
end
test "kmeans_fit handles all-identical points with k greater than one"
    import ai_kmeans to K
    set model to K.kmeans_fit([[5, 5], [5, 5], [5, 5]], 2)
    expect length(model.centroids) to be 2
    expect model.centroids[0] to be [5, 5]
    expect model.centroids[1] to be [5, 5]
    expect model.inertia to be 0
    expect model.converged to be yes
end
test "kmeans_fit reports non-convergence when max_iterations is reached"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [2, 0], [10, 0], [12, 0]], 2, {max_iterations: 1})
    expect model.iterations to be 1
    expect model.converged to be no
end
test "kmeans_fit rejects non-integer and text max_iterations"
    import ai_kmeans to K
    set fraction_caught to no
    set text_caught to no
    try
        K.kmeans_fit([[0, 0]], 1, {max_iterations: 1.5})
    catch problem
        set fraction_caught to yes
    end
    try
        K.kmeans_fit([[0, 0]], 1, {max_iterations: "ten"})
    catch problem
        set text_caught to yes
    end
    expect fraction_caught to be yes
    expect text_caught to be yes
end
test "kmeans_fit rejects non-numeric tolerance"
    import ai_kmeans to K
    set caught to no
    try
        K.kmeans_fit([[0, 0]], 1, {tolerance: "tight"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "predict rejects an invalid model"
    import ai_kmeans to K
    set nothing_caught to no
    set record_caught to no
    set text_caught to no
    try
        K.predict([0, 0], nothing)
    catch problem
        set nothing_caught to yes
    end
    try
        K.predict([0, 0], {foo: 1})
    catch problem
        set record_caught to yes
    end
    try
        K.predict([0, 0], "model")
    catch problem
        set text_caught to yes
    end
    expect nothing_caught to be yes
    expect record_caught to be yes
    expect text_caught to be yes
end
test "fitting and assignment do not modify their inputs"
    import ai_kmeans to K
    set points to [[0, 0], [10, 0]]
    set seeds to [[0, 0], [10, 0]]
    set assignments to [0, 1]
    set previous to [[-1, -1], [99, 99]]
    set model to K.kmeans_fit(points, 2, {centroids: seeds})
    expect points to be [[0, 0], [10, 0]]
    expect seeds to be [[0, 0], [10, 0]]
    set labels to K.assign_clusters(points, seeds)
    expect labels to be [0, 1]
    expect points to be [[0, 0], [10, 0]]
    expect seeds to be [[0, 0], [10, 0]]
    set computed to K.compute_centroids(points, assignments, 2, previous)
    expect length(computed) to be 2
    expect assignments to be [0, 1]
    expect previous to be [[-1, -1], [99, 99]]
end
test "a failed call leaves the module usable"
    import ai_kmeans to K
    set caught to no
    try
        K.kmeans_fit([], 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect K.euclidean_dist([0, 0], [3, 4]) to be 5
    expect K.assign_cluster([9, 9], [[0, 0], [10, 10]]) to be 1
    set model to K.kmeans_fit([[0, 0], [10, 10]], 2)
    expect model.inertia to be 0
end
test "euclidean_dist stays finite for very large coordinates"
    import ai_kmeans to K
    set big to 1.0e200
    expect K.euclidean_dist([big, 0], [0, 0]) to be big
    set diagonal to K.euclidean_dist([big, big], [0, 0])
    expect math.abs(diagonal - big * math.sqrt(2)) < big * 0.000000001 to be yes
end
test "euclidean_dist preserves very small coordinates without underflow"
    import ai_kmeans to K
    set tiny to 1.0e-200
    expect K.euclidean_dist([tiny, 0], [0, 0]) to be tiny
    set diagonal to K.euclidean_dist([tiny, tiny], [0, 0])
    expect diagonal > 0 to be yes
    expect math.abs(diagonal / tiny - math.sqrt(2)) < 0.000000001 to be yes
end
test "euclidean_dist handles mixed extreme magnitudes"
    import ai_kmeans to K
    set distance to K.euclidean_dist([1.0e-200, 1.0e200], [0, 0])
    expect distance > 0 to be yes
    expect math.abs(distance / 1.0e200 - 1) < 0.000000001 to be yes
end
test "euclidean_dist rejects booleans, scalars, records, and nested vectors"
    import ai_kmeans to K
    set bool_caught to no
    set scalar_caught to no
    set record_caught to no
    set nested_caught to no
    try
        K.euclidean_dist([yes], [1])
    catch problem
        set bool_caught to yes
    end
    try
        K.euclidean_dist(1, [1])
    catch problem
        set scalar_caught to yes
    end
    try
        K.euclidean_dist([{value: 1}], [1])
    catch problem
        set record_caught to yes
    end
    try
        K.euclidean_dist([[1]], [[1]])
    catch problem
        set nested_caught to yes
    end
    expect bool_caught to be yes
    expect scalar_caught to be yes
    expect record_caught to be yes
    expect nested_caught to be yes
end
test "kmeans_fit accepts integral floating point k values"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 10]], 2.0)
    expect length(model.centroids) to be 2
    expect model.assignments to be [0, 1]
    expect model.inertia to be 0
end
test "kmeans_fit accepts max_iter and tol aliases and ignores unknown options"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0], [10, 0], [12, 0]]
    set quick to K.kmeans_fit(points, 2, {max_iter: 1, tol: 1000, mystery: "ignored"})
    expect quick.iterations to be 1
    expect quick.converged to be yes
    set labelled to K.kmeans_fit(points, 2, {iterations: 2, tolerance: 0.0001})
    expect labelled.iterations to be 2
end
test "kmeans_fit accepts trimmed case-insensitive init aliases"
    import ai_kmeans to K
    set points to [[0, 0], [0.5, 0], [10, 0]]
    set hyphen to K.kmeans_fit(points, 2, {init: "k-means++", max_iterations: 1})
    set canonical to K.kmeans_fit(points, 2, {init: "  KMeans++  ", max_iterations: 1})
    expect hyphen.centroids to be canonical.centroids
    expect hyphen.assignments to be canonical.assignments
    set sample to K.kmeans_fit(points, 2, {init: "SAMPLE", max_iterations: 1})
    set first to K.kmeans_fit(points, 2, {init: "first", max_iterations: 1})
    expect sample.centroids to be first.centroids
    set dashed to K.kmeans_fit(points, 2, {init: " FARTHEST-FIRST ", max_iterations: 1})
    set farthest to K.kmeans_fit(points, 2, {init: "farthest", max_iterations: 1})
    expect dashed.centroids to be farthest.centroids
end
test "kmeans_fit rejects malformed explicit initial centroids"
    import ai_kmeans to K
    set empty_centroids to no
    set empty_init to no
    set scalar_init to no
    try
        K.kmeans_fit([[0, 0]], 1, {centroids: []})
    catch problem
        set empty_centroids to yes
    end
    try
        K.kmeans_fit([[0, 0]], 1, {init: []})
    catch problem
        set empty_init to yes
    end
    try
        K.kmeans_fit([[0, 0]], 1, {init: 42})
    catch problem
        set scalar_init to yes
    end
    expect empty_centroids to be yes
    expect empty_init to be yes
    expect scalar_init to be yes
end
test "explicit centroids take precedence over the init mode"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 0]], 2, {init: "first", centroids: [[10, 0], [0, 0]]})
    expect model.assignments to be [1, 0]
    expect model.converged to be yes
end
test "tolerance zero converges when the centroids are already stable"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 0]], 2, {centroids: [[0, 0], [10, 0]], tolerance: 0})
    expect model.iterations to be 1
    expect model.converged to be yes
end
test "compute_centroids supports every documented argument order with empty clusters"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0], [10, 10]]
    set assignments to [0, 0, 2]
    set previous to [[9, 9], [1, 0], [5, 5]]
    set k_first to K.compute_centroids(points, 3, assignments, previous)
    set k_middle to K.compute_centroids(points, assignments, 3, previous)
    set previous_last to K.compute_centroids(points, assignments, previous)
    expect k_first to be [[1, 0], [1, 0], [10, 10]]
    expect k_middle to be k_first
    expect previous_last to be k_first
end
test "compute_centroids falls back deterministically for a middle empty cluster"
    import ai_kmeans to K
    set centroids to K.compute_centroids([[0, 0], [2, 0], [10, 10]], [0, 0, 2], 3)
    expect centroids[0] to be [1, 0]
    expect centroids[1] to be [2, 0]
    expect centroids[2] to be [10, 10]
end
test "compute_centroids rejects a previous centroid with the wrong dimension"
    import ai_kmeans to K
    set dimension_caught to no
    set record_caught to no
    try
        K.compute_centroids([[0, 0], [2, 0]], [0, 0], 2, [[1, 0, 0], [2, 0, 0]])
    catch problem
        set dimension_caught to yes
    end
    try
        K.compute_centroids([[0, 0]], [0], {previous: [[0, 0]]})
    catch problem
        set record_caught to yes
    end
    expect dimension_caught to be yes
    expect record_caught to be yes
end
test "inertia accepts assignments in either argument position with empty clusters"
    import ai_kmeans to K
    set points to [[0, 0], [2, 0]]
    set centroids to [[1, 0], [99, 99]]
    expect K.inertia(points, [0, 0], centroids) to be 2
    expect K.inertia(points, centroids, [0, 0]) to be 2
end
test "inertia rejects negative, fractional, out-of-range, and mismatched assignments"
    import ai_kmeans to K
    set negative_caught to no
    set range_caught to no
    set fraction_caught to no
    set dimension_caught to no
    try
        K.inertia([[0, 0]], [-1], [[0, 0]])
    catch problem
        set negative_caught to yes
    end
    try
        K.inertia([[0, 0]], [1], [[0, 0]])
    catch problem
        set range_caught to yes
    end
    try
        K.inertia([[0, 0]], [0.5], [[0, 0]])
    catch problem
        set fraction_caught to yes
    end
    try
        K.inertia([[0, 0]], [0], [[0, 0, 0]])
    catch problem
        set dimension_caught to yes
    end
    expect negative_caught to be yes
    expect range_caught to be yes
    expect fraction_caught to be yes
    expect dimension_caught to be yes
end
test "silhouette_nearest rejects malformed points and centroids"
    import ai_kmeans to K
    set empty_point to no
    set empty_centroids to no
    set dimension_caught to no
    set record_caught to no
    try
        K.silhouette_nearest([], [[0, 0], [1, 1]])
    catch problem
        set empty_point to yes
    end
    try
        K.silhouette_nearest([0, 0], [])
    catch problem
        set empty_centroids to yes
    end
    try
        K.silhouette_nearest([0, 0], [[0, 0, 0], [1, 1, 1]])
    catch problem
        set dimension_caught to yes
    end
    try
        K.silhouette_nearest([0, 0], [{x: 0}, {x: 1}])
    catch problem
        set record_caught to yes
    end
    expect empty_point to be yes
    expect empty_centroids to be yes
    expect dimension_caught to be yes
    expect record_caught to be yes
end
test "predict accepts scikit-learn style centroid record fields with precedence"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [10, 10]], 2)
    expect K.predict([9, 9], {cluster_centers: model.centroids}) to be 1
    expect K.predict([9, 9], {cluster_centers_: model.centroids}) to be 1
    set both to {centroids: model.centroids, cluster_centers: [[0, 0], [0, 0]]}
    expect K.predict([9, 9], both) to be 1
end
test "assign_clusters scales to thousands of points with stable boundaries"
    import ai_kmeans to K
    set points to []
    set index to 0
    while index < 2000
        set point to [index % 200, 0]
        set points to push(points, point)
        set index to index + 1
    end
    set centroids to [[0, 0], [100, 0], [200, 0]]
    set labels to K.assign_clusters(points, centroids)
    expect length(labels) to be 2000
    expect labels[0] to be 0
    expect labels[51] to be 1
    expect labels[149] to be 1
    expect labels[151] to be 2
    set out_of_range to 0
    for each label in labels
        if label < 0 or label > 2 then
            set out_of_range to out_of_range + 1
        end
    end
    expect out_of_range to be 0
end
test "kmeans_fit converges on a larger three dimensional grid"
    import ai_kmeans to K
    set points to []
    set index to 0
    while index < 300
        set group to index % 3
        set step to math.floor(index / 3)
        set x to group * 100 + step % 10
        set y to group * 100 + math.floor(step / 10) % 10
        set z to group * 100
        set points to push(points, [x, y, z])
        set index to index + 1
    end
    set model to K.kmeans_fit(points, 3, {max_iterations: 100})
    expect length(model.centroids) to be 3
    expect length(model.assignments) to be 300
    expect model.converged to be yes
    expect model.inertia >= 0 to be yes
    expect model.inertia < 10000 to be yes
    expect K.euclidean_dist(model.centroids[0], model.centroids[1]) > 50 to be yes
    expect K.euclidean_dist(model.centroids[0], model.centroids[2]) > 50 to be yes
    expect K.euclidean_dist(model.centroids[1], model.centroids[2]) > 50 to be yes
end
test "kmeans_fit stays stable with many duplicate points"
    import ai_kmeans to K
    set points to []
    set index to 0
    while index < 100
        set points to push(points, [7, -3])
        set index to index + 1
    end
    set single to K.kmeans_fit(points, 1)
    expect single.centroids to be [[7, -3]]
    expect single.inertia to be 0
    expect single.converged to be yes
    set repeated to K.kmeans_fit(points, 3)
    expect length(repeated.centroids) to be 3
    expect repeated.centroids[0] to be [7, -3]
    expect repeated.centroids[1] to be [7, -3]
    expect repeated.centroids[2] to be [7, -3]
    expect repeated.inertia to be 0
    expect repeated.converged to be yes
end
test "kmeans_fit handles high dimensional points"
    import ai_kmeans to K
    set dimension to 128
    set points to []
    set index to 0
    while index < 12
        set point to []
        set axis to 0
        while axis < dimension
            set point to push(point, index * 100 + axis)
            set axis to axis + 1
        end
        set points to push(points, point)
        set index to index + 1
    end
    set model to K.kmeans_fit(points, 3, {max_iterations: 50})
    expect length(model.centroids) to be 3
    expect length(model.centroids[0]) to be dimension
    expect length(model.assignments) to be 12
    expect model.inertia >= 0 to be yes
    expect K.euclidean_dist(model.centroids[0], model.centroids[0]) to be 0
end
test "kmeans_fit handles a single high dimensional point"
    import ai_kmeans to K
    set point to []
    set index to 0
    while index < 64
        set point to push(point, index - 32)
        set index to index + 1
    end
    set model to K.kmeans_fit([point], 1)
    expect model.centroids to be [point]
    expect model.assignments to be [0]
    expect model.inertia to be 0
    expect model.converged to be yes
end
test "kmeans_fit terminates early when max_iterations is generous"
    import ai_kmeans to K
    set model to K.kmeans_fit([[0, 0], [0, 1], [10, 10], [10, 11]], 2, {max_iterations: 1000})
    expect model.converged to be yes
    expect model.iterations < 1000 to be yes
end
