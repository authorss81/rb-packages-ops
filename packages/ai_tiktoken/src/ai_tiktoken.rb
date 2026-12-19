module ai_tiktoken
    constant DEFAULT_PATTERN to "'s|'t|'re|'ve|'m|'ll|'d| ?\\pL+| ?\\pN+| ?[^\\s\\pL\\pN]+|\\s+(?!\\S)|\\s+"
    constant BASE_PATTERN to "'s|'t|'re|'ve|'m|'ll|'d| ?\\pL+| ?\\pN+| ?[^\\s\\pL\\pN]+|\\s+"
    constant MAX_INPUT_LENGTH to 1000000
    constant MAX_INPUT_BYTES to 4000000
    constant MAX_DECODE_BYTES to 4000000
    constant MAX_PIECE_SYMBOLS to 4000000
    constant MAX_TOKENS to 250000
    constant MAX_PATTERN_LENGTH to 1024
    constant MAX_QUANTIFIER to 10000
    constant MAX_ZERO_WIDTH_SKIPS to 1024
    constant MAX_SAFE_ID to 9007199254740991
    constant BYTE_UNICODE to "\u0100\u0101\u0102\u0103\u0104\u0105\u0106\u0107\u0108\u0109\u010a\u010b\u010c\u010d\u010e\u010f\u0110\u0111\u0112\u0113\u0114\u0115\u0116\u0117\u0118\u0119\u011a\u011b\u011c\u011d\u011e\u011f\u0120!\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\u0121\u0122\u0123\u0124\u0125\u0126\u0127\u0128\u0129\u012a\u012b\u012c\u012d\u012e\u012f\u0130\u0131\u0132\u0133\u0134\u0135\u0136\u0137\u0138\u0139\u013a\u013b\u013c\u013d\u013e\u013f\u0140\u0141\u0142\u00a1\u00a2\u00a3\u00a4\u00a5\u00a6\u00a7\u00a8\u00a9\u00aa\u00ab\u00ac\u0143\u00ae\u00af\u00b0\u00b1\u00b2\u00b3\u00b4\u00b5\u00b6\u00b7\u00b8\u00b9\u00ba\u00bb\u00bc\u00bd\u00be\u00bf\u00c0\u00c1\u00c2\u00c3\u00c4\u00c5\u00c6\u00c7\u00c8\u00c9\u00ca\u00cb\u00cc\u00cd\u00ce\u00cf\u00d0\u00d1\u00d2\u00d3\u00d4\u00d5\u00d6\u00d7\u00d8\u00d9\u00da\u00db\u00dc\u00dd\u00de\u00df\u00e0\u00e1\u00e2\u00e3\u00e4\u00e5\u00e6\u00e7\u00e8\u00e9\u00ea\u00eb\u00ec\u00ed\u00ee\u00ef\u00f0\u00f1\u00f2\u00f3\u00f4\u00f5\u00f6\u00f7\u00f8\u00f9\u00fa\u00fb\u00fc\u00fd\u00fe\u00ff"

    to _tk_map_entry(key, value)
        give back {key: key, value: value}
    end

    to _tk_namedtuple_map(entries)
        set tk_ntm_names to []
        set tk_ntm_values to []
        set tk_ntm_i to 0
        while tk_ntm_i < length(entries)
            append("tk_ntm_names", entries[tk_ntm_i].key)
            append("tk_ntm_values", entries[tk_ntm_i].value)
            set tk_ntm_i to tk_ntm_i + 1
        end
        give back collections.namedtuple(tk_ntm_names, tk_ntm_values)
    end

    to _tk_map_from_entries(entries)
        if length(entries) is 0 then
            give back {}
        end
        set tk_mfe_built to nothing
        set tk_mfe_ok to yes
        try
            set tk_mfe_built to _tk_namedtuple_map(entries)
        catch problem
            set tk_mfe_ok to no
        end
        if tk_mfe_ok is yes then
            give back tk_mfe_built
        end
        set tk_mfe_sorted to sort(entries, "key")
        set tk_mfe_names to []
        set tk_mfe_values to []
        set tk_mfe_i to 0
        while tk_mfe_i < length(tk_mfe_sorted)
            set tk_mfe_key to tk_mfe_sorted[tk_mfe_i].key
            set tk_mfe_value to tk_mfe_sorted[tk_mfe_i].value
            set tk_mfe_j to tk_mfe_i + 1
            while tk_mfe_j < length(tk_mfe_sorted)
                if tk_mfe_sorted[tk_mfe_j].key is not tk_mfe_key then
                    break
                end
                set tk_mfe_value to tk_mfe_sorted[tk_mfe_j].value
                set tk_mfe_j to tk_mfe_j + 1
            end
            append("tk_mfe_names", tk_mfe_key)
            append("tk_mfe_values", tk_mfe_value)
            set tk_mfe_i to tk_mfe_j
        end
        give back collections.namedtuple(tk_mfe_names, tk_mfe_values)
    end

    to _tk_fail(reason)
        assert(no, "ai_tiktoken: " + reason)
        // Defense in depth: still raise even if assertions are disabled.
        set tk_fail_dead to []
        give back tk_fail_dead[length(tk_fail_dead) + 1]
    end

    to _tk_text(value, label)
        if not is_text(value) then
            _tk_fail(label + " must be text")
        end
        give back value
    end

    to _tk_number(value, label)
        if is_text(value) then
            set tk_n to nothing
            try
                set tk_n to to_number(value)
            catch problem
                _tk_fail(label + " must be a number")
            end
        else if is_number(value) then
            set tk_n to value
        else
            _tk_fail(label + " must be a number")
        end
        if tk_n % 1 is not 0 then
            _tk_fail(label + " must be a whole number")
        end
        give back tk_n
    end

    to _tk_non_negative(value, label)
        set tk_nn to _tk_number(value, label)
        if tk_nn < 0 then
            _tk_fail(label + " must not be negative")
        end
        give back tk_nn
    end

    to _tk_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _tk_fail(label + " must be yes or no")
        give back no
    end

    to _tk_options_check(options, label, allow_text)
        if options is nothing then
            give back nothing
        end
        if is_text(options) then
            if allow_text then
                give back options
            end
            _tk_fail(label + " must be a record of options or nothing")
        end
        if not is_record(options) then
            _tk_fail(label + " must be a record of options or nothing")
        end
        set tk_oc_allowed to ["pattern", "split_pattern", "token_pattern", "mode", "by", "split", "pre_tokenize", "byte_level", "bytes"]
        for each tk_oc_key in keys(options)
            if not is_text(tk_oc_key) then
                _tk_fail(label + " keys must be text")
            end
            if not _tk_contains_value(tk_oc_allowed, tk_oc_key) then
                _tk_fail("unknown option: " + tk_oc_key)
            end
        end
        give back options
    end

    to _tk_id_value(value, label)
        if is_text(value) then
            if not _tk_is_numeric_text(value) then
                _tk_fail(label + " must be a whole number")
            end
        end
        set tk_iv to _tk_non_negative(value, label)
        if tk_iv > MAX_SAFE_ID then
            _tk_fail(label + " exceeds the safe integer range")
        end
        give back tk_iv
    end

    to _tk_check_input_size(value, label)
        if length(value) > MAX_INPUT_LENGTH then
            _tk_fail(label + " exceeds the maximum length of " + to_text(MAX_INPUT_LENGTH))
        end
        give back value
    end

    to _tk_lookup(map, key)
        set tk_l_value to nothing
        if not is_text(key) then
            give back nothing
        end
        try
            set tk_l_value to collections.field(map, key)
        catch problem
            set tk_l_value to nothing
        end
        give back tk_l_value
    end

    to _tk_default_forward()
        set tk_df_parts to []
        set tk_df_b to 0
        while tk_df_b < 256
            append("tk_df_parts", _tk_map_entry(text.slice(BYTE_UNICODE, tk_df_b, 1), tk_df_b))
            set tk_df_b to tk_df_b + 1
        end
        give back _tk_map_from_entries(tk_df_parts)
    end

    to _tk_default_reverse()
        set tk_dr_parts to []
        set tk_dr_b to 0
        while tk_dr_b < 256
            append("tk_dr_parts", _tk_map_entry(to_text(tk_dr_b), text.slice(BYTE_UNICODE, tk_dr_b, 1)))
            set tk_dr_b to tk_dr_b + 1
        end
        give back _tk_map_from_entries(tk_dr_parts)
    end

    to _tk_contains_value(items, value)
        for each tk_cv_item in items
            if tk_cv_item is value then
                give back yes
            end
        end
        give back no
    end

    to _tk_record_field_any(record, names, label)
        if is_record(record) then
            for each tk_rf_name in names
                if tk_rf_name is in keys(record) then
                    give back collections.field(record, tk_rf_name)
                end
            end
        end
        _tk_fail(label + " is missing")
        give back nothing
    end

    to _tk_vocab_item_token(item)
        if is_text(item) then
            give back item
        end
        if is_list(item) then
            if length(item) < 1 then
                _tk_fail("vocabulary entry pair must contain a token")
            end
            give back _tk_text(item[0], "vocabulary entry token")
        end
        if is_record(item) then
            set tk_vit_token to _tk_record_field_any(item, ["token", "text", "value", "piece"], "vocabulary entry token")
            give back _tk_text(tk_vit_token, "vocabulary entry token")
        end
        _tk_fail("vocabulary entry must be text, a pair, or a record")
        give back ""
    end

    to _tk_vocab_item_id(item, fallback)
        if is_list(item) then
            if length(item) >= 2 then
                give back _tk_id_value(item[1], "vocabulary entry id")
            end
        end
        if is_record(item) then
            if "id" is in keys(item) then
                give back _tk_id_value(collections.field(item, "id"), "vocabulary entry id")
            end
            if "index" is in keys(item) then
                give back _tk_id_value(collections.field(item, "index"), "vocabulary entry id")
            end
        end
        give back _tk_id_value(fallback, "vocabulary entry id")
    end

    to _tk_looks_byte_level(vocab)
        set tk_lb_sentinels to []
        set tk_lb_b to 0
        while tk_lb_b < 256
            append("tk_lb_sentinels", text.slice(BYTE_UNICODE, tk_lb_b, 1))
            set tk_lb_b to tk_lb_b + 1
        end
        if is_list(vocab) then
            if length(vocab) < 256 then
                give back no
            end
            set tk_lb_tokens to []
            for each tk_lb_item in vocab
                append("tk_lb_tokens", _tk_vocab_item_token(tk_lb_item))
            end
            for each tk_lb_sentinel in tk_lb_sentinels
                if not _tk_contains_value(tk_lb_tokens, tk_lb_sentinel) then
                    give back no
                end
            end
            give back yes
        end
        if is_record(vocab) then
            set tk_lb_keys to keys(vocab)
            set tk_lb_values to values(vocab)
            if length(tk_lb_keys) < 256 and length(tk_lb_values) < 256 then
                give back no
            end
            set tk_lb_keys_complete to yes
            set tk_lb_values_complete to yes
            for each tk_lb_sentinel in tk_lb_sentinels
                if not _tk_contains_value(tk_lb_keys, tk_lb_sentinel) then
                    set tk_lb_keys_complete to no
                end
                if not _tk_contains_value(tk_lb_values, tk_lb_sentinel) then
                    set tk_lb_values_complete to no
                end
            end
            if tk_lb_keys_complete is yes or tk_lb_values_complete is yes then
                give back yes
            end
            give back no
        end
        give back no
    end

    to _tk_all_numbers(items)
        for each tk_an_item in items
            if not is_number(tk_an_item) then
                give back no
            end
        end
        give back yes
    end

    to _tk_all_text(items)
        for each tk_at_item in items
            if not is_text(tk_at_item) then
                give back no
            end
        end
        give back yes
    end

    to _tk_is_numeric_text(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set tk_int_i to 0
        while tk_int_i < length(value)
            set tk_int_ch to text.slice(value, tk_int_i, 1)
            if text.index_of("0123456789", tk_int_ch) is nothing then
                give back no
            end
            set tk_int_i to tk_int_i + 1
        end
        try
            set tk_int_number to to_number(value)
            if tk_int_number % 1 is 0 and tk_int_number <= MAX_SAFE_ID then
                give back yes
            end
        catch problem
            give back no
        end
        give back no
    end

    to _tk_all_ids(items)
        for each tk_ai_item in items
            if is_number(tk_ai_item) then
                if tk_ai_item % 1 is not 0 then
                    give back no
                end
            else if is_text(tk_ai_item) then
                if not _tk_is_numeric_text(tk_ai_item) then
                    give back no
                end
            else
                give back no
            end
        end
        give back yes
    end

    to _tk_vocab_forward(vocab)
        if vocab is nothing then
            give back _tk_default_forward()
        end
        set tk_vf_parts to []
        if is_list(vocab) then
            set tk_vf_i to 0
            while tk_vf_i < length(vocab)
                set tk_vf_item to vocab[tk_vf_i]
                set tk_vf_token to _tk_vocab_item_token(tk_vf_item)
                set tk_vf_id to _tk_vocab_item_id(tk_vf_item, tk_vf_i)
                append("tk_vf_parts", _tk_map_entry(tk_vf_token, tk_vf_id))
                set tk_vf_i to tk_vf_i + 1
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        if not is_record(vocab) then
            _tk_fail("vocabulary must be a record, a list, or nothing")
        end
        set tk_vf_keys to keys(vocab)
        if length(tk_vf_keys) is 0 then
            give back _tk_map_from_entries(tk_vf_parts)
        end
        set tk_vf_values to values(vocab)
        if _tk_all_numbers(tk_vf_values) then
            for each tk_vf_key in tk_vf_keys
                set tk_vf_id to _tk_id_value(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        if _tk_all_text(tk_vf_values) then
            if _tk_all_ids(tk_vf_keys) then
                for each tk_vf_key in tk_vf_keys
                    set tk_vf_id to _tk_id_value(tk_vf_key, "vocabulary id")
                    set tk_vf_token to _tk_text(collections.field(vocab, tk_vf_key), "vocabulary token")
                    append("tk_vf_parts", _tk_map_entry(tk_vf_token, tk_vf_id))
                end
                give back _tk_map_from_entries(tk_vf_parts)
            end
            for each tk_vf_key in tk_vf_keys
                set tk_vf_id to _tk_id_value(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        if _tk_all_ids(tk_vf_values) then
            for each tk_vf_key in tk_vf_keys
                set tk_vf_id to _tk_id_value(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        _tk_fail("vocabulary values must be all ids or all tokens")
        give back _tk_map_from_entries(tk_vf_parts)
    end

    to _tk_vocab_reverse(vocab)
        if vocab is nothing then
            give back _tk_default_reverse()
        end
        set tk_vr_parts to []
        if is_list(vocab) then
            set tk_vr_i to 0
            while tk_vr_i < length(vocab)
                set tk_vr_item to vocab[tk_vr_i]
                set tk_vr_token to _tk_vocab_item_token(tk_vr_item)
                set tk_vr_id to _tk_vocab_item_id(tk_vr_item, tk_vr_i)
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_token))
                set tk_vr_i to tk_vr_i + 1
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        if not is_record(vocab) then
            _tk_fail("vocabulary must be a record, a list, or nothing")
        end
        set tk_vr_keys to keys(vocab)
        if length(tk_vr_keys) is 0 then
            give back _tk_map_from_entries(tk_vr_parts)
        end
        set tk_vr_values to values(vocab)
        if _tk_all_numbers(tk_vr_values) then
            for each tk_vr_key in tk_vr_keys
                set tk_vr_id to _tk_id_value(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        if _tk_all_text(tk_vr_values) then
            if _tk_all_ids(tk_vr_keys) then
                for each tk_vr_key in tk_vr_keys
                    set tk_vr_id to _tk_id_value(tk_vr_key, "vocabulary id")
                    set tk_vr_token to _tk_text(collections.field(vocab, tk_vr_key), "vocabulary token")
                    append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_token))
                end
                give back _tk_map_from_entries(tk_vr_parts)
            end
            for each tk_vr_key in tk_vr_keys
                set tk_vr_id to _tk_id_value(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        if _tk_all_ids(tk_vr_values) then
            for each tk_vr_key in tk_vr_keys
                set tk_vr_id to _tk_id_value(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        _tk_fail("vocabulary values must be all ids or all tokens")
        give back _tk_map_from_entries(tk_vr_parts)
    end

    to _tk_pair_key(first, second)
        give back to_text(length(first)) + "\u0000" + first + second
    end

    to _tk_split_merge_text(value)
        set tk_sm_nul to text.split(value, "\u0000")
        if length(tk_sm_nul) > 1 then
            if length(tk_sm_nul) is not 2 then
                _tk_fail("merge pair key must contain exactly two tokens")
            end
            give back tk_sm_nul
        end
        set tk_sm_tab to text.split(value, "\t")
        if length(tk_sm_tab) > 1 then
            if length(tk_sm_tab) is not 2 then
                _tk_fail("merge pair key must contain exactly two tokens")
            end
            give back tk_sm_tab
        end
        set tk_sm_space to text.split(value, " ")
        if length(tk_sm_space) > 1 then
            if length(tk_sm_space) is not 2 then
                _tk_fail("merge pair key must contain exactly two tokens")
            end
            give back tk_sm_space
        end
        give back [value]
    end

    to _tk_merge_ranks(merges)
        set tk_mr_parts to []
        if merges is nothing then
            give back _tk_map_from_entries(tk_mr_parts)
        end
        if is_record(merges) then
            for each tk_mr_key in keys(merges)
                set tk_mr_rank to _tk_id_value(collections.field(merges, tk_mr_key), "merge rank")
                set tk_mr_key_parts to _tk_split_merge_text(tk_mr_key)
                if length(tk_mr_key_parts) < 2 then
                    _tk_fail("merge pair key must contain two tokens")
                end
                append("tk_mr_parts", _tk_map_entry(_tk_pair_key(tk_mr_key_parts[0], tk_mr_key_parts[1]), tk_mr_rank))
            end
            give back _tk_map_from_entries(tk_mr_parts)
        end
        if not is_list(merges) then
            _tk_fail("merges must be a list, a record, or nothing")
        end
        set tk_mr_index to length(merges) - 1
        for each tk_mr_item in reverse(merges)
            set tk_mr_first to nothing
            set tk_mr_second to nothing
            if is_list(tk_mr_item) then
                if length(tk_mr_item) < 2 then
                    _tk_fail("merge pair must contain two tokens")
                end
                set tk_mr_first to _tk_text(tk_mr_item[0], "merge token")
                set tk_mr_second to _tk_text(tk_mr_item[1], "merge token")
            else if is_record(tk_mr_item) then
                set tk_mr_first to _tk_text(_tk_record_field_any(tk_mr_item, ["first", "left", "a", "prefix", "token"], "merge pair"), "merge token")
                set tk_mr_second to _tk_text(_tk_record_field_any(tk_mr_item, ["second", "right", "b", "suffix", "next"], "merge pair"), "merge token")
            else if is_text(tk_mr_item) then
                set tk_mr_text_parts to _tk_split_merge_text(tk_mr_item)
                if length(tk_mr_text_parts) < 2 then
                    _tk_fail("merge text must contain two tokens separated by a space or NUL")
                end
                set tk_mr_first to tk_mr_text_parts[0]
                set tk_mr_second to tk_mr_text_parts[1]
            else
                _tk_fail("merge entry must be a pair, record, or text")
            end
            append("tk_mr_parts", _tk_map_entry(_tk_pair_key(tk_mr_first, tk_mr_second), tk_mr_index))
            set tk_mr_index to tk_mr_index - 1
        end
        give back _tk_map_from_entries(tk_mr_parts)
    end

    to _tk_chars(value)
        set tk_ch_out to []
        set tk_ch_data to bytes.from_text(value)
        set tk_ch_is_ascii to yes
        for each tk_ch_byte in tk_ch_data
            if tk_ch_byte >= 128 then
                set tk_ch_is_ascii to no
                break
            end
        end
        if tk_ch_is_ascii then
            for each tk_ch_ascii in tk_ch_data
                append("tk_ch_out", bytes.text([tk_ch_ascii]))
            end
            give back tk_ch_out
        end
        set tk_ch_i to 0
        while tk_ch_i < length(value)
            append("tk_ch_out", text.slice(value, tk_ch_i, 1))
            set tk_ch_i to tk_ch_i + 1
        end
        give back tk_ch_out
    end

    to _tk_trim_edges(parts)
        set tk_te_start to 0
        set tk_te_stop to length(parts)
        while tk_te_start < tk_te_stop
            if parts[tk_te_start] is not "" then
                break
            end
            set tk_te_start to tk_te_start + 1
        end
        while tk_te_stop > tk_te_start
            if parts[tk_te_stop - 1] is not "" then
                break
            end
            set tk_te_stop to tk_te_stop - 1
        end
        set tk_te_out to []
        set tk_te_i to tk_te_start
        while tk_te_i < tk_te_stop
            append("tk_te_out", parts[tk_te_i])
            set tk_te_i to tk_te_i + 1
        end
        give back tk_te_out
    end

    to _tk_probe_run_length(pattern)
        set tk_pr_len to 128
        set tk_pr_i to 0
        set tk_pr_size to length(pattern)
        while tk_pr_i < tk_pr_size
            set tk_pr_ch to text.slice(pattern, tk_pr_i, 1)
            if tk_pr_ch is "{" then
                set tk_pr_j to tk_pr_i + 1
                set tk_pr_digits to ""
                while tk_pr_j < tk_pr_size
                    set tk_pr_digit to text.slice(pattern, tk_pr_j, 1)
                    if text.index_of("0123456789", tk_pr_digit) is nothing then
                        break
                    end
                    set tk_pr_digits to tk_pr_digits + tk_pr_digit
                    set tk_pr_j to tk_pr_j + 1
                end
                if length(tk_pr_digits) > 0 then
                    set tk_pr_num to to_number(tk_pr_digits)
                    if tk_pr_num > tk_pr_len then
                        set tk_pr_len to tk_pr_num
                    end
                end
                set tk_pr_i to tk_pr_j
            else
                set tk_pr_i to tk_pr_i + 1
            end
        end
        if tk_pr_len > 4096 then
            set tk_pr_len to 4096
        end
        give back tk_pr_len
    end

    to _tk_is_whitespace_pattern(pattern)
        set tk_wp_hit to no
        set tk_wp_samples to [" \t", "\t ", " \t ", "\r\n", "\r\n\r\n", "\r\n\t", "\t\r\n"]
        set tk_wp_units to [" ", "\t", "\n", "\r", "\u000b", "\u000c", "\u0085", "\u00a0", "\u1680", "\u2000", "\u2001", "\u2002", "\u2003", "\u2004", "\u2005", "\u2006", "\u2007", "\u2008", "\u2009", "\u200a", "\u2028", "\u2029", "\u202f", "\u205f", "\u3000"]
        set tk_wp_limit to _tk_probe_run_length(pattern)
        for each tk_wp_unit in tk_wp_units
            set tk_wp_run to ""
            set tk_wp_n to 0
            while tk_wp_n < tk_wp_limit and tk_wp_n < 128
                set tk_wp_run to tk_wp_run + tk_wp_unit
                append("tk_wp_samples", tk_wp_run)
                set tk_wp_n to tk_wp_n + 1
            end
            if tk_wp_limit > 128 then
                set tk_wp_run to ""
                set tk_wp_n to 0
                while tk_wp_n < tk_wp_limit
                    set tk_wp_run to tk_wp_run + tk_wp_unit
                    set tk_wp_n to tk_wp_n + 1
                end
                append("tk_wp_samples", tk_wp_run)
                append("tk_wp_samples", tk_wp_run + tk_wp_unit)
            end
        end
        for each tk_wp_sample in tk_wp_samples
            set tk_wp_match to regex.match(tk_wp_sample, pattern)
            if tk_wp_match is not nothing then
                if length(tk_wp_match.text) > 0 then
                    set tk_wp_hit to yes
                end
            end
        end
        if tk_wp_hit is no then
            give back no
        end
        set tk_wp_probes to ["a", "1", "_", "!", "中", "😀", "☃", "é", "ab", "a1", "abc123", "hello", "!?", "a_b", "x-y"]
        set tk_wp_code to 0
        while tk_wp_code <= 127
            if tk_wp_code is not 9 and tk_wp_code is not 10 and tk_wp_code is not 11 and tk_wp_code is not 12 and tk_wp_code is not 13 and tk_wp_code is not 32 then
                append("tk_wp_probes", bytes.text([tk_wp_code]))
            end
            set tk_wp_code to tk_wp_code + 1
        end
        for each tk_wp_probe in tk_wp_probes
            set tk_wp_match to regex.match(tk_wp_probe, pattern)
            if tk_wp_match is not nothing then
                if length(tk_wp_match.text) > 0 then
                    give back no
                end
            end
        end
        give back yes
    end

    to _tk_is_literal_pattern(pattern)
        if pattern is "" then
            give back no
        end
        set tk_lp_meta to "\\^$.*+?()[]{}|"
        set tk_lp_i to 0
        set tk_lp_len to length(pattern)
        while tk_lp_i < tk_lp_len
            set tk_lp_ch to text.slice(pattern, tk_lp_i, 1)
            if tk_lp_ch is "\\" then
                set tk_lp_i to tk_lp_i + 1
                if tk_lp_i >= tk_lp_len then
                    give back no
                end
                set tk_lp_esc to text.slice(pattern, tk_lp_i, 1)
                if regex.is_match(tk_lp_esc, "\\pL") or regex.is_match(tk_lp_esc, "\\pN") then
                    give back no
                end
            else
                if text.index_of(tk_lp_meta, tk_lp_ch) is not nothing then
                    give back no
                end
            end
            set tk_lp_i to tk_lp_i + 1
        end
        give back yes
    end

    to _tk_is_delimiter_pattern(pattern)
        if pattern is "" then
            give back yes
        end
        set tk_dp_ws to ["\\s", "\\s+", "\\s*", "\\s{1,}", "[\\s]+", "[ \\t]+", "[ \\t\\n\\r]+", "[[:space:]]+", "\\t", "\\t+", "\\n", "\\n+", "\\r", "\\r+"]
        if pattern is in tk_dp_ws then
            give back yes
        end
        if _tk_is_whitespace_pattern(pattern) then
            give back yes
        end
        if _tk_is_literal_pattern(pattern) then
            give back yes
        end
        give back no
    end

    to _tk_mode(options, pattern)
        set tk_md to "auto"
        if is_record(options) then
            if "mode" is in keys(options) then
                set tk_md to lowercase(_tk_text(collections.field(options, "mode"), "mode"))
            else if "by" is in keys(options) then
                set tk_md to lowercase(_tk_text(collections.field(options, "by"), "by"))
            end
        end
        if tk_md is "split" or tk_md is "delimiter" or tk_md is "separator" or tk_md is "delimit" then
            give back "split"
        end
        if tk_md is "match" or tk_md is "matches" or tk_md is "findall" or tk_md is "token" or tk_md is "tokens" then
            give back "match"
        end
        if tk_md is not "auto" and tk_md is not "default" and tk_md is not "automatic" then
            _tk_fail("unknown split mode: " + tk_md)
        end
        if pattern is DEFAULT_PATTERN or pattern is BASE_PATTERN then
            give back "match"
        end
        if _tk_is_delimiter_pattern(pattern) then
            give back "split"
        end
        give back "match"
    end

    to _tk_limit_tokens(items, label)
        if length(items) > MAX_TOKENS then
            _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
        end
        give back items
    end

    to _tk_find_matches(value, pattern)
        if length(value) is 0 then
            give back []
        end
        set tk_fm_out to []
        set tk_fm_pos to 0
        set tk_fm_total to length(value)
        set tk_fm_steps to 0
        set tk_fm_zero_steps to 0
        while tk_fm_pos < tk_fm_total
            set tk_fm_steps to tk_fm_steps + 1
            if tk_fm_steps > MAX_TOKENS then
                _tk_fail("pattern exceeded the maximum match scan budget")
            end
            set tk_fm_rest to text.slice(value, tk_fm_pos, tk_fm_total - tk_fm_pos)
            set tk_fm_match to regex.match(tk_fm_rest, pattern)
            if tk_fm_match is nothing then
                break
            end
            set tk_fm_start to tk_fm_match.start
            set tk_fm_len to length(tk_fm_match.text)
            if tk_fm_len > 0 then
                append("tk_fm_out", tk_fm_match.text)
                if length(tk_fm_out) > MAX_TOKENS then
                    _tk_fail("pattern exceeded the maximum token budget of " + to_text(MAX_TOKENS))
                end
                set tk_fm_pos to tk_fm_pos + tk_fm_start + tk_fm_len
            else
                // Skip zero-width matches deterministically without looping forever.
                set tk_fm_zero_steps to tk_fm_zero_steps + 1
                if tk_fm_zero_steps > MAX_ZERO_WIDTH_SKIPS then
                    _tk_fail("pattern exceeded the maximum zero-width match budget")
                end
                set tk_fm_pos to tk_fm_pos + tk_fm_start + 1
            end
        end
        give back tk_fm_out
    end

    to _tk_char_kind(character, cache)
        set tk_ck_entry to collections.get(cache, character)
        set tk_ck_cached to tk_ck_entry.value
        set tk_ck_cache to tk_ck_entry.dict
        if tk_ck_cached is not nothing then
            give back {kind: tk_ck_cached, cache: tk_ck_cache}
        end
        set tk_ck_kind to "other"
        if regex.is_match(character, "\\s") then
            set tk_ck_kind to "space"
        else if regex.is_match(character, "\\pL") then
            set tk_ck_kind to "letter"
        else if regex.is_match(character, "\\pN") then
            set tk_ck_kind to "number"
        end
        set tk_ck_cache to collections.put(tk_ck_cache, character, tk_ck_kind)
        give back {kind: tk_ck_kind, cache: tk_ck_cache}
    end

    to _tk_ascii_kind(code)
        if code is 9 or code is 10 or code is 11 or code is 12 or code is 13 or code is 32 then
            give back "space"
        end
        if code >= 65 and code <= 90 then
            give back "letter"
        end
        if code >= 97 and code <= 122 then
            give back "letter"
        end
        if code >= 48 and code <= 57 then
            give back "number"
        end
        give back "other"
    end

    to _tk_byte_chunk(data, start, count)
        set tk_bc_out to []
        set tk_bc_i to start
        while tk_bc_i < start + count
            append("tk_bc_out", data[tk_bc_i])
            set tk_bc_i to tk_bc_i + 1
        end
        give back bytes.text(tk_bc_out)
    end

    to _tk_ascii_base_matches(data)
        set tk_ab_out to []
        set tk_ab_len to length(data)
        set tk_ab_i to 0
        while tk_ab_i < tk_ab_len
            set tk_ab_ch to data[tk_ab_i]
            set tk_ab_advance to 0
            if tk_ab_ch is 39 then
                set tk_ab_second to -1
                if tk_ab_i + 1 < tk_ab_len then
                    set tk_ab_second to data[tk_ab_i + 1]
                end
                if tk_ab_second is 115 or tk_ab_second is 116 or tk_ab_second is 109 or tk_ab_second is 100 then
                    set tk_ab_advance to 2
                else if tk_ab_second is 114 or tk_ab_second is 118 or tk_ab_second is 108 then
                    if tk_ab_i + 2 < tk_ab_len then
                        set tk_ab_third to data[tk_ab_i + 2]
                        if tk_ab_second is 108 then
                            if tk_ab_third is 108 then
                                set tk_ab_advance to 3
                            end
                        else
                            if tk_ab_third is 101 then
                                set tk_ab_advance to 3
                            end
                        end
                    end
                end
            end
            if tk_ab_advance is 0 then
                set tk_ab_j to tk_ab_i
                if tk_ab_ch is 32 then
                    set tk_ab_j to tk_ab_i + 1
                end
                set tk_ab_kind to ""
                if tk_ab_j < tk_ab_len then
                    set tk_ab_kind to _tk_ascii_kind(data[tk_ab_j])
                end
                if tk_ab_kind is "letter" then
                    set tk_ab_end to tk_ab_j
                    while tk_ab_end < tk_ab_len
                        if _tk_ascii_kind(data[tk_ab_end]) is not "letter" then
                            break
                        end
                        set tk_ab_end to tk_ab_end + 1
                    end
                    set tk_ab_advance to tk_ab_end - tk_ab_i
                else if tk_ab_kind is "number" then
                    set tk_ab_end to tk_ab_j
                    while tk_ab_end < tk_ab_len
                        if _tk_ascii_kind(data[tk_ab_end]) is not "number" then
                            break
                        end
                        set tk_ab_end to tk_ab_end + 1
                    end
                    set tk_ab_advance to tk_ab_end - tk_ab_i
                else if tk_ab_kind is "other" then
                    set tk_ab_end to tk_ab_j
                    while tk_ab_end < tk_ab_len
                        if _tk_ascii_kind(data[tk_ab_end]) is not "other" then
                            break
                        end
                        set tk_ab_end to tk_ab_end + 1
                    end
                    set tk_ab_advance to tk_ab_end - tk_ab_i
                else
                    set tk_ab_end to tk_ab_i
                    while tk_ab_end < tk_ab_len
                        if _tk_ascii_kind(data[tk_ab_end]) is not "space" then
                            break
                        end
                        set tk_ab_end to tk_ab_end + 1
                    end
                    set tk_ab_advance to tk_ab_end - tk_ab_i
                end
            end
            if tk_ab_advance is 0 then
                set tk_ab_advance to 1
            end
            append("tk_ab_out", _tk_byte_chunk(data, tk_ab_i, tk_ab_advance))
            set tk_ab_i to tk_ab_i + tk_ab_advance
        end
        give back tk_ab_out
    end

    to _tk_base_matches(value)
        set tk_bm_data to bytes.from_text(value)
        set tk_bm_is_ascii to yes
        for each tk_bm_byte in tk_bm_data
            if tk_bm_byte >= 128 then
                set tk_bm_is_ascii to no
                break
            end
        end
        if tk_bm_is_ascii then
            give back _tk_ascii_base_matches(tk_bm_data)
        end
        set tk_bm_out to []
        set tk_bm_len to length(value)
        set tk_bm_i to 0
        set tk_bm_cache to collections.defaultdict(nothing)
        while tk_bm_i < tk_bm_len
            set tk_bm_ch to text.slice(value, tk_bm_i, 1)
            set tk_bm_advance to 0
            if tk_bm_ch is "'" then
                set tk_bm_second to ""
                if tk_bm_i + 1 < tk_bm_len then
                    set tk_bm_second to text.slice(value, tk_bm_i + 1, 1)
                end
                if tk_bm_second is "s" or tk_bm_second is "t" or tk_bm_second is "m" or tk_bm_second is "d" then
                    set tk_bm_advance to 2
                else if tk_bm_second is "r" or tk_bm_second is "v" or tk_bm_second is "l" then
                    if tk_bm_i + 2 < tk_bm_len then
                        set tk_bm_third to text.slice(value, tk_bm_i + 2, 1)
                        if tk_bm_second is "l" then
                            if tk_bm_third is "l" then
                                set tk_bm_advance to 3
                            end
                        else
                            if tk_bm_third is "e" then
                                set tk_bm_advance to 3
                            end
                        end
                    end
                end
            end
            if tk_bm_advance is 0 then
                set tk_bm_j to tk_bm_i
                if tk_bm_ch is " " then
                    set tk_bm_j to tk_bm_i + 1
                end
                set tk_bm_kind to ""
                if tk_bm_j < tk_bm_len then
                    set tk_bm_ck to _tk_char_kind(text.slice(value, tk_bm_j, 1), tk_bm_cache)
                    set tk_bm_kind to tk_bm_ck.kind
                    set tk_bm_cache to tk_bm_ck.cache
                end
                if tk_bm_kind is "letter" then
                    set tk_bm_end to tk_bm_j
                    while tk_bm_end < tk_bm_len
                        set tk_bm_ck to _tk_char_kind(text.slice(value, tk_bm_end, 1), tk_bm_cache)
                        set tk_bm_cache to tk_bm_ck.cache
                        if tk_bm_ck.kind is not "letter" then
                            break
                        end
                        set tk_bm_end to tk_bm_end + 1
                    end
                    set tk_bm_advance to tk_bm_end - tk_bm_i
                else if tk_bm_kind is "number" then
                    set tk_bm_end to tk_bm_j
                    while tk_bm_end < tk_bm_len
                        set tk_bm_ck to _tk_char_kind(text.slice(value, tk_bm_end, 1), tk_bm_cache)
                        set tk_bm_cache to tk_bm_ck.cache
                        if tk_bm_ck.kind is not "number" then
                            break
                        end
                        set tk_bm_end to tk_bm_end + 1
                    end
                    set tk_bm_advance to tk_bm_end - tk_bm_i
                else if tk_bm_kind is "other" then
                    set tk_bm_end to tk_bm_j
                    while tk_bm_end < tk_bm_len
                        set tk_bm_ck to _tk_char_kind(text.slice(value, tk_bm_end, 1), tk_bm_cache)
                        set tk_bm_cache to tk_bm_ck.cache
                        if tk_bm_ck.kind is not "other" then
                            break
                        end
                        set tk_bm_end to tk_bm_end + 1
                    end
                    set tk_bm_advance to tk_bm_end - tk_bm_i
                else
                    set tk_bm_end to tk_bm_i
                    while tk_bm_end < tk_bm_len
                        set tk_bm_ck to _tk_char_kind(text.slice(value, tk_bm_end, 1), tk_bm_cache)
                        set tk_bm_cache to tk_bm_ck.cache
                        if tk_bm_ck.kind is not "space" then
                            break
                        end
                        set tk_bm_end to tk_bm_end + 1
                    end
                    set tk_bm_advance to tk_bm_end - tk_bm_i
                end
            end
            if tk_bm_advance is 0 then
                set tk_bm_advance to 1
            end
            append("tk_bm_out", text.slice(value, tk_bm_i, tk_bm_advance))
            set tk_bm_i to tk_bm_i + tk_bm_advance
        end
        give back tk_bm_out
    end

    to _tk_is_all_whitespace(value)
        if value is "" then
            give back no
        end
        if regex.match(value, "\\A\\s+\\z") is nothing then
            give back no
        end
        give back yes
    end

    to _tk_gpt2_matches(value)
        set tk_gm_raw to _tk_base_matches(value)
        set tk_gm_out to []
        set tk_gm_carry to ""
        set tk_gm_i to 0
        while tk_gm_i < length(tk_gm_raw)
            set tk_gm_had_carry to length(tk_gm_carry) > 0
            set tk_gm_chunk to tk_gm_carry + tk_gm_raw[tk_gm_i]
            set tk_gm_carry to ""
            if tk_gm_had_carry then
                for each tk_gm_part in _tk_base_matches(tk_gm_chunk)
                    append("tk_gm_out", tk_gm_part)
                end
            else if _tk_is_all_whitespace(tk_gm_chunk) and tk_gm_i + 1 < length(tk_gm_raw) then
                set tk_gm_last to text.slice(tk_gm_chunk, length(tk_gm_chunk) - 1, 1)
                set tk_gm_prefix to text.slice(tk_gm_chunk, 0, length(tk_gm_chunk) - 1)
                if length(tk_gm_prefix) > 0 then
                    append("tk_gm_out", tk_gm_prefix)
                end
                if tk_gm_last is " " then
                    set tk_gm_carry to " "
                else
                    append("tk_gm_out", tk_gm_last)
                end
            else
                append("tk_gm_out", tk_gm_chunk)
            end
            set tk_gm_i to tk_gm_i + 1
        end
        if length(tk_gm_carry) > 0 then
            append("tk_gm_out", tk_gm_carry)
        end
        give back tk_gm_out
    end

    to _tk_pattern_is_nested(pattern)
        set tk_pn_stack to nothing
        set tk_pn_in_class to no
        set tk_pn_escaped to no
        set tk_pn_last_quant to no
        set tk_pn_i to 0
        set tk_pn_len to length(pattern)
        while tk_pn_i < tk_pn_len
            set tk_pn_ch to text.slice(pattern, tk_pn_i, 1)
            set tk_pn_next_quant to no
            if tk_pn_i + 1 < tk_pn_len then
                set tk_pn_nxt to text.slice(pattern, tk_pn_i + 1, 1)
                if tk_pn_nxt is "+" or tk_pn_nxt is "*" or tk_pn_nxt is "{" or tk_pn_nxt is "?" then
                    set tk_pn_next_quant to yes
                end
            end
            if tk_pn_escaped is yes then
                set tk_pn_escaped to no
                set tk_pn_last_quant to no
            else if tk_pn_in_class is yes then
                if tk_pn_ch is "]" then
                    set tk_pn_in_class to no
                end
                set tk_pn_last_quant to no
            else if tk_pn_ch is "\\" then
                set tk_pn_escaped to yes
                set tk_pn_last_quant to no
            else if tk_pn_ch is "[" then
                set tk_pn_in_class to yes
                set tk_pn_last_quant to no
            else if tk_pn_ch is "(" then
                set tk_pn_stack to {value: no, next: tk_pn_stack}
                set tk_pn_last_quant to no
            else if tk_pn_ch is ")" then
                set tk_pn_inner to no
                if tk_pn_stack is not nothing then
                    set tk_pn_inner to tk_pn_stack.value
                    set tk_pn_stack to tk_pn_stack.next
                end
                if tk_pn_inner is yes and tk_pn_next_quant is yes then
                    give back yes
                end
                if tk_pn_inner is yes and tk_pn_stack is not nothing then
                    set tk_pn_stack to {value: yes, next: tk_pn_stack.next}
                end
                set tk_pn_last_quant to no
            else if tk_pn_ch is "+" or tk_pn_ch is "*" then
                if tk_pn_last_quant is yes then
                    give back yes
                end
                if tk_pn_stack is not nothing then
                    set tk_pn_stack to {value: yes, next: tk_pn_stack.next}
                end
                set tk_pn_last_quant to yes
            else if tk_pn_ch is "{" then
                set tk_pn_j to tk_pn_i + 1
                set tk_pn_valid to no
                set tk_pn_qdigits to ""
                while tk_pn_j < tk_pn_len
                    set tk_pn_cj to text.slice(pattern, tk_pn_j, 1)
                    if tk_pn_cj is "}" then
                        set tk_pn_valid to yes
                        break
                    end
                    if text.index_of("0123456789", tk_pn_cj) is not nothing then
                        set tk_pn_qdigits to tk_pn_qdigits + tk_pn_cj
                    else if tk_pn_cj is not "," then
                        break
                    end
                    set tk_pn_j to tk_pn_j + 1
                end
                if tk_pn_valid is yes then
                    if length(tk_pn_qdigits) > 0 then
                        if to_number(tk_pn_qdigits) > MAX_QUANTIFIER then
                            give back yes
                        end
                    end
                    if tk_pn_last_quant is yes then
                        give back yes
                    end
                    if tk_pn_j + 1 < tk_pn_len then
                        set tk_pn_after to text.slice(pattern, tk_pn_j + 1, 1)
                        if tk_pn_after is "+" or tk_pn_after is "*" or tk_pn_after is "?" then
                            give back yes
                        end
                    end
                    if tk_pn_stack is not nothing then
                        set tk_pn_stack to {value: yes, next: tk_pn_stack.next}
                    end
                    set tk_pn_last_quant to yes
                    set tk_pn_i to tk_pn_j
                else
                    set tk_pn_last_quant to no
                end
            else if tk_pn_ch is "?" then
                set tk_pn_prev to ""
                if tk_pn_i > 0 then
                    set tk_pn_prev to text.slice(pattern, tk_pn_i - 1, 1)
                end
                if tk_pn_prev is "(" then
                    set tk_pn_last_quant to no
                else if tk_pn_last_quant is yes then
                    set tk_pn_last_quant to no
                else
                    if tk_pn_stack is not nothing then
                        set tk_pn_stack to {value: yes, next: tk_pn_stack.next}
                    end
                    set tk_pn_last_quant to yes
                end
            else
                set tk_pn_last_quant to no
            end
            set tk_pn_i to tk_pn_i + 1
        end
        give back no
    end

    to _tk_validate_pattern(pattern)
        if pattern is "" then
            give back nothing
        end
        if length(pattern) > MAX_PATTERN_LENGTH then
            _tk_fail("split pattern exceeds the maximum length of " + to_text(MAX_PATTERN_LENGTH))
        end
        if pattern is DEFAULT_PATTERN or pattern is BASE_PATTERN then
            give back nothing
        end
        if _tk_pattern_is_nested(pattern) is yes then
            _tk_fail("split pattern is too complex (nested or excessive quantifiers)")
        end
        try
            regex.match("", pattern)
        catch problem
            _tk_fail("invalid split pattern")
        end
        give back nothing
    end

    to _tk_join_pattern_list(patterns, label)
        set tk_jp_parts to []
        set tk_jp_empty to 0
        for each tk_jp_item in patterns
            set tk_jp_text to _tk_text(tk_jp_item, label)
            if length(tk_jp_text) is 0 then
                set tk_jp_empty to tk_jp_empty + 1
            else
                append("tk_jp_parts", "(?:" + tk_jp_text + ")")
            end
        end
        if tk_jp_empty is length(patterns) then
            give back ""
        end
        if tk_jp_empty > 0 then
            _tk_fail(label + " must not mix empty alternatives with non-empty patterns")
        end
        give back join(tk_jp_parts, "|")
    end

    to split_pattern(value, pattern, options)
        set tk_sp_text to _tk_check_input_size(_tk_text(value, "split_pattern text"), "split_pattern text")
        if is_record(pattern) and options is nothing then
            set options to pattern
            set pattern to nothing
        end
        _tk_options_check(options, "split_pattern options", no)
        set tk_sp_pattern to pattern
        if tk_sp_pattern is nothing then
            set tk_sp_pattern to DEFAULT_PATTERN
            if is_record(options) then
                if "pattern" is in keys(options) then
                    set tk_sp_option_pattern to collections.field(options, "pattern")
                    if tk_sp_option_pattern is not nothing then
                        set tk_sp_pattern to tk_sp_option_pattern
                    end
                end
            end
        end
        if is_list(tk_sp_pattern) then
            set tk_sp_pattern to _tk_join_pattern_list(tk_sp_pattern, "split pattern")
        end
        if not is_text(tk_sp_pattern) then
            _tk_fail("split pattern must be text, a list of text, or nothing")
        end
        set tk_sp_is_default to no
        if tk_sp_pattern is DEFAULT_PATTERN or tk_sp_pattern is BASE_PATTERN then
            set tk_sp_is_default to yes
        end
        if tk_sp_is_default is no and tk_sp_pattern is not "" then
            _tk_validate_pattern(tk_sp_pattern)
        end
        set tk_sp_mode to _tk_mode(options, tk_sp_pattern)
        if tk_sp_pattern is "" then
            give back _tk_limit_tokens(_tk_chars(tk_sp_text), "split_pattern result")
        end
        if tk_sp_is_default then
            if tk_sp_mode is "split" then
                set tk_sp_split_result to regex.split(tk_sp_text, BASE_PATTERN)
                _tk_limit_tokens(tk_sp_split_result, "split_pattern result")
                give back _tk_trim_edges(tk_sp_split_result)
            end
            give back _tk_limit_tokens(_tk_gpt2_matches(tk_sp_text), "split_pattern result")
        end
        if tk_sp_mode is "split" then
            set tk_sp_split_result to regex.split(tk_sp_text, tk_sp_pattern)
            _tk_limit_tokens(tk_sp_split_result, "split_pattern result")
            give back _tk_trim_edges(tk_sp_split_result)
        end
        give back _tk_limit_tokens(_tk_find_matches(tk_sp_text, tk_sp_pattern), "split_pattern result")
    end

    to _tk_options_pattern(options)
        if is_text(options) then
            give back options
        end
        if is_record(options) then
            set tk_op_names to ["pattern", "split_pattern", "token_pattern"]
            for each tk_op_name in tk_op_names
                if tk_op_name is in keys(options) then
                    set tk_op_value to collections.field(options, tk_op_name)
                    if tk_op_value is nothing then
                        give back DEFAULT_PATTERN
                    end
                    if is_text(tk_op_value) then
                        give back tk_op_value
                    end
                    if is_list(tk_op_value) then
                        give back _tk_join_pattern_list(tk_op_value, tk_op_name)
                    end
                    _tk_fail(tk_op_name + " must be text, a list of text, or nothing")
                end
            end
        end
        give back DEFAULT_PATTERN
    end

    to _tk_should_split(options)
        if is_record(options) then
            if "split" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "split"), "split")
            end
            if "pre_tokenize" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "pre_tokenize"), "pre_tokenize")
            end
        end
        give back yes
    end

    to _tk_byte_level(options, vocab)
        if is_record(options) then
            if "byte_level" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "byte_level"), "byte_level")
            end
            if "bytes" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "bytes"), "bytes")
            end
        end
        if vocab is nothing then
            give back yes
        end
        if _tk_looks_byte_level(vocab) then
            give back yes
        end
        give back no
    end

    to _tk_pieces(value, options)
        set tk_pc_split to _tk_should_split(options)
        set tk_pc_pattern to _tk_options_pattern(options)
        _tk_validate_pattern(tk_pc_pattern)
        if tk_pc_split is not yes then
            if value is "" then
                give back []
            end
            give back [value]
        end
        if value is "" then
            give back []
        end
        if tk_pc_pattern is "" then
            give back _tk_limit_tokens(_tk_chars(value), "token pieces")
        end
        if tk_pc_pattern is DEFAULT_PATTERN or tk_pc_pattern is BASE_PATTERN then
            give back _tk_limit_tokens(_tk_gpt2_matches(value), "token pieces")
        end
        give back _tk_limit_tokens(_tk_find_matches(value, tk_pc_pattern), "token pieces")
    end

    to _tk_piece_symbols(piece, byte_level)
        set tk_ps_out to []
        if byte_level then
            set tk_ps_data to bytes.from_text(piece)
            set tk_ps_i to 0
            while tk_ps_i < length(tk_ps_data)
                append("tk_ps_out", text.slice(BYTE_UNICODE, tk_ps_data[tk_ps_i], 1))
                set tk_ps_i to tk_ps_i + 1
            end
        else
            set tk_ps_data to bytes.from_text(piece)
            set tk_ps_is_ascii to yes
            for each tk_ps_byte in tk_ps_data
                if tk_ps_byte >= 128 then
                    set tk_ps_is_ascii to no
                    break
                end
            end
            if tk_ps_is_ascii then
                for each tk_ps_ascii in tk_ps_data
                    append("tk_ps_out", bytes.text([tk_ps_ascii]))
                end
            else
                set tk_ps_i to 0
                while tk_ps_i < length(piece)
                    append("tk_ps_out", text.slice(piece, tk_ps_i, 1))
                    set tk_ps_i to tk_ps_i + 1
                end
            end
        end
        give back tk_ps_out
    end

    to _tk_state_get(tree, index, lo, hi)
        if tree is nothing then
            give back nothing
        end
        if lo >= hi then
            give back tree.value
        end
        set tk_sg_mid to floor((lo + hi) / 2)
        if index <= tk_sg_mid then
            give back _tk_state_get(tree.left, index, lo, tk_sg_mid)
        end
        give back _tk_state_get(tree.right, index, tk_sg_mid + 1, hi)
    end

    to _tk_state_set(tree, index, lo, hi, state)
        if lo >= hi then
            give back {value: state, left: nothing, right: nothing}
        end
        set tk_ss_mid to floor((lo + hi) / 2)
        if tree is nothing then
            set tree to {value: nothing, left: nothing, right: nothing}
        end
        if index <= tk_ss_mid then
            give back {value: tree.value, left: _tk_state_set(tree.left, index, lo, tk_ss_mid, state), right: tree.right}
        end
        give back {value: tree.value, left: tree.left, right: _tk_state_set(tree.right, index, tk_ss_mid + 1, hi, state)}
    end

    to _tk_heap_npl(node)
        if node is nothing then
            give back 0
        end
        give back node.npl
    end

    to _tk_heap_less(a, b)
        if a.rank < b.rank then
            give back yes
        end
        if a.rank > b.rank then
            give back no
        end
        give back a.left < b.left
    end

    to _tk_heap_merge(a, b)
        if a is nothing then
            give back b
        end
        if b is nothing then
            give back a
        end
        if _tk_heap_less(b, a) is yes then
            set tk_hm_swap to a
            set a to b
            set b to tk_hm_swap
        end
        set tk_hm_right to _tk_heap_merge(a.rc, b)
        set tk_hm_left to a.lc
        if _tk_heap_npl(tk_hm_left) < _tk_heap_npl(tk_hm_right) then
            set tk_hm_swap to tk_hm_left
            set tk_hm_left to tk_hm_right
            set tk_hm_right to tk_hm_swap
        end
        give back {rank: a.rank, left: a.left, npl: _tk_heap_npl(tk_hm_right) + 1, lc: tk_hm_left, rc: tk_hm_right}
    end

    to _tk_heap_push(heap, rank, left)
        give back _tk_heap_merge(heap, {rank: rank, left: left, npl: 1, lc: nothing, rc: nothing})
    end

    to _tk_heap_pop(heap)
        give back {heap: _tk_heap_merge(heap.lc, heap.rc), entry: heap}
    end

    to _tk_merge_symbols(symbols, ranks)
        set tk_ms_len to length(symbols)
        if tk_ms_len <= 1 then
            give back symbols
        end
        set tk_ms_limit to tk_ms_len - 1
        set tk_ms_tree to nothing
        set tk_ms_i to 0
        while tk_ms_i < tk_ms_len
            set tk_ms_state to {value: symbols[tk_ms_i], prev: tk_ms_i - 1, next: tk_ms_i + 1, alive: yes}
            if tk_ms_i is tk_ms_limit then
                set tk_ms_state.next to -1
            end
            set tk_ms_tree to _tk_state_set(tk_ms_tree, tk_ms_i, 0, tk_ms_limit, tk_ms_state)
            set tk_ms_i to tk_ms_i + 1
        end
        set tk_ms_heap to nothing
        set tk_ms_i to 0
        while tk_ms_i + 1 < tk_ms_len
            set tk_ms_left_state to _tk_state_get(tk_ms_tree, tk_ms_i, 0, tk_ms_limit)
            set tk_ms_right_state to _tk_state_get(tk_ms_tree, tk_ms_i + 1, 0, tk_ms_limit)
            set tk_ms_rank to _tk_lookup(ranks, _tk_pair_key(tk_ms_left_state.value, tk_ms_right_state.value))
            if tk_ms_rank is not nothing then
                set tk_ms_heap to _tk_heap_push(tk_ms_heap, tk_ms_rank, tk_ms_i)
            end
            set tk_ms_i to tk_ms_i + 1
        end
        while tk_ms_heap is not nothing
            set tk_ms_pop to _tk_heap_pop(tk_ms_heap)
            set tk_ms_heap to tk_ms_pop.heap
            set tk_ms_entry to tk_ms_pop.entry
            set tk_ms_left to tk_ms_entry.left
            set tk_ms_left_state to _tk_state_get(tk_ms_tree, tk_ms_left, 0, tk_ms_limit)
            if tk_ms_left_state.alive is yes then
                set tk_ms_right to tk_ms_left_state.next
                if tk_ms_right >= 0 then
                    set tk_ms_right_state to _tk_state_get(tk_ms_tree, tk_ms_right, 0, tk_ms_limit)
                    if tk_ms_right_state.alive is yes then
                        set tk_ms_current_rank to _tk_lookup(ranks, _tk_pair_key(tk_ms_left_state.value, tk_ms_right_state.value))
                        if tk_ms_current_rank is not nothing and tk_ms_current_rank is tk_ms_entry.rank then
                            set tk_ms_merged_value to tk_ms_left_state.value + tk_ms_right_state.value
                            set tk_ms_after to tk_ms_right_state.next
                            set tk_ms_before to tk_ms_left_state.prev
                            set tk_ms_left_state.value to tk_ms_merged_value
                            set tk_ms_left_state.next to tk_ms_after
                            set tk_ms_tree to _tk_state_set(tk_ms_tree, tk_ms_left, 0, tk_ms_limit, tk_ms_left_state)
                            set tk_ms_right_state.alive to no
                            set tk_ms_tree to _tk_state_set(tk_ms_tree, tk_ms_right, 0, tk_ms_limit, tk_ms_right_state)
                            set tk_ms_after_value to nothing
                            if tk_ms_after >= 0 then
                                set tk_ms_after_state to _tk_state_get(tk_ms_tree, tk_ms_after, 0, tk_ms_limit)
                                set tk_ms_after_value to tk_ms_after_state.value
                                set tk_ms_after_state.prev to tk_ms_left
                                set tk_ms_tree to _tk_state_set(tk_ms_tree, tk_ms_after, 0, tk_ms_limit, tk_ms_after_state)
                            end
                            if tk_ms_before >= 0 then
                                set tk_ms_before_state to _tk_state_get(tk_ms_tree, tk_ms_before, 0, tk_ms_limit)
                                set tk_ms_before_rank to _tk_lookup(ranks, _tk_pair_key(tk_ms_before_state.value, tk_ms_merged_value))
                                if tk_ms_before_rank is not nothing then
                                    set tk_ms_heap to _tk_heap_push(tk_ms_heap, tk_ms_before_rank, tk_ms_before)
                                end
                            end
                            if tk_ms_after >= 0 then
                                set tk_ms_after_rank to _tk_lookup(ranks, _tk_pair_key(tk_ms_merged_value, tk_ms_after_value))
                                if tk_ms_after_rank is not nothing then
                                    set tk_ms_heap to _tk_heap_push(tk_ms_heap, tk_ms_after_rank, tk_ms_left)
                                end
                            end
                        end
                    end
                end
            end
        end
        set tk_ms_out to []
        set tk_ms_i to 0
        while tk_ms_i >= 0 and tk_ms_i < tk_ms_len
            set tk_ms_state to _tk_state_get(tk_ms_tree, tk_ms_i, 0, tk_ms_limit)
            if tk_ms_state.alive is yes then
                append("tk_ms_out", tk_ms_state.value)
            end
            set tk_ms_i to tk_ms_state.next
        end
        give back tk_ms_out
    end

    to _tk_encode_piece(piece, forward, ranks, byte_level)
        set tk_ep_symbols to _tk_merge_symbols(_tk_piece_symbols(piece, byte_level), ranks)
        set tk_ep_ids to []
        for each tk_ep_symbol in tk_ep_symbols
            set tk_ep_id to _tk_lookup(forward, tk_ep_symbol)
            if tk_ep_id is nothing then
                _tk_fail("token not in vocabulary: " + tk_ep_symbol)
            end
            append("tk_ep_ids", _tk_id_value(tk_ep_id, "vocabulary id"))
        end
        give back tk_ep_ids
    end

    to encode_bpe(value, vocab, merges, options)
        set tk_en_text to _tk_check_input_size(_tk_text(value, "encode_bpe text"), "encode_bpe text")
        _tk_options_check(options, "encode_bpe options", yes)
        set tk_en_forward to _tk_vocab_forward(vocab)
        set tk_en_ranks to _tk_merge_ranks(merges)
        set tk_en_byte_level to _tk_byte_level(options, vocab)
        set tk_en_pieces to _tk_pieces(tk_en_text, options)
        set tk_en_ids to []
        for each tk_en_piece in tk_en_pieces
            for each tk_en_id in _tk_encode_piece(tk_en_piece, tk_en_forward, tk_en_ranks, tk_en_byte_level)
                append("tk_en_ids", tk_en_id)
                if length(tk_en_ids) > MAX_TOKENS then
                    _tk_fail("encode_bpe exceeded the maximum token budget of " + to_text(MAX_TOKENS))
                end
            end
        end
        give back tk_en_ids
    end

    to _tk_token_list(tokens)
        if is_list(tokens) then
            if length(tokens) > MAX_TOKENS then
                _tk_fail("token list exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            give back tokens
        end
        if is_text(tokens) then
            if length(tokens) > MAX_INPUT_LENGTH then
                _tk_fail("token text exceeds the maximum length of " + to_text(MAX_INPUT_LENGTH))
            end
            give back [tokens]
        end
        _tk_fail("tokens must be a list or text")
        give back []
    end

    to _tk_utf8_bytes_text(data, start, count)
        set tk_ubt_out to []
        set tk_ubt_i to start
        while tk_ubt_i < start + count
            append("tk_ubt_out", data[tk_ubt_i])
            set tk_ubt_i to tk_ubt_i + 1
        end
        give back bytes.text(tk_ubt_out)
    end

    to _tk_utf8_lossy(data)
        set tk_ul_fast to might fail bytes.text(data)
        if tk_ul_fast is not nothing then
            give back tk_ul_fast
        end
        set tk_ul_out to []
        set tk_ul_i to 0
        set tk_ul_len to length(data)
        while tk_ul_i < tk_ul_len
            set tk_ul_b to data[tk_ul_i]
            if tk_ul_b < 128 then
                append("tk_ul_out", bytes.text([tk_ul_b]))
                set tk_ul_i to tk_ul_i + 1
            else
                set tk_ul_n to 0
                if tk_ul_b >= 194 and tk_ul_b <= 223 then
                    set tk_ul_n to 2
                else if tk_ul_b >= 224 and tk_ul_b <= 239 then
                    set tk_ul_n to 3
                else if tk_ul_b >= 240 and tk_ul_b <= 244 then
                    set tk_ul_n to 4
                end
                if tk_ul_n is 0 then
                    append("tk_ul_out", "\uFFFD")
                    set tk_ul_i to tk_ul_i + 1
                else
                    set tk_ul_j to tk_ul_i + 1
                    set tk_ul_ok to yes
                    while tk_ul_j < tk_ul_i + tk_ul_n
                        if tk_ul_j >= tk_ul_len then
                            set tk_ul_ok to no
                            break
                        end
                        set tk_ul_c to data[tk_ul_j]
                        set tk_ul_allowed to yes
                        if tk_ul_j is tk_ul_i + 1 then
                            if tk_ul_b is 224 then
                                if tk_ul_c < 160 or tk_ul_c > 191 then
                                    set tk_ul_allowed to no
                                end
                            else if tk_ul_b is 237 then
                                if tk_ul_c < 128 or tk_ul_c > 159 then
                                    set tk_ul_allowed to no
                                end
                            else if tk_ul_b is 240 then
                                if tk_ul_c < 144 or tk_ul_c > 191 then
                                    set tk_ul_allowed to no
                                end
                            else if tk_ul_b is 244 then
                                if tk_ul_c < 128 or tk_ul_c > 143 then
                                    set tk_ul_allowed to no
                                end
                            else
                                if tk_ul_c < 128 or tk_ul_c > 191 then
                                    set tk_ul_allowed to no
                                end
                            end
                        else
                            if tk_ul_c < 128 or tk_ul_c > 191 then
                                set tk_ul_allowed to no
                            end
                        end
                        if tk_ul_allowed is no then
                            set tk_ul_ok to no
                            break
                        end
                        set tk_ul_j to tk_ul_j + 1
                    end
                    if tk_ul_ok is yes then
                        append("tk_ul_out", _tk_utf8_bytes_text(data, tk_ul_i, tk_ul_n))
                        set tk_ul_i to tk_ul_i + tk_ul_n
                    else if tk_ul_j >= tk_ul_len then
                        append("tk_ul_out", "\uFFFD")
                        set tk_ul_i to tk_ul_len
                    else
                        append("tk_ul_out", "\uFFFD")
                        set tk_ul_i to tk_ul_j
                    end
                end
            end
        end
        give back join(tk_ul_out, "")
    end

    to decode_bpe(tokens, vocab, options)
        _tk_options_check(options, "decode_bpe options", no)
        set tk_de_reverse to _tk_vocab_reverse(vocab)
        set tk_de_byte_level to _tk_byte_level(options, vocab)
        set tk_de_pieces to []
        for each tk_de_token in _tk_token_list(tokens)
            set tk_de_text to nothing
            if is_number(tk_de_token) then
                set tk_de_id to _tk_id_value(tk_de_token, "token id")
                set tk_de_text to _tk_lookup(tk_de_reverse, to_text(tk_de_id))
                if tk_de_text is nothing then
                    _tk_fail("unknown token id: " + to_text(tk_de_id))
                end
            else if is_text(tk_de_token) then
                set tk_de_text to tk_de_token
            else
                _tk_fail("token must be a number or text")
            end
            append("tk_de_pieces", _tk_text(tk_de_text, "token text"))
        end
        if tk_de_byte_level then
            set tk_de_bytes to []
            for each tk_de_piece in tk_de_pieces
                set tk_de_i to 0
                while tk_de_i < length(tk_de_piece)
                    set tk_de_char to text.slice(tk_de_piece, tk_de_i, 1)
                    set tk_de_byte to text.index_of(BYTE_UNICODE, tk_de_char)
                    if tk_de_byte is nothing then
                        _tk_fail("token text is not byte-level encoded: " + tk_de_piece)
                    end
                    append("tk_de_bytes", tk_de_byte)
                    set tk_de_i to tk_de_i + 1
                end
            end
            if length(tk_de_bytes) is 0 then
                give back ""
            end
            give back _tk_utf8_lossy(tk_de_bytes)
        end
        give back join(tk_de_pieces, "")
    end

    to _tk_count_check_tokens(tokens, reverse, byte_level)
        for each tk_cc_token in tokens
            set tk_cc_text to nothing
            if is_number(tk_cc_token) then
                set tk_cc_id to _tk_id_value(tk_cc_token, "token id")
                set tk_cc_text to _tk_lookup(reverse, to_text(tk_cc_id))
                if tk_cc_text is nothing then
                    _tk_fail("unknown token id: " + to_text(tk_cc_id))
                end
            else if is_text(tk_cc_token) then
                set tk_cc_text to tk_cc_token
            else
                _tk_fail("token must be a number or text")
            end
            if byte_level then
                set tk_cc_i to 0
                while tk_cc_i < length(tk_cc_text)
                    if text.index_of(BYTE_UNICODE, text.slice(tk_cc_text, tk_cc_i, 1)) is nothing then
                        _tk_fail("token text is not byte-level encoded: " + tk_cc_text)
                    end
                    set tk_cc_i to tk_cc_i + 1
                end
            end
        end
        give back nothing
    end

    to count_tokens(value, vocab, merges, options)
        _tk_options_check(options, "count_tokens options", no)
        if is_list(value) then
            if length(value) > MAX_TOKENS then
                _tk_fail("token list exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            set tk_ct_reverse to _tk_vocab_reverse(vocab)
            _tk_merge_ranks(merges)
            set tk_ct_byte_level to _tk_byte_level(options, vocab)
            _tk_should_split(options)
            set tk_ct_pattern to _tk_options_pattern(options)
            if tk_ct_pattern is not "" then
                _tk_validate_pattern(tk_ct_pattern)
            end
            _tk_count_check_tokens(value, tk_ct_reverse, tk_ct_byte_level)
            give back length(value)
        end
        give back length(encode_bpe(value, vocab, merges, options))
    end

    export all
end
