module ai_rouge_score
    constant SPLIT_PATTERN to "\\s+"
    constant ARS_MAX_TOKENS to 1024
    constant ARS_MAX_REFERENCES to 64
    constant ARS_MAX_WORK_CELLS to 250000
    constant ARS_MAX_BETA to 1000000
    constant ARS_MAX_INPUT_CHARS to 65536
    constant ARS_MAX_TOKEN_CHARS to 4096
    constant ARS_MAX_KEY_CHARS to 2000000

    to _ars_fail(reason)
        assert(no, "ai_rouge_score: " + reason)
        give back nothing
    end

    to _ars_options(value)
        if value is nothing then
            give back {}
        end
        if is_record(value) then
            give back value
        end
        _ars_fail("options must be a record when provided")
        give back {}
    end

    to _ars_option(options, names, fallback)
        if is_record(options) then
            for each ars_o_name in names
                if ars_o_name is in keys(options) then
                    set ars_o_value to collections.field(options, ars_o_name)
                    if ars_o_value is not nothing then
                        give back ars_o_value
                    end
                end
            end
        end
        give back fallback
    end

    to _ars_is_finite(value)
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

    to _ars_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _ars_fail(label + " must be yes or no")
        give back no
    end

    to _ars_lowercase(options)
        give back _ars_yes_no(_ars_option(options, ["lowercase", "lower", "casefold"], no), "lowercase")
    end

    to _ars_detail(options)
        give back _ars_yes_no(_ars_option(options, ["detail", "details", "full", "verbose"], no), "detail")
    end

    to _ars_multi(options)
        set ars_m_raw to _ars_option(options, ["multi_reference", "multi_ref", "multiple", "multi"], nothing)
        if ars_m_raw is nothing then
            give back nothing
        end
        give back _ars_yes_no(ars_m_raw, "multi_reference")
    end

    to _ars_order(value, label)
        if value is nothing then
            _ars_fail(label + " must be a whole number")
        end
        if not is_number(value) then
            _ars_fail(label + " must be a whole number")
        end
        if not _ars_is_finite(value) then
            _ars_fail(label + " must be a finite whole number")
        end
        if value % 1 is not 0 then
            _ars_fail(label + " must be a whole number")
        end
        if value < 1 then
            _ars_fail(label + " must be at least 1")
        end
        if value > ARS_MAX_WORK_CELLS then
            _ars_fail(label + " must be at most " + to_text(ARS_MAX_WORK_CELLS))
        end
        give back value
    end

    to _ars_beta_value(value)
        if value is nothing then
            give back 1
        end
        if not is_number(value) then
            _ars_fail("beta must be a number")
        end
        if not _ars_is_finite(value) then
            _ars_fail("beta must be a finite number")
        end
        if value < 0 then
            _ars_fail("beta must not be negative")
        end
        if value > ARS_MAX_BETA then
            _ars_fail("beta must be at most " + to_text(ARS_MAX_BETA))
        end
        give back value
    end

    to _ars_beta(options)
        give back _ars_beta_value(_ars_option(options, ["beta", "b"], 1))
    end

    to _ars_tokens(value, options, label)
        set ars_t_opts to _ars_options(options)
        set ars_t_lower to _ars_lowercase(ars_t_opts)
        set ars_t_raw to []
        if is_text(value) then
            if length(value) > ARS_MAX_INPUT_CHARS then
                _ars_fail(label + " must contain at most " + to_text(ARS_MAX_INPUT_CHARS) + " characters")
            end
            set ars_t_raw to regex.split(value, SPLIT_PATTERN)
        else if is_list(value) then
            if length(value) > ARS_MAX_TOKENS then
                _ars_fail(label + " must contain at most " + to_text(ARS_MAX_TOKENS) + " tokens")
            end
            set ars_t_raw_chars to 0
            for each ars_t_item in value
                if not is_text(ars_t_item) then
                    _ars_fail(label + " must be text or a list of text tokens")
                end
                set ars_t_raw_chars to ars_t_raw_chars + length(ars_t_item)
                if ars_t_raw_chars > ARS_MAX_INPUT_CHARS then
                    _ars_fail(label + " must contain at most " + to_text(ARS_MAX_INPUT_CHARS) + " characters")
                end
                append("ars_t_raw", ars_t_item)
            end
        else
            _ars_fail(label + " must be text or a list of text tokens")
        end
        set ars_t_out to []
        set ars_t_chars to 0
        for each ars_t_token in ars_t_raw
            set ars_t_trimmed to text.trim(ars_t_token)
            if ars_t_trimmed is not "" then
                if length(ars_t_trimmed) > ARS_MAX_TOKEN_CHARS then
                    _ars_fail(label + " tokens must contain at most " + to_text(ARS_MAX_TOKEN_CHARS) + " characters")
                end
                if ars_t_lower then
                    set ars_t_trimmed to lowercase(ars_t_trimmed)
                    if length(ars_t_trimmed) > ARS_MAX_TOKEN_CHARS then
                        _ars_fail(label + " tokens must contain at most " + to_text(ARS_MAX_TOKEN_CHARS) + " characters")
                    end
                end
                set ars_t_chars to ars_t_chars + length(ars_t_trimmed)
                if ars_t_chars > ARS_MAX_INPUT_CHARS then
                    _ars_fail(label + " must contain at most " + to_text(ARS_MAX_INPUT_CHARS) + " characters")
                end
                append("ars_t_out", ars_t_trimmed)
                if length(ars_t_out) > ARS_MAX_TOKENS then
                    _ars_fail(label + " must contain at most " + to_text(ARS_MAX_TOKENS) + " tokens")
                end
            else if length(ars_t_token) > ARS_MAX_TOKEN_CHARS then
                _ars_fail(label + " tokens must contain at most " + to_text(ARS_MAX_TOKEN_CHARS) + " characters")
            end
        end
        give back ars_t_out
    end

    to _ars_ngram_key_chars(tokens, size)
        set ars_kc_total_tokens to length(tokens)
        if size < 1 or size > ars_kc_total_tokens then
            give back 0
        end
        set ars_kc_count to ars_kc_total_tokens - size + 1
        set ars_kc_window to 0
        set ars_kc_index to 0
        while ars_kc_index < size
            set ars_kc_token to tokens[ars_kc_index]
            set ars_kc_window to ars_kc_window + length(to_text(length(ars_kc_token))) + 1 + length(ars_kc_token)
            set ars_kc_index to ars_kc_index + 1
        end
        set ars_kc_total to ars_kc_window
        set ars_kc_start to 1
        while ars_kc_start < ars_kc_count
            set ars_kc_leaving to tokens[ars_kc_start - 1]
            set ars_kc_entering to tokens[ars_kc_start + size - 1]
            set ars_kc_window to ars_kc_window - (length(to_text(length(ars_kc_leaving))) + 1 + length(ars_kc_leaving)) + (length(to_text(length(ars_kc_entering))) + 1 + length(ars_kc_entering))
            set ars_kc_total to ars_kc_total + ars_kc_window
            set ars_kc_start to ars_kc_start + 1
        end
        give back ars_kc_total
    end

    to _ars_guard_batch(candidate_tokens, reference_tokens_list, size, include_lcs)
        set ars_gb_work to 0
        set ars_gb_key_chars to 0
        set ars_gb_candidate_length to length(candidate_tokens)
        set ars_gb_candidate_grams to 0
        set ars_gb_candidate_key to 0
        if size >= 1 and size <= ars_gb_candidate_length then
            set ars_gb_candidate_grams to 1
            set ars_gb_candidate_key to _ars_ngram_key_chars(candidate_tokens, size)
        end
        for each ars_gb_reference in reference_tokens_list
            set ars_gb_reference_length to length(ars_gb_reference)
            set ars_gb_reference_grams to 0
            if size >= 1 and size <= ars_gb_reference_length then
                set ars_gb_reference_grams to 1
            end
            if ars_gb_candidate_grams is 1 and ars_gb_reference_grams is 1 then
                set ars_gb_pair to ars_gb_candidate_length + ars_gb_reference_length
                if size > ARS_MAX_WORK_CELLS / ars_gb_pair then
                    _ars_fail("input requires more than " + to_text(ARS_MAX_WORK_CELLS) + " comparison cells")
                end
                set ars_gb_work to ars_gb_work + ars_gb_pair * size
                set ars_gb_key_chars to ars_gb_key_chars + ars_gb_candidate_key + _ars_ngram_key_chars(ars_gb_reference, size)
            end
            if include_lcs then
                if ars_gb_candidate_length > 0 then
                    if ars_gb_reference_length > ARS_MAX_WORK_CELLS / ars_gb_candidate_length then
                        _ars_fail("input requires more than " + to_text(ARS_MAX_WORK_CELLS) + " comparison cells")
                    end
                end
                set ars_gb_work to ars_gb_work + ars_gb_candidate_length * ars_gb_reference_length
            end
            if ars_gb_work > ARS_MAX_WORK_CELLS then
                _ars_fail("input requires more than " + to_text(ARS_MAX_WORK_CELLS) + " comparison cells")
            end
        end
        if ars_gb_key_chars > ARS_MAX_KEY_CHARS then
            _ars_fail("ngram key construction requires more than " + to_text(ARS_MAX_KEY_CHARS) + " characters")
        end
        give back nothing
    end

    to _ars_reference_mode(value, options)
        if is_text(value) then
            _ars_multi(options)
            give back "single"
        end
        if not is_list(value) then
            _ars_fail("references must be text, a token list, or a list of references")
        end
        if length(value) > ARS_MAX_TOKENS then
            _ars_fail("references must contain at most " + to_text(ARS_MAX_TOKENS) + " entries")
        end
        set ars_rm_forced to _ars_multi(options)
        if length(value) is 0 then
            give back "multi"
        end
        if ars_rm_forced is yes then
            if length(value) > ARS_MAX_REFERENCES then
                _ars_fail("references must contain at most " + to_text(ARS_MAX_REFERENCES) + " references")
            end
            set ars_rm_forced_has_list to no
            set ars_rm_forced_has_text to no
            for each ars_rm_forced_item in value
                if is_list(ars_rm_forced_item) then
                    set ars_rm_forced_has_list to yes
                else if is_text(ars_rm_forced_item) then
                    set ars_rm_forced_has_text to yes
                else
                    _ars_fail("references must contain text or token lists")
                end
            end
            if ars_rm_forced_has_list and ars_rm_forced_has_text then
                _ars_fail("references must not mix text and token lists")
            end
            give back "multi"
        end
        if ars_rm_forced is no then
            give back "single"
        end
        set ars_rm_has_list to no
        set ars_rm_has_text to no
        set ars_rm_has_space to no
        set ars_rm_raw_chars to 0
        for each ars_rm_item in value
            if is_list(ars_rm_item) then
                set ars_rm_has_list to yes
                if length(value) > ARS_MAX_REFERENCES then
                    _ars_fail("references must contain at most " + to_text(ARS_MAX_REFERENCES) + " references")
                end
            else if is_text(ars_rm_item) then
                set ars_rm_has_text to yes
                if length(ars_rm_item) > ARS_MAX_INPUT_CHARS then
                    _ars_fail("references must contain at most " + to_text(ARS_MAX_INPUT_CHARS) + " characters")
                end
                set ars_rm_raw_chars to ars_rm_raw_chars + length(ars_rm_item)
                if ars_rm_raw_chars > ARS_MAX_INPUT_CHARS * ARS_MAX_REFERENCES then
                    _ars_fail("references must contain at most " + to_text(ARS_MAX_INPUT_CHARS * ARS_MAX_REFERENCES) + " characters")
                end
                if regex.is_match(ars_rm_item, "\\s") then
                    set ars_rm_has_space to yes
                    if length(value) > ARS_MAX_REFERENCES then
                        _ars_fail("references must contain at most " + to_text(ARS_MAX_REFERENCES) + " references")
                    end
                end
            else
                _ars_fail("references must contain text or token lists")
            end
        end
        if ars_rm_has_list and ars_rm_has_text then
            _ars_fail("references must not mix text and token lists")
        end
        if ars_rm_has_list then
            give back "multi"
        end
        if ars_rm_has_space then
            give back "multi"
        end
        give back "single"
    end

    to _ars_guard_reference_batch(references)
        set ars_grb_total_chars to 0
        set ars_grb_total_entries to 0
        for each ars_grb_item in references
            if is_text(ars_grb_item) then
                if length(ars_grb_item) > ARS_MAX_INPUT_CHARS then
                    _ars_fail("reference must contain at most " + to_text(ARS_MAX_INPUT_CHARS) + " characters")
                end
                set ars_grb_total_chars to ars_grb_total_chars + length(ars_grb_item)
            else if is_list(ars_grb_item) then
                if length(ars_grb_item) > ARS_MAX_TOKENS then
                    _ars_fail("reference must contain at most " + to_text(ARS_MAX_TOKENS) + " tokens")
                end
                set ars_grb_item_chars to 0
                for each ars_grb_token in ars_grb_item
                    if not is_text(ars_grb_token) then
                        _ars_fail("references must contain text or token lists")
                    end
                    if length(ars_grb_token) > ARS_MAX_TOKEN_CHARS then
                        _ars_fail("reference tokens must contain at most " + to_text(ARS_MAX_TOKEN_CHARS) + " characters")
                    end
                    set ars_grb_item_chars to ars_grb_item_chars + length(ars_grb_token)
                    if ars_grb_item_chars > ARS_MAX_INPUT_CHARS then
                        _ars_fail("reference must contain at most " + to_text(ARS_MAX_INPUT_CHARS) + " characters")
                    end
                end
                set ars_grb_total_chars to ars_grb_total_chars + ars_grb_item_chars
                set ars_grb_total_entries to ars_grb_total_entries + length(ars_grb_item)
            else
                _ars_fail("references must contain text or token lists")
            end
            if ars_grb_total_chars > ARS_MAX_INPUT_CHARS * ARS_MAX_REFERENCES then
                _ars_fail("references must contain at most " + to_text(ARS_MAX_INPUT_CHARS * ARS_MAX_REFERENCES) + " characters")
            end
            if ars_grb_total_entries > ARS_MAX_TOKENS * ARS_MAX_REFERENCES then
                _ars_fail("references must contain at most " + to_text(ARS_MAX_TOKENS * ARS_MAX_REFERENCES) + " tokens")
            end
        end
        give back nothing
    end

    to _ars_references(value, options)
        set ars_r_mode to _ars_reference_mode(value, options)
        if ars_r_mode is "single" then
            give back [_ars_tokens(value, options, "reference")]
        end
        if is_text(value) then
            give back [_ars_tokens(value, options, "reference")]
        end
        if length(value) > ARS_MAX_REFERENCES then
            _ars_fail("references must contain at most " + to_text(ARS_MAX_REFERENCES) + " references")
        end
        _ars_guard_reference_batch(value)
        set ars_r_out to []
        for each ars_r_item in value
            append("ars_r_out", _ars_tokens(ars_r_item, options, "reference"))
        end
        give back ars_r_out
    end

    to _ars_ngram_key(parts)
        set ars_key_parts to []
        set ars_key_chars to 0
        for each ars_key_part in parts
            set ars_key_piece to to_text(length(ars_key_part)) + ":" + ars_key_part
            set ars_key_chars to ars_key_chars + length(ars_key_piece)
            if ars_key_chars > ARS_MAX_KEY_CHARS then
                _ars_fail("ngram key construction requires more than " + to_text(ARS_MAX_KEY_CHARS) + " characters")
            end
            append("ars_key_parts", ars_key_piece)
        end
        give back join(ars_key_parts, "")
    end

    to _ars_ngram_count(tokens, size)
        set ars_nc_total to length(tokens)
        if size < 1 or size > ars_nc_total then
            give back 0
        end
        set ars_nc_count to 0
        set ars_nc_index to 0
        while ars_nc_index + size <= ars_nc_total
            set ars_nc_count to ars_nc_count + 1
            set ars_nc_index to ars_nc_index + 1
        end
        give back ars_nc_count
    end

    to _ars_ngrams(tokens, size)
        set ars_ng_out to []
        set ars_ng_total to length(tokens)
        if size < 1 then
            give back ars_ng_out
        end
        if size > ars_ng_total then
            give back ars_ng_out
        end
        set ars_ng_count to ars_ng_total - size + 1
        if ars_ng_count > ARS_MAX_WORK_CELLS / size then
            _ars_fail("ngram construction requires more than " + to_text(ARS_MAX_WORK_CELLS) + " comparison cells")
        end
        if _ars_ngram_key_chars(tokens, size) > ARS_MAX_KEY_CHARS then
            _ars_fail("ngram key construction requires more than " + to_text(ARS_MAX_KEY_CHARS) + " characters")
        end
        set ars_ng_index to 0
        while ars_ng_index + size <= ars_ng_total
            set ars_ng_parts to []
            set ars_ng_offset to 0
            while ars_ng_offset < size
                append("ars_ng_parts", tokens[ars_ng_index + ars_ng_offset])
                set ars_ng_offset to ars_ng_offset + 1
            end
            append("ars_ng_out", _ars_ngram_key(ars_ng_parts))
            set ars_ng_index to ars_ng_index + 1
        end
        give back ars_ng_out
    end

    to _ars_count_map(grams)
        set ars_cm_counts to collections.defaultdict(0)
        for each ars_cm_gram in grams
            set ars_cm_found to collections.get(ars_cm_counts, ars_cm_gram)
            set ars_cm_counts to collections.put(ars_cm_counts, ars_cm_gram, ars_cm_found.value + 1)
        end
        give back ars_cm_counts
    end

    to _ars_min2(first, second)
        if first < second then
            give back first
        end
        give back second
    end

    to _ars_max2(first, second)
        if first > second then
            give back first
        end
        give back second
    end

    to _ars_ratio(numerator, denominator)
        if denominator is 0 then
            give back 0
        end
        give back numerator / denominator
    end

    to _ars_fmeasure(precision, recall, beta)
        set ars_fm_beta_squared to beta * beta
        set ars_fm_denominator to ars_fm_beta_squared * precision + recall
        if ars_fm_denominator is 0 then
            give back 0
        end
        give back (1 + ars_fm_beta_squared) * precision * recall / ars_fm_denominator
    end

    to _ars_rouge_n_pair(candidate_tokens, reference_tokens, size, beta)
        set ars_np_candidate_total to _ars_ngram_count(candidate_tokens, size)
        set ars_np_reference_total to _ars_ngram_count(reference_tokens, size)
        if ars_np_candidate_total is 0 or ars_np_reference_total is 0 then
            give back {
                precision: 0,
                recall: 0,
                fmeasure: 0,
                p: 0,
                r: 0,
                f: 0,
                overlap: 0,
                candidate_ngrams: ars_np_candidate_total,
                reference_ngrams: ars_np_reference_total
            }
        end
        set ars_np_candidate to _ars_ngrams(candidate_tokens, size)
        set ars_np_reference to _ars_ngrams(reference_tokens, size)
        set ars_np_candidate_counts to _ars_count_map(ars_np_candidate)
        set ars_np_reference_counts to _ars_count_map(ars_np_reference)
        set ars_np_overlap to 0
        for each ars_np_entry in ars_np_candidate_counts.entries
            set ars_np_reference_count to collections.get(ars_np_reference_counts, ars_np_entry[0]).value
            set ars_np_overlap to ars_np_overlap + _ars_min2(ars_np_entry[1], ars_np_reference_count)
        end
        set ars_np_precision to _ars_ratio(ars_np_overlap, ars_np_candidate_total)
        set ars_np_recall to _ars_ratio(ars_np_overlap, ars_np_reference_total)
        set ars_np_fmeasure to _ars_fmeasure(ars_np_precision, ars_np_recall, beta)
        give back {
            precision: ars_np_precision,
            recall: ars_np_recall,
            fmeasure: ars_np_fmeasure,
            p: ars_np_precision,
            r: ars_np_recall,
            f: ars_np_fmeasure,
            overlap: ars_np_overlap,
            candidate_ngrams: ars_np_candidate_total,
            reference_ngrams: ars_np_reference_total
        }
    end

    to _ars_lcs_tokens(candidate_tokens, reference_tokens)
        set ars_lcs_candidate_length to length(candidate_tokens)
        set ars_lcs_reference_length to length(reference_tokens)
        if ars_lcs_candidate_length is 0 or ars_lcs_reference_length is 0 then
            give back 0
        end
        if ars_lcs_candidate_length > 0 and ars_lcs_reference_length > ARS_MAX_WORK_CELLS / ars_lcs_candidate_length then
            _ars_fail("lcs requires more than " + to_text(ARS_MAX_WORK_CELLS) + " comparison cells")
        end
        set ars_lcs_previous to []
        set ars_lcs_index to 0
        while ars_lcs_index <= ars_lcs_reference_length
            append("ars_lcs_previous", 0)
            set ars_lcs_index to ars_lcs_index + 1
        end
        set ars_lcs_row to 0
        while ars_lcs_row < ars_lcs_candidate_length
            set ars_lcs_token to candidate_tokens[ars_lcs_row]
            set ars_lcs_current to [0]
            set ars_lcs_column to 1
            while ars_lcs_column <= ars_lcs_reference_length
                if ars_lcs_token is reference_tokens[ars_lcs_column - 1] then
                    append("ars_lcs_current", ars_lcs_previous[ars_lcs_column - 1] + 1)
                else
                    set ars_lcs_skip_candidate to ars_lcs_previous[ars_lcs_column]
                    set ars_lcs_skip_reference to ars_lcs_current[ars_lcs_column - 1]
                    append("ars_lcs_current", _ars_max2(ars_lcs_skip_candidate, ars_lcs_skip_reference))
                end
                set ars_lcs_column to ars_lcs_column + 1
            end
            set ars_lcs_previous to ars_lcs_current
            set ars_lcs_row to ars_lcs_row + 1
        end
        give back ars_lcs_previous[ars_lcs_reference_length]
    end

    to _ars_rouge_l_pair(candidate_tokens, reference_tokens, beta)
        set ars_lp_lcs to _ars_lcs_tokens(candidate_tokens, reference_tokens)
        set ars_lp_precision to _ars_ratio(ars_lp_lcs, length(candidate_tokens))
        set ars_lp_recall to _ars_ratio(ars_lp_lcs, length(reference_tokens))
        set ars_lp_fmeasure to _ars_fmeasure(ars_lp_precision, ars_lp_recall, beta)
        give back {
            precision: ars_lp_precision,
            recall: ars_lp_recall,
            fmeasure: ars_lp_fmeasure,
            p: ars_lp_precision,
            r: ars_lp_recall,
            f: ars_lp_fmeasure,
            lcs: ars_lp_lcs,
            candidate_length: length(candidate_tokens),
            reference_length: length(reference_tokens)
        }
    end

    to _ars_collect(records, field)
        set ars_c_out to []
        for each ars_c_record in records
            append("ars_c_out", collections.field(ars_c_record, field))
        end
        give back ars_c_out
    end

    to _ars_max_values(values)
        if length(values) is 0 then
            give back 0
        end
        set ars_mv_best to values[0]
        for each ars_mv_value in values
            if ars_mv_value > ars_mv_best then
                set ars_mv_best to ars_mv_value
            end
        end
        give back ars_mv_best
    end

    to _ars_mean_values(values)
        if length(values) is 0 then
            give back 0
        end
        set ars_mean_total to 0
        for each ars_mean_value in values
            set ars_mean_total to ars_mean_total + ars_mean_value
        end
        give back ars_mean_total / length(values)
    end

    to _ars_best_record(records)
        if length(records) is 0 then
            give back nothing
        end
        set ars_br_best to records[0]
        for each ars_br_record in records
            if ars_br_record.fmeasure > ars_br_best.fmeasure then
                set ars_br_best to ars_br_record
            end
        end
        give back ars_br_best
    end

    to _ars_summary(records)
        set ars_s_precisions to _ars_collect(records, "precision")
        set ars_s_recalls to _ars_collect(records, "recall")
        set ars_s_fmeasures to _ars_collect(records, "fmeasure")
        set ars_s_max_precision to _ars_max_values(ars_s_precisions)
        set ars_s_max_recall to _ars_max_values(ars_s_recalls)
        set ars_s_max_fmeasure to _ars_max_values(ars_s_fmeasures)
        set ars_s_mean_precision to _ars_mean_values(ars_s_precisions)
        set ars_s_mean_recall to _ars_mean_values(ars_s_recalls)
        set ars_s_mean_fmeasure to _ars_mean_values(ars_s_fmeasures)
        set ars_s_best to _ars_best_record(records)
        set ars_s_best_precision to 0
        set ars_s_best_recall to 0
        set ars_s_best_fmeasure to 0
        if ars_s_best is not nothing then
            set ars_s_best_precision to ars_s_best.precision
            set ars_s_best_recall to ars_s_best.recall
            set ars_s_best_fmeasure to ars_s_best.fmeasure
        end
        set ars_s_max to {
            precision: ars_s_max_precision,
            recall: ars_s_max_recall,
            fmeasure: ars_s_max_fmeasure,
            p: ars_s_max_precision,
            r: ars_s_max_recall,
            f: ars_s_max_fmeasure
        }
        set ars_s_mean to {
            precision: ars_s_mean_precision,
            recall: ars_s_mean_recall,
            fmeasure: ars_s_mean_fmeasure,
            p: ars_s_mean_precision,
            r: ars_s_mean_recall,
            f: ars_s_mean_fmeasure
        }
        give back {
            precision: ars_s_best_precision,
            recall: ars_s_best_recall,
            fmeasure: ars_s_best_fmeasure,
            p: ars_s_best_precision,
            r: ars_s_best_recall,
            f: ars_s_best_fmeasure,
            max: ars_s_max,
            mean: ars_s_mean,
            per_reference: records,
            reference_count: length(records)
        }
    end

    to _ars_n_size(n, options)
        set ars_ns_raw to n
        if ars_ns_raw is nothing then
            set ars_ns_raw to _ars_option(options, ["n", "ngram", "order"], 1)
        end
        if ars_ns_raw is nothing then
            set ars_ns_raw to 1
        end
        give back _ars_order(ars_ns_raw, "n")
    end

    to _ars_rouge_n_detail(candidate_tokens, reference_tokens_list, size, beta)
        _ars_guard_batch(candidate_tokens, reference_tokens_list, size, no)
        set ars_nd_records to []
        for each ars_nd_reference in reference_tokens_list
            append("ars_nd_records", _ars_rouge_n_pair(candidate_tokens, ars_nd_reference, size, beta))
        end
        set ars_nd_summary to _ars_summary(ars_nd_records)
        set ars_nd_overlap to 0
        set ars_nd_candidate_ngrams to 0
        set ars_nd_reference_ngrams to 0
        set ars_nd_best to _ars_best_record(ars_nd_records)
        if ars_nd_best is not nothing then
            set ars_nd_overlap to ars_nd_best.overlap
            set ars_nd_candidate_ngrams to ars_nd_best.candidate_ngrams
            set ars_nd_reference_ngrams to ars_nd_best.reference_ngrams
        end
        give back {
            n: size,
            beta: beta,
            precision: ars_nd_summary.precision,
            recall: ars_nd_summary.recall,
            fmeasure: ars_nd_summary.fmeasure,
            p: ars_nd_summary.p,
            r: ars_nd_summary.r,
            f: ars_nd_summary.f,
            overlap: ars_nd_overlap,
            candidate_ngrams: ars_nd_candidate_ngrams,
            reference_ngrams: ars_nd_reference_ngrams,
            max: ars_nd_summary.max,
            mean: ars_nd_summary.mean,
            per_reference: ars_nd_summary.per_reference,
            references: ars_nd_summary.per_reference,
            reference_count: ars_nd_summary.reference_count
        }
    end

    to _ars_rouge_l_detail(candidate_tokens, reference_tokens_list, beta)
        _ars_guard_batch(candidate_tokens, reference_tokens_list, 0, yes)
        set ars_ld_records to []
        for each ars_ld_reference in reference_tokens_list
            append("ars_ld_records", _ars_rouge_l_pair(candidate_tokens, ars_ld_reference, beta))
        end
        set ars_ld_summary to _ars_summary(ars_ld_records)
        set ars_ld_lcs to 0
        set ars_ld_candidate_length to 0
        set ars_ld_reference_length to 0
        set ars_ld_best to _ars_best_record(ars_ld_records)
        if ars_ld_best is not nothing then
            set ars_ld_lcs to ars_ld_best.lcs
            set ars_ld_candidate_length to ars_ld_best.candidate_length
            set ars_ld_reference_length to ars_ld_best.reference_length
        end
        give back {
            beta: beta,
            precision: ars_ld_summary.precision,
            recall: ars_ld_summary.recall,
            fmeasure: ars_ld_summary.fmeasure,
            p: ars_ld_summary.p,
            r: ars_ld_summary.r,
            f: ars_ld_summary.f,
            lcs: ars_ld_lcs,
            candidate_length: ars_ld_candidate_length,
            reference_length: ars_ld_reference_length,
            max: ars_ld_summary.max,
            mean: ars_ld_summary.mean,
            per_reference: ars_ld_summary.per_reference,
            references: ars_ld_summary.per_reference,
            reference_count: ars_ld_summary.reference_count
        }
    end

    to tokenize(value, options)
        set ars_t_opts to _ars_options(options)
        _ars_n_size(nothing, ars_t_opts)
        _ars_beta(ars_t_opts)
        _ars_detail(ars_t_opts)
        _ars_multi(ars_t_opts)
        give back _ars_tokens(value, ars_t_opts, "value")
    end

    to lcs_length(candidate, reference, options)
        set ars_ll_opts to _ars_options(options)
        _ars_n_size(nothing, ars_ll_opts)
        _ars_beta(ars_ll_opts)
        _ars_detail(ars_ll_opts)
        _ars_multi(ars_ll_opts)
        set ars_ll_candidate to _ars_tokens(candidate, ars_ll_opts, "candidate")
        set ars_ll_reference to _ars_tokens(reference, ars_ll_opts, "reference")
        give back _ars_lcs_tokens(ars_ll_candidate, ars_ll_reference)
    end

    to rouge_n(candidate, references, n, options)
        set ars_n_opts to options
        set ars_n_order to n
        if is_record(n) then
            if options is not nothing then
                _ars_fail("options must be provided only once")
            end
            set ars_n_opts to n
            set ars_n_order to nothing
        end
        set ars_n_opts to _ars_options(ars_n_opts)
        set ars_n_size to _ars_n_size(ars_n_order, ars_n_opts)
        set ars_n_beta to _ars_beta(ars_n_opts)
        set ars_n_want_detail to _ars_detail(ars_n_opts)
        set ars_n_candidate to _ars_tokens(candidate, ars_n_opts, "candidate")
        set ars_n_references to _ars_references(references, ars_n_opts)
        set ars_n_detail to _ars_rouge_n_detail(ars_n_candidate, ars_n_references, ars_n_size, ars_n_beta)
        if ars_n_want_detail then
            give back ars_n_detail
        end
        give back ars_n_detail.fmeasure
    end

    to rouge_l(candidate, references, options)
        set ars_l_opts to options
        if is_number(options) then
            set ars_l_opts to {beta: options}
        end
        set ars_l_opts to _ars_options(ars_l_opts)
        _ars_n_size(nothing, ars_l_opts)
        set ars_l_beta to _ars_beta(ars_l_opts)
        set ars_l_want_detail to _ars_detail(ars_l_opts)
        set ars_l_candidate to _ars_tokens(candidate, ars_l_opts, "candidate")
        set ars_l_references to _ars_references(references, ars_l_opts)
        set ars_l_detail to _ars_rouge_l_detail(ars_l_candidate, ars_l_references, ars_l_beta)
        if ars_l_want_detail then
            give back ars_l_detail
        end
        give back ars_l_detail.fmeasure
    end

    to score(candidate, references, options)
        set ars_sc_opts to _ars_options(options)
        set ars_sc_size to _ars_n_size(nothing, ars_sc_opts)
        set ars_sc_beta to _ars_beta(ars_sc_opts)
        _ars_detail(ars_sc_opts)
        set ars_sc_candidate to _ars_tokens(candidate, ars_sc_opts, "candidate")
        set ars_sc_references to _ars_references(references, ars_sc_opts)
        _ars_guard_batch(ars_sc_candidate, ars_sc_references, ars_sc_size, yes)
        set ars_sc_n_records to []
        set ars_sc_l_records to []
        set ars_sc_combined to []
        set ars_sc_index to 0
        for each ars_sc_reference in ars_sc_references
            set ars_sc_n_record to _ars_rouge_n_pair(ars_sc_candidate, ars_sc_reference, ars_sc_size, ars_sc_beta)
            set ars_sc_l_record to _ars_rouge_l_pair(ars_sc_candidate, ars_sc_reference, ars_sc_beta)
            append("ars_sc_n_records", ars_sc_n_record)
            append("ars_sc_l_records", ars_sc_l_record)
            set ars_sc_item to {
                index: ars_sc_index,
                precision: ars_sc_n_record.precision,
                recall: ars_sc_n_record.recall,
                fmeasure: ars_sc_n_record.fmeasure,
                n_precision: ars_sc_n_record.precision,
                n_recall: ars_sc_n_record.recall,
                n_fmeasure: ars_sc_n_record.fmeasure,
                l_precision: ars_sc_l_record.precision,
                l_recall: ars_sc_l_record.recall,
                l_fmeasure: ars_sc_l_record.fmeasure,
                rouge_n: ars_sc_n_record,
                rouge_l: ars_sc_l_record
            }
            append("ars_sc_combined", ars_sc_item)
            set ars_sc_index to ars_sc_index + 1
        end
        set ars_sc_n_summary to _ars_summary(ars_sc_n_records)
        set ars_sc_l_summary to _ars_summary(ars_sc_l_records)
        give back {
            n: ars_sc_size,
            beta: ars_sc_beta,
            candidate_length: length(ars_sc_candidate),
            reference_count: length(ars_sc_references),
            precision: ars_sc_l_summary.precision,
            recall: ars_sc_l_summary.recall,
            fmeasure: ars_sc_l_summary.fmeasure,
            p: ars_sc_l_summary.p,
            r: ars_sc_l_summary.r,
            f: ars_sc_l_summary.f,
            rouge_n: ars_sc_n_summary,
            rouge_l: ars_sc_l_summary,
            max: {
                rouge_n: ars_sc_n_summary.max,
                rouge_l: ars_sc_l_summary.max
            },
            mean: {
                rouge_n: ars_sc_n_summary.mean,
                rouge_l: ars_sc_l_summary.mean
            },
            references: ars_sc_combined,
            per_reference: ars_sc_combined
        }
    end

    to rouge(candidate, references, options)
        give back score(candidate, references, options)
    end

    to rouge_n_score(candidate, references, n, options)
        give back rouge_n(candidate, references, n, options)
    end

    to rouge_l_score(candidate, references, options)
        give back rouge_l(candidate, references, options)
    end

    export tokenize, lcs_length, rouge_n, rouge_l, score, rouge, rouge_n_score, rouge_l_score
end
