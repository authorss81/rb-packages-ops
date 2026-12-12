// ai_cosine_sim — pure Redblue cosine similarity scoring and ranking.
//
// A vector is a non-empty list of finite numbers. Public functions validate
// their arguments, never modify them, and fail through Redblue's runtime
// assertion path so callers can recover with try/catch.
//
// Numerical stability:
//   Cosine similarity and normalization scale every component by the largest
//   component magnitude before squaring. This keeps very large and very small
//   finite vectors from overflowing or underflowing prematurely. Sums use
//   compensated (Kahan) accumulation so high-dimensional vectors keep accuracy.
//   Dot products and norms whose true result leaves the finite number range are
//   rejected with a catchable package error instead of leaking a non-finite
//   value.
//
// Hardening:
//   Inputs are checked for finiteness (NaN and infinity are rejected even if a
//   future runtime starts producing them), every vector is capped at
//   ACS_MAX_VECTOR_LENGTH entries so a single call stays inside the VM step
//   budget, and result lists use in-place append rather than copy-on-push so
//   large inputs stay linear.
//
// Ported conventions:
//   NumPy dot / linalg.norm           BSD-3-Clause  https://numpy.org
//   scikit-learn cosine_similarity    BSD-3-Clause  https://scikit-learn.org

module ai_cosine_sim
    constant ACS_MAX_VECTOR_LENGTH to 131072
    constant ACS_MAX_FINITE to 1.7976931348623157e308
    constant ACS_DOT_SCALE to math.pow(2, 0 - 600)
    constant ACS_DOT_UNSCALE to math.pow(2, 600)
    constant ACS_DOT_SUM_GUARD to math.pow(10, 308)
    constant ACS_DOT_SUM_SPLIT to math.pow(2, 0 - 600)
    constant ACS_DOT_MAX_POW2 to math.pow(2, 1023)

    to _acs_fail(reason)
        assert(no, "ai_cosine_sim: " + reason)
        give back nothing
    end

    to _acs_is_finite_number(value)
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

    to _acs_is_vector(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        if length(value) > ACS_MAX_VECTOR_LENGTH then
            give back no
        end
        for each acs_iv_item in value
            if not _acs_is_finite_number(acs_iv_item) then
                give back no
            end
        end
        give back yes
    end

    to _acs_vector(value)
        if is_list(value) then
            if length(value) > ACS_MAX_VECTOR_LENGTH then
                _acs_fail("vector must contain at most 131072 finite numbers")
            end
        end
        if not _acs_is_vector(value) then
            _acs_fail("vector must be a non-empty list of finite numbers")
        end
        set acs_v_copy to []
        for each acs_v_item in value
            append("acs_v_copy", acs_v_item)
        end
        give back acs_v_copy
    end

    to _acs_pair(first, second)
        set acs_p_first to _acs_vector(first)
        set acs_p_second to _acs_vector(second)
        if length(acs_p_first) is not length(acs_p_second) then
            _acs_fail("vectors must have equal length")
        end
        give back [acs_p_first, acs_p_second]
    end

    to _acs_max_abs(vector)
        set acs_ma_scale to 0
        for each acs_ma_item in vector
            set acs_ma_abs to math.abs(acs_ma_item)
            if acs_ma_abs > acs_ma_scale then
                set acs_ma_scale to acs_ma_abs
            end
        end
        give back acs_ma_scale
    end

    to _acs_clamp(value)
        if value > 1 then
            give back 1
        end
        if value < -1 then
            give back -1
        end
        give back value
    end

    to _acs_pow2_scale(value)
        if value > ACS_DOT_MAX_POW2 then
            give back ACS_DOT_MAX_POW2
        end
        set acs_p2_unit to 1
        if value > 1 then
            while acs_p2_unit < value
                set acs_p2_unit to acs_p2_unit * 2
            end
            give back acs_p2_unit
        end
        while acs_p2_unit > value
            set acs_p2_unit to acs_p2_unit / 2
        end
        if acs_p2_unit < value then
            set acs_p2_unit to acs_p2_unit * 2
        end
        give back acs_p2_unit
    end

    to _acs_fsum_insert(partials, value)
        set acs_fs_out to []
        set acs_fs_left to value
        for each acs_fs_part in partials
            if math.abs(acs_fs_left) < math.abs(acs_fs_part) then
                set acs_fs_swap to acs_fs_left
                set acs_fs_left to acs_fs_part
                set acs_fs_part to acs_fs_swap
            end
            set acs_fs_high to acs_fs_left + acs_fs_part
            set acs_fs_low to acs_fs_part - (acs_fs_high - acs_fs_left)
            if acs_fs_low is not 0 then
                append("acs_fs_out", acs_fs_low)
            end
            set acs_fs_left to acs_fs_high
        end
        append("acs_fs_out", acs_fs_left)
        give back acs_fs_out
    end

    to _acs_fsum(values)
        set acs_fsum_partials to []
        for each acs_fsum_item in values
            set acs_fsum_partials to _acs_fsum_insert(acs_fsum_partials, acs_fsum_item)
        end
        set acs_fsum_total to 0
        for each acs_fsum_part in acs_fsum_partials
            set acs_fsum_total to acs_fsum_total + acs_fsum_part
        end
        give back acs_fsum_total
    end

    to _acs_sum_values(values)
        set acs_sv_remaining to values
        set acs_sv_total to 0
        while length(acs_sv_remaining) > 0
            set acs_sv_max to _acs_max_abs(acs_sv_remaining)
            if acs_sv_max is 0 then
                give back acs_sv_total
            end
            if acs_sv_max <= ACS_DOT_SUM_GUARD / length(acs_sv_remaining) then
                give back acs_sv_total + _acs_fsum(acs_sv_remaining)
            end
            set acs_sv_scale to _acs_pow2_scale(acs_sv_max)
            set acs_sv_threshold to acs_sv_scale * ACS_DOT_SUM_SPLIT
            set acs_sv_high to []
            set acs_sv_low to []
            for each acs_sv_item in acs_sv_remaining
                if math.abs(acs_sv_item) >= acs_sv_threshold then
                    append("acs_sv_high", acs_sv_item)
                else
                    append("acs_sv_low", acs_sv_item)
                end
            end
            set acs_sv_normalized to []
            for each acs_sv_high_item in acs_sv_high
                append("acs_sv_normalized", acs_sv_high_item / acs_sv_scale)
            end
            set acs_sv_high_sum to _acs_fsum(acs_sv_normalized) * acs_sv_scale
            if not _acs_is_finite_number(acs_sv_high_sum) then
                _acs_fail("dot product is outside the finite number range")
            end
            set acs_sv_total to acs_sv_total + acs_sv_high_sum
            if not _acs_is_finite_number(acs_sv_total) then
                _acs_fail("dot product is outside the finite number range")
            end
            set acs_sv_remaining to acs_sv_low
        end
        give back acs_sv_total
    end

    to _acs_scaled_dot(first, second)
        set acs_sd_finite to []
        set acs_sd_huge to []
        set acs_sd_index to 0
        while acs_sd_index < length(first)
            set acs_sd_product to nothing
            set acs_sd_ok to no
            try
                set acs_sd_product to first[acs_sd_index] * second[acs_sd_index]
                set acs_sd_ok to yes
            catch acs_sd_problem
                set acs_sd_ok to no
            end
            set acs_sd_is_finite_product to no
            if acs_sd_ok is yes then
                if _acs_is_finite_number(acs_sd_product) then
                    set acs_sd_is_finite_product to yes
                end
            end
            if acs_sd_is_finite_product is yes then
                append("acs_sd_finite", acs_sd_product)
            else
                set acs_sd_left to first[acs_sd_index] * ACS_DOT_SCALE
                set acs_sd_right to second[acs_sd_index] * ACS_DOT_SCALE
                set acs_sd_scaled to acs_sd_left * acs_sd_right
                if not _acs_is_finite_number(acs_sd_scaled) then
                    _acs_fail("dot product is outside the finite number range")
                end
                append("acs_sd_huge", acs_sd_scaled)
            end
            set acs_sd_index to acs_sd_index + 1
        end
        if length(acs_sd_huge) is 0 then
            give back _acs_sum_values(acs_sd_finite)
        end
        set acs_sd_huge_total to _acs_fsum(acs_sd_huge)
        if acs_sd_huge_total is 0 then
            give back _acs_sum_values(acs_sd_finite)
        end
        set acs_sd_finite_scaled to []
        for each acs_sd_finite_item in acs_sd_finite
            append("acs_sd_finite_scaled", (acs_sd_finite_item * ACS_DOT_SCALE) * ACS_DOT_SCALE)
        end
        set acs_sd_combined to acs_sd_huge_total + _acs_fsum(acs_sd_finite_scaled)
        if acs_sd_combined is 0 then
            give back 0
        end
        set acs_sd_candidate to nothing
        set acs_sd_ok to no
        try
            set acs_sd_candidate to (acs_sd_combined * ACS_DOT_UNSCALE) * ACS_DOT_UNSCALE
            set acs_sd_ok to yes
        catch acs_sd_problem
            set acs_sd_ok to no
        end
        if acs_sd_ok is yes then
            if _acs_is_finite_number(acs_sd_candidate) then
                give back acs_sd_candidate
            end
        end
        give back _acs_fail("dot product is outside the finite number range")
    end

    to _acs_limit_value(value)
        if not _acs_is_finite_number(value) then
            _acs_fail("limit must be a whole number")
        end
        if value < 0 then
            _acs_fail("limit must not be negative")
        end
        if value % 1 is not 0 then
            _acs_fail("limit must be a whole number")
        end
        give back value
    end

    to _acs_limit(options)
        if options is nothing then
            give back nothing
        end
        if is_number(options) then
            give back _acs_limit_value(options)
        end
        if is_record(options) then
            set acs_l_found to no
            set acs_l_value to nothing
            for each acs_l_name in ["limit", "top_k", "topk", "k"]
                if acs_l_name is in keys(options) then
                    if acs_l_found is no then
                        set acs_l_candidate to collections.field(options, acs_l_name)
                        if acs_l_candidate is not nothing then
                            set acs_l_value to acs_l_candidate
                            set acs_l_found to yes
                        end
                    end
                end
            end
            if acs_l_found is no then
                give back nothing
            end
            give back _acs_limit_value(acs_l_value)
        end
        _acs_fail("options must be a limit number or a record")
        give back nothing
    end

    to _acs_truncate(ranked, limit)
        if limit is nothing then
            give back ranked
        end
        if limit >= length(ranked) then
            give back ranked
        end
        set acs_t_out to []
        set acs_t_index to 0
        while acs_t_index < limit
            append("acs_t_out", ranked[acs_t_index])
            set acs_t_index to acs_t_index + 1
        end
        give back acs_t_out
    end

    to _acs_candidate_vector(candidate)
        if is_list(candidate) then
            give back _acs_vector(candidate)
        end
        if is_record(candidate) then
            for each acs_cv_name in ["vector", "embedding", "vec"]
                if acs_cv_name is in keys(candidate) then
                    set acs_cv_value to collections.field(candidate, acs_cv_name)
                    if acs_cv_value is not nothing then
                        give back _acs_vector(acs_cv_value)
                    end
                end
            end
            _acs_fail("candidate record must contain a vector field")
        end
        _acs_fail("candidate must be a vector or a record with a vector field")
        give back []
    end

    to _acs_score_candidate(candidate)
        if _acs_is_finite_number(candidate) then
            give back {score: candidate, value: candidate}
        end
        if is_record(candidate) then
            if "score" is in keys(candidate) then
                set acs_sc_value to collections.field(candidate, "score")
                if not _acs_is_finite_number(acs_sc_value) then
                    _acs_fail("candidate score must be a finite number")
                end
                give back {score: acs_sc_value, value: candidate}
            end
        end
        _acs_fail("scored candidate must be a number or a record with a score field")
        give back {}
    end

    to _acs_rank_scores(candidates, options)
        set acs_rs_limit to _acs_limit(options)
        if not is_list(candidates) then
            _acs_fail("candidates must be a list")
        end
        set acs_rs_candidates to []
        set acs_rs_index to 0
        for each acs_rs_candidate in candidates
            set acs_rs_scored to _acs_score_candidate(acs_rs_candidate)
            set acs_rs_item to {index: acs_rs_index, score: acs_rs_scored.score, neg: 0 - acs_rs_scored.score, value: acs_rs_scored.value}
            append("acs_rs_candidates", acs_rs_item)
            set acs_rs_index to acs_rs_index + 1
        end
        set acs_rs_ranked to []
        for each acs_rs_sorted in sort(acs_rs_candidates, "neg")
            set acs_rs_out to {index: acs_rs_sorted.index, score: acs_rs_sorted.score, value: acs_rs_sorted.value}
            append("acs_rs_ranked", acs_rs_out)
        end
        give back _acs_truncate(acs_rs_ranked, acs_rs_limit)
    end

    to dot_product(first, second)
        set acs_dp_pair to _acs_pair(first, second)
        set acs_dp_first to acs_dp_pair[0]
        set acs_dp_second to acs_dp_pair[1]
        set acs_dp_total to 0
        set acs_dp_adjust to 0
        set acs_dp_index to 0
        set acs_dp_ok to yes
        try
            while acs_dp_index < length(acs_dp_first)
                set acs_dp_product to acs_dp_first[acs_dp_index] * acs_dp_second[acs_dp_index]
                set acs_dp_y to acs_dp_product - acs_dp_adjust
                set acs_dp_next to acs_dp_total + acs_dp_y
                set acs_dp_adjust to (acs_dp_next - acs_dp_total) - acs_dp_y
                set acs_dp_total to acs_dp_next
                set acs_dp_index to acs_dp_index + 1
            end
        catch acs_dp_problem
            set acs_dp_ok to no
        end
        if acs_dp_ok is yes then
            if _acs_is_finite_number(acs_dp_total) then
                if acs_dp_total is 0 then
                    give back _acs_scaled_dot(acs_dp_first, acs_dp_second)
                end
                give back acs_dp_total
            end
        end
        give back _acs_scaled_dot(acs_dp_first, acs_dp_second)
    end

    to vector_norm(vector)
        set acs_vn_vector to _acs_vector(vector)
        set acs_vn_scale to _acs_max_abs(acs_vn_vector)
        if acs_vn_scale is 0 then
            give back 0
        end
        set acs_vn_total to 0
        set acs_vn_adjust to 0
        for each acs_vn_item in acs_vn_vector
            set acs_vn_scaled to acs_vn_item / acs_vn_scale
            set acs_vn_square to acs_vn_scaled * acs_vn_scaled
            set acs_vn_y to acs_vn_square - acs_vn_adjust
            set acs_vn_next to acs_vn_total + acs_vn_y
            set acs_vn_adjust to (acs_vn_next - acs_vn_total) - acs_vn_y
            set acs_vn_total to acs_vn_next
        end
        set acs_vn_root to math.sqrt(acs_vn_total)
        if acs_vn_scale > ACS_MAX_FINITE / acs_vn_root then
            _acs_fail("vector norm is outside the finite number range")
        end
        give back acs_vn_scale * acs_vn_root
    end

    to normalize_vector(vector)
        set acs_nv_vector to _acs_vector(vector)
        set acs_nv_scale to _acs_max_abs(acs_nv_vector)
        if acs_nv_scale is 0 then
            _acs_fail("cannot normalize a zero vector")
        end
        set acs_nv_total to 0
        set acs_nv_adjust to 0
        for each acs_nv_item in acs_nv_vector
            set acs_nv_scaled to acs_nv_item / acs_nv_scale
            set acs_nv_square to acs_nv_scaled * acs_nv_scaled
            set acs_nv_y to acs_nv_square - acs_nv_adjust
            set acs_nv_next to acs_nv_total + acs_nv_y
            set acs_nv_adjust to (acs_nv_next - acs_nv_total) - acs_nv_y
            set acs_nv_total to acs_nv_next
        end
        set acs_nv_root to math.sqrt(acs_nv_total)
        if acs_nv_root is 0 then
            _acs_fail("cannot normalize a zero vector")
        end
        if acs_nv_scale <= 1 then
            if acs_nv_scale * acs_nv_root is 1 then
                set acs_nv_unit to []
                for each acs_nv_item in acs_nv_vector
                    if acs_nv_item is 0 then
                        append("acs_nv_unit", 0)
                    else
                        append("acs_nv_unit", acs_nv_item)
                    end
                end
                give back acs_nv_unit
            end
        end
        set acs_nv_out to []
        for each acs_nv_item in acs_nv_vector
            if acs_nv_item is 0 then
                append("acs_nv_out", 0)
            else
                set acs_nv_scaled to acs_nv_item / acs_nv_scale
                append("acs_nv_out", acs_nv_scaled / acs_nv_root)
            end
        end
        give back acs_nv_out
    end

    to cosine_similarity(first, second)
        set acs_cs_pair to _acs_pair(first, second)
        set acs_cs_first to acs_cs_pair[0]
        set acs_cs_second to acs_cs_pair[1]
        set acs_cs_first_scale to _acs_max_abs(acs_cs_first)
        set acs_cs_second_scale to _acs_max_abs(acs_cs_second)
        if acs_cs_first_scale is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        if acs_cs_second_scale is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        set acs_cs_dot to 0
        set acs_cs_dot_adjust to 0
        set acs_cs_first_total to 0
        set acs_cs_first_adjust to 0
        set acs_cs_second_total to 0
        set acs_cs_second_adjust to 0
        set acs_cs_index to 0
        while acs_cs_index < length(acs_cs_first)
            set acs_cs_left to acs_cs_first[acs_cs_index] / acs_cs_first_scale
            set acs_cs_right to acs_cs_second[acs_cs_index] / acs_cs_second_scale
            set acs_cs_product to acs_cs_left * acs_cs_right
            set acs_cs_dot_y to acs_cs_product - acs_cs_dot_adjust
            set acs_cs_dot_next to acs_cs_dot + acs_cs_dot_y
            set acs_cs_dot_adjust to (acs_cs_dot_next - acs_cs_dot) - acs_cs_dot_y
            set acs_cs_dot to acs_cs_dot_next
            set acs_cs_left_square to acs_cs_left * acs_cs_left
            set acs_cs_left_y to acs_cs_left_square - acs_cs_first_adjust
            set acs_cs_left_next to acs_cs_first_total + acs_cs_left_y
            set acs_cs_first_adjust to (acs_cs_left_next - acs_cs_first_total) - acs_cs_left_y
            set acs_cs_first_total to acs_cs_left_next
            set acs_cs_right_square to acs_cs_right * acs_cs_right
            set acs_cs_right_y to acs_cs_right_square - acs_cs_second_adjust
            set acs_cs_right_next to acs_cs_second_total + acs_cs_right_y
            set acs_cs_second_adjust to (acs_cs_right_next - acs_cs_second_total) - acs_cs_right_y
            set acs_cs_second_total to acs_cs_right_next
            set acs_cs_index to acs_cs_index + 1
        end
        set acs_cs_denominator to math.sqrt(acs_cs_first_total * acs_cs_second_total)
        if acs_cs_denominator is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        set acs_cs_score to acs_cs_dot / acs_cs_denominator
        if not _acs_is_finite_number(acs_cs_score) then
            _acs_fail("cosine similarity is outside the finite number range")
        end
        give back _acs_clamp(acs_cs_score)
    end

    to rank_by_score(query, candidates, options)
        if candidates is nothing then
            give back _acs_rank_scores(query, options)
        end
        if not is_list(candidates) then
            _acs_fail("candidates must be a list")
        end
        set acs_rbs_limit to _acs_limit(options)
        set acs_rbs_query to _acs_vector(query)
        if _acs_max_abs(acs_rbs_query) is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        if length(candidates) is 0 then
            give back []
        end
        set acs_rbs_candidates to []
        set acs_rbs_index to 0
        for each acs_rbs_candidate in candidates
            set acs_rbs_source to _acs_candidate_vector(acs_rbs_candidate)
            set acs_rbs_vector to normalize_vector(acs_rbs_source)
            set acs_rbs_score to cosine_similarity(acs_rbs_query, acs_rbs_source)
            set acs_rbs_item to {index: acs_rbs_index, score: acs_rbs_score, neg: 0 - acs_rbs_score, vector: acs_rbs_vector, value: acs_rbs_candidate}
            append("acs_rbs_candidates", acs_rbs_item)
            set acs_rbs_index to acs_rbs_index + 1
        end
        set acs_rbs_ranked to []
        for each acs_rbs_sorted in sort(acs_rbs_candidates, "neg")
            set acs_rbs_out to {index: acs_rbs_sorted.index, score: acs_rbs_sorted.score, vector: acs_rbs_sorted.vector, value: acs_rbs_sorted.value}
            append("acs_rbs_ranked", acs_rbs_out)
        end
        give back _acs_truncate(acs_rbs_ranked, acs_rbs_limit)
    end

    to dot(first, second)
        give back dot_product(first, second)
    end

    to norm(vector)
        give back vector_norm(vector)
    end

    to normalize(vector)
        give back normalize_vector(vector)
    end

    to cosine(first, second)
        give back cosine_similarity(first, second)
    end

    to rank(query, candidates, options)
        give back rank_by_score(query, candidates, options)
    end

    export all
end
