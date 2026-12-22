// ai_bleu_score — pure Redblue BLEU (Bilingual Evaluation Understudy) metric.
//
// The public surface is ngram_counts, modified_precision, brevity_penalty,
// bleu_score, and sentence_bleu. BLEU semantics follow Papineni et al. (2002)
// and the conventions used by NLTK nltk.translate.bleu_score (Apache-2.0) and
// sacrebleu (Apache-2.0). Every helper local is prefixed so a nested call
// cannot overwrite a caller binding.
//
// Hardening:
//   * All numeric inputs are checked for finiteness before any comparison,
//     division, logarithm, or exponentiation, so NaN and infinity are rejected
//     instead of leaking through the metric.
//   * n-gram orders and lists are bounded so a single call cannot drive an
//     unbounded allocation.
//   * Internal n-gram matching uses length-prefixed canonical keys, so token
//     lists whose tokens contain the display separator cannot collide and
//     produce a false precision match.
//   * Empty or malformed references fail through Redblue's try/catch path
//     rather than silently degrading a score.
module ai_bleu_score
    constant SPLIT_PATTERN to "\\s+"
    constant DEFAULT_MAX_N to 4
    constant DEFAULT_SEPARATOR to " "
    constant DEFAULT_SMOOTHING to "none"
    constant FLOOR_EPSILON to 0.000000001
    constant MAX_ORDER to 1024
    constant MAX_TOKENS to 1000000
    constant MAX_TEXT_CHARS to 16000000
    constant MAX_REFERENCES to 100000
    constant MAX_NGRAM_WORK to 50000000

    to _bleu_fail(reason)
        assert(no, "ai_bleu_score: " + reason)
        give back nothing
    end

    to _bleu_is_finite(value)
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

    to _bleu_number(value, label)
        if is_number(value) then
            if not _bleu_is_finite(value) then
                _bleu_fail(label + " must be a finite number")
            end
            give back value
        end
        if is_text(value) then
            set bleu_n_ok to no
            set bleu_n_out to 0
            try
                set bleu_n_out to to_number(value)
                set bleu_n_ok to yes
            catch problem
                set bleu_n_ok to no
            end
            if bleu_n_ok then
                if _bleu_is_finite(bleu_n_out) then
                    give back bleu_n_out
                end
            end
            _bleu_fail(label + " must be a finite number")
        end
        _bleu_fail(label + " must be a number")
        give back 0
    end

    to _bleu_options(value)
        if value is nothing then
            give back {}
        end
        if not is_record(value) then
            _bleu_fail("options must be a record when provided")
        end
        give back value
    end

    to _bleu_option(options, names, fallback)
        if is_record(options) then
            for each bleu_o_name in names
                if bleu_o_name is in keys(options) then
                    give back collections.field(options, bleu_o_name)
                end
            end
        end
        give back fallback
    end

    to _bleu_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _bleu_fail(label + " must be yes or no")
        give back no
    end

    to _bleu_lowercase(options)
        give back _bleu_yes_no(_bleu_option(options, ["lowercase", "lower"], no), "lowercase")
    end

    to _bleu_separator(options)
        set bleu_sep_value to _bleu_option(options, ["separator", "joiner", "sep"], DEFAULT_SEPARATOR)
        if not is_text(bleu_sep_value) then
            _bleu_fail("separator must be text")
        end
        give back bleu_sep_value
    end

    to _bleu_order(value, label)
        if not _bleu_is_finite(value) then
            _bleu_fail(label + " must be a finite whole number")
        end
        if value % 1 is not 0 then
            _bleu_fail(label + " must be a whole number")
        end
        if value < 1 then
            _bleu_fail(label + " must be at least 1")
        end
        if value > MAX_ORDER then
            _bleu_fail(label + " must be at most " + to_text(MAX_ORDER))
        end
        give back value
    end

    to _bleu_length(value, label)
        if not _bleu_is_finite(value) then
            _bleu_fail(label + " must be a finite number")
        end
        if value < 0 then
            _bleu_fail(label + " must not be negative")
        end
        give back value
    end

    to _bleu_guard_work(total, size)
        if size < 1 or size > total then
            give back nothing
        end
        set bleu_gw_work to (total - size + 1) * size
        if bleu_gw_work > MAX_NGRAM_WORK then
            _bleu_fail("n-gram generation exceeds the work limit of " + to_text(MAX_NGRAM_WORK))
        end
        give back nothing
    end

    to _bleu_range_work(total, first_order, last_order, weights)
        set bleu_rg_work to 0
        set bleu_rg_stop to last_order
        if total < bleu_rg_stop then
            set bleu_rg_stop to total
        end
        if bleu_rg_stop < first_order then
            give back 0
        end
        set bleu_rg_order to first_order
        while bleu_rg_order <= bleu_rg_stop
            if weights[bleu_rg_order - first_order] > 0 then
                set bleu_rg_work to bleu_rg_work + (total - bleu_rg_order + 1) * bleu_rg_order
                if bleu_rg_work > MAX_NGRAM_WORK then
                    _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
                end
            end
            set bleu_rg_order to bleu_rg_order + 1
        end
        give back bleu_rg_work
    end

    to _bleu_planned_work(total, max_n, weights)
        give back _bleu_range_work(total, 1, max_n, weights)
    end

    to _bleu_weighted_orders(first_order, last_order, weights)
        set bleu_wo_out to []
        set bleu_wo_order to first_order
        while bleu_wo_order <= last_order
            if weights[bleu_wo_order - first_order] > 0 then
                append("bleu_wo_out", bleu_wo_order)
            end
            set bleu_wo_order to bleu_wo_order + 1
        end
        give back bleu_wo_out
    end

    to _bleu_reference_work(reference_tokens_list, candidate_length, first_order, last_order, weights)
        set bleu_rw_work to 0
        set bleu_rw_stop to last_order
        if candidate_length < bleu_rw_stop then
            set bleu_rw_stop to candidate_length
        end
        if bleu_rw_stop < first_order then
            give back 0
        end
        set bleu_rw_orders to _bleu_weighted_orders(first_order, last_order, weights)
        for each bleu_rw_ref in reference_tokens_list
            set bleu_rw_total to length(bleu_rw_ref)
            for each bleu_rw_order in bleu_rw_orders
                if bleu_rw_order > bleu_rw_stop then
                    break
                end
                if bleu_rw_order > bleu_rw_total then
                    break
                end
                set bleu_rw_work to bleu_rw_work + (bleu_rw_total - bleu_rw_order + 1) * bleu_rw_order
                if bleu_rw_work > MAX_NGRAM_WORK then
                    _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
                end
            end
        end
        give back bleu_rw_work
    end

    to _bleu_guard_total_work(candidate_length, reference_tokens_list, first_order, last_order, weights)
        set bleu_tw_candidate to _bleu_range_work(candidate_length, first_order, last_order, weights)
        set bleu_tw_reference to _bleu_reference_work(reference_tokens_list, candidate_length, first_order, last_order, weights)
        if bleu_tw_candidate + bleu_tw_reference > MAX_NGRAM_WORK then
            _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
        end
        give back bleu_tw_candidate + bleu_tw_reference
    end

    to _bleu_tokens(value, options, label)
        set bleu_t_opts to _bleu_options(options)
        set bleu_t_lower to _bleu_lowercase(bleu_t_opts)
        set bleu_t_raw to []
        if is_text(value) then
            if length(value) > MAX_TEXT_CHARS then
                _bleu_fail(label + " must be at most " + to_text(MAX_TEXT_CHARS) + " characters")
            end
            set bleu_t_raw to regex.split(value, SPLIT_PATTERN)
        else if is_list(value) then
            if length(value) > MAX_TOKENS then
                _bleu_fail(label + " must contain at most " + to_text(MAX_TOKENS) + " tokens")
            end
            for each bleu_t_item in value
                if not is_text(bleu_t_item) then
                    _bleu_fail(label + " must be text or a list of text tokens")
                end
                append("bleu_t_raw", bleu_t_item)
            end
        else
            _bleu_fail(label + " must be text or a list of text tokens")
        end
        if length(bleu_t_raw) > MAX_TOKENS then
            _bleu_fail(label + " must contain at most " + to_text(MAX_TOKENS) + " tokens")
        end
        set bleu_t_out to []
        for each bleu_t_token in bleu_t_raw
            set bleu_t_trimmed to text.trim(bleu_t_token)
            if bleu_t_trimmed is not "" then
                if bleu_t_lower then
                    set bleu_t_trimmed to lowercase(bleu_t_trimmed)
                end
                append("bleu_t_out", bleu_t_trimmed)
            end
        end
        give back bleu_t_out
    end

    to _bleu_references(value, options)
        set bleu_r_opts to _bleu_options(options)
        if is_text(value) then
            set bleu_r_tokens to _bleu_tokens(value, bleu_r_opts, "reference")
            if length(bleu_r_tokens) is 0 then
                _bleu_fail("reference must not be empty")
            end
            give back [bleu_r_tokens]
        end
        if not is_list(value) then
            _bleu_fail("references must be text or a list of references")
        end
        if length(value) is 0 then
            _bleu_fail("references must not be empty")
        end
        if length(value) > MAX_REFERENCES then
            _bleu_fail("references must contain at most " + to_text(MAX_REFERENCES) + " entries")
        end
        set bleu_r_has_list to no
        set bleu_r_has_text to no
        for each bleu_r_probe in value
            if is_list(bleu_r_probe) then
                set bleu_r_has_list to yes
            else if is_text(bleu_r_probe) then
                set bleu_r_has_text to yes
            else
                _bleu_fail("references must contain text or token lists")
            end
        end
        if bleu_r_has_list and bleu_r_has_text then
            _bleu_fail("references must not mix text and token lists")
        end
        set bleu_r_out to []
        for each bleu_r_item in value
            set bleu_r_tokens to _bleu_tokens(bleu_r_item, bleu_r_opts, "reference")
            if length(bleu_r_tokens) is 0 then
                _bleu_fail("reference must not be empty")
            end
            append("bleu_r_out", bleu_r_tokens)
        end
        give back bleu_r_out
    end

    to _bleu_ngram_key(parts)
        set bleu_k_key to ""
        for each bleu_k_part in parts
            set bleu_k_key to bleu_k_key + to_text(length(bleu_k_part)) + ":" + bleu_k_part + "|"
        end
        give back bleu_k_key
    end

    to _bleu_ngram_list(tokens, size, joiner)
        set bleu_ng_out to []
        set bleu_ng_total to length(tokens)
        if size < 1 then
            give back bleu_ng_out
        end
        if size > bleu_ng_total then
            give back bleu_ng_out
        end
        _bleu_guard_work(bleu_ng_total, size)
        set bleu_ng_index to 0
        while bleu_ng_index + size <= bleu_ng_total
            set bleu_ng_parts to []
            set bleu_ng_offset to 0
            while bleu_ng_offset < size
                append("bleu_ng_parts", tokens[bleu_ng_index + bleu_ng_offset])
                set bleu_ng_offset to bleu_ng_offset + 1
            end
            append("bleu_ng_out", join(bleu_ng_parts, joiner))
            set bleu_ng_index to bleu_ng_index + 1
        end
        give back bleu_ng_out
    end

    to _bleu_ngram_keys(tokens, size)
        set bleu_nk_out to []
        set bleu_nk_total to length(tokens)
        if size < 1 then
            give back bleu_nk_out
        end
        if size > bleu_nk_total then
            give back bleu_nk_out
        end
        _bleu_guard_work(bleu_nk_total, size)
        set bleu_nk_index to 0
        while bleu_nk_index + size <= bleu_nk_total
            set bleu_nk_parts to []
            set bleu_nk_offset to 0
            while bleu_nk_offset < size
                append("bleu_nk_parts", tokens[bleu_nk_index + bleu_nk_offset])
                set bleu_nk_offset to bleu_nk_offset + 1
            end
            append("bleu_nk_out", _bleu_ngram_key(bleu_nk_parts))
            set bleu_nk_index to bleu_nk_index + 1
        end
        give back bleu_nk_out
    end

    to _bleu_count_map(ngrams)
        set bleu_cm_counts to collections.defaultdict(0)
        for each bleu_cm_gram in ngrams
            set bleu_cm_found to collections.get(bleu_cm_counts, bleu_cm_gram)
            set bleu_cm_counts to collections.put(bleu_cm_counts, bleu_cm_gram, bleu_cm_found.value + 1)
        end
        give back bleu_cm_counts
    end

    to _bleu_max_reference_counts(reference_tokens_list, size)
        set bleu_mr_max to collections.defaultdict(0)
        for each bleu_mr_ref in reference_tokens_list
            set bleu_mr_counts to _bleu_count_map(_bleu_ngram_keys(bleu_mr_ref, size))
            for each bleu_mr_entry in bleu_mr_counts.entries
                set bleu_mr_existing to collections.get(bleu_mr_max, bleu_mr_entry[0])
                if bleu_mr_entry[1] > bleu_mr_existing.value then
                    set bleu_mr_max to collections.put(bleu_mr_max, bleu_mr_entry[0], bleu_mr_entry[1])
                end
            end
        end
        give back bleu_mr_max
    end

    to _bleu_precision_counts(candidate_tokens, reference_tokens_list, size)
        set bleu_pc_candidate to _bleu_ngram_keys(candidate_tokens, size)
        set bleu_pc_total to length(bleu_pc_candidate)
        if bleu_pc_total is 0 then
            give back {matches: 0, total: 0}
        end
        set bleu_pc_max to _bleu_max_reference_counts(reference_tokens_list, size)
        set bleu_pc_counts to _bleu_count_map(bleu_pc_candidate)
        set bleu_pc_matches to 0
        for each bleu_pc_entry in bleu_pc_counts.entries
            set bleu_pc_cap to collections.get(bleu_pc_max, bleu_pc_entry[0]).value
            if bleu_pc_entry[1] < bleu_pc_cap then
                set bleu_pc_matches to bleu_pc_matches + bleu_pc_entry[1]
            else
                set bleu_pc_matches to bleu_pc_matches + bleu_pc_cap
            end
        end
        give back {matches: bleu_pc_matches, total: bleu_pc_total}
    end

    to _bleu_reference_length(candidate_length, reference_tokens_list)
        if length(reference_tokens_list) is 0 then
            give back 0
        end
        set bleu_rl_best to length(reference_tokens_list[0])
        set bleu_rl_best_distance to math.abs(candidate_length - bleu_rl_best)
        for each bleu_rl_ref in reference_tokens_list
            set bleu_rl_candidate to length(bleu_rl_ref)
            set bleu_rl_distance to math.abs(candidate_length - bleu_rl_candidate)
            if bleu_rl_distance < bleu_rl_best_distance then
                set bleu_rl_best to bleu_rl_candidate
                set bleu_rl_best_distance to bleu_rl_distance
            else if bleu_rl_distance is bleu_rl_best_distance then
                if bleu_rl_candidate < bleu_rl_best then
                    set bleu_rl_best to bleu_rl_candidate
                end
            end
        end
        give back bleu_rl_best
    end

    to _bleu_bp(candidate_length, reference_length)
        set bleu_bp_c to _bleu_length(candidate_length, "candidate_length")
        set bleu_bp_r to _bleu_length(reference_length, "reference_length")
        if bleu_bp_c is 0 then
            give back 0
        end
        if bleu_bp_c >= bleu_bp_r then
            give back 1
        end
        set bleu_bp_ok to no
        set bleu_bp_value to 0
        try
            set bleu_bp_ratio to bleu_bp_r / bleu_bp_c
            if _bleu_is_finite(bleu_bp_ratio) then
                set bleu_bp_value to math.exp(1 - bleu_bp_ratio)
                if _bleu_is_finite(bleu_bp_value) then
                    set bleu_bp_ok to yes
                end
            end
        catch problem
            set bleu_bp_ok to no
        end
        if not bleu_bp_ok then
            give back 0
        end
        give back bleu_bp_value
    end

    to _bleu_max_n(options)
        set bleu_mn_value to _bleu_option(options, ["max_n", "max_order", "n"], DEFAULT_MAX_N)
        if bleu_mn_value is nothing then
            give back DEFAULT_MAX_N
        end
        give back _bleu_order(bleu_mn_value, "max_n")
    end

    to _bleu_weights(options, max_n)
        set bleu_w_raw to _bleu_option(options, ["weights", "weight"], nothing)
        set bleu_w_out to []
        if bleu_w_raw is nothing then
            set bleu_w_index to 0
            while bleu_w_index < max_n
                append("bleu_w_out", 1 / max_n)
                set bleu_w_index to bleu_w_index + 1
            end
            give back bleu_w_out
        end
        if is_text(bleu_w_raw) then
            set bleu_w_raw to text.split(bleu_w_raw, ",")
        end
        if not is_list(bleu_w_raw) then
            _bleu_fail("weights must be a list or comma-separated numbers")
        end
        if length(bleu_w_raw) is not max_n then
            _bleu_fail("weights must have exactly max_n entries")
        end
        set bleu_w_total to 0
        for each bleu_w_item in bleu_w_raw
            set bleu_w_value to _bleu_number(bleu_w_item, "weights")
            if bleu_w_value < 0 then
                _bleu_fail("weights must not be negative")
            end
            append("bleu_w_out", bleu_w_value)
            set bleu_w_total to bleu_w_total + bleu_w_value
        end
        if not _bleu_is_finite(bleu_w_total) then
            _bleu_fail("weights must sum to a finite positive value")
        end
        if bleu_w_total <= 0 then
            _bleu_fail("weights must sum to a positive value")
        end
        give back bleu_w_out
    end

    to _bleu_smoothing(options)
        set bleu_sm_raw to _bleu_option(options, ["smoothing", "smooth"], DEFAULT_SMOOTHING)
        if is_text(bleu_sm_raw) then
            set bleu_sm_mode to lowercase(text.trim(bleu_sm_raw))
            if bleu_sm_mode is "none" or bleu_sm_mode is "no" or bleu_sm_mode is "method0" or bleu_sm_mode is "0" then
                give back "none"
            end
            if bleu_sm_mode is "floor" or bleu_sm_mode is "method2" or bleu_sm_mode is "2" then
                give back "floor"
            end
            if bleu_sm_mode is "add_one" or bleu_sm_mode is "addone" or bleu_sm_mode is "method1" or bleu_sm_mode is "1" then
                give back "add_one"
            end
        end
        _bleu_fail("smoothing must be none, floor, or add_one")
        give back "none"
    end

    to ngram_counts(value, n, options)
        set bleu_nc_opts to _bleu_options(options)
        set bleu_nc_separator to _bleu_separator(bleu_nc_opts)
        set bleu_nc_size to 1
        if n is not nothing then
            set bleu_nc_size to _bleu_order(n, "n")
        end
        set bleu_nc_tokens to _bleu_tokens(value, bleu_nc_opts, "value")
        set bleu_nc_grams to _bleu_ngram_list(bleu_nc_tokens, bleu_nc_size, bleu_nc_separator)
        set bleu_nc_counts to _bleu_count_map(bleu_nc_grams)
        set bleu_nc_names to []
        set bleu_nc_values to []
        for each bleu_nc_entry in bleu_nc_counts.entries
            append("bleu_nc_names", bleu_nc_entry[0])
            append("bleu_nc_values", bleu_nc_entry[1])
        end
        give back collections.namedtuple(bleu_nc_names, bleu_nc_values)
    end

    to modified_precision(candidate, references, n, options)
        set bleu_mp_opts to options
        set bleu_mp_order to 1
        if is_record(n) then
            set bleu_mp_opts to n
        else if n is not nothing then
            set bleu_mp_order to _bleu_order(n, "n")
        end
        set bleu_mp_opts to _bleu_options(bleu_mp_opts)
        set bleu_mp_candidate to _bleu_tokens(candidate, bleu_mp_opts, "candidate")
        set bleu_mp_refs to _bleu_references(references, bleu_mp_opts)
        _bleu_guard_total_work(length(bleu_mp_candidate), bleu_mp_refs, bleu_mp_order, bleu_mp_order, [1])
        set bleu_mp_counts to _bleu_precision_counts(bleu_mp_candidate, bleu_mp_refs, bleu_mp_order)
        if bleu_mp_counts.total is 0 then
            give back 0
        end
        give back bleu_mp_counts.matches / bleu_mp_counts.total
    end

    to brevity_penalty(candidate_length, reference_length, options)
        set bleu_bp_opts to _bleu_options(options)
        if is_number(candidate_length) and is_number(reference_length) then
            give back _bleu_bp(candidate_length, reference_length)
        end
        set bleu_bp_candidate to _bleu_tokens(candidate_length, bleu_bp_opts, "candidate")
        set bleu_bp_refs to _bleu_references(reference_length, bleu_bp_opts)
        set bleu_bp_ref_length to _bleu_reference_length(length(bleu_bp_candidate), bleu_bp_refs)
        give back _bleu_bp(length(bleu_bp_candidate), bleu_bp_ref_length)
    end

    to bleu_score(candidate, references, options)
        set bleu_b_opts to _bleu_options(options)
        set bleu_b_max_n to _bleu_max_n(bleu_b_opts)
        set bleu_b_weights to _bleu_weights(bleu_b_opts, bleu_b_max_n)
        set bleu_b_mode to _bleu_smoothing(bleu_b_opts)
        set bleu_b_candidate to _bleu_tokens(candidate, bleu_b_opts, "candidate")
        set bleu_b_refs to _bleu_references(references, bleu_b_opts)
        set bleu_b_candidate_length to length(bleu_b_candidate)
        _bleu_guard_total_work(bleu_b_candidate_length, bleu_b_refs, 1, bleu_b_max_n, bleu_b_weights)
        set bleu_b_reference_length to _bleu_reference_length(bleu_b_candidate_length, bleu_b_refs)
        set bleu_b_penalty to _bleu_bp(bleu_b_candidate_length, bleu_b_reference_length)
        if bleu_b_candidate_length is 0 then
            give back 0
        end
        set bleu_b_log_sum to 0
        set bleu_b_order to 1
        while bleu_b_order <= bleu_b_max_n
            set bleu_b_weight to bleu_b_weights[bleu_b_order - 1]
            if bleu_b_weight > 0 then
                set bleu_b_counts to _bleu_precision_counts(bleu_b_candidate, bleu_b_refs, bleu_b_order)
                set bleu_b_matches to bleu_b_counts.matches
                set bleu_b_total to bleu_b_counts.total
                if bleu_b_mode is "add_one" then
                    if bleu_b_matches is 0 then
                        set bleu_b_matches to bleu_b_matches + 1
                        set bleu_b_total to bleu_b_total + 1
                    end
                end
                set bleu_b_precision to 0
                if bleu_b_total > 0 then
                    set bleu_b_precision to bleu_b_matches / bleu_b_total
                end
                if bleu_b_mode is "floor" then
                    if bleu_b_precision is 0 then
                        set bleu_b_precision to FLOOR_EPSILON
                    end
                end
                if bleu_b_precision <= 0 then
                    give back 0
                end
                set bleu_b_log_sum to bleu_b_log_sum + bleu_b_weight * math.log(bleu_b_precision)
            end
            set bleu_b_order to bleu_b_order + 1
        end
        set bleu_b_score to bleu_b_penalty * math.exp(bleu_b_log_sum)
        if not _bleu_is_finite(bleu_b_score) then
            give back 0
        end
        give back bleu_b_score
    end

    to sentence_bleu(candidate, references, options)
        give back bleu_score(candidate, references, options)
    end

    export all
end
