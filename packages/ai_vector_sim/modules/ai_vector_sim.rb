module ai_vector_sim
    to _avs_fail()
        assert(no, yes)
    end

    to _avs_is_vector(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        for each avs_iv_item in value
            if not is_number(avs_iv_item) then
                give back no
            end
        end
        give back yes
    end

    to _avs_vector(value)
        if not _avs_is_vector(value) then
            give back _avs_fail()
        end
        set avs_vec_copy to []
        for each avs_vec_item in value
            set avs_vec_copy to push(avs_vec_copy, avs_vec_item)
        end
        give back avs_vec_copy
    end

    to _avs_pair(first, second)
        set avs_pair_first to _avs_vector(first)
        set avs_pair_second to _avs_vector(second)
        if length(avs_pair_first) is not length(avs_pair_second) then
            give back _avs_fail()
        end
        give back [avs_pair_first, avs_pair_second]
    end

    to _avs_k(value)
        if not is_number(value) then
            give back _avs_fail()
        end
        if value < 0 then
            give back _avs_fail()
        end
        if value % 1 is not 0 then
            give back _avs_fail()
        end
        give back value
    end

    to _avs_metric_name(value)
        if not is_text(value) then
            give back _avs_fail()
        end
        set avs_mn_name to lowercase(value)
        if avs_mn_name is "cosine" then
            give back "cosine"
        end
        if avs_mn_name is "l2" or avs_mn_name is "euclidean" or avs_mn_name is "distance" then
            give back "l2"
        end
        if avs_mn_name is "dot" or avs_mn_name is "dot_product" then
            give back "dot"
        end
        give back _avs_fail()
    end

    to _avs_metric(options)
        if options is nothing then
            give back "cosine"
        end
        if is_text(options) then
            give back _avs_metric_name(options)
        end
        if is_record(options) then
            if "metric" is in keys(options) then
                give back _avs_metric_name(options.metric)
            end
            give back "cosine"
        end
        give back _avs_fail()
    end

    to _avs_score(metric, query, vector)
        if metric is "cosine" then
            give back cosine_sim(query, vector)
        end
        if metric is "l2" then
            give back l2_distance(query, vector)
        end
        give back dot_product(query, vector)
    end

    to _avs_rank(ranked, candidate, higher_is_better)
        set avs_rank_out to []
        set avs_rank_placed to no
        for each avs_rank_item in ranked
            if avs_rank_placed is no then
                set avs_rank_before to no
                if higher_is_better then
                    if candidate.score > avs_rank_item.score then
                        set avs_rank_before to yes
                    end
                else
                    if candidate.score < avs_rank_item.score then
                        set avs_rank_before to yes
                    end
                end
                if avs_rank_before then
                    set avs_rank_out to push(avs_rank_out, candidate)
                    set avs_rank_placed to yes
                end
            end
            set avs_rank_out to push(avs_rank_out, avs_rank_item)
        end
        if avs_rank_placed is no then
            set avs_rank_out to push(avs_rank_out, candidate)
        end
        give back avs_rank_out
    end

    to dot_product(first, second)
        set avs_dp_pair to _avs_pair(first, second)
        set avs_dp_first to avs_dp_pair[0]
        set avs_dp_second to avs_dp_pair[1]
        set avs_dp_total to 0
        set avs_dp_index to 0
        while avs_dp_index < length(avs_dp_first)
            set avs_dp_total to avs_dp_total + avs_dp_first[avs_dp_index] * avs_dp_second[avs_dp_index]
            set avs_dp_index to avs_dp_index + 1
        end
        give back avs_dp_total
    end

    to l2_distance(first, second)
        set avs_l2_pair to _avs_pair(first, second)
        set avs_l2_first to avs_l2_pair[0]
        set avs_l2_second to avs_l2_pair[1]
        set avs_l2_total to 0
        set avs_l2_index to 0
        while avs_l2_index < length(avs_l2_first)
            set avs_l2_delta to avs_l2_first[avs_l2_index] - avs_l2_second[avs_l2_index]
            set avs_l2_total to avs_l2_total + avs_l2_delta * avs_l2_delta
            set avs_l2_index to avs_l2_index + 1
        end
        give back math.sqrt(avs_l2_total)
    end

    to normalize_vec(value)
        set avs_nv_vector to _avs_vector(value)
        set avs_nv_total to 0
        for each avs_nv_item in avs_nv_vector
            set avs_nv_total to avs_nv_total + avs_nv_item * avs_nv_item
        end
        set avs_nv_length to math.sqrt(avs_nv_total)
        if avs_nv_length is 0 then
            give back _avs_fail()
        end
        set avs_nv_out to []
        for each avs_nv_item in avs_nv_vector
            set avs_nv_out to push(avs_nv_out, avs_nv_item / avs_nv_length)
        end
        give back avs_nv_out
    end

    to cosine_sim(first, second)
        set avs_cs_pair to _avs_pair(first, second)
        set avs_cs_first to avs_cs_pair[0]
        set avs_cs_second to avs_cs_pair[1]
        set avs_cs_dot to 0
        set avs_cs_first_total to 0
        set avs_cs_second_total to 0
        set avs_cs_index to 0
        while avs_cs_index < length(avs_cs_first)
            set avs_cs_left to avs_cs_first[avs_cs_index]
            set avs_cs_right to avs_cs_second[avs_cs_index]
            set avs_cs_dot to avs_cs_dot + avs_cs_left * avs_cs_right
            set avs_cs_first_total to avs_cs_first_total + avs_cs_left * avs_cs_left
            set avs_cs_second_total to avs_cs_second_total + avs_cs_right * avs_cs_right
            set avs_cs_index to avs_cs_index + 1
        end
        if avs_cs_first_total is 0 or avs_cs_second_total is 0 then
            give back _avs_fail()
        end
        set avs_cs_score to avs_cs_dot / (math.sqrt(avs_cs_first_total) * math.sqrt(avs_cs_second_total))
        if avs_cs_score > 1 then
            set avs_cs_score to 1
        end
        if avs_cs_score < -1 then
            set avs_cs_score to -1
        end
        give back avs_cs_score
    end

    to top_k(query, vectors, k, options)
        set avs_tk_query to _avs_vector(query)
        if not is_list(vectors) then
            give back _avs_fail()
        end
        set avs_tk_limit to _avs_k(k)
        set avs_tk_metric to _avs_metric(options)
        set avs_tk_higher to yes
        if avs_tk_metric is "l2" then
            set avs_tk_higher to no
        end
        set avs_tk_ranked to []
        set avs_tk_index to 0
        for each avs_tk_vector in vectors
            set avs_tk_candidate_vector to _avs_vector(avs_tk_vector)
            set avs_tk_candidate_score to _avs_score(avs_tk_metric, avs_tk_query, avs_tk_candidate_vector)
            set avs_tk_candidate to {index: avs_tk_index, score: avs_tk_candidate_score, vector: avs_tk_candidate_vector}
            set avs_tk_ranked to _avs_rank(avs_tk_ranked, avs_tk_candidate, avs_tk_higher)
            set avs_tk_index to avs_tk_index + 1
        end
        if avs_tk_limit >= length(avs_tk_ranked) then
            give back avs_tk_ranked
        end
        set avs_tk_out to []
        set avs_tk_position to 0
        while avs_tk_position < avs_tk_limit
            set avs_tk_out to push(avs_tk_out, avs_tk_ranked[avs_tk_position])
            set avs_tk_position to avs_tk_position + 1
        end
        give back avs_tk_out
    end

    to cosine_similarity(first, second)
        give back cosine_sim(first, second)
    end

    to euclidean_distance(first, second)
        give back l2_distance(first, second)
    end

    to dot(first, second)
        give back dot_product(first, second)
    end

    to normalize(value)
        give back normalize_vec(value)
    end

    to topk(query, vectors, k, options)
        give back top_k(query, vectors, k, options)
    end

    export all
end
