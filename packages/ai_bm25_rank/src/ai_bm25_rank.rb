module ai_bm25_rank
    constant DEFAULT_K1 to 1.5
    constant DEFAULT_B to 0.75
    constant SPLIT_PATTERN to "[^\\pL\\pN\\pM]+"
    constant NUMBER_PATTERN to "\\A\\pN+\\z"
    constant MARK_ONLY_PATTERN to "\\A\\pM+\\z"
    constant ASCII_ALNUM_PATTERN to "[A-Za-z0-9]"
    constant ASCII_LETTER_PATTERN to "[A-Za-z]"
    constant ASCII_DIGITS_PATTERN to "\\A[0-9]+\\z"
    constant BM25_MAX_INPUT_CHARS to 200000
    constant BM25_MAX_TOKEN_CHARS to 4096
    constant BM25_MAX_TOKENS to 20000
    constant BM25_MAX_QUERY_TOKENS to 1024
    constant BM25_MAX_DOCUMENTS to 20000
    constant BM25_MAX_CORPUS_TOKENS to 200000
    constant BM25_MAX_CORPUS_RAW_TOKENS to 200000
    constant BM25_MAX_CORPUS_CHARS to 2000000
    constant BM25_MAX_STOPWORDS to 10000
    constant BM25_MAX_K1 to 1000000
    constant BM25_MAX_WORK_CELLS to 4000000
    constant BM25_MAX_COUNT to 9007199254740992

    set _bm25_fail to to(reason)
        assert(no, "ai_bm25_rank: " + reason)
        // Defense in depth: still raise even if assertions are disabled.
        set bm25_f_impossible to [][0]
        give back bm25_f_impossible
    end

    set _bm25_options to to(value)
        if value is nothing then
            give back {}
        end
        if not is_record(value) then
            _bm25_fail("options must be a record when provided")
        end
        give back value
    end

    set _bm25_option to to(options, names, fallback)
        if is_record(options) then
            for each bm25_o_name in names
                if bm25_o_name is in keys(options) then
                    set bm25_o_value to collections.field(options, bm25_o_name)
                    if bm25_o_value is nothing then
                        _bm25_fail(bm25_o_name + " must not be nothing")
                    end
                    give back bm25_o_value
                end
            end
        end
        give back fallback
    end

    set _bm25_guard_chars to to(value, label)
        if length(value) > BM25_MAX_INPUT_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
        end
        give back nothing
    end

    set _bm25_guard_token_chars to to(value, label)
        if length(value) > BM25_MAX_TOKEN_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
        end
        give back nothing
    end

    set _bm25_is_finite to to(value)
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

    set _bm25_yes_no to to(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _bm25_fail(label + " must be yes or no")
        give back no
    end

    set _bm25_lowercase to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["lowercase", "lower"], yes), "lowercase")
    end

    set _bm25_keep_numbers to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["keep_numbers", "keep_numeric"], yes), "keep_numbers")
    end

    set _bm25_min_length to to(options)
        set bm25_ml_value to _bm25_option(options, ["min_length", "min_len"], 1)
        if bm25_ml_value is yes then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value is no then
            _bm25_fail("min_length must be a whole number")
        end
        if not _bm25_is_finite(bm25_ml_value) then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value % 1 is not 0 then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value < 0 then
            _bm25_fail("min_length must not be negative")
        end
        if bm25_ml_value > BM25_MAX_COUNT then
            _bm25_fail("min_length must be at most " + to_text(BM25_MAX_COUNT))
        end
        give back bm25_ml_value
    end

    set _bm25_stopwords to to(options, lower)
        set bm25_sw_raw to []
        set bm25_sw_found to no
        if is_record(options) then
            for each bm25_sw_name in ["stopwords", "stop_words", "stop"]
                if bm25_sw_name is in keys(options) then
                    if bm25_sw_found is no then
                        set bm25_sw_candidate to collections.field(options, bm25_sw_name)
                        if bm25_sw_candidate is nothing then
                            _bm25_fail("stopwords must be text or a list of text")
                        end
                        set bm25_sw_raw to bm25_sw_candidate
                        set bm25_sw_found to yes
                    end
                end
            end
        end
        if is_text(bm25_sw_raw) then
            _bm25_guard_chars(bm25_sw_raw, "stopwords")
            if text.count(bm25_sw_raw, ",") + 1 > BM25_MAX_STOPWORDS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_STOPWORDS) + " terms")
            end
            set bm25_sw_raw to text.split(bm25_sw_raw, ",")
        end
        if not is_list(bm25_sw_raw) then
            _bm25_fail("stopwords must be text or a list of text")
        end
        if length(bm25_sw_raw) > BM25_MAX_STOPWORDS then
            _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_STOPWORDS) + " terms")
        end
        set bm25_sw_out to []
        set bm25_sw_chars to 0
        for each bm25_sw_item in bm25_sw_raw
            if not is_text(bm25_sw_item) then
                _bm25_fail("stopwords must be text or a list of text")
            end
            _bm25_guard_token_chars(bm25_sw_item, "stopwords")
            set bm25_sw_word to text.trim(bm25_sw_item)
            if lower then
                set bm25_sw_word to lowercase(bm25_sw_word)
            end
            _bm25_guard_token_chars(bm25_sw_word, "stopwords")
            set bm25_sw_chars to bm25_sw_chars + length(bm25_sw_word)
            if bm25_sw_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            if bm25_sw_word is not "" then
                append("bm25_sw_out", bm25_sw_word)
            end
        end
        give back bm25_sw_out
    end

    set _bm25_nonempty_tokens to to(parts)
        set bm25_ne_out to []
        for each bm25_ne_part in parts
            if bm25_ne_part is not "" then
                append("bm25_ne_out", bm25_ne_part)
            end
        end
        give back bm25_ne_out
    end

    set _bm25_guard_text_token_count to to(value, label)
        set bm25_gtt_norm to text.trim(regex.replace(value, SPLIT_PATTERN, " "))
        if bm25_gtt_norm is "" then
            give back 0
        end
        set bm25_gtt_count to text.count(bm25_gtt_norm, " ") + 1
        if bm25_gtt_count > BM25_MAX_TOKENS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
        end
        give back bm25_gtt_count
    end

    set _bm25_raw_terms to to(value, label)
        if is_text(value) then
            _bm25_guard_chars(value, label)
            _bm25_guard_text_token_count(value, label)
            set bm25_rt_split to _bm25_nonempty_tokens(regex.split(value, SPLIT_PATTERN))
            if length(bm25_rt_split) > BM25_MAX_TOKENS then
                _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
            end
            give back bm25_rt_split
        end
        if is_list(value) then
            if length(value) > BM25_MAX_TOKENS then
                _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
            end
            set bm25_rt_out to []
            set bm25_rt_chars to 0
            for each bm25_rt_item in value
                if not is_text(bm25_rt_item) then
                    _bm25_fail(label + " must be text or a list of text tokens")
                end
                _bm25_guard_token_chars(bm25_rt_item, label + " token")
                set bm25_rt_token to text.trim(bm25_rt_item)
                _bm25_guard_token_chars(bm25_rt_token, label + " token")
                set bm25_rt_chars to bm25_rt_chars + length(bm25_rt_token)
                if bm25_rt_chars > BM25_MAX_INPUT_CHARS then
                    _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                append("bm25_rt_out", bm25_rt_token)
            end
            give back bm25_rt_out
        end
        _bm25_fail(label + " must be text or a list of text tokens")
        give back []
    end

    set _bm25_sorted_unique to to(values)
        set bm25_su_out to []
        for each bm25_su_item in sort(values)
            set bm25_su_len to length(bm25_su_out)
            if bm25_su_len is 0 then
                append("bm25_su_out", bm25_su_item)
            else if bm25_su_out[bm25_su_len - 1] is not bm25_su_item then
                append("bm25_su_out", bm25_su_item)
            end
        end
        give back bm25_su_out
    end

    set _bm25_prepare to to(options)
        set bm25_p_opts to _bm25_options(options)
        set bm25_p_lower to _bm25_lowercase(bm25_p_opts)
        set bm25_p_min to _bm25_min_length(bm25_p_opts)
        set bm25_p_numbers to _bm25_keep_numbers(bm25_p_opts)
        set bm25_p_stopwords to _bm25_sorted_unique(_bm25_stopwords(bm25_p_opts, bm25_p_lower))
        give back {
            options: bm25_p_opts,
            lower: bm25_p_lower,
            min_length: bm25_p_min,
            keep_numbers: bm25_p_numbers,
            stopwords: bm25_p_stopwords,
            stop_count: length(bm25_p_stopwords)
        }
    end

    set _bm25_sorted_contains to to(values, target)
        if target is in values then
            give back yes
        end
        give back no
    end

    set _bm25_is_stopword to to(prepared, token)
        if prepared.stop_count is 0 then
            give back no
        end
        give back _bm25_sorted_contains(prepared.stopwords, token)
    end

    set _bm25_terms_from_raw to to(raw, prepared)
        set bm25_tp_out to []
        for each bm25_tp_item in raw
            _bm25_guard_token_chars(bm25_tp_item, "text token")
            set bm25_tp_token to text.trim(bm25_tp_item)
            if prepared.lower then
                set bm25_tp_token to lowercase(bm25_tp_token)
            end
            if bm25_tp_token is not "" then
                _bm25_guard_token_chars(bm25_tp_token, "text token")
                set bm25_tp_mark_only to no
                if not regex.is_match(bm25_tp_token, ASCII_ALNUM_PATTERN) then
                    if regex.is_match(bm25_tp_token, MARK_ONLY_PATTERN) then
                        set bm25_tp_mark_only to yes
                    end
                end
                if bm25_tp_mark_only is no then
                    if length(bm25_tp_token) >= prepared.min_length then
                        set bm25_tp_keep to yes
                        if prepared.keep_numbers is no then
                            set bm25_tp_is_number to no
                            if not regex.is_match(bm25_tp_token, ASCII_LETTER_PATTERN) then
                                if regex.is_match(bm25_tp_token, ASCII_DIGITS_PATTERN) then
                                    set bm25_tp_is_number to yes
                                else if regex.is_match(bm25_tp_token, NUMBER_PATTERN) then
                                    set bm25_tp_is_number to yes
                                end
                            end
                            if bm25_tp_is_number then
                                set bm25_tp_keep to no
                            end
                        end
                        if bm25_tp_keep then
                            if not _bm25_is_stopword(prepared, bm25_tp_token) then
                                append("bm25_tp_out", bm25_tp_token)
                            end
                        end
                    end
                end
            end
        end
        give back bm25_tp_out
    end

    set _bm25_terms_prepared to to(value, prepared)
        give back _bm25_terms_from_raw(_bm25_raw_terms(value, "text"), prepared)
    end

    set _bm25_terms to to(value, options)
        give back _bm25_terms_prepared(value, _bm25_prepare(options))
    end

    set _bm25_unique to to(values)
        set bm25_u_out to []
        for each bm25_u_item in values
            if not (bm25_u_item is in bm25_u_out) then
                append("bm25_u_out", bm25_u_item)
            end
        end
        give back bm25_u_out
    end

    set _bm25_tf_map to to(terms)
        set bm25_tf_counts to collections.defaultdict(0)
        for each bm25_tf_term in terms
            set bm25_tf_found to collections.get(bm25_tf_counts, bm25_tf_term)
            set bm25_tf_counts to collections.put(bm25_tf_counts, bm25_tf_term, bm25_tf_found.value + 1)
        end
        give back bm25_tf_counts
    end

    set _bm25_tf_entries to to(terms)
        set bm25_te_items to []
        set bm25_te_index to 0
        for each bm25_te_term in terms
            append("bm25_te_items", {term: bm25_te_term, first: bm25_te_index})
            set bm25_te_index to bm25_te_index + 1
        end
        set bm25_te_sorted to sort(bm25_te_items, "term")
        set bm25_te_groups to []
        set bm25_te_pos to 0
        set bm25_te_total to length(bm25_te_sorted)
        while bm25_te_pos < bm25_te_total
            set bm25_te_current to bm25_te_sorted[bm25_te_pos]
            set bm25_te_count to 0
            set bm25_te_first to bm25_te_current.first
            while bm25_te_pos < bm25_te_total
                if bm25_te_sorted[bm25_te_pos].term is not bm25_te_current.term then
                    break
                end
                set bm25_te_count to bm25_te_count + 1
                if bm25_te_sorted[bm25_te_pos].first < bm25_te_first then
                    set bm25_te_first to bm25_te_sorted[bm25_te_pos].first
                end
                set bm25_te_pos to bm25_te_pos + 1
            end
            append("bm25_te_groups", {term: bm25_te_current.term, count: bm25_te_count, first: bm25_te_first})
        end
        give back sort(bm25_te_groups, "first")
    end

    set _bm25_tf_count to to(entries, term)
        for each bm25_tc_entry in entries
            if bm25_tc_entry.term is term then
                give back bm25_tc_entry.count
            end
        end
        give back 0
    end

    set _bm25_df_map to to(documents)
        set bm25_df_counts to collections.defaultdict(0)
        for each bm25_df_doc in documents
            set bm25_df_seen to collections.defaultdict(0)
            for each bm25_df_term in bm25_df_doc
                set bm25_df_flag to collections.get(bm25_df_seen, bm25_df_term)
                if bm25_df_flag.value is 0 then
                    set bm25_df_seen to collections.put(bm25_df_seen, bm25_df_term, 1)
                    set bm25_df_found to collections.get(bm25_df_counts, bm25_df_term)
                    set bm25_df_counts to collections.put(bm25_df_counts, bm25_df_term, bm25_df_found.value + 1)
                end
            end
        end
        give back bm25_df_counts
    end

    set _bm25_documents to to(corpus, prepared)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        if length(corpus) > BM25_MAX_DOCUMENTS then
            _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_DOCUMENTS) + " documents")
        end
        set bm25_d_pre_raw to 0
        for each bm25_d_pre_item in corpus
            if is_list(bm25_d_pre_item) then
                if length(bm25_d_pre_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                set bm25_d_pre_raw to bm25_d_pre_raw + length(bm25_d_pre_item)
                if bm25_d_pre_raw > BM25_MAX_CORPUS_RAW_TOKENS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                end
            else if not is_text(bm25_d_pre_item) then
                _bm25_fail("corpus must be a list of documents")
            end
        end
        set bm25_d_out to []
        set bm25_d_total to 0
        set bm25_d_raw_total to 0
        set bm25_d_chars to 0
        for each bm25_d_item in corpus
            set bm25_d_raw to []
            set bm25_d_empty_doc to no
            if is_text(bm25_d_item) then
                set bm25_d_item_len to length(bm25_d_item)
                if bm25_d_item_len > BM25_MAX_INPUT_CHARS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                set bm25_d_chars to bm25_d_chars + bm25_d_item_len
                if bm25_d_chars > BM25_MAX_CORPUS_CHARS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                end
                if bm25_d_item_len is 0 then
                    set bm25_d_terms to []
                    set bm25_d_empty_doc to yes
                else
                    _bm25_guard_text_token_count(bm25_d_item, "corpus document")
                    set bm25_d_raw to _bm25_nonempty_tokens(regex.split(bm25_d_item, SPLIT_PATTERN))
                    if length(bm25_d_raw) > BM25_MAX_TOKENS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                    end
                    set bm25_d_empty_doc to no
                end
            else if is_list(bm25_d_item) then
                if length(bm25_d_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                set bm25_d_raw_total to bm25_d_raw_total + length(bm25_d_item)
                if bm25_d_raw_total > BM25_MAX_CORPUS_RAW_TOKENS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                end
                set bm25_d_item_chars to 0
                set bm25_d_terms to []
                for each bm25_d_token in bm25_d_item
                    if not is_text(bm25_d_token) then
                        _bm25_fail("corpus must be a list of documents")
                    end
                    set bm25_d_token_len to length(bm25_d_token)
                    if bm25_d_token_len > BM25_MAX_TOKEN_CHARS then
                        _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                    end
                    set bm25_d_token_clean to text.trim(bm25_d_token)
                    set bm25_d_token_len to length(bm25_d_token_clean)
                    if bm25_d_token_len > BM25_MAX_TOKEN_CHARS then
                        _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                    end
                    set bm25_d_item_chars to bm25_d_item_chars + bm25_d_token_len
                    if bm25_d_item_chars > BM25_MAX_INPUT_CHARS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                    end
                    if bm25_d_token_len > 0 then
                        if prepared.lower then
                            set bm25_d_token_clean to lowercase(bm25_d_token_clean)
                            set bm25_d_token_len to length(bm25_d_token_clean)
                            if bm25_d_token_len > BM25_MAX_TOKEN_CHARS then
                                _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                            end
                        end
                        if bm25_d_token_len >= prepared.min_length then
                            set bm25_d_mark_only to no
                            if not regex.is_match(bm25_d_token_clean, ASCII_ALNUM_PATTERN) then
                                if regex.is_match(bm25_d_token_clean, MARK_ONLY_PATTERN) then
                                    set bm25_d_mark_only to yes
                                end
                            end
                            if bm25_d_mark_only is no then
                                set bm25_d_keep to yes
                                if prepared.keep_numbers is no then
                                    set bm25_d_is_number to no
                                    if not regex.is_match(bm25_d_token_clean, ASCII_LETTER_PATTERN) then
                                        if regex.is_match(bm25_d_token_clean, ASCII_DIGITS_PATTERN) then
                                            set bm25_d_is_number to yes
                                        else if regex.is_match(bm25_d_token_clean, NUMBER_PATTERN) then
                                            set bm25_d_is_number to yes
                                        end
                                    end
                                    if bm25_d_is_number then
                                        set bm25_d_keep to no
                                    end
                                end
                                if bm25_d_keep then
                                    if not _bm25_is_stopword(prepared, bm25_d_token_clean) then
                                        append("bm25_d_terms", bm25_d_token_clean)
                                    end
                                end
                            end
                        end
                    end
                end
                set bm25_d_chars to bm25_d_chars + bm25_d_item_chars
                if bm25_d_chars > BM25_MAX_CORPUS_CHARS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                end
            else
                _bm25_fail("corpus must be a list of documents")
            end
            if is_list(bm25_d_item) is no then
                if bm25_d_empty_doc is no then
                    set bm25_d_raw_total to bm25_d_raw_total + length(bm25_d_raw)
                    if bm25_d_raw_total > BM25_MAX_CORPUS_RAW_TOKENS then
                        _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                    end
                    set bm25_d_terms to _bm25_terms_from_raw(bm25_d_raw, prepared)
                end
            end
            set bm25_d_total to bm25_d_total + length(bm25_d_terms)
            if bm25_d_total > BM25_MAX_CORPUS_TOKENS then
                _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_TOKENS) + " tokens")
            end
            append("bm25_d_out", bm25_d_terms)
        end
        give back bm25_d_out
    end

    set _bm25_query_unique to to(query, prepared)
        set bm25_qu_terms to _bm25_terms_prepared(query, prepared)
        if length(bm25_qu_terms) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        set bm25_qu_unique to _bm25_unique(bm25_qu_terms)
        if length(bm25_qu_unique) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        give back bm25_qu_unique
    end

    set _bm25_guard_work to to(unique_terms, documents, extra_terms)
        set bm25_gw_total to 0
        for each bm25_gw_doc in documents
            set bm25_gw_total to bm25_gw_total + length(bm25_gw_doc)
        end
        if extra_terms is not nothing then
            set bm25_gw_total to bm25_gw_total + length(extra_terms)
        end
        if length(unique_terms) * bm25_gw_total > BM25_MAX_WORK_CELLS then
            _bm25_fail("query and corpus require more than " + to_text(BM25_MAX_WORK_CELLS) + " term comparisons")
        end
        give back nothing
    end

    set _bm25_term_document_frequency to to(term, documents)
        set bm25_tdf_count to 0
        for each bm25_tdf_doc in documents
            if term is in bm25_tdf_doc then
                set bm25_tdf_count to bm25_tdf_count + 1
            end
        end
        give back bm25_tdf_count
    end

    set _bm25_query_weights to to(unique_terms, documents, document_count, use_idf)
        set bm25_qw_out to []
        for each bm25_qw_term in unique_terms
            set bm25_qw_weight to 1
            if use_idf then
                set bm25_qw_df to _bm25_term_document_frequency(bm25_qw_term, documents)
                set bm25_qw_weight to _bm25_idf_value(bm25_qw_df, document_count)
            end
            append("bm25_qw_out", bm25_qw_weight)
        end
        give back bm25_qw_out
    end

    set _bm25_average_length to to(documents)
        if length(documents) is 0 then
            give back 0
        end
        set bm25_al_total to 0
        for each bm25_al_doc in documents
            set bm25_al_total to bm25_al_total + length(bm25_al_doc)
        end
        give back bm25_al_total / length(documents)
    end

    set _bm25_int to to(value, label)
        if value is yes then
            _bm25_fail(label + " must be a whole number")
        end
        if value is no then
            _bm25_fail(label + " must be a whole number")
        end
        if not _bm25_is_finite(value) then
            _bm25_fail(label + " must be a whole number")
        end
        if value % 1 is not 0 then
            _bm25_fail(label + " must be a whole number")
        end
        give back value
    end

    set _bm25_count to to(value, label)
        set bm25_c_value to _bm25_int(value, label)
        if bm25_c_value < 0 then
            _bm25_fail(label + " must not be negative")
        end
        if bm25_c_value > BM25_MAX_COUNT then
            _bm25_fail(label + " must be at most " + to_text(BM25_MAX_COUNT))
        end
        give back bm25_c_value
    end

    set _bm25_idf_value to to(document_frequency, document_count)
        if document_count <= 0 then
            give back 0
        end
        set bm25_iv_value to math.log(document_count + 1) - math.log(document_frequency + 0.5)
        if bm25_iv_value < 0 then
            give back 0
        end
        give back bm25_iv_value
    end

    set _bm25_k1 to to(options)
        set bm25_k1_value to _bm25_option(options, ["k1"], DEFAULT_K1)
        if bm25_k1_value is yes then
            _bm25_fail("k1 must be a number")
        end
        if bm25_k1_value is no then
            _bm25_fail("k1 must be a number")
        end
        if not is_number(bm25_k1_value) then
            _bm25_fail("k1 must be a number")
        end
        if not _bm25_is_finite(bm25_k1_value) then
            _bm25_fail("k1 must be a finite number")
        end
        if bm25_k1_value < 0 then
            _bm25_fail("k1 must not be negative")
        end
        if bm25_k1_value > BM25_MAX_K1 then
            _bm25_fail("k1 must be at most " + to_text(BM25_MAX_K1))
        end
        give back bm25_k1_value
    end

    set _bm25_b to to(options)
        set bm25_b_value to _bm25_option(options, ["b", "b_param"], DEFAULT_B)
        if bm25_b_value is yes then
            _bm25_fail("b must be a number")
        end
        if bm25_b_value is no then
            _bm25_fail("b must be a number")
        end
        if not is_number(bm25_b_value) then
            _bm25_fail("b must be a number")
        end
        if not _bm25_is_finite(bm25_b_value) then
            _bm25_fail("b must be a finite number")
        end
        if bm25_b_value < 0 then
            _bm25_fail("b must be between 0 and 1")
        end
        if bm25_b_value > 1 then
            _bm25_fail("b must be between 0 and 1")
        end
        give back bm25_b_value
    end

    set _bm25_use_idf to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["use_idf", "idf"], yes), "use_idf")
    end

    set _bm25_limit to to(options)
        set bm25_l_names to ["limit", "top_k", "topk"]
        set bm25_l_found to no
        set bm25_l_value to nothing
        if is_record(options) then
            for each bm25_l_name in bm25_l_names
                if bm25_l_name is in keys(options) then
                    if bm25_l_found is no then
                        set bm25_l_candidate to collections.field(options, bm25_l_name)
                        if bm25_l_candidate is nothing then
                            _bm25_fail("limit must be a whole number")
                        end
                        set bm25_l_value to bm25_l_candidate
                        set bm25_l_found to yes
                    end
                end
            end
        end
        if bm25_l_found is no then
            give back nothing
        end
        set bm25_l_int to _bm25_count(bm25_l_value, "limit")
        give back bm25_l_int
    end

    set _bm25_tf_component to to(term_frequency, k1, base)
        if term_frequency <= 0 then
            give back 0
        end
        if k1 is 0 then
            give back 1
        end
        set bm25_tc_denominator to term_frequency / (k1 + 1) + (k1 / (k1 + 1)) * base
        if bm25_tc_denominator <= 0 then
            give back 0
        end
        give back term_frequency / bm25_tc_denominator
    end

    set _bm25_copy_document to to(value)
        if is_list(value) then
            set bm25_cd_out to []
            for each bm25_cd_item in value
                append("bm25_cd_out", bm25_cd_item)
            end
            give back bm25_cd_out
        end
        give back value
    end

    set _bm25_term_frequency to to(terms, target)
        set bm25_tfq_count to 0
        for each bm25_tfq_term in terms
            if bm25_tfq_term is target then
                set bm25_tfq_count to bm25_tfq_count + 1
            end
        end
        give back bm25_tfq_count
    end

    set _bm25_score_terms to to(unique_terms, weights, document_terms, average_length, k1, b)
        set bm25_st_length to length(document_terms)
        set bm25_st_norm to 0
        if average_length > 0 then
            set bm25_st_norm to bm25_st_length / average_length
        end
        set bm25_st_base to 1 - b + b * bm25_st_norm
        set bm25_st_score to 0
        set bm25_st_index to 0
        while bm25_st_index < length(unique_terms)
            set bm25_st_tf_value to _bm25_term_frequency(document_terms, unique_terms[bm25_st_index])
            if bm25_st_tf_value > 0 then
                set bm25_st_component to _bm25_tf_component(bm25_st_tf_value, k1, bm25_st_base)
                set bm25_st_score to bm25_st_score + weights[bm25_st_index] * bm25_st_component
            end
            set bm25_st_index to bm25_st_index + 1
        end
        if not _bm25_is_finite(bm25_st_score) then
            _bm25_fail("score must be finite")
        end
        give back bm25_st_score
    end

    to tokenize(value, options)
        give back _bm25_terms(value, options)
    end

    to term_freq(value, options)
        set bm25_tf_terms to _bm25_terms(value, options)
        set bm25_tf_entries to _bm25_tf_entries(bm25_tf_terms)
        set bm25_tf_names to []
        set bm25_tf_values to []
        for each bm25_tf_entry in bm25_tf_entries
            append("bm25_tf_names", bm25_tf_entry.term)
            append("bm25_tf_values", bm25_tf_entry.count)
        end
        give back collections.namedtuple(bm25_tf_names, bm25_tf_values)
    end

    to idf_from_counts(document_frequency, document_count)
        set bm25_ifc_df to _bm25_count(document_frequency, "document_frequency")
        set bm25_ifc_n to _bm25_count(document_count, "document_count")
        if bm25_ifc_df > bm25_ifc_n then
            _bm25_fail("document_frequency must not exceed document_count")
        end
        give back _bm25_idf_value(bm25_ifc_df, bm25_ifc_n)
    end

    to idf(term, documents, options)
        set bm25_i_opts to _bm25_options(options)
        set bm25_i_prepared to _bm25_prepare(bm25_i_opts)
        if is_number(term) and is_number(documents) then
            give back idf_from_counts(term, documents)
        end
        set bm25_i_terms to _bm25_terms_prepared(term, bm25_i_prepared)
        if length(bm25_i_terms) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("idf term must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        if not is_list(documents) then
            _bm25_fail("documents must be a list of documents")
        end
        if length(bm25_i_terms) is not 0 then
            if length(bm25_i_terms) is not 1 then
                _bm25_fail("idf term must contain exactly one token")
            end
        end
        set bm25_i_docs to _bm25_documents(documents, bm25_i_prepared)
        if length(bm25_i_terms) is 0 then
            give back 0
        end
        set bm25_i_count to length(bm25_i_docs)
        if bm25_i_count is 0 then
            give back 0
        end
        set bm25_i_df_value to _bm25_term_document_frequency(bm25_i_terms[0], bm25_i_docs)
        give back _bm25_idf_value(bm25_i_df_value, bm25_i_count)
    end

    to score_doc(query, document, corpus, options)
        set bm25_s_opts to _bm25_options(options)
        set bm25_s_k1 to _bm25_k1(bm25_s_opts)
        set bm25_s_b to _bm25_b(bm25_s_opts)
        set bm25_s_use_idf to _bm25_use_idf(bm25_s_opts)
        set bm25_s_prepared to _bm25_prepare(bm25_s_opts)
        set bm25_s_query to _bm25_query_unique(query, bm25_s_prepared)
        set bm25_s_document to _bm25_terms_prepared(document, bm25_s_prepared)
        set bm25_s_docs to _bm25_documents(corpus, bm25_s_prepared)
        set bm25_s_count to length(bm25_s_docs)
        if bm25_s_count is 0 then
            give back 0
        end
        _bm25_guard_work(bm25_s_query, bm25_s_docs, bm25_s_document)
        set bm25_s_weights to _bm25_query_weights(bm25_s_query, bm25_s_docs, bm25_s_count, bm25_s_use_idf)
        set bm25_s_average to _bm25_average_length(bm25_s_docs)
        give back _bm25_score_terms(bm25_s_query, bm25_s_weights, bm25_s_document, bm25_s_average, bm25_s_k1, bm25_s_b)
    end

    to rank_corpus(query, corpus, options)
        set bm25_r_opts to _bm25_options(options)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        set bm25_r_k1 to _bm25_k1(bm25_r_opts)
        set bm25_r_b to _bm25_b(bm25_r_opts)
        set bm25_r_use_idf to _bm25_use_idf(bm25_r_opts)
        set bm25_r_limit to _bm25_limit(bm25_r_opts)
        set bm25_r_prepared to _bm25_prepare(bm25_r_opts)
        set bm25_r_query to _bm25_query_unique(query, bm25_r_prepared)
        set bm25_r_docs to _bm25_documents(corpus, bm25_r_prepared)
        set bm25_r_count to length(bm25_r_docs)
        if bm25_r_count is 0 then
            give back []
        end
        _bm25_guard_work(bm25_r_query, bm25_r_docs, nothing)
        set bm25_r_weights to _bm25_query_weights(bm25_r_query, bm25_r_docs, bm25_r_count, bm25_r_use_idf)
        set bm25_r_average to _bm25_average_length(bm25_r_docs)
        set bm25_r_candidates to []
        set bm25_r_index to 0
        while bm25_r_index < bm25_r_count
            set bm25_r_score to _bm25_score_terms(bm25_r_query, bm25_r_weights, bm25_r_docs[bm25_r_index], bm25_r_average, bm25_r_k1, bm25_r_b)
            if not _bm25_is_finite(bm25_r_score) then
                _bm25_fail("score must be finite")
            end
            set bm25_r_candidate to {index: bm25_r_index, score: bm25_r_score, neg: 0 - bm25_r_score, document: _bm25_copy_document(corpus[bm25_r_index])}
            append("bm25_r_candidates", bm25_r_candidate)
            set bm25_r_index to bm25_r_index + 1
        end
        set bm25_r_ranked to []
        set bm25_r_sorted_all to sort(bm25_r_candidates, "neg")
        if length(bm25_r_sorted_all) is not bm25_r_count then
            _bm25_fail("ranking invariant violated")
        end
        set bm25_r_pos to 0
        while bm25_r_pos < length(bm25_r_sorted_all)
            set bm25_r_group_start to bm25_r_pos
            set bm25_r_group_key to bm25_r_sorted_all[bm25_r_pos].neg
            set bm25_r_group to []
            while bm25_r_pos < length(bm25_r_sorted_all)
                if bm25_r_sorted_all[bm25_r_pos].neg is not bm25_r_group_key then
                    break
                end
                append("bm25_r_group", bm25_r_sorted_all[bm25_r_pos])
                set bm25_r_pos to bm25_r_pos + 1
            end
            if bm25_r_pos is bm25_r_group_start then
                _bm25_fail("ranking invariant violated")
            end
            for each bm25_r_tied in sort(bm25_r_group, "index")
                set bm25_r_item to {index: bm25_r_tied.index, score: bm25_r_tied.score, document: _bm25_copy_document(bm25_r_tied.document)}
                append("bm25_r_ranked", bm25_r_item)
            end
        end
        if bm25_r_limit is nothing then
            give back bm25_r_ranked
        end
        if bm25_r_limit >= length(bm25_r_ranked) then
            give back bm25_r_ranked
        end
        set bm25_r_out to []
        set bm25_r_position to 0
        while bm25_r_position < bm25_r_limit
            append("bm25_r_out", bm25_r_ranked[bm25_r_position])
            set bm25_r_position to bm25_r_position + 1
        end
        give back bm25_r_out
    end

    to tokenise(value, options)
        give back tokenize(value, options)
    end

    to term_frequencies(value, options)
        give back term_freq(value, options)
    end

    to inverse_document_frequency(term, documents, options)
        give back idf(term, documents, options)
    end

    to score_document(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to bm25_score(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to rank_documents(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    to rank(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    export tokenize, term_freq, idf_from_counts, idf, score_doc, rank_corpus
    export tokenise, term_frequencies, inverse_document_frequency, score_document, bm25_score, rank_documents, rank
end
