module ai_tiktoken
    constant DEFAULT_PATTERN to "'s|'t|'re|'ve|'m|'ll|'d| ?\\pL+| ?\\pN+| ?[^\\s\\pL\\pN]+|\\s+(?!\\S)|\\s+"
    constant BASE_PATTERN to "'s|'t|'re|'ve|'m|'ll|'d| ?\\pL+| ?\\pN+| ?[^\\s\\pL\\pN]+|\\s+"
    constant MAX_INPUT_LENGTH to 1000000
    constant MAX_INPUT_BYTES to 4000000
    constant MAX_DECODE_BYTES to 4000000
    constant MAX_PIECE_SYMBOLS to 100000
    constant MAX_TOKENS to 250000
    constant MAX_PATTERN_LENGTH to 1024
    constant MAX_PATTERN_LIST_ENTRIES to 64
    constant MAX_QUANTIFIER to 10000
    constant MAX_PATTERN_QUANTIFIERS to 32
    // A global regex pass over an input of length N can report at most N + 1
    // zero-width matches (one before every code point plus the end boundary).
    // Size the budget from that worst case so a valid maximum-length input
    // using a zero-width pattern (e.g. x? or \b) is never falsely rejected.
    constant MAX_ZERO_WIDTH_SKIPS to 1000001
    constant MAX_SAFE_ID to 9007199254740991
    constant MAX_VOCAB_ENTRIES to 250000
    constant MAX_MERGES to 250000
    constant MAX_VOCAB_TOKEN_CHARS to 100000
    constant MAX_VOCAB_TOTAL_BYTES to 8000000
    constant MAX_MERGE_TOKEN_CHARS to 100000
    constant MAX_MERGE_TOTAL_BYTES to 8000000
    // A text-form merge key is two tokens separated by one separator; reject
    // oversized keys before splitting so separator floods cannot allocate
    // unbounded part lists.
    constant MAX_MERGE_KEY_CHARS to 200001
    // MAX_SAFE_ID has 16 decimal digits; longer numeric text is rejected
    // before host numeric conversion.
    constant MAX_ID_DIGITS to 16
    constant MAX_DECODE_OUTPUT_CHARS to 4000000
    constant MAX_RISKY_PATTERN_INPUT to 4096
    constant MAX_REGEX_MATCH_CHARS to 100000
    constant MAX_MERGE_HEAP_NODES to 500000
    constant MAX_MERGE_STEPS to 1000000
    // Cumulative character work (pair keys plus merged token text) allowed for
    // a single piece. Without this, a left-to-right merge chain on a large
    // piece performs O(n^2) string copying even though the heap/step budgets
    // stay small. 20M characters keeps legitimate chains fast while refusing
    // quadratic amplification long before it can exhaust memory or CPU.
    constant MAX_MERGE_WORK_CHARS to 20000000
    constant WHITESPACE_CHARS to " \t\n\r\u000b\u000c\u001c\u001d\u001e\u001f\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000"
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
        _tk_reject_duplicate_keys(entries, "mapping")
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
        set tk_mfe_result to nothing
        try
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
            set tk_mfe_result to collections.namedtuple(tk_mfe_names, tk_mfe_values)
        catch problem
            set tk_mfe_result to nothing
        end
        if tk_mfe_result is nothing then
            _tk_fail("record keys could not be represented safely")
        end
        give back tk_mfe_result
    end

    to _tk_reject_duplicate_keys(entries, label)
        if length(entries) <= 1 then
            give back nothing
        end
        set tk_rd_sorted to sort(entries, "key")
        set tk_rd_i to 1
        while tk_rd_i < length(tk_rd_sorted)
            if tk_rd_sorted[tk_rd_i].key is tk_rd_sorted[tk_rd_i - 1].key then
                _tk_fail(label + " contains duplicate entry")
            end
            set tk_rd_i to tk_rd_i + 1
        end
        give back nothing
    end

    to _tk_reject_duplicate_values(entries, label)
        if length(entries) <= 1 then
            give back nothing
        end
        set tk_rdv_parts to []
        for each tk_rdv_item in entries
            append("tk_rdv_parts", _tk_map_entry(to_text(tk_rdv_item.value), yes))
        end
        _tk_reject_duplicate_keys(tk_rdv_parts, label)
        give back nothing
    end

    to _tk_validate_vocab_entries(entries)
        _tk_reject_duplicate_keys(entries, "vocabulary")
        _tk_reject_duplicate_values(entries, "vocabulary")
        give back nothing
    end

    to _tk_vocab_map(entries)
        _tk_validate_vocab_entries(entries)
        give back _tk_map_from_entries(entries)
    end

    to _tk_reject_duplicate_ranks(entries)
        if length(entries) <= 1 then
            give back nothing
        end
        set tk_rdr_sorted to sort(entries, "key")
        set tk_rdr_i to 1
        while tk_rdr_i < length(tk_rdr_sorted)
            if tk_rdr_sorted[tk_rdr_i].key is tk_rdr_sorted[tk_rdr_i - 1].key then
                _tk_fail("merges contains duplicate rank")
            end
            set tk_rdr_i to tk_rdr_i + 1
        end
        give back nothing
    end

    to _tk_parse_bounded_digits(digits, cap)
        set tk_pb_value to 0
        set tk_pb_i to 0
        while tk_pb_i < length(digits)
            set tk_pb_value to tk_pb_value * 10 + to_number(text.slice(digits, tk_pb_i, 1))
            if tk_pb_value > cap then
                give back cap + 1
            end
            set tk_pb_i to tk_pb_i + 1
        end
        give back tk_pb_value
    end

    to _tk_fail(reason)
        assert(no, "ai_tiktoken: " + reason)
        give back nothing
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
        // The whole-number probe also rejects non-finite values: NaN and
        // infinity never satisfy `% 1 is 0`, and runtimes that raise on the
        // operation are normalized to the same validation failure instead of
        // leaking a host-dependent error.
        set tk_n_whole to no
        try
            if tk_n % 1 is 0 then
                set tk_n_whole to yes
            end
        catch problem
            set tk_n_whole to no
        end
        if tk_n_whole is not yes then
            _tk_fail(label + " must be a finite whole number")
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

    to _tk_options_check(options, label, allowed, allow_text)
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
        for each tk_oc_key in keys(options)
            if not is_text(tk_oc_key) then
                _tk_fail(label + " keys must be text")
            end
            if not _tk_contains_value(allowed, tk_oc_key) then
                _tk_fail(label + " does not support option: " + tk_oc_key)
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
        set tk_cis_bytes to 0
        try
            set tk_cis_bytes to length(bytes.from_text(value))
        catch problem
            _tk_fail(label + " must be valid UTF-8 text")
        end
        if tk_cis_bytes > MAX_INPUT_BYTES then
            _tk_fail(label + " exceeds the maximum size of " + to_text(MAX_INPUT_BYTES) + " bytes")
        end
        give back value
    end

    to _tk_lookup(map, key)
        if not is_text(key) then
            _tk_fail("lookup key must be text")
        end
        set tk_l_ok to no
        set tk_l_value to nothing
        try
            set tk_l_value to collections.field(map, key)
            set tk_l_ok to yes
        catch problem
            set tk_l_ok to no
        end
        if tk_l_ok is yes then
            give back tk_l_value
        end
        // Internal maps are validated records built by _tk_map_from_entries,
        // so a failed field access on a valid record means the key is absent.
        // Avoid materializing keys(map) for every miss: that scan is O(V) per
        // lookup and turns large merge/vocabulary miss paths quadratic.
        if not is_record(map) then
            _tk_fail("lookup failed for a malformed map")
        end
        give back nothing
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

    to _tk_token_text_total(token, label, total, max_chars, max_total)
        if length(token) > max_chars then
            _tk_fail(label + " token text exceeds the maximum length of " + to_text(max_chars))
        end
        set tk_ttt_bytes to 0
        try
            set tk_ttt_bytes to length(bytes.from_text(token))
        catch problem
            _tk_fail(label + " token text must be valid UTF-8 text")
        end
        set tk_ttt_total to total + tk_ttt_bytes
        if tk_ttt_total > max_total then
            _tk_fail(label + " token texts exceed the maximum total size of " + to_text(max_total) + " bytes")
        end
        give back tk_ttt_total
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

    to _tk_sentinel_chars()
        set tk_sc_out to []
        set tk_sc_i to 0
        while tk_sc_i < 256
            append("tk_sc_out", text.slice(BYTE_UNICODE, tk_sc_i, 1))
            set tk_sc_i to tk_sc_i + 1
        end
        give back tk_sc_out
    end

    to _tk_sentinel_map()
        set tk_sm_map to collections.defaultdict(nothing)
        set tk_sm_i to 0
        while tk_sm_i < 256
            set tk_sm_ch to text.slice(BYTE_UNICODE, tk_sm_i, 1)
            set tk_sm_map to collections.put(tk_sm_map, tk_sm_ch, tk_sm_i)
            set tk_sm_i to tk_sm_i + 1
        end
        give back tk_sm_map
    end

    to _tk_sentinel_index(token)
        if not is_text(token) then
            give back -1
        end
        if length(token) is not 1 then
            give back -1
        end
        set tk_si_map to _tk_sentinel_map()
        set tk_si_found to collections.get(tk_si_map, token).value
        if tk_si_found is nothing then
            give back -1
        end
        give back tk_si_found
    end

    to _tk_byte_sentinels_complete(tokens, sentinel_map)
        set tk_bs_seen to collections.defaultdict(nothing)
        set tk_bs_count to 0
        for each tk_bs_token in tokens
            if is_text(tk_bs_token) then
                if length(tk_bs_token) is 1 then
                    set tk_bs_found to collections.get(sentinel_map, tk_bs_token).value
                    if tk_bs_found is not nothing then
                        set tk_bs_got to collections.get(tk_bs_seen, tk_bs_token)
                        set tk_bs_seen to tk_bs_got.dict
                        if tk_bs_got.value is nothing then
                            set tk_bs_seen to collections.put(tk_bs_seen, tk_bs_token, yes)
                            set tk_bs_count to tk_bs_count + 1
                        end
                    end
                end
            end
        end
        give back tk_bs_count >= 256
    end

    to _tk_looks_byte_level(vocab)
        set tk_lb_map to _tk_sentinel_map()
        if is_list(vocab) then
            if length(vocab) < 256 then
                give back no
            end
            set tk_lb_tokens to []
            for each tk_lb_item in vocab
                append("tk_lb_tokens", _tk_vocab_item_token(tk_lb_item))
            end
            give back _tk_byte_sentinels_complete(tk_lb_tokens, tk_lb_map)
        end
        if is_record(vocab) then
            set tk_lb_keys to keys(vocab)
            set tk_lb_values to values(vocab)
            if length(tk_lb_keys) < 256 and length(tk_lb_values) < 256 then
                give back no
            end
            if length(tk_lb_keys) >= 256 then
                if _tk_byte_sentinels_complete(tk_lb_keys, tk_lb_map) is yes then
                    give back yes
                end
            end
            if length(tk_lb_values) >= 256 then
                if _tk_byte_sentinels_complete(tk_lb_values, tk_lb_map) is yes then
                    give back yes
                end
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
        if length(value) > MAX_ID_DIGITS then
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
                // Mirror _tk_number: NaN/infinity and host-dependent modulo
                // failures must become a deterministic validation failure
                // instead of leaking an exception from the branch probe.
                set tk_ai_whole to no
                try
                    if tk_ai_item % 1 is 0 and tk_ai_item <= MAX_SAFE_ID then
                        set tk_ai_whole to yes
                    end
                catch problem
                    set tk_ai_whole to no
                end
                if tk_ai_whole is not yes then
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
        set tk_vf_bytes to 0
        if is_list(vocab) then
            if length(vocab) > MAX_VOCAB_ENTRIES then
                _tk_fail("vocabulary exceeds the maximum of " + to_text(MAX_VOCAB_ENTRIES) + " entries")
            end
            set tk_vf_i to 0
            while tk_vf_i < length(vocab)
                set tk_vf_item to vocab[tk_vf_i]
                set tk_vf_token to _tk_vocab_item_token(tk_vf_item)
                set tk_vf_bytes to _tk_token_text_total(tk_vf_token, "vocabulary", tk_vf_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vf_id to _tk_vocab_item_id(tk_vf_item, tk_vf_i)
                append("tk_vf_parts", _tk_map_entry(tk_vf_token, tk_vf_id))
                set tk_vf_i to tk_vf_i + 1
            end
            give back _tk_vocab_map(tk_vf_parts)
        end
        if not is_record(vocab) then
            _tk_fail("vocabulary must be a record, a list, or nothing")
        end
        set tk_vf_keys to keys(vocab)
        if length(tk_vf_keys) > MAX_VOCAB_ENTRIES then
            _tk_fail("vocabulary exceeds the maximum of " + to_text(MAX_VOCAB_ENTRIES) + " entries")
        end
        if length(tk_vf_keys) is 0 then
            give back _tk_vocab_map(tk_vf_parts)
        end
        set tk_vf_values to values(vocab)
        if _tk_all_numbers(tk_vf_values) then
            for each tk_vf_key in tk_vf_keys
                set tk_vf_bytes to _tk_token_text_total(tk_vf_key, "vocabulary", tk_vf_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vf_id to _tk_id_value(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_vocab_map(tk_vf_parts)
        end
        if _tk_all_text(tk_vf_values) then
            if _tk_all_ids(tk_vf_keys) then
                for each tk_vf_key in tk_vf_keys
                    set tk_vf_id to _tk_id_value(tk_vf_key, "vocabulary id")
                    set tk_vf_token to _tk_text(collections.field(vocab, tk_vf_key), "vocabulary token")
                    set tk_vf_bytes to _tk_token_text_total(tk_vf_token, "vocabulary", tk_vf_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                    append("tk_vf_parts", _tk_map_entry(tk_vf_token, tk_vf_id))
                end
                give back _tk_vocab_map(tk_vf_parts)
            end
            for each tk_vf_key in tk_vf_keys
                set tk_vf_bytes to _tk_token_text_total(tk_vf_key, "vocabulary", tk_vf_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vf_id to _tk_id_value(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_vocab_map(tk_vf_parts)
        end
        if _tk_all_ids(tk_vf_values) then
            for each tk_vf_key in tk_vf_keys
                set tk_vf_bytes to _tk_token_text_total(tk_vf_key, "vocabulary", tk_vf_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vf_id to _tk_id_value(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_vocab_map(tk_vf_parts)
        end
        _tk_fail("vocabulary values must be all ids or all tokens")
        give back _tk_vocab_map(tk_vf_parts)
    end

    to _tk_vocab_reverse(vocab)
        if vocab is nothing then
            give back _tk_default_reverse()
        end
        set tk_vr_parts to []
        set tk_vr_bytes to 0
        if is_list(vocab) then
            if length(vocab) > MAX_VOCAB_ENTRIES then
                _tk_fail("vocabulary exceeds the maximum of " + to_text(MAX_VOCAB_ENTRIES) + " entries")
            end
            set tk_vr_i to 0
            while tk_vr_i < length(vocab)
                set tk_vr_item to vocab[tk_vr_i]
                set tk_vr_token to _tk_vocab_item_token(tk_vr_item)
                set tk_vr_bytes to _tk_token_text_total(tk_vr_token, "vocabulary", tk_vr_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vr_id to _tk_vocab_item_id(tk_vr_item, tk_vr_i)
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_token))
                set tk_vr_i to tk_vr_i + 1
            end
            give back _tk_vocab_map(tk_vr_parts)
        end
        if not is_record(vocab) then
            _tk_fail("vocabulary must be a record, a list, or nothing")
        end
        set tk_vr_keys to keys(vocab)
        if length(tk_vr_keys) > MAX_VOCAB_ENTRIES then
            _tk_fail("vocabulary exceeds the maximum of " + to_text(MAX_VOCAB_ENTRIES) + " entries")
        end
        if length(tk_vr_keys) is 0 then
            give back _tk_vocab_map(tk_vr_parts)
        end
        set tk_vr_values to values(vocab)
        if _tk_all_numbers(tk_vr_values) then
            for each tk_vr_key in tk_vr_keys
                set tk_vr_bytes to _tk_token_text_total(tk_vr_key, "vocabulary", tk_vr_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vr_id to _tk_id_value(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_vocab_map(tk_vr_parts)
        end
        if _tk_all_text(tk_vr_values) then
            if _tk_all_ids(tk_vr_keys) then
                for each tk_vr_key in tk_vr_keys
                    set tk_vr_id to _tk_id_value(tk_vr_key, "vocabulary id")
                    set tk_vr_token to _tk_text(collections.field(vocab, tk_vr_key), "vocabulary token")
                    set tk_vr_bytes to _tk_token_text_total(tk_vr_token, "vocabulary", tk_vr_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                    append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_token))
                end
                give back _tk_vocab_map(tk_vr_parts)
            end
            for each tk_vr_key in tk_vr_keys
                set tk_vr_bytes to _tk_token_text_total(tk_vr_key, "vocabulary", tk_vr_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vr_id to _tk_id_value(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_vocab_map(tk_vr_parts)
        end
        if _tk_all_ids(tk_vr_values) then
            for each tk_vr_key in tk_vr_keys
                set tk_vr_bytes to _tk_token_text_total(tk_vr_key, "vocabulary", tk_vr_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vr_id to _tk_id_value(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_vocab_map(tk_vr_parts)
        end
        _tk_fail("vocabulary values must be all ids or all tokens")
        give back _tk_vocab_map(tk_vr_parts)
    end

    to _tk_pair_key(first, second)
        give back to_text(length(first)) + "\u0000" + first + second
    end

    // Record-form merge keys split on exactly one separator kind (NUL, tab,
    // or space) into two tokens. Because tokens containing a space/tab/NUL
    // cannot be unambiguously represented in a text key, callers that need
    // whitespace-bearing tokens must use explicit pair entries such as
    // ["a ", "b"] or record entries with first/second fields.
    to _tk_split_merge_text(value)
        if length(value) > MAX_MERGE_KEY_CHARS then
            _tk_fail("merge pair key exceeds the maximum length of " + to_text(MAX_MERGE_KEY_CHARS))
        end
        set tk_sm_kinds to 0
        if text.index_of(value, "\u0000") is not nothing then
            set tk_sm_kinds to tk_sm_kinds + 1
        end
        if text.index_of(value, "\t") is not nothing then
            set tk_sm_kinds to tk_sm_kinds + 1
        end
        if text.index_of(value, " ") is not nothing then
            set tk_sm_kinds to tk_sm_kinds + 1
        end
        if tk_sm_kinds > 1 then
            _tk_fail("merge pair key uses ambiguous separators")
        end
        if tk_sm_kinds is 0 then
            give back [value]
        end
        set tk_sm_sep to " "
        if text.index_of(value, "\u0000") is not nothing then
            set tk_sm_sep to "\u0000"
        else if text.index_of(value, "\t") is not nothing then
            set tk_sm_sep to "\t"
        end
        set tk_sm_parts to text.split(value, tk_sm_sep)
        if length(tk_sm_parts) is not 2 then
            _tk_fail("merge pair key must contain exactly two tokens")
        end
        give back tk_sm_parts
    end

    to _tk_merge_ranks(merges)
        set tk_mr_parts to []
        set tk_mr_bytes to 0
        if merges is nothing then
            give back _tk_map_from_entries(tk_mr_parts)
        end
        if is_record(merges) then
            if length(keys(merges)) > MAX_MERGES then
                _tk_fail("merges exceeds the maximum of " + to_text(MAX_MERGES) + " entries")
            end
            set tk_mr_rank_entries to []
            for each tk_mr_key in keys(merges)
                set tk_mr_rank to _tk_id_value(collections.field(merges, tk_mr_key), "merge rank")
                set tk_mr_key_parts to _tk_split_merge_text(tk_mr_key)
                if length(tk_mr_key_parts) < 2 then
                    _tk_fail("merge pair key must contain two tokens")
                end
                set tk_mr_bytes to _tk_token_text_total(tk_mr_key_parts[0], "merge", tk_mr_bytes, MAX_MERGE_TOKEN_CHARS, MAX_MERGE_TOTAL_BYTES)
                set tk_mr_bytes to _tk_token_text_total(tk_mr_key_parts[1], "merge", tk_mr_bytes, MAX_MERGE_TOKEN_CHARS, MAX_MERGE_TOTAL_BYTES)
                append("tk_mr_rank_entries", _tk_map_entry(to_text(tk_mr_rank), tk_mr_key))
                append("tk_mr_parts", _tk_map_entry(_tk_pair_key(tk_mr_key_parts[0], tk_mr_key_parts[1]), tk_mr_rank))
            end
            _tk_reject_duplicate_ranks(tk_mr_rank_entries)
            _tk_reject_duplicate_keys(tk_mr_parts, "merges")
            give back _tk_map_from_entries(tk_mr_parts)
        end
        if not is_list(merges) then
            _tk_fail("merges must be a list, a record, or nothing")
        end
        if length(merges) > MAX_MERGES then
            _tk_fail("merges exceeds the maximum of " + to_text(MAX_MERGES) + " entries")
        end
        // Later duplicates are ignored so the first (lowest) rank wins.
        set tk_mr_all to []
        set tk_mr_index to 0
        for each tk_mr_item in merges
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
            set tk_mr_bytes to _tk_token_text_total(tk_mr_first, "merge", tk_mr_bytes, MAX_MERGE_TOKEN_CHARS, MAX_MERGE_TOTAL_BYTES)
            set tk_mr_bytes to _tk_token_text_total(tk_mr_second, "merge", tk_mr_bytes, MAX_MERGE_TOKEN_CHARS, MAX_MERGE_TOTAL_BYTES)
            set tk_mr_pair_key to _tk_pair_key(tk_mr_first, tk_mr_second)
            append("tk_mr_all", _tk_map_entry(tk_mr_pair_key, tk_mr_index))
            set tk_mr_index to tk_mr_index + 1
        end
        if length(tk_mr_all) <= 1 then
            give back _tk_map_from_entries(tk_mr_all)
        end
        set tk_mr_sorted to sort(tk_mr_all, "key")
        set tk_mr_i to 0
        while tk_mr_i < length(tk_mr_sorted)
            set tk_mr_key to tk_mr_sorted[tk_mr_i].key
            set tk_mr_best to tk_mr_sorted[tk_mr_i].value
            set tk_mr_j to tk_mr_i + 1
            while tk_mr_j < length(tk_mr_sorted)
                if tk_mr_sorted[tk_mr_j].key is not tk_mr_key then
                    break
                end
                if tk_mr_sorted[tk_mr_j].value < tk_mr_best then
                    set tk_mr_best to tk_mr_sorted[tk_mr_j].value
                end
                set tk_mr_j to tk_mr_j + 1
            end
            append("tk_mr_parts", _tk_map_entry(tk_mr_key, tk_mr_best))
            set tk_mr_i to tk_mr_j
        end
        give back _tk_map_from_entries(tk_mr_parts)
    end

    to _tk_chars(value, label)
        if length(value) > MAX_TOKENS then
            _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
        end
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
                if length(tk_ch_out) > MAX_TOKENS then
                    _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
                end
            end
            give back tk_ch_out
        end
        set tk_ch_i to 0
        while tk_ch_i < length(value)
            append("tk_ch_out", text.slice(value, tk_ch_i, 1))
            if length(tk_ch_out) > MAX_TOKENS then
                _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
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

    to _tk_repeat_text(unit, count)
        if count <= 0 then
            give back ""
        end
        set tk_rt_out to ""
        set tk_rt_chunk to unit
        set tk_rt_n to count
        while tk_rt_n > 0
            if tk_rt_n % 2 is 1 then
                set tk_rt_out to tk_rt_out + tk_rt_chunk
            end
            set tk_rt_n to floor(tk_rt_n / 2)
            if tk_rt_n > 0 then
                set tk_rt_chunk to tk_rt_chunk + tk_rt_chunk
            end
        end
        give back tk_rt_out
    end

    to _tk_probe_run_length(pattern)
        set tk_pr_len to 128
        set tk_pr_i to 0
        set tk_pr_size to length(pattern)
        while tk_pr_i < tk_pr_size
            set tk_pr_ch to text.slice(pattern, tk_pr_i, 1)
            if tk_pr_ch is "{" then
                set tk_pr_j to tk_pr_i + 1
                set tk_pr_num to 0
                set tk_pr_any to no
                while tk_pr_j < tk_pr_size
                    set tk_pr_digit to text.slice(pattern, tk_pr_j, 1)
                    if text.index_of("0123456789", tk_pr_digit) is nothing then
                        break
                    end
                    set tk_pr_any to yes
                    if tk_pr_num <= 4096 then
                        set tk_pr_num to tk_pr_num * 10 + to_number(tk_pr_digit)
                        if tk_pr_num > 4096 then
                            set tk_pr_num to 4097
                        end
                    end
                    set tk_pr_j to tk_pr_j + 1
                end
                if tk_pr_any is yes then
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
        set tk_wp_units to [" ", "\t", "\n", "\r", "\u000b", "\u000c", "\u001c", "\u001d", "\u001e", "\u001f", "\u0085", "\u00a0", "\u1680", "\u2000", "\u2001", "\u2002", "\u2003", "\u2004", "\u2005", "\u2006", "\u2007", "\u2008", "\u2009", "\u200a", "\u2028", "\u2029", "\u202f", "\u205f", "\u3000"]
        set tk_wp_limit to _tk_probe_run_length(pattern)
        set tk_wp_lengths to [1, 2, 3, 4, 8, 16, 32, 64, 128]
        if tk_wp_limit > 128 then
            append("tk_wp_lengths", tk_wp_limit)
            append("tk_wp_lengths", tk_wp_limit + 1)
        end
        for each tk_wp_unit in tk_wp_units
            for each tk_wp_len in tk_wp_lengths
                append("tk_wp_samples", _tk_repeat_text(tk_wp_unit, tk_wp_len))
            end
        end
        for each tk_wp_sample in tk_wp_samples
            set tk_wp_match to regex.match(tk_wp_sample, pattern)
            if tk_wp_match is not nothing then
                if length(tk_wp_match.text) > 0 then
                    set tk_wp_hit to yes
                    break
                end
            end
        end
        if tk_wp_hit is no then
            give back no
        end
        set tk_wp_probes to ["a", "1", "_", "!", "中", "😀", "☃", "é", "ab", "a1", "abc123", "hello", "!?", "a_b", "x-y"]
        set tk_wp_code to 0
        while tk_wp_code <= 127
            if tk_wp_code is not 9 and tk_wp_code is not 10 and tk_wp_code is not 11 and tk_wp_code is not 12 and tk_wp_code is not 13 and tk_wp_code is not 28 and tk_wp_code is not 29 and tk_wp_code is not 30 and tk_wp_code is not 31 and tk_wp_code is not 32 then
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
            _tk_fail("unknown split mode")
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

    to _tk_pattern_is_anchored(pattern)
        if text.slice(pattern, 0, 1) is "^" then
            give back yes
        end
        if length(pattern) >= 2 then
            if text.slice(pattern, 0, 2) is "\\A" then
                give back yes
            end
        end
        give back no
    end

    to _tk_utf8_from_codepoint(code)
        if code < 128 then
            give back bytes.text([code])
        end
        if code < 2048 then
            give back bytes.text([192 + floor(code / 64), 128 + code % 64])
        end
        if code < 65536 then
            give back bytes.text([224 + floor(code / 4096), 128 + floor(code / 64) % 64, 128 + code % 64])
        end
        give back bytes.text([240 + floor(code / 262144), 128 + floor(code / 4096) % 64, 128 + floor(code / 64) % 64, 128 + code % 64])
    end

    to _tk_absent_sentinel(value)
        set tk_as_candidates to ["\uFDD0", "\uFDD1", "\uFDD2", "\uFDE0", "\uE000", "\uE001", "\uF8FF", "\uFFFD"]
        for each tk_as_candidate in tk_as_candidates
            if text.index_of(value, tk_as_candidate) is nothing then
                give back tk_as_candidate
            end
        end
        // Fallback for hostile text that contains every preferred probe:
        // collect the present characters and pick an absent scalar value.
        set tk_as_seen to collections.defaultdict(nothing)
        set tk_as_i to 0
        set tk_as_n to length(value)
        while tk_as_i < tk_as_n
            set tk_as_seen to collections.put(tk_as_seen, text.slice(value, tk_as_i, 1), yes)
            set tk_as_i to tk_as_i + 1
        end
        set tk_as_code to 57344
        while yes
            if tk_as_code >= 55296 and tk_as_code <= 57343 then
                set tk_as_code to 57344
            end
            if tk_as_code > 1114111 then
                _tk_fail("could not allocate a pattern scan sentinel")
            end
            set tk_as_text to _tk_utf8_from_codepoint(tk_as_code)
            if collections.get(tk_as_seen, tk_as_text).value is nothing then
                give back tk_as_text
            end
            set tk_as_code to tk_as_code + 1
        end
        give back "\uFDD0"
    end

    // Parse a single regex replacement pass where every match was wrapped as
    // SENTINEL + match + SENTINEL. Because the sentinel is absent from the
    // input, streaming the marked text in bounded chunks takes linear work
    // without repeatedly slicing the remaining input. Only odd segments are
    // matches; even segments are gaps and are ignored.
    to _tk_marked_chunk_parts(chunk, sentinel)
        set tk_mcp_parts to text.split(chunk, sentinel)
        if length(chunk) is 0 then
            give back tk_mcp_parts
        end
        set tk_mcp_lead to text.slice(chunk, 0, 1) is sentinel
        set tk_mcp_trail to text.slice(chunk, length(chunk) - 1, 1) is sentinel
        if tk_mcp_lead then
            if length(tk_mcp_parts) is 0 then
                set tk_mcp_parts to [""]
            else if tk_mcp_parts[0] is not "" then
                set tk_mcp_fixed to [""]
                for each tk_mcp_part in tk_mcp_parts
                    append("tk_mcp_fixed", tk_mcp_part)
                end
                set tk_mcp_parts to tk_mcp_fixed
            end
        end
        if tk_mcp_trail then
            if length(tk_mcp_parts) is 0 then
                set tk_mcp_parts to [""]
            else if tk_mcp_parts[length(tk_mcp_parts) - 1] is not "" then
                append("tk_mcp_parts", "")
            end
        end
        give back tk_mcp_parts
    end

    to _tk_parse_find_marked(marked, sentinel)
        set tk_pfm_out to []
        set tk_pfm_steps to 0
        set tk_pfm_zero_steps to 0
        set tk_pfm_in_match to no
        set tk_pfm_buf to ""
        set tk_pfm_total to length(marked)
        set tk_pfm_chunk_size to 32768
        set tk_pfm_pos to 0
        while tk_pfm_pos < tk_pfm_total
            set tk_pfm_remaining to tk_pfm_total - tk_pfm_pos
            set tk_pfm_count to tk_pfm_chunk_size
            if tk_pfm_count > tk_pfm_remaining then
                set tk_pfm_count to tk_pfm_remaining
            end
            set tk_pfm_chunk to text.slice(marked, tk_pfm_pos, tk_pfm_count)
            set tk_pfm_parts to _tk_marked_chunk_parts(tk_pfm_chunk, sentinel)
            set tk_pfm_j to 0
            while tk_pfm_j < length(tk_pfm_parts)
                set tk_pfm_part to tk_pfm_parts[tk_pfm_j]
                if tk_pfm_j is 0 then
                    if tk_pfm_in_match then
                        if length(tk_pfm_buf) + length(tk_pfm_part) > MAX_REGEX_MATCH_CHARS then
                            _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
                        end
                        set tk_pfm_buf to tk_pfm_buf + tk_pfm_part
                    end
                else if tk_pfm_in_match then
                    if length(tk_pfm_buf) > MAX_REGEX_MATCH_CHARS then
                        _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
                    end
                    if length(tk_pfm_buf) > 0 then
                        set tk_pfm_steps to tk_pfm_steps + 1
                        if tk_pfm_steps > MAX_TOKENS then
                            _tk_fail("pattern exceeded the maximum match scan budget")
                        end
                        append("tk_pfm_out", tk_pfm_buf)
                        if length(tk_pfm_out) > MAX_TOKENS then
                            _tk_fail("pattern exceeded the maximum token budget of " + to_text(MAX_TOKENS))
                        end
                    else
                        set tk_pfm_zero_steps to tk_pfm_zero_steps + 1
                        if tk_pfm_zero_steps > MAX_ZERO_WIDTH_SKIPS then
                            _tk_fail("pattern exceeded the maximum zero-width match budget")
                        end
                    end
                    set tk_pfm_in_match to no
                    set tk_pfm_buf to ""
                else
                    set tk_pfm_in_match to yes
                    set tk_pfm_buf to tk_pfm_part
                    if length(tk_pfm_buf) > MAX_REGEX_MATCH_CHARS then
                        _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
                    end
                end
                set tk_pfm_j to tk_pfm_j + 1
            end
            set tk_pfm_pos to tk_pfm_pos + tk_pfm_count
        end
        if tk_pfm_in_match then
            if length(tk_pfm_buf) > MAX_REGEX_MATCH_CHARS then
                _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
            end
            if length(tk_pfm_buf) > 0 then
                set tk_pfm_steps to tk_pfm_steps + 1
                if tk_pfm_steps > MAX_TOKENS then
                    _tk_fail("pattern exceeded the maximum match scan budget")
                end
                append("tk_pfm_out", tk_pfm_buf)
                if length(tk_pfm_out) > MAX_TOKENS then
                    _tk_fail("pattern exceeded the maximum token budget of " + to_text(MAX_TOKENS))
                end
            else
                set tk_pfm_zero_steps to tk_pfm_zero_steps + 1
                if tk_pfm_zero_steps > MAX_ZERO_WIDTH_SKIPS then
                    _tk_fail("pattern exceeded the maximum zero-width match budget")
                end
            end
        end
        give back tk_pfm_out
    end

    to _tk_find_matches(value, pattern)
        _tk_guard_pattern_input(value, pattern)
        if length(value) is 0 then
            give back []
        end
        if regex.is_match(value, pattern) is no then
            give back []
        end
        set tk_fm_sentinel to _tk_absent_sentinel(value)
        set tk_fm_marked to regex.replace(value, pattern, tk_fm_sentinel + "$0" + tk_fm_sentinel)
        give back _tk_parse_find_marked(tk_fm_marked, tk_fm_sentinel)
    end

    // Count matches in a marked scan without materializing gaps or match text.
    // Each match length is still checked against the per-match budget, and
    // the scan stops as soon as the split result would exceed the token cap.
    to _tk_scan_marked_capped(marked, sentinel, cap)
        set tk_smc_count to 0
        set tk_smc_in_match to no
        set tk_smc_len to 0
        set tk_smc_total to length(marked)
        set tk_smc_chunk_size to 32768
        set tk_smc_pos to 0
        while tk_smc_pos < tk_smc_total
            set tk_smc_remaining to tk_smc_total - tk_smc_pos
            set tk_smc_count_chunk to tk_smc_chunk_size
            if tk_smc_count_chunk > tk_smc_remaining then
                set tk_smc_count_chunk to tk_smc_remaining
            end
            set tk_smc_chunk to text.slice(marked, tk_smc_pos, tk_smc_count_chunk)
            set tk_smc_parts to _tk_marked_chunk_parts(tk_smc_chunk, sentinel)
            set tk_smc_j to 0
            while tk_smc_j < length(tk_smc_parts)
                set tk_smc_part to tk_smc_parts[tk_smc_j]
                if tk_smc_j is 0 then
                    if tk_smc_in_match then
                        set tk_smc_len to tk_smc_len + length(tk_smc_part)
                        if tk_smc_len > MAX_REGEX_MATCH_CHARS then
                            _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
                        end
                    end
                else if tk_smc_in_match then
                    set tk_smc_count to tk_smc_count + 1
                    if tk_smc_count >= cap then
                        give back {count: cap, capped: yes}
                    end
                    set tk_smc_in_match to no
                    set tk_smc_len to 0
                else
                    set tk_smc_in_match to yes
                    set tk_smc_len to length(tk_smc_part)
                    if tk_smc_len > MAX_REGEX_MATCH_CHARS then
                        _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
                    end
                end
                set tk_smc_j to tk_smc_j + 1
            end
            set tk_smc_pos to tk_smc_pos + tk_smc_count_chunk
        end
        if tk_smc_in_match then
            if tk_smc_len > MAX_REGEX_MATCH_CHARS then
                _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
            end
            set tk_smc_count to tk_smc_count + 1
            if tk_smc_count >= cap then
                give back {count: cap, capped: yes}
            end
        end
        give back {count: tk_smc_count, capped: no}
    end

    to _tk_count_pattern_matches_capped(value, pattern, cap, message)
        _tk_guard_pattern_input(value, pattern)
        if length(value) is 0 then
            give back 0
        end
        set tk_cpm_sentinel to _tk_absent_sentinel(value)
        set tk_cpm_marked to regex.replace(value, pattern, tk_cpm_sentinel + "$0" + tk_cpm_sentinel)
        set tk_cpm_scan to _tk_scan_marked_capped(tk_cpm_marked, tk_cpm_sentinel, cap)
        if tk_cpm_scan.capped is yes then
            _tk_fail(message)
        end
        give back tk_cpm_scan.count
    end

    to _tk_is_whitespace_char(character)
        give back text.index_of(WHITESPACE_CHARS, character) is not nothing
    end

    to _tk_char_kind(character, cache)
        set tk_ck_entry to collections.get(cache, character)
        set tk_ck_cached to tk_ck_entry.value
        set tk_ck_cache to tk_ck_entry.dict
        if tk_ck_cached is not nothing then
            give back {kind: tk_ck_cached, cache: tk_ck_cache}
        end
        set tk_ck_kind to "other"
        if _tk_is_whitespace_char(character) then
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
        if code <= 32 then
            if _tk_is_whitespace_char(bytes.text([code])) then
                give back "space"
            end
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

    to _tk_ascii_base_matches(data, label)
        set tk_ab_out to []
        set tk_ab_chars to []
        set tk_ab_ci to 0
        while tk_ab_ci < 128
            append("tk_ab_chars", bytes.text([tk_ab_ci]))
            set tk_ab_ci to tk_ab_ci + 1
        end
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
            if tk_ab_advance is 1 then
                append("tk_ab_out", tk_ab_chars[data[tk_ab_i]])
            else
                append("tk_ab_out", _tk_byte_chunk(data, tk_ab_i, tk_ab_advance))
            end
            if length(tk_ab_out) > MAX_TOKENS then
                _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            set tk_ab_i to tk_ab_i + tk_ab_advance
        end
        give back tk_ab_out
    end

    to _tk_base_matches(value, label)
        set tk_bm_data to bytes.from_text(value)
        set tk_bm_is_ascii to yes
        for each tk_bm_byte in tk_bm_data
            if tk_bm_byte >= 128 then
                set tk_bm_is_ascii to no
                break
            end
        end
        if tk_bm_is_ascii then
            give back _tk_ascii_base_matches(tk_bm_data, label)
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
            if length(tk_bm_out) > MAX_TOKENS then
                _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            set tk_bm_i to tk_bm_i + tk_bm_advance
        end
        give back tk_bm_out
    end

    to _tk_is_all_whitespace(value)
        if value is "" then
            give back no
        end
        if length(value) is 1 then
            give back _tk_is_whitespace_char(value)
        end
        set tk_ws_data to bytes.from_text(value)
        set tk_ws_ascii to yes
        for each tk_ws_byte in tk_ws_data
            if tk_ws_byte >= 128 then
                set tk_ws_ascii to no
                break
            end
        end
        if tk_ws_ascii is yes then
            for each tk_ws_byte in tk_ws_data
                if tk_ws_byte > 32 then
                    give back no
                end
                if _tk_is_whitespace_char(bytes.text([tk_ws_byte])) is no then
                    give back no
                end
            end
            give back yes
        end
        set tk_ws_i to 0
        set tk_ws_len to length(value)
        while tk_ws_i < tk_ws_len
            if _tk_is_whitespace_char(text.slice(value, tk_ws_i, 1)) is no then
                give back no
            end
            set tk_ws_i to tk_ws_i + 1
        end
        give back yes
    end

    to _tk_gpt2_matches(value, label)
        set tk_gm_raw to _tk_base_matches(value, label)
        set tk_gm_out to []
        set tk_gm_carry to ""
        set tk_gm_i to 0
        while tk_gm_i < length(tk_gm_raw)
            set tk_gm_had_carry to length(tk_gm_carry) > 0
            set tk_gm_chunk to tk_gm_carry + tk_gm_raw[tk_gm_i]
            set tk_gm_carry to ""
            if tk_gm_had_carry then
                for each tk_gm_part in _tk_base_matches(tk_gm_chunk, label)
                    append("tk_gm_out", tk_gm_part)
                    if length(tk_gm_out) > MAX_TOKENS then
                        _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
                    end
                end
            else if _tk_is_all_whitespace(tk_gm_chunk) and tk_gm_i + 1 < length(tk_gm_raw) then
                set tk_gm_last to text.slice(tk_gm_chunk, length(tk_gm_chunk) - 1, 1)
                set tk_gm_prefix to text.slice(tk_gm_chunk, 0, length(tk_gm_chunk) - 1)
                if length(tk_gm_prefix) > 0 then
                    append("tk_gm_out", tk_gm_prefix)
                    if length(tk_gm_out) > MAX_TOKENS then
                        _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
                    end
                end
                if tk_gm_last is " " then
                    set tk_gm_carry to " "
                else
                    append("tk_gm_out", tk_gm_last)
                    if length(tk_gm_out) > MAX_TOKENS then
                        _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
                    end
                end
            else
                append("tk_gm_out", tk_gm_chunk)
                if length(tk_gm_out) > MAX_TOKENS then
                    _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
                end
            end
            set tk_gm_i to tk_gm_i + 1
        end
        if length(tk_gm_carry) > 0 then
            append("tk_gm_out", tk_gm_carry)
            if length(tk_gm_out) > MAX_TOKENS then
                _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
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
                        if _tk_parse_bounded_digits(tk_pn_qdigits, MAX_QUANTIFIER) > MAX_QUANTIFIER then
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
            else if tk_pn_ch is "|" then
                // Alternation inside a quantified group (a|aa)* is the classic
                // catastrophic-backtracking shape; mark the group as risky.
                if tk_pn_stack is not nothing then
                    set tk_pn_stack to {value: yes, next: tk_pn_stack.next}
                end
                set tk_pn_last_quant to no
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

    to _tk_quantifier_after(pattern, index)
        set tk_qa_n to length(pattern)
        if index >= tk_qa_n then
            give back {stop: index, found: no}
        end
        set tk_qa_ch to text.slice(pattern, index, 1)
        if tk_qa_ch is "*" or tk_qa_ch is "+" or tk_qa_ch is "?" then
            set tk_qa_end to index + 1
            if tk_qa_end < tk_qa_n then
                set tk_qa_nxt to text.slice(pattern, tk_qa_end, 1)
                if tk_qa_nxt is "?" or tk_qa_nxt is "+" then
                    set tk_qa_end to tk_qa_end + 1
                end
            end
            give back {stop: tk_qa_end, found: yes}
        end
        if tk_qa_ch is "{" then
            set tk_qa_j to index + 1
            set tk_qa_digits to no
            while tk_qa_j < tk_qa_n
                set tk_qa_cj to text.slice(pattern, tk_qa_j, 1)
                if text.index_of("0123456789", tk_qa_cj) is not nothing then
                    set tk_qa_digits to yes
                    set tk_qa_j to tk_qa_j + 1
                else if tk_qa_cj is "," then
                    set tk_qa_j to tk_qa_j + 1
                else
                    break
                end
            end
            if tk_qa_digits is yes and tk_qa_j < tk_qa_n then
                if text.slice(pattern, tk_qa_j, 1) is "}" then
                    set tk_qa_end to tk_qa_j + 1
                    if tk_qa_end < tk_qa_n then
                        set tk_qa_nxt to text.slice(pattern, tk_qa_end, 1)
                        if tk_qa_nxt is "?" or tk_qa_nxt is "+" then
                            set tk_qa_end to tk_qa_end + 1
                        end
                    end
                    give back {stop: tk_qa_end, found: yes}
                end
            end
            give back {stop: index, found: no}
        end
        give back {stop: index, found: no}
    end

    to _tk_hex_digit_value(ch)
        set tk_hdv_lower to text.index_of("0123456789abcdef", ch)
        if tk_hdv_lower is not nothing then
            give back tk_hdv_lower
        end
        set tk_hdv_upper to text.index_of("ABCDEF", ch)
        if tk_hdv_upper is not nothing then
            give back tk_hdv_upper + 10
        end
        give back -1
    end

    to _tk_parse_fixed_hex(text_value, start, count)
        set tk_pfh_value to 0
        set tk_pfh_i to 0
        while tk_pfh_i < count
            set tk_pfh_ch to text.slice(text_value, start + tk_pfh_i, 1)
            set tk_pfh_d to _tk_hex_digit_value(tk_pfh_ch)
            if tk_pfh_d < 0 then
                give back {ok: no, value: 0}
            end
            set tk_pfh_value to tk_pfh_value * 16 + tk_pfh_d
            set tk_pfh_i to tk_pfh_i + 1
        end
        give back {ok: yes, value: tk_pfh_value}
    end

    to _tk_esc_literal_char(code)
        if code is "r" then
            give back "\r"
        end
        if code is "n" then
            give back "\n"
        end
        if code is "t" then
            give back "\t"
        end
        if code is "v" then
            give back "\u000b"
        end
        if code is "f" then
            give back "\u000c"
        end
        if code is "0" then
            give back "\u0000"
        end
        if code is "a" then
            give back "\u0007"
        end
        if code is "e" then
            give back "\u001b"
        end
        if length(code) is 1 then
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", code) is nothing then
                give back code
            end
        end
        give back nothing
    end

    to _tk_esc_matches_literal(code, ch)
        if code is "s" then
            give back text.index_of(WHITESPACE_CHARS, ch) is not nothing
        end
        if code is "S" then
            give back text.index_of(WHITESPACE_CHARS, ch) is nothing
        end
        if code is "d" then
            give back text.index_of("0123456789", ch) is not nothing
        end
        if code is "D" then
            give back text.index_of("0123456789", ch) is nothing
        end
        if code is "w" then
            give back regex.is_match(ch, "\\w")
        end
        if code is "W" then
            give back regex.is_match(ch, "\\w") is no
        end
        if code is "pL" then
            give back regex.is_match(ch, "\\pL")
        end
        if code is "PL" then
            give back regex.is_match(ch, "\\pL") is no
        end
        if code is "pN" then
            give back regex.is_match(ch, "\\pN")
        end
        if code is "PN" then
            give back regex.is_match(ch, "\\pN") is no
        end
        // Unknown escape classes may match anything, so assume they overlap.
        give back yes
    end

    to _tk_sig_overlaps(a, b)
        if a is b then
            give back yes
        end
        if a is "any" or b is "any" then
            give back yes
        end
        if a is "group" or b is "group" then
            give back yes
        end
        if a is "class" or b is "class" then
            give back yes
        end
        set tk_so_a_lit to text.slice(a, 0, 4) is "lit:"
        set tk_so_b_lit to text.slice(b, 0, 4) is "lit:"
        if tk_so_a_lit is yes and tk_so_b_lit is yes then
            give back no
        end
        set tk_so_a_esc to text.slice(a, 0, 4) is "esc:"
        set tk_so_b_esc to text.slice(b, 0, 4) is "esc:"
        if tk_so_a_esc is yes and tk_so_b_esc is yes then
            set tk_so_a_code to text.slice(a, 4, length(a) - 4)
            set tk_so_b_code to text.slice(b, 4, length(b) - 4)
            set tk_so_a_char to _tk_esc_literal_char(tk_so_a_code)
            set tk_so_b_char to _tk_esc_literal_char(tk_so_b_code)
            if tk_so_a_char is not nothing and tk_so_b_char is not nothing then
                give back tk_so_a_char is tk_so_b_char
            end
            if tk_so_a_char is not nothing then
                give back _tk_esc_matches_literal(tk_so_b_code, tk_so_a_char)
            end
            if tk_so_b_char is not nothing then
                give back _tk_esc_matches_literal(tk_so_a_code, tk_so_b_char)
            end
            // Escape classes (\w, \d, \s, \pL, \p{...}) can overlap or be
            // unknown to this validator. Treat them as overlapping so unsafe
            // sequential quantifiers fail closed instead of reaching the
            // regex engine with a catastrophic backtracking shape.
            give back yes
        end
        if tk_so_a_lit is yes and tk_so_b_esc is yes then
            set tk_so_lit to text.slice(a, 4, length(a) - 4)
            set tk_so_code to text.slice(b, 4, length(b) - 4)
        else if tk_so_b_lit is yes and tk_so_a_esc is yes then
            set tk_so_lit to text.slice(b, 4, length(b) - 4)
            set tk_so_code to text.slice(a, 4, length(a) - 4)
        else
            give back no
        end
        set tk_so_char to _tk_esc_literal_char(tk_so_code)
        if tk_so_char is not nothing then
            give back tk_so_char is tk_so_lit
        end
        // Unknown escape classes fail closed as overlapping.
        give back _tk_esc_matches_literal(tk_so_code, tk_so_lit)
    end

    to _tk_sig_list_overlaps(items, sig)
        for each tk_slo_item in items
            if _tk_sig_overlaps(tk_slo_item, sig) is yes then
                give back yes
            end
        end
        give back no
    end

    to _tk_pattern_sequence_risk(pattern)
        set tk_sq_stack to {items: [], next: nothing, last: no}
        set tk_sq_i to 0
        set tk_sq_n to length(pattern)
        while tk_sq_i < tk_sq_n
            set tk_sq_ch to text.slice(pattern, tk_sq_i, 1)
            if tk_sq_ch is "|" then
                set tk_sq_stack.items to []
                set tk_sq_stack.last to no
                set tk_sq_i to tk_sq_i + 1
            else if tk_sq_ch is "(" then
                set tk_sq_nexti to tk_sq_i + 1
                if tk_sq_i + 2 < tk_sq_n then
                    if text.slice(pattern, tk_sq_i + 1, 1) is "?" and text.slice(pattern, tk_sq_i + 2, 1) is ":" then
                        set tk_sq_nexti to tk_sq_i + 3
                    end
                end
                set tk_sq_stack to {items: [], next: tk_sq_stack, last: no}
                set tk_sq_i to tk_sq_nexti
            else if tk_sq_ch is ")" then
                set tk_sq_inner to tk_sq_stack.items
                set tk_sq_i to tk_sq_i + 1
                if tk_sq_stack.next is not nothing then
                    set tk_sq_stack to tk_sq_stack.next
                    set tk_sq_q to _tk_quantifier_after(pattern, tk_sq_i)
                    if tk_sq_q.found is yes then
                        set tk_sq_i to tk_sq_q.stop
                        if _tk_sig_list_overlaps(tk_sq_stack.items, "group") is yes then
                            give back yes
                        end
                        set tk_sq_list to tk_sq_stack.items
                        append("tk_sq_list", "group")
                        set tk_sq_stack.items to tk_sq_list
                        set tk_sq_stack.last to yes
                    else
                        for each tk_sq_sig in tk_sq_inner
                            if _tk_sig_list_overlaps(tk_sq_stack.items, tk_sq_sig) is yes then
                                give back yes
                            end
                            set tk_sq_list to tk_sq_stack.items
                            append("tk_sq_list", tk_sq_sig)
                            set tk_sq_stack.items to tk_sq_list
                        end
                        // An unquantified group still consumes a suffix atom
                        // after an earlier quantified atom.
                        if length(tk_sq_inner) > 0 then
                            set tk_sq_stack.last to yes
                        else
                            set tk_sq_stack.last to no
                        end
                    end
                end
            else if tk_sq_ch is "[" then
                set tk_sq_j to tk_sq_i + 1
                set tk_sq_closed to no
                if tk_sq_j < tk_sq_n then
                    if text.slice(pattern, tk_sq_j, 1) is "^" then
                        set tk_sq_j to tk_sq_j + 1
                    end
                end
                if tk_sq_j < tk_sq_n then
                    if text.slice(pattern, tk_sq_j, 1) is "]" then
                        set tk_sq_j to tk_sq_j + 1
                    end
                end
                while tk_sq_j < tk_sq_n
                    set tk_sq_cj to text.slice(pattern, tk_sq_j, 1)
                    if tk_sq_cj is "\\" then
                        set tk_sq_j to tk_sq_j + 2
                    else if tk_sq_cj is "]" then
                        set tk_sq_closed to yes
                        set tk_sq_j to tk_sq_j + 1
                        break
                    else
                        set tk_sq_j to tk_sq_j + 1
                    end
                end
                set tk_sq_i to tk_sq_j
                if tk_sq_closed is yes then
                    set tk_sq_q to _tk_quantifier_after(pattern, tk_sq_i)
                    if tk_sq_q.found is yes then
                        set tk_sq_i to tk_sq_q.stop
                        if _tk_sig_list_overlaps(tk_sq_stack.items, "class") is yes then
                            give back yes
                        end
                        set tk_sq_list to tk_sq_stack.items
                        append("tk_sq_list", "class")
                        set tk_sq_stack.items to tk_sq_list
                        set tk_sq_stack.last to yes
                    else
                        if tk_sq_stack.last is yes and _tk_sig_list_overlaps(tk_sq_stack.items, "class") is yes then
                            give back yes
                        end
                        set tk_sq_stack.last to no
                    end
                end
            else if tk_sq_ch is "\\" then
                if tk_sq_i + 1 >= tk_sq_n then
                    set tk_sq_i to tk_sq_i + 1
                else
                    set tk_sq_esc to text.slice(pattern, tk_sq_i + 1, 1)
                    set tk_sq_j to tk_sq_i + 2
                    set tk_sq_hex_digits to 0
                    if tk_sq_esc is "x" then
                        set tk_sq_hex_digits to 2
                    else if tk_sq_esc is "u" then
                        set tk_sq_hex_digits to 4
                    else if tk_sq_esc is "U" then
                        set tk_sq_hex_digits to 8
                    end
                    if tk_sq_hex_digits > 0 then
                        set tk_sq_hex to _tk_parse_fixed_hex(pattern, tk_sq_j, tk_sq_hex_digits)
                        if tk_sq_hex.ok is yes and tk_sq_hex.value <= 1114111 and (tk_sq_hex.value < 55296 or tk_sq_hex.value > 57343) then
                            set tk_sq_j to tk_sq_j + tk_sq_hex_digits
                            set tk_sq_sig to "lit:" + _tk_utf8_from_codepoint(tk_sq_hex.value)
                        else
                            set tk_sq_sig to "esc:" + tk_sq_esc
                        end
                    else
                        if tk_sq_esc is "p" or tk_sq_esc is "P" then
                            if tk_sq_j < tk_sq_n then
                                set tk_sq_afterp to text.slice(pattern, tk_sq_j, 1)
                                if tk_sq_afterp is "{" then
                                    set tk_sq_j to tk_sq_j + 1
                                    while tk_sq_j < tk_sq_n
                                        set tk_sq_pc to text.slice(pattern, tk_sq_j, 1)
                                        set tk_sq_j to tk_sq_j + 1
                                        if tk_sq_pc is "}" then
                                            break
                                        end
                                    end
                                    set tk_sq_esc to tk_sq_esc + "{}"
                                else
                                    set tk_sq_j to tk_sq_j + 1
                                    set tk_sq_esc to tk_sq_esc + tk_sq_afterp
                                end
                            end
                        end
                        set tk_sq_sig to "esc:" + tk_sq_esc
                    end
                    set tk_sq_i to tk_sq_j
                    set tk_sq_q to _tk_quantifier_after(pattern, tk_sq_i)
                    if tk_sq_q.found is yes then
                        set tk_sq_i to tk_sq_q.stop
                        if _tk_sig_list_overlaps(tk_sq_stack.items, tk_sq_sig) is yes then
                            give back yes
                        end
                        set tk_sq_list to tk_sq_stack.items
                        append("tk_sq_list", tk_sq_sig)
                        set tk_sq_stack.items to tk_sq_list
                        set tk_sq_stack.last to yes
                    else
                        if tk_sq_stack.last is yes and _tk_sig_list_overlaps(tk_sq_stack.items, tk_sq_sig) is yes then
                            give back yes
                        end
                        set tk_sq_stack.last to no
                    end
                end
            else
                set tk_sq_sig to "lit:" + tk_sq_ch
                if tk_sq_ch is "." then
                    set tk_sq_sig to "any"
                end
                set tk_sq_i to tk_sq_i + 1
                set tk_sq_q to _tk_quantifier_after(pattern, tk_sq_i)
                if tk_sq_q.found is yes then
                    set tk_sq_i to tk_sq_q.stop
                    if _tk_sig_list_overlaps(tk_sq_stack.items, tk_sq_sig) is yes then
                        give back yes
                    end
                    set tk_sq_list to tk_sq_stack.items
                    append("tk_sq_list", tk_sq_sig)
                    set tk_sq_stack.items to tk_sq_list
                    set tk_sq_stack.last to yes
                else
                    if tk_sq_stack.last is yes and _tk_sig_list_overlaps(tk_sq_stack.items, tk_sq_sig) is yes then
                        give back yes
                    end
                    set tk_sq_stack.last to no
                end
            end
        end
        give back no
    end

    to _tk_pattern_risk(pattern)
        set tk_pr_in_class to no
        set tk_pr_escaped to no
        set tk_pr_quantifiers to 0
        set tk_pr_i to 0
        set tk_pr_len to length(pattern)
        while tk_pr_i < tk_pr_len
            set tk_pr_ch to text.slice(pattern, tk_pr_i, 1)
            if tk_pr_escaped is yes then
                // Allowlist: reject every numeric backreference, named
                // backreference, subroutine call, and unknown alphabetic
                // escape. Only literal non-alphanumeric escapes and a small
                // documented set of character classes/anchors are accepted.
                if tk_pr_ch is "0" or tk_pr_ch is "1" or tk_pr_ch is "2" or tk_pr_ch is "3" or tk_pr_ch is "4" or tk_pr_ch is "5" or tk_pr_ch is "6" or tk_pr_ch is "7" or tk_pr_ch is "8" or tk_pr_ch is "9" or tk_pr_ch is "g" or tk_pr_ch is "k" then
                    give back "backreference"
                end
                if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", tk_pr_ch) is not nothing then
                    if text.index_of("sSdDwWpPbBAzZrntvfaeuxUX", tk_pr_ch) is nothing then
                        give back "unsupported escape"
                    end
                end
                if tk_pr_ch is "A" and tk_pr_i is not 1 then
                    give back "anchor"
                end
                if (tk_pr_ch is "z" or tk_pr_ch is "Z") and tk_pr_i is not tk_pr_len - 1 then
                    give back "anchor"
                end
                set tk_pr_escaped to no
            else if tk_pr_in_class is yes then
                if tk_pr_ch is "]" then
                    set tk_pr_in_class to no
                end
            else if tk_pr_ch is "\\" then
                set tk_pr_escaped to yes
            else if tk_pr_ch is "[" then
                set tk_pr_in_class to yes
            else if tk_pr_ch is "(" then
                if tk_pr_i + 1 < tk_pr_len then
                    if text.slice(pattern, tk_pr_i + 1, 1) is "?" then
                        if tk_pr_i + 2 >= tk_pr_len then
                            give back "lookaround"
                        end
                        if text.slice(pattern, tk_pr_i + 2, 1) is not ":" then
                            give back "lookaround"
                        end
                    end
                end
            else if tk_pr_ch is "^" then
                if tk_pr_i is not 0 then
                    give back "anchor"
                end
            else if tk_pr_ch is "$" then
                if tk_pr_i is not tk_pr_len - 1 then
                    give back "anchor"
                end
                // End anchors remain rejected directly after a quantifier so
                // risky quantified-suffix shapes such as a+$ fail closed.
                if tk_pr_i > 0 then
                    set tk_pr_end_prev to text.slice(pattern, tk_pr_i - 1, 1)
                    if tk_pr_end_prev is "+" or tk_pr_end_prev is "*" or tk_pr_end_prev is "?" or tk_pr_end_prev is "}" then
                        give back "anchor"
                    end
                end
            else if tk_pr_ch is "*" or tk_pr_ch is "+" or tk_pr_ch is "{" then
                set tk_pr_quantifiers to tk_pr_quantifiers + 1
            else if tk_pr_ch is "?" then
                set tk_pr_prev to ""
                if tk_pr_i > 0 then
                    set tk_pr_prev to text.slice(pattern, tk_pr_i - 1, 1)
                end
                if tk_pr_prev is not "(" then
                    set tk_pr_quantifiers to tk_pr_quantifiers + 1
                end
            end
            if tk_pr_quantifiers > MAX_PATTERN_QUANTIFIERS then
                give back "quantifiers"
            end
            set tk_pr_i to tk_pr_i + 1
        end
        give back ""
    end

    to _tk_pattern_literal_escape(pattern, code, index)
        // index is the position immediately after the escape letter.
        set tk_ple_n to length(pattern)
        set tk_ple_next to index
        if code is "x" or code is "u" or code is "U" then
            set tk_ple_count to 2
            if code is "u" then
                set tk_ple_count to 4
            else if code is "U" then
                set tk_ple_count to 8
            end
            set tk_ple_hex to _tk_parse_fixed_hex(pattern, index, tk_ple_count)
            if tk_ple_hex.ok is yes and tk_ple_hex.value <= 1114111 and (tk_ple_hex.value < 55296 or tk_ple_hex.value > 57343) then
                give back {kind: "literal", text: _tk_utf8_from_codepoint(tk_ple_hex.value), next: index + tk_ple_count}
            end
            give back {kind: "opaque", text: "", next: index + tk_ple_count}
        end
        if code is "p" or code is "P" then
            set tk_ple_j to index
            if tk_ple_j < tk_ple_n then
                if text.slice(pattern, tk_ple_j, 1) is "{" then
                    set tk_ple_j to tk_ple_j + 1
                    while tk_ple_j < tk_ple_n
                        if text.slice(pattern, tk_ple_j, 1) is "}" then
                            set tk_ple_j to tk_ple_j + 1
                            break
                        end
                        set tk_ple_j to tk_ple_j + 1
                    end
                    give back {kind: "opaque", text: "", next: tk_ple_j}
                end
                give back {kind: "opaque", text: "", next: tk_ple_j + 1}
            end
            give back {kind: "opaque", text: "", next: tk_ple_j}
        end
        if code is "b" or code is "B" or code is "A" or code is "z" or code is "Z" then
            give back {kind: "anchor", text: "", next: tk_ple_next}
        end
        set tk_ple_char to _tk_esc_literal_char(code)
        if tk_ple_char is not nothing then
            give back {kind: "literal", text: tk_ple_char, next: tk_ple_next}
        end
        give back {kind: "opaque", text: "", next: tk_ple_next}
    end

    to _tk_alt_branch_ambiguous(branches, head, unknown)
        if unknown is yes then
            give back no
        end
        for each tk_aba_item in branches
            if tk_aba_item.unknown is no then
                if text.starts_with(tk_aba_item.head, head) or text.starts_with(head, tk_aba_item.head) then
                    give back yes
                end
            end
        end
        give back no
    end

    to _tk_alt_frame_add(frame, kind, text_value)
        if kind is "opaque" then
            if frame.started is no then
                give back {branches: frame.branches, head: "", unknown: yes, started: yes, next: frame.next}
            end
            give back frame
        end
        if kind is "literal" then
            if frame.unknown is no then
                give back {branches: frame.branches, head: frame.head + text_value, unknown: no, started: yes, next: frame.next}
            end
            give back frame
        end
        give back frame
    end

    to _tk_pattern_alternation_risk(pattern)
        set tk_pa_stack to {branches: [], head: "", unknown: no, started: no, next: nothing}
        set tk_pa_i to 0
        set tk_pa_n to length(pattern)
        while tk_pa_i < tk_pa_n
            set tk_pa_ch to text.slice(pattern, tk_pa_i, 1)
            if tk_pa_ch is "\\" then
                set tk_pa_i to tk_pa_i + 1
                if tk_pa_i < tk_pa_n then
                    set tk_pa_code to text.slice(pattern, tk_pa_i, 1)
                    set tk_pa_i to tk_pa_i + 1
                    set tk_pa_esc to _tk_pattern_literal_escape(pattern, tk_pa_code, tk_pa_i)
                    set tk_pa_i to tk_pa_esc.next
                    if tk_pa_esc.kind is not "anchor" then
                        set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, tk_pa_esc.kind, tk_pa_esc.text)
                        set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                        if tk_pa_q.found is yes then
                            set tk_pa_i to tk_pa_q.stop
                        end
                    end
                end
            else if tk_pa_ch is "[" then
                set tk_pa_j to tk_pa_i + 1
                if tk_pa_j < tk_pa_n then
                    if text.slice(pattern, tk_pa_j, 1) is "^" then
                        set tk_pa_j to tk_pa_j + 1
                    end
                end
                if tk_pa_j < tk_pa_n then
                    if text.slice(pattern, tk_pa_j, 1) is "]" then
                        set tk_pa_j to tk_pa_j + 1
                    end
                end
                while tk_pa_j < tk_pa_n
                    set tk_pa_cj to text.slice(pattern, tk_pa_j, 1)
                    if tk_pa_cj is "\\" then
                        set tk_pa_j to tk_pa_j + 2
                    else if tk_pa_cj is "]" then
                        set tk_pa_j to tk_pa_j + 1
                        break
                    else
                        set tk_pa_j to tk_pa_j + 1
                    end
                end
                set tk_pa_i to tk_pa_j
                set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "opaque", "")
                set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                if tk_pa_q.found is yes then
                    set tk_pa_i to tk_pa_q.stop
                end
            else if tk_pa_ch is "(" then
                set tk_pa_nexti to tk_pa_i + 1
                if tk_pa_i + 2 < tk_pa_n then
                    if text.slice(pattern, tk_pa_i + 1, 1) is "?" and text.slice(pattern, tk_pa_i + 2, 1) is ":" then
                        set tk_pa_nexti to tk_pa_i + 3
                    end
                end
                set tk_pa_stack to {branches: [], head: "", unknown: no, started: no, next: tk_pa_stack}
                set tk_pa_i to tk_pa_nexti
            else if tk_pa_ch is ")" then
                set tk_pa_closed to tk_pa_stack
                if tk_pa_closed.next is not nothing then
                    if _tk_alt_branch_ambiguous(tk_pa_closed.branches, tk_pa_closed.head, tk_pa_closed.unknown) is yes then
                        give back yes
                    end
                    set tk_pa_stack to tk_pa_closed.next
                    set tk_pa_rep_unknown to no
                    set tk_pa_rep_head to tk_pa_closed.head
                    if length(tk_pa_closed.branches) > 0 then
                        set tk_pa_rep_unknown to yes
                        set tk_pa_rep_head to ""
                    else if tk_pa_closed.unknown is yes then
                        set tk_pa_rep_unknown to yes
                        set tk_pa_rep_head to ""
                    end
                    if tk_pa_rep_unknown is yes then
                        set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "opaque", "")
                    else
                        set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "literal", tk_pa_rep_head)
                    end
                    set tk_pa_i to tk_pa_i + 1
                    set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                    if tk_pa_q.found is yes then
                        set tk_pa_i to tk_pa_q.stop
                    end
                else
                    set tk_pa_i to tk_pa_i + 1
                end
            else if tk_pa_ch is "|" then
                set tk_pa_top to tk_pa_stack
                if _tk_alt_branch_ambiguous(tk_pa_top.branches, tk_pa_top.head, tk_pa_top.unknown) is yes then
                    give back yes
                end
                set tk_pa_newbranches to tk_pa_top.branches
                append("tk_pa_newbranches", {head: tk_pa_top.head, unknown: tk_pa_top.unknown})
                set tk_pa_stack to {branches: tk_pa_newbranches, head: "", unknown: no, started: no, next: tk_pa_top.next}
                set tk_pa_i to tk_pa_i + 1
            else if tk_pa_ch is "." then
                set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "opaque", "")
                set tk_pa_i to tk_pa_i + 1
                set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                if tk_pa_q.found is yes then
                    set tk_pa_i to tk_pa_q.stop
                end
            else if tk_pa_ch is "^" or tk_pa_ch is "$" then
                set tk_pa_i to tk_pa_i + 1
            else
                set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "literal", tk_pa_ch)
                set tk_pa_i to tk_pa_i + 1
                set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                if tk_pa_q.found is yes then
                    set tk_pa_i to tk_pa_q.stop
                end
            end
        end
        while tk_pa_stack is not nothing
            if _tk_alt_branch_ambiguous(tk_pa_stack.branches, tk_pa_stack.head, tk_pa_stack.unknown) is yes then
                give back yes
            end
            set tk_pa_stack to tk_pa_stack.next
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
        set tk_vp_risk to _tk_pattern_risk(pattern)
        if tk_vp_risk is "anchor" then
            _tk_fail("split pattern anchors are only supported at the start")
        end
        if tk_vp_risk is not "" then
            _tk_fail("split pattern contains unsupported or unsafe constructs")
        end
        if _tk_pattern_is_nested(pattern) is yes then
            _tk_fail("split pattern is too complex (nested or excessive quantifiers)")
        end
        if _tk_pattern_sequence_risk(pattern) is yes then
            _tk_fail("split pattern contains unsafe sequential overlapping quantifiers")
        end
        if _tk_pattern_alternation_risk(pattern) is yes then
            _tk_fail("split pattern contains ambiguous alternation")
        end
        try
            regex.match("", pattern)
        catch problem
            _tk_fail("invalid split pattern")
        end
        give back nothing
    end

    to _tk_quantifier_followed_by_atom(pattern, next_index)
        set tk_qfa_j to next_index
        set tk_qfa_n to length(pattern)
        while tk_qfa_j < tk_qfa_n
            set tk_qfa_ch to text.slice(pattern, tk_qfa_j, 1)
            if tk_qfa_ch is "?" or tk_qfa_ch is "+" then
                set tk_qfa_j to tk_qfa_j + 1
            else
                break
            end
        end
        if tk_qfa_j >= tk_qfa_n then
            give back no
        end
        set tk_qfa_ch to text.slice(pattern, tk_qfa_j, 1)
        if tk_qfa_ch is "|" then
            give back no
        end
        // A closing group is not safe by itself: the group may be followed by
        // a consuming suffix such as (?:a+)[^a]. Treat it as a suffix atom so
        // the long-input guard fails closed.
        give back yes
    end

    to _tk_pattern_risky(pattern)
        if pattern is DEFAULT_PATTERN or pattern is BASE_PATTERN then
            give back no
        end
        set tk_prs_in_class to no
        set tk_prs_escaped to no
        set tk_prs_i to 0
        set tk_prs_n to length(pattern)
        while tk_prs_i < tk_prs_n
            set tk_prs_ch to text.slice(pattern, tk_prs_i, 1)
            if tk_prs_escaped then
                set tk_prs_escaped to no
            else if tk_prs_in_class then
                if tk_prs_ch is "]" then
                    set tk_prs_in_class to no
                end
            else if tk_prs_ch is "\\" then
                set tk_prs_escaped to yes
            else if tk_prs_ch is "[" then
                set tk_prs_in_class to yes
            else if tk_prs_ch is "+" or tk_prs_ch is "*" then
                if _tk_quantifier_followed_by_atom(pattern, tk_prs_i + 1) then
                    give back yes
                end
            else if tk_prs_ch is "{" then
                set tk_prs_j to tk_prs_i + 1
                set tk_prs_saw_comma to no
                set tk_prs_min_digits to ""
                set tk_prs_max_digits to ""
                set tk_prs_valid to no
                while tk_prs_j < tk_prs_n
                    set tk_prs_cj to text.slice(pattern, tk_prs_j, 1)
                    if tk_prs_cj is "}" then
                        set tk_prs_valid to yes
                        break
                    end
                    if text.index_of("0123456789", tk_prs_cj) is not nothing then
                        if tk_prs_saw_comma is yes then
                            set tk_prs_max_digits to tk_prs_max_digits + tk_prs_cj
                        else
                            set tk_prs_min_digits to tk_prs_min_digits + tk_prs_cj
                        end
                    else if tk_prs_cj is "," and tk_prs_saw_comma is no then
                        set tk_prs_saw_comma to yes
                    else
                        set tk_prs_valid to no
                        break
                    end
                    set tk_prs_j to tk_prs_j + 1
                end
                if tk_prs_valid is yes and length(tk_prs_min_digits) > 0 then
                    // Bounded quantifiers are just as dangerous as unbounded
                    // ones when a large exact/upper bound is followed by a
                    // consuming suffix (a{10000}[^a]) or applied to long input.
                    if tk_prs_saw_comma is no or length(tk_prs_max_digits) > 0 then
                        set tk_prs_bound to _tk_parse_bounded_digits(tk_prs_min_digits, MAX_QUANTIFIER)
                        if length(tk_prs_max_digits) > 0 then
                            set tk_prs_bound to _tk_parse_bounded_digits(tk_prs_max_digits, MAX_QUANTIFIER)
                        end
                        if tk_prs_bound > MAX_RISKY_PATTERN_INPUT then
                            give back yes
                        end
                    end
                    if _tk_quantifier_followed_by_atom(pattern, tk_prs_j + 1) then
                        give back yes
                    end
                end
            end
            set tk_prs_i to tk_prs_i + 1
        end
        give back no
    end

    to _tk_guard_pattern_input(value, pattern)
        if length(value) > MAX_RISKY_PATTERN_INPUT and _tk_pattern_risky(pattern) then
            _tk_fail("split pattern with unbounded quantifiers exceeds the safe input length of " + to_text(MAX_RISKY_PATTERN_INPUT))
        end
        give back nothing
    end

    to _tk_join_pattern_list(patterns, label)
        if length(patterns) > MAX_PATTERN_LIST_ENTRIES then
            _tk_fail(label + " exceeds the maximum of " + to_text(MAX_PATTERN_LIST_ENTRIES) + " entries")
        end
        set tk_jp_parts to []
        set tk_jp_empty to 0
        set tk_jp_total to 0
        for each tk_jp_item in patterns
            set tk_jp_text to _tk_text(tk_jp_item, label)
            if length(tk_jp_text) > MAX_PATTERN_LENGTH then
                _tk_fail(label + " exceeds the maximum length of " + to_text(MAX_PATTERN_LENGTH))
            end
            if length(tk_jp_text) is 0 then
                set tk_jp_empty to tk_jp_empty + 1
            else
                set tk_jp_wrapped to "(?:" + tk_jp_text + ")"
                set tk_jp_total to tk_jp_total + length(tk_jp_wrapped)
                if tk_jp_total > MAX_PATTERN_LENGTH then
                    _tk_fail(label + " exceeds the maximum length of " + to_text(MAX_PATTERN_LENGTH))
                end
                append("tk_jp_parts", tk_jp_wrapped)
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
        _tk_options_check(options, "split_pattern options", ["pattern", "split_pattern", "token_pattern", "mode", "by"], no)
        set tk_sp_pattern to pattern
        if tk_sp_pattern is nothing then
            set tk_sp_pattern to DEFAULT_PATTERN
            if is_record(options) then
                set tk_sp_aliases to ["pattern", "split_pattern", "token_pattern"]
                for each tk_sp_alias in tk_sp_aliases
                    if tk_sp_alias is in keys(options) then
                        set tk_sp_option_pattern to collections.field(options, tk_sp_alias)
                        if tk_sp_option_pattern is nothing then
                            set tk_sp_pattern to DEFAULT_PATTERN
                        else if is_text(tk_sp_option_pattern) then
                            set tk_sp_pattern to tk_sp_option_pattern
                        else if is_list(tk_sp_option_pattern) then
                            set tk_sp_pattern to tk_sp_option_pattern
                        else
                            _tk_fail(tk_sp_alias + " must be text, a list of text, or nothing")
                        end
                        break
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
            give back _tk_limit_tokens(_tk_chars(tk_sp_text, "split_pattern result"), "split_pattern result")
        end
        if tk_sp_is_default then
            if tk_sp_mode is "split" then
                set tk_sp_split_cap_message to "split_pattern result exceeds the maximum token budget of " + to_text(MAX_TOKENS)
                _tk_count_pattern_matches_capped(tk_sp_text, BASE_PATTERN, MAX_TOKENS, tk_sp_split_cap_message)
                set tk_sp_split_result to regex.split(tk_sp_text, BASE_PATTERN)
                _tk_limit_tokens(tk_sp_split_result, "split_pattern result")
                give back _tk_trim_edges(tk_sp_split_result)
            end
            give back _tk_limit_tokens(_tk_gpt2_matches(tk_sp_text, "split_pattern result"), "split_pattern result")
        end
        if tk_sp_mode is "split" then
            set tk_sp_custom_cap_message to "split_pattern result exceeds the maximum token budget of " + to_text(MAX_TOKENS)
            _tk_count_pattern_matches_capped(tk_sp_text, tk_sp_pattern, MAX_TOKENS, tk_sp_custom_cap_message)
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
            give back _tk_limit_tokens(_tk_chars(value, "token pieces"), "token pieces")
        end
        if tk_pc_pattern is DEFAULT_PATTERN or tk_pc_pattern is BASE_PATTERN then
            give back _tk_limit_tokens(_tk_gpt2_matches(value, "token pieces"), "token pieces")
        end
        give back _tk_limit_tokens(_tk_find_matches(value, tk_pc_pattern), "token pieces")
    end

    to _tk_piece_symbols(piece, byte_level, sentinels)
        set tk_ps_out to []
        if byte_level then
            set tk_ps_data to bytes.from_text(piece)
            if length(tk_ps_data) > MAX_PIECE_SYMBOLS then
                _tk_fail("token piece exceeds the maximum symbol budget of " + to_text(MAX_PIECE_SYMBOLS))
            end
            set tk_ps_i to 0
            while tk_ps_i < length(tk_ps_data)
                append("tk_ps_out", sentinels[tk_ps_data[tk_ps_i]])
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
            if length(tk_ps_data) > MAX_PIECE_SYMBOLS then
                _tk_fail("token piece exceeds the maximum symbol budget of " + to_text(MAX_PIECE_SYMBOLS))
            end
            if length(piece) > MAX_PIECE_SYMBOLS then
                _tk_fail("token piece exceeds the maximum symbol budget of " + to_text(MAX_PIECE_SYMBOLS))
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
        if length(tk_ps_out) > MAX_PIECE_SYMBOLS then
            _tk_fail("token piece exceeds the maximum symbol budget of " + to_text(MAX_PIECE_SYMBOLS))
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
        give back {rank: a.rank, left: a.left, key: a.key, npl: _tk_heap_npl(tk_hm_right) + 1, lc: tk_hm_left, rc: tk_hm_right}
    end

    to _tk_heap_push(heap, rank, left, key)
        give back _tk_heap_merge(heap, {rank: rank, left: left, key: key, npl: 1, lc: nothing, rc: nothing})
    end

    to _tk_heap_pop(heap)
        give back {heap: _tk_heap_merge(heap.lc, heap.rc), entry: heap}
    end

    to _tk_merge_symbols(symbols, ranks)
        set tk_ms_len to length(symbols)
        if tk_ms_len > MAX_PIECE_SYMBOLS then
            _tk_fail("token piece exceeds the maximum symbol budget of " + to_text(MAX_PIECE_SYMBOLS))
        end
        if tk_ms_len <= 1 then
            give back symbols
        end
        set tk_ms_limit to tk_ms_len - 1
        set tk_ms_pushes to 0
        set tk_ms_steps to 0
        set tk_ms_work to 0
        set tk_ms_work_budget to MAX_MERGE_WORK_CHARS
        set tk_ms_push_budget to tk_ms_len * 3 + 1024
        if tk_ms_push_budget > MAX_MERGE_HEAP_NODES then
            set tk_ms_push_budget to MAX_MERGE_HEAP_NODES
        end
        set tk_ms_step_budget to tk_ms_len * 3 + 1024
        if tk_ms_step_budget > MAX_MERGE_STEPS then
            set tk_ms_step_budget to MAX_MERGE_STEPS
        end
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
            set tk_ms_work to tk_ms_work + length(tk_ms_left_state.value) + length(tk_ms_right_state.value) + 1
            if tk_ms_work > tk_ms_work_budget then
                _tk_fail("merge text exceeded the maximum cumulative character budget of " + to_text(tk_ms_work_budget))
            end
            set tk_ms_key to _tk_pair_key(tk_ms_left_state.value, tk_ms_right_state.value)
            set tk_ms_rank to _tk_lookup(ranks, tk_ms_key)
            if tk_ms_rank is not nothing then
                set tk_ms_pushes to tk_ms_pushes + 1
                if tk_ms_pushes > tk_ms_push_budget then
                    _tk_fail("merge heap exceeded the maximum growth budget")
                end
                set tk_ms_heap to _tk_heap_push(tk_ms_heap, tk_ms_rank, tk_ms_i, tk_ms_key)
            end
            set tk_ms_i to tk_ms_i + 1
        end
        while tk_ms_heap is not nothing
            set tk_ms_steps to tk_ms_steps + 1
            if tk_ms_steps > tk_ms_step_budget then
                _tk_fail("merge processing exceeded the maximum step budget")
            end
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
                        set tk_ms_work to tk_ms_work + length(tk_ms_left_state.value) + length(tk_ms_right_state.value) + 1
                        if tk_ms_work > tk_ms_work_budget then
                            _tk_fail("merge text exceeded the maximum cumulative character budget of " + to_text(tk_ms_work_budget))
                        end
                        set tk_ms_current_key to _tk_pair_key(tk_ms_left_state.value, tk_ms_right_state.value)
                        set tk_ms_current_rank to _tk_lookup(ranks, tk_ms_current_key)
                        if tk_ms_current_rank is not nothing and tk_ms_current_rank is tk_ms_entry.rank and tk_ms_entry.key is tk_ms_current_key then
                            set tk_ms_merged_value to tk_ms_left_state.value + tk_ms_right_state.value
                            set tk_ms_work to tk_ms_work + length(tk_ms_merged_value)
                            if tk_ms_work > tk_ms_work_budget then
                                _tk_fail("merge text exceeded the maximum cumulative character budget of " + to_text(tk_ms_work_budget))
                            end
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
                                set tk_ms_work to tk_ms_work + length(tk_ms_before_state.value) + length(tk_ms_merged_value) + 1
                                if tk_ms_work > tk_ms_work_budget then
                                    _tk_fail("merge text exceeded the maximum cumulative character budget of " + to_text(tk_ms_work_budget))
                                end
                                set tk_ms_before_key to _tk_pair_key(tk_ms_before_state.value, tk_ms_merged_value)
                                set tk_ms_before_rank to _tk_lookup(ranks, tk_ms_before_key)
                                if tk_ms_before_rank is not nothing then
                                    set tk_ms_pushes to tk_ms_pushes + 1
                                    if tk_ms_pushes > tk_ms_push_budget then
                                        _tk_fail("merge heap exceeded the maximum growth budget")
                                    end
                                    set tk_ms_heap to _tk_heap_push(tk_ms_heap, tk_ms_before_rank, tk_ms_before, tk_ms_before_key)
                                end
                            end
                            if tk_ms_after >= 0 then
                                set tk_ms_work to tk_ms_work + length(tk_ms_merged_value) + length(tk_ms_after_value) + 1
                                if tk_ms_work > tk_ms_work_budget then
                                    _tk_fail("merge text exceeded the maximum cumulative character budget of " + to_text(tk_ms_work_budget))
                                end
                                set tk_ms_after_key to _tk_pair_key(tk_ms_merged_value, tk_ms_after_value)
                                set tk_ms_after_rank to _tk_lookup(ranks, tk_ms_after_key)
                                if tk_ms_after_rank is not nothing then
                                    set tk_ms_pushes to tk_ms_pushes + 1
                                    if tk_ms_pushes > tk_ms_push_budget then
                                        _tk_fail("merge heap exceeded the maximum growth budget")
                                    end
                                    set tk_ms_heap to _tk_heap_push(tk_ms_heap, tk_ms_after_rank, tk_ms_left, tk_ms_after_key)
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

    to _tk_encode_piece(piece, forward, ranks, byte_level, sentinels)
        set tk_ep_symbols to _tk_merge_symbols(_tk_piece_symbols(piece, byte_level, sentinels), ranks)
        set tk_ep_ids to []
        for each tk_ep_symbol in tk_ep_symbols
            set tk_ep_id to _tk_lookup(forward, tk_ep_symbol)
            if tk_ep_id is nothing then
                _tk_fail("token not in vocabulary")
            end
            append("tk_ep_ids", _tk_id_value(tk_ep_id, "vocabulary id"))
        end
        give back tk_ep_ids
    end

    to encode_bpe(value, vocab, merges, options)
        set tk_en_text to _tk_check_input_size(_tk_text(value, "encode_bpe text"), "encode_bpe text")
        _tk_options_check(options, "encode_bpe options", ["pattern", "split_pattern", "token_pattern", "split", "pre_tokenize", "byte_level", "bytes"], yes)
        set tk_en_forward to _tk_vocab_forward(vocab)
        set tk_en_ranks to _tk_merge_ranks(merges)
        set tk_en_byte_level to _tk_byte_level(options, vocab)
        set tk_en_pieces to _tk_pieces(tk_en_text, options)
        set tk_en_sentinels to nothing
        if tk_en_byte_level is yes then
            set tk_en_sentinels to _tk_sentinel_chars()
        end
        set tk_en_ids to []
        for each tk_en_piece in tk_en_pieces
            for each tk_en_id in _tk_encode_piece(tk_en_piece, tk_en_forward, tk_en_ranks, tk_en_byte_level, tk_en_sentinels)
                append("tk_en_ids", tk_en_id)
                if length(tk_en_ids) > MAX_TOKENS then
                    _tk_fail("encode_bpe exceeded the maximum token budget of " + to_text(MAX_TOKENS))
                end
            end
        end
        give back tk_en_ids
    end

    to _tk_check_token_text_budget(tokens, label)
        set tk_tb_total to 0
        for each tk_tb_token in tokens
            if is_text(tk_tb_token) then
                if length(tk_tb_token) > MAX_INPUT_LENGTH then
                    _tk_fail(label + " token text exceeds the maximum length of " + to_text(MAX_INPUT_LENGTH))
                end
                set tk_tb_bytes to 0
                try
                    set tk_tb_bytes to length(bytes.from_text(tk_tb_token))
                catch problem
                    _tk_fail(label + " token text must be valid UTF-8 text")
                end
                set tk_tb_total to tk_tb_total + tk_tb_bytes
                if tk_tb_total > MAX_DECODE_BYTES then
                    _tk_fail(label + " token texts exceed the maximum decoded size of " + to_text(MAX_DECODE_BYTES) + " bytes")
                end
            end
        end
        give back nothing
    end

    to _tk_token_list(tokens)
        if is_list(tokens) then
            if length(tokens) > MAX_TOKENS then
                _tk_fail("token list exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            _tk_check_token_text_budget(tokens, "token list")
            give back tokens
        end
        if is_text(tokens) then
            if length(tokens) > MAX_INPUT_LENGTH then
                _tk_fail("token text exceeds the maximum length of " + to_text(MAX_INPUT_LENGTH))
            end
            set tk_tl_bytes to 0
            try
                set tk_tl_bytes to length(bytes.from_text(tokens))
            catch problem
                _tk_fail("token text must be valid UTF-8 text")
            end
            if tk_tl_bytes > MAX_DECODE_BYTES then
                _tk_fail("token texts exceed the maximum decoded size of " + to_text(MAX_DECODE_BYTES) + " bytes")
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

    to _tk_repeat_string(ch, count)
        set tk_rs_out to ""
        set tk_rs_chunk to ch
        set tk_rs_n to count
        while tk_rs_n > 0
            if tk_rs_n % 2 is 1 then
                set tk_rs_out to tk_rs_out + tk_rs_chunk
            end
            set tk_rs_n to floor(tk_rs_n / 2)
            if tk_rs_n > 0 then
                set tk_rs_chunk to tk_rs_chunk + tk_rs_chunk
            end
        end
        give back tk_rs_out
    end

    to _tk_utf8_lossy(data)
        set tk_ul_len to length(data)
        if tk_ul_len > MAX_DECODE_BYTES then
            _tk_fail("decoded byte stream exceeds the maximum decoded size of " + to_text(MAX_DECODE_BYTES) + " bytes")
        end
        set tk_ul_fast to might fail bytes.text(data)
        if tk_ul_fast is not nothing then
            give back tk_ul_fast
        end
        set tk_ul_out to []
        set tk_ul_chars to 0
        set tk_ul_i to 0
        while tk_ul_i < tk_ul_len
            set tk_ul_b to data[tk_ul_i]
            if tk_ul_b < 128 then
                set tk_ul_run to tk_ul_i + 1
                while tk_ul_run < tk_ul_len
                    if data[tk_ul_run] >= 128 then
                        break
                    end
                    set tk_ul_run to tk_ul_run + 1
                end
                append("tk_ul_out", _tk_utf8_bytes_text(data, tk_ul_i, tk_ul_run - tk_ul_i))
                set tk_ul_chars to tk_ul_chars + tk_ul_run - tk_ul_i
                set tk_ul_i to tk_ul_run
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
                    set tk_ul_run to tk_ul_i + 1
                    while tk_ul_run < tk_ul_len
                        set tk_ul_next to data[tk_ul_run]
                        if tk_ul_next < 128 or (tk_ul_next >= 194 and tk_ul_next <= 244) then
                            break
                        end
                        set tk_ul_run to tk_ul_run + 1
                    end
                    append("tk_ul_out", _tk_repeat_string("\uFFFD", tk_ul_run - tk_ul_i))
                    set tk_ul_chars to tk_ul_chars + tk_ul_run - tk_ul_i
                    set tk_ul_i to tk_ul_run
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
                        set tk_ul_chars to tk_ul_chars + 1
                        set tk_ul_i to tk_ul_i + tk_ul_n
                    else if tk_ul_j >= tk_ul_len then
                        append("tk_ul_out", "\uFFFD")
                        set tk_ul_chars to tk_ul_chars + 1
                        set tk_ul_i to tk_ul_len
                    else
                        append("tk_ul_out", "\uFFFD")
                        set tk_ul_chars to tk_ul_chars + 1
                        set tk_ul_i to tk_ul_j
                    end
                end
            end
            if tk_ul_chars > MAX_DECODE_OUTPUT_CHARS then
                _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
            end
        end
        give back join(tk_ul_out, "")
    end

    to decode_bpe(tokens, vocab, options)
        _tk_options_check(options, "decode_bpe options", ["byte_level", "bytes"], no)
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
        _tk_check_token_text_budget(tk_de_pieces, "token list")
        if tk_de_byte_level then
            set tk_de_bytes to []
            set tk_de_map to _tk_sentinel_map()
            for each tk_de_piece in tk_de_pieces
                set tk_de_plen to length(tk_de_piece)
                if tk_de_plen > 1 then
                    set tk_de_first to text.slice(tk_de_piece, 0, 1)
                    if text.count(tk_de_piece, tk_de_first) is tk_de_plen then
                        set tk_de_byte to collections.get(tk_de_map, tk_de_first).value
                        if tk_de_byte is nothing then
                            _tk_fail("token text is not byte-level encoded")
                        end
                        set tk_de_run to 0
                        while tk_de_run < tk_de_plen
                            append("tk_de_bytes", tk_de_byte)
                            set tk_de_run to tk_de_run + 1
                        end
                        if length(tk_de_bytes) > MAX_DECODE_BYTES then
                            _tk_fail("decoded byte stream exceeds the maximum decoded size of " + to_text(MAX_DECODE_BYTES) + " bytes")
                        end
                    else
                        set tk_de_i to 0
                        while tk_de_i < tk_de_plen
                            set tk_de_char to text.slice(tk_de_piece, tk_de_i, 1)
                            set tk_de_byte to collections.get(tk_de_map, tk_de_char).value
                            if tk_de_byte is nothing then
                                _tk_fail("token text is not byte-level encoded")
                            end
                            append("tk_de_bytes", tk_de_byte)
                            set tk_de_i to tk_de_i + 1
                        end
                        if length(tk_de_bytes) > MAX_DECODE_BYTES then
                            _tk_fail("decoded byte stream exceeds the maximum decoded size of " + to_text(MAX_DECODE_BYTES) + " bytes")
                        end
                    end
                else if tk_de_plen is 1 then
                    set tk_de_char to tk_de_piece
                    set tk_de_byte to collections.get(tk_de_map, tk_de_char).value
                    if tk_de_byte is nothing then
                        _tk_fail("token text is not byte-level encoded")
                    end
                    append("tk_de_bytes", tk_de_byte)
                    if length(tk_de_bytes) > MAX_DECODE_BYTES then
                        _tk_fail("decoded byte stream exceeds the maximum decoded size of " + to_text(MAX_DECODE_BYTES) + " bytes")
                    end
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
        set tk_cc_texts to []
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
            append("tk_cc_texts", _tk_text(tk_cc_text, "token text"))
        end
        _tk_check_token_text_budget(tk_cc_texts, "token list")
        if byte_level then
            set tk_cc_map to _tk_sentinel_map()
            for each tk_cc_text in tk_cc_texts
                set tk_cc_i to 0
                while tk_cc_i < length(tk_cc_text)
                    if collections.get(tk_cc_map, text.slice(tk_cc_text, tk_cc_i, 1)).value is nothing then
                        _tk_fail("token text is not byte-level encoded")
                    end
                    set tk_cc_i to tk_cc_i + 1
                end
            end
        end
        give back nothing
    end

    to count_tokens(value, vocab, merges, options)
        _tk_options_check(options, "count_tokens options", ["pattern", "split_pattern", "token_pattern", "split", "pre_tokenize", "byte_level", "bytes"], no)
        if is_list(value) then
            if length(value) > MAX_TOKENS then
                _tk_fail("token list exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            _tk_check_token_text_budget(value, "token list")
            set tk_ct_reverse to _tk_vocab_reverse(vocab)
            _tk_merge_ranks(merges)
            set tk_ct_byte_level to _tk_byte_level(options, vocab)
            set tk_ct_split to _tk_should_split(options)
            if tk_ct_split is not yes and tk_ct_split is not no then
                _tk_fail("split must be yes or no")
            end
            _tk_validate_pattern(_tk_options_pattern(options))
            _tk_count_check_tokens(value, tk_ct_reverse, tk_ct_byte_level)
            give back length(value)
        end
        give back length(encode_bpe(value, vocab, merges, options))
    end

    export split_pattern, encode_bpe, decode_bpe, count_tokens
end
