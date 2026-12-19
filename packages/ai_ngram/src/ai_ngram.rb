module ai_ngram
    to _ang_fail(reason)
        set ang_fail_ignored to to_number("ai_ngram: " + reason)
        give back ang_fail_ignored
    end

    to _ang_require_text(value, label)
        if not is_text(value) then
            _ang_fail(label + " must be text")
        end
        give back value
    end

    to _ang_size(value, label)
        if not is_number(value) then
            _ang_fail(label + " must be a whole number")
        end
        if value % 1 is not 0 then
            _ang_fail(label + " must be a whole number")
        end
        if value < 1 then
            _ang_fail(label + " must be at least 1")
        end
        give back value
    end

    to _ang_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to _ang_lower(options)
        if is_record(options) then
            if "lowercase" is in keys(options) then
                give back collections.field(options, "lowercase") is yes
            end
            if "lower" is in keys(options) then
                give back collections.field(options, "lower") is yes
            end
        end
        give back no
    end

    to _ang_separator(options)
        set ang_sep_value to _ang_option(options, "separator", _ang_option(options, "joiner", " "))
        if not is_text(ang_sep_value) then
            _ang_fail("separator must be text")
        end
        give back ang_sep_value
    end

    to _ang_mode(options)
        set ang_mode_value to "auto"
        if is_text(options) then
            set ang_mode_value to lowercase(options)
        else if is_record(options) then
            set ang_mode_value to lowercase(to_text(_ang_option(options, "mode", _ang_option(options, "by", "auto"))))
        end
        if ang_mode_value is "char" or ang_mode_value is "chars" or ang_mode_value is "character" or ang_mode_value is "characters" then
            give back "char"
        end
        if ang_mode_value is "word" or ang_mode_value is "words" or ang_mode_value is "token" or ang_mode_value is "tokens" then
            give back "word"
        end
        give back "auto"
    end

    to _ang_token_text(value)
        if is_text(value) then
            give back value
        end
        give back to_text(value)
    end

    to _ang_token_list(value, label)
        if is_text(value) then
            give back to_list(value)
        end
        if not is_list(value) then
            _ang_fail(label + " must be text or a list of tokens")
        end
        set ang_tl_out to []
        for each ang_tl_item in value
            set ang_tl_out to push(ang_tl_out, _ang_token_text(ang_tl_item))
        end
        give back ang_tl_out
    end

    to _ang_lower_tokens(tokens)
        set ang_lt_out to []
        for each ang_lt_item in tokens
            set ang_lt_out to push(ang_lt_out, lowercase(ang_lt_item))
        end
        give back ang_lt_out
    end

    to _ang_token_ngrams(tokens, size, joiner)
        set ang_tn_out to []
        set ang_tn_total to length(tokens)
        if size > ang_tn_total then
            give back ang_tn_out
        end
        set ang_tn_index to 0
        while ang_tn_index + size <= ang_tn_total
            set ang_tn_parts to []
            set ang_tn_offset to 0
            while ang_tn_offset < size
                set ang_tn_parts to push(ang_tn_parts, tokens[ang_tn_index + ang_tn_offset])
                set ang_tn_offset to ang_tn_offset + 1
            end
            set ang_tn_out to push(ang_tn_out, join(ang_tn_parts, joiner))
            set ang_tn_index to ang_tn_index + 1
        end
        give back ang_tn_out
    end

    to char_ngrams(value, n, options)
        set ang_cn_text to _ang_require_text(value, "char_ngrams text")
        set ang_cn_n to n
        if ang_cn_n is nothing then
            set ang_cn_n to 2
        end
        set ang_cn_size to _ang_size(ang_cn_n, "char_ngrams n")
        if _ang_lower(options) then
            set ang_cn_text to lowercase(ang_cn_text)
        end
        set ang_cn_out to []
        set ang_cn_total to length(ang_cn_text)
        if ang_cn_size > ang_cn_total then
            give back ang_cn_out
        end
        set ang_cn_index to 0
        while ang_cn_index + ang_cn_size <= ang_cn_total
            set ang_cn_out to push(ang_cn_out, text.slice(ang_cn_text, ang_cn_index, ang_cn_size))
            set ang_cn_index to ang_cn_index + 1
        end
        give back ang_cn_out
    end

    to word_ngrams(value, n, options)
        set ang_wn_n to n
        if ang_wn_n is nothing then
            set ang_wn_n to 2
        end
        set ang_wn_size to _ang_size(ang_wn_n, "word_ngrams n")
        set ang_wn_tokens to _ang_token_list(value, "word_ngrams value")
        if _ang_lower(options) then
            set ang_wn_tokens to _ang_lower_tokens(ang_wn_tokens)
        end
        give back _ang_token_ngrams(ang_wn_tokens, ang_wn_size, _ang_separator(options))
    end

    to _ang_grams(value, n, options)
        set ang_g_mode to _ang_mode(options)
        if is_text(value) then
            if ang_g_mode is "char" then
                give back char_ngrams(value, n, options)
            end
            give back word_ngrams(value, n, options)
        end
        if not is_list(value) then
            _ang_fail("ngram_frequencies value must be text or a list")
        end
        if n is nothing or n is 1 then
            set ang_g_out to []
            for each ang_g_item in value
                set ang_g_out to push(ang_g_out, _ang_token_text(ang_g_item))
            end
            give back ang_g_out
        end
        set ang_g_size to _ang_size(n, "ngram_frequencies n")
        set ang_g_tokens to _ang_token_list(value, "ngram_frequencies value")
        if _ang_lower(options) then
            set ang_g_tokens to _ang_lower_tokens(ang_g_tokens)
        end
        give back _ang_token_ngrams(ang_g_tokens, ang_g_size, _ang_separator(options))
    end

    to ngram_frequencies(value, n, options)
        set ang_nf_grams to _ang_grams(value, n, options)
        set ang_nf_counter to collections.defaultdict(0)
        for each ang_nf_gram in ang_nf_grams
            set ang_nf_key to _ang_token_text(ang_nf_gram)
            set ang_nf_found to collections.get(ang_nf_counter, ang_nf_key)
            set ang_nf_counter to collections.put(ang_nf_counter, ang_nf_key, ang_nf_found.value + 1)
        end
        set ang_nf_names to []
        set ang_nf_counts to []
        for each ang_nf_entry in ang_nf_counter.entries
            set ang_nf_names to push(ang_nf_names, ang_nf_entry[0])
            set ang_nf_counts to push(ang_nf_counts, ang_nf_entry[1])
        end
        give back collections.namedtuple(ang_nf_names, ang_nf_counts)
    end

    export all
end
