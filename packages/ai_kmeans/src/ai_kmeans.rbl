// ai_kmeans - pure Redblue K-Means clustering primitives.
//
// Points are non-empty lists of finite numbers and a data set is a non-empty
// list of equally sized points. Validation, malformed input, deterministic
// seeding, empty-cluster handling, and sqrt-scaled distance computation keep
// the public surface stable for edge cases. Farthest-first seeding compares
// distances directly and centroid means switch to an incremental form when a
// running coordinate sum could overflow, so extreme finite inputs stay usable.
module ai_kmeans
    constant AKM_SAFE_SQUARE to 1.0e100
    constant AKM_SAFE_SQUARE_LOW to 1.0e-100
    constant AKM_MAX_SUM to 1.0e308
    constant AKM_MAX_VECTOR_LENGTH to 1048576
    to _akm_fail(reason)
        assert(no, "ai_kmeans: " + reason)
        give back nothing
    end
    to _akm_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _akm_is_vector(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        if length(value) > AKM_MAX_VECTOR_LENGTH then
            give back no
        end
        for each akm_iv_item in value
            if not _akm_is_finite_number(akm_iv_item) then
                give back no
            end
        end
        give back yes
    end
    to _akm_is_vector_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        for each akm_ivl_item in value
            if not is_list(akm_ivl_item) then
                give back no
            end
        end
        give back yes
    end
    to _akm_vector(value, label)
        if not _akm_is_vector(value) then
            _akm_fail(label + " must be a non-empty list of numbers")
        end
        set akm_v_out to []
        for each akm_v_item in value
            set akm_v_out to push(akm_v_out, akm_v_item)
        end
        give back akm_v_out
    end
    to _akm_points(value)
        if not is_list(value) then
            _akm_fail("points must be a non-empty list of vectors")
        end
        if length(value) is 0 then
            _akm_fail("points must be a non-empty list of vectors")
        end
        set akm_p_out to []
        set akm_p_dim to -1
        for each akm_p_item in value
            set akm_p_vector to _akm_vector(akm_p_item, "each point")
            if akm_p_dim is -1 then
                set akm_p_dim to length(akm_p_vector)
            else if length(akm_p_vector) is not akm_p_dim then
                _akm_fail("all points must have the same dimension")
            end
            set akm_p_out to push(akm_p_out, akm_p_vector)
        end
        give back akm_p_out
    end
    to _akm_centroids(value, dim, label)
        if not is_list(value) then
            _akm_fail(label + " must be a non-empty list of vectors")
        end
        if length(value) is 0 then
            _akm_fail(label + " must be a non-empty list of vectors")
        end
        set akm_c_out to []
        for each akm_c_item in value
            set akm_c_vector to _akm_vector(akm_c_item, label)
            if length(akm_c_vector) is not dim then
                _akm_fail(label + " must use the same dimension as the points")
            end
            set akm_c_out to push(akm_c_out, akm_c_vector)
        end
        give back akm_c_out
    end
    to _akm_int(value, label)
        if not _akm_is_finite_number(value) then
            _akm_fail(label + " must be a whole number")
        end
        if value % 1 is not 0 then
            _akm_fail(label + " must be a whole number")
        end
        give back value
    end
    to _akm_number(value, label)
        if not _akm_is_finite_number(value) then
            _akm_fail(label + " must be a number")
        end
        give back value
    end
    to _akm_k(value, maximum, label)
        set akm_k_value to _akm_int(value, label)
        if akm_k_value < 1 then
            _akm_fail(label + " must be at least 1")
        end
        if akm_k_value > maximum then
            _akm_fail(label + " must not exceed the number of points")
        end
        give back akm_k_value
    end
    to _akm_assignments(value, count, clusters)
        if not is_list(value) then
            _akm_fail("assignments must be a list of cluster indexes")
        end
        if length(value) is not count then
            _akm_fail("assignments must have one entry per point")
        end
        set akm_a_out to []
        for each akm_a_item in value
            set akm_a_index to _akm_int(akm_a_item, "each assignment")
            if akm_a_index < 0 then
                _akm_fail("assignments must not be negative")
            end
            if clusters >= 0 then
                if akm_a_index >= clusters then
                    _akm_fail("assignment is outside the centroid range")
                end
            end
            set akm_a_out to push(akm_a_out, akm_a_index)
        end
        give back akm_a_out
    end
    to _akm_max_assignment(assignments)
        set akm_ma_max to -1
        for each akm_ma_item in assignments
            if akm_ma_item > akm_ma_max then
                set akm_ma_max to akm_ma_item
            end
        end
        give back akm_ma_max
    end
    to _akm_copy_vector(value)
        set akm_cv_out to []
        for each akm_cv_item in value
            set akm_cv_out to push(akm_cv_out, akm_cv_item)
        end
        give back akm_cv_out
    end
    to _akm_copy_vectors(value)
        set akm_cvs_out to []
        for each akm_cvs_item in value
            set akm_cvs_out to push(akm_cvs_out, _akm_copy_vector(akm_cvs_item))
        end
        give back akm_cvs_out
    end
    to _akm_copy_numbers(value)
        set akm_cn_out to []
        for each akm_cn_item in value
            set akm_cn_out to push(akm_cn_out, akm_cn_item)
        end
        give back akm_cn_out
    end
    to _akm_zero_vector(dim)
        set akm_zv_out to []
        set akm_zv_index to 0
        while akm_zv_index < dim
            set akm_zv_out to push(akm_zv_out, 0)
            set akm_zv_index to akm_zv_index + 1
        end
        give back akm_zv_out
    end
    to _akm_list_set(values, index, value)
        set akm_ls_out to []
        set akm_ls_position to 0
        for each akm_ls_item in values
            if akm_ls_position is index then
                set akm_ls_out to push(akm_ls_out, value)
            else
                set akm_ls_out to push(akm_ls_out, akm_ls_item)
            end
            set akm_ls_position to akm_ls_position + 1
        end
        give back akm_ls_out
    end
    to _akm_option(options, names, fallback)
        if is_record(options) then
            for each akm_o_name in names
                if akm_o_name is in keys(options) then
                    give back collections.field(options, akm_o_name)
                end
            end
        end
        give back fallback
    end
    to _akm_options(value)
        if value is nothing then
            give back {}
        end
        if not is_record(value) then
            _akm_fail("options must be a record when provided")
        end
        give back value
    end
    to _akm_int_option(options, names, fallback, label)
        set akm_io_value to _akm_option(options, names, fallback)
        set akm_io_int to _akm_int(akm_io_value, label)
        if akm_io_int < 1 then
            _akm_fail(label + " must be at least 1")
        end
        give back akm_io_int
    end
    to _akm_number_option(options, names, fallback, label)
        set akm_no_value to _akm_option(options, names, fallback)
        set akm_no_number to _akm_number(akm_no_value, label)
        if akm_no_number < 0 then
            _akm_fail(label + " must not be negative")
        end
        give back akm_no_number
    end
    to euclidean_dist(first, second)
        set akm_ed_first to _akm_vector(first, "first vector")
        set akm_ed_second to _akm_vector(second, "second vector")
        if length(akm_ed_first) is not length(akm_ed_second) then
            _akm_fail("vectors must have equal length")
        end
        set akm_ed_peak to 0
        set akm_ed_index to 0
        while akm_ed_index < length(akm_ed_first)
            set akm_ed_delta to math.abs(akm_ed_first[akm_ed_index] - akm_ed_second[akm_ed_index])
            if akm_ed_delta > akm_ed_peak then
                set akm_ed_peak to akm_ed_delta
            end
            set akm_ed_index to akm_ed_index + 1
        end
        if not _akm_is_finite_number(akm_ed_peak) then
            _akm_fail("distance exceeds the finite numeric range")
        end
        if akm_ed_peak is 0 then
            give back 0
        end
        set akm_ed_total to 0
        set akm_ed_index to 0
        if akm_ed_peak > 1.0e150 or akm_ed_peak < 1.0e-150 then
            while akm_ed_index < length(akm_ed_first)
                set akm_ed_scaled to (akm_ed_first[akm_ed_index] - akm_ed_second[akm_ed_index]) / akm_ed_peak
                set akm_ed_total to akm_ed_total + akm_ed_scaled * akm_ed_scaled
                set akm_ed_index to akm_ed_index + 1
            end
            set akm_ed_result to math.sqrt(akm_ed_total) * akm_ed_peak
            if not _akm_is_finite_number(akm_ed_result) then
                _akm_fail("distance exceeds the finite numeric range")
            end
            give back akm_ed_result
        end
        while akm_ed_index < length(akm_ed_first)
            set akm_ed_delta to akm_ed_first[akm_ed_index] - akm_ed_second[akm_ed_index]
            set akm_ed_total to akm_ed_total + akm_ed_delta * akm_ed_delta
            set akm_ed_index to akm_ed_index + 1
        end
        set akm_ed_result to math.sqrt(akm_ed_total)
        if not _akm_is_finite_number(akm_ed_result) then
            _akm_fail("distance exceeds the finite numeric range")
        end
        give back akm_ed_result
    end
    to assign_cluster(point, centroids)
        set akm_ac_point to _akm_vector(point, "point")
        set akm_ac_centroids to _akm_centroids(centroids, length(akm_ac_point), "centroids")
        set akm_ac_best to 0
        set akm_ac_best_distance to euclidean_dist(akm_ac_point, akm_ac_centroids[0])
        set akm_ac_index to 1
        while akm_ac_index < length(akm_ac_centroids)
            set akm_ac_distance to euclidean_dist(akm_ac_point, akm_ac_centroids[akm_ac_index])
            if akm_ac_distance < akm_ac_best_distance then
                set akm_ac_best_distance to akm_ac_distance
                set akm_ac_best to akm_ac_index
            end
            set akm_ac_index to akm_ac_index + 1
        end
        give back akm_ac_best
    end
    to assign_cluster_reversed(centroids, point)
        give back assign_cluster(point, centroids)
    end
    to assign_clusters(points, centroids)
        set akm_acs_points to _akm_points(points)
        set akm_acs_centroids to _akm_centroids(centroids, length(akm_acs_points[0]), "centroids")
        set akm_acs_out to []
        for each akm_acs_point in akm_acs_points
            set akm_acs_out to push(akm_acs_out, assign_cluster(akm_acs_point, akm_acs_centroids))
        end
        give back akm_acs_out
    end
    to _akm_nearest_distance(point, centroids)
        set akm_nd_best to euclidean_dist(point, centroids[0])
        set akm_nd_index to 1
        while akm_nd_index < length(centroids)
            set akm_nd_distance to euclidean_dist(point, centroids[akm_nd_index])
            if akm_nd_distance < akm_nd_best then
                set akm_nd_best to akm_nd_distance
            end
            set akm_nd_index to akm_nd_index + 1
        end
        give back akm_nd_best
    end
    to _akm_initial_first(points, k)
        set akm_if_out to []
        set akm_if_index to 0
        while akm_if_index < k
            set akm_if_out to push(akm_if_out, _akm_copy_vector(points[akm_if_index]))
            set akm_if_index to akm_if_index + 1
        end
        give back akm_if_out
    end
    to _akm_initial_farthest(points, k)
        set akm_ifa_out to []
        set akm_ifa_out to push(akm_ifa_out, _akm_copy_vector(points[0]))
        while length(akm_ifa_out) < k
            set akm_ifa_best to 0
            set akm_ifa_score to -1
            set akm_ifa_index to 0
            while akm_ifa_index < length(points)
                set akm_ifa_distance to _akm_nearest_distance(points[akm_ifa_index], akm_ifa_out)
                if akm_ifa_distance > akm_ifa_score then
                    set akm_ifa_score to akm_ifa_distance
                    set akm_ifa_best to akm_ifa_index
                end
                set akm_ifa_index to akm_ifa_index + 1
            end
            if akm_ifa_score <= 0 then
                set akm_ifa_best to length(akm_ifa_out) % length(points)
            end
            set akm_ifa_out to push(akm_ifa_out, _akm_copy_vector(points[akm_ifa_best]))
        end
        give back akm_ifa_out
    end
    to _akm_initial_kmeanspp(points, k)
        set akm_ik_out to []
        set akm_ik_out to push(akm_ik_out, _akm_copy_vector(points[0]))
        set akm_ik_seed to 42
        while length(akm_ik_out) < k
            set akm_ik_seed to akm_ik_seed * 16807 % 2147483647
            set akm_ik_distances to []
            set akm_ik_peak to 0
            for each akm_ik_point in points
                set akm_ik_distance to _akm_nearest_distance(akm_ik_point, akm_ik_out)
                if akm_ik_distance > akm_ik_peak then
                    set akm_ik_peak to akm_ik_distance
                end
                set akm_ik_distances to push(akm_ik_distances, akm_ik_distance)
            end
            set akm_ik_scale to 1
            if akm_ik_peak > AKM_SAFE_SQUARE then
                set akm_ik_scale to akm_ik_peak
            else if akm_ik_peak > 0 and akm_ik_peak < AKM_SAFE_SQUARE_LOW then
                set akm_ik_scale to akm_ik_peak
            end
            set akm_ik_weights to []
            set akm_ik_total to 0
            set akm_ik_index to 0
            while akm_ik_index < length(points)
                set akm_ik_normalized to akm_ik_distances[akm_ik_index] / akm_ik_scale
                set akm_ik_weight to akm_ik_normalized * akm_ik_normalized
                set akm_ik_weights to push(akm_ik_weights, akm_ik_weight)
                set akm_ik_total to akm_ik_total + akm_ik_weight
                set akm_ik_index to akm_ik_index + 1
            end
            set akm_ik_pick to length(akm_ik_out) % length(points)
            if akm_ik_total > 0 then
                set akm_ik_target to akm_ik_seed / 2147483647 * akm_ik_total
                set akm_ik_cumulative to 0
                set akm_ik_found to no
                set akm_ik_index to 0
                while akm_ik_index < length(points)
                    set akm_ik_cumulative to akm_ik_cumulative + akm_ik_weights[akm_ik_index]
                    if akm_ik_found is no and akm_ik_weights[akm_ik_index] > 0 and akm_ik_cumulative >= akm_ik_target then
                        set akm_ik_pick to akm_ik_index
                        set akm_ik_found to yes
                    end
                    set akm_ik_index to akm_ik_index + 1
                end
            end
            set akm_ik_out to push(akm_ik_out, _akm_copy_vector(points[akm_ik_pick]))
        end
        give back akm_ik_out
    end
    to _akm_initial_random(points, k)
        set akm_ir_out to []
        set akm_ir_used to []
        set akm_ir_seed to 987654321
        while length(akm_ir_out) < k
            set akm_ir_seed to akm_ir_seed * 16807 % 2147483647
            set akm_ir_pick to math.floor(akm_ir_seed / 2147483647 * length(points))
            while akm_ir_pick is in akm_ir_used
                set akm_ir_pick to (akm_ir_pick + 1) % length(points)
            end
            set akm_ir_used to push(akm_ir_used, akm_ir_pick)
            set akm_ir_out to push(akm_ir_out, _akm_copy_vector(points[akm_ir_pick]))
        end
        give back akm_ir_out
    end
    to _akm_initial(points, k, options)
        set akm_i_dim to length(points[0])
        set akm_i_explicit to _akm_option(options, ["centroids", "initial_centroids"], nothing)
        if is_record(options) then
            for each akm_i_seed_name in ["centroids", "initial_centroids"]
                if akm_i_seed_name is in keys(options) then
                    if collections.field(options, akm_i_seed_name) is nothing then
                        _akm_fail("initial centroids must be a non-empty list of vectors")
                    end
                    break
                end
            end
        end
        set akm_i_mode to _akm_option(options, ["init", "initialization"], "farthest")
        if akm_i_explicit is nothing and is_list(akm_i_mode) then
            set akm_i_explicit to akm_i_mode
            set akm_i_mode to "explicit"
        end
        if akm_i_explicit is not nothing then
            set akm_i_centroids to _akm_centroids(akm_i_explicit, akm_i_dim, "initial centroids")
            if length(akm_i_centroids) is not k then
                _akm_fail("initial centroids must contain exactly k vectors")
            end
            give back akm_i_centroids
        end
        if not is_text(akm_i_mode) then
            _akm_fail("init must be text, a centroid list, or omitted")
        end
        set akm_i_name to lowercase(text.trim(akm_i_mode))
        if akm_i_name is "first" or akm_i_name is "sample" then
            give back _akm_initial_first(points, k)
        end
        if akm_i_name is "kmeans++" or akm_i_name is "kmeanspp" or akm_i_name is "k-means++" or akm_i_name is "k-meanspp" then
            give back _akm_initial_kmeanspp(points, k)
        end
        if akm_i_name is "random" then
            give back _akm_initial_random(points, k)
        end
        if akm_i_name is "farthest" or akm_i_name is "farthestfirst" or akm_i_name is "farthest-first" or akm_i_name is "auto" then
            give back _akm_initial_farthest(points, k)
        end
        _akm_fail("unknown init mode: " + akm_i_mode)
        give back nothing
    end
    to _akm_vector_sum(first, second)
        set akm_vs_out to []
        set akm_vs_index to 0
        while akm_vs_index < length(first)
            set akm_vs_out to push(akm_vs_out, first[akm_vs_index] + second[akm_vs_index])
            set akm_vs_index to akm_vs_index + 1
        end
        give back akm_vs_out
    end
    to _akm_divide_vector(vector, divisor)
        set akm_dv_out to []
        for each akm_dv_item in vector
            set akm_dv_out to push(akm_dv_out, akm_dv_item / divisor)
        end
        give back akm_dv_out
    end
    to _akm_update_mean(mean, count, point)
        set akm_um_out to []
        set akm_um_new_count to count + 1
        set akm_um_old_weight to count / akm_um_new_count
        set akm_um_new_weight to 1 / akm_um_new_count
        set akm_um_index to 0
        while akm_um_index < length(mean)
            set akm_um_value to mean[akm_um_index] * akm_um_old_weight + point[akm_um_index] * akm_um_new_weight
            set akm_um_out to push(akm_um_out, akm_um_value)
            set akm_um_index to akm_um_index + 1
        end
        give back akm_um_out
    end
    to _akm_sum_safe(sum_vector, point)
        set akm_ss_index to 0
        while akm_ss_index < length(sum_vector)
            if math.abs(sum_vector[akm_ss_index]) > AKM_MAX_SUM - math.abs(point[akm_ss_index]) then
                give back no
            end
            set akm_ss_index to akm_ss_index + 1
        end
        give back yes
    end
    to compute_centroids(points, first, second, third)
        set akm_cc_points to _akm_points(points)
        set akm_cc_dim to length(akm_cc_points[0])
        set akm_cc_assignments to nothing
        set akm_cc_k to nothing
        set akm_cc_previous to nothing
        if is_number(first) then
            set akm_cc_k to _akm_k(first, length(akm_cc_points), "k")
            set akm_cc_assignments to _akm_assignments(second, length(akm_cc_points), akm_cc_k)
            set akm_cc_previous to third
        else
            set akm_cc_assignments to _akm_assignments(first, length(akm_cc_points), -1)
            if is_number(second) then
                set akm_cc_k to _akm_k(second, length(akm_cc_points), "k")
                set akm_cc_previous to third
            else if _akm_is_vector_list(second) then
                if third is not nothing then
                    _akm_fail("unexpected fourth argument when previous centroids are supplied third")
                end
                set akm_cc_previous to _akm_centroids(second, akm_cc_dim, "previous centroids")
                set akm_cc_k to length(akm_cc_previous)
            else if second is nothing then
                set akm_cc_k to _akm_max_assignment(akm_cc_assignments) + 1
                set akm_cc_previous to third
            else
                _akm_fail("k must be a whole number")
            end
        end
        if akm_cc_k < 1 then
            _akm_fail("k must be at least 1")
        end
        if akm_cc_k > length(akm_cc_points) then
            _akm_fail("k must not exceed the number of points")
        end
        set akm_cc_assignments to _akm_assignments(akm_cc_assignments, length(akm_cc_points), akm_cc_k)
        set akm_cc_previous_valid to no
        if akm_cc_previous is not nothing then
            if not _akm_is_vector_list(akm_cc_previous) then
                _akm_fail("previous centroids must be a non-empty list of vectors")
            end
            set akm_cc_previous to _akm_centroids(akm_cc_previous, akm_cc_dim, "previous centroids")
            if length(akm_cc_previous) is not akm_cc_k then
                _akm_fail("previous centroids must contain exactly k vectors")
            end
            set akm_cc_previous_valid to yes
        end
        set akm_cc_sums to []
        set akm_cc_counts to []
        set akm_cc_means to []
        set akm_cc_modes to []
        set akm_cc_cluster to 0
        while akm_cc_cluster < akm_cc_k
            set akm_cc_sums to push(akm_cc_sums, _akm_zero_vector(akm_cc_dim))
            set akm_cc_counts to push(akm_cc_counts, 0)
            set akm_cc_means to push(akm_cc_means, _akm_zero_vector(akm_cc_dim))
            set akm_cc_modes to push(akm_cc_modes, no)
            set akm_cc_cluster to akm_cc_cluster + 1
        end
        set akm_cc_index to 0
        while akm_cc_index < length(akm_cc_points)
            set akm_cc_cluster to akm_cc_assignments[akm_cc_index]
            set akm_cc_count to akm_cc_counts[akm_cc_cluster]
            if akm_cc_modes[akm_cc_cluster] then
                set akm_cc_means to _akm_list_set(akm_cc_means, akm_cc_cluster, _akm_update_mean(akm_cc_means[akm_cc_cluster], akm_cc_count, akm_cc_points[akm_cc_index]))
            else if akm_cc_count is 0 or _akm_sum_safe(akm_cc_sums[akm_cc_cluster], akm_cc_points[akm_cc_index]) then
                set akm_cc_sums to _akm_list_set(akm_cc_sums, akm_cc_cluster, _akm_vector_sum(akm_cc_sums[akm_cc_cluster], akm_cc_points[akm_cc_index]))
            else
                set akm_cc_base to _akm_divide_vector(akm_cc_sums[akm_cc_cluster], akm_cc_count)
                set akm_cc_means to _akm_list_set(akm_cc_means, akm_cc_cluster, _akm_update_mean(akm_cc_base, akm_cc_count, akm_cc_points[akm_cc_index]))
                set akm_cc_modes to _akm_list_set(akm_cc_modes, akm_cc_cluster, yes)
            end
            set akm_cc_counts to _akm_list_set(akm_cc_counts, akm_cc_cluster, akm_cc_count + 1)
            set akm_cc_index to akm_cc_index + 1
        end
        set akm_cc_out to []
        set akm_cc_cluster to 0
        while akm_cc_cluster < akm_cc_k
            if akm_cc_counts[akm_cc_cluster] is 0 then
                if akm_cc_previous_valid then
                    set akm_cc_out to push(akm_cc_out, _akm_copy_vector(akm_cc_previous[akm_cc_cluster]))
                else
                    set akm_cc_fallback to akm_cc_cluster % length(akm_cc_points)
                    set akm_cc_out to push(akm_cc_out, _akm_copy_vector(akm_cc_points[akm_cc_fallback]))
                end
            else if akm_cc_modes[akm_cc_cluster] then
                set akm_cc_out to push(akm_cc_out, _akm_copy_vector(akm_cc_means[akm_cc_cluster]))
            else
                set akm_cc_out to push(akm_cc_out, _akm_divide_vector(akm_cc_sums[akm_cc_cluster], akm_cc_counts[akm_cc_cluster]))
            end
            set akm_cc_cluster to akm_cc_cluster + 1
        end
        give back akm_cc_out
    end
    to inertia(points, first, second)
        set akm_in_points to _akm_points(points)
        set akm_in_dim to length(akm_in_points[0])
        set akm_in_centroids to nothing
        set akm_in_assignments to nothing
        if first is nothing and _akm_is_vector_list(second) then
            set first to second
            set second to nothing
        end
        if _akm_is_vector_list(first) then
            set akm_in_centroids to _akm_centroids(first, akm_in_dim, "centroids")
            if second is nothing then
                set akm_in_assignments to assign_clusters(akm_in_points, akm_in_centroids)
            else
                set akm_in_assignments to _akm_assignments(second, length(akm_in_points), length(akm_in_centroids))
            end
        else if _akm_is_vector_list(second) then
            set akm_in_assignments to _akm_assignments(first, length(akm_in_points), -1)
            set akm_in_centroids to _akm_centroids(second, akm_in_dim, "centroids")
            if _akm_max_assignment(akm_in_assignments) >= length(akm_in_centroids) then
                _akm_fail("assignment is outside the centroid range")
            end
        else if second is nothing then
            set akm_in_assignments to _akm_assignments(first, length(akm_in_points), -1)
            set akm_in_centroids to compute_centroids(akm_in_points, akm_in_assignments)
        else
            _akm_fail("inertia requires centroids or assignments")
        end
        set akm_in_total to 0
        set akm_in_index to 0
        while akm_in_index < length(akm_in_points)
            set akm_in_cluster to akm_in_assignments[akm_in_index]
            set akm_in_distance to euclidean_dist(akm_in_points[akm_in_index], akm_in_centroids[akm_in_cluster])
            set akm_in_total to akm_in_total + akm_in_distance * akm_in_distance
            if not _akm_is_finite_number(akm_in_total) then
                _akm_fail("inertia exceeds the finite numeric range")
            end
            set akm_in_index to akm_in_index + 1
        end
        give back akm_in_total
    end
    to _akm_max_shift(previous, current)
        set akm_ms_max to 0
        set akm_ms_index to 0
        while akm_ms_index < length(previous)
            set akm_ms_shift to euclidean_dist(previous[akm_ms_index], current[akm_ms_index])
            if akm_ms_shift > akm_ms_max then
                set akm_ms_max to akm_ms_shift
            end
            set akm_ms_index to akm_ms_index + 1
        end
        give back akm_ms_max
    end
    to kmeans_fit(points, k, options)
        set akm_kf_points to _akm_points(points)
        set akm_kf_k to _akm_k(k, length(akm_kf_points), "k")
        set akm_kf_options to _akm_options(options)
        set akm_kf_max_iterations to _akm_int_option(akm_kf_options, ["max_iterations", "max_iter", "iterations"], 100, "max_iterations")
        set akm_kf_tolerance to _akm_number_option(akm_kf_options, ["tolerance", "tol"], 0.0001, "tolerance")
        set akm_kf_centroids to _akm_initial(akm_kf_points, akm_kf_k, akm_kf_options)
        set akm_kf_assignments to []
        set akm_kf_iterations to 0
        set akm_kf_converged to no
        while akm_kf_iterations < akm_kf_max_iterations
            set akm_kf_assignments to assign_clusters(akm_kf_points, akm_kf_centroids)
            set akm_kf_updated to compute_centroids(akm_kf_points, akm_kf_assignments, akm_kf_k, akm_kf_centroids)
            set akm_kf_shift to _akm_max_shift(akm_kf_centroids, akm_kf_updated)
            set akm_kf_centroids to akm_kf_updated
            set akm_kf_iterations to akm_kf_iterations + 1
            if akm_kf_shift <= akm_kf_tolerance then
                set akm_kf_converged to yes
                break
            end
        end
        set akm_kf_assignments to assign_clusters(akm_kf_points, akm_kf_centroids)
        set akm_kf_score to inertia(akm_kf_points, akm_kf_centroids, akm_kf_assignments)
        give back {k: akm_kf_k, centroids: akm_kf_centroids, cluster_centers: _akm_copy_vectors(akm_kf_centroids), cluster_centers_: _akm_copy_vectors(akm_kf_centroids), assignments: akm_kf_assignments, labels: _akm_copy_numbers(akm_kf_assignments), labels_: _akm_copy_numbers(akm_kf_assignments), inertia: akm_kf_score, inertia_: akm_kf_score, iterations: akm_kf_iterations, n_iter: akm_kf_iterations, n_iter_: akm_kf_iterations, converged: akm_kf_converged}
    end
    to predict(point, model)
        if is_record(model) then
            if "centroids" is in keys(model) then
                give back assign_cluster(point, model.centroids)
            end
            if "cluster_centers" is in keys(model) then
                give back assign_cluster(point, model.cluster_centers)
            end
            if "cluster_centers_" is in keys(model) then
                give back assign_cluster(point, model.cluster_centers_)
            end
        end
        if is_list(model) then
            give back assign_cluster(point, model)
        end
        _akm_fail("predict requires a fitted model or a centroid list")
        give back nothing
    end
    to silhouette_nearest(point, centroids)
        set akm_sn_point to _akm_vector(point, "point")
        set akm_sn_centroids to _akm_centroids(centroids, length(akm_sn_point), "centroids")
        if length(akm_sn_centroids) < 2 then
            _akm_fail("silhouette_nearest requires at least 2 centroids")
        end
        set akm_sn_own to assign_cluster(akm_sn_point, akm_sn_centroids)
        set akm_sn_best to -1
        set akm_sn_index to 0
        while akm_sn_index < length(akm_sn_centroids)
            if akm_sn_index is not akm_sn_own then
                set akm_sn_distance to euclidean_dist(akm_sn_point, akm_sn_centroids[akm_sn_index])
                if akm_sn_best < 0 or akm_sn_distance < akm_sn_best then
                    set akm_sn_best to akm_sn_distance
                end
            end
            set akm_sn_index to akm_sn_index + 1
        end
        give back akm_sn_best
    end
    export all
end
