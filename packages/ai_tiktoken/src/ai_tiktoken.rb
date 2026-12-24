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
    // Bound alternation fan-out and total branch work so a legal-length
    // pattern cannot hide hundreds of branches that multiply host regex
    // attempts over large inputs.
    constant MAX_PATTERN_ALTERNATION_BRANCHES to 64
    constant MAX_PATTERN_ALTERNATION_WORK to 49152
    // A global regex pass over an input of length N can report at most N + 1
    // zero-width matches (one before every code point plus the end boundary).
    // Size the budget from that worst case so a valid maximum-length input
    // using a zero-width pattern (e.g. x? or \b) is never falsely rejected.
    constant MAX_ZERO_WIDTH_SKIPS to 1000001
    constant MAX_SAFE_ID to 9007199254740991
    constant MAX_VOCAB_ENTRIES to 250000
    // Internal token/id lookup maps are materialized as host records. Align
    // the field cap with the declared vocabulary/merge ceilings so real BPE
    // tables larger than 4096 tokens work, while hostile tables still fail
    // closed before exceeding the documented entry budget.
    constant MAX_MAP_FIELDS to 250000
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
    // Lossy UTF-8 decoding appends into a bounded staging buffer so invalid
    // byte streams cannot amplify memory with millions of tiny list entries.
    constant MAX_DECODE_BUFFER_CHARS to 8192
    constant MAX_RISKY_PATTERN_INPUT to 256
    // Whitespace-only delimiter patterns (for example \s{4096,}) are
    // auto-detected and historically supported up to this lower bound. The
    // input-length work guard still applies to them on large inputs.
    constant MAX_WHITESPACE_UNBOUNDED_LOWER to 4096
    // Any finite bounded repeat product above this threshold is treated as a
    // risky pattern and must pass the safe-input guard before execution.
    constant MAX_SAFE_BOUNDED_REPEAT_PRODUCT to 4
    // Upper bound on (repeat lower/upper bound product * input length) work
    // allowed without proving linearity. Keeps cheap bounded repeats and the
    // supported whitespace delimiter probes usable while blocking
    // bound-amplified backtracking on large inputs.
    constant MAX_BOUNDED_PATTERN_WORK to 20000000
    // Probe used to detect whether the host text length()/text.slice() model
    // is code-point indexed. Redblue is code-point indexed; the helpers below
    // still normalize offsets defensively for alternative/embedded hosts.
    constant ASTRAL_INDEX_PROBE to "😀"
    constant MAX_MODE_LENGTH to 32
    constant MAX_OPTION_KEY_LENGTH to 64
    constant MAX_OPTION_TEXT_LENGTH to 1024
    constant MAX_OPTION_LIST_ENTRIES to 4096
    constant MAX_OPTION_RECORD_KEYS to 64
    // Deep option-value guards: every option tree is bounded by depth, total
    // nodes/keys, and aggregate text size so nested containers cannot bypass
    // the top-level option budget.
    constant MAX_OPTION_NESTING_DEPTH to 8
    constant MAX_OPTION_TOTAL_NODES to 16384
    constant MAX_OPTION_TOTAL_TEXT_CHARS to 65536
    constant MAX_REGEX_MATCH_CHARS to 100000
    // Bound the distinct-character classification work in the non-ASCII
    // splitter. Every distinct character up to the budget is memoized so
    // repeated occurrences of the same character stay O(1); the budget counts
    // only genuinely distinct characters, not total occurrences.
    constant MAX_CHAR_KIND_BUDGET to 8192
    constant MAX_CHAR_KIND_CACHE to 8192
    constant MAX_MERGE_HEAP_NODES to 500000
    // A vocabulary that contains at least this many distinct non-ASCII byte
    // sentinels (out of 162) but not the full 256-token alphabet is treated as
    // a corrupt byte-level vocabulary and rejected instead of silently being
    // decoded as plain text.
    constant MIN_BYTE_SENTINEL_PARTIAL to 144
    // Upper bound on distinct codepoints collected for pattern-scan sentinel
    // selection. Beyond this the sentinel search fails closed rather than
    // allocating an unbounded per-character map.
    constant MAX_SENTINEL_DISTINCT_CODEPOINTS to 65536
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

    to _tk_utf8_bytes_checked(value, message)
        if not is_text(value) then
            _tk_fail(message)
        end
        set tk_ubc_out to nothing
        try
            set tk_ubc_out to bytes.from_text(value)
        catch problem
            _tk_fail(message)
        end
        give back tk_ubc_out
    end

    to _tk_check_text_utf8(value, label)
        _tk_utf8_bytes_checked(value, label + " must be valid UTF-8 text")
        give back value
    end

    // Internal maps are keyed by an encoded field name ("k" + hex of the
    // token's UTF-8 bytes) instead of the raw token. Arbitrary token strings
    // are valid tiktoken vocabulary entries, including "__proto__",
    // "constructor", "then", "catch", empty strings, and tokens containing
    // spaces or NULs; encoding keeps every field name a safe ASCII identifier.
    to _tk_encode_map_key(key)
        set tk_emk_text to _tk_text(key, "map key")
        set tk_emk_bytes to nothing
        try
            set tk_emk_bytes to bytes.from_text(tk_emk_text)
        catch problem
            _tk_fail("map key must be valid UTF-8 text")
        end
        give back "k" + hex.encode(tk_emk_bytes)
    end

    to _tk_namedtuple_map(entries)
        if length(entries) > MAX_MAP_FIELDS then
            _tk_fail("mapping exceeds the maximum of " + to_text(MAX_MAP_FIELDS) + " fields")
        end
        set tk_ntm_names to []
        set tk_ntm_values to []
        set tk_ntm_i to 0
        while tk_ntm_i < length(entries)
            append("tk_ntm_names", _tk_encode_map_key(entries[tk_ntm_i].key))
            append("tk_ntm_values", entries[tk_ntm_i].value)
            set tk_ntm_i to tk_ntm_i + 1
        end
        give back collections.namedtuple(tk_ntm_names, tk_ntm_values)
    end

    to _tk_map_from_entries(entries)
        if length(entries) is 0 then
            give back {}
        end
        if length(entries) > MAX_MAP_FIELDS then
            _tk_fail("mapping exceeds the maximum of " + to_text(MAX_MAP_FIELDS) + " fields")
        end
        _tk_reject_duplicate_keys(entries, "mapping")
        set tk_mfe_result to nothing
        try
            set tk_mfe_result to _tk_namedtuple_map(entries)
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
        for each tk_rdq_entry in entries
            _tk_text(tk_rdq_entry.key, label + " key")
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

    // Complete Unicode 16.0 General_Category=Cf (format) table plus the
    // line/paragraph separators, variation selectors, tags, and invisible
    // fillers historically used for log spoofing. Keep this generated range
    // table in sync with Unicode and classify decoded code points only.
    to _tk_is_format_codepoint(code)
        // U+00AD, U+034F, U+061C, U+115F..U+1160, U+17B4..U+17B5,
        // U+180B..U+180E, U+3164, U+FFA0, and other invisible fillers.
        if code is 173 or code is 847 or code is 1564 or (code >= 4447 and code <= 4448) or (code >= 6068 and code <= 6069) or (code >= 6155 and code <= 6158) or code is 12644 or code is 65440 then
            give back yes
        end
        // Arabic/Syriac/Kaithi and other Cf format controls:
        // U+0600..U+0605, U+06DD, U+070F, U+0890..U+0891, U+08E2.
        if code >= 1536 and code <= 1541 then
            give back yes
        end
        if code is 1757 or code is 1807 or (code >= 2192 and code <= 2193) or code is 2274 then
            give back yes
        end
        // General punctuation bidi/format controls and line/paragraph separators:
        // U+200B..U+200F, U+2028..U+2029, U+202A..U+202E, U+2060..U+206F.
        if code >= 8203 and code <= 8207 then
            give back yes
        end
        if code is 8232 or code is 8233 then
            give back yes
        end
        if code >= 8234 and code <= 8238 then
            give back yes
        end
        if code >= 8288 and code <= 8303 then
            give back yes
        end
        // Deprecated/annotation format controls, BOM, and variation selectors:
        // U+FE00..U+FE0F, U+FEFF, U+FFF9..U+FFFB.
        if code >= 65529 and code <= 65531 then
            give back yes
        end
        if code is 65279 then
            give back yes
        end
        if code >= 65024 and code <= 65039 then
            give back yes
        end
        // Astral Cf blocks: U+110BD, U+110CD, U+13430..U+1343F (and the
        // adjacent Egyptian format controls), U+1BCA0..U+1BCA3, and
        // U+1D173..U+1D17A.
        if code is 69821 or code is 69837 then
            give back yes
        end
        if code >= 78896 and code <= 78933 then
            give back yes
        end
        if code >= 113824 and code <= 113827 then
            give back yes
        end
        if code >= 119155 and code <= 119162 then
            give back yes
        end
        if code >= 917504 and code <= 917631 then
            // Tag characters U+E0000..U+E007F used for invisible text spoofing.
            give back yes
        end
        if code >= 917760 and code <= 917999 then
            // Variation selectors supplement U+E0100..U+E01EF.
            give back yes
        end
        give back no
    end

    // Decode and sanitize UTF-8 bytes fail-closed. Every sequence is checked
    // for valid lead/continuation bytes, minimal length, and scalar range so
    // malformed reflected diagnostics cannot leak invalid bytes or trigger a
    // non-prefixed host exception during final text conversion.
    to _tk_safe_error_bytes(data)
        set tk_seb_out to []
        set tk_seb_i to 0
        set tk_seb_len to length(data)
        while tk_seb_i < tk_seb_len
            set tk_seb_b0 to data[tk_seb_i]
            if tk_seb_b0 < 128 then
                if tk_seb_b0 < 32 or tk_seb_b0 is 127 then
                    append("tk_seb_out", 63)
                else
                    append("tk_seb_out", tk_seb_b0)
                end
                set tk_seb_i to tk_seb_i + 1
            else if tk_seb_b0 < 194 or tk_seb_b0 > 244 then
                // Stray continuation bytes, overlong two-byte leads, and
                // out-of-range leads are not valid UTF-8.
                append("tk_seb_out", 63)
                set tk_seb_i to tk_seb_i + 1
            else
                set tk_seb_n to 2
                if tk_seb_b0 >= 240 then
                    set tk_seb_n to 4
                else if tk_seb_b0 >= 224 then
                    set tk_seb_n to 3
                end
                set tk_seb_valid to yes
                if tk_seb_i + tk_seb_n > tk_seb_len then
                    set tk_seb_valid to no
                else
                    set tk_seb_j to 1
                    while tk_seb_j < tk_seb_n
                        set tk_seb_cont to data[tk_seb_i + tk_seb_j]
                        if tk_seb_cont < 128 or tk_seb_cont > 191 then
                            set tk_seb_valid to no
                        end
                        set tk_seb_j to tk_seb_j + 1
                    end
                end
                set tk_seb_code to -1
                if tk_seb_valid is yes then
                    if tk_seb_n is 2 then
                        set tk_seb_code to (tk_seb_b0 - 192) * 64 + (data[tk_seb_i + 1] - 128)
                        if tk_seb_code < 128 then
                            set tk_seb_valid to no
                        end
                    else if tk_seb_n is 3 then
                        set tk_seb_code to (tk_seb_b0 - 224) * 4096 + (data[tk_seb_i + 1] - 128) * 64 + (data[tk_seb_i + 2] - 128)
                        if tk_seb_code < 2048 or (tk_seb_code >= 55296 and tk_seb_code <= 57343) then
                            set tk_seb_valid to no
                        end
                    else
                        set tk_seb_code to (tk_seb_b0 - 240) * 262144 + (data[tk_seb_i + 1] - 128) * 4096 + (data[tk_seb_i + 2] - 128) * 64 + (data[tk_seb_i + 3] - 128)
                        if tk_seb_code < 65536 or tk_seb_code > 1114111 then
                            set tk_seb_valid to no
                        end
                    end
                end
                if tk_seb_valid is no then
                    append("tk_seb_out", 63)
                    set tk_seb_i to tk_seb_i + 1
                else
                    if (tk_seb_code >= 128 and tk_seb_code <= 159) or tk_seb_code is 8232 or tk_seb_code is 8233 or _tk_is_format_codepoint(tk_seb_code) then
                        append("tk_seb_out", 63)
                    else
                        set tk_seb_j to 0
                        while tk_seb_j < tk_seb_n
                            append("tk_seb_out", data[tk_seb_i + tk_seb_j])
                            set tk_seb_j to tk_seb_j + 1
                        end
                    end
                    set tk_seb_i to tk_seb_i + tk_seb_n
                end
            end
        end
        set tk_seb_result to "validation failed"
        try
            set tk_seb_result to bytes.text(tk_seb_out)
        catch problem
            set tk_seb_result to "validation failed"
        end
        give back tk_seb_result
    end

    // Sanitize any reflected diagnostic text before it reaches a runtime
    // error. Control, line-separator, and Unicode format characters are
    // replaced so hostile keys/arguments cannot spoof logs or terminal output.
    to _tk_safe_error_text(reason)
        if not is_text(reason) then
            give back "validation failed"
        end
        set tk_set_data to nothing
        try
            set tk_set_data to bytes.from_text(reason)
        catch problem
            give back "validation failed"
        end
        give back _tk_safe_error_bytes(tk_set_data)
    end

    to _tk_fail(reason)
        set tk_f_message to "ai_tiktoken: " + _tk_safe_error_text(reason)
        // Unconditional, assertion-independent failure. Converting the
        // non-numeric package-prefixed text with to_number raises Redblue's
        // catchable Runtime failure on every conforming host, with the reason
        // reflected in the message. An out-of-bounds list read is a second
        // structurally non-returning guard if a host coerces text leniently.
        set tk_f_result to to_number(tk_f_message)
        set tk_f_guard to [][0]
        give back tk_f_result + tk_f_guard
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

    to _tk_has_control_char(value, label)
        set tk_hcc_data to nothing
        try
            set tk_hcc_data to bytes.from_text(value)
        catch problem
            _tk_fail(label + " must be valid UTF-8 text")
        end
        set tk_hcc_i to 0
        set tk_hcc_len to length(tk_hcc_data)
        while tk_hcc_i < tk_hcc_len
            set tk_hcc_b to tk_hcc_data[tk_hcc_i]
            if tk_hcc_b < 32 or tk_hcc_b is 127 then
                give back yes
            end
            if tk_hcc_b is 194 and tk_hcc_i + 1 < tk_hcc_len then
                set tk_hcc_next to tk_hcc_data[tk_hcc_i + 1]
                if tk_hcc_next >= 128 and tk_hcc_next <= 159 then
                    give back yes
                end
            end
            if tk_hcc_b < 128 then
                set tk_hcc_i to tk_hcc_i + 1
            else
                set tk_hcc_n to 1
                if tk_hcc_b >= 240 then
                    set tk_hcc_n to 4
                else if tk_hcc_b >= 224 then
                    set tk_hcc_n to 3
                else if tk_hcc_b >= 192 then
                    set tk_hcc_n to 2
                end
                if tk_hcc_i + tk_hcc_n > tk_hcc_len then
                    set tk_hcc_n to 1
                end
                set tk_hcc_code to -1
                set tk_hcc_b0 to tk_hcc_b
                if tk_hcc_n is 2 then
                    set tk_hcc_code to (tk_hcc_b0 - 192) * 64 + (tk_hcc_data[tk_hcc_i + 1] - 128)
                else if tk_hcc_n is 3 then
                    set tk_hcc_code to (tk_hcc_b0 - 224) * 4096 + (tk_hcc_data[tk_hcc_i + 1] - 128) * 64 + (tk_hcc_data[tk_hcc_i + 2] - 128)
                else if tk_hcc_n is 4 then
                    set tk_hcc_code to (tk_hcc_b0 - 240) * 262144 + (tk_hcc_data[tk_hcc_i + 1] - 128) * 4096 + (tk_hcc_data[tk_hcc_i + 2] - 128) * 64 + (tk_hcc_data[tk_hcc_i + 3] - 128)
                end
                if tk_hcc_code >= 128 and tk_hcc_code <= 159 then
                    give back yes
                end
                if _tk_is_format_codepoint(tk_hcc_code) then
                    give back yes
                end
                set tk_hcc_i to tk_hcc_i + tk_hcc_n
            end
        end
        give back no
    end

    to _tk_is_reserved_record_key(key)
        if not is_text(key) then
            give back yes
        end
        if length(key) >= 2 then
            if text.slice(key, 0, 2) is "__" then
                give back yes
            end
            if text.slice(key, length(key) - 2, 2) is "__" then
                give back yes
            end
        end
        set tk_rrk_lower to lowercase(key)
        if tk_rrk_lower is "constructor" or tk_rrk_lower is "prototype" or tk_rrk_lower is "tostring" or tk_rrk_lower is "tolocalestring" or tk_rrk_lower is "valueof" or tk_rrk_lower is "hasownproperty" or tk_rrk_lower is "isprototypeof" or tk_rrk_lower is "propertyisenumerable" or tk_rrk_lower is "then" or tk_rrk_lower is "catch" or tk_rrk_lower is "finally" then
            give back yes
        end
        if key is "_fields" or key is "_field_defaults" or key is "_replace" or key is "_asdict" or key is "_make" then
            give back yes
        end
        give back no
    end

    to _tk_option_tree_check(value, label, state)
        set tk_otc_nodes to state[0]
        set tk_otc_chars to state[1]
        set tk_otc_work to [[value, label, 0]]
        set tk_otc_index to 0
        while tk_otc_index < length(tk_otc_work)
            set tk_otc_task to tk_otc_work[tk_otc_index]
            set tk_otc_index to tk_otc_index + 1
            set tk_otc_value to tk_otc_task[0]
            set tk_otc_label to tk_otc_task[1]
            set tk_otc_depth to tk_otc_task[2]
            if tk_otc_depth > MAX_OPTION_NESTING_DEPTH then
                _tk_fail(tk_otc_label + " exceeds the maximum option nesting depth of " + to_text(MAX_OPTION_NESTING_DEPTH))
            end
            set tk_otc_nodes to tk_otc_nodes + 1
            if tk_otc_nodes > MAX_OPTION_TOTAL_NODES then
                _tk_fail(tk_otc_label + " exceeds the maximum option value budget of " + to_text(MAX_OPTION_TOTAL_NODES) + " entries")
            end
            if is_text(tk_otc_value) then
                if length(tk_otc_value) > MAX_OPTION_TEXT_LENGTH then
                    _tk_fail(tk_otc_label + " exceeds the maximum length of " + to_text(MAX_OPTION_TEXT_LENGTH))
                end
                _tk_check_text_utf8(tk_otc_value, tk_otc_label)
                set tk_otc_chars to tk_otc_chars + length(tk_otc_value)
                if tk_otc_chars > MAX_OPTION_TOTAL_TEXT_CHARS then
                    _tk_fail(tk_otc_label + " exceeds the maximum aggregate option text budget of " + to_text(MAX_OPTION_TOTAL_TEXT_CHARS) + " characters")
                end
            else if is_list(tk_otc_value) then
                if length(tk_otc_value) > MAX_OPTION_LIST_ENTRIES then
                    _tk_fail(tk_otc_label + " exceeds the maximum of " + to_text(MAX_OPTION_LIST_ENTRIES) + " entries")
                end
                set tk_otc_j to 0
                while tk_otc_j < length(tk_otc_value)
                    append("tk_otc_work", [tk_otc_value[tk_otc_j], tk_otc_label, tk_otc_depth + 1])
                    if length(tk_otc_work) > MAX_OPTION_TOTAL_NODES then
                        _tk_fail(tk_otc_label + " exceeds the maximum option value budget of " + to_text(MAX_OPTION_TOTAL_NODES) + " entries")
                    end
                    set tk_otc_j to tk_otc_j + 1
                end
            else if is_record(tk_otc_value) then
                set tk_otc_keys to keys(tk_otc_value)
                if length(tk_otc_keys) > MAX_OPTION_RECORD_KEYS then
                    _tk_fail(tk_otc_label + " exceeds the maximum of " + to_text(MAX_OPTION_RECORD_KEYS) + " keys")
                end
                for each tk_otc_key in tk_otc_keys
                    if not is_text(tk_otc_key) then
                        _tk_fail(tk_otc_label + " keys must be text")
                    end
                    if length(tk_otc_key) > MAX_OPTION_KEY_LENGTH then
                        _tk_fail(tk_otc_label + " keys exceed the maximum length of " + to_text(MAX_OPTION_KEY_LENGTH))
                    end
                    _tk_check_text_utf8(tk_otc_key, tk_otc_label + " key")
                    if _tk_has_control_char(tk_otc_key, tk_otc_label + " keys") then
                        _tk_fail(tk_otc_label + " keys must not contain control characters")
                    end
                    if _tk_is_reserved_record_key(tk_otc_key) then
                        _tk_fail(tk_otc_label + " key uses a reserved or dangerous name")
                    end
                    set tk_otc_nodes to tk_otc_nodes + 1
                    if tk_otc_nodes > MAX_OPTION_TOTAL_NODES then
                        _tk_fail(tk_otc_label + " exceeds the maximum option value budget of " + to_text(MAX_OPTION_TOTAL_NODES) + " entries")
                    end
                    append("tk_otc_work", [collections.field(tk_otc_value, tk_otc_key), tk_otc_label + " option " + tk_otc_key, tk_otc_depth + 1])
                    if length(tk_otc_work) > MAX_OPTION_TOTAL_NODES then
                        _tk_fail(tk_otc_label + " exceeds the maximum option value budget of " + to_text(MAX_OPTION_TOTAL_NODES) + " entries")
                    end
                end
            else if is_number(tk_otc_value) then
                // Fail closed on NaN/Infinity at the option-tree boundary so
                // future numeric options cannot inherit non-finite scalars.
                set tk_otc_finite to no
                try
                    if tk_otc_value - tk_otc_value is 0 then
                        set tk_otc_finite to yes
                    end
                catch problem
                    set tk_otc_finite to no
                end
                if tk_otc_finite is no then
                    _tk_fail(tk_otc_label + " must be a finite number")
                end
            else if tk_otc_value is yes or tk_otc_value is no or tk_otc_value is nothing then
                // Scalar option flags/values are bounded in place.
            else
                _tk_fail(tk_otc_label + " has an unsupported option value")
            end
        end
        give back [tk_otc_nodes, tk_otc_chars]
    end

    to _tk_options_check(options, label, allowed, allow_text)
        if options is nothing then
            give back nothing
        end
        if is_text(options) then
            if allow_text then
                if length(options) > MAX_OPTION_TEXT_LENGTH then
                    _tk_fail(label + " exceeds the maximum length of " + to_text(MAX_OPTION_TEXT_LENGTH))
                end
                _tk_check_text_utf8(options, label)
                give back options
            end
            _tk_fail(label + " must be a record of options or nothing")
        end
        if not is_record(options) then
            _tk_fail(label + " must be a record of options or nothing")
        end
        set tk_oc_keys to keys(options)
        if length(tk_oc_keys) > MAX_OPTION_RECORD_KEYS then
            _tk_fail(label + " exceeds the maximum of " + to_text(MAX_OPTION_RECORD_KEYS) + " keys")
        end
        set tk_oc_state to [0, 0]
        for each tk_oc_key in tk_oc_keys
            if not is_text(tk_oc_key) then
                _tk_fail(label + " keys must be text")
            end
            if length(tk_oc_key) > MAX_OPTION_KEY_LENGTH then
                _tk_fail(label + " option keys exceed the maximum length of " + to_text(MAX_OPTION_KEY_LENGTH))
            end
            _tk_check_text_utf8(tk_oc_key, label + " option key")
            if _tk_has_control_char(tk_oc_key, label + " option keys") then
                _tk_fail(label + " option keys must not contain control characters")
            end
            if _tk_is_reserved_record_key(tk_oc_key) then
                _tk_fail(label + " option key uses a reserved or dangerous name")
            end
            if not _tk_contains_value(allowed, tk_oc_key) then
                _tk_fail(label + " does not support option: " + tk_oc_key)
            end
            set tk_oc_value to collections.field(options, tk_oc_key)
            set tk_oc_state to _tk_option_tree_check(tk_oc_value, label + " option " + tk_oc_key, tk_oc_state)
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
        set tk_l_encoded to _tk_encode_map_key(key)
        try
            set tk_l_value to collections.field(map, tk_l_encoded)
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
        set tk_ttt_token to _tk_text(token, label + " token")
        if length(tk_ttt_token) > max_chars then
            _tk_fail(label + " token text exceeds the maximum length of " + to_text(max_chars))
        end
        set tk_ttt_bytes to 0
        try
            set tk_ttt_bytes to length(bytes.from_text(tk_ttt_token))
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

    // The 162 byte-alphabet sentinels that are not printable ASCII. A plain
    // text vocabulary practically never contains these codepoints, so a
    // near-complete set is unambiguous evidence of a byte-level alphabet that
    // was truncated or corrupted.
    to _tk_byte_sentinel_alphabet()
        give back text.slice(BYTE_UNICODE, 0, 33) + text.slice(BYTE_UNICODE, 127, 129)
    end

    to _tk_byte_sentinel_presence(tokens, alphabet, seen, count)
        set tk_bsp_seen to seen
        set tk_bsp_count to count
        for each tk_bsp_token in tokens
            if is_text(tk_bsp_token) then
                if length(tk_bsp_token) is 1 then
                    if text.index_of(alphabet, tk_bsp_token) is not nothing then
                        set tk_bsp_entry to collections.get(tk_bsp_seen, tk_bsp_token)
                        set tk_bsp_seen to tk_bsp_entry.dict
                        if tk_bsp_entry.value is nothing then
                            set tk_bsp_seen to collections.put(tk_bsp_seen, tk_bsp_token, yes)
                            set tk_bsp_count to tk_bsp_count + 1
                        end
                    end
                end
            end
        end
        give back {seen: tk_bsp_seen, count: tk_bsp_count}
    end

    // Number of distinct non-ASCII byte-alphabet sentinels present on either
    // side of a custom vocabulary. Used only to fail closed when a vocabulary
    // is almost a byte alphabet but is missing entries; a complete alphabet is
    // handled earlier by _tk_looks_byte_level.
    to _tk_byte_sentinel_partial_count(vocab)
        set tk_bspc_alphabet to _tk_byte_sentinel_alphabet()
        set tk_bspc_seen to collections.defaultdict(nothing)
        if is_list(vocab) then
            set tk_bspc_tokens to []
            for each tk_bspc_item in vocab
                append("tk_bspc_tokens", _tk_vocab_item_token(tk_bspc_item))
            end
            give back _tk_byte_sentinel_presence(tk_bspc_tokens, tk_bspc_alphabet, tk_bspc_seen, 0).count
        end
        if is_record(vocab) then
            set tk_bspc_keys to _tk_byte_sentinel_presence(keys(vocab), tk_bspc_alphabet, tk_bspc_seen, 0)
            set tk_bspc_values to _tk_byte_sentinel_presence(values(vocab), tk_bspc_alphabet, tk_bspc_keys.seen, tk_bspc_keys.count)
            give back tk_bspc_values.count
        end
        give back 0
    end

    // Single documented record direction: a record whose values are all
    // numbers is always token-text -> id (keys are token text). The reverse
    // direction is a record whose values are all text: numeric keys mean
    // id -> token, non-numeric keys mean token -> id. A record with numeric
    // keys and all-number values (for example {"5": 123}) is ambiguous: it
    // could be token "5" -> id 123 or id 5 -> token "123", and the latter
    // cannot be represented as a number. Reject it explicitly instead of
    // silently choosing a direction; express numeric token text with a list
    // of [token, id] pairs or list-of-record entries instead.
    to _tk_reject_ambiguous_numeric_vocab(vocab_keys, direction)
        if _tk_all_ids(vocab_keys) then
            _tk_fail("vocabulary record mapping is ambiguous between ids and tokens: numeric keys with numeric values cannot distinguish " + direction + "; use a list of [token, id] pairs for numeric token text")
        end
        give back nothing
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
        for each tk_vf_check_key in tk_vf_keys
            set tk_vf_check_text to _tk_text(tk_vf_check_key, "vocabulary key")
            if length(tk_vf_check_text) > MAX_VOCAB_TOKEN_CHARS then
                _tk_fail("vocabulary token text exceeds the maximum length of " + to_text(MAX_VOCAB_TOKEN_CHARS))
            end
            _tk_check_text_utf8(tk_vf_check_text, "vocabulary key")
        end
        if length(tk_vf_keys) is 0 then
            give back _tk_vocab_map(tk_vf_parts)
        end
        set tk_vf_values to values(vocab)
        if _tk_all_numbers(tk_vf_values) then
            _tk_reject_ambiguous_numeric_vocab(tk_vf_keys, "id-to-token from token-to-id")
            for each tk_vf_key in tk_vf_keys
                set tk_vf_bytes to _tk_token_text_total(tk_vf_key, "vocabulary", tk_vf_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vf_id to _tk_id_value(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_vocab_map(tk_vf_parts)
        end
        if _tk_all_text(tk_vf_values) then
            if _tk_all_ids(tk_vf_keys) then
                if _tk_all_ids(tk_vf_values) then
                    _tk_fail("vocabulary mapping is ambiguous between ids and tokens")
                end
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
        for each tk_vr_check_key in tk_vr_keys
            set tk_vr_check_text to _tk_text(tk_vr_check_key, "vocabulary key")
            if length(tk_vr_check_text) > MAX_VOCAB_TOKEN_CHARS then
                _tk_fail("vocabulary token text exceeds the maximum length of " + to_text(MAX_VOCAB_TOKEN_CHARS))
            end
            _tk_check_text_utf8(tk_vr_check_text, "vocabulary key")
        end
        if length(tk_vr_keys) is 0 then
            give back _tk_vocab_map(tk_vr_parts)
        end
        set tk_vr_values to values(vocab)
        if _tk_all_numbers(tk_vr_values) then
            _tk_reject_ambiguous_numeric_vocab(tk_vr_keys, "id-to-token from token-to-id")
            for each tk_vr_key in tk_vr_keys
                set tk_vr_bytes to _tk_token_text_total(tk_vr_key, "vocabulary", tk_vr_bytes, MAX_VOCAB_TOKEN_CHARS, MAX_VOCAB_TOTAL_BYTES)
                set tk_vr_id to _tk_id_value(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_vocab_map(tk_vr_parts)
        end
        if _tk_all_text(tk_vr_values) then
            if _tk_all_ids(tk_vr_keys) then
                if _tk_all_ids(tk_vr_values) then
                    _tk_fail("vocabulary mapping is ambiguous between ids and tokens")
                end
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
        set tk_smt_key to _tk_text(value, "merge pair key")
        if length(tk_smt_key) > MAX_MERGE_KEY_CHARS then
            _tk_fail("merge pair key exceeds the maximum length of " + to_text(MAX_MERGE_KEY_CHARS))
        end
        set tk_smt_bytes to nothing
        try
            set tk_smt_bytes to bytes.from_text(tk_smt_key)
        catch problem
            _tk_fail("merge pair key must be valid UTF-8 text")
        end
        set value to tk_smt_key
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
        // Count separators in a bounded scan before splitting so separator
        // floods can never materialize a huge part list.
        if text.count(value, tk_sm_sep) is not 1 then
            _tk_fail("merge pair key must contain exactly two tokens")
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
            set tk_mr_record_keys to keys(merges)
            if length(tk_mr_record_keys) > MAX_MERGES then
                _tk_fail("merges exceeds the maximum of " + to_text(MAX_MERGES) + " entries")
            end
            for each tk_mr_check_key in tk_mr_record_keys
                set tk_mr_check_text to _tk_text(tk_mr_check_key, "merge pair key")
                if length(tk_mr_check_text) > MAX_MERGE_KEY_CHARS then
                    _tk_fail("merge pair key exceeds the maximum length of " + to_text(MAX_MERGE_KEY_CHARS))
                end
                _tk_check_text_utf8(tk_mr_check_text, "merge pair key")
            end
            set tk_mr_rank_entries to []
            for each tk_mr_key in tk_mr_record_keys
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
        for each tk_ch_char in _tk_decode_chars(tk_ch_data)
            append("tk_ch_out", tk_ch_char)
            if length(tk_ch_out) > MAX_TOKENS then
                _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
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

    to _tk_ws_hex_code(pattern, start, digits)
        if start + digits > length(pattern) then
            give back -1
        end
        set tk_whc_code to 0
        set tk_whc_i to 0
        while tk_whc_i < digits
            set tk_whc_ch to lowercase(text.slice(pattern, start + tk_whc_i, 1))
            set tk_whc_val to text.index_of("0123456789abcdef", tk_whc_ch)
            if tk_whc_val is nothing then
                give back -1
            end
            set tk_whc_code to tk_whc_code * 16 + tk_whc_val
            set tk_whc_i to tk_whc_i + 1
        end
        give back tk_whc_code
    end

    to _tk_ws_code_is_space(code)
        if code is 9 or code is 10 or code is 11 or code is 12 or code is 13 then
            give back yes
        end
        if code >= 28 and code <= 32 then
            give back yes
        end
        if code is 133 or code is 160 or code is 5760 then
            give back yes
        end
        if code >= 8192 and code <= 8202 then
            give back yes
        end
        if code is 8232 or code is 8233 or code is 8239 or code is 8287 or code is 12288 then
            give back yes
        end
        give back no
    end

    // Sound, fail-closed check that a regex pattern can only consume
    // whitespace. Returns {ok: yes, consuming: yes/no}. Unsupported escapes,
    // negated classes, dot, classes containing non-whitespace, and Unicode
    // property classes all fail closed so auto-mode never misclassifies a
    // pattern such as "\s|\pM" as a whitespace delimiter.
    to _tk_ws_scan_class(pattern, start)
        set tk_wsc_n to length(pattern)
        set tk_wsc_i to start + 1
        set tk_wsc_consuming to no
        if tk_wsc_i >= tk_wsc_n then
            give back {ok: no, pos: start, consuming: no}
        end
        if text.slice(pattern, tk_wsc_i, 1) is "^" then
            give back {ok: no, pos: start, consuming: no}
        end
        if text.slice(pattern, tk_wsc_i, 1) is "]" then
            give back {ok: no, pos: start, consuming: no}
        end
        while tk_wsc_i < tk_wsc_n
            set tk_wsc_ch to text.slice(pattern, tk_wsc_i, 1)
            if tk_wsc_ch is "]" then
                give back {ok: yes, pos: tk_wsc_i + 1, consuming: tk_wsc_consuming}
            end
            if tk_wsc_ch is "\\" then
                if tk_wsc_i + 1 >= tk_wsc_n then
                    give back {ok: no, pos: start, consuming: no}
                end
                set tk_wsc_esc to text.slice(pattern, tk_wsc_i + 1, 1)
                if tk_wsc_esc is "s" or tk_wsc_esc is "t" or tk_wsc_esc is "n" or tk_wsc_esc is "r" or tk_wsc_esc is "f" or tk_wsc_esc is "v" then
                    set tk_wsc_consuming to yes
                    set tk_wsc_i to tk_wsc_i + 2
                else if tk_wsc_esc is "u" or tk_wsc_esc is "x" then
                    set tk_wsc_digits to 4
                    if tk_wsc_esc is "x" then
                        set tk_wsc_digits to 2
                    end
                    set tk_wsc_code to _tk_ws_hex_code(pattern, tk_wsc_i + 2, tk_wsc_digits)
                    if tk_wsc_code < 0 or _tk_ws_code_is_space(tk_wsc_code) is no then
                        give back {ok: no, pos: start, consuming: no}
                    end
                    set tk_wsc_consuming to yes
                    set tk_wsc_i to tk_wsc_i + 2 + tk_wsc_digits
                else if tk_wsc_esc is not nothing and _tk_is_whitespace_char(tk_wsc_esc) then
                    set tk_wsc_consuming to yes
                    set tk_wsc_i to tk_wsc_i + 2
                else
                    give back {ok: no, pos: start, consuming: no}
                end
            else if tk_wsc_ch is "[" and tk_wsc_i + 1 < tk_wsc_n and text.slice(pattern, tk_wsc_i + 1, 1) is ":" then
                // Allow only the POSIX [:space:] class inside a character class.
                if text.slice(pattern, tk_wsc_i, 9) is "[:space:]" then
                    set tk_wsc_consuming to yes
                    set tk_wsc_i to tk_wsc_i + 9
                else
                    give back {ok: no, pos: start, consuming: no}
                end
            else if _tk_is_whitespace_char(tk_wsc_ch) then
                set tk_wsc_consuming to yes
                set tk_wsc_i to tk_wsc_i + 1
            else
                give back {ok: no, pos: start, consuming: no}
            end
        end
        give back {ok: no, pos: start, consuming: no}
    end

    to _tk_ws_scan_pattern(pattern)
        set tk_wsp_n to length(pattern)
        set tk_wsp_i to 0
        set tk_wsp_depth to 0
        set tk_wsp_consuming to no
        set tk_wsp_prev_atom to no
        while tk_wsp_i < tk_wsp_n
            set tk_wsp_ch to text.slice(pattern, tk_wsp_i, 1)
            if tk_wsp_ch is "\\" then
                if tk_wsp_i + 1 >= tk_wsp_n then
                    give back {ok: no, consuming: no}
                end
                set tk_wsp_esc to text.slice(pattern, tk_wsp_i + 1, 1)
                if tk_wsp_esc is "s" or tk_wsp_esc is "t" or tk_wsp_esc is "n" or tk_wsp_esc is "r" or tk_wsp_esc is "f" or tk_wsp_esc is "v" then
                    set tk_wsp_consuming to yes
                    set tk_wsp_prev_atom to yes
                    set tk_wsp_i to tk_wsp_i + 2
                else if tk_wsp_esc is "u" or tk_wsp_esc is "x" then
                    set tk_wsp_digits to 4
                    if tk_wsp_esc is "x" then
                        set tk_wsp_digits to 2
                    end
                    set tk_wsp_code to _tk_ws_hex_code(pattern, tk_wsp_i + 2, tk_wsp_digits)
                    if tk_wsp_code < 0 or _tk_ws_code_is_space(tk_wsp_code) is no then
                        give back {ok: no, consuming: no}
                    end
                    set tk_wsp_consuming to yes
                    set tk_wsp_prev_atom to yes
                    set tk_wsp_i to tk_wsp_i + 2 + tk_wsp_digits
                else if tk_wsp_esc is "b" or tk_wsp_esc is "B" or tk_wsp_esc is "A" or tk_wsp_esc is "z" or tk_wsp_esc is "Z" then
                    set tk_wsp_prev_atom to yes
                    set tk_wsp_i to tk_wsp_i + 2
                else if _tk_is_whitespace_char(tk_wsp_esc) then
                    set tk_wsp_consuming to yes
                    set tk_wsp_prev_atom to yes
                    set tk_wsp_i to tk_wsp_i + 2
                else
                    give back {ok: no, consuming: no}
                end
            else if tk_wsp_ch is "[" then
                set tk_wsp_class to _tk_ws_scan_class(pattern, tk_wsp_i)
                if tk_wsp_class.ok is no then
                    give back {ok: no, consuming: no}
                end
                if tk_wsp_class.consuming is yes then
                    set tk_wsp_consuming to yes
                end
                set tk_wsp_prev_atom to yes
                set tk_wsp_i to tk_wsp_class.pos
            else if tk_wsp_ch is "(" then
                if tk_wsp_i + 1 < tk_wsp_n then
                    if text.slice(pattern, tk_wsp_i + 1, 1) is "?" then
                        if tk_wsp_i + 2 < tk_wsp_n then
                            if text.slice(pattern, tk_wsp_i + 2, 1) is ":" then
                                set tk_wsp_depth to tk_wsp_depth + 1
                                set tk_wsp_prev_atom to no
                                set tk_wsp_i to tk_wsp_i + 3
                            else
                                give back {ok: no, consuming: no}
                            end
                        else
                            give back {ok: no, consuming: no}
                        end
                    else
                        set tk_wsp_depth to tk_wsp_depth + 1
                        set tk_wsp_prev_atom to no
                        set tk_wsp_i to tk_wsp_i + 1
                    end
                else
                    set tk_wsp_depth to tk_wsp_depth + 1
                    set tk_wsp_prev_atom to no
                    set tk_wsp_i to tk_wsp_i + 1
                end
            else if tk_wsp_ch is ")" then
                if tk_wsp_depth <= 0 then
                    give back {ok: no, consuming: no}
                end
                set tk_wsp_depth to tk_wsp_depth - 1
                set tk_wsp_prev_atom to yes
                set tk_wsp_i to tk_wsp_i + 1
            else if tk_wsp_ch is "|" then
                set tk_wsp_prev_atom to no
                set tk_wsp_i to tk_wsp_i + 1
            else if tk_wsp_ch is "^" or tk_wsp_ch is "$" then
                set tk_wsp_prev_atom to yes
                set tk_wsp_i to tk_wsp_i + 1
            else if tk_wsp_ch is "*" or tk_wsp_ch is "+" or tk_wsp_ch is "?" then
                if tk_wsp_prev_atom is no then
                    give back {ok: no, consuming: no}
                end
                set tk_wsp_i to tk_wsp_i + 1
                if tk_wsp_i < tk_wsp_n then
                    if text.slice(pattern, tk_wsp_i, 1) is "?" or text.slice(pattern, tk_wsp_i, 1) is "+" then
                        set tk_wsp_i to tk_wsp_i + 1
                    end
                end
            else if tk_wsp_ch is "{" then
                if tk_wsp_prev_atom is no then
                    give back {ok: no, consuming: no}
                end
                set tk_wsp_q to _tk_brace_quantifier(pattern, tk_wsp_i)
                if tk_wsp_q.valid is no then
                    give back {ok: no, consuming: no}
                end
                set tk_wsp_i to tk_wsp_q.stop
            else if tk_wsp_ch is "." then
                give back {ok: no, consuming: no}
            else if _tk_is_whitespace_char(tk_wsp_ch) then
                set tk_wsp_consuming to yes
                set tk_wsp_prev_atom to yes
                set tk_wsp_i to tk_wsp_i + 1
            else
                give back {ok: no, consuming: no}
            end
        end
        if tk_wsp_depth is not 0 then
            give back {ok: no, consuming: no}
        end
        give back {ok: yes, consuming: tk_wsp_consuming}
    end

    to _tk_is_whitespace_pattern(pattern)
        // Only patterns proven to consume whitespace and nothing else may be
        // auto-classified as delimiters. Finite probing cannot prove this, so
        // unsupported syntax fails closed to match mode instead.
        set tk_wp_scan to _tk_ws_scan_pattern(pattern)
        if tk_wp_scan.ok is no or tk_wp_scan.consuming is no then
            give back no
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
                // Escaped letters/digits/control/space characters are regex
                // escape classes, boundaries, backreferences, or shorthand
                // not literal delimiters (for example \d, \w, \S, \b).
                if regex.is_match(tk_lp_esc, "\\pL") or regex.is_match(tk_lp_esc, "\\pN") or regex.is_match(tk_lp_esc, "\\pM") or regex.is_match(tk_lp_esc, "\\pZ") or regex.is_match(tk_lp_esc, "\\pC") then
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
                set tk_md_raw to _tk_text(collections.field(options, "mode"), "mode")
                if length(tk_md_raw) > MAX_MODE_LENGTH then
                    _tk_fail("unknown split mode")
                end
                set tk_md to lowercase(tk_md_raw)
            else if "by" is in keys(options) then
                set tk_md_raw to _tk_text(collections.field(options, "by"), "by")
                if length(tk_md_raw) > MAX_MODE_LENGTH then
                    _tk_fail("unknown split mode")
                end
                set tk_md to lowercase(tk_md_raw)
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

    to _tk_split_budget_guard(items, cap)
        if length(items) > cap then
            _tk_fail("split_pattern result exceeds the maximum token budget of " + to_text(MAX_TOKENS))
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

    // Decode valid UTF-8 bytes into a flat list of single-codepoint strings
    // using only O(1) byte indexing and tiny per-character byte lists. This
    // avoids repeated text.slice(value, i, 1) calls under OOS-001.
    to _tk_decode_chars(data)
        set tk_dc_chars to []
        set tk_dc_len to length(data)
        set tk_dc_i to 0
        while tk_dc_i < tk_dc_len
            set tk_dc_b to data[tk_dc_i]
            set tk_dc_n to 1
            if tk_dc_b >= 240 then
                set tk_dc_n to 4
            else if tk_dc_b >= 224 then
                set tk_dc_n to 3
            else if tk_dc_b >= 192 then
                set tk_dc_n to 2
            end
            if tk_dc_i + tk_dc_n > tk_dc_len then
                set tk_dc_n to 1
            end
            set tk_dc_bytes to []
            set tk_dc_j to 0
            while tk_dc_j < tk_dc_n
                append("tk_dc_bytes", data[tk_dc_i + tk_dc_j])
                set tk_dc_j to tk_dc_j + 1
            end
            append("tk_dc_chars", bytes.text(tk_dc_bytes))
            set tk_dc_i to tk_dc_i + tk_dc_n
        end
        give back tk_dc_chars
    end

    to _tk_host_codepoint_indexed()
        give back length(ASTRAL_INDEX_PROBE) is 1
    end

    // Normalize text lengths used as code-point offsets to an explicit
    // code-point count. Fast path is exact when the host is code-point indexed;
    // fallback counts UTF-8 lead bytes independently of host length()/slice().
    to _tk_codepoint_length(value)
        if not is_text(value) then
            give back 0
        end
        if _tk_host_codepoint_indexed() is yes then
            give back length(value)
        end
        set tk_cl_data to bytes.from_text(value)
        set tk_cl_len to length(tk_cl_data)
        set tk_cl_i to 0
        set tk_cl_count to 0
        while tk_cl_i < tk_cl_len
            set tk_cl_b to tk_cl_data[tk_cl_i]
            set tk_cl_n to 1
            if tk_cl_b >= 240 then
                set tk_cl_n to 4
            else if tk_cl_b >= 224 then
                set tk_cl_n to 3
            else if tk_cl_b >= 192 then
                set tk_cl_n to 2
            end
            if tk_cl_i + tk_cl_n > tk_cl_len then
                set tk_cl_n to 1
            end
            set tk_cl_i to tk_cl_i + tk_cl_n
            set tk_cl_count to tk_cl_count + 1
        end
        give back tk_cl_count
    end

    to _tk_codepoint_slice(value, start, count)
        if count <= 0 or start < 0 then
            give back ""
        end
        if _tk_host_codepoint_indexed() is yes then
            give back text.slice(value, start, count)
        end
        set tk_cs_chars to _tk_decode_chars(bytes.from_text(value))
        give back _tk_chars_slice_text(tk_cs_chars, start, start + count)
    end

    to _tk_chars_slice_text(chars, start, stop)
        if stop <= start then
            give back ""
        end
        set tk_cst_parts to []
        set tk_cst_i to start
        while tk_cst_i < stop
            append("tk_cst_parts", chars[tk_cst_i])
            set tk_cst_i to tk_cst_i + 1
        end
        give back join(tk_cst_parts, "")
    end

    to _tk_boundary_empty_match_chars(chars, pos, pattern)
        set tk_bemc_prefix to ""
        if pos > 0 then
            set tk_bemc_prefix to chars[pos - 1]
        end
        set tk_bemc_next to ""
        if pos < length(chars) then
            set tk_bemc_next to chars[pos]
        end
        set tk_bemc_ctx to tk_bemc_prefix + tk_bemc_next
        set tk_bemc_wrapped to "\\A(?:"
        if pos > 0 then
            set tk_bemc_wrapped to "\\A[\\s\\S](?:"
        end
        set tk_bemc_wrapped to tk_bemc_wrapped + pattern + ")"
        set tk_bemc_match to nothing
        try
            set tk_bemc_match to regex.match(tk_bemc_ctx, tk_bemc_wrapped)
        catch problem
            _tk_fail("boundary probe failed: " + to_text(problem))
        end
        if tk_bemc_match is nothing then
            give back no
        end
        // Compare match text rather than host-dependent start/finish offsets.
        // A zero-width match after the prefix produces exactly the prefix text;
        // any consuming match adds at least one code point.
        if tk_bemc_match.text is tk_bemc_prefix then
            give back yes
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

    to _tk_codepoint_from_char(character)
        set tk_cfc_data to bytes.from_text(character)
        set tk_cfc_len to length(tk_cfc_data)
        if tk_cfc_len is 1 then
            give back tk_cfc_data[0]
        end
        if tk_cfc_len is 2 then
            give back (tk_cfc_data[0] - 192) * 64 + (tk_cfc_data[1] - 128)
        end
        if tk_cfc_len is 3 then
            give back (tk_cfc_data[0] - 224) * 4096 + (tk_cfc_data[1] - 128) * 64 + (tk_cfc_data[2] - 128)
        end
        if tk_cfc_len is 4 then
            give back (tk_cfc_data[0] - 240) * 262144 + (tk_cfc_data[1] - 128) * 4096 + (tk_cfc_data[2] - 128) * 64 + (tk_cfc_data[3] - 128)
        end
        give back -1
    end

    // One bounded pass over value collecting the set of present codepoints.
    // Every character is sliced as exactly one code point and converted with
    // the module's own UTF-8 decoder, so the result never depends on a host
    // regex engine's indexing model (UTF-16 units, bytes, or code points).
    // Returns overflow: yes when more than limit distinct codepoints are
    // present, so callers can fail closed instead of growing without bound.
    to _tk_present_codepoints(value, limit)
        set tk_pc_seen to collections.defaultdict(nothing)
        set tk_pc_count to 0
        set tk_pc_data to bytes.from_text(value)
        set tk_pc_i to 0
        set tk_pc_len to length(tk_pc_data)
        while tk_pc_i < tk_pc_len
            set tk_pc_b0 to tk_pc_data[tk_pc_i]
            set tk_pc_n to 1
            if tk_pc_b0 >= 240 then
                set tk_pc_n to 4
            else if tk_pc_b0 >= 224 then
                set tk_pc_n to 3
            else if tk_pc_b0 >= 192 then
                set tk_pc_n to 2
            end
            if tk_pc_i + tk_pc_n > tk_pc_len then
                _tk_fail("pattern scan sentinel selection requires valid UTF-8 text")
            end
            set tk_pc_code to tk_pc_b0
            if tk_pc_n is 2 then
                set tk_pc_code to (tk_pc_b0 - 192) * 64 + (tk_pc_data[tk_pc_i + 1] - 128)
            else if tk_pc_n is 3 then
                set tk_pc_code to (tk_pc_b0 - 224) * 4096 + (tk_pc_data[tk_pc_i + 1] - 128) * 64 + (tk_pc_data[tk_pc_i + 2] - 128)
            else if tk_pc_n is 4 then
                set tk_pc_code to (tk_pc_b0 - 240) * 262144 + (tk_pc_data[tk_pc_i + 1] - 128) * 4096 + (tk_pc_data[tk_pc_i + 2] - 128) * 64 + (tk_pc_data[tk_pc_i + 3] - 128)
            end
            set tk_pc_key to to_text(tk_pc_code)
            set tk_pc_entry to collections.get(tk_pc_seen, tk_pc_key)
            set tk_pc_seen to tk_pc_entry.dict
            if tk_pc_entry.value is nothing then
                set tk_pc_seen to collections.put(tk_pc_seen, tk_pc_key, yes)
                set tk_pc_count to tk_pc_count + 1
                if tk_pc_count > limit then
                    give back {seen: tk_pc_seen, count: tk_pc_count, overflow: yes}
                end
            end
            set tk_pc_i to tk_pc_i + tk_pc_n
        end
        give back {seen: tk_pc_seen, count: tk_pc_count, overflow: no}
    end

    to _tk_hex_codepoint_escape(code)
        set tk_hce_digits to "0123456789ABCDEF"
        set tk_hce_out to ""
        set tk_hce_n to code
        if tk_hce_n is 0 then
            give back "0"
        end
        while tk_hce_n > 0
            set tk_hce_rem to tk_hce_n - floor(tk_hce_n / 16) * 16
            set tk_hce_out to text.slice(tk_hce_digits, tk_hce_rem, 1) + tk_hce_out
            set tk_hce_n to floor(tk_hce_n / 16)
        end
        give back tk_hce_out
    end

    to _tk_codepoint_range_pattern(lo, hi)
        if lo is hi then
            give back "\\x{" + _tk_hex_codepoint_escape(lo) + "}"
        end
        give back "[\\x{" + _tk_hex_codepoint_escape(lo) + "}-\\x{" + _tk_hex_codepoint_escape(hi) + "}]"
    end

    // Find a codepoint in [lo, hi] absent from value, given that the number
    // of input characters in that range is known to be less than its size.
    // Each split counts occurrences in the left half with one native regex
    // replacement, so the search is O(log(universe) * input length) with
    // O(1) persistent state and never materializes a per-character map/list.
    to _tk_find_absent_codepoint_range(value, value_chars, lo, hi, occurrences)
        while lo < hi
            set tk_facr_mid to floor((lo + hi) / 2)
            set tk_facr_pattern to _tk_codepoint_range_pattern(lo, tk_facr_mid)
            set tk_facr_stripped to regex.replace(value, tk_facr_pattern, "")
            set tk_facr_left to value_chars - _tk_codepoint_length(tk_facr_stripped)
            set tk_facr_left_size to tk_facr_mid - lo + 1
            if tk_facr_left < tk_facr_left_size then
                set hi to tk_facr_mid
                set occurrences to tk_facr_left
            else
                set lo to tk_facr_mid + 1
                set occurrences to occurrences - tk_facr_left
            end
        end
        give back lo
    end

    // A sentinel is embedded in a regex replacement string as
    // SENTINEL + "$0" + SENTINEL. If the sentinel were an ASCII identifier
    // character, engines that parse "$0A" as the named group "0A" (and "$00"
    // as group 0 followed by "0") would silently drop the match text. Exclude
    // [0-9A-Za-z_] plus the replacement metacharacters '$' and '\\' so "$0"
    // is always parsed as the whole-match reference.
    to _tk_sentinel_code_safe(code)
        if code is 36 or code is 92 or code is 95 then
            give back no
        end
        if code >= 48 and code <= 57 then
            give back no
        end
        if code >= 65 and code <= 90 then
            give back no
        end
        if code >= 97 and code <= 122 then
            give back no
        end
        give back yes
    end

    to _tk_absent_sentinel(value)
        // Bounded, targeted sentinel selection. The preferred probes are
        // checked first. If hostile text contains every fixed probe, binary
        // search the valid Unicode scalar range using occurrence counts from
        // native regex replacement passes: since value has at most
        // MAX_INPUT_LENGTH characters and there are more valid scalars than
        // that, some scalar in a half is always absent. This uses bounded
        // memory and O(log(Unicode) * input length) work rather than building
        // a map/list/sort with one entry per distinct input character. The
        // chosen codepoint is re-verified with an independent text search
        // before use, so a colliding sentinel can never corrupt the scan.
        set tk_as_candidates to ["\uFDD0", "\uFDD1", "\uFDD2", "\uFDE0", "\uE000", "\uE001", "\uF8FF", "\uFFFD", "\u0080", "\u0081", "\u0082", "\u0083", "\u0084", "\u0086", "\u0087", "\u0088", "\u0089", "\u008A", "\u008B", "\u008C", "\u008D", "\u008E", "\u008F", "\u0090", "\u0091", "\u0092", "\u0093", "\u0094", "\u0095", "\u0096", "\u0097", "\u0098", "\u0099", "\u009A", "\u009B", "\u009C", "\u009D", "\u009E", "\u009F", "\u00AD", "\u034F", "\u061C", "\u0700", "\u180E", "\u200B", "\u2060", "\uFEFF", "\uFFF9", "\uFFFA", "\uFFFB"]
        for each tk_as_candidate in tk_as_candidates
            if text.index_of(value, tk_as_candidate) is nothing then
                give back tk_as_candidate
            end
        end
        set tk_as_chars to _tk_codepoint_length(value)
        if tk_as_chars <= MAX_INPUT_LENGTH then
            // Search only safe scalar ranges: exclude '$' (36) and '\\' (92),
            // which have special meaning in replacement strings, and exclude
            // ASCII identifiers [0-9A-Za-z_] so a sentinel followed by "$0"
            // can never be parsed as a named group reference.
            set tk_as_ranges to [[0, 35], [37, 47], [58, 64], [91, 91], [93, 94], [96, 96], [123, 55295], [57344, 1114111]]
            for each tk_as_range in tk_as_ranges
                set tk_as_lo to tk_as_range[0]
                set tk_as_hi to tk_as_range[1]
                set tk_as_size to tk_as_hi - tk_as_lo + 1
                set tk_as_stripped to regex.replace(value, _tk_codepoint_range_pattern(tk_as_lo, tk_as_hi), "")
                set tk_as_occ to tk_as_chars - _tk_codepoint_length(tk_as_stripped)
                if tk_as_occ < tk_as_size then
                    set tk_as_code to _tk_find_absent_codepoint_range(value, tk_as_chars, tk_as_lo, tk_as_hi, tk_as_occ)
                    if _tk_sentinel_code_safe(tk_as_code) is yes then
                        set tk_as_candidate to _tk_utf8_from_codepoint(tk_as_code)
                        if text.index_of(value, tk_as_candidate) is nothing then
                            give back tk_as_candidate
                        end
                    end
                end
            end
        end
        _tk_fail("could not allocate a pattern scan sentinel")
        give back "\uFDD0"
    end

    // Parse a single regex replacement pass where every match was wrapped as
    // SENTINEL + match + SENTINEL. Because the sentinel is absent from the
    // input, streaming the marked text in bounded chunks takes linear work
    // without repeatedly slicing the remaining input. Only odd segments are
    // matches; even segments are gaps and are ignored.
    // Explicit zero-width semantics for match/encode/count modes: only
    // non-empty matches are emitted as tokens; zero-width matches are consumed
    // by the scan and counted against the zero-width budget but never emitted.
    // Split mode keeps regex.split semantics where zero-width matches act as
    // separators, and the split pre-scan counts them as separator boundaries.
    to _tk_marked_chunk_parts(chunk, sentinel)
        set tk_mcp_len to length(chunk)
        if tk_mcp_len is 0 then
            give back [""]
        end
        set tk_mcp_parts to text.split(chunk, sentinel)
        // text.split drops trailing empty segments, so reconstruct the exact
        // segment count from the number of sentinels in the chunk. Counting is
        // required (rather than patching a single leading/trailing empty) so
        // that all-sentinel chunks such as "S", "SS", or a run of adjacent
        // matches split at a chunk boundary keep their parity and multiplicity.
        set tk_mcp_seps to text.count(chunk, sentinel)
        set tk_mcp_want to tk_mcp_seps + 1
        if length(tk_mcp_parts) is 0 then
            set tk_mcp_parts to [""]
        end
        if length(tk_mcp_parts) > tk_mcp_want then
            // Defensive: never emit more segments than sentinels + 1.
            set tk_mcp_trimmed to []
            set tk_mcp_j to 0
            while tk_mcp_j < tk_mcp_want
                append("tk_mcp_trimmed", tk_mcp_parts[tk_mcp_j])
                set tk_mcp_j to tk_mcp_j + 1
            end
            set tk_mcp_parts to tk_mcp_trimmed
        end
        while length(tk_mcp_parts) < tk_mcp_want
            append("tk_mcp_parts", "")
        end
        give back tk_mcp_parts
    end

    to _tk_parse_find_marked(marked, sentinel)
        set tk_pfm_out to []
        set tk_pfm_steps to 0
        set tk_pfm_zero_steps to 0
        set tk_pfm_in_match to no
        set tk_pfm_buf to ""
        set tk_pfm_total to _tk_codepoint_length(marked)
        set tk_pfm_chunk_size to 32768
        set tk_pfm_pos to 0
        while tk_pfm_pos < tk_pfm_total
            set tk_pfm_remaining to tk_pfm_total - tk_pfm_pos
            set tk_pfm_count to tk_pfm_chunk_size
            if tk_pfm_count > tk_pfm_remaining then
                set tk_pfm_count to tk_pfm_remaining
            end
            set tk_pfm_chunk to _tk_codepoint_slice(marked, tk_pfm_pos, tk_pfm_count)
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

    to _tk_pattern_has_zero_width_assertion(pattern)
        set tk_phz_data to bytes.from_text(pattern)
        set tk_phz_escaped to no
        set tk_phz_in_class to no
        for each tk_phz_b in tk_phz_data
            if tk_phz_escaped is yes then
                if tk_phz_in_class is no then
                    if tk_phz_b is 98 or tk_phz_b is 66 or tk_phz_b is 65 or tk_phz_b is 122 or tk_phz_b is 90 then
                        give back yes
                    end
                end
                set tk_phz_escaped to no
            else if tk_phz_b is 92 then
                set tk_phz_escaped to yes
            else if tk_phz_in_class is yes then
                if tk_phz_b is 93 then
                    set tk_phz_in_class to no
                end
            else if tk_phz_b is 91 then
                set tk_phz_in_class to yes
            else if tk_phz_b is 94 or tk_phz_b is 36 then
                give back yes
            end
        end
        give back no
    end

    // Test whether `pattern` can match the empty string exactly at `pos` of
    // `value`. The boundary depends only on whether the position is at the
    // start/end and on the single adjacent characters (word-boundary checks),
    // so a tiny synthetic context with an anchored wrapper is sufficient. No
    // suffix of the full input is constructed.
    to _tk_boundary_empty_match(value, pos, n, pattern)
        set tk_bem_prefix to ""
        if pos > 0 then
            set tk_bem_prefix to text.slice(value, pos - 1, 1)
        end
        set tk_bem_next to ""
        if pos < n then
            set tk_bem_next to text.slice(value, pos, 1)
        end
        set tk_bem_ctx to tk_bem_prefix + tk_bem_next
        set tk_bem_wrapped to "\\A(?:"
        if pos > 0 then
            set tk_bem_wrapped to "\\A[\\s\\S](?:"
        end
        set tk_bem_wrapped to tk_bem_wrapped + pattern + ")"
        set tk_bem_match to nothing
        try
            set tk_bem_match to regex.match(tk_bem_ctx, tk_bem_wrapped)
        catch problem
            // The pattern already passed validation, so a probe failure is an
            // unexpected engine/runtime fault. Fail closed instead of silently
            // dropping a boundary-empty separator and corrupting split output.
            _tk_fail("boundary probe failed: " + to_text(problem))
        end
        if tk_bem_match is nothing then
            give back no
        end
        if tk_bem_match.text is tk_bem_prefix then
            give back yes
        end
        give back no
    end

    to _tk_branch_zero_width_match(branch)
        for each tk_bzw_sample in ["", "a", " ", "aa", "é😀"]
            set tk_bzw_match to nothing
            try
                set tk_bzw_match to regex.match(tk_bzw_sample, branch)
            catch problem
                give back no
            end
            if tk_bzw_match is not nothing then
                if tk_bzw_match.start is tk_bzw_match.finish then
                    give back yes
                end
            end
        end
        give back no
    end

    // Conservative transform of a nullable top-level alternation branch into a
    // pattern matching the same branch constrained to consume at least one
    // character. Unsupported shapes fail closed by returning ok: no.
    to _tk_branch_nonempty_variant(branch)
        if _tk_branch_zero_width_match(branch) is no then
            give back {ok: yes, pattern: branch}
        end
        set tk_bnv_n to length(branch)
        set tk_bnv_i to 0
        set tk_bnv_atoms to []
        while tk_bnv_i < tk_bnv_n
            set tk_bnv_atom to _tk_atom_at(branch, tk_bnv_i)
            if tk_bnv_atom.next <= tk_bnv_i then
                give back {ok: no, pattern: ""}
            end
            set tk_bnv_raw to tk_bnv_atom.raw
            set tk_bnv_orig_raw to tk_bnv_atom.raw
            set tk_bnv_sig to tk_bnv_atom.sig
            set tk_bnv_fixed to no
            if tk_bnv_sig is "group" then
                set tk_bnv_gstart to 1
                if length(tk_bnv_raw) >= 3 then
                    if text.slice(tk_bnv_raw, 1, 2) is "?:" then
                        set tk_bnv_gstart to 3
                    end
                end
                if length(tk_bnv_raw) < tk_bnv_gstart + 2 then
                    give back {ok: no, pattern: ""}
                end
                set tk_bnv_content to text.slice(tk_bnv_raw, tk_bnv_gstart, length(tk_bnv_raw) - tk_bnv_gstart - 1)
                set tk_bnv_gm to nothing
                try
                    set tk_bnv_gm to regex.match("", tk_bnv_content)
                catch problem
                    give back {ok: no, pattern: ""}
                end
                if tk_bnv_gm is not nothing then
                    // A nullable grouped atom (such as (a*)) must itself be
                    // rewritten to a non-empty group variant. Nested top-level
                    // alternation inside the group fails closed.
                    if length(_tk_pattern_top_level_branches(tk_bnv_content)) > 1 then
                        give back {ok: no, pattern: ""}
                    end
                    set tk_bnv_opener to text.slice(tk_bnv_raw, 0, tk_bnv_gstart)
                    set tk_bnv_saved_n to tk_bnv_n
                    set tk_bnv_saved_i to tk_bnv_i
                    set tk_bnv_saved_atoms to tk_bnv_atoms
                    set tk_bnv_saved_raw to tk_bnv_raw
                    set tk_bnv_saved_orig to tk_bnv_orig_raw
                    set tk_bnv_saved_sig to tk_bnv_sig
                    set tk_bnv_saved_fixed to tk_bnv_fixed
                    set tk_bnv_saved_next to tk_bnv_atom.next
                    set tk_bnv_inner to _tk_branch_nonempty_variant(tk_bnv_content)
                    set tk_bnv_n to tk_bnv_saved_n
                    set tk_bnv_i to tk_bnv_saved_i
                    set tk_bnv_atoms to tk_bnv_saved_atoms
                    set tk_bnv_raw to tk_bnv_saved_raw
                    set tk_bnv_orig_raw to tk_bnv_saved_orig
                    set tk_bnv_sig to tk_bnv_saved_sig
                    set tk_bnv_fixed to tk_bnv_saved_fixed
                    set tk_bnv_atom to {sig: tk_bnv_saved_sig, raw: tk_bnv_saved_raw, next: tk_bnv_saved_next}
                    if tk_bnv_inner.ok is no then
                        give back {ok: no, pattern: ""}
                    end
                    set tk_bnv_raw to tk_bnv_opener + tk_bnv_inner.pattern + ")"
                    set tk_bnv_fixed to yes
                end
            end
            set tk_bnv_consuming to yes
            if tk_bnv_sig is "anchor" then
                set tk_bnv_consuming to no
            end
            set tk_bnv_qraw to ""
            set tk_bnv_kind to "one"
            set tk_bnv_after to tk_bnv_atom.next
            set tk_bnv_qb to nothing
            if tk_bnv_after < tk_bnv_n then
                set tk_bnv_ch to text.slice(branch, tk_bnv_after, 1)
                if tk_bnv_ch is "*" or tk_bnv_ch is "+" or tk_bnv_ch is "?" then
                    set tk_bnv_qstop to tk_bnv_after + 1
                    if tk_bnv_qstop < tk_bnv_n then
                        set tk_bnv_nxt to text.slice(branch, tk_bnv_qstop, 1)
                        if tk_bnv_nxt is "?" or tk_bnv_nxt is "+" then
                            set tk_bnv_qstop to tk_bnv_qstop + 1
                        end
                    end
                    set tk_bnv_qraw to text.slice(branch, tk_bnv_after, tk_bnv_qstop - tk_bnv_after)
                    if tk_bnv_ch is "*" then
                        set tk_bnv_kind to "star"
                    else if tk_bnv_ch is "?" then
                        set tk_bnv_kind to "opt"
                    else
                        set tk_bnv_kind to "plus"
                    end
                    set tk_bnv_after to tk_bnv_qstop
                else if tk_bnv_ch is "{" then
                    set tk_bnv_qb to _tk_brace_quantifier(branch, tk_bnv_after)
                    if tk_bnv_qb.valid is no then
                        give back {ok: no, pattern: ""}
                    end
                    set tk_bnv_qraw to text.slice(branch, tk_bnv_after, tk_bnv_qb.stop - tk_bnv_after)
                    set tk_bnv_kind to "brace"
                    set tk_bnv_after to tk_bnv_qb.stop
                end
            end
            set tk_bnv_optional to no
            set tk_bnv_forced to ""
            set tk_bnv_contribute to no
            if tk_bnv_kind is "star" or tk_bnv_kind is "opt" then
                set tk_bnv_optional to yes
                if tk_bnv_consuming is yes then
                    set tk_bnv_contribute to yes
                    if tk_bnv_kind is "star" then
                        set tk_bnv_forced to "+" + text.slice(tk_bnv_qraw, 1, length(tk_bnv_qraw) - 1)
                    else
                        set tk_bnv_forced to ""
                    end
                end
            else if tk_bnv_kind is "one" and tk_bnv_fixed is yes then
                set tk_bnv_optional to yes
                set tk_bnv_contribute to yes
                set tk_bnv_forced to ""
            else if tk_bnv_kind is "plus" and tk_bnv_fixed is yes then
                set tk_bnv_optional to yes
                set tk_bnv_contribute to yes
                set tk_bnv_forced to tk_bnv_qraw
            else if tk_bnv_kind is "brace" then
                set tk_bnv_minv to 0
                if length(tk_bnv_qb.min) > 0 then
                    set tk_bnv_minv to _tk_parse_bounded_digits(tk_bnv_qb.min, MAX_QUANTIFIER)
                end
                if tk_bnv_minv is 0 then
                    set tk_bnv_optional to yes
                    if tk_bnv_consuming is yes then
                        set tk_bnv_max_ok to yes
                        if tk_bnv_qb.comma is no then
                            set tk_bnv_max_ok to no
                        end
                        if length(tk_bnv_qb.max) > 0 then
                            if _tk_parse_bounded_digits(tk_bnv_qb.max, MAX_QUANTIFIER) is 0 then
                                set tk_bnv_max_ok to no
                            end
                        end
                        if tk_bnv_max_ok is yes then
                            set tk_bnv_contribute to yes
                            set tk_bnv_suffix to text.slice(branch, tk_bnv_qb.close + 1, tk_bnv_qb.stop - tk_bnv_qb.close - 1)
                            if length(tk_bnv_qb.max) > 0 then
                                set tk_bnv_forced to "{" + "1," + tk_bnv_qb.max + "}" + tk_bnv_suffix
                            else
                                set tk_bnv_forced to "{1,}" + tk_bnv_suffix
                            end
                        end
                    end
                else if tk_bnv_fixed is yes then
                    set tk_bnv_optional to yes
                    set tk_bnv_contribute to yes
                    set tk_bnv_forced to tk_bnv_qraw
                end
            end
            if tk_bnv_optional is no and tk_bnv_consuming is yes then
                give back {ok: no, pattern: ""}
            end
            append("tk_bnv_atoms", {raw: tk_bnv_raw, orig: tk_bnv_orig_raw, quant: tk_bnv_qraw, contribute: tk_bnv_contribute, forced: tk_bnv_forced})
            set tk_bnv_i to tk_bnv_after
        end
        set tk_bnv_variants to []
        set tk_bnv_ai to 0
        while tk_bnv_ai < length(tk_bnv_atoms)
            if tk_bnv_atoms[tk_bnv_ai].contribute is yes then
                set tk_bnv_parts to []
                set tk_bnv_j to 0
                while tk_bnv_j < length(tk_bnv_atoms)
                    set tk_bnv_b to tk_bnv_atoms[tk_bnv_j]
                    if tk_bnv_j is tk_bnv_ai then
                        append("tk_bnv_parts", tk_bnv_b.raw + tk_bnv_b.forced)
                    else
                        append("tk_bnv_parts", tk_bnv_b.orig + tk_bnv_b.quant)
                    end
                    set tk_bnv_j to tk_bnv_j + 1
                end
                append("tk_bnv_variants", join(tk_bnv_parts, ""))
            end
            set tk_bnv_ai to tk_bnv_ai + 1
        end
        if length(tk_bnv_variants) is 0 then
            give back {ok: no, pattern: ""}
        end
        if length(tk_bnv_variants) is 1 then
            give back {ok: yes, pattern: tk_bnv_variants[0]}
        end
        give back {ok: yes, pattern: "(?:" + join(tk_bnv_variants, "|") + ")"}
    end

    // Build a non-empty-preferring variant of a top-level alternation whose
    // earlier branch can match zero-width. This lets split mode reproduce
    // Python's empty-then-nonempty retry at the same boundary; patterns
    // without that shadow keep the original linear path untouched.
    to _tk_alt_python_variant(pattern)
        set tk_apv_branches to _tk_pattern_top_level_branches(pattern)
        if length(tk_apv_branches) < 2 then
            give back {ok: no, pattern: ""}
        end
        set tk_apv_shadow to no
        set tk_apv_i to 0
        while tk_apv_i < length(tk_apv_branches) - 1
            if _tk_branch_zero_width_match(tk_apv_branches[tk_apv_i]) is yes then
                set tk_apv_shadow to yes
                break
            end
            set tk_apv_i to tk_apv_i + 1
        end
        if tk_apv_shadow is no then
            give back {ok: no, pattern: ""}
        end
        set tk_apv_out to []
        for each tk_apv_branch in tk_apv_branches
            set tk_apv_res to _tk_branch_nonempty_variant(tk_apv_branch)
            if tk_apv_res.ok is no then
                give back {ok: no, pattern: ""}
            end
            append("tk_apv_out", tk_apv_res.pattern)
        end
        set tk_apv_variant to join(tk_apv_out, "|")
        if length(tk_apv_variant) > MAX_PATTERN_LENGTH then
            give back {ok: no, pattern: ""}
        end
        set tk_apv_m to nothing
        try
            set tk_apv_m to regex.match("", tk_apv_variant)
        catch problem
            give back {ok: no, pattern: ""}
        end
        if tk_apv_m is not nothing then
            give back {ok: no, pattern: ""}
        end
        give back {ok: yes, pattern: tk_apv_variant}
    end

    to _tk_marked_match_ranges(marked, sentinel, cap)
        set tk_mmr_ranges to []
        set tk_mmr_seg to 0
        set tk_mmr_seg_len to 0
        set tk_mmr_seg_start to 0
        set tk_mmr_cp to _tk_host_codepoint_indexed()
        set tk_mmr_total to _tk_codepoint_length(marked)
        // Pre-count sentinels (one sentinel per boundary) before materializing
        // any range pairs, so an oversized match stream fails closed without
        // allocating a huge range list.
        set tk_mmr_seps to text.count(marked, sentinel)
        if tk_mmr_seps > cap * 2 then
            _tk_fail("split_pattern result exceeds the maximum token budget of " + to_text(MAX_TOKENS))
        end
        set tk_mmr_chunk_size to 32768
        set tk_mmr_pos to 0
        while tk_mmr_pos < tk_mmr_total
            set tk_mmr_remaining to tk_mmr_total - tk_mmr_pos
            set tk_mmr_count to tk_mmr_chunk_size
            if tk_mmr_count > tk_mmr_remaining then
                set tk_mmr_count to tk_mmr_remaining
            end
            set tk_mmr_chunk to _tk_codepoint_slice(marked, tk_mmr_pos, tk_mmr_count)
            set tk_mmr_parts to _tk_marked_chunk_parts(tk_mmr_chunk, sentinel)
            set tk_mmr_j to 0
            while tk_mmr_j < length(tk_mmr_parts)
                set tk_mmr_len to length(tk_mmr_parts[tk_mmr_j])
                if tk_mmr_cp is no then
                    set tk_mmr_len to _tk_codepoint_length(tk_mmr_parts[tk_mmr_j])
                end
                set tk_mmr_seg_len to tk_mmr_seg_len + tk_mmr_len
                if tk_mmr_j < length(tk_mmr_parts) - 1 then
                    if tk_mmr_seg % 2 is 1 then
                        append("tk_mmr_ranges", [tk_mmr_seg_start, tk_mmr_seg_start + tk_mmr_seg_len])
                        if length(tk_mmr_ranges) > cap then
                            _tk_fail("split_pattern result exceeds the maximum token budget of " + to_text(MAX_TOKENS))
                        end
                    end
                    set tk_mmr_seg_start to tk_mmr_seg_start + tk_mmr_seg_len
                    set tk_mmr_seg_len to 0
                    set tk_mmr_seg to tk_mmr_seg + 1
                end
                set tk_mmr_j to tk_mmr_j + 1
            end
            set tk_mmr_pos to tk_mmr_pos + tk_mmr_count
        end
        if tk_mmr_seg % 2 is 1 then
            append("tk_mmr_ranges", [tk_mmr_seg_start, tk_mmr_seg_start + tk_mmr_seg_len])
            if length(tk_mmr_ranges) > cap then
                _tk_fail("split_pattern result exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
        end
        give back tk_mmr_ranges
    end

    to _tk_regex_split_alt_compat(value, pattern, nonempty_pattern)
        give back _tk_regex_split_alt_compat_capped(value, pattern, nonempty_pattern, MAX_TOKENS)
    end

    to _tk_regex_split_alt_compat_capped(value, pattern, nonempty_pattern, cap)
        set tk_rsa_sentinel to _tk_absent_sentinel(value)
        set tk_rsa_marked_orig to regex.replace(value, pattern, tk_rsa_sentinel + "$0" + tk_rsa_sentinel)
        set tk_rsa_orig to _tk_marked_match_ranges(tk_rsa_marked_orig, tk_rsa_sentinel, cap)
        set tk_rsa_marked_ne to regex.replace(value, nonempty_pattern, tk_rsa_sentinel + "$0" + tk_rsa_sentinel)
        set tk_rsa_ne to _tk_marked_match_ranges(tk_rsa_marked_ne, tk_rsa_sentinel, cap)
        set tk_rsa_merged to []
        set tk_rsa_oi to 0
        set tk_rsa_ni to 0
        set tk_rsa_cursor to 0
        set tk_rsa_no to length(tk_rsa_orig)
        set tk_rsa_nn to length(tk_rsa_ne)
        while tk_rsa_oi < tk_rsa_no or tk_rsa_ni < tk_rsa_nn
            while tk_rsa_oi < tk_rsa_no
                if tk_rsa_orig[tk_rsa_oi][0] >= tk_rsa_cursor then
                    break
                end
                set tk_rsa_oi to tk_rsa_oi + 1
            end
            while tk_rsa_ni < tk_rsa_nn
                if tk_rsa_ne[tk_rsa_ni][0] >= tk_rsa_cursor then
                    break
                end
                set tk_rsa_ni to tk_rsa_ni + 1
            end
            if tk_rsa_oi >= tk_rsa_no and tk_rsa_ni >= tk_rsa_nn then
                break
            end
            set tk_rsa_os to -1
            if tk_rsa_oi < tk_rsa_no then
                set tk_rsa_os to tk_rsa_orig[tk_rsa_oi][0]
            end
            set tk_rsa_es to -1
            if tk_rsa_ni < tk_rsa_nn then
                set tk_rsa_es to tk_rsa_ne[tk_rsa_ni][0]
            end
            if tk_rsa_os >= 0 and (tk_rsa_es < 0 or tk_rsa_os < tk_rsa_es) then
                set tk_rsa_o to tk_rsa_orig[tk_rsa_oi]
                append("tk_rsa_merged", tk_rsa_o)
                _tk_split_budget_guard(tk_rsa_merged, cap)
                if tk_rsa_o[1] > tk_rsa_o[0] then
                    set tk_rsa_cursor to tk_rsa_o[1]
                end
                set tk_rsa_oi to tk_rsa_oi + 1
            else if tk_rsa_es >= 0 and (tk_rsa_os < 0 or tk_rsa_es < tk_rsa_os) then
                set tk_rsa_e to tk_rsa_ne[tk_rsa_ni]
                append("tk_rsa_merged", tk_rsa_e)
                _tk_split_budget_guard(tk_rsa_merged, cap)
                set tk_rsa_cursor to tk_rsa_e[1]
                set tk_rsa_ni to tk_rsa_ni + 1
            else
                set tk_rsa_o to tk_rsa_orig[tk_rsa_oi]
                set tk_rsa_e to tk_rsa_ne[tk_rsa_ni]
                if tk_rsa_o[1] > tk_rsa_o[0] then
                    append("tk_rsa_merged", tk_rsa_o)
                    _tk_split_budget_guard(tk_rsa_merged, cap)
                    set tk_rsa_cursor to tk_rsa_o[1]
                else
                    append("tk_rsa_merged", tk_rsa_o)
                    append("tk_rsa_merged", tk_rsa_e)
                    _tk_split_budget_guard(tk_rsa_merged, cap)
                    set tk_rsa_cursor to tk_rsa_e[1]
                end
                set tk_rsa_oi to tk_rsa_oi + 1
                set tk_rsa_ni to tk_rsa_ni + 1
            end
        end
        set tk_rsa_chars to _tk_decode_chars(bytes.from_text(value))
        set tk_rsa_n to length(tk_rsa_chars)
        set tk_rsa_parts to []
        set tk_rsa_prev_end to 0
        set tk_rsa_prev_nonempty to no
        set tk_rsa_mi to 0
        while tk_rsa_mi < length(tk_rsa_merged)
            set tk_rsa_s to tk_rsa_merged[tk_rsa_mi][0]
            set tk_rsa_end to tk_rsa_merged[tk_rsa_mi][1]
            set tk_rsa_gap to ""
            if tk_rsa_s > tk_rsa_prev_end then
                set tk_rsa_gap to _tk_chars_slice_text(tk_rsa_chars, tk_rsa_prev_end, tk_rsa_s)
            end
            if tk_rsa_prev_nonempty is yes then
                set tk_rsa_need_boundary to yes
                if tk_rsa_s is tk_rsa_prev_end and tk_rsa_end is tk_rsa_s then
                    set tk_rsa_need_boundary to no
                end
                if tk_rsa_need_boundary is yes then
                    if _tk_boundary_empty_match_chars(tk_rsa_chars, tk_rsa_prev_end, pattern) is yes then
                        append("tk_rsa_parts", "")
                        _tk_split_budget_guard(tk_rsa_parts, cap)
                    end
                end
            end
            append("tk_rsa_parts", tk_rsa_gap)
            _tk_split_budget_guard(tk_rsa_parts, cap)
            if tk_rsa_end > tk_rsa_s then
                set tk_rsa_prev_end to tk_rsa_end
                set tk_rsa_prev_nonempty to yes
            else
                set tk_rsa_prev_end to tk_rsa_s
                set tk_rsa_prev_nonempty to no
            end
            set tk_rsa_mi to tk_rsa_mi + 1
        end
        set tk_rsa_gap to ""
        if tk_rsa_prev_end < tk_rsa_n then
            set tk_rsa_gap to _tk_chars_slice_text(tk_rsa_chars, tk_rsa_prev_end, tk_rsa_n)
        end
        if tk_rsa_prev_nonempty is yes then
            if _tk_boundary_empty_match_chars(tk_rsa_chars, tk_rsa_prev_end, pattern) is yes then
                append("tk_rsa_parts", "")
                _tk_split_budget_guard(tk_rsa_parts, cap)
            end
        end
        append("tk_rsa_parts", tk_rsa_gap)
        _tk_split_budget_guard(tk_rsa_parts, cap)
        give back tk_rsa_parts
    end

    to _tk_regex_split_compat(value, pattern)
        // Python-style re.split (and the tiktoken split contract) keeps a
        // zero-width separator immediately after a non-empty match, while
        // Rust's regex replacement/find iterator skips it. Run one linear
        // marked regex.replace pass over the whole input, stream its sentinel
        // segments, and reinsert those skipped empty separators using a tiny
        // boundary probe. No full-input suffix is ever sliced per match.
        set tk_rsc_alt to _tk_alt_python_variant(pattern)
        if tk_rsc_alt.ok is yes then
            give back _tk_regex_split_alt_compat_capped(value, pattern, tk_rsc_alt.pattern, MAX_TOKENS + 2)
        end
        give back _tk_regex_split_compat_plain(value, pattern, MAX_TOKENS + 2)
    end

    to _tk_regex_split_compat_plain(value, pattern, cap)
        set tk_rsc_chars to _tk_decode_chars(bytes.from_text(value))
        set tk_rsc_cp to _tk_host_codepoint_indexed()
        set tk_rsc_n to length(tk_rsc_chars)
        set tk_rsc_sentinel to _tk_absent_sentinel(value)
        set tk_rsc_marked to regex.replace(value, pattern, tk_rsc_sentinel + "$0" + tk_rsc_sentinel)
        set tk_rsc_unconditional to no
        set tk_rsc_empty to regex.match("", pattern)
        if tk_rsc_empty is not nothing then
            if tk_rsc_empty.start is 0 and tk_rsc_empty.finish is 0 then
                if _tk_pattern_has_zero_width_assertion(pattern) is no then
                    set tk_rsc_unconditional to yes
                end
            end
        end
        set tk_rsc_parts to []
        set tk_rsc_seg to 0
        set tk_rsc_seg_len to 0
        set tk_rsc_gap_chunks to []
        set tk_rsc_prev_nonempty to no
        set tk_rsc_prev_end to 0
        set tk_rsc_next_pos to 0
        set tk_rsc_total to _tk_codepoint_length(tk_rsc_marked)
        set tk_rsc_chunk_size to 32768
        set tk_rsc_pos to 0
        while tk_rsc_pos < tk_rsc_total
            set tk_rsc_remaining to tk_rsc_total - tk_rsc_pos
            set tk_rsc_count to tk_rsc_chunk_size
            if tk_rsc_count > tk_rsc_remaining then
                set tk_rsc_count to tk_rsc_remaining
            end
            set tk_rsc_chunk to _tk_codepoint_slice(tk_rsc_marked, tk_rsc_pos, tk_rsc_count)
            set tk_rsc_chunk_parts to _tk_marked_chunk_parts(tk_rsc_chunk, tk_rsc_sentinel)
            set tk_rsc_j to 0
            while tk_rsc_j < length(tk_rsc_chunk_parts)
                set tk_rsc_part to tk_rsc_chunk_parts[tk_rsc_j]
                set tk_rsc_part_len to length(tk_rsc_part)
                if tk_rsc_cp is no then
                    set tk_rsc_part_len to _tk_codepoint_length(tk_rsc_part)
                end
                set tk_rsc_seg_len to tk_rsc_seg_len + tk_rsc_part_len
                if tk_rsc_seg % 2 is 0 then
                    if tk_rsc_part_len > 0 then
                        append("tk_rsc_gap_chunks", tk_rsc_part)
                    end
                end
                set tk_rsc_has_next to no
                if tk_rsc_j < length(tk_rsc_chunk_parts) - 1 then
                    set tk_rsc_has_next to yes
                end
                if tk_rsc_has_next is yes then
                    // A sentinel ends this segment and starts the next one.
                    if tk_rsc_seg % 2 is 0 then
                        set tk_rsc_candidate to no
                        if tk_rsc_seg > 0 and tk_rsc_prev_nonempty is yes and tk_rsc_seg_len > 0 then
                            set tk_rsc_candidate to yes
                        end
                        if tk_rsc_candidate is yes then
                            set tk_rsc_insert_empty to tk_rsc_unconditional
                            if tk_rsc_insert_empty is no then
                                if _tk_boundary_empty_match_chars(tk_rsc_chars, tk_rsc_prev_end, pattern) is yes then
                                    set tk_rsc_insert_empty to yes
                                end
                            end
                            if tk_rsc_insert_empty is yes then
                                append("tk_rsc_parts", "")
                                _tk_split_budget_guard(tk_rsc_parts, cap)
                            end
                        end
                        set tk_rsc_gap_text to ""
                        if length(tk_rsc_gap_chunks) is 1 then
                            set tk_rsc_gap_text to tk_rsc_gap_chunks[0]
                        else if length(tk_rsc_gap_chunks) > 1 then
                            set tk_rsc_gap_text to join(tk_rsc_gap_chunks, "")
                        end
                        append("tk_rsc_parts", tk_rsc_gap_text)
                        _tk_split_budget_guard(tk_rsc_parts, cap)
                        set tk_rsc_next_pos to tk_rsc_next_pos + tk_rsc_seg_len
                        set tk_rsc_prev_nonempty to no
                    else
                        set tk_rsc_prev_end to tk_rsc_next_pos + tk_rsc_seg_len
                        set tk_rsc_next_pos to tk_rsc_prev_end
                        set tk_rsc_prev_nonempty to no
                        if tk_rsc_seg_len > 0 then
                            set tk_rsc_prev_nonempty to yes
                        end
                    end
                    set tk_rsc_seg to tk_rsc_seg + 1
                    set tk_rsc_seg_len to 0
                    set tk_rsc_gap_chunks to []
                end
                set tk_rsc_j to tk_rsc_j + 1
            end
            set tk_rsc_pos to tk_rsc_pos + tk_rsc_count
        end
        // Finalize the trailing segment (gap after the last match).
        if tk_rsc_seg % 2 is 0 then
            if tk_rsc_seg > 0 and tk_rsc_prev_nonempty is yes then
                set tk_rsc_insert_empty to tk_rsc_unconditional
                if tk_rsc_insert_empty is no then
                    if _tk_boundary_empty_match_chars(tk_rsc_chars, tk_rsc_prev_end, pattern) is yes then
                        set tk_rsc_insert_empty to yes
                    end
                end
                if tk_rsc_insert_empty is yes then
                    append("tk_rsc_parts", "")
                end
            end
            set tk_rsc_gap_text to ""
            if length(tk_rsc_gap_chunks) is 1 then
                set tk_rsc_gap_text to tk_rsc_gap_chunks[0]
            else if length(tk_rsc_gap_chunks) > 1 then
                set tk_rsc_gap_text to join(tk_rsc_gap_chunks, "")
            end
            append("tk_rsc_parts", tk_rsc_gap_text)
        end
        _tk_split_budget_guard(tk_rsc_parts, cap)
        give back tk_rsc_parts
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
    // Used by split mode, so zero-width matches are counted as separator
    // boundaries just like regex.split treats them; match mode never calls
    // this scanner and drops zero-width matches during _tk_parse_find_marked.
    to _tk_count_capture_groups(pattern)
        set tk_ccg_count to 0
        set tk_ccg_i to 0
        set tk_ccg_n to length(pattern)
        set tk_ccg_escaped to no
        set tk_ccg_in_class to no
        while tk_ccg_i < tk_ccg_n
            set tk_ccg_ch to text.slice(pattern, tk_ccg_i, 1)
            if tk_ccg_escaped is yes then
                set tk_ccg_escaped to no
            else if tk_ccg_in_class is yes then
                if tk_ccg_ch is "\\" then
                    set tk_ccg_escaped to yes
                else if tk_ccg_ch is "]" then
                    set tk_ccg_in_class to no
                end
            else if tk_ccg_ch is "\\" then
                set tk_ccg_escaped to yes
            else if tk_ccg_ch is "[" then
                set tk_ccg_in_class to yes
            else if tk_ccg_ch is "(" then
                if tk_ccg_i + 1 < tk_ccg_n then
                    if text.slice(pattern, tk_ccg_i + 1, 1) is not "?" then
                        set tk_ccg_count to tk_ccg_count + 1
                    end
                else
                    set tk_ccg_count to tk_ccg_count + 1
                end
            end
            set tk_ccg_i to tk_ccg_i + 1
        end
        give back tk_ccg_count
    end

    to _tk_scan_marked_capped(marked, sentinel, cap, weight)
        set tk_smc_count to 0
        set tk_smc_units to 0
        set tk_smc_in_match to no
        set tk_smc_len to 0
        set tk_smc_cp to _tk_host_codepoint_indexed()
        set tk_smc_total to _tk_codepoint_length(marked)
        set tk_smc_chunk_size to 32768
        set tk_smc_pos to 0
        while tk_smc_pos < tk_smc_total
            set tk_smc_remaining to tk_smc_total - tk_smc_pos
            set tk_smc_count_chunk to tk_smc_chunk_size
            if tk_smc_count_chunk > tk_smc_remaining then
                set tk_smc_count_chunk to tk_smc_remaining
            end
            set tk_smc_chunk to _tk_codepoint_slice(marked, tk_smc_pos, tk_smc_count_chunk)
            set tk_smc_parts to _tk_marked_chunk_parts(tk_smc_chunk, sentinel)
            set tk_smc_j to 0
            while tk_smc_j < length(tk_smc_parts)
                set tk_smc_part to tk_smc_parts[tk_smc_j]
                set tk_smc_part_len to length(tk_smc_part)
                if tk_smc_cp is no then
                    set tk_smc_part_len to _tk_codepoint_length(tk_smc_part)
                end
                if tk_smc_j is 0 then
                    if tk_smc_in_match then
                        set tk_smc_len to tk_smc_len + tk_smc_part_len
                        if tk_smc_len > MAX_REGEX_MATCH_CHARS then
                            _tk_fail("pattern match exceeded the maximum per-match character budget of " + to_text(MAX_REGEX_MATCH_CHARS))
                        end
                    end
                else if tk_smc_in_match then
                    set tk_smc_count to tk_smc_count + 1
                    set tk_smc_units to tk_smc_units + weight
                    if tk_smc_units > cap then
                        give back {count: cap, capped: yes}
                    end
                    set tk_smc_in_match to no
                    set tk_smc_len to 0
                else
                    set tk_smc_in_match to yes
                    set tk_smc_len to tk_smc_part_len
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
            set tk_smc_units to tk_smc_units + weight
            if tk_smc_units > cap then
                give back {count: cap, capped: yes}
            end
        end
        give back {count: tk_smc_count, capped: no}
    end

    to _tk_count_pattern_matches_capped(value, pattern, cap, message)
        _tk_guard_pattern_input(value, pattern)
        // Do not special-case empty input here: the selected split path still
        // runs its regex pass over "" and a zero-width pattern produces a
        // separator boundary there. Counting through the same marked scan
        // keeps the pre-scan budget/semantics in parity with split mode; any
        // empty edge pieces are trimmed only after this guard pass.
        set tk_cpm_sentinel to _tk_absent_sentinel(value)
        set tk_cpm_marked to regex.replace(value, pattern, tk_cpm_sentinel + "$0" + tk_cpm_sentinel)
        // split output does not emit capture groups, so each match counts as
        // exactly one token against the split result budget.
        // A match stream of M produces at most M + 1 raw split parts, and edge
        // trimming removes at most two leading/trailing empty parts. Reject
        // only once even the trimmed result must exceed cap (M - 1 > cap), so
        // delimiter-only inputs whose trimmed result is empty are not falsely
        // rejected at the budget boundary. The post-trim limit in
        // split_pattern still enforces the exact trimmed-output budget.
        set tk_cpm_weight to 1
        set tk_cpm_scan to _tk_scan_marked_capped(tk_cpm_marked, tk_cpm_sentinel, cap + 1, tk_cpm_weight)
        if tk_cpm_scan.capped is yes then
            _tk_fail(message)
        end
        give back tk_cpm_scan.count
    end

    to _tk_is_whitespace_char(character)
        give back text.index_of(WHITESPACE_CHARS, character) is not nothing
    end

    to _tk_char_kind(character, cache, cache_count)
        set tk_ck_entry to collections.get(cache, character)
        set tk_ck_cached to tk_ck_entry.value
        set tk_ck_cache to tk_ck_entry.dict
        if tk_ck_cached is not nothing then
            give back {kind: tk_ck_cached, cache: tk_ck_cache, count: cache_count, miss: no}
        end
        set tk_ck_kind to "other"
        if _tk_is_whitespace_char(character) then
            set tk_ck_kind to "space"
        else if regex.is_match(character, "\\pL") then
            set tk_ck_kind to "letter"
        else if regex.is_match(character, "\\pN") then
            set tk_ck_kind to "number"
        end
        set tk_ck_count to cache_count
        if tk_ck_count < MAX_CHAR_KIND_CACHE then
            set tk_ck_cache to collections.put(tk_ck_cache, character, tk_ck_kind)
            set tk_ck_count to tk_ck_count + 1
        end
        give back {kind: tk_ck_kind, cache: tk_ck_cache, count: tk_ck_count, miss: yes}
    end

    to _tk_char_kind_state(character, state, label)
        set tk_cks_cache to collections.defaultdict(nothing)
        set tk_cks_count to 0
        set tk_cks_misses to 0
        if is_list(state) then
            if length(state) >= 3 then
                set tk_cks_cache to state[0]
                set tk_cks_count to state[1]
                set tk_cks_misses to state[2]
            end
        else if is_record(state) then
            if "cache" is in keys(state) then
                set tk_cks_cache to state.cache
            end
            if "count" is in keys(state) then
                set tk_cks_count to state.count
            end
            if "misses" is in keys(state) then
                set tk_cks_misses to state.misses
            end
        end
        set tk_cks_entry to _tk_char_kind(character, tk_cks_cache, tk_cks_count)
        set tk_cks_cache to tk_cks_entry.cache
        set tk_cks_count to tk_cks_entry.count
        if tk_cks_entry.miss is yes then
            set tk_cks_misses to tk_cks_misses + 1
            if tk_cks_misses > MAX_CHAR_KIND_BUDGET then
                _tk_fail(label + " exceeds the maximum distinct non-ASCII character budget of " + to_text(MAX_CHAR_KIND_BUDGET))
            end
        end
        set tk_cks_next to [tk_cks_cache, tk_cks_count, tk_cks_misses]
        give back {kind: tk_cks_entry.kind, state: tk_cks_next, cache: tk_cks_cache, count: tk_cks_count, miss: tk_cks_entry.miss}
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
        // Precompute the 128-entry ASCII class table once per call so the
        // scanning loop below does not pay a per-byte helper call; long ASCII
        // inputs otherwise spend most of their time in classification calls.
        set tk_ab_kinds to []
        set tk_ab_ki to 0
        while tk_ab_ki < 128
            append("tk_ab_kinds", _tk_ascii_kind(tk_ab_ki))
            set tk_ab_ki to tk_ab_ki + 1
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
                    set tk_ab_kind to tk_ab_kinds[data[tk_ab_j]]
                end
                if tk_ab_kind is "letter" then
                    set tk_ab_end to tk_ab_j
                    while tk_ab_end < tk_ab_len
                        if tk_ab_kinds[data[tk_ab_end]] is not "letter" then
                            break
                        end
                        set tk_ab_end to tk_ab_end + 1
                    end
                    set tk_ab_advance to tk_ab_end - tk_ab_i
                else if tk_ab_kind is "number" then
                    set tk_ab_end to tk_ab_j
                    while tk_ab_end < tk_ab_len
                        if tk_ab_kinds[data[tk_ab_end]] is not "number" then
                            break
                        end
                        set tk_ab_end to tk_ab_end + 1
                    end
                    set tk_ab_advance to tk_ab_end - tk_ab_i
                else if tk_ab_kind is "other" then
                    set tk_ab_end to tk_ab_j
                    while tk_ab_end < tk_ab_len
                        if tk_ab_kinds[data[tk_ab_end]] is not "other" then
                            break
                        end
                        set tk_ab_end to tk_ab_end + 1
                    end
                    set tk_ab_advance to tk_ab_end - tk_ab_i
                else
                    set tk_ab_end to tk_ab_i
                    while tk_ab_end < tk_ab_len
                        if tk_ab_kinds[data[tk_ab_end]] is not "space" then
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

    to _tk_base_matches(value, label, state)
        give back _tk_base_matches_state(value, label, state).parts
    end

    to _tk_base_matches_state(value, label, state)
        set tk_bm_state to state
        set tk_bm_data to bytes.from_text(value)
        set tk_bm_is_ascii to yes
        for each tk_bm_byte in tk_bm_data
            if tk_bm_byte >= 128 then
                set tk_bm_is_ascii to no
                break
            end
        end
        if tk_bm_is_ascii then
            give back {parts: _tk_ascii_base_matches(tk_bm_data, label), state: tk_bm_state}
        end
        set tk_bm_out to []
        set tk_bm_chars to _tk_decode_chars(tk_bm_data)
        set tk_bm_len to length(tk_bm_chars)
        set tk_bm_i to 0
        while tk_bm_i < tk_bm_len
            set tk_bm_ch to tk_bm_chars[tk_bm_i]
            set tk_bm_advance to 0
            if tk_bm_ch is "'" then
                set tk_bm_second to ""
                if tk_bm_i + 1 < tk_bm_len then
                    set tk_bm_second to tk_bm_chars[tk_bm_i + 1]
                end
                if tk_bm_second is "s" or tk_bm_second is "t" or tk_bm_second is "m" or tk_bm_second is "d" then
                    set tk_bm_advance to 2
                else if tk_bm_second is "r" or tk_bm_second is "v" or tk_bm_second is "l" then
                    if tk_bm_i + 2 < tk_bm_len then
                        set tk_bm_third to tk_bm_chars[tk_bm_i + 2]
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
                    set tk_bm_res to _tk_char_kind_state(tk_bm_chars[tk_bm_j], tk_bm_state, label)
                    set tk_bm_state to tk_bm_res.state
                    set tk_bm_kind to tk_bm_res.kind
                end
                if tk_bm_kind is "letter" then
                    set tk_bm_end to tk_bm_j
                    while tk_bm_end < tk_bm_len
                        set tk_bm_res to _tk_char_kind_state(tk_bm_chars[tk_bm_end], tk_bm_state, label)
                        set tk_bm_state to tk_bm_res.state
                        if tk_bm_res.kind is not "letter" then
                            break
                        end
                        set tk_bm_end to tk_bm_end + 1
                    end
                    set tk_bm_advance to tk_bm_end - tk_bm_i
                else if tk_bm_kind is "number" then
                    set tk_bm_end to tk_bm_j
                    while tk_bm_end < tk_bm_len
                        set tk_bm_res to _tk_char_kind_state(tk_bm_chars[tk_bm_end], tk_bm_state, label)
                        set tk_bm_state to tk_bm_res.state
                        if tk_bm_res.kind is not "number" then
                            break
                        end
                        set tk_bm_end to tk_bm_end + 1
                    end
                    set tk_bm_advance to tk_bm_end - tk_bm_i
                else if tk_bm_kind is "other" then
                    set tk_bm_end to tk_bm_j
                    while tk_bm_end < tk_bm_len
                        set tk_bm_res to _tk_char_kind_state(tk_bm_chars[tk_bm_end], tk_bm_state, label)
                        set tk_bm_state to tk_bm_res.state
                        if tk_bm_res.kind is not "other" then
                            break
                        end
                        set tk_bm_end to tk_bm_end + 1
                    end
                    set tk_bm_advance to tk_bm_end - tk_bm_i
                else
                    set tk_bm_end to tk_bm_i
                    while tk_bm_end < tk_bm_len
                        set tk_bm_res to _tk_char_kind_state(tk_bm_chars[tk_bm_end], tk_bm_state, label)
                        set tk_bm_state to tk_bm_res.state
                        if tk_bm_res.kind is not "space" then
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
            if tk_bm_advance is 1 then
                append("tk_bm_out", tk_bm_ch)
            else
                append("tk_bm_out", _tk_chars_slice_text(tk_bm_chars, tk_bm_i, tk_bm_i + tk_bm_advance))
            end
            if length(tk_bm_out) > MAX_TOKENS then
                _tk_fail(label + " exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            set tk_bm_i to tk_bm_i + tk_bm_advance
        end
        give back {parts: tk_bm_out, state: tk_bm_state}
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
        for each tk_ws_char in _tk_decode_chars(tk_ws_data)
            if _tk_is_whitespace_char(tk_ws_char) is no then
                give back no
            end
        end
        give back yes
    end

    to _tk_gpt2_matches(value, label)
        set tk_gm_char_state to [collections.defaultdict(nothing), 0, 0]
        set tk_gm_first to _tk_base_matches_state(value, label, tk_gm_char_state)
        set tk_gm_char_state to tk_gm_first.state
        set tk_gm_raw to tk_gm_first.parts
        set tk_gm_out to []
        set tk_gm_carry to ""
        set tk_gm_i to 0
        while tk_gm_i < length(tk_gm_raw)
            set tk_gm_had_carry to length(tk_gm_carry) > 0
            set tk_gm_chunk to tk_gm_carry + tk_gm_raw[tk_gm_i]
            set tk_gm_carry to ""
            if tk_gm_had_carry then
                set tk_gm_carry_res to _tk_base_matches_state(tk_gm_chunk, label, tk_gm_char_state)
                set tk_gm_char_state to tk_gm_carry_res.state
                for each tk_gm_part in tk_gm_carry_res.parts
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
                if tk_pn_ch is "\\" then
                    set tk_pn_escaped to yes
                else if tk_pn_ch is "]" then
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
                set tk_pn_q to _tk_brace_quantifier(pattern, tk_pn_i)
                if tk_pn_q.valid is yes then
                    if length(tk_pn_q.min) > 0 then
                        if _tk_parse_bounded_digits(tk_pn_q.min, MAX_QUANTIFIER) > MAX_QUANTIFIER then
                            give back yes
                        end
                    end
                    if length(tk_pn_q.max) > 0 then
                        if _tk_parse_bounded_digits(tk_pn_q.max, MAX_QUANTIFIER) > MAX_QUANTIFIER then
                            give back yes
                        end
                    end
                    if tk_pn_last_quant is yes then
                        give back yes
                    end
                    // _tk_brace_quantifier already consumes one valid lazy (?)
                    // or possessive (+) suffix into stop. Reject only a second
                    // chained quantifier after that suffix.
                    if tk_pn_q.stop < tk_pn_len then
                        set tk_pn_after to text.slice(pattern, tk_pn_q.stop, 1)
                        if tk_pn_after is "+" or tk_pn_after is "*" or tk_pn_after is "?" or tk_pn_after is "{" then
                            give back yes
                        end
                    end
                    if tk_pn_stack is not nothing then
                        set tk_pn_stack to {value: yes, next: tk_pn_stack.next}
                    end
                    set tk_pn_last_quant to yes
                    set tk_pn_i to tk_pn_q.stop - 1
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

    // Parse one brace quantifier strictly: digits* ["," digits*] with at
    // least one digit total, optional lazy/possessive suffix. Accepts the
    // valid comma-first {,n} form as min=0 while rejecting malformed shapes
    // such as {1,2,3} or {,} so callers cannot disagree about what counts as
    // a quantifier.
    to _tk_brace_quantifier(pattern, index)
        set tk_bq_n to length(pattern)
        if index >= tk_bq_n then
            give back {valid: no, stop: index, close: index, min: "", max: "", comma: no}
        end
        if text.slice(pattern, index, 1) is not "{" then
            give back {valid: no, stop: index, close: index, min: "", max: "", comma: no}
        end
        set tk_bq_j to index + 1
        set tk_bq_min to ""
        set tk_bq_max to ""
        set tk_bq_comma to no
        set tk_bq_closed to no
        while tk_bq_j < tk_bq_n
            set tk_bq_ch to text.slice(pattern, tk_bq_j, 1)
            if tk_bq_ch is "}" then
                set tk_bq_closed to yes
                break
            else if tk_bq_ch is "," then
                if tk_bq_comma is yes then
                    give back {valid: no, stop: index, close: index, min: "", max: "", comma: no}
                end
                set tk_bq_comma to yes
            else if text.index_of("0123456789", tk_bq_ch) is not nothing then
                if tk_bq_comma is yes then
                    set tk_bq_max to tk_bq_max + tk_bq_ch
                else
                    set tk_bq_min to tk_bq_min + tk_bq_ch
                end
            else
                give back {valid: no, stop: index, close: index, min: "", max: "", comma: no}
            end
            set tk_bq_j to tk_bq_j + 1
        end
        if tk_bq_closed is no then
            give back {valid: no, stop: index, close: index, min: "", max: "", comma: no}
        end
        if length(tk_bq_min) is 0 and length(tk_bq_max) is 0 then
            give back {valid: no, stop: index, close: index, min: "", max: "", comma: no}
        end
        set tk_bq_stop to tk_bq_j + 1
        if tk_bq_stop < tk_bq_n then
            set tk_bq_nxt to text.slice(pattern, tk_bq_stop, 1)
            if tk_bq_nxt is "?" or tk_bq_nxt is "+" then
                set tk_bq_stop to tk_bq_stop + 1
            end
        end
        give back {valid: yes, stop: tk_bq_stop, close: tk_bq_j, min: tk_bq_min, max: tk_bq_max, comma: tk_bq_comma}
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
            set tk_qa_q to _tk_brace_quantifier(pattern, index)
            if tk_qa_q.valid is yes then
                give back {stop: tk_qa_q.stop, found: yes}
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

    to _tk_sig_is_class(sig)
        if sig is "class" then
            give back yes
        end
        if length(sig) >= 6 then
            if text.slice(sig, 0, 6) is "class:" then
                give back yes
            end
        end
        give back no
    end

    to _tk_sig_class_raw(sig)
        if length(sig) >= 6 then
            if text.slice(sig, 0, 6) is "class:" then
                give back text.slice(sig, 6, length(sig) - 6)
            end
        end
        give back nothing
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
        set tk_so_a_class to _tk_sig_is_class(a)
        set tk_so_b_class to _tk_sig_is_class(b)
        if tk_so_a_class is yes or tk_so_b_class is yes then
            set tk_so_class_raw to _tk_sig_class_raw(a)
            set tk_so_other to b
            if tk_so_a_class is no then
                set tk_so_class_raw to _tk_sig_class_raw(b)
                set tk_so_other to a
            end
            if tk_so_class_raw is nothing then
                give back yes
            end
            if text.slice(tk_so_other, 0, 4) is "lit:" then
                give back _tk_class_matches_char(tk_so_class_raw, text.slice(tk_so_other, 4, length(tk_so_other) - 4))
            end
            if text.slice(tk_so_other, 0, 4) is "esc:" then
                set tk_so_ocode to text.slice(tk_so_other, 4, length(tk_so_other) - 4)
                set tk_so_ochar to _tk_esc_literal_char(tk_so_ocode)
                if tk_so_ochar is not nothing then
                    give back _tk_class_matches_char(tk_so_class_raw, tk_so_ochar)
                end
            end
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
        set tk_sq_stack to {items: [], all: [], next: nothing, last: no}
        set tk_sq_i to 0
        set tk_sq_n to length(pattern)
        while tk_sq_i < tk_sq_n
            set tk_sq_ch to text.slice(pattern, tk_sq_i, 1)
            if tk_sq_ch is "|" then
                // Analyze each branch independently, but retain the union of
                // quantified atoms from completed branches so enclosing group
                // suffixes see every branch's overlap set conservatively.
                set tk_sq_saved to tk_sq_stack.all
                for each tk_sq_prev in tk_sq_stack.items
                    append("tk_sq_saved", tk_sq_prev)
                end
                set tk_sq_stack to {items: [], all: tk_sq_saved, next: tk_sq_stack.next, last: no}
                set tk_sq_i to tk_sq_i + 1
            else if tk_sq_ch is "(" then
                set tk_sq_nexti to tk_sq_i + 1
                if tk_sq_i + 2 < tk_sq_n then
                    if text.slice(pattern, tk_sq_i + 1, 1) is "?" and text.slice(pattern, tk_sq_i + 2, 1) is ":" then
                        set tk_sq_nexti to tk_sq_i + 3
                    end
                end
                set tk_sq_stack to {items: [], all: [], next: tk_sq_stack, last: no}
                set tk_sq_i to tk_sq_nexti
            else if tk_sq_ch is ")" then
                set tk_sq_inner to tk_sq_stack.items
                for each tk_sq_prev2 in tk_sq_stack.all
                    append("tk_sq_inner", tk_sq_prev2)
                end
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
                set tk_sq_class_sig to "class:" + text.slice(pattern, tk_sq_i, tk_sq_j - tk_sq_i)
                set tk_sq_i to tk_sq_j
                if tk_sq_closed is yes then
                    set tk_sq_q to _tk_quantifier_after(pattern, tk_sq_i)
                    if tk_sq_q.found is yes then
                        set tk_sq_i to tk_sq_q.stop
                        if _tk_sig_list_overlaps(tk_sq_stack.items, tk_sq_class_sig) is yes then
                            give back yes
                        end
                        set tk_sq_list to tk_sq_stack.items
                        append("tk_sq_list", tk_sq_class_sig)
                        set tk_sq_stack.items to tk_sq_list
                        set tk_sq_stack.last to yes
                    else
                        if tk_sq_stack.last is yes and _tk_sig_list_overlaps(tk_sq_stack.items, tk_sq_class_sig) is yes then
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
                    // A single quantified wildcard (`.*` / `.+`) followed by a
                    // distinct literal or class backtracks linearly, not
                    // exponentially. Only flag it when the wildcard itself is
                    // followed by another quantified atom (handled above via
                    // the shared overlap list), so shapes such as `a.*b`
                    // remain usable.
                    if tk_sq_sig is "any" then
                        set tk_sq_stack.last to no
                    else
                        set tk_sq_stack.last to yes
                    end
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
                if tk_pr_in_class is yes then
                    // Escaped class members such as \] are literals; do not
                    // apply anchor/backreference accounting to them.
                    set tk_pr_escaped to no
                else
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
                end
            else if tk_pr_in_class is yes then
                if tk_pr_ch is "\\" then
                    set tk_pr_escaped to yes
                else if tk_pr_ch is "]" then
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
            else if tk_pr_ch is "{" or tk_pr_ch is "*" then
                set tk_pr_quantifiers to tk_pr_quantifiers + 1
            else if tk_pr_ch is "+" or tk_pr_ch is "?" then
                set tk_pr_prev to ""
                if tk_pr_i > 0 then
                    set tk_pr_prev to text.slice(pattern, tk_pr_i - 1, 1)
                end
                // Skip lazy/possessive suffixes attached to another quantifier
                // and the non-capturing group opener '?:'.
                if tk_pr_prev is not "(" and tk_pr_prev is not "+" and tk_pr_prev is not "*" and tk_pr_prev is not "?" and tk_pr_prev is not "}" then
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

    to _tk_escape_atom_code(raw)
        set tk_eac_n to length(raw)
        if tk_eac_n < 2 then
            give back ""
        end
        set tk_eac_c to text.slice(raw, 1, 1)
        if tk_eac_c is "p" or tk_eac_c is "P" then
            if tk_eac_n >= 3 and text.slice(raw, 2, 1) is "{" then
                if tk_eac_n >= 5 and text.slice(raw, tk_eac_n - 1, 1) is "}" then
                    give back tk_eac_c + text.slice(raw, 3, tk_eac_n - 4)
                end
                give back tk_eac_c
            end
            if tk_eac_n >= 3 then
                give back tk_eac_c + text.slice(raw, 2, 1)
            end
            give back tk_eac_c
        end
        give back tk_eac_c
    end

    to _tk_escape_categories_disjoint(a, b)
        if a is "" or b is "" or a is b then
            give back no
        end
        if a is "s" and b is in ["d", "pL", "pN", "pM"] then
            give back yes
        end
        if b is "s" and a is in ["d", "pL", "pN", "pM"] then
            give back yes
        end
        if a is "d" and b is in ["pL", "pM"] then
            give back yes
        end
        if b is "d" and a is in ["pL", "pM"] then
            give back yes
        end
        if a is "pL" and b is in ["pN", "pM"] then
            give back yes
        end
        if b is "pL" and a is in ["pN", "pM"] then
            give back yes
        end
        if a is "pN" and b is "pM" then
            give back yes
        end
        if b is "pN" and a is "pM" then
            give back yes
        end
        give back no
    end

    // Build a membership mask for simple ASCII-only classes. Unsupported or
    // non-ASCII classes fail closed so callers treat them as opaque overlap.
    to _tk_simple_ascii_class_mask(raw)
        set tk_sacm_n to length(raw)
        if tk_sacm_n < 2 then
            give back {ok: no, mask: []}
        end
        if text.slice(raw, 0, 1) is not "[" or text.slice(raw, tk_sacm_n - 1, 1) is not "]" then
            give back {ok: no, mask: []}
        end
        if text.slice(raw, 1, 1) is "^" then
            give back {ok: no, mask: []}
        end
        set tk_sacm_data to bytes.from_text(raw)
        for each tk_sacm_b in tk_sacm_data
            if tk_sacm_b >= 128 then
                give back {ok: no, mask: []}
            end
        end
        set tk_sacm_i to 1
        while tk_sacm_i < tk_sacm_n - 1
            set tk_sacm_ch to text.slice(raw, tk_sacm_i, 1)
            if tk_sacm_ch is "\\" then
                if tk_sacm_i + 1 >= tk_sacm_n - 1 then
                    give back {ok: no, mask: []}
                end
                set tk_sacm_esc to text.slice(raw, tk_sacm_i + 1, 1)
                if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", tk_sacm_esc) is not nothing then
                    give back {ok: no, mask: []}
                end
                set tk_sacm_i to tk_sacm_i + 2
            else if tk_sacm_ch is "[" then
                give back {ok: no, mask: []}
            else
                set tk_sacm_i to tk_sacm_i + 1
            end
        end
        set tk_sacm_mask to []
        set tk_sacm_code to 0
        while tk_sacm_code < 128
            set tk_sacm_probe to _tk_utf8_from_codepoint(tk_sacm_code)
            set tk_sacm_hit to no
            try
                if regex.is_match(tk_sacm_probe, raw) is yes then
                    set tk_sacm_hit to yes
                end
            catch problem
                give back {ok: no, mask: []}
            end
            append("tk_sacm_mask", tk_sacm_hit)
            set tk_sacm_code to tk_sacm_code + 1
        end
        give back {ok: yes, mask: tk_sacm_mask}
    end

    to _tk_opaque_matches_literal(raw, ch)
        if raw is "." then
            give back yes
        end
        if text.starts_with(raw, "[") then
            give back _tk_class_matches_char(raw, ch)
        end
        if text.starts_with(raw, "\\") then
            set tk_oml_hit to yes
            try
                if regex.is_match(ch, raw) is no then
                    set tk_oml_hit to no
                end
            catch problem
                set tk_oml_hit to yes
            end
            give back tk_oml_hit
        end
        // Unknown/group opaque branch heads fail closed as overlapping.
        give back yes
    end

    to _tk_opaque_atoms_overlap(raw_a, raw_b)
        if raw_a is "." or raw_b is "." then
            give back yes
        end
        set tk_oao_a_class to text.starts_with(raw_a, "[")
        set tk_oao_b_class to text.starts_with(raw_b, "[")
        if tk_oao_a_class is yes and tk_oao_b_class is yes then
            set tk_oao_ma to _tk_simple_ascii_class_mask(raw_a)
            set tk_oao_mb to _tk_simple_ascii_class_mask(raw_b)
            if tk_oao_ma.ok is yes and tk_oao_mb.ok is yes then
                set tk_oao_i to 0
                while tk_oao_i < 128
                    if tk_oao_ma.mask[tk_oao_i] is yes and tk_oao_mb.mask[tk_oao_i] is yes then
                        give back yes
                    end
                    set tk_oao_i to tk_oao_i + 1
                end
                give back no
            end
            give back yes
        end
        if tk_oao_a_class is yes or tk_oao_b_class is yes then
            // Class vs escape-class cannot be decided cheaply in general.
            give back yes
        end
        if text.starts_with(raw_a, "\\") and text.starts_with(raw_b, "\\") then
            set tk_oao_ca to _tk_escape_atom_code(raw_a)
            set tk_oao_cb to _tk_escape_atom_code(raw_b)
            if _tk_escape_categories_disjoint(tk_oao_ca, tk_oao_cb) is yes then
                give back no
            end
            give back yes
        end
        give back yes
    end

    to _tk_alt_branch_ambiguous(branches, head, unknown, opaque)
        if unknown is yes then
            for each tk_aba_item in branches
                if tk_aba_item.unknown is yes then
                    if _tk_opaque_atoms_overlap(tk_aba_item.opaque, opaque) is yes then
                        give back yes
                    end
                else
                    if length(tk_aba_item.head) is 0 then
                        give back yes
                    end
                    if _tk_opaque_matches_literal(opaque, text.slice(tk_aba_item.head, 0, 1)) is yes then
                        give back yes
                    end
                end
            end
            give back no
        end
        for each tk_aba_item in branches
            if tk_aba_item.unknown is yes then
                if length(head) is 0 then
                    give back yes
                end
                if _tk_opaque_matches_literal(tk_aba_item.opaque, text.slice(head, 0, 1)) is yes then
                    give back yes
                end
            else
                if text.starts_with(tk_aba_item.head, head) or text.starts_with(head, tk_aba_item.head) then
                    give back yes
                end
            end
        end
        give back no
    end

    to _tk_alt_frame_add(frame, kind, text_value, raw_value)
        if kind is "opaque" then
            if frame.started is no then
                give back {branches: frame.branches, head: "", unknown: yes, opaque: raw_value, started: yes, next: frame.next}
            end
            give back frame
        end
        if kind is "literal" then
            if frame.unknown is no then
                give back {branches: frame.branches, head: frame.head + text_value, unknown: no, opaque: "", started: yes, next: frame.next}
            end
            give back frame
        end
        give back frame
    end

    to _tk_pattern_alternation_budget_risk(pattern)
        // Count unescaped top-level and nested alternation branches. The
        // branch count and branch_count * pattern_length product are bounded
        // before host regex execution so large alternations cannot bypass the
        // quantifier/input work guards.
        set tk_pab_pipes to 0
        set tk_pab_in_class to no
        set tk_pab_escaped to no
        set tk_pab_i to 0
        set tk_pab_n to length(pattern)
        while tk_pab_i < tk_pab_n
            set tk_pab_ch to text.slice(pattern, tk_pab_i, 1)
            if tk_pab_escaped is yes then
                set tk_pab_escaped to no
            else if tk_pab_in_class is yes then
                if tk_pab_ch is "\\" then
                    set tk_pab_escaped to yes
                else if tk_pab_ch is "]" then
                    set tk_pab_in_class to no
                end
            else if tk_pab_ch is "\\" then
                set tk_pab_escaped to yes
            else if tk_pab_ch is "[" then
                set tk_pab_in_class to yes
            else if tk_pab_ch is "|" then
                set tk_pab_pipes to tk_pab_pipes + 1
            end
            set tk_pab_i to tk_pab_i + 1
        end
        if tk_pab_pipes is 0 then
            give back no
        end
        set tk_pab_branches to tk_pab_pipes + 1
        if tk_pab_branches > MAX_PATTERN_ALTERNATION_BRANCHES then
            give back yes
        end
        if tk_pab_branches * length(pattern) > MAX_PATTERN_ALTERNATION_WORK then
            give back yes
        end
        give back no
    end

    to _tk_pattern_alternation_risk(pattern)
        // Whitespace-only alternations are proven delimiter shapes and stay
        // accepted (e.g. \s+|\t+). Only consult the whitespace scanner when an
        // alternation is actually present; malformed patterns fall through to
        // the normal fail-closed checks.
        if text.index_of(pattern, "|") is not nothing then
            if _tk_is_whitespace_pattern(pattern) is yes then
                give back no
            end
        end
        set tk_pa_stack to {branches: [], head: "", unknown: no, opaque: "", started: no, next: nothing}
        set tk_pa_i to 0
        set tk_pa_n to length(pattern)
        while tk_pa_i < tk_pa_n
            set tk_pa_ch to text.slice(pattern, tk_pa_i, 1)
            if tk_pa_ch is "\\" then
                set tk_pa_esc_start to tk_pa_i
                set tk_pa_i to tk_pa_i + 1
                if tk_pa_i < tk_pa_n then
                    set tk_pa_code to text.slice(pattern, tk_pa_i, 1)
                    set tk_pa_i to tk_pa_i + 1
                    set tk_pa_esc to _tk_pattern_literal_escape(pattern, tk_pa_code, tk_pa_i)
                    set tk_pa_i to tk_pa_esc.next
                    if tk_pa_esc.kind is not "anchor" then
                        set tk_pa_raw to text.slice(pattern, tk_pa_esc_start, tk_pa_i - tk_pa_esc_start)
                        set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, tk_pa_esc.kind, tk_pa_esc.text, tk_pa_raw)
                        set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                        if tk_pa_q.found is yes then
                            set tk_pa_i to tk_pa_q.stop
                        end
                    end
                end
            else if tk_pa_ch is "[" then
                set tk_pa_class_start to tk_pa_i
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
                if tk_pa_j > tk_pa_n then
                    set tk_pa_j to tk_pa_n
                end
                set tk_pa_class_raw to text.slice(pattern, tk_pa_class_start, tk_pa_j - tk_pa_class_start)
                set tk_pa_i to tk_pa_j
                set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "opaque", "", tk_pa_class_raw)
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
                set tk_pa_stack to {branches: [], head: "", unknown: no, opaque: "", started: no, next: tk_pa_stack}
                set tk_pa_i to tk_pa_nexti
            else if tk_pa_ch is ")" then
                set tk_pa_closed to tk_pa_stack
                if tk_pa_closed.next is not nothing then
                    if _tk_alt_branch_ambiguous(tk_pa_closed.branches, tk_pa_closed.head, tk_pa_closed.unknown, tk_pa_closed.opaque) is yes then
                        give back yes
                    end
                    set tk_pa_stack to tk_pa_closed.next
                    if length(tk_pa_closed.branches) > 0 then
                        // A multi-branch group is opaque to enclosing branch
                        // analysis; fail closed if ambiguity depends on it.
                        set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "opaque", "", "(?:group)")
                    else if tk_pa_closed.unknown is yes then
                        set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "opaque", "", tk_pa_closed.opaque)
                    else
                        set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "literal", tk_pa_closed.head, "")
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
                if _tk_alt_branch_ambiguous(tk_pa_top.branches, tk_pa_top.head, tk_pa_top.unknown, tk_pa_top.opaque) is yes then
                    give back yes
                end
                set tk_pa_newbranches to tk_pa_top.branches
                append("tk_pa_newbranches", {head: tk_pa_top.head, unknown: tk_pa_top.unknown, opaque: tk_pa_top.opaque})
                set tk_pa_stack to {branches: tk_pa_newbranches, head: "", unknown: no, opaque: "", started: no, next: tk_pa_top.next}
                set tk_pa_i to tk_pa_i + 1
            else if tk_pa_ch is "." then
                set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "opaque", "", ".")
                set tk_pa_i to tk_pa_i + 1
                set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                if tk_pa_q.found is yes then
                    set tk_pa_i to tk_pa_q.stop
                end
            else if tk_pa_ch is "^" or tk_pa_ch is "$" then
                set tk_pa_i to tk_pa_i + 1
            else
                set tk_pa_stack to _tk_alt_frame_add(tk_pa_stack, "literal", tk_pa_ch, "")
                set tk_pa_i to tk_pa_i + 1
                set tk_pa_q to _tk_quantifier_after(pattern, tk_pa_i)
                if tk_pa_q.found is yes then
                    set tk_pa_i to tk_pa_q.stop
                end
            end
        end
        while tk_pa_stack is not nothing
            if _tk_alt_branch_ambiguous(tk_pa_stack.branches, tk_pa_stack.head, tk_pa_stack.unknown, tk_pa_stack.opaque) is yes then
                give back yes
            end
            set tk_pa_stack to tk_pa_stack.next
        end
        give back no
    end

    // Strict, fail-closed grammar checks for custom patterns. Rejects regex
    // engine extensions that are not part of the accepted subset: callout
    // verbs such as `(*FAIL)` and fuzzy/brace constructs whose braces do not
    // form a valid bounded quantifier (for example `a{e<=2}` or `a{foo}`).
    // Escaped braces (`\{`) and escaped parentheses remain literals.
    to _tk_pattern_strict_grammar(pattern)
        set tk_psg_in_class to no
        set tk_psg_escaped to no
        set tk_psg_i to 0
        set tk_psg_n to length(pattern)
        while tk_psg_i < tk_psg_n
            set tk_psg_ch to text.slice(pattern, tk_psg_i, 1)
            if tk_psg_escaped is yes then
                set tk_psg_escaped to no
            else if tk_psg_in_class is yes then
                if tk_psg_ch is "\\" then
                    set tk_psg_escaped to yes
                else if tk_psg_ch is "]" then
                    set tk_psg_in_class to no
                end
            else if tk_psg_ch is "\\" then
                if tk_psg_i + 1 < tk_psg_n then
                    set tk_psg_code to text.slice(pattern, tk_psg_i + 1, 1)
                    if (tk_psg_code is "p" or tk_psg_code is "P") and tk_psg_i + 2 < tk_psg_n then
                        if text.slice(pattern, tk_psg_i + 2, 1) is "{" then
                            set tk_psg_close to tk_psg_i + 3
                            while tk_psg_close < tk_psg_n
                                if text.slice(pattern, tk_psg_close, 1) is "}" then
                                    break
                                end
                                set tk_psg_close to tk_psg_close + 1
                            end
                            set tk_psg_i to tk_psg_close
                        else
                            set tk_psg_escaped to yes
                        end
                    else
                        set tk_psg_escaped to yes
                    end
                else
                    set tk_psg_escaped to yes
                end
            else if tk_psg_ch is "[" then
                set tk_psg_in_class to yes
            else if tk_psg_ch is "(" then
                if tk_psg_i + 1 < tk_psg_n then
                    if text.slice(pattern, tk_psg_i + 1, 1) is "*" then
                        give back "regex callout verbs are not supported"
                    end
                end
            else if tk_psg_ch is "{" then
                set tk_psg_q to _tk_brace_quantifier(pattern, tk_psg_i)
                if tk_psg_q.valid is no then
                    give back "unsupported brace construct"
                end
                set tk_psg_i to tk_psg_q.stop - 1
            else if tk_psg_ch is "}" then
                give back "unsupported brace construct"
            end
            set tk_psg_i to tk_psg_i + 1
        end
        give back ""
    end

    to _tk_pattern_unbounded_lower_risky(pattern)
        // Reject lower-bound unbounded quantifiers ({m,}) whose minimum is
        // beyond the safe guard window before the host regex can run. Pure
        // whitespace delimiter forms keep their bounded legacy support.
        set tk_pul_ws to _tk_is_whitespace_pattern(pattern)
        set tk_pul_in_class to no
        set tk_pul_escaped to no
        set tk_pul_i to 0
        set tk_pul_n to length(pattern)
        while tk_pul_i < tk_pul_n
            set tk_pul_ch to text.slice(pattern, tk_pul_i, 1)
            if tk_pul_escaped is yes then
                set tk_pul_escaped to no
            else if tk_pul_in_class is yes then
                if tk_pul_ch is "\\" then
                    set tk_pul_escaped to yes
                else if tk_pul_ch is "]" then
                    set tk_pul_in_class to no
                end
            else if tk_pul_ch is "\\" then
                set tk_pul_escaped to yes
            else if tk_pul_ch is "[" then
                set tk_pul_in_class to yes
            else if tk_pul_ch is "{" then
                set tk_pul_q to _tk_brace_quantifier(pattern, tk_pul_i)
                if tk_pul_q.valid is yes then
                    if tk_pul_q.comma is yes and length(tk_pul_q.max) is 0 and length(tk_pul_q.min) > 0 then
                        set tk_pul_lower to _tk_parse_bounded_digits(tk_pul_q.min, MAX_QUANTIFIER)
                        if tk_pul_ws is yes then
                            if tk_pul_lower > MAX_WHITESPACE_UNBOUNDED_LOWER then
                                give back yes
                            end
                        else if tk_pul_lower > MAX_RISKY_PATTERN_INPUT then
                            give back yes
                        end
                    end
                    set tk_pul_i to tk_pul_q.close
                end
            end
            set tk_pul_i to tk_pul_i + 1
        end
        give back no
    end

    to _tk_validate_pattern(pattern)
        if length(pattern) > MAX_PATTERN_LENGTH then
            _tk_fail("split pattern exceeds the maximum length of " + to_text(MAX_PATTERN_LENGTH))
        end
        _tk_check_text_utf8(pattern, "split pattern")
        if pattern is "" then
            give back nothing
        end
        if pattern is DEFAULT_PATTERN or pattern is BASE_PATTERN then
            give back nothing
        end
        set tk_vp_grammar to _tk_pattern_strict_grammar(pattern)
        if tk_vp_grammar is not "" then
            _tk_fail("split pattern: " + tk_vp_grammar)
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
        if _tk_pattern_alternation_budget_risk(pattern) is yes then
            _tk_fail("split pattern exceeds the maximum alternation branch budget")
        end
        if _tk_pattern_alternation_risk(pattern) is yes then
            _tk_fail("split pattern contains ambiguous alternation")
        end
        if _tk_pattern_group_alt_quant_risk(pattern) is yes then
            _tk_fail("split pattern contains ambiguous alternation")
        end
        if _tk_pattern_unbounded_lower_risky(pattern) is yes then
            _tk_fail("split pattern with unbounded quantifiers exceeds the safe input length of " + to_text(MAX_RISKY_PATTERN_INPUT))
        end
        try
            regex.match("", pattern)
        catch problem
            _tk_fail("invalid split pattern")
        end
        give back nothing
    end

    to _tk_pattern_group_end(pattern, start)
        set tk_pge_n to length(pattern)
        set tk_pge_depth to 0
        set tk_pge_in_class to no
        set tk_pge_escaped to no
        set tk_pge_i to start
        while tk_pge_i < tk_pge_n
            set tk_pge_ch to text.slice(pattern, tk_pge_i, 1)
            if tk_pge_escaped is yes then
                set tk_pge_escaped to no
            else if tk_pge_in_class is yes then
                if tk_pge_ch is "\\" then
                    set tk_pge_escaped to yes
                else if tk_pge_ch is "]" then
                    set tk_pge_in_class to no
                end
            else if tk_pge_ch is "\\" then
                set tk_pge_escaped to yes
            else if tk_pge_ch is "[" then
                set tk_pge_in_class to yes
            else if tk_pge_ch is "(" then
                set tk_pge_depth to tk_pge_depth + 1
            else if tk_pge_ch is ")" then
                set tk_pge_depth to tk_pge_depth - 1
                if tk_pge_depth is 0 then
                    give back tk_pge_i + 1
                end
            end
            set tk_pge_i to tk_pge_i + 1
        end
        give back tk_pge_n
    end

    to _tk_atom_at(pattern, index)
        set tk_aa_n to length(pattern)
        if index >= tk_aa_n then
            give back {sig: "", raw: "", next: index}
        end
        set tk_aa_ch to text.slice(pattern, index, 1)
        if tk_aa_ch is "\\" then
            if index + 1 >= tk_aa_n then
                give back {sig: "esc:\\", raw: tk_aa_ch, next: tk_aa_n}
            end
            set tk_aa_code to text.slice(pattern, index + 1, 1)
            set tk_aa_j to index + 2
            set tk_aa_sig to ""
            if tk_aa_code is "x" or tk_aa_code is "u" or tk_aa_code is "U" then
                set tk_aa_hex_count to 2
                if tk_aa_code is "u" then
                    set tk_aa_hex_count to 4
                else if tk_aa_code is "U" then
                    set tk_aa_hex_count to 8
                end
                set tk_aa_hex to _tk_parse_fixed_hex(pattern, tk_aa_j, tk_aa_hex_count)
                if tk_aa_hex.ok is yes and tk_aa_hex.value <= 1114111 and (tk_aa_hex.value < 55296 or tk_aa_hex.value > 57343) then
                    set tk_aa_sig to "lit:" + _tk_utf8_from_codepoint(tk_aa_hex.value)
                    set tk_aa_j to tk_aa_j + tk_aa_hex_count
                else
                    set tk_aa_sig to "esc:" + tk_aa_code
                    set tk_aa_j to tk_aa_j + tk_aa_hex_count
                end
            else if tk_aa_code is "p" or tk_aa_code is "P" then
                if tk_aa_j < tk_aa_n then
                    if text.slice(pattern, tk_aa_j, 1) is "{" then
                        set tk_aa_j to tk_aa_j + 1
                        while tk_aa_j < tk_aa_n
                            set tk_aa_pc to text.slice(pattern, tk_aa_j, 1)
                            set tk_aa_j to tk_aa_j + 1
                            if tk_aa_pc is "}" then
                                break
                            end
                        end
                        set tk_aa_sig to "esc:" + tk_aa_code + "{}"
                    else
                        set tk_aa_after to text.slice(pattern, tk_aa_j, 1)
                        set tk_aa_j to tk_aa_j + 1
                        set tk_aa_sig to "esc:" + tk_aa_code + tk_aa_after
                    end
                else
                    set tk_aa_sig to "esc:" + tk_aa_code
                end
            else if tk_aa_code is "b" or tk_aa_code is "B" or tk_aa_code is "A" or tk_aa_code is "z" or tk_aa_code is "Z" then
                set tk_aa_sig to "anchor"
            else
                set tk_aa_lit to _tk_esc_literal_char(tk_aa_code)
                if tk_aa_lit is not nothing then
                    set tk_aa_sig to "lit:" + tk_aa_lit
                else
                    set tk_aa_sig to "esc:" + tk_aa_code
                end
            end
            give back {sig: tk_aa_sig, raw: text.slice(pattern, index, tk_aa_j - index), next: tk_aa_j}
        end
        if tk_aa_ch is "[" then
            set tk_aa_j to index + 1
            if tk_aa_j < tk_aa_n then
                if text.slice(pattern, tk_aa_j, 1) is "^" then
                    set tk_aa_j to tk_aa_j + 1
                end
            end
            if tk_aa_j < tk_aa_n then
                if text.slice(pattern, tk_aa_j, 1) is "]" then
                    set tk_aa_j to tk_aa_j + 1
                end
            end
            while tk_aa_j < tk_aa_n
                set tk_aa_cj to text.slice(pattern, tk_aa_j, 1)
                if tk_aa_cj is "\\" then
                    set tk_aa_j to tk_aa_j + 2
                else if tk_aa_cj is "]" then
                    set tk_aa_j to tk_aa_j + 1
                    break
                else
                    set tk_aa_j to tk_aa_j + 1
                end
            end
            if tk_aa_j > tk_aa_n then
                set tk_aa_j to tk_aa_n
            end
            give back {sig: "class", raw: text.slice(pattern, index, tk_aa_j - index), next: tk_aa_j}
        end
        if tk_aa_ch is "(" then
            set tk_aa_j to _tk_pattern_group_end(pattern, index)
            give back {sig: "group", raw: text.slice(pattern, index, tk_aa_j - index), next: tk_aa_j}
        end
        if tk_aa_ch is "." then
            give back {sig: "any", raw: ".", next: index + 1}
        end
        if tk_aa_ch is "^" or tk_aa_ch is "$" then
            give back {sig: "anchor", raw: tk_aa_ch, next: index + 1}
        end
        if tk_aa_ch is "|" then
            give back {sig: "alt", raw: tk_aa_ch, next: index + 1}
        end
        if tk_aa_ch is ")" then
            give back {sig: "close", raw: tk_aa_ch, next: index + 1}
        end
        if tk_aa_ch is "*" or tk_aa_ch is "+" or tk_aa_ch is "?" then
            give back {sig: "quant", raw: tk_aa_ch, next: index + 1}
        end
        give back {sig: "lit:" + tk_aa_ch, raw: tk_aa_ch, next: index + 1}
    end

    to _tk_quantifier_atom_sig(pattern, quant_start)
        set tk_qas_i to 0
        set tk_qas_last to {sig: "", raw: "", next: 0}
        while tk_qas_i < quant_start
            set tk_qas_atom to _tk_atom_at(pattern, tk_qas_i)
            if tk_qas_atom.next <= tk_qas_i then
                set tk_qas_i to tk_qas_i + 1
            else
                set tk_qas_i to tk_qas_atom.next
                set tk_qas_last to tk_qas_atom
            end
        end
        give back tk_qas_last
    end

    to _tk_class_matches_char(class_raw, char)
        if length(class_raw) >= 2 then
            if text.slice(class_raw, 0, 2) is "[^" then
                // Negated classes are treated as overlapping conservatively.
                give back yes
            end
        end
        set tk_cmc_matched to yes
        try
            if regex.is_match(char, class_raw) is no then
                set tk_cmc_matched to no
            end
        catch problem
            set tk_cmc_matched to yes
        end
        give back tk_cmc_matched
    end

    to _tk_atom_sigs_overlap(quant_sig, quant_raw, suffix_sig, suffix_raw)
        if quant_sig is "class" and text.slice(suffix_sig, 0, 4) is "lit:" then
            give back _tk_class_matches_char(quant_raw, text.slice(suffix_sig, 4, length(suffix_sig) - 4))
        end
        if suffix_sig is "class" and text.slice(quant_sig, 0, 4) is "lit:" then
            give back _tk_class_matches_char(suffix_raw, text.slice(quant_sig, 4, length(quant_sig) - 4))
        end
        give back _tk_sig_overlaps(quant_sig, suffix_sig)
    end

    to _tk_quantifier_followed_by_atom(pattern, quant_start, next_index, bounded)
        // Locate the next consuming atom in the same branch, crossing closing
        // group boundaries because a suffix can live in an enclosing group.
        set tk_qfa_n to length(pattern)
        set tk_qfa_j to next_index
        while tk_qfa_j < tk_qfa_n
            set tk_qfa_ch to text.slice(pattern, tk_qfa_j, 1)
            if tk_qfa_ch is ")" then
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
        set tk_qfa_atom to _tk_atom_at(pattern, tk_qfa_j)
        if tk_qfa_atom.sig is "anchor" then
            // A quantified atom followed by any zero-width boundary anchor is
            // still quadratic: the engine consumes the run, fails the anchor,
            // then backtracks one character per start offset. This holds for
            // grouped forms such as (a+)$ and (a+)\b, not just the ungrouped
            // a+$ shape rejected during validation, so always fail closed and
            // let the proven-linear/length guard decide.
            give back yes
        end
        if tk_qfa_atom.sig is "alt" or tk_qfa_atom.sig is "close" or length(tk_qfa_atom.sig) is 0 then
            give back no
        end
        if bounded is no then
            // Unbounded quantifiers with a consuming suffix remain subject to
            // the proven-linear/safe-length guard.
            give back yes
        end
        set tk_qfa_quant_atom to _tk_quantifier_atom_sig(pattern, quant_start)
        if length(tk_qfa_quant_atom.sig) is 0 then
            give back yes
        end
        if _tk_atom_sigs_overlap(tk_qfa_quant_atom.sig, tk_qfa_quant_atom.raw, tk_qfa_atom.sig, tk_qfa_atom.raw) is yes then
            give back yes
        end
        give back no
    end

    // Detect a group containing both alternation and a quantifier. Shapes like
    // (a+|b)c and (a{1,1000}|b)c are not proven linear even on short inputs,
    // and the alternation hides the quantified branch from suffix analysis.
    to _tk_pattern_group_alt_quant_risk(pattern)
        set tk_gaq_stack to nothing
        set tk_gaq_i to 0
        set tk_gaq_n to length(pattern)
        set tk_gaq_in_class to no
        set tk_gaq_escaped to no
        while tk_gaq_i < tk_gaq_n
            set tk_gaq_ch to text.slice(pattern, tk_gaq_i, 1)
            if tk_gaq_escaped is yes then
                set tk_gaq_escaped to no
            else if tk_gaq_in_class is yes then
                if tk_gaq_ch is "\\" then
                    set tk_gaq_escaped to yes
                else if tk_gaq_ch is "]" then
                    set tk_gaq_in_class to no
                end
            else if tk_gaq_ch is "\\" then
                set tk_gaq_escaped to yes
            else if tk_gaq_ch is "[" then
                set tk_gaq_in_class to yes
            else if tk_gaq_ch is "(" then
                set tk_gaq_next to tk_gaq_i + 1
                if tk_gaq_i + 2 < tk_gaq_n then
                    if text.slice(pattern, tk_gaq_i + 1, 1) is "?" and text.slice(pattern, tk_gaq_i + 2, 1) is ":" then
                        set tk_gaq_next to tk_gaq_i + 3
                    end
                end
                set tk_gaq_stack to {has_alt: no, has_quant: no, next: tk_gaq_stack}
                set tk_gaq_i to tk_gaq_next - 1
            else if tk_gaq_ch is "|" then
                if tk_gaq_stack is not nothing then
                    set tk_gaq_stack.has_alt to yes
                end
            else if tk_gaq_ch is "*" or tk_gaq_ch is "+" or tk_gaq_ch is "{" or tk_gaq_ch is "?" then
                if tk_gaq_stack is not nothing then
                    set tk_gaq_stack.has_quant to yes
                end
            else if tk_gaq_ch is ")" then
                if tk_gaq_stack is not nothing then
                    set tk_gaq_closed to tk_gaq_stack
                    if tk_gaq_closed.has_alt is yes and tk_gaq_closed.has_quant is yes then
                        give back yes
                    end
                    set tk_gaq_stack to tk_gaq_closed.next
                    if tk_gaq_stack is not nothing then
                        if tk_gaq_closed.has_alt is yes then
                            set tk_gaq_stack.has_alt to yes
                        end
                        if tk_gaq_closed.has_quant is yes then
                            set tk_gaq_stack.has_quant to yes
                        end
                    end
                end
            end
            set tk_gaq_i to tk_gaq_i + 1
        end
        give back no
    end

    to _tk_pattern_top_level_branches(pattern)
        set tk_ptb_branches to []
        set tk_ptb_start to 0
        set tk_ptb_depth to 0
        set tk_ptb_in_class to no
        set tk_ptb_escaped to no
        set tk_ptb_i to 0
        set tk_ptb_n to length(pattern)
        while tk_ptb_i < tk_ptb_n
            set tk_ptb_ch to text.slice(pattern, tk_ptb_i, 1)
            if tk_ptb_escaped is yes then
                set tk_ptb_escaped to no
            else if tk_ptb_in_class is yes then
                if tk_ptb_ch is "\\" then
                    set tk_ptb_escaped to yes
                else if tk_ptb_ch is "]" then
                    set tk_ptb_in_class to no
                end
            else if tk_ptb_ch is "\\" then
                set tk_ptb_escaped to yes
            else if tk_ptb_ch is "[" then
                set tk_ptb_in_class to yes
            else if tk_ptb_ch is "(" then
                set tk_ptb_depth to tk_ptb_depth + 1
            else if tk_ptb_ch is ")" then
                if tk_ptb_depth > 0 then
                    set tk_ptb_depth to tk_ptb_depth - 1
                end
            else if tk_ptb_ch is "|" and tk_ptb_depth is 0 then
                append("tk_ptb_branches", text.slice(pattern, tk_ptb_start, tk_ptb_i - tk_ptb_start))
                set tk_ptb_start to tk_ptb_i + 1
            end
            set tk_ptb_i to tk_ptb_i + 1
        end
        append("tk_ptb_branches", text.slice(pattern, tk_ptb_start, tk_ptb_n - tk_ptb_start))
        give back tk_ptb_branches
    end

    // Prove a single top-level branch is linear on long inputs: every
    // quantifier must be unbounded (+ or *, or {m,}) and must be terminal after
    // its atom/group up to closing group boundaries. Suffixes such as a+b,
    // bounded repeats, and repeated groups with internal quantifiers fail.
    to _tk_branch_proven_linear(branch)
        set tk_bpl_i to 0
        set tk_bpl_n to length(branch)
        while tk_bpl_i < tk_bpl_n
            set tk_bpl_ch to text.slice(branch, tk_bpl_i, 1)
            if tk_bpl_ch is "\\" then
                if tk_bpl_i + 1 < tk_bpl_n then
                    set tk_bpl_code to text.slice(branch, tk_bpl_i + 1, 1)
                    set tk_bpl_escape_group to no
                    if tk_bpl_code is "p" or tk_bpl_code is "P" then
                        if tk_bpl_i + 2 < tk_bpl_n then
                            if text.slice(branch, tk_bpl_i + 2, 1) is "{" then
                                set tk_bpl_escape_group to yes
                            end
                        end
                    end
                    if tk_bpl_escape_group is yes then
                        set tk_bpl_j to tk_bpl_i + 3
                        while tk_bpl_j < tk_bpl_n
                            if text.slice(branch, tk_bpl_j, 1) is "}" then
                                break
                            end
                            set tk_bpl_j to tk_bpl_j + 1
                        end
                        set tk_bpl_i to tk_bpl_j + 1
                    else
                        set tk_bpl_i to tk_bpl_i + 2
                    end
                else
                    set tk_bpl_i to tk_bpl_i + 1
                end
            else if tk_bpl_ch is "[" then
                set tk_bpl_i to tk_bpl_i + 1
                while tk_bpl_i < tk_bpl_n
                    set tk_bpl_cc to text.slice(branch, tk_bpl_i, 1)
                    if tk_bpl_cc is "\\" then
                        set tk_bpl_i to tk_bpl_i + 2
                    else if tk_bpl_cc is "]" then
                        set tk_bpl_i to tk_bpl_i + 1
                        break
                    else
                        set tk_bpl_i to tk_bpl_i + 1
                    end
                end
            else if tk_bpl_ch is "(" then
                set tk_bpl_group_skip to no
                if tk_bpl_i + 2 < tk_bpl_n then
                    if text.slice(branch, tk_bpl_i + 1, 1) is "?" and text.slice(branch, tk_bpl_i + 2, 1) is ":" then
                        set tk_bpl_i to tk_bpl_i + 2
                        set tk_bpl_group_skip to yes
                    end
                end
                if tk_bpl_group_skip is no then
                    set tk_bpl_i to tk_bpl_i + 1
                end
            else if tk_bpl_ch is "+" or tk_bpl_ch is "*" then
                set tk_bpl_j to tk_bpl_i + 1
                if tk_bpl_j < tk_bpl_n then
                    if text.slice(branch, tk_bpl_j, 1) is "?" then
                        set tk_bpl_j to tk_bpl_j + 1
                    end
                end
                set tk_bpl_k to tk_bpl_j
                while tk_bpl_k < tk_bpl_n
                    if text.slice(branch, tk_bpl_k, 1) is not ")" then
                        give back no
                    end
                    set tk_bpl_k to tk_bpl_k + 1
                end
                set tk_bpl_i to tk_bpl_j
            else if tk_bpl_ch is "{" then
                set tk_bpl_q to _tk_brace_quantifier(branch, tk_bpl_i)
                if tk_bpl_q.valid is no or length(tk_bpl_q.min) is 0 or tk_bpl_q.comma is no or length(tk_bpl_q.max) > 0 then
                    give back no
                end
                // Only {1,} is equivalent to +. Larger lower bounds still
                // retry long failing runs from every start offset.
                if _tk_parse_bounded_digits(tk_bpl_q.min, MAX_QUANTIFIER) is not 1 then
                    give back no
                end
                set tk_bpl_k to tk_bpl_q.close + 1
                if tk_bpl_k < tk_bpl_n then
                    if text.slice(branch, tk_bpl_k, 1) is "?" then
                        set tk_bpl_k to tk_bpl_k + 1
                    end
                end
                while tk_bpl_k < tk_bpl_n
                    if text.slice(branch, tk_bpl_k, 1) is not ")" then
                        give back no
                    end
                    set tk_bpl_k to tk_bpl_k + 1
                end
                set tk_bpl_i to tk_bpl_q.close + 1
            else if tk_bpl_ch is "?" then
                // Optional atoms are not unbounded; only lazy markers after a
                // quantifier are already skipped above.
                give back no
            else
                set tk_bpl_i to tk_bpl_i + 1
            end
        end
        give back yes
    end

    to _tk_pattern_proven_linear(pattern)
        set tk_ppl_branches to _tk_pattern_top_level_branches(pattern)
        for each tk_ppl_branch in tk_ppl_branches
            if _tk_branch_proven_linear(tk_ppl_branch) is no then
                give back no
            end
        end
        give back yes
    end

    to _tk_pattern_risky(pattern)
        if pattern is DEFAULT_PATTERN or pattern is BASE_PATTERN then
            give back no
        end
        set tk_prs_in_class to no
        set tk_prs_escaped to no
        set tk_prs_product to 1
        set tk_prs_i to 0
        set tk_prs_n to length(pattern)
        while tk_prs_i < tk_prs_n
            set tk_prs_ch to text.slice(pattern, tk_prs_i, 1)
            if tk_prs_escaped then
                set tk_prs_escaped to no
            else if tk_prs_in_class then
                if tk_prs_ch is "\\" then
                    set tk_prs_escaped to yes
                else if tk_prs_ch is "]" then
                    set tk_prs_in_class to no
                end
            else if tk_prs_ch is "\\" then
                set tk_prs_escaped to yes
            else if tk_prs_ch is "[" then
                set tk_prs_in_class to yes
            else if tk_prs_ch is "+" or tk_prs_ch is "*" then
                if _tk_quantifier_followed_by_atom(pattern, tk_prs_i, tk_prs_i + 1, no) then
                    give back yes
                end
            else if tk_prs_ch is "{" then
                set tk_prs_q to _tk_brace_quantifier(pattern, tk_prs_i)
                if tk_prs_q.valid is yes then
                    // Bounded quantifiers are just as dangerous as unbounded
                    // ones when a large exact/upper bound is followed by a
                    // consuming suffix (a{10000}[^a]) or applied to long input.
                    // Empty-minimum forms like {,4096} have min=0 and must be
                    // inspected through their explicit upper bound too.
                    set tk_prs_bounded to yes
                    if tk_prs_q.comma is yes and length(tk_prs_q.max) is 0 then
                        set tk_prs_bounded to no
                    end
                    if tk_prs_q.comma is no or length(tk_prs_q.max) > 0 then
                        set tk_prs_bound to 0
                        if length(tk_prs_q.min) > 0 then
                            set tk_prs_bound to _tk_parse_bounded_digits(tk_prs_q.min, MAX_QUANTIFIER)
                        end
                        if length(tk_prs_q.max) > 0 then
                            set tk_prs_bound to _tk_parse_bounded_digits(tk_prs_q.max, MAX_QUANTIFIER)
                        end
                        if tk_prs_bound > MAX_RISKY_PATTERN_INPUT then
                            give back yes
                        end
                        if tk_prs_bound > 1 then
                            if tk_prs_product > MAX_SAFE_BOUNDED_REPEAT_PRODUCT then
                                give back yes
                            end
                            set tk_prs_product to tk_prs_product * tk_prs_bound
                            if tk_prs_product > MAX_SAFE_BOUNDED_REPEAT_PRODUCT then
                                give back yes
                            end
                        end
                    else
                        // Lower-bound unbounded {m,}: any m > 1 is risky on
                        // long inputs unless it is one of the supported
                        // whitespace delimiter forms within the legacy bound.
                        set tk_prs_lower to 0
                        if length(tk_prs_q.min) > 0 then
                            set tk_prs_lower to _tk_parse_bounded_digits(tk_prs_q.min, MAX_QUANTIFIER)
                        end
                        if tk_prs_lower > 1 then
                            if tk_prs_lower > MAX_RISKY_PATTERN_INPUT then
                                if _tk_is_whitespace_pattern(pattern) is no then
                                    give back yes
                                end
                                if tk_prs_lower > MAX_WHITESPACE_UNBOUNDED_LOWER then
                                    give back yes
                                end
                            else if _tk_is_whitespace_pattern(pattern) is no then
                                give back yes
                            end
                        end
                    end
                    if _tk_quantifier_followed_by_atom(pattern, tk_prs_i, tk_prs_q.stop, tk_prs_bounded) then
                        give back yes
                    end
                    set tk_prs_i to tk_prs_q.close
                end
            end
            set tk_prs_i to tk_prs_i + 1
        end
        give back no
    end

    to _tk_pattern_bounded_work_product(pattern)
        set tk_bwp_product to 1
        set tk_bwp_found to no
        set tk_bwp_in_class to no
        set tk_bwp_escaped to no
        set tk_bwp_i to 0
        set tk_bwp_n to length(pattern)
        while tk_bwp_i < tk_bwp_n
            set tk_bwp_ch to text.slice(pattern, tk_bwp_i, 1)
            if tk_bwp_escaped is yes then
                set tk_bwp_escaped to no
                set tk_bwp_i to tk_bwp_i + 1
            else if tk_bwp_in_class is yes then
                if tk_bwp_ch is "\\" then
                    set tk_bwp_escaped to yes
                else if tk_bwp_ch is "]" then
                    set tk_bwp_in_class to no
                end
                set tk_bwp_i to tk_bwp_i + 1
            else if tk_bwp_ch is "\\" then
                set tk_bwp_escaped to yes
                set tk_bwp_i to tk_bwp_i + 1
            else if tk_bwp_ch is "[" then
                set tk_bwp_in_class to yes
                set tk_bwp_i to tk_bwp_i + 1
            else if tk_bwp_ch is "{" then
                set tk_bwp_q to _tk_brace_quantifier(pattern, tk_bwp_i)
                if tk_bwp_q.valid is yes then
                    set tk_bwp_upper to 0
                    if tk_bwp_q.comma is no or length(tk_bwp_q.max) > 0 then
                        if length(tk_bwp_q.max) > 0 then
                            set tk_bwp_upper to _tk_parse_bounded_digits(tk_bwp_q.max, MAX_QUANTIFIER)
                        else if length(tk_bwp_q.min) > 0 then
                            set tk_bwp_upper to _tk_parse_bounded_digits(tk_bwp_q.min, MAX_QUANTIFIER)
                        end
                    else if length(tk_bwp_q.min) > 0 then
                        // Count the lower bound of unbounded {m,} forms in
                        // the work budget as well; m copies are mandatory per
                        // attempted match.
                        set tk_bwp_upper to _tk_parse_bounded_digits(tk_bwp_q.min, MAX_QUANTIFIER)
                    end
                    if tk_bwp_upper > 1 then
                        set tk_bwp_found to yes
                        if tk_bwp_product > MAX_BOUNDED_PATTERN_WORK then
                            set tk_bwp_product to MAX_BOUNDED_PATTERN_WORK + 1
                        else
                            set tk_bwp_product to tk_bwp_product * tk_bwp_upper
                            if tk_bwp_product > MAX_BOUNDED_PATTERN_WORK then
                                set tk_bwp_product to MAX_BOUNDED_PATTERN_WORK + 1
                            end
                        end
                    end
                    set tk_bwp_i to tk_bwp_q.stop
                else
                    set tk_bwp_i to tk_bwp_i + 1
                end
            else
                set tk_bwp_i to tk_bwp_i + 1
            end
        end
        give back {found: tk_bwp_found, product: tk_bwp_product}
    end

    to _tk_guard_pattern_input(value, pattern)
        set tk_gp_len to _tk_codepoint_length(value)
        if tk_gp_len > 0 then
            set tk_gp_bounded to _tk_pattern_bounded_work_product(pattern)
            if tk_gp_bounded.found is yes then
                set tk_gp_work to tk_gp_bounded.product * tk_gp_len
                if tk_gp_work > MAX_BOUNDED_PATTERN_WORK then
                    if _tk_pattern_proven_linear(pattern) is no then
                        _tk_fail("split pattern with unbounded quantifiers exceeds the safe input length of " + to_text(MAX_RISKY_PATTERN_INPUT))
                    end
                end
            end
        end
        if tk_gp_len > MAX_RISKY_PATTERN_INPUT and _tk_pattern_risky(pattern) then
            if _tk_pattern_proven_linear(pattern) is no then
                _tk_fail("split pattern with unbounded quantifiers exceeds the safe input length of " + to_text(MAX_RISKY_PATTERN_INPUT))
            end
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
            _tk_check_text_utf8(tk_jp_text, label)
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
                set tk_sp_split_result to _tk_trim_edges(tk_sp_split_result)
                give back _tk_limit_tokens(tk_sp_split_result, "split_pattern result")
            end
            give back _tk_limit_tokens(_tk_gpt2_matches(tk_sp_text, "split_pattern result"), "split_pattern result")
        end
        if tk_sp_mode is "split" then
            set tk_sp_custom_cap_message to "split_pattern result exceeds the maximum token budget of " + to_text(MAX_TOKENS)
            _tk_count_pattern_matches_capped(tk_sp_text, tk_sp_pattern, MAX_TOKENS, tk_sp_custom_cap_message)
            if regex.match("", tk_sp_pattern) is not nothing and _tk_pattern_is_anchored(tk_sp_pattern) is no then
                set tk_sp_split_result to _tk_regex_split_compat(tk_sp_text, tk_sp_pattern)
            else
                set tk_sp_split_result to regex.split(tk_sp_text, tk_sp_pattern)
            end
            set tk_sp_split_result to _tk_trim_edges(tk_sp_split_result)
            give back _tk_limit_tokens(tk_sp_split_result, "split_pattern result")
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
        // Fail closed instead of silently switching representation. A vocab
        // that carries most of the non-ASCII byte sentinels but not the full
        // 256-token alphabet is a truncated or hostile byte-level vocabulary;
        // treating it as plain text would silently change decode/count
        // semantics. Callers can still force either behavior explicitly.
        if _tk_byte_sentinel_partial_count(vocab) >= MIN_BYTE_SENTINEL_PARTIAL then
            _tk_fail("vocabulary appears byte-level but is missing part of the 256-token byte alphabet; pass {byte_level: yes} or {byte_level: no} explicitly")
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
            // Non-byte-level symbols are decoded characters, not UTF-8 bytes.
            // Check the documented character budget before byte conversion so
            // valid multi-byte pieces below MAX_PIECE_SYMBOLS stay accepted.
            if length(piece) > MAX_PIECE_SYMBOLS then
                _tk_fail("token piece exceeds the maximum symbol budget of " + to_text(MAX_PIECE_SYMBOLS))
            end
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
                for each tk_ps_char in _tk_decode_chars(tk_ps_data)
                    append("tk_ps_out", tk_ps_char)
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

    to _tk_merge_symbols(symbols, ranks, budget)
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
        set tk_ms_global_pushes to budget.pushes
        set tk_ms_global_steps to budget.steps
        set tk_ms_work to budget.work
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
                set tk_ms_global_pushes to tk_ms_global_pushes + 1
                if tk_ms_pushes > tk_ms_push_budget or tk_ms_global_pushes > MAX_MERGE_HEAP_NODES then
                    _tk_fail("merge heap exceeded the maximum growth budget")
                end
                set tk_ms_heap to _tk_heap_push(tk_ms_heap, tk_ms_rank, tk_ms_i, tk_ms_key)
            end
            set tk_ms_i to tk_ms_i + 1
        end
        while tk_ms_heap is not nothing
            set tk_ms_steps to tk_ms_steps + 1
            set tk_ms_global_steps to tk_ms_global_steps + 1
            if tk_ms_steps > tk_ms_step_budget or tk_ms_global_steps > MAX_MERGE_STEPS then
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
                                    set tk_ms_global_pushes to tk_ms_global_pushes + 1
                                    if tk_ms_pushes > tk_ms_push_budget or tk_ms_global_pushes > MAX_MERGE_HEAP_NODES then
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
                                    set tk_ms_global_pushes to tk_ms_global_pushes + 1
                                    if tk_ms_pushes > tk_ms_push_budget or tk_ms_global_pushes > MAX_MERGE_HEAP_NODES then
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
        set budget.work to tk_ms_work
        set budget.pushes to tk_ms_global_pushes
        set budget.steps to tk_ms_global_steps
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

    to _tk_encode_piece(piece, forward, ranks, byte_level, sentinels, merge_budget)
        set tk_ep_symbols to _tk_merge_symbols(_tk_piece_symbols(piece, byte_level, sentinels), ranks, merge_budget)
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
        set tk_en_merge_budget to {work: 0, pushes: 0, steps: 0}
        for each tk_en_piece in tk_en_pieces
            for each tk_en_id in _tk_encode_piece(tk_en_piece, tk_en_forward, tk_en_ranks, tk_en_byte_level, tk_en_sentinels, tk_en_merge_budget)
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

    to _tk_allow_unknown_tokens(options, label)
        if is_record(options) then
            if "allow_unknown_tokens" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "allow_unknown_tokens"), label + " allow_unknown_tokens")
            end
        end
        give back no
    end

    to _tk_check_text_token_membership(token, forward)
        // Fail closed for every text token, including empty text. Public
        // decode/count entry points enforce the documented reserved no-op
        // contract for empty token text before calling this helper.
        if _tk_lookup(forward, token) is nothing then
            _tk_fail("token text is not in vocabulary")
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
            if length(tk_ul_fast) > MAX_DECODE_OUTPUT_CHARS then
                _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
            end
            give back tk_ul_fast
        end
        set tk_ul_out to []
        set tk_ul_buf to ""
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
                set tk_ul_add to tk_ul_run - tk_ul_i
                if tk_ul_chars + tk_ul_add > MAX_DECODE_OUTPUT_CHARS then
                    _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
                end
                set tk_ul_chars to tk_ul_chars + tk_ul_add
                set tk_ul_buf to tk_ul_buf + _tk_utf8_bytes_text(data, tk_ul_i, tk_ul_add)
                if length(tk_ul_buf) >= MAX_DECODE_BUFFER_CHARS then
                    append("tk_ul_out", tk_ul_buf)
                    set tk_ul_buf to ""
                end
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
                    set tk_ul_add to tk_ul_run - tk_ul_i
                    if tk_ul_chars + tk_ul_add > MAX_DECODE_OUTPUT_CHARS then
                        _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
                    end
                    set tk_ul_chars to tk_ul_chars + tk_ul_add
                    set tk_ul_left to tk_ul_add
                    while tk_ul_left > 0
                        set tk_ul_take to tk_ul_left
                        if tk_ul_take > 1024 then
                            set tk_ul_take to 1024
                        end
                        set tk_ul_buf to tk_ul_buf + _tk_repeat_string("\uFFFD", tk_ul_take)
                        if length(tk_ul_buf) >= MAX_DECODE_BUFFER_CHARS then
                            append("tk_ul_out", tk_ul_buf)
                            set tk_ul_buf to ""
                        end
                        set tk_ul_left to tk_ul_left - tk_ul_take
                    end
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
                        if tk_ul_chars + 1 > MAX_DECODE_OUTPUT_CHARS then
                            _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
                        end
                        set tk_ul_chars to tk_ul_chars + 1
                        set tk_ul_buf to tk_ul_buf + _tk_utf8_bytes_text(data, tk_ul_i, tk_ul_n)
                        if length(tk_ul_buf) >= MAX_DECODE_BUFFER_CHARS then
                            append("tk_ul_out", tk_ul_buf)
                            set tk_ul_buf to ""
                        end
                        set tk_ul_i to tk_ul_i + tk_ul_n
                    else if tk_ul_j >= tk_ul_len then
                        if tk_ul_chars + 1 > MAX_DECODE_OUTPUT_CHARS then
                            _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
                        end
                        set tk_ul_chars to tk_ul_chars + 1
                        set tk_ul_buf to tk_ul_buf + "\uFFFD"
                        if length(tk_ul_buf) >= MAX_DECODE_BUFFER_CHARS then
                            append("tk_ul_out", tk_ul_buf)
                            set tk_ul_buf to ""
                        end
                        set tk_ul_i to tk_ul_len
                    else
                        if tk_ul_chars + 1 > MAX_DECODE_OUTPUT_CHARS then
                            _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
                        end
                        set tk_ul_chars to tk_ul_chars + 1
                        set tk_ul_buf to tk_ul_buf + "\uFFFD"
                        if length(tk_ul_buf) >= MAX_DECODE_BUFFER_CHARS then
                            append("tk_ul_out", tk_ul_buf)
                            set tk_ul_buf to ""
                        end
                        set tk_ul_i to tk_ul_j
                    end
                end
            end
        end
        if length(tk_ul_buf) > 0 then
            append("tk_ul_out", tk_ul_buf)
        end
        give back join(tk_ul_out, "")
    end

    to decode_bpe(tokens, vocab, options)
        _tk_options_check(options, "decode_bpe options", ["byte_level", "bytes", "allow_unknown_tokens"], no)
        set tk_de_reverse to _tk_vocab_reverse(vocab)
        set tk_de_byte_level to _tk_byte_level(options, vocab)
        set tk_de_allow_unknown to _tk_allow_unknown_tokens(options, "decode_bpe")
        set tk_de_forward to nothing
        if tk_de_allow_unknown is no then
            set tk_de_forward to _tk_vocab_forward(vocab)
        end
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
            set tk_de_text to _tk_text(tk_de_text, "token text")
            // Documented reserved no-op token contract: empty token text is
            // never resolved through vocabulary membership, like the existing
            // empty-ID behavior, and contributes no bytes/output.
            if length(tk_de_text) > 0 then
                append("tk_de_pieces", tk_de_text)
            end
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
                        set tk_de_piece_chars to _tk_decode_chars(bytes.from_text(tk_de_piece))
                        for each tk_de_char in tk_de_piece_chars
                            set tk_de_byte to collections.get(tk_de_map, tk_de_char).value
                            if tk_de_byte is nothing then
                                _tk_fail("token text is not byte-level encoded")
                            end
                            append("tk_de_bytes", tk_de_byte)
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
            if tk_de_allow_unknown is no then
                for each tk_de_known in tk_de_pieces
                    _tk_check_text_token_membership(tk_de_known, tk_de_forward)
                end
            end
            // Empty byte-level tokens are no-ops and must never short-circuit
            // decoding of the remaining tokens; _tk_utf8_lossy handles an
            // empty byte stream by returning "".
            give back _tk_utf8_lossy(tk_de_bytes)
        end
        if tk_de_allow_unknown is no then
            for each tk_de_known in tk_de_pieces
                _tk_check_text_token_membership(tk_de_known, tk_de_forward)
            end
        end
        set tk_de_chars to 0
        for each tk_de_out_piece in tk_de_pieces
            set tk_de_chars to tk_de_chars + length(tk_de_out_piece)
            if tk_de_chars > MAX_DECODE_OUTPUT_CHARS then
                _tk_fail("decoded text exceeds the maximum output budget of " + to_text(MAX_DECODE_OUTPUT_CHARS) + " characters")
            end
        end
        give back join(tk_de_pieces, "")
    end

    to _tk_count_check_tokens(tokens, reverse, byte_level, forward, allow_unknown)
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
            set tk_cc_text to _tk_text(tk_cc_text, "token text")
            // Reserved no-op token contract: omit empty text from membership
            // and byte-level validation while list length still counts it.
            if length(tk_cc_text) > 0 then
                append("tk_cc_texts", tk_cc_text)
            end
        end
        _tk_check_token_text_budget(tk_cc_texts, "token list")
        if byte_level then
            set tk_cc_map to _tk_sentinel_map()
            for each tk_cc_text in tk_cc_texts
                for each tk_cc_char in _tk_decode_chars(bytes.from_text(tk_cc_text))
                    if collections.get(tk_cc_map, tk_cc_char).value is nothing then
                        _tk_fail("token text is not byte-level encoded")
                    end
                end
            end
        end
        if allow_unknown is no then
            for each tk_cc_known in tk_cc_texts
                _tk_check_text_token_membership(tk_cc_known, forward)
            end
        end
        give back nothing
    end

    to count_tokens(value, vocab, merges, options)
        // Text input uses the same option schema as encode_bpe, including its
        // plain-text pattern shorthand. List input is already tokenized: it
        // validates the options record, vocabulary, yes/no flags, and tokens,
        // but merges and pre-tokenization patterns are not used and therefore
        // are not validated (malformed/oversized merge tables or bad patterns
        // must not reject a pre-tokenized token list).
        if is_list(value) then
            _tk_options_check(options, "count_tokens options", ["pattern", "split_pattern", "token_pattern", "split", "pre_tokenize", "byte_level", "bytes", "allow_unknown_tokens"], yes)
            if length(value) > MAX_TOKENS then
                _tk_fail("token list exceeds the maximum token budget of " + to_text(MAX_TOKENS))
            end
            _tk_check_token_text_budget(value, "token list")
            set tk_ct_reverse to _tk_vocab_reverse(vocab)
            set tk_ct_byte_level to _tk_byte_level(options, vocab)
            set tk_ct_allow_unknown to _tk_allow_unknown_tokens(options, "count_tokens")
            set tk_ct_forward to nothing
            if tk_ct_allow_unknown is no then
                set tk_ct_forward to _tk_vocab_forward(vocab)
            end
            // Validate split/pre_tokenize flags for schema parity; the
            // result is not used because list input is never split.
            _tk_should_split(options)
            _tk_count_check_tokens(value, tk_ct_reverse, tk_ct_byte_level, tk_ct_forward, tk_ct_allow_unknown)
            give back length(value)
        end
        _tk_options_check(options, "count_tokens options", ["pattern", "split_pattern", "token_pattern", "split", "pre_tokenize", "byte_level", "bytes"], yes)
        give back length(encode_bpe(value, vocab, merges, options))
    end

    export split_pattern, encode_bpe, decode_bpe, count_tokens
end
