module ai_bm25_rank
    constant DEFAULT_K1 to 1.5
    constant DEFAULT_B to 0.75
    constant SPLIT_PATTERN to "[^\\pL\\pN\\pM]+"
    constant NUMBER_PATTERN to "\\A\\pN+\\z"
    constant CONTENT_CHAR_PATTERN to "\\A[\\pL\\pN]\\z"
    constant ASCII_ALNUM_PATTERN to "[A-Za-z0-9]"
    constant ASCII_LETTER_PATTERN to "[A-Za-z]"
    constant ASCII_DIGITS_PATTERN to "\\A[0-9]+\\z"
    constant NON_ASCII_PATTERN to "[^\\x00-\\x7F]"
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
    // Byte-aware comparison budget: string comparisons scan UTF-8 bytes, so
    // long shared-prefix tokens can multiply cell costs by their byte length.
    constant BM25_MAX_COMPARE_CHARS to 64000000
    // Normalization performs a bounded constant amount of host work per input
    // character (trimming, UTF-8 decoding, compatibility folding, lowercasing,
    // mark scanning/reordering, and composition). Pure ASCII costs 4 host
    // operations per raw character, preserving the documented 2,000,000-character
    // corpus ceiling (4 * 2,000,000 = 8,000,000) exactly. Non-ASCII characters
    // can additionally trigger bounded sorted-table binary-search probes and
    // mark handling, so they carry an explicit per-character surcharge below;
    // adversarial combining-mark corpora cannot hide table work behind the
    // ASCII allowance.
    constant BM25_MAX_NORMALIZE_CHARS to 8000000
    constant BM25_NORMALIZE_OPS_PER_CHAR to 4
    // Non-ASCII characters can require bounded binary-search table probes
    // (12 probes max per table, up to two tables) plus mark handling. Charge
    // that work explicitly so adversarial non-ASCII mark corpora cannot hide
    // behind the ASCII 4-ops-per-character allowance, while pure ASCII inputs
    // keep the documented 2,000,000-character / 8,000,000-operation ceiling.
    constant BM25_NORMALIZE_TABLE_OPS_PER_CHAR to 32
    // Canonical decomposition can expand each raw code point by up to four
    // code points (the Unicode NFD expansion ceiling). Charge the expanded
    // length explicitly for decomposition/composition work, plus a separate
    // per-character charge for bounded in-package mark-class sorting, so
    // adversarial mark clusters cannot exceed the documented operation
    // ceiling through expansion alone.
    constant BM25_MAX_NFD_EXPANSION to 4
    constant BM25_NORMALIZE_EXPANDED_OPS_PER_CHAR to 112
    constant BM25_MARK_SORT_OPS_PER_CHAR to 16
    // Escaped fallback field names are ASCII hex: at most two characters per
    // input byte plus the injective "x" prefix. Cap per-name and total work.
    constant BM25_MAX_FIELD_NAME_CHARS to 32769
    constant BM25_MAX_ESCAPED_FIELD_CHARS to 8000000
    // 2^52 - 1: largest integer where n + 0.5 and n + 1 are exactly
    // representable as IEEE-754 doubles, keeping smoothed IDF precise.
    constant BM25_MAX_COUNT to 4503599627370495
    // Unicode version the canonical combining-class and decomposition tables
    // were generated from. Marks introduced by newer runtimes fall back to
    // class 230 instead of failing the whole request.
    constant BM25_UNICODE_VERSION to "16.0.0"
    // A token may expand by at most four code points during canonical
    // decomposition (the maximum NFD expansion length), so cap the expanded
    // character list to keep adversarial mark clusters bounded.
    constant BM25_MAX_DECOMPOSED_CHARS to 16384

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

    set _bm25_option_values to to(options, names)
        set bm25_ov_values to []
        if is_record(options) then
            set bm25_ov_keys to keys(options)
            for each bm25_ov_name in names
                if bm25_ov_name is in bm25_ov_keys then
                    set bm25_ov_candidate to collections.field(options, bm25_ov_name)
                    if bm25_ov_candidate is nothing then
                        _bm25_fail(bm25_ov_name + " must not be nothing")
                    end
                    append("bm25_ov_values", bm25_ov_candidate)
                end
            end
        end
        give back bm25_ov_values
    end

    set _bm25_option to to(options, names, fallback)
        set bm25_o_values to _bm25_option_values(options, names)
        if length(bm25_o_values) is 0 then
            give back fallback
        end
        give back bm25_o_values[0]
    end

    set _bm25_guard_chars to to(value, label)
        if length(value) > BM25_MAX_INPUT_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
        end
        // Validate the entire raw text before any regex splitting or token
        // scanning can discard/reinterpret malformed bytes (for example an
        // invalid byte sitting on a delimiter boundary).
        _bm25_validate_utf8(value)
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

    set _bm25_utf8_append to to(out, cp)
        if cp < 128 then
            append("out", cp)
        else if cp < 2048 then
            append("out", 192 + math.floor(cp / 64))
            append("out", 128 + cp % 64)
        else if cp < 65536 then
            append("out", 224 + math.floor(cp / 4096))
            append("out", 128 + math.floor(cp / 64) % 64)
            append("out", 128 + cp % 64)
        else
            append("out", 240 + math.floor(cp / 262144))
            append("out", 128 + math.floor(cp / 4096) % 64)
            append("out", 128 + math.floor(cp / 64) % 64)
            append("out", 128 + cp % 64)
        end
        give back out
    end

    set _bm25_utf8_cont to to(byte)
        if byte < 128 then
            give back no
        end
        if byte > 191 then
            give back no
        end
        give back yes
    end

    set _bm25_validate_utf8_list to to(value)
        set bm25_vu_bytes to value
        set bm25_vu_i to 0
        set bm25_vu_n to length(bm25_vu_bytes)
        while bm25_vu_i < bm25_vu_n
            set bm25_vu_b0 to bm25_vu_bytes[bm25_vu_i]
            if bm25_vu_b0 < 128 then
                set bm25_vu_i to bm25_vu_i + 1
            else if bm25_vu_b0 >= 194 and bm25_vu_b0 <= 223 then
                if bm25_vu_i + 1 >= bm25_vu_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_bytes[bm25_vu_i + 1]) then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_i to bm25_vu_i + 2
            else if bm25_vu_b0 >= 224 and bm25_vu_b0 <= 239 then
                if bm25_vu_i + 2 >= bm25_vu_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_b1 to bm25_vu_bytes[bm25_vu_i + 1]
                set bm25_vu_b2 to bm25_vu_bytes[bm25_vu_i + 2]
                if not _bm25_utf8_cont(bm25_vu_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 224 and bm25_vu_b1 < 160 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 237 and bm25_vu_b1 > 159 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_i to bm25_vu_i + 3
            else if bm25_vu_b0 >= 240 and bm25_vu_b0 <= 244 then
                if bm25_vu_i + 3 >= bm25_vu_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_b1 to bm25_vu_bytes[bm25_vu_i + 1]
                set bm25_vu_b2 to bm25_vu_bytes[bm25_vu_i + 2]
                set bm25_vu_b3 to bm25_vu_bytes[bm25_vu_i + 3]
                if not _bm25_utf8_cont(bm25_vu_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_b3) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 240 and bm25_vu_b1 < 144 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 244 and bm25_vu_b1 > 143 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_i to bm25_vu_i + 4
            else
                _bm25_fail("text must be valid UTF-8")
            end
        end
        give back bm25_vu_bytes
    end

    set _bm25_validate_utf8 to to(value)
        if length(value) is 0 then
            give back nothing
        end
        // Pure ASCII is valid UTF-8. The regex engine runs in the host and
        // rejects invalid byte sequences with an error, so any non-ASCII or
        // malformed input falls through to the explicit byte validator.
        set bm25_vu_has_non_ascii to yes
        try
            set bm25_vu_has_non_ascii to regex.is_match(value, "[^\\x00-\\x7F]")
        catch problem
            set bm25_vu_has_non_ascii to yes
        end
        if bm25_vu_has_non_ascii is no then
            give back nothing
        end
        _bm25_validate_utf8_list(bytes.from_text(value))
        give back nothing
    end

    set _bm25_compat_fold to to(value)
        set bm25_cf_bytes to bytes.from_text(value)
        set bm25_cf_out to []
        set bm25_cf_i to 0
        set bm25_cf_n to length(bm25_cf_bytes)
        while bm25_cf_i < bm25_cf_n
            set bm25_cf_b0 to bm25_cf_bytes[bm25_cf_i]
            set bm25_cf_cp to 0
            if bm25_cf_b0 < 128 then
                set bm25_cf_cp to bm25_cf_b0
                set bm25_cf_i to bm25_cf_i + 1
            else if bm25_cf_b0 >= 194 and bm25_cf_b0 <= 223 then
                if bm25_cf_i + 1 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 192) * 64 + (bm25_cf_b1 - 128)
                set bm25_cf_i to bm25_cf_i + 2
            else if bm25_cf_b0 >= 224 and bm25_cf_b0 <= 239 then
                if bm25_cf_i + 2 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                set bm25_cf_b2 to bm25_cf_bytes[bm25_cf_i + 2]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 224 and bm25_cf_b1 < 160 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 237 and bm25_cf_b1 > 159 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 224) * 4096 + (bm25_cf_b1 - 128) * 64 + (bm25_cf_b2 - 128)
                set bm25_cf_i to bm25_cf_i + 3
            else if bm25_cf_b0 >= 240 and bm25_cf_b0 <= 244 then
                if bm25_cf_i + 3 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                set bm25_cf_b2 to bm25_cf_bytes[bm25_cf_i + 2]
                set bm25_cf_b3 to bm25_cf_bytes[bm25_cf_i + 3]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b3) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 240 and bm25_cf_b1 < 144 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 244 and bm25_cf_b1 > 143 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 240) * 262144 + (bm25_cf_b1 - 128) * 4096 + (bm25_cf_b2 - 128) * 64 + (bm25_cf_b3 - 128)
                set bm25_cf_i to bm25_cf_i + 4
            else
                _bm25_fail("text must be valid UTF-8")
            end
            // NFKC compatibility folding subset: fullwidth ASCII forms,
            // ideographic space, and the standard Latin ligatures.
            if bm25_cf_cp >= 65281 and bm25_cf_cp <= 65374 then
                set bm25_cf_cp to bm25_cf_cp - 65248
            else if bm25_cf_cp is 12288 then
                set bm25_cf_cp to 32
            else if bm25_cf_cp is 8490 then
                // KELVIN SIGN compatibility-folds to K.
                set bm25_cf_cp to 75
            else if bm25_cf_cp is 8491 then
                // ANGSTROM SIGN compatibility-folds to Å.
                set bm25_cf_cp to 197
            else if bm25_cf_cp is 8486 then
                // OHM SIGN compatibility-folds to Ω.
                set bm25_cf_cp to 937
            else if bm25_cf_cp is 181 then
                // MICRO SIGN compatibility-folds to μ.
                set bm25_cf_cp to 956
            end
            if bm25_cf_cp is 64256 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
            else if bm25_cf_cp is 64257 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 105)
            else if bm25_cf_cp is 64258 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 108)
            else if bm25_cf_cp is 64259 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 105)
            else if bm25_cf_cp is 64260 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 108)
            else if bm25_cf_cp is 64261 or bm25_cf_cp is 64262 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 115)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 116)
            else
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, bm25_cf_cp)
            end
        end
        give back bytes.text(bm25_cf_out)
    end

    // Lowercase with the documented casefold addition for final sigma: ς and
    // σ represent the same Greek letter, so both map to σ while lowercase is
    // enabled. Other multi-character casefold expansions are intentionally not
    // applied (ß stays ß), matching the package's lowercase-based policy.
    set _bm25_lowercase_text to to(value)
        set bm25_lt_out to lowercase(value)
        if length(bytes.from_text(bm25_lt_out)) is length(bm25_lt_out) then
            give back bm25_lt_out
        end
        give back regex.replace(bm25_lt_out, "ς", "σ")
    end

    set _bm25_compose_latin to to(base, mark)
        if base is "ô" then
            if mark is "\u0300" then give back "ồ" end
            if mark is "\u0301" then give back "ố" end
            if mark is "\u0303" then give back "ỗ" end
            if mark is "\u0309" then give back "ổ" end
            if mark is "\u0323" then give back "ộ" end
        else if base is "Ô" then
            if mark is "\u0300" then give back "Ồ" end
            if mark is "\u0301" then give back "Ố" end
            if mark is "\u0303" then give back "Ỗ" end
            if mark is "\u0309" then give back "Ổ" end
            if mark is "\u0323" then give back "Ộ" end
        else if base is "â" then
            if mark is "\u0300" then give back "ầ" end
            if mark is "\u0301" then give back "ấ" end
            if mark is "\u0303" then give back "ẫ" end
            if mark is "\u0309" then give back "ẩ" end
            if mark is "\u0323" then give back "ậ" end
        else if base is "Â" then
            if mark is "\u0300" then give back "Ầ" end
            if mark is "\u0301" then give back "Ấ" end
            if mark is "\u0303" then give back "Ẫ" end
            if mark is "\u0309" then give back "Ẩ" end
            if mark is "\u0323" then give back "Ậ" end
        else if base is "ă" then
            if mark is "\u0300" then give back "ằ" end
            if mark is "\u0301" then give back "ắ" end
            if mark is "\u0303" then give back "ẵ" end
            if mark is "\u0309" then give back "ẳ" end
            if mark is "\u0323" then give back "ặ" end
        else if base is "Ă" then
            if mark is "\u0300" then give back "Ằ" end
            if mark is "\u0301" then give back "Ắ" end
            if mark is "\u0303" then give back "Ẵ" end
            if mark is "\u0309" then give back "Ẳ" end
            if mark is "\u0323" then give back "Ặ" end
        else if base is "ê" then
            if mark is "\u0300" then give back "ề" end
            if mark is "\u0301" then give back "ế" end
            if mark is "\u0303" then give back "ễ" end
            if mark is "\u0309" then give back "ể" end
            if mark is "\u0323" then give back "ệ" end
        else if base is "Ê" then
            if mark is "\u0300" then give back "Ề" end
            if mark is "\u0301" then give back "Ế" end
            if mark is "\u0303" then give back "Ễ" end
            if mark is "\u0309" then give back "Ể" end
            if mark is "\u0323" then give back "Ệ" end
        else if base is "ơ" then
            if mark is "\u0300" then give back "ờ" end
            if mark is "\u0301" then give back "ớ" end
            if mark is "\u0303" then give back "ỡ" end
            if mark is "\u0309" then give back "ở" end
            if mark is "\u0323" then give back "ợ" end
        else if base is "Ơ" then
            if mark is "\u0300" then give back "Ờ" end
            if mark is "\u0301" then give back "Ớ" end
            if mark is "\u0303" then give back "Ỡ" end
            if mark is "\u0309" then give back "Ở" end
            if mark is "\u0323" then give back "Ợ" end
        else if base is "ư" then
            if mark is "\u0300" then give back "ừ" end
            if mark is "\u0301" then give back "ứ" end
            if mark is "\u0303" then give back "ữ" end
            if mark is "\u0309" then give back "ử" end
            if mark is "\u0323" then give back "ự" end
        else if base is "Ư" then
            if mark is "\u0300" then give back "Ừ" end
            if mark is "\u0301" then give back "Ứ" end
            if mark is "\u0303" then give back "Ữ" end
            if mark is "\u0309" then give back "Ử" end
            if mark is "\u0323" then give back "Ự" end
        else if base is "ạ" then
            if mark is "\u0302" then give back "ậ" end
            if mark is "\u0306" then give back "ặ" end
        else if base is "Ạ" then
            if mark is "\u0302" then give back "Ậ" end
            if mark is "\u0306" then give back "Ặ" end
        else if base is "ẹ" then
            if mark is "\u0302" then give back "ệ" end
        else if base is "Ẹ" then
            if mark is "\u0302" then give back "Ệ" end
        else if base is "ọ" then
            if mark is "\u0302" then give back "ộ" end
        else if base is "Ọ" then
            if mark is "\u0302" then give back "Ộ" end
        else if base is "å" then
            if mark is "\u0301" then give back "ǻ" end
        else if base is "Å" then
            if mark is "\u0301" then give back "Ǻ" end
        end
        if mark is "\u031B" then
            if base is "o" then give back "ơ" end
            if base is "O" then give back "Ơ" end
            if base is "u" then give back "ư" end
            if base is "U" then give back "Ư" end
        else if mark is "\u0309" then
            if base is "a" then give back "ả" end
            if base is "A" then give back "Ả" end
            if base is "e" then give back "ẻ" end
            if base is "E" then give back "Ẻ" end
            if base is "i" then give back "ỉ" end
            if base is "I" then give back "Ỉ" end
            if base is "o" then give back "ỏ" end
            if base is "O" then give back "Ỏ" end
            if base is "u" then give back "ủ" end
            if base is "U" then give back "Ủ" end
            if base is "y" then give back "ỷ" end
            if base is "Y" then give back "Ỷ" end
        else if mark is "\u0323" then
            if base is "a" then give back "ạ" end
            if base is "A" then give back "Ạ" end
            if base is "e" then give back "ẹ" end
            if base is "E" then give back "Ẹ" end
            if base is "i" then give back "ị" end
            if base is "I" then give back "Ị" end
            if base is "o" then give back "ọ" end
            if base is "O" then give back "Ọ" end
            if base is "u" then give back "ụ" end
            if base is "U" then give back "Ụ" end
            if base is "y" then give back "ỵ" end
            if base is "Y" then give back "Ỵ" end
        end
        if mark is "\u0300" then
            if base is "a" then give back "à" end
            if base is "A" then give back "À" end
            if base is "e" then give back "è" end
            if base is "E" then give back "È" end
            if base is "i" then give back "ì" end
            if base is "I" then give back "Ì" end
            if base is "o" then give back "ò" end
            if base is "O" then give back "Ò" end
            if base is "u" then give back "ù" end
            if base is "U" then give back "Ù" end
        else if mark is "\u0301" then
            if base is "a" then give back "á" end
            if base is "A" then give back "Á" end
            if base is "c" then give back "ć" end
            if base is "C" then give back "Ć" end
            if base is "e" then give back "é" end
            if base is "E" then give back "É" end
            if base is "i" then give back "í" end
            if base is "I" then give back "Í" end
            if base is "l" then give back "ĺ" end
            if base is "L" then give back "Ĺ" end
            if base is "n" then give back "ń" end
            if base is "N" then give back "Ń" end
            if base is "o" then give back "ó" end
            if base is "O" then give back "Ó" end
            if base is "r" then give back "ŕ" end
            if base is "R" then give back "Ŕ" end
            if base is "s" then give back "ś" end
            if base is "S" then give back "Ś" end
            if base is "u" then give back "ú" end
            if base is "U" then give back "Ú" end
            if base is "y" then give back "ý" end
            if base is "Y" then give back "Ý" end
            if base is "z" then give back "ź" end
            if base is "Z" then give back "Ź" end
        else if mark is "\u0302" then
            if base is "a" then give back "â" end
            if base is "A" then give back "Â" end
            if base is "c" then give back "ĉ" end
            if base is "C" then give back "Ĉ" end
            if base is "e" then give back "ê" end
            if base is "E" then give back "Ê" end
            if base is "g" then give back "ĝ" end
            if base is "G" then give back "Ĝ" end
            if base is "h" then give back "ĥ" end
            if base is "H" then give back "Ĥ" end
            if base is "i" then give back "î" end
            if base is "I" then give back "Î" end
            if base is "o" then give back "ô" end
            if base is "O" then give back "Ô" end
            if base is "s" then give back "ŝ" end
            if base is "S" then give back "Ŝ" end
            if base is "u" then give back "û" end
            if base is "U" then give back "Û" end
            if base is "w" then give back "ŵ" end
            if base is "W" then give back "Ŵ" end
            if base is "y" then give back "ŷ" end
            if base is "Y" then give back "Ŷ" end
        else if mark is "\u0303" then
            if base is "a" then give back "ã" end
            if base is "A" then give back "Ã" end
            if base is "i" then give back "ĩ" end
            if base is "I" then give back "Ĩ" end
            if base is "n" then give back "ñ" end
            if base is "N" then give back "Ñ" end
            if base is "o" then give back "õ" end
            if base is "O" then give back "Õ" end
            if base is "u" then give back "ũ" end
            if base is "U" then give back "Ũ" end
        else if mark is "\u0304" then
            if base is "a" then give back "ā" end
            if base is "A" then give back "Ā" end
            if base is "e" then give back "ē" end
            if base is "E" then give back "Ē" end
            if base is "i" then give back "ī" end
            if base is "I" then give back "Ī" end
            if base is "o" then give back "ō" end
            if base is "O" then give back "Ō" end
            if base is "u" then give back "ū" end
            if base is "U" then give back "Ū" end
        else if mark is "\u0306" then
            if base is "a" then give back "ă" end
            if base is "A" then give back "Ă" end
            if base is "e" then give back "ĕ" end
            if base is "E" then give back "Ĕ" end
            if base is "g" then give back "ğ" end
            if base is "G" then give back "Ğ" end
            if base is "i" then give back "ĭ" end
            if base is "I" then give back "Ĭ" end
            if base is "o" then give back "ŏ" end
            if base is "O" then give back "Ŏ" end
            if base is "u" then give back "ŭ" end
            if base is "U" then give back "Ŭ" end
        else if mark is "\u0308" then
            if base is "a" then give back "ä" end
            if base is "A" then give back "Ä" end
            if base is "e" then give back "ë" end
            if base is "E" then give back "Ë" end
            if base is "i" then give back "ï" end
            if base is "I" then give back "Ï" end
            if base is "o" then give back "ö" end
            if base is "O" then give back "Ö" end
            if base is "u" then give back "ü" end
            if base is "U" then give back "Ü" end
            if base is "y" then give back "ÿ" end
            if base is "Y" then give back "Ÿ" end
        else if mark is "\u030A" then
            if base is "a" then give back "å" end
            if base is "A" then give back "Å" end
            if base is "u" then give back "ů" end
            if base is "U" then give back "Ů" end
        else if mark is "\u030B" then
            if base is "o" then give back "ő" end
            if base is "O" then give back "Ő" end
            if base is "u" then give back "ű" end
            if base is "U" then give back "Ű" end
        else if mark is "\u030C" then
            if base is "c" then give back "č" end
            if base is "C" then give back "Č" end
            if base is "e" then give back "ě" end
            if base is "E" then give back "Ě" end
            if base is "r" then give back "ř" end
            if base is "R" then give back "Ř" end
            if base is "s" then give back "š" end
            if base is "S" then give back "Š" end
            if base is "z" then give back "ž" end
            if base is "Z" then give back "Ž" end
        else if mark is "\u0327" then
            if base is "c" then give back "ç" end
            if base is "C" then give back "Ç" end
            if base is "s" then give back "ş" end
            if base is "S" then give back "Ş" end
        else if mark is "\u0328" then
            if base is "a" then give back "ą" end
            if base is "A" then give back "Ą" end
            if base is "e" then give back "ę" end
            if base is "E" then give back "Ę" end
            if base is "i" then give back "į" end
            if base is "I" then give back "Į" end
            if base is "u" then give back "ų" end
            if base is "U" then give back "Ų" end
            if base is "o" then give back "ǫ" end
            if base is "O" then give back "Ǫ" end
        end
        give back ""
    end

    set _bm25_is_mark to to(ch)
        give back regex.is_match(ch, "\\A\\pM\\z")
    end

    // A token is kept only when at least one character is a letter or number;
    // mark-only runs are discarded. Checking per character (instead of an unanchored regex
    // search) prevents format characters such as U+200E from being reported as
    // content merely because the host regex engine rewrote the subject.
    set _bm25_has_content to to(token)
        set bm25_hc_ascii to regex.is_match(token, ASCII_ALNUM_PATTERN)
        if bm25_hc_ascii then
            give back yes
        end
        if length(bytes.from_text(token)) is length(token) then
            give back no
        end
        set bm25_hc_index to 0
        while bm25_hc_index < length(token)
            if regex.is_match(text.slice(token, bm25_hc_index, 1), CONTENT_CHAR_PATTERN) then
                give back yes
            end
            set bm25_hc_index to bm25_hc_index + 1
        end
        give back no
    end

    // Canonical combining class (ccc) flat table generated from the Unicode
    // 16.0.0 Character Database. _bm25_ccc_keys is sorted by codepoint and
    // _bm25_ccc_classes stores one class codepoint per key at the same index.
    // Regenerate with tools/unicode_tables.py when the declared Unicode
    // version changes. Unknown future marks fall back to class 230.
    set _bm25_ccc_keys to "̴̵̶̷̸̡̢̧̨̛̖̗̘̙̜̝̞̟̠̣̤̥̦̩̪̫̬̭̮̯̰̱̲̳̹̺̻̼͇͈͉͍͎̀́̂̃̄̅̆̇̈̉̊̋̌̍̎̏̐̑̒̓̔̽̾̿̀́͂̓̈́͆͊͋͌̕̚ͅ͏͓͔͕͖͙͚͐͑͒͗͛ͣͤͥͦͧͨͩͪͫͬͭͮͯ҃҄҅҆҇͘͜͟͢͝͞͠͡҈҉ְֱֲֳִֵֶַָׇֹֺֻּֽֿׁׂًٌٍؘَؙُؚِّْٰܑ֑֖֛֢֣֤֥֦֧֪ׅٕٖٜٟۣ۪ۭܱܴܷܸܹܻܼܾ݂݄݆݈֚֭֮֒֓֔֕֗֘֙֜֝֞֟֠֡֨֩֫֬֯ׄؐؑؒؓؔؕؖؗٓٔٗ٘ٙٚٛٝٞۖۗۘۙۚۛۜ۟۠ۡۢۤۧۨ۫۬ܰܲܳܵܶܺܽܿ݀݁݃݅݇݉݊ަާިީުޫެޭޮޯްࣰࣱࣲ߲߽࡙࡚࡛࢙࢚࢛࣏࣐࣑࣒࣓ࣣࣦࣩ࣭࣮࣯ࣶࣹࣺ߫߬߭߮߯߰߱߳ࠖࠗ࠘࠙ࠛࠜࠝࠞࠟࠠࠡࠢࠣࠥࠦࠧࠩࠪࠫࠬ࠭ࢗ࢘࢜࢝࢞࢟࣊࣋࣌࣍࣎ࣔࣕࣖࣗࣘࣙࣚࣛࣜࣝࣞࣟ࣠࣡ࣤࣥࣧࣨ࣪࣫࣬ࣳࣴࣵࣷࣸࣻࣼࣽࣾࣿऀँंःऺऻ़ािीुूृॄॅॆेैॉॊोौ्ॎॏ॒॑॓॔ॕॖॗॢॣঁংঃ়ািীুূৃৄেৈোৌ্ৗৢৣ৾ਁਂਃ਼ਾਿੀੁੂੇੈੋੌ੍ੑੰੱੵઁંઃ઼ાિીુૂૃૄૅેૈૉોૌ્ૢૣૺૻૼ૽૾૿ଁଂଃ଼ାିୀୁୂୃୄେୈୋୌ୍୕ୖୗୢୣஂாிீுூெேைொோௌ்ௗఀఁంఃఄ఼ాిీుూృౄెేైొోౌ్ౕౖౢౣಁಂಃ಼ಾಿೀುೂೃೄೆೇೈೊೋೌ್ೕೖೢೣೳഀഁംഃ഻഼ാിീുൂൃൄെേൈൊോൌ്ൗൢൣඁංඃ්ාැෑිීුූෘෙේෛොෝෞෟෲෳัิีึืฺุู็่้๊๋์ํ๎ັິີຶື຺ຸູົຼ່້໊໋໌ໍ໎༹༘༙༵༷༾༿ཱཱཱིིུུྲྀཷླྀཹེཻོཽཾཿ྄ཱྀྀྂྃ྆྇ྍྎྏྐྑྒྒྷྔྕྖྗྙྚྛྜྜྷྞྟྠྡྡྷྣྤྥྦྦྷྨྩྪྫྫྷྭྮྯྰྱྲླྴྵྶྷྸྐྵྺྻྼ࿆ါာိီုူေဲဳဴဵံ့း္်ျြွှၖၗၘၙၞၟၠၢၣၤၧၨၩၪၫၬၭၱၲၳၴႂႃႄႅႆႇႈႉႊႋႌႍႏႚႛႜႝ፝፞፟ᜒᜓ᜔᜕ᜲᜳ᜴ᝒᝓᝲᝳ឴឵ាិីឹឺុូួើឿៀេែៃោៅំះៈ៉៊់៌៍៎៏័៑្៓៝᠋᠌᠍᠏ᢅᢆᢩᤠᤡᤢᤣᤤᤥᤦᤧᤨᤩᤪᤫᤰᤱᤲᤳᤴᤵᤶᤷᤸ᤻ᨘ᤹᤺ᨗᨙᨚᨛᩕᩖᩗᩘᩙᩚᩛᩜᩝᩞ᩠ᩡᩢᩣᩤᩥᩦᩧᩨᩩᩪᩫᩬᩭᩮᩯᩰᩱᩲᩳᩴ᩿᪵᪶᪷᪸᪹᪺᪽᩵᩶᩷᩸᩹᩺᩻᩼᪰᪱᪲᪳᪴᪻᪼᪾ᪿᫀ᫃᫄᫊᫁᫂᫅᫆᫇᫈᫉᫋ᫌᫍᫎᬀᬁᬂᬃᬄ᬴ᬵᬶᬷᬸᬹᬺᬻᬼᬽᬾᬿᭀᭁᭂᭃ᭄᭬᭫᭭᭮᭯᭰᭱᭲᭳ᮀᮁᮂᮡᮢᮣᮤᮥᮦᮧᮨᮩ᮪᮫ᮬᮭ᯦ᯧᯨᯩᯪᯫᯬᯭᯮᯯᯰᯱ᯲᯳ᰤᰥᰦᰧᰨᰩᰪᰫᰬᰭᰮᰯᰰᰱᰲᰳᰴᰵᰶ᳔᰷᳕᳖᳗᳘᳙᳜᳝᳞᳟᳐᳑᳒᳚᳛᳠᳡᳢᳣᳤᳥᳦᳧᳨᳭᳴᳷⃒⃓⃘⃙⃚᷐᷎᷺᷂᷊᷏᷹᷽᷿᷷᷸᳸᳹᷀᷁᷃᷄᷅᷆᷇᷈᷉᷋᷌᷑᷒ᷓᷔᷕᷖᷗᷘᷙᷚᷛᷜᷝᷞᷟᷠᷡᷢᷣᷤᷥᷦᷧᷨᷩᷪᷫᷬᷭᷮᷯᷰᷱᷲᷳᷴ᷵᷻᷾⃐⃑⃔⃕⃖⃗⃛⃜᷶᷼᷍⃝⃞⃟⃠⃡⃢⃣⃤⃥⃦⃪⃫゙゚⵿〪⃨⃬⃭⃮⃯〭〮〯〫⃧⃩⃰⳯⳰⳱ⷠⷡⷢⷣⷤⷥⷦⷧⷨⷩⷪⷫⷬⷭⷮⷯⷰⷱⷲⷳⷴⷵⷶⷷⷸⷹⷺⷻⷼⷽⷾⷿ꙯〬꙰꙱꙲ꙴꙵꙶꙷꙸꙹꙺꙻ꙼꙽ꚞꚟ꛰꛱ꠂ꠆ꠋꠣꠤꠥꠦꠧ꠬ꢀꢁꢴꢵꢶꢷꢸꢹꢺꢻꢼꢽꢾꢿꣀꣁꣂꣃ꣄ꣅ꣠꣡꣢꣣꣤꣥꣦꣧꣨꣩꣪꣫꣬꣭꣮꣯꣰꣱ꣿꤦꤧꤨꤩꤪ꤫꤬꤭ꥇꥈꥉꥊꥋꥌꥍꥎꥏꥐꥑꥒ꥓ꦀꦁꦂꦃ꦳ꦴꦵꦶꦷꦸꦹꦺꦻꦼꦽꦾꦿ꧀ꧥꨩꨪꨫꨬꨭꨮꨯꨰꨱꨲꨳꨴꨵꨶꩃꩌꩍꩻꩼꩽꪴꪰꪲꪳꪷꪸꪾ꪿꫁ꫫꫬꫭꫮꫯꫵ꫶ꯣꯤꯥꯦꯧꯨꯩꯪ꯬꯭ﬞ︀︁︂︃︄︅︆︇︈︉︊︋︌︍︎️︧︨︩︪︫︬︭𐇽𐋠︠︡︢︣︤︥︦︮︯𐍶𐍷𐍸𐍹𐍺𐨁𐨂𐨃𐨅𐨆𐨌𐨍𐨎𐨹𐨿𐨺𐫦𐨏𐨸𐫥𐴤𐴥𐴦𐴧𐵩𐵪𐵫𐵬𐵭𐺫𐺬𐻼𐻽𐻾𐻿𐽆𐽇𐽋𐽍𐽎𐽏𐽐𐾃𐾅𐽈𐽉𐽊𐽌𐾂𐾄𑀀𑀁𑀂𑀸𑀹𑀺𑀻𑀼𑀽𑀾𑀿𑁀𑁁𑁂𑁃𑁄𑁅𑁆𑁰𑁳𑁴𑁿𑂀𑂁𑂂𑂰𑂱𑂲𑂳𑂴𑂵𑂶𑂷𑂸𑂺𑂹𑃂𑄀𑄁𑄂𑄧𑄨𑄩𑄪𑄫𑄬𑄭𑄮𑄯𑄰𑄱𑄲𑄳𑄴𑅅𑅆𑅳𑆀𑆁𑆂𑆳𑆴𑆵𑆶𑆷𑆸𑆹𑆺𑆻𑆼𑆽𑆾𑆿𑇀𑇉𑇊𑇋𑇌𑇎𑇏𑈬𑈭𑈮𑈯𑈰𑈱𑈲𑈳𑈴𑈶𑈵𑈷𑈾𑉁𑋟𑋠𑋡𑋢𑋣𑋤𑋥𑋦𑋧𑋨𑋩𑋪𑌀𑌁𑌂𑌃𑌻𑌼𑌾𑌿𑍀𑍁𑍂𑍃𑍄𑍇𑍈𑍋𑍌𑍍𑍗𑍢𑍣𑍦𑍧𑍨𑍩𑍪𑍫𑍬𑍰𑍱𑍲𑍳𑍴𑎸𑎹𑎺𑎻𑎼𑎽𑎾𑎿𑏀𑏅𑏅𑎸𑏈𑏉𑏊𑏌𑏍𑏎𑏏𑏐𑏒𑏡𑏢𑐵𑐶𑐷𑐸𑐹𑐺𑐻𑐼𑐽𑐾𑐿𑑀𑑁𑑂𑑃𑑄𑑅𑑆𑑞𑒰𑒱𑒲𑒳𑒴𑒵𑒶𑒷𑒸𑒻𑒻𑒼𑒽𑒾𑒿𑓀𑓁𑓃𑓂𑖯𑖰𑖱𑖲𑖳𑖴𑖵𑖸𑖹𑖺𑖻𑖼𑖽𑖾𑗀𑖿𑗜𑗝𑘰𑘱𑘲𑘳𑘴𑘵𑘶𑘷𑘸𑘹𑘺𑘻𑘼𑘽𑘾𑘿𑙀𑚫𑚬𑚭𑚮𑚯𑚰𑚱𑚲𑚳𑚴𑚵𑚷𑚶𑜝𑜞𑜟𑜠𑜡𑜢𑜣𑜤𑜥𑜦𑜧𑜨𑜩𑜪𑜫𑠬𑠭𑠮𑠯𑠰𑠱𑠲𑠳𑠴𑠵𑠶𑠷𑠸𑠺𑠹𑤰𑤱𑤲𑤳𑤴𑤵𑤷𑤸𑤻𑤼𑤽𑤾𑥀𑥂𑥃𑧑𑧒𑧓𑧔𑧕𑧖𑧗𑧚𑧛𑧜𑧝𑧞𑧟𑧠𑧤𑨁𑨂𑨃𑨄𑨅𑨆𑨇𑨈𑨉𑨊𑨳𑨴𑨵𑨶𑨷𑨸𑨹𑨻𑨼𑨽𑨾𑩇𑩑𑩒𑩓𑩔𑩕𑩖𑩗𑩘𑩙𑩚𑩛𑪊𑪋𑪌𑪍𑪎𑪏𑪐𑪑𑪒𑪓𑪔𑪕𑪖𑪗𑪘𑪙𑰯𑰰𑰱𑰲𑰳𑰴𑰵𑰶𑰸𑰹𑰺𑰻𑰼𑰽𑰾𑰿𑲒𑲓𑲔𑲕𑲖𑲗𑲘𑲙𑲚𑲛𑲜𑲝𑲞𑲟𑲠𑲡𑲢𑲣𑲤𑲥𑲦𑲧𑲩𑲪𑲫𑲬𑲭𑲮𑲯𑲰𑲱𑲲𑲳𑲴𑲵𑲶𑴱𑴲𑴳𑴴𑴵𑴶𑴺𑴼𑴽𑴿𑵀𑵁𑵂𑵃𑵄𑵅𑵇𑶊𑶋𑶌𑶍𑶎𑶐𑶑𑶓𑶔𑶕𑶖𑶗𑻳𑻴𑻵𑻶𑼀𑼁𑼃𑼴𑼵𑼶𑼷𑼸𑼹𑼺𑼾𑼿𑽀𑽁𑽂𑽚𓑀𓑇𓑈𓑉𓑊𓑋𓑌𓑍𓑎𓑏𓑐𓑑𓑒𓑓𓑔𓑕𖄣𖄠𖄡𖄢𖄣𖄤𖄥𖄦𖄧𖄨𖄩𖄪𖄫𖄬𖄭𖄮𖫰𖫱𖫲𖫳𖫴𖄯𖬰𖬱𖬲𖬳𖬴𖬵𖬶𖽏𖽑𖽒𖽓𖽔𖽕𖽖𖽗𖽘𖽙𖽚𖽛𖽜𖽝𖽞𖽟𖽠𖽡𖽢𖽣𖽤𖽥𖽦𖽧𖽨𖽩𖽪𖽫𖽬𖽭𖽮𖽯𖽰𖽱𖽲𖽳𖽴𖽵𖽶𖽷𖽸𖽹𖽺𖽻𖽼𖽽𖽾𖽿𖾀𖾁𖾂𖾃𖾄𖾅𖾆𖾇𖾏𖾐𖾑𖾒𖿤𖿰𖿱𛲝𛲞𜼀𜼁𜼂𜼃𜼄𜼅𜼆𜼇𜼈𜼉𜼊𜼋𜼌𜼍𜼎𜼏𜼐𜼑𜼒𜼓𜼔𜼕𜼖𜼗𜼘𜼙𜼚𜼛𜼜𜼝𜼞𜼟𜼠𜼡𜼢𜼣𜼤𜼥𜼦𜼧𜼨𜼩𜼪𜼫𜼬𜼭𜼰𜼱𜼲𜼳𜼴𜼵𜼶𜼷𜼸𜼹𜼺𜼻𜼼𜼽𜼾𜼿𜽀𜽁𜽂𜽃𜽄𜽅𜽆𝅧𝅨𝅩𝅥𝅦𝅮𝅯𝅰𝅱𝅲𝅻𝅼𝅽𝅾𝅿𝆀𝆁𝆂𝆊𝆋𝅭𝆅𝆆𝆇𝆈𝆉𝆪𝆫𝆬𝆭𝉂𝉃𝉄𝨀𝨁𝨂𝨃𝨄𝨅𝨆𝨇𝨈𝨉𝨊𝨋𝨌𝨍𝨎𝨏𝨐𝨑𝨒𝨓𝨔𝨕𝨖𝨗𝨘𝨙𝨚𝨛𝨜𝨝𝨞𝨟𝨠𝨡𝨢𝨣𝨤𝨥𝨦𝨧𝨨𝨩𝨪𝨫𝨬𝨭𝨮𝨯𝨰𝨱𝨲𝨳𝨴𝨵𝨶𝨻𝨼𝨽𝨾𝨿𝩀𝩁𝩂𝩃𝩄𝩅𝩆𝩇𝩈𝩉𝩊𝩋𝩌𝩍𝩎𝩏𝩐𝩑𝩒𝩓𝩔𝩕𝩖𝩗𝩘𝩙𝩚𝩛𝩜𝩝𝩞𝩟𝩠𝩡𝩢𝩣𝩤𝩥𝩦𝩧𝩨𝩩𝩪𝩫𝩬𝩵𝪄𝪛𝪜𝪝𝪞𝪟𝪡𝪢𝪣𝪤𝪥𝪦𝪧𝪨𝪩𝪪𝪫𝪬𝪭𝪮𝪯𞥊𞓮𞗯𞣐𞣑𞣒𞣓𞣔𞣕𞣖𞀀𞀁𞀂𞀃𞀄𞀅𞀆𞀈𞀉𞀊𞀋𞀌𞀍𞀎𞀏𞀐𞀑𞀒𞀓𞀔𞀕𞀖𞀗𞀘𞀛𞀜𞀝𞀞𞀟𞀠𞀡𞀣𞀤𞀦𞀧𞀨𞀩𞀪𞂏𞄰𞄱𞄲𞄳𞄴𞄵𞄶𞊮𞋬𞋭𞋮𞋯𞓯𞗮𞥄𞥅𞥆𞥇𞥈𞥉𞓬𞓭󠄀󠄁󠄂󠄃󠄄󠄅󠄆󠄇󠄈󠄉󠄊󠄋󠄌󠄍󠄎󠄏󠄐󠄑󠄒󠄓󠄔󠄕󠄖󠄗󠄘󠄙󠄚󠄛󠄜󠄝󠄞󠄟󠄠󠄡󠄢󠄣󠄤󠄥󠄦󠄧󠄨󠄩󠄪󠄫󠄬󠄭󠄮󠄯󠄰󠄱󠄲󠄳󠄴󠄵󠄶󠄷󠄸󠄹󠄺󠄻󠄼󠄽󠄾󠄿󠅀󠅁󠅂󠅃󠅄󠅅󠅆󠅇󠅈󠅉󠅊󠅋󠅌󠅍󠅎󠅏󠅐󠅑󠅒󠅓󠅔󠅕󠅖󠅗󠅘󠅙󠅚󠅛󠅜󠅝󠅞󠅟󠅠󠅡󠅢󠅣󠅤󠅥󠅦󠅧󠅨󠅩󠅪󠅫󠅬󠅭󠅮󠅯󠅰󠅱󠅲󠅳󠅴󠅵󠅶󠅷󠅸󠅹󠅺󠅻󠅼󠅽󠅾󠅿󠆀󠆁󠆂󠆃󠆄󠆅󠆆󠆇󠆈󠆉󠆊󠆋󠆌󠆍󠆎󠆏󠆐󠆑󠆒󠆓󠆔󠆕󠆖󠆗󠆘󠆙󠆚󠆛󠆜󠆝󠆞󠆟󠆠󠆡󠆢󠆣󠆤󠆥󠆦󠆧󠆨󠆩󠆪󠆫󠆬󠆭󠆮󠆯󠆰󠆱󠆲󠆳󠆴󠆵󠆶󠆷󠆸󠆹󠆺󠆻󠆼󠆽󠆾󠆿󠇀󠇁󠇂󠇃󠇄󠇅󠇆󠇇󠇈󠇉󠇊󠇋󠇌󠇍󠇎󠇏󠇐󠇑󠇒󠇓󠇔󠇕󠇖󠇗󠇘󠇙󠇚󠇛󠇜󠇝󠇞󠇟󠇠󠇡󠇢󠇣󠇤󠇥󠇦󠇧󠇨󠇩󠇪󠇫󠇬󠇭󠇮󠇯"
    set _bm25_ccc_classes to "\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E8\u00DC\u00DC\u00DC\u00DC\u00E8\u00D8\u00DC\u00DC\u00DC\u00DC\u00DC\u00CA\u00CA\u00DC\u00DC\u00DC\u00DC\u00CA\u00CA\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u0001\u0001\u0001\u0001\u0001\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00F0\u00E6\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00DC\u00DC\u0000\u00E6\u00E6\u00E6\u00DC\u00DC\u00DC\u00DC\u00E6\u00E8\u00DC\u00DC\u00E6\u00E9\u00EA\u00EA\u00E9\u00EA\u00EA\u00E9\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u00DC\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00E6\u00DE\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00DC\u00E6\u00E6\u00DE\u00E4\u00E6\u000A\u000B\u000C\u000D\u000E\u000F\u0010\u0011\u0012\u0013\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u00E6\u00DC\u0012\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u001E\u001F\u0020\u001B\u001C\u001D\u001E\u001F\u0020\u0021\u0022\u00E6\u00E6\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00DC\u0023\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00DC\u0024\u00E6\u00DC\u00E6\u00E6\u00DC\u00E6\u00E6\u00DC\u00DC\u00DC\u00E6\u00DC\u00DC\u00E6\u00DC\u00E6\u00E6\u00E6\u00DC\u00E6\u00DC\u00E6\u00DC\u00E6\u00DC\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00DC\u00DC\u00E6\u00E6\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00DC\u00E6\u00E6\u00DC\u00E6\u00E6\u00E6\u00DC\u00DC\u00DC\u001B\u001C\u001D\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u00E6\u00DC\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u00E6\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0054\u005B\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0067\u0067\u0009\u0000\u006B\u006B\u006B\u006B\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0076\u0076\u0009\u0000\u0000\u007A\u007A\u007A\u007A\u0000\u0000\u0000\u00DC\u00DC\u00DC\u00DC\u00D8\u0000\u0000\u0081\u0082\u0000\u0084\u0000\u0000\u0000\u0000\u0000\u0082\u0082\u0082\u0082\u0000\u0000\u0082\u0000\u00E6\u00E6\u0009\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00DC\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0009\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00DC\u0000\u0000\u0000\u0000\u0000\u00E6\u00E6\u00E6\u0000\u0000\u0009\u0009\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u00E4\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00DE\u00E6\u00DC\u00E6\u00DC\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00DC\u0000\u00DC\u00DC\u00E6\u00E6\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u00E6\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u00E6\u00E6\u00E6\u0001\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00DC\u00DC\u00DC\u00DC\u00E6\u0000\u0001\u0001\u0001\u0001\u0001\u0001\u0001\u00DC\u00E6\u0000\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00EA\u00D6\u00DC\u00CA\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E8\u00E4\u00E4\u00DC\u00DA\u00E6\u00E9\u00DC\u00E6\u00DC\u00E6\u00E6\u0001\u0001\u00E6\u00E6\u00E6\u00E6\u0001\u0001\u0001\u00E6\u00E6\u0000\u0000\u0000\u0000\u00E6\u0000\u0000\u0000\u0001\u0001\u00E6\u00DC\u00E6\u0001\u0001\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u0009\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DA\u00E4\u00E8\u00DE\u00E0\u00E0\u0008\u0008\u00E6\u0000\u0000\u0000\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u00DC\u00DC\u00DC\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00E6\u00E6\u00E6\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u001A\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u00DC\u0000\u00E6\u00E6\u0001\u00DC\u0009\u00E6\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00DC\u00E6\u00DC\u00DC\u00DC\u00DC\u00E6\u00DC\u00E6\u00DC\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0007\u0000\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0009\u0000\u0000\u0000\u0000\u0007\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0007\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0000\u0000\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0007\u0000\u0009\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0009\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0009\u0001\u0001\u0001\u0001\u0001\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0006\u0006\u0000\u0001\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00D8\u00D8\u0001\u0001\u0001\u00E2\u00D8\u00D8\u00D8\u00D8\u00D8\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u00E8\u00E8\u00DC\u00E6\u00E6\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00DC\u00E6\u00E6\u00E6\u00E6\u00E6\u00E6\u0007\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000\u0000"


    // Full canonical decomposition table (NFD) generated from Unicode
    // 16.0.0 Character Database. Keys are sorted by codepoint and values are
    // fixed-width slots (width 4) padded with U+0000. Hangul syllables are
    // excluded because decomposition/composition is algorithmic. Decomposing before
    // reordering makes canonically equivalent tokens (for example precomposed
    // e-acute plus dot-below and e-dot-below plus acute) converge to one
    // normalized form.
    constant BM25_DECOMP_SLOT_WIDTH to 4
    set _bm25_decomp_keys to "ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäåçèéêëìíîïñòóôõöùúûüýÿĀāĂăĄąĆćĈĉĊċČčĎďĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĨĩĪīĬĭĮįİĴĵĶķĹĺĻļĽľŃńŅņŇňŌōŎŏŐőŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽžƠơƯưǍǎǏǐǑǒǓǔǕǖǗǘǙǚǛǜǞǟǠǡǢǣǦǧǨǩǪǫǬǭǮǯǰǴǵǸǹǺǻǼǽǾǿȀȁȂȃȄȅȆȇȈȉȊȋȌȍȎȏȐȑȒȓȔȕȖȗȘșȚțȞȟȦȧȨȩȪȫȬȭȮȯȰȱȲȳ̀́̓̈́ʹ;΅Ά·ΈΉΊΌΎΏΐΪΫάέήίΰϊϋόύώϓϔЀЁЃЇЌЍЎЙйѐёѓїќѝўѶѷӁӂӐӑӒӓӖӗӚӛӜӝӞӟӢӣӤӥӦӧӪӫӬӭӮӯӰӱӲӳӴӵӸӹآأؤإئۀۂۓऩऱऴक़ख़ग़ज़ड़ढ़फ़य़োৌড়ঢ়য়ਲ਼ਸ਼ਖ਼ਗ਼ਜ਼ਫ਼ୈୋୌଡ଼ଢ଼ஔொோௌైೀೇೈೊೋൊോൌේොෝෞགྷཌྷདྷབྷཛྷཀྵཱཱིུྲྀླཱྀྀྒྷྜྷྡྷྦྷྫྷྐྵဦᬆᬈᬊᬌᬎᬒᬻᬽᭀᭁᭃḀḁḂḃḄḅḆḇḈḉḊḋḌḍḎḏḐḑḒḓḔḕḖḗḘḙḚḛḜḝḞḟḠḡḢḣḤḥḦḧḨḩḪḫḬḭḮḯḰḱḲḳḴḵḶḷḸḹḺḻḼḽḾḿṀṁṂṃṄṅṆṇṈṉṊṋṌṍṎṏṐṑṒṓṔṕṖṗṘṙṚṛṜṝṞṟṠṡṢṣṤṥṦṧṨṩṪṫṬṭṮṯṰṱṲṳṴṵṶṷṸṹṺṻṼṽṾṿẀẁẂẃẄẅẆẇẈẉẊẋẌẍẎẏẐẑẒẓẔẕẖẗẘẙẛẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹἀἁἂἃἄἅἆἇἈἉἊἋἌἍἎἏἐἑἒἓἔἕἘἙἚἛἜἝἠἡἢἣἤἥἦἧἨἩἪἫἬἭἮἯἰἱἲἳἴἵἶἷἸἹἺἻἼἽἾἿὀὁὂὃὄὅὈὉὊὋὌὍὐὑὒὓὔὕὖὗὙὛὝὟὠὡὢὣὤὥὦὧὨὩὪὫὬὭὮὯὰάὲέὴήὶίὸόὺύὼώᾀᾁᾂᾃᾄᾅᾆᾇᾈᾉᾊᾋᾌᾍᾎᾏᾐᾑᾒᾓᾔᾕᾖᾗᾘᾙᾚᾛᾜᾝᾞᾟᾠᾡᾢᾣᾤᾥᾦᾧᾨᾩᾪᾫᾬᾭᾮᾯᾰᾱᾲᾳᾴᾶᾷᾸᾹᾺΆᾼι῁ῂῃῄῆῇῈΈῊΉῌ῍῎῏ῐῑῒΐῖῗῘῙῚΊ῝῞῟ῠῡῢΰῤῥῦῧῨῩῪΎῬ῭΅`ῲῳῴῶῷῸΌῺΏῼ´  ΩKÅ↚↛↮⇍⇎⇏∄∉∌∤∦≁≄≇≉≠≢≭≮≯≰≱≴≵≸≹⊀⊁⊄⊅⊈⊉⊬⊭⊮⊯⋠⋡⋢⋣⋪⋫⋬⋭〈〉⫝̸がぎぐげござじずぜぞだぢづでどばぱびぴぶぷべぺぼぽゔゞガギグゲゴザジズゼゾダヂヅデドバパビピブプベペボポヴヷヸヹヺヾ豈更車賈滑串句龜龜契金喇奈懶癩羅蘿螺裸邏樂洛烙珞落酪駱亂卵欄爛蘭鸞嵐濫藍襤拉臘蠟廊朗浪狼郎來冷勞擄櫓爐盧老蘆虜路露魯鷺碌祿綠菉錄鹿論壟弄籠聾牢磊賂雷壘屢樓淚漏累縷陋勒肋凜凌稜綾菱陵讀拏樂諾丹寧怒率異北磻便復不泌數索參塞省葉說殺辰沈拾若掠略亮兩凉梁糧良諒量勵呂女廬旅濾礪閭驪麗黎力曆歷轢年憐戀撚漣煉璉秊練聯輦蓮連鍊列劣咽烈裂說廉念捻殮簾獵令囹寧嶺怜玲瑩羚聆鈴零靈領例禮醴隸惡了僚寮尿料樂燎療蓼遼龍暈阮劉杻柳流溜琉留硫紐類六戮陸倫崙淪輪律慄栗率隆利吏履易李梨泥理痢罹裏裡里離匿溺吝燐璘藺隣鱗麟林淋臨立笠粒狀炙識什茶刺切度拓糖宅洞暴輻行降見廓兀嗀塚晴凞猪益礼神祥福靖精羽蘒諸逸都飯飼館鶴郞隷侮僧免勉勤卑喝嘆器塀墨層屮悔慨憎懲敏既暑梅海渚漢煮爫琢碑社祉祈祐祖祝禍禎穀突節練縉繁署者臭艹艹著褐視謁謹賓贈辶逸難響頻恵𤋮舘並况全侀充冀勇勺喝啕喙嗢塚墳奄奔婢嬨廒廙彩徭惘慎愈憎慠懲戴揄搜摒敖晴朗望杖歹殺流滛滋漢瀞煮瞧爵犯猪瑱甆画瘝瘟益盛直睊着磌窱節类絛練缾者荒華蝹襁覆視調諸請謁諾諭謹變贈輸遲醙鉶陼難靖韛響頋頻鬒龜𢡊𢡄𣏕㮝䀘䀹𥉉𥳐𧻓齃龎יִײַשׁשׂשּׁשּׂאַאָאּבּגּדּהּוּזּטּיּךּכּלּמּנּסּףּפּצּקּרּשּתּוֹבֿכֿפֿ𐗉𐗤𑂚𑂜𑂫𑄮𑄯𑍋𑍌𑎃𑎅𑎎𑎑𑏅𑏇𑏈𑒻𑒼𑒾𑖺𑖻𑤸𖄡𖄢𖄣𖄤𖄥𖄦𖄧𖄨𖵨𖵩𖵪𝅗𝅥𝅘𝅥𝅘𝅥𝅮𝅘𝅥𝅯𝅘𝅥𝅰𝅘𝅥𝅱𝅘𝅥𝅲𝆹𝅥𝆺𝅥𝆹𝅥𝅮𝆺𝅥𝅮𝆹𝅥𝅯𝆺𝅥𝅯丽丸乁𠄢你侮侻倂偺備僧像㒞𠘺免兔兤具𠔜㒹內再𠕋冗冤仌冬况𩇟凵刃㓟刻剆割剷㔕勇勉勤勺包匆北卉卑博即卽卿卿卿𠨬灰及叟𠭣叫叱吆咞吸呈周咢哶唐啓啣善善喙喫喳嗂圖嘆圗噑噴切壮城埴堍型堲報墬𡓤売壷夆多夢奢𡚨𡛪姬娛娧姘婦㛮㛼嬈嬾嬾𡧈寃寘寧寳𡬘寿将当尢㞁屠屮峀岍𡷤嵃𡷦嵮嵫嵼巡巢㠯巽帨帽幩㡢𢆃㡼庰庳庶廊𪎒廾𢌱𢌱舁弢弢㣇𣊸𦇚形彫㣣徚忍志忹悁㤺㤜悔𢛔惇慈慌慎慌慺憎憲憤憯懞懲懶成戛扝抱拔捐𢬌挽拼捨掃揤𢯱搢揅掩㨮摩摾撝摷㩬敏敬𣀊旣書晉㬙暑㬈㫤冒冕最暜肭䏙朗望朡杞杓𣏃㭉柺枅桒梅𣑭梎栟椔㮝楂榣槪檨𣚣櫛㰘次𣢧歔㱎歲殟殺殻𣪍𡴋𣫺汎𣲼沿泍汧洖派海流浩浸涅𣴞洴港湮㴳滋滇𣻑淹潮𣽞𣾎濆瀹瀞瀛㶖灊災灷炭𠔥煅𤉣熜𤎫爨爵牐𤘈犀犕𤜵𤠔獺王㺬玥㺸㺸瑇瑜瑱璅瓊㼛甤𤰶甾𤲒異𢆟瘐𤾡𤾸𥁄㿼䀈直𥃳𥃲𥄙𥄳眞真真睊䀹瞋䁆䂖𥐝硎碌磌䃣𥘦祖𥚚𥛅福秫䄯穀穊穏𥥼𥪧𥪧竮䈂𥮫篆築䈧𥲀糒䊠糨糣紀𥾆絣䌁緇縂繅䌴𦈨𦉇䍙𦋙罺𦌾羕翺者𦓚𦔣聠𦖨聰𣍟䏕育脃䐋脾媵𦞧𦞵𣎓𣎜舁舄辞䑫芑芋芝劳花芳芽苦𦬼若茝荣莭茣莽菧著荓菊菌菜𦰶𦵫𦳕䔫蓱蓳蔖𧏊蕤𦼬䕝䕡𦾱𧃒䕫虐虜虧虩蚩蚈蜎蛢蝹蜨蝫螆䗗蟡蠁䗹衠衣𧙧裗裞䘵裺㒻𧢮𧥦䚾䛇誠諭變豕𧲨貫賁贛起𧼯𠠄跋趼跰𠣞軔輸𨗒𨗭邔郱鄑𨜮鄛鈸鋗鋘鉼鏹鐕𨯺開䦕閷𨵷䧦雃嶲霣𩅅𩈚䩮䩶韠𩐊䪲𩒖頋頋頩𩖶飢䬳餩馧駂駾䯎𩬰鬒鱀鳽䳎䳭鵧𪃎䳸𪄅𪈎𪊑麻䵖黹黾鼅鼏鼖鼻𪘀"
    set _bm25_decomp_values to "À\u0000\u0000Á\u0000\u0000Â\u0000\u0000Ã\u0000\u0000Ä\u0000\u0000Å\u0000\u0000Ç\u0000\u0000È\u0000\u0000É\u0000\u0000Ê\u0000\u0000Ë\u0000\u0000Ì\u0000\u0000Í\u0000\u0000Î\u0000\u0000Ï\u0000\u0000Ñ\u0000\u0000Ò\u0000\u0000Ó\u0000\u0000Ô\u0000\u0000Õ\u0000\u0000Ö\u0000\u0000Ù\u0000\u0000Ú\u0000\u0000Û\u0000\u0000Ü\u0000\u0000Ý\u0000\u0000à\u0000\u0000á\u0000\u0000â\u0000\u0000ã\u0000\u0000ä\u0000\u0000å\u0000\u0000ç\u0000\u0000è\u0000\u0000é\u0000\u0000ê\u0000\u0000ë\u0000\u0000ì\u0000\u0000í\u0000\u0000î\u0000\u0000ï\u0000\u0000ñ\u0000\u0000ò\u0000\u0000ó\u0000\u0000ô\u0000\u0000õ\u0000\u0000ö\u0000\u0000ù\u0000\u0000ú\u0000\u0000û\u0000\u0000ü\u0000\u0000ý\u0000\u0000ÿ\u0000\u0000Ā\u0000\u0000ā\u0000\u0000Ă\u0000\u0000ă\u0000\u0000Ą\u0000\u0000ą\u0000\u0000Ć\u0000\u0000ć\u0000\u0000Ĉ\u0000\u0000ĉ\u0000\u0000Ċ\u0000\u0000ċ\u0000\u0000Č\u0000\u0000č\u0000\u0000Ď\u0000\u0000ď\u0000\u0000Ē\u0000\u0000ē\u0000\u0000Ĕ\u0000\u0000ĕ\u0000\u0000Ė\u0000\u0000ė\u0000\u0000Ę\u0000\u0000ę\u0000\u0000Ě\u0000\u0000ě\u0000\u0000Ĝ\u0000\u0000ĝ\u0000\u0000Ğ\u0000\u0000ğ\u0000\u0000Ġ\u0000\u0000ġ\u0000\u0000Ģ\u0000\u0000ģ\u0000\u0000Ĥ\u0000\u0000ĥ\u0000\u0000Ĩ\u0000\u0000ĩ\u0000\u0000Ī\u0000\u0000ī\u0000\u0000Ĭ\u0000\u0000ĭ\u0000\u0000Į\u0000\u0000į\u0000\u0000İ\u0000\u0000Ĵ\u0000\u0000ĵ\u0000\u0000Ķ\u0000\u0000ķ\u0000\u0000Ĺ\u0000\u0000ĺ\u0000\u0000Ļ\u0000\u0000ļ\u0000\u0000Ľ\u0000\u0000ľ\u0000\u0000Ń\u0000\u0000ń\u0000\u0000Ņ\u0000\u0000ņ\u0000\u0000Ň\u0000\u0000ň\u0000\u0000Ō\u0000\u0000ō\u0000\u0000Ŏ\u0000\u0000ŏ\u0000\u0000Ő\u0000\u0000ő\u0000\u0000Ŕ\u0000\u0000ŕ\u0000\u0000Ŗ\u0000\u0000ŗ\u0000\u0000Ř\u0000\u0000ř\u0000\u0000Ś\u0000\u0000ś\u0000\u0000Ŝ\u0000\u0000ŝ\u0000\u0000Ş\u0000\u0000ş\u0000\u0000Š\u0000\u0000š\u0000\u0000Ţ\u0000\u0000ţ\u0000\u0000Ť\u0000\u0000ť\u0000\u0000Ũ\u0000\u0000ũ\u0000\u0000Ū\u0000\u0000ū\u0000\u0000Ŭ\u0000\u0000ŭ\u0000\u0000Ů\u0000\u0000ů\u0000\u0000Ű\u0000\u0000ű\u0000\u0000Ų\u0000\u0000ų\u0000\u0000Ŵ\u0000\u0000ŵ\u0000\u0000Ŷ\u0000\u0000ŷ\u0000\u0000Ÿ\u0000\u0000Ź\u0000\u0000ź\u0000\u0000Ż\u0000\u0000ż\u0000\u0000Ž\u0000\u0000ž\u0000\u0000Ơ\u0000\u0000ơ\u0000\u0000Ư\u0000\u0000ư\u0000\u0000Ǎ\u0000\u0000ǎ\u0000\u0000Ǐ\u0000\u0000ǐ\u0000\u0000Ǒ\u0000\u0000ǒ\u0000\u0000Ǔ\u0000\u0000ǔ\u0000\u0000Ǖ\u0000ǖ\u0000Ǘ\u0000ǘ\u0000Ǚ\u0000ǚ\u0000Ǜ\u0000ǜ\u0000Ǟ\u0000ǟ\u0000Ǡ\u0000ǡ\u0000Ǣ\u0000\u0000ǣ\u0000\u0000Ǧ\u0000\u0000ǧ\u0000\u0000Ǩ\u0000\u0000ǩ\u0000\u0000Ǫ\u0000\u0000ǫ\u0000\u0000Ǭ\u0000ǭ\u0000Ǯ\u0000\u0000ǯ\u0000\u0000ǰ\u0000\u0000Ǵ\u0000\u0000ǵ\u0000\u0000Ǹ\u0000\u0000ǹ\u0000\u0000Ǻ\u0000ǻ\u0000Ǽ\u0000\u0000ǽ\u0000\u0000Ǿ\u0000\u0000ǿ\u0000\u0000Ȁ\u0000\u0000ȁ\u0000\u0000Ȃ\u0000\u0000ȃ\u0000\u0000Ȅ\u0000\u0000ȅ\u0000\u0000Ȇ\u0000\u0000ȇ\u0000\u0000Ȉ\u0000\u0000ȉ\u0000\u0000Ȋ\u0000\u0000ȋ\u0000\u0000Ȍ\u0000\u0000ȍ\u0000\u0000Ȏ\u0000\u0000ȏ\u0000\u0000Ȑ\u0000\u0000ȑ\u0000\u0000Ȓ\u0000\u0000ȓ\u0000\u0000Ȕ\u0000\u0000ȕ\u0000\u0000Ȗ\u0000\u0000ȗ\u0000\u0000Ș\u0000\u0000ș\u0000\u0000Ț\u0000\u0000ț\u0000\u0000Ȟ\u0000\u0000ȟ\u0000\u0000Ȧ\u0000\u0000ȧ\u0000\u0000Ȩ\u0000\u0000ȩ\u0000\u0000Ȫ\u0000ȫ\u0000Ȭ\u0000ȭ\u0000Ȯ\u0000\u0000ȯ\u0000\u0000Ȱ\u0000ȱ\u0000Ȳ\u0000\u0000ȳ\u0000\u0000̀\u0000\u0000\u0000́\u0000\u0000\u0000̓\u0000\u0000\u0000̈́\u0000\u0000ʹ\u0000\u0000\u0000;\u0000\u0000\u0000΅\u0000\u0000Ά\u0000\u0000·\u0000\u0000\u0000Έ\u0000\u0000Ή\u0000\u0000Ί\u0000\u0000Ό\u0000\u0000Ύ\u0000\u0000Ώ\u0000\u0000ΐ\u0000Ϊ\u0000\u0000Ϋ\u0000\u0000ά\u0000\u0000έ\u0000\u0000ή\u0000\u0000ί\u0000\u0000ΰ\u0000ϊ\u0000\u0000ϋ\u0000\u0000ό\u0000\u0000ύ\u0000\u0000ώ\u0000\u0000ϓ\u0000\u0000ϔ\u0000\u0000Ѐ\u0000\u0000Ё\u0000\u0000Ѓ\u0000\u0000Ї\u0000\u0000Ќ\u0000\u0000Ѝ\u0000\u0000Ў\u0000\u0000Й\u0000\u0000й\u0000\u0000ѐ\u0000\u0000ё\u0000\u0000ѓ\u0000\u0000ї\u0000\u0000ќ\u0000\u0000ѝ\u0000\u0000ў\u0000\u0000Ѷ\u0000\u0000ѷ\u0000\u0000Ӂ\u0000\u0000ӂ\u0000\u0000Ӑ\u0000\u0000ӑ\u0000\u0000Ӓ\u0000\u0000ӓ\u0000\u0000Ӗ\u0000\u0000ӗ\u0000\u0000Ӛ\u0000\u0000ӛ\u0000\u0000Ӝ\u0000\u0000ӝ\u0000\u0000Ӟ\u0000\u0000ӟ\u0000\u0000Ӣ\u0000\u0000ӣ\u0000\u0000Ӥ\u0000\u0000ӥ\u0000\u0000Ӧ\u0000\u0000ӧ\u0000\u0000Ӫ\u0000\u0000ӫ\u0000\u0000Ӭ\u0000\u0000ӭ\u0000\u0000Ӯ\u0000\u0000ӯ\u0000\u0000Ӱ\u0000\u0000ӱ\u0000\u0000Ӳ\u0000\u0000ӳ\u0000\u0000Ӵ\u0000\u0000ӵ\u0000\u0000Ӹ\u0000\u0000ӹ\u0000\u0000آ\u0000\u0000أ\u0000\u0000ؤ\u0000\u0000إ\u0000\u0000ئ\u0000\u0000ۀ\u0000\u0000ۂ\u0000\u0000ۓ\u0000\u0000ऩ\u0000\u0000ऱ\u0000\u0000ऴ\u0000\u0000क़\u0000\u0000ख़\u0000\u0000ग़\u0000\u0000ज़\u0000\u0000ड़\u0000\u0000ढ़\u0000\u0000फ़\u0000\u0000य़\u0000\u0000ো\u0000\u0000ৌ\u0000\u0000ড়\u0000\u0000ঢ়\u0000\u0000য়\u0000\u0000ਲ਼\u0000\u0000ਸ਼\u0000\u0000ਖ਼\u0000\u0000ਗ਼\u0000\u0000ਜ਼\u0000\u0000ਫ਼\u0000\u0000ୈ\u0000\u0000ୋ\u0000\u0000ୌ\u0000\u0000ଡ଼\u0000\u0000ଢ଼\u0000\u0000ஔ\u0000\u0000ொ\u0000\u0000ோ\u0000\u0000ௌ\u0000\u0000ై\u0000\u0000ೀ\u0000\u0000ೇ\u0000\u0000ೈ\u0000\u0000ೊ\u0000\u0000ೋ\u0000ൊ\u0000\u0000ോ\u0000\u0000ൌ\u0000\u0000ේ\u0000\u0000ො\u0000\u0000ෝ\u0000ෞ\u0000\u0000གྷ\u0000\u0000ཌྷ\u0000\u0000དྷ\u0000\u0000བྷ\u0000\u0000ཛྷ\u0000\u0000ཀྵ\u0000\u0000ཱི\u0000\u0000ཱུ\u0000\u0000ྲྀ\u0000\u0000ླྀ\u0000\u0000ཱྀ\u0000\u0000ྒྷ\u0000\u0000ྜྷ\u0000\u0000ྡྷ\u0000\u0000ྦྷ\u0000\u0000ྫྷ\u0000\u0000ྐྵ\u0000\u0000ဦ\u0000\u0000ᬆ\u0000\u0000ᬈ\u0000\u0000ᬊ\u0000\u0000ᬌ\u0000\u0000ᬎ\u0000\u0000ᬒ\u0000\u0000ᬻ\u0000\u0000ᬽ\u0000\u0000ᭀ\u0000\u0000ᭁ\u0000\u0000ᭃ\u0000\u0000Ḁ\u0000\u0000ḁ\u0000\u0000Ḃ\u0000\u0000ḃ\u0000\u0000Ḅ\u0000\u0000ḅ\u0000\u0000Ḇ\u0000\u0000ḇ\u0000\u0000Ḉ\u0000ḉ\u0000Ḋ\u0000\u0000ḋ\u0000\u0000Ḍ\u0000\u0000ḍ\u0000\u0000Ḏ\u0000\u0000ḏ\u0000\u0000Ḑ\u0000\u0000ḑ\u0000\u0000Ḓ\u0000\u0000ḓ\u0000\u0000Ḕ\u0000ḕ\u0000Ḗ\u0000ḗ\u0000Ḙ\u0000\u0000ḙ\u0000\u0000Ḛ\u0000\u0000ḛ\u0000\u0000Ḝ\u0000ḝ\u0000Ḟ\u0000\u0000ḟ\u0000\u0000Ḡ\u0000\u0000ḡ\u0000\u0000Ḣ\u0000\u0000ḣ\u0000\u0000Ḥ\u0000\u0000ḥ\u0000\u0000Ḧ\u0000\u0000ḧ\u0000\u0000Ḩ\u0000\u0000ḩ\u0000\u0000Ḫ\u0000\u0000ḫ\u0000\u0000Ḭ\u0000\u0000ḭ\u0000\u0000Ḯ\u0000ḯ\u0000Ḱ\u0000\u0000ḱ\u0000\u0000Ḳ\u0000\u0000ḳ\u0000\u0000Ḵ\u0000\u0000ḵ\u0000\u0000Ḷ\u0000\u0000ḷ\u0000\u0000Ḹ\u0000ḹ\u0000Ḻ\u0000\u0000ḻ\u0000\u0000Ḽ\u0000\u0000ḽ\u0000\u0000Ḿ\u0000\u0000ḿ\u0000\u0000Ṁ\u0000\u0000ṁ\u0000\u0000Ṃ\u0000\u0000ṃ\u0000\u0000Ṅ\u0000\u0000ṅ\u0000\u0000Ṇ\u0000\u0000ṇ\u0000\u0000Ṉ\u0000\u0000ṉ\u0000\u0000Ṋ\u0000\u0000ṋ\u0000\u0000Ṍ\u0000ṍ\u0000Ṏ\u0000ṏ\u0000Ṑ\u0000ṑ\u0000Ṓ\u0000ṓ\u0000Ṕ\u0000\u0000ṕ\u0000\u0000Ṗ\u0000\u0000ṗ\u0000\u0000Ṙ\u0000\u0000ṙ\u0000\u0000Ṛ\u0000\u0000ṛ\u0000\u0000Ṝ\u0000ṝ\u0000Ṟ\u0000\u0000ṟ\u0000\u0000Ṡ\u0000\u0000ṡ\u0000\u0000Ṣ\u0000\u0000ṣ\u0000\u0000Ṥ\u0000ṥ\u0000Ṧ\u0000ṧ\u0000Ṩ\u0000ṩ\u0000Ṫ\u0000\u0000ṫ\u0000\u0000Ṭ\u0000\u0000ṭ\u0000\u0000Ṯ\u0000\u0000ṯ\u0000\u0000Ṱ\u0000\u0000ṱ\u0000\u0000Ṳ\u0000\u0000ṳ\u0000\u0000Ṵ\u0000\u0000ṵ\u0000\u0000Ṷ\u0000\u0000ṷ\u0000\u0000Ṹ\u0000ṹ\u0000Ṻ\u0000ṻ\u0000Ṽ\u0000\u0000ṽ\u0000\u0000Ṿ\u0000\u0000ṿ\u0000\u0000Ẁ\u0000\u0000ẁ\u0000\u0000Ẃ\u0000\u0000ẃ\u0000\u0000Ẅ\u0000\u0000ẅ\u0000\u0000Ẇ\u0000\u0000ẇ\u0000\u0000Ẉ\u0000\u0000ẉ\u0000\u0000Ẋ\u0000\u0000ẋ\u0000\u0000Ẍ\u0000\u0000ẍ\u0000\u0000Ẏ\u0000\u0000ẏ\u0000\u0000Ẑ\u0000\u0000ẑ\u0000\u0000Ẓ\u0000\u0000ẓ\u0000\u0000Ẕ\u0000\u0000ẕ\u0000\u0000ẖ\u0000\u0000ẗ\u0000\u0000ẘ\u0000\u0000ẙ\u0000\u0000ẛ\u0000\u0000Ạ\u0000\u0000ạ\u0000\u0000Ả\u0000\u0000ả\u0000\u0000Ấ\u0000ấ\u0000Ầ\u0000ầ\u0000Ẩ\u0000ẩ\u0000Ẫ\u0000ẫ\u0000Ậ\u0000ậ\u0000Ắ\u0000ắ\u0000Ằ\u0000ằ\u0000Ẳ\u0000ẳ\u0000Ẵ\u0000ẵ\u0000Ặ\u0000ặ\u0000Ẹ\u0000\u0000ẹ\u0000\u0000Ẻ\u0000\u0000ẻ\u0000\u0000Ẽ\u0000\u0000ẽ\u0000\u0000Ế\u0000ế\u0000Ề\u0000ề\u0000Ể\u0000ể\u0000Ễ\u0000ễ\u0000Ệ\u0000ệ\u0000Ỉ\u0000\u0000ỉ\u0000\u0000Ị\u0000\u0000ị\u0000\u0000Ọ\u0000\u0000ọ\u0000\u0000Ỏ\u0000\u0000ỏ\u0000\u0000Ố\u0000ố\u0000Ồ\u0000ồ\u0000Ổ\u0000ổ\u0000Ỗ\u0000ỗ\u0000Ộ\u0000ộ\u0000Ớ\u0000ớ\u0000Ờ\u0000ờ\u0000Ở\u0000ở\u0000Ỡ\u0000ỡ\u0000Ợ\u0000ợ\u0000Ụ\u0000\u0000ụ\u0000\u0000Ủ\u0000\u0000ủ\u0000\u0000Ứ\u0000ứ\u0000Ừ\u0000ừ\u0000Ử\u0000ử\u0000Ữ\u0000ữ\u0000Ự\u0000ự\u0000Ỳ\u0000\u0000ỳ\u0000\u0000Ỵ\u0000\u0000ỵ\u0000\u0000Ỷ\u0000\u0000ỷ\u0000\u0000Ỹ\u0000\u0000ỹ\u0000\u0000ἀ\u0000\u0000ἁ\u0000\u0000ἂ\u0000ἃ\u0000ἄ\u0000ἅ\u0000ἆ\u0000ἇ\u0000Ἀ\u0000\u0000Ἁ\u0000\u0000Ἂ\u0000Ἃ\u0000Ἄ\u0000Ἅ\u0000Ἆ\u0000Ἇ\u0000ἐ\u0000\u0000ἑ\u0000\u0000ἒ\u0000ἓ\u0000ἔ\u0000ἕ\u0000Ἐ\u0000\u0000Ἑ\u0000\u0000Ἒ\u0000Ἓ\u0000Ἔ\u0000Ἕ\u0000ἠ\u0000\u0000ἡ\u0000\u0000ἢ\u0000ἣ\u0000ἤ\u0000ἥ\u0000ἦ\u0000ἧ\u0000Ἠ\u0000\u0000Ἡ\u0000\u0000Ἢ\u0000Ἣ\u0000Ἤ\u0000Ἥ\u0000Ἦ\u0000Ἧ\u0000ἰ\u0000\u0000ἱ\u0000\u0000ἲ\u0000ἳ\u0000ἴ\u0000ἵ\u0000ἶ\u0000ἷ\u0000Ἰ\u0000\u0000Ἱ\u0000\u0000Ἲ\u0000Ἳ\u0000Ἴ\u0000Ἵ\u0000Ἶ\u0000Ἷ\u0000ὀ\u0000\u0000ὁ\u0000\u0000ὂ\u0000ὃ\u0000ὄ\u0000ὅ\u0000Ὀ\u0000\u0000Ὁ\u0000\u0000Ὂ\u0000Ὃ\u0000Ὄ\u0000Ὅ\u0000ὐ\u0000\u0000ὑ\u0000\u0000ὒ\u0000ὓ\u0000ὔ\u0000ὕ\u0000ὖ\u0000ὗ\u0000Ὑ\u0000\u0000Ὓ\u0000Ὕ\u0000Ὗ\u0000ὠ\u0000\u0000ὡ\u0000\u0000ὢ\u0000ὣ\u0000ὤ\u0000ὥ\u0000ὦ\u0000ὧ\u0000Ὠ\u0000\u0000Ὡ\u0000\u0000Ὢ\u0000Ὣ\u0000Ὤ\u0000Ὥ\u0000Ὦ\u0000Ὧ\u0000ὰ\u0000\u0000ά\u0000\u0000ὲ\u0000\u0000έ\u0000\u0000ὴ\u0000\u0000ή\u0000\u0000ὶ\u0000\u0000ί\u0000\u0000ὸ\u0000\u0000ό\u0000\u0000ὺ\u0000\u0000ύ\u0000\u0000ὼ\u0000\u0000ώ\u0000\u0000ᾀ\u0000ᾁ\u0000ᾂᾃᾄᾅᾆᾇᾈ\u0000ᾉ\u0000ᾊᾋᾌᾍᾎᾏᾐ\u0000ᾑ\u0000ᾒᾓᾔᾕᾖᾗᾘ\u0000ᾙ\u0000ᾚᾛᾜᾝᾞᾟᾠ\u0000ᾡ\u0000ᾢᾣᾤᾥᾦᾧᾨ\u0000ᾩ\u0000ᾪᾫᾬᾭᾮᾯᾰ\u0000\u0000ᾱ\u0000\u0000ᾲ\u0000ᾳ\u0000\u0000ᾴ\u0000ᾶ\u0000\u0000ᾷ\u0000Ᾰ\u0000\u0000Ᾱ\u0000\u0000Ὰ\u0000\u0000Ά\u0000\u0000ᾼ\u0000\u0000ι\u0000\u0000\u0000῁\u0000\u0000ῂ\u0000ῃ\u0000\u0000ῄ\u0000ῆ\u0000\u0000ῇ\u0000Ὲ\u0000\u0000Έ\u0000\u0000Ὴ\u0000\u0000Ή\u0000\u0000ῌ\u0000\u0000῍\u0000\u0000῎\u0000\u0000῏\u0000\u0000ῐ\u0000\u0000ῑ\u0000\u0000ῒ\u0000ΐ\u0000ῖ\u0000\u0000ῗ\u0000Ῐ\u0000\u0000Ῑ\u0000\u0000Ὶ\u0000\u0000Ί\u0000\u0000῝\u0000\u0000῞\u0000\u0000῟\u0000\u0000ῠ\u0000\u0000ῡ\u0000\u0000ῢ\u0000ΰ\u0000ῤ\u0000\u0000ῥ\u0000\u0000ῦ\u0000\u0000ῧ\u0000Ῠ\u0000\u0000Ῡ\u0000\u0000Ὺ\u0000\u0000Ύ\u0000\u0000Ῥ\u0000\u0000῭\u0000\u0000΅\u0000\u0000`\u0000\u0000\u0000ῲ\u0000ῳ\u0000\u0000ῴ\u0000ῶ\u0000\u0000ῷ\u0000Ὸ\u0000\u0000Ό\u0000\u0000Ὼ\u0000\u0000Ώ\u0000\u0000ῼ\u0000\u0000´\u0000\u0000\u0000 \u0000\u0000\u0000 \u0000\u0000\u0000Ω\u0000\u0000\u0000K\u0000\u0000\u0000Å\u0000\u0000↚\u0000\u0000↛\u0000\u0000↮\u0000\u0000⇍\u0000\u0000⇎\u0000\u0000⇏\u0000\u0000∄\u0000\u0000∉\u0000\u0000∌\u0000\u0000∤\u0000\u0000∦\u0000\u0000≁\u0000\u0000≄\u0000\u0000≇\u0000\u0000≉\u0000\u0000≠\u0000\u0000≢\u0000\u0000≭\u0000\u0000≮\u0000\u0000≯\u0000\u0000≰\u0000\u0000≱\u0000\u0000≴\u0000\u0000≵\u0000\u0000≸\u0000\u0000≹\u0000\u0000⊀\u0000\u0000⊁\u0000\u0000⊄\u0000\u0000⊅\u0000\u0000⊈\u0000\u0000⊉\u0000\u0000⊬\u0000\u0000⊭\u0000\u0000⊮\u0000\u0000⊯\u0000\u0000⋠\u0000\u0000⋡\u0000\u0000⋢\u0000\u0000⋣\u0000\u0000⋪\u0000\u0000⋫\u0000\u0000⋬\u0000\u0000⋭\u0000\u0000〈\u0000\u0000\u0000〉\u0000\u0000\u0000⫝̸\u0000\u0000が\u0000\u0000ぎ\u0000\u0000ぐ\u0000\u0000げ\u0000\u0000ご\u0000\u0000ざ\u0000\u0000じ\u0000\u0000ず\u0000\u0000ぜ\u0000\u0000ぞ\u0000\u0000だ\u0000\u0000ぢ\u0000\u0000づ\u0000\u0000で\u0000\u0000ど\u0000\u0000ば\u0000\u0000ぱ\u0000\u0000び\u0000\u0000ぴ\u0000\u0000ぶ\u0000\u0000ぷ\u0000\u0000べ\u0000\u0000ぺ\u0000\u0000ぼ\u0000\u0000ぽ\u0000\u0000ゔ\u0000\u0000ゞ\u0000\u0000ガ\u0000\u0000ギ\u0000\u0000グ\u0000\u0000ゲ\u0000\u0000ゴ\u0000\u0000ザ\u0000\u0000ジ\u0000\u0000ズ\u0000\u0000ゼ\u0000\u0000ゾ\u0000\u0000ダ\u0000\u0000ヂ\u0000\u0000ヅ\u0000\u0000デ\u0000\u0000ド\u0000\u0000バ\u0000\u0000パ\u0000\u0000ビ\u0000\u0000ピ\u0000\u0000ブ\u0000\u0000プ\u0000\u0000ベ\u0000\u0000ペ\u0000\u0000ボ\u0000\u0000ポ\u0000\u0000ヴ\u0000\u0000ヷ\u0000\u0000ヸ\u0000\u0000ヹ\u0000\u0000ヺ\u0000\u0000ヾ\u0000\u0000豈\u0000\u0000\u0000更\u0000\u0000\u0000車\u0000\u0000\u0000賈\u0000\u0000\u0000滑\u0000\u0000\u0000串\u0000\u0000\u0000句\u0000\u0000\u0000龜\u0000\u0000\u0000龜\u0000\u0000\u0000契\u0000\u0000\u0000金\u0000\u0000\u0000喇\u0000\u0000\u0000奈\u0000\u0000\u0000懶\u0000\u0000\u0000癩\u0000\u0000\u0000羅\u0000\u0000\u0000蘿\u0000\u0000\u0000螺\u0000\u0000\u0000裸\u0000\u0000\u0000邏\u0000\u0000\u0000樂\u0000\u0000\u0000洛\u0000\u0000\u0000烙\u0000\u0000\u0000珞\u0000\u0000\u0000落\u0000\u0000\u0000酪\u0000\u0000\u0000駱\u0000\u0000\u0000亂\u0000\u0000\u0000卵\u0000\u0000\u0000欄\u0000\u0000\u0000爛\u0000\u0000\u0000蘭\u0000\u0000\u0000鸞\u0000\u0000\u0000嵐\u0000\u0000\u0000濫\u0000\u0000\u0000藍\u0000\u0000\u0000襤\u0000\u0000\u0000拉\u0000\u0000\u0000臘\u0000\u0000\u0000蠟\u0000\u0000\u0000廊\u0000\u0000\u0000朗\u0000\u0000\u0000浪\u0000\u0000\u0000狼\u0000\u0000\u0000郎\u0000\u0000\u0000來\u0000\u0000\u0000冷\u0000\u0000\u0000勞\u0000\u0000\u0000擄\u0000\u0000\u0000櫓\u0000\u0000\u0000爐\u0000\u0000\u0000盧\u0000\u0000\u0000老\u0000\u0000\u0000蘆\u0000\u0000\u0000虜\u0000\u0000\u0000路\u0000\u0000\u0000露\u0000\u0000\u0000魯\u0000\u0000\u0000鷺\u0000\u0000\u0000碌\u0000\u0000\u0000祿\u0000\u0000\u0000綠\u0000\u0000\u0000菉\u0000\u0000\u0000錄\u0000\u0000\u0000鹿\u0000\u0000\u0000論\u0000\u0000\u0000壟\u0000\u0000\u0000弄\u0000\u0000\u0000籠\u0000\u0000\u0000聾\u0000\u0000\u0000牢\u0000\u0000\u0000磊\u0000\u0000\u0000賂\u0000\u0000\u0000雷\u0000\u0000\u0000壘\u0000\u0000\u0000屢\u0000\u0000\u0000樓\u0000\u0000\u0000淚\u0000\u0000\u0000漏\u0000\u0000\u0000累\u0000\u0000\u0000縷\u0000\u0000\u0000陋\u0000\u0000\u0000勒\u0000\u0000\u0000肋\u0000\u0000\u0000凜\u0000\u0000\u0000凌\u0000\u0000\u0000稜\u0000\u0000\u0000綾\u0000\u0000\u0000菱\u0000\u0000\u0000陵\u0000\u0000\u0000讀\u0000\u0000\u0000拏\u0000\u0000\u0000樂\u0000\u0000\u0000諾\u0000\u0000\u0000丹\u0000\u0000\u0000寧\u0000\u0000\u0000怒\u0000\u0000\u0000率\u0000\u0000\u0000異\u0000\u0000\u0000北\u0000\u0000\u0000磻\u0000\u0000\u0000便\u0000\u0000\u0000復\u0000\u0000\u0000不\u0000\u0000\u0000泌\u0000\u0000\u0000數\u0000\u0000\u0000索\u0000\u0000\u0000參\u0000\u0000\u0000塞\u0000\u0000\u0000省\u0000\u0000\u0000葉\u0000\u0000\u0000說\u0000\u0000\u0000殺\u0000\u0000\u0000辰\u0000\u0000\u0000沈\u0000\u0000\u0000拾\u0000\u0000\u0000若\u0000\u0000\u0000掠\u0000\u0000\u0000略\u0000\u0000\u0000亮\u0000\u0000\u0000兩\u0000\u0000\u0000凉\u0000\u0000\u0000梁\u0000\u0000\u0000糧\u0000\u0000\u0000良\u0000\u0000\u0000諒\u0000\u0000\u0000量\u0000\u0000\u0000勵\u0000\u0000\u0000呂\u0000\u0000\u0000女\u0000\u0000\u0000廬\u0000\u0000\u0000旅\u0000\u0000\u0000濾\u0000\u0000\u0000礪\u0000\u0000\u0000閭\u0000\u0000\u0000驪\u0000\u0000\u0000麗\u0000\u0000\u0000黎\u0000\u0000\u0000力\u0000\u0000\u0000曆\u0000\u0000\u0000歷\u0000\u0000\u0000轢\u0000\u0000\u0000年\u0000\u0000\u0000憐\u0000\u0000\u0000戀\u0000\u0000\u0000撚\u0000\u0000\u0000漣\u0000\u0000\u0000煉\u0000\u0000\u0000璉\u0000\u0000\u0000秊\u0000\u0000\u0000練\u0000\u0000\u0000聯\u0000\u0000\u0000輦\u0000\u0000\u0000蓮\u0000\u0000\u0000連\u0000\u0000\u0000鍊\u0000\u0000\u0000列\u0000\u0000\u0000劣\u0000\u0000\u0000咽\u0000\u0000\u0000烈\u0000\u0000\u0000裂\u0000\u0000\u0000說\u0000\u0000\u0000廉\u0000\u0000\u0000念\u0000\u0000\u0000捻\u0000\u0000\u0000殮\u0000\u0000\u0000簾\u0000\u0000\u0000獵\u0000\u0000\u0000令\u0000\u0000\u0000囹\u0000\u0000\u0000寧\u0000\u0000\u0000嶺\u0000\u0000\u0000怜\u0000\u0000\u0000玲\u0000\u0000\u0000瑩\u0000\u0000\u0000羚\u0000\u0000\u0000聆\u0000\u0000\u0000鈴\u0000\u0000\u0000零\u0000\u0000\u0000靈\u0000\u0000\u0000領\u0000\u0000\u0000例\u0000\u0000\u0000禮\u0000\u0000\u0000醴\u0000\u0000\u0000隸\u0000\u0000\u0000惡\u0000\u0000\u0000了\u0000\u0000\u0000僚\u0000\u0000\u0000寮\u0000\u0000\u0000尿\u0000\u0000\u0000料\u0000\u0000\u0000樂\u0000\u0000\u0000燎\u0000\u0000\u0000療\u0000\u0000\u0000蓼\u0000\u0000\u0000遼\u0000\u0000\u0000龍\u0000\u0000\u0000暈\u0000\u0000\u0000阮\u0000\u0000\u0000劉\u0000\u0000\u0000杻\u0000\u0000\u0000柳\u0000\u0000\u0000流\u0000\u0000\u0000溜\u0000\u0000\u0000琉\u0000\u0000\u0000留\u0000\u0000\u0000硫\u0000\u0000\u0000紐\u0000\u0000\u0000類\u0000\u0000\u0000六\u0000\u0000\u0000戮\u0000\u0000\u0000陸\u0000\u0000\u0000倫\u0000\u0000\u0000崙\u0000\u0000\u0000淪\u0000\u0000\u0000輪\u0000\u0000\u0000律\u0000\u0000\u0000慄\u0000\u0000\u0000栗\u0000\u0000\u0000率\u0000\u0000\u0000隆\u0000\u0000\u0000利\u0000\u0000\u0000吏\u0000\u0000\u0000履\u0000\u0000\u0000易\u0000\u0000\u0000李\u0000\u0000\u0000梨\u0000\u0000\u0000泥\u0000\u0000\u0000理\u0000\u0000\u0000痢\u0000\u0000\u0000罹\u0000\u0000\u0000裏\u0000\u0000\u0000裡\u0000\u0000\u0000里\u0000\u0000\u0000離\u0000\u0000\u0000匿\u0000\u0000\u0000溺\u0000\u0000\u0000吝\u0000\u0000\u0000燐\u0000\u0000\u0000璘\u0000\u0000\u0000藺\u0000\u0000\u0000隣\u0000\u0000\u0000鱗\u0000\u0000\u0000麟\u0000\u0000\u0000林\u0000\u0000\u0000淋\u0000\u0000\u0000臨\u0000\u0000\u0000立\u0000\u0000\u0000笠\u0000\u0000\u0000粒\u0000\u0000\u0000狀\u0000\u0000\u0000炙\u0000\u0000\u0000識\u0000\u0000\u0000什\u0000\u0000\u0000茶\u0000\u0000\u0000刺\u0000\u0000\u0000切\u0000\u0000\u0000度\u0000\u0000\u0000拓\u0000\u0000\u0000糖\u0000\u0000\u0000宅\u0000\u0000\u0000洞\u0000\u0000\u0000暴\u0000\u0000\u0000輻\u0000\u0000\u0000行\u0000\u0000\u0000降\u0000\u0000\u0000見\u0000\u0000\u0000廓\u0000\u0000\u0000兀\u0000\u0000\u0000嗀\u0000\u0000\u0000塚\u0000\u0000\u0000晴\u0000\u0000\u0000凞\u0000\u0000\u0000猪\u0000\u0000\u0000益\u0000\u0000\u0000礼\u0000\u0000\u0000神\u0000\u0000\u0000祥\u0000\u0000\u0000福\u0000\u0000\u0000靖\u0000\u0000\u0000精\u0000\u0000\u0000羽\u0000\u0000\u0000蘒\u0000\u0000\u0000諸\u0000\u0000\u0000逸\u0000\u0000\u0000都\u0000\u0000\u0000飯\u0000\u0000\u0000飼\u0000\u0000\u0000館\u0000\u0000\u0000鶴\u0000\u0000\u0000郞\u0000\u0000\u0000隷\u0000\u0000\u0000侮\u0000\u0000\u0000僧\u0000\u0000\u0000免\u0000\u0000\u0000勉\u0000\u0000\u0000勤\u0000\u0000\u0000卑\u0000\u0000\u0000喝\u0000\u0000\u0000嘆\u0000\u0000\u0000器\u0000\u0000\u0000塀\u0000\u0000\u0000墨\u0000\u0000\u0000層\u0000\u0000\u0000屮\u0000\u0000\u0000悔\u0000\u0000\u0000慨\u0000\u0000\u0000憎\u0000\u0000\u0000懲\u0000\u0000\u0000敏\u0000\u0000\u0000既\u0000\u0000\u0000暑\u0000\u0000\u0000梅\u0000\u0000\u0000海\u0000\u0000\u0000渚\u0000\u0000\u0000漢\u0000\u0000\u0000煮\u0000\u0000\u0000爫\u0000\u0000\u0000琢\u0000\u0000\u0000碑\u0000\u0000\u0000社\u0000\u0000\u0000祉\u0000\u0000\u0000祈\u0000\u0000\u0000祐\u0000\u0000\u0000祖\u0000\u0000\u0000祝\u0000\u0000\u0000禍\u0000\u0000\u0000禎\u0000\u0000\u0000穀\u0000\u0000\u0000突\u0000\u0000\u0000節\u0000\u0000\u0000練\u0000\u0000\u0000縉\u0000\u0000\u0000繁\u0000\u0000\u0000署\u0000\u0000\u0000者\u0000\u0000\u0000臭\u0000\u0000\u0000艹\u0000\u0000\u0000艹\u0000\u0000\u0000著\u0000\u0000\u0000褐\u0000\u0000\u0000視\u0000\u0000\u0000謁\u0000\u0000\u0000謹\u0000\u0000\u0000賓\u0000\u0000\u0000贈\u0000\u0000\u0000辶\u0000\u0000\u0000逸\u0000\u0000\u0000難\u0000\u0000\u0000響\u0000\u0000\u0000頻\u0000\u0000\u0000恵\u0000\u0000\u0000𤋮\u0000\u0000\u0000舘\u0000\u0000\u0000並\u0000\u0000\u0000况\u0000\u0000\u0000全\u0000\u0000\u0000侀\u0000\u0000\u0000充\u0000\u0000\u0000冀\u0000\u0000\u0000勇\u0000\u0000\u0000勺\u0000\u0000\u0000喝\u0000\u0000\u0000啕\u0000\u0000\u0000喙\u0000\u0000\u0000嗢\u0000\u0000\u0000塚\u0000\u0000\u0000墳\u0000\u0000\u0000奄\u0000\u0000\u0000奔\u0000\u0000\u0000婢\u0000\u0000\u0000嬨\u0000\u0000\u0000廒\u0000\u0000\u0000廙\u0000\u0000\u0000彩\u0000\u0000\u0000徭\u0000\u0000\u0000惘\u0000\u0000\u0000慎\u0000\u0000\u0000愈\u0000\u0000\u0000憎\u0000\u0000\u0000慠\u0000\u0000\u0000懲\u0000\u0000\u0000戴\u0000\u0000\u0000揄\u0000\u0000\u0000搜\u0000\u0000\u0000摒\u0000\u0000\u0000敖\u0000\u0000\u0000晴\u0000\u0000\u0000朗\u0000\u0000\u0000望\u0000\u0000\u0000杖\u0000\u0000\u0000歹\u0000\u0000\u0000殺\u0000\u0000\u0000流\u0000\u0000\u0000滛\u0000\u0000\u0000滋\u0000\u0000\u0000漢\u0000\u0000\u0000瀞\u0000\u0000\u0000煮\u0000\u0000\u0000瞧\u0000\u0000\u0000爵\u0000\u0000\u0000犯\u0000\u0000\u0000猪\u0000\u0000\u0000瑱\u0000\u0000\u0000甆\u0000\u0000\u0000画\u0000\u0000\u0000瘝\u0000\u0000\u0000瘟\u0000\u0000\u0000益\u0000\u0000\u0000盛\u0000\u0000\u0000直\u0000\u0000\u0000睊\u0000\u0000\u0000着\u0000\u0000\u0000磌\u0000\u0000\u0000窱\u0000\u0000\u0000節\u0000\u0000\u0000类\u0000\u0000\u0000絛\u0000\u0000\u0000練\u0000\u0000\u0000缾\u0000\u0000\u0000者\u0000\u0000\u0000荒\u0000\u0000\u0000華\u0000\u0000\u0000蝹\u0000\u0000\u0000襁\u0000\u0000\u0000覆\u0000\u0000\u0000視\u0000\u0000\u0000調\u0000\u0000\u0000諸\u0000\u0000\u0000請\u0000\u0000\u0000謁\u0000\u0000\u0000諾\u0000\u0000\u0000諭\u0000\u0000\u0000謹\u0000\u0000\u0000變\u0000\u0000\u0000贈\u0000\u0000\u0000輸\u0000\u0000\u0000遲\u0000\u0000\u0000醙\u0000\u0000\u0000鉶\u0000\u0000\u0000陼\u0000\u0000\u0000難\u0000\u0000\u0000靖\u0000\u0000\u0000韛\u0000\u0000\u0000響\u0000\u0000\u0000頋\u0000\u0000\u0000頻\u0000\u0000\u0000鬒\u0000\u0000\u0000龜\u0000\u0000\u0000𢡊\u0000\u0000\u0000𢡄\u0000\u0000\u0000𣏕\u0000\u0000\u0000㮝\u0000\u0000\u0000䀘\u0000\u0000\u0000䀹\u0000\u0000\u0000𥉉\u0000\u0000\u0000𥳐\u0000\u0000\u0000𧻓\u0000\u0000\u0000齃\u0000\u0000\u0000龎\u0000\u0000\u0000יִ\u0000\u0000ײַ\u0000\u0000שׁ\u0000\u0000שׂ\u0000\u0000שּׁ\u0000שּׂ\u0000אַ\u0000\u0000אָ\u0000\u0000אּ\u0000\u0000בּ\u0000\u0000גּ\u0000\u0000דּ\u0000\u0000הּ\u0000\u0000וּ\u0000\u0000זּ\u0000\u0000טּ\u0000\u0000יּ\u0000\u0000ךּ\u0000\u0000כּ\u0000\u0000לּ\u0000\u0000מּ\u0000\u0000נּ\u0000\u0000סּ\u0000\u0000ףּ\u0000\u0000פּ\u0000\u0000צּ\u0000\u0000קּ\u0000\u0000רּ\u0000\u0000שּ\u0000\u0000תּ\u0000\u0000וֹ\u0000\u0000בֿ\u0000\u0000כֿ\u0000\u0000פֿ\u0000\u0000𐗉\u0000\u0000𐗤\u0000\u0000𑂚\u0000\u0000𑂜\u0000\u0000𑂫\u0000\u0000𑄮\u0000\u0000𑄯\u0000\u0000𑍋\u0000\u0000𑍌\u0000\u0000𑎃\u0000\u0000𑎅\u0000\u0000𑎎\u0000\u0000𑎑\u0000\u0000𑏅\u0000\u0000𑏇\u0000\u0000𑏈\u0000\u0000𑒻\u0000\u0000𑒼\u0000\u0000𑒾\u0000\u0000𑖺\u0000\u0000𑖻\u0000\u0000𑤸\u0000\u0000𖄡\u0000\u0000𖄢\u0000\u0000𖄣\u0000\u0000𖄤\u0000\u0000𖄥\u0000\u0000𖄦\u0000𖄧\u0000𖄨\u0000𖵨\u0000\u0000𖵩\u0000\u0000𖵪\u0000𝅗𝅥\u0000\u0000𝅘𝅥\u0000\u0000𝅘𝅥𝅮\u0000𝅘𝅥𝅯\u0000𝅘𝅥𝅰\u0000𝅘𝅥𝅱\u0000𝅘𝅥𝅲\u0000𝆹𝅥\u0000\u0000𝆺𝅥\u0000\u0000𝆹𝅥𝅮\u0000𝆺𝅥𝅮\u0000𝆹𝅥𝅯\u0000𝆺𝅥𝅯\u0000丽\u0000\u0000\u0000丸\u0000\u0000\u0000乁\u0000\u0000\u0000𠄢\u0000\u0000\u0000你\u0000\u0000\u0000侮\u0000\u0000\u0000侻\u0000\u0000\u0000倂\u0000\u0000\u0000偺\u0000\u0000\u0000備\u0000\u0000\u0000僧\u0000\u0000\u0000像\u0000\u0000\u0000㒞\u0000\u0000\u0000𠘺\u0000\u0000\u0000免\u0000\u0000\u0000兔\u0000\u0000\u0000兤\u0000\u0000\u0000具\u0000\u0000\u0000𠔜\u0000\u0000\u0000㒹\u0000\u0000\u0000內\u0000\u0000\u0000再\u0000\u0000\u0000𠕋\u0000\u0000\u0000冗\u0000\u0000\u0000冤\u0000\u0000\u0000仌\u0000\u0000\u0000冬\u0000\u0000\u0000况\u0000\u0000\u0000𩇟\u0000\u0000\u0000凵\u0000\u0000\u0000刃\u0000\u0000\u0000㓟\u0000\u0000\u0000刻\u0000\u0000\u0000剆\u0000\u0000\u0000割\u0000\u0000\u0000剷\u0000\u0000\u0000㔕\u0000\u0000\u0000勇\u0000\u0000\u0000勉\u0000\u0000\u0000勤\u0000\u0000\u0000勺\u0000\u0000\u0000包\u0000\u0000\u0000匆\u0000\u0000\u0000北\u0000\u0000\u0000卉\u0000\u0000\u0000卑\u0000\u0000\u0000博\u0000\u0000\u0000即\u0000\u0000\u0000卽\u0000\u0000\u0000卿\u0000\u0000\u0000卿\u0000\u0000\u0000卿\u0000\u0000\u0000𠨬\u0000\u0000\u0000灰\u0000\u0000\u0000及\u0000\u0000\u0000叟\u0000\u0000\u0000𠭣\u0000\u0000\u0000叫\u0000\u0000\u0000叱\u0000\u0000\u0000吆\u0000\u0000\u0000咞\u0000\u0000\u0000吸\u0000\u0000\u0000呈\u0000\u0000\u0000周\u0000\u0000\u0000咢\u0000\u0000\u0000哶\u0000\u0000\u0000唐\u0000\u0000\u0000啓\u0000\u0000\u0000啣\u0000\u0000\u0000善\u0000\u0000\u0000善\u0000\u0000\u0000喙\u0000\u0000\u0000喫\u0000\u0000\u0000喳\u0000\u0000\u0000嗂\u0000\u0000\u0000圖\u0000\u0000\u0000嘆\u0000\u0000\u0000圗\u0000\u0000\u0000噑\u0000\u0000\u0000噴\u0000\u0000\u0000切\u0000\u0000\u0000壮\u0000\u0000\u0000城\u0000\u0000\u0000埴\u0000\u0000\u0000堍\u0000\u0000\u0000型\u0000\u0000\u0000堲\u0000\u0000\u0000報\u0000\u0000\u0000墬\u0000\u0000\u0000𡓤\u0000\u0000\u0000売\u0000\u0000\u0000壷\u0000\u0000\u0000夆\u0000\u0000\u0000多\u0000\u0000\u0000夢\u0000\u0000\u0000奢\u0000\u0000\u0000𡚨\u0000\u0000\u0000𡛪\u0000\u0000\u0000姬\u0000\u0000\u0000娛\u0000\u0000\u0000娧\u0000\u0000\u0000姘\u0000\u0000\u0000婦\u0000\u0000\u0000㛮\u0000\u0000\u0000㛼\u0000\u0000\u0000嬈\u0000\u0000\u0000嬾\u0000\u0000\u0000嬾\u0000\u0000\u0000𡧈\u0000\u0000\u0000寃\u0000\u0000\u0000寘\u0000\u0000\u0000寧\u0000\u0000\u0000寳\u0000\u0000\u0000𡬘\u0000\u0000\u0000寿\u0000\u0000\u0000将\u0000\u0000\u0000当\u0000\u0000\u0000尢\u0000\u0000\u0000㞁\u0000\u0000\u0000屠\u0000\u0000\u0000屮\u0000\u0000\u0000峀\u0000\u0000\u0000岍\u0000\u0000\u0000𡷤\u0000\u0000\u0000嵃\u0000\u0000\u0000𡷦\u0000\u0000\u0000嵮\u0000\u0000\u0000嵫\u0000\u0000\u0000嵼\u0000\u0000\u0000巡\u0000\u0000\u0000巢\u0000\u0000\u0000㠯\u0000\u0000\u0000巽\u0000\u0000\u0000帨\u0000\u0000\u0000帽\u0000\u0000\u0000幩\u0000\u0000\u0000㡢\u0000\u0000\u0000𢆃\u0000\u0000\u0000㡼\u0000\u0000\u0000庰\u0000\u0000\u0000庳\u0000\u0000\u0000庶\u0000\u0000\u0000廊\u0000\u0000\u0000𪎒\u0000\u0000\u0000廾\u0000\u0000\u0000𢌱\u0000\u0000\u0000𢌱\u0000\u0000\u0000舁\u0000\u0000\u0000弢\u0000\u0000\u0000弢\u0000\u0000\u0000㣇\u0000\u0000\u0000𣊸\u0000\u0000\u0000𦇚\u0000\u0000\u0000形\u0000\u0000\u0000彫\u0000\u0000\u0000㣣\u0000\u0000\u0000徚\u0000\u0000\u0000忍\u0000\u0000\u0000志\u0000\u0000\u0000忹\u0000\u0000\u0000悁\u0000\u0000\u0000㤺\u0000\u0000\u0000㤜\u0000\u0000\u0000悔\u0000\u0000\u0000𢛔\u0000\u0000\u0000惇\u0000\u0000\u0000慈\u0000\u0000\u0000慌\u0000\u0000\u0000慎\u0000\u0000\u0000慌\u0000\u0000\u0000慺\u0000\u0000\u0000憎\u0000\u0000\u0000憲\u0000\u0000\u0000憤\u0000\u0000\u0000憯\u0000\u0000\u0000懞\u0000\u0000\u0000懲\u0000\u0000\u0000懶\u0000\u0000\u0000成\u0000\u0000\u0000戛\u0000\u0000\u0000扝\u0000\u0000\u0000抱\u0000\u0000\u0000拔\u0000\u0000\u0000捐\u0000\u0000\u0000𢬌\u0000\u0000\u0000挽\u0000\u0000\u0000拼\u0000\u0000\u0000捨\u0000\u0000\u0000掃\u0000\u0000\u0000揤\u0000\u0000\u0000𢯱\u0000\u0000\u0000搢\u0000\u0000\u0000揅\u0000\u0000\u0000掩\u0000\u0000\u0000㨮\u0000\u0000\u0000摩\u0000\u0000\u0000摾\u0000\u0000\u0000撝\u0000\u0000\u0000摷\u0000\u0000\u0000㩬\u0000\u0000\u0000敏\u0000\u0000\u0000敬\u0000\u0000\u0000𣀊\u0000\u0000\u0000旣\u0000\u0000\u0000書\u0000\u0000\u0000晉\u0000\u0000\u0000㬙\u0000\u0000\u0000暑\u0000\u0000\u0000㬈\u0000\u0000\u0000㫤\u0000\u0000\u0000冒\u0000\u0000\u0000冕\u0000\u0000\u0000最\u0000\u0000\u0000暜\u0000\u0000\u0000肭\u0000\u0000\u0000䏙\u0000\u0000\u0000朗\u0000\u0000\u0000望\u0000\u0000\u0000朡\u0000\u0000\u0000杞\u0000\u0000\u0000杓\u0000\u0000\u0000𣏃\u0000\u0000\u0000㭉\u0000\u0000\u0000柺\u0000\u0000\u0000枅\u0000\u0000\u0000桒\u0000\u0000\u0000梅\u0000\u0000\u0000𣑭\u0000\u0000\u0000梎\u0000\u0000\u0000栟\u0000\u0000\u0000椔\u0000\u0000\u0000㮝\u0000\u0000\u0000楂\u0000\u0000\u0000榣\u0000\u0000\u0000槪\u0000\u0000\u0000檨\u0000\u0000\u0000𣚣\u0000\u0000\u0000櫛\u0000\u0000\u0000㰘\u0000\u0000\u0000次\u0000\u0000\u0000𣢧\u0000\u0000\u0000歔\u0000\u0000\u0000㱎\u0000\u0000\u0000歲\u0000\u0000\u0000殟\u0000\u0000\u0000殺\u0000\u0000\u0000殻\u0000\u0000\u0000𣪍\u0000\u0000\u0000𡴋\u0000\u0000\u0000𣫺\u0000\u0000\u0000汎\u0000\u0000\u0000𣲼\u0000\u0000\u0000沿\u0000\u0000\u0000泍\u0000\u0000\u0000汧\u0000\u0000\u0000洖\u0000\u0000\u0000派\u0000\u0000\u0000海\u0000\u0000\u0000流\u0000\u0000\u0000浩\u0000\u0000\u0000浸\u0000\u0000\u0000涅\u0000\u0000\u0000𣴞\u0000\u0000\u0000洴\u0000\u0000\u0000港\u0000\u0000\u0000湮\u0000\u0000\u0000㴳\u0000\u0000\u0000滋\u0000\u0000\u0000滇\u0000\u0000\u0000𣻑\u0000\u0000\u0000淹\u0000\u0000\u0000潮\u0000\u0000\u0000𣽞\u0000\u0000\u0000𣾎\u0000\u0000\u0000濆\u0000\u0000\u0000瀹\u0000\u0000\u0000瀞\u0000\u0000\u0000瀛\u0000\u0000\u0000㶖\u0000\u0000\u0000灊\u0000\u0000\u0000災\u0000\u0000\u0000灷\u0000\u0000\u0000炭\u0000\u0000\u0000𠔥\u0000\u0000\u0000煅\u0000\u0000\u0000𤉣\u0000\u0000\u0000熜\u0000\u0000\u0000𤎫\u0000\u0000\u0000爨\u0000\u0000\u0000爵\u0000\u0000\u0000牐\u0000\u0000\u0000𤘈\u0000\u0000\u0000犀\u0000\u0000\u0000犕\u0000\u0000\u0000𤜵\u0000\u0000\u0000𤠔\u0000\u0000\u0000獺\u0000\u0000\u0000王\u0000\u0000\u0000㺬\u0000\u0000\u0000玥\u0000\u0000\u0000㺸\u0000\u0000\u0000㺸\u0000\u0000\u0000瑇\u0000\u0000\u0000瑜\u0000\u0000\u0000瑱\u0000\u0000\u0000璅\u0000\u0000\u0000瓊\u0000\u0000\u0000㼛\u0000\u0000\u0000甤\u0000\u0000\u0000𤰶\u0000\u0000\u0000甾\u0000\u0000\u0000𤲒\u0000\u0000\u0000異\u0000\u0000\u0000𢆟\u0000\u0000\u0000瘐\u0000\u0000\u0000𤾡\u0000\u0000\u0000𤾸\u0000\u0000\u0000𥁄\u0000\u0000\u0000㿼\u0000\u0000\u0000䀈\u0000\u0000\u0000直\u0000\u0000\u0000𥃳\u0000\u0000\u0000𥃲\u0000\u0000\u0000𥄙\u0000\u0000\u0000𥄳\u0000\u0000\u0000眞\u0000\u0000\u0000真\u0000\u0000\u0000真\u0000\u0000\u0000睊\u0000\u0000\u0000䀹\u0000\u0000\u0000瞋\u0000\u0000\u0000䁆\u0000\u0000\u0000䂖\u0000\u0000\u0000𥐝\u0000\u0000\u0000硎\u0000\u0000\u0000碌\u0000\u0000\u0000磌\u0000\u0000\u0000䃣\u0000\u0000\u0000𥘦\u0000\u0000\u0000祖\u0000\u0000\u0000𥚚\u0000\u0000\u0000𥛅\u0000\u0000\u0000福\u0000\u0000\u0000秫\u0000\u0000\u0000䄯\u0000\u0000\u0000穀\u0000\u0000\u0000穊\u0000\u0000\u0000穏\u0000\u0000\u0000𥥼\u0000\u0000\u0000𥪧\u0000\u0000\u0000𥪧\u0000\u0000\u0000竮\u0000\u0000\u0000䈂\u0000\u0000\u0000𥮫\u0000\u0000\u0000篆\u0000\u0000\u0000築\u0000\u0000\u0000䈧\u0000\u0000\u0000𥲀\u0000\u0000\u0000糒\u0000\u0000\u0000䊠\u0000\u0000\u0000糨\u0000\u0000\u0000糣\u0000\u0000\u0000紀\u0000\u0000\u0000𥾆\u0000\u0000\u0000絣\u0000\u0000\u0000䌁\u0000\u0000\u0000緇\u0000\u0000\u0000縂\u0000\u0000\u0000繅\u0000\u0000\u0000䌴\u0000\u0000\u0000𦈨\u0000\u0000\u0000𦉇\u0000\u0000\u0000䍙\u0000\u0000\u0000𦋙\u0000\u0000\u0000罺\u0000\u0000\u0000𦌾\u0000\u0000\u0000羕\u0000\u0000\u0000翺\u0000\u0000\u0000者\u0000\u0000\u0000𦓚\u0000\u0000\u0000𦔣\u0000\u0000\u0000聠\u0000\u0000\u0000𦖨\u0000\u0000\u0000聰\u0000\u0000\u0000𣍟\u0000\u0000\u0000䏕\u0000\u0000\u0000育\u0000\u0000\u0000脃\u0000\u0000\u0000䐋\u0000\u0000\u0000脾\u0000\u0000\u0000媵\u0000\u0000\u0000𦞧\u0000\u0000\u0000𦞵\u0000\u0000\u0000𣎓\u0000\u0000\u0000𣎜\u0000\u0000\u0000舁\u0000\u0000\u0000舄\u0000\u0000\u0000辞\u0000\u0000\u0000䑫\u0000\u0000\u0000芑\u0000\u0000\u0000芋\u0000\u0000\u0000芝\u0000\u0000\u0000劳\u0000\u0000\u0000花\u0000\u0000\u0000芳\u0000\u0000\u0000芽\u0000\u0000\u0000苦\u0000\u0000\u0000𦬼\u0000\u0000\u0000若\u0000\u0000\u0000茝\u0000\u0000\u0000荣\u0000\u0000\u0000莭\u0000\u0000\u0000茣\u0000\u0000\u0000莽\u0000\u0000\u0000菧\u0000\u0000\u0000著\u0000\u0000\u0000荓\u0000\u0000\u0000菊\u0000\u0000\u0000菌\u0000\u0000\u0000菜\u0000\u0000\u0000𦰶\u0000\u0000\u0000𦵫\u0000\u0000\u0000𦳕\u0000\u0000\u0000䔫\u0000\u0000\u0000蓱\u0000\u0000\u0000蓳\u0000\u0000\u0000蔖\u0000\u0000\u0000𧏊\u0000\u0000\u0000蕤\u0000\u0000\u0000𦼬\u0000\u0000\u0000䕝\u0000\u0000\u0000䕡\u0000\u0000\u0000𦾱\u0000\u0000\u0000𧃒\u0000\u0000\u0000䕫\u0000\u0000\u0000虐\u0000\u0000\u0000虜\u0000\u0000\u0000虧\u0000\u0000\u0000虩\u0000\u0000\u0000蚩\u0000\u0000\u0000蚈\u0000\u0000\u0000蜎\u0000\u0000\u0000蛢\u0000\u0000\u0000蝹\u0000\u0000\u0000蜨\u0000\u0000\u0000蝫\u0000\u0000\u0000螆\u0000\u0000\u0000䗗\u0000\u0000\u0000蟡\u0000\u0000\u0000蠁\u0000\u0000\u0000䗹\u0000\u0000\u0000衠\u0000\u0000\u0000衣\u0000\u0000\u0000𧙧\u0000\u0000\u0000裗\u0000\u0000\u0000裞\u0000\u0000\u0000䘵\u0000\u0000\u0000裺\u0000\u0000\u0000㒻\u0000\u0000\u0000𧢮\u0000\u0000\u0000𧥦\u0000\u0000\u0000䚾\u0000\u0000\u0000䛇\u0000\u0000\u0000誠\u0000\u0000\u0000諭\u0000\u0000\u0000變\u0000\u0000\u0000豕\u0000\u0000\u0000𧲨\u0000\u0000\u0000貫\u0000\u0000\u0000賁\u0000\u0000\u0000贛\u0000\u0000\u0000起\u0000\u0000\u0000𧼯\u0000\u0000\u0000𠠄\u0000\u0000\u0000跋\u0000\u0000\u0000趼\u0000\u0000\u0000跰\u0000\u0000\u0000𠣞\u0000\u0000\u0000軔\u0000\u0000\u0000輸\u0000\u0000\u0000𨗒\u0000\u0000\u0000𨗭\u0000\u0000\u0000邔\u0000\u0000\u0000郱\u0000\u0000\u0000鄑\u0000\u0000\u0000𨜮\u0000\u0000\u0000鄛\u0000\u0000\u0000鈸\u0000\u0000\u0000鋗\u0000\u0000\u0000鋘\u0000\u0000\u0000鉼\u0000\u0000\u0000鏹\u0000\u0000\u0000鐕\u0000\u0000\u0000𨯺\u0000\u0000\u0000開\u0000\u0000\u0000䦕\u0000\u0000\u0000閷\u0000\u0000\u0000𨵷\u0000\u0000\u0000䧦\u0000\u0000\u0000雃\u0000\u0000\u0000嶲\u0000\u0000\u0000霣\u0000\u0000\u0000𩅅\u0000\u0000\u0000𩈚\u0000\u0000\u0000䩮\u0000\u0000\u0000䩶\u0000\u0000\u0000韠\u0000\u0000\u0000𩐊\u0000\u0000\u0000䪲\u0000\u0000\u0000𩒖\u0000\u0000\u0000頋\u0000\u0000\u0000頋\u0000\u0000\u0000頩\u0000\u0000\u0000𩖶\u0000\u0000\u0000飢\u0000\u0000\u0000䬳\u0000\u0000\u0000餩\u0000\u0000\u0000馧\u0000\u0000\u0000駂\u0000\u0000\u0000駾\u0000\u0000\u0000䯎\u0000\u0000\u0000𩬰\u0000\u0000\u0000鬒\u0000\u0000\u0000鱀\u0000\u0000\u0000鳽\u0000\u0000\u0000䳎\u0000\u0000\u0000䳭\u0000\u0000\u0000鵧\u0000\u0000\u0000𪃎\u0000\u0000\u0000䳸\u0000\u0000\u0000𪄅\u0000\u0000\u0000𪈎\u0000\u0000\u0000𪊑\u0000\u0000\u0000麻\u0000\u0000\u0000䵖\u0000\u0000\u0000黹\u0000\u0000\u0000黾\u0000\u0000\u0000鼅\u0000\u0000\u0000鼏\u0000\u0000\u0000鼖\u0000\u0000\u0000鼻\u0000\u0000\u0000𪘀\u0000\u0000\u0000"


    set _bm25_char_codepoint to to(ch)
        set bm25_ccp_bytes to bytes.from_text(ch)
        set bm25_ccp_n to length(bm25_ccp_bytes)
        if bm25_ccp_n is 1 then
            give back bm25_ccp_bytes[0]
        end
        if bm25_ccp_n is 2 then
            give back (bm25_ccp_bytes[0] - 192) * 64 + (bm25_ccp_bytes[1] - 128)
        end
        if bm25_ccp_n is 3 then
            give back (bm25_ccp_bytes[0] - 224) * 4096 + (bm25_ccp_bytes[1] - 128) * 64 + (bm25_ccp_bytes[2] - 128)
        end
        if bm25_ccp_n is 4 then
            give back (bm25_ccp_bytes[0] - 240) * 262144 + (bm25_ccp_bytes[1] - 128) * 4096 + (bm25_ccp_bytes[2] - 128) * 64 + (bm25_ccp_bytes[3] - 128)
        end
        give back -1
    end

    // Look up a codepoint in a sorted Unicode key table with bounded binary
    // search (at most ceil(log2(table length)) probes: 12 for these tables).
    // This replaces unbounded linear text.index_of scans so adversarial
    // mark/decomposition corpora stay within the constant-per-character
    // normalization work budget.
    set _bm25_sorted_key_pos to to(keys, cp)
        set bm25_skp_lo to 0
        set bm25_skp_hi to length(keys)
        while bm25_skp_lo < bm25_skp_hi
            set bm25_skp_mid to math.floor((bm25_skp_lo + bm25_skp_hi) / 2)
            set bm25_skp_midcp to _bm25_char_codepoint(text.slice(keys, bm25_skp_mid, 1))
            if bm25_skp_midcp is cp then
                give back bm25_skp_mid
            end
            if bm25_skp_midcp < cp then
                set bm25_skp_lo to bm25_skp_mid + 1
            else
                set bm25_skp_hi to bm25_skp_mid
            end
        end
        give back nothing
    end

    // Pure combining-class lookup. No module-global mutable cache is shared
    // between concurrent host invocations; every lookup uses the bounded
    // sorted-table binary search (at most ceil(log2(table length)) probes).
    set _bm25_mark_class to to(ch)
        set bm25_mc_pos to _bm25_sorted_key_pos(_bm25_ccc_keys, _bm25_char_codepoint(ch))
        set bm25_mc_class to 0
        if bm25_mc_pos is nothing then
            // Bounded non-failing fallback for combining marks introduced by
            // a newer Unicode version than the pinned table. Canonical
            // combining class 230 (above) is the standard default for unknown
            // marks and keeps valid input processing instead of failing.
            if _bm25_is_mark(ch) then
                set bm25_mc_class to 230
            end
        else
            set bm25_mc_char to text.slice(_bm25_ccc_classes, bm25_mc_pos, 1)
            set bm25_mc_bytes to bytes.from_text(bm25_mc_char)
            if length(bm25_mc_bytes) is 1 then
                set bm25_mc_class to bm25_mc_bytes[0]
            else
                set bm25_mc_class to (bm25_mc_bytes[0] - 192) * 64 + (bm25_mc_bytes[1] - 128)
            end
        end
        give back bm25_mc_class
    end

    // Bounded stable insertion sort for the at-most-255 unique ccc classes
    // seen in a mark run. Avoids host sort calls on attacker-controlled mark
    // classes; worst-case comparisons are bounded by 64 per mark because a
    // class multiset has at most 255 distinct values.
    set _bm25_sort_unique_classes to to(classes)
        if length(classes) < 2 then
            give back classes
        end
        set bm25_suc_sorted to []
        for each bm25_suc_class in classes
            set bm25_suc_inserted to no
            set bm25_suc_next to []
            for each bm25_suc_existing in bm25_suc_sorted
                if bm25_suc_inserted is no and bm25_suc_class < bm25_suc_existing then
                    append("bm25_suc_next", bm25_suc_class)
                    set bm25_suc_inserted to yes
                end
                append("bm25_suc_next", bm25_suc_existing)
            end
            if bm25_suc_inserted is no then
                append("bm25_suc_next", bm25_suc_class)
            end
            set bm25_suc_sorted to bm25_suc_next
        end
        give back bm25_suc_sorted
    end

    // Stable linear bucket ordering by true ccc. Class 0 marks delimit
    // runs and are emitted in place so ordering never crosses a starter.
    set _bm25_sort_marks to to(marks)
        set bm25_sm_out to []
        set bm25_sm_buckets to collections.defaultdict(nothing)
        set bm25_sm_classes to []
        for each bm25_sm_mark in marks
            set bm25_sm_class to _bm25_mark_class(bm25_sm_mark)
            if bm25_sm_class is 0 then
                if length(bm25_sm_classes) > 0 then
                    set bm25_sm_sorted_classes to _bm25_sort_unique_classes(bm25_sm_classes)
                    for each bm25_sm_c in bm25_sm_sorted_classes
                        for each bm25_sm_item in collections.get(bm25_sm_buckets, to_text(bm25_sm_c)).value
                            append("bm25_sm_out", bm25_sm_item)
                        end
                    end
                    set bm25_sm_buckets to collections.defaultdict(nothing)
                    set bm25_sm_classes to []
                end
                append("bm25_sm_out", bm25_sm_mark)
            else
                set bm25_sm_key to to_text(bm25_sm_class)
                set bm25_sm_found to collections.get(bm25_sm_buckets, bm25_sm_key)
                set bm25_sm_bucket to bm25_sm_found.value
                if bm25_sm_bucket is nothing then
                    set bm25_sm_bucket to []
                    set bm25_sm_buckets to collections.put(bm25_sm_buckets, bm25_sm_key, bm25_sm_bucket)
                    append("bm25_sm_classes", bm25_sm_class)
                end
                append("bm25_sm_bucket", bm25_sm_mark)
                set bm25_sm_buckets to collections.put(bm25_sm_buckets, bm25_sm_key, bm25_sm_bucket)
            end
        end
        if length(bm25_sm_classes) > 0 then
            set bm25_sm_sorted_classes to _bm25_sort_unique_classes(bm25_sm_classes)
            for each bm25_sm_c in bm25_sm_sorted_classes
                for each bm25_sm_item in collections.get(bm25_sm_buckets, to_text(bm25_sm_c)).value
                    append("bm25_sm_out", bm25_sm_item)
                end
            end
        end
        give back bm25_sm_out
    end

    set _bm25_compose_indic_two_part to to(prev, ch)
        // Common two-part dependent vowels: left-piece + right-piece => composed.
        // Bengali/Oriya etc.
        if prev is "\u09C7" and ch is "\u09BE" then give back "\u09CB" end
        if prev is "\u09C7" and ch is "\u09D7" then give back "\u09CC" end
        if prev is "\u0B47" and ch is "\u0B3E" then give back "\u0B4B" end
        if prev is "\u0B47" and ch is "\u0B57" then give back "\u0B4C" end
        if prev is "\u0B92" and ch is "\u0BD7" then give back "\u0B94" end
        if prev is "\u0BC6" and ch is "\u0BBE" then give back "\u0BCA" end
        if prev is "\u0BC7" and ch is "\u0BBE" then give back "\u0BCB" end
        if prev is "\u0BC6" and ch is "\u0BD7" then give back "\u0BCC" end
        if prev is "\u0C46" and ch is "\u0C56" then give back "\u0C48" end
        if prev is "\u0CBF" and ch is "\u0CD5" then give back "\u0CC0" end
        if prev is "\u0CC6" and ch is "\u0CD5" then give back "\u0CC7" end
        if prev is "\u0CC6" and ch is "\u0CD6" then give back "\u0CC8" end
        if prev is "\u0CC6" and ch is "\u0CC2" then give back "\u0CCA" end
        if prev is "\u0CCA" and ch is "\u0CD5" then give back "\u0CCB" end
        if prev is "\u0D47" and ch is "\u0D3E" then give back "\u0D4B" end
        if prev is "\u0D46" and ch is "\u0D3E" then give back "\u0D4A" end
        if prev is "\u0D47" and ch is "\u0D57" then give back "\u0D4C" end
        if prev is "\u0DD9" and ch is "\u0DCA" then give back "\u0DDA" end
        if prev is "\u0DD9" and ch is "\u0DCF" then give back "\u0DDC" end
        if prev is "\u0DDC" and ch is "\u0DCA" then give back "\u0DDE" end
        give back ""
    end

    set _bm25_compose_hangul to to(s)
        // Algorithmic Hangul syllable composition (L V [T] and LV + T) for
        // canonical equivalence with precomposed syllables.
        set n to length(s)
        if n < 2 then
            give back s
        end
        set out to []
        set i to 0
        while i < n
            set ch to text.slice(s, i, 1)
            set cp to 0
            // get codepoint via utf8 bytes
            set bs to bytes.from_text(ch)
            if length(bs) is 3 then
                set cp to (bs[0] - 224) * 4096 + (bs[1] - 128) * 64 + (bs[2] - 128)
            else
                set cp to -1
            end
            set consumed to no
            if cp >= 4352 and cp <= 4370 and i + 1 < n then
                set ch2 to text.slice(s, i + 1, 1)
                set bs2 to bytes.from_text(ch2)
                set cp2 to -1
                if length(bs2) is 3 then
                    set cp2 to (bs2[0] - 224) * 4096 + (bs2[1] - 128) * 64 + (bs2[2] - 128)
                end
                if cp2 >= 4449 and cp2 <= 4469 then
                    set l_index to cp - 4352
                    set v_index to cp2 - 4449
                    set t_index to 0
                    set advance to 2
                    if i + 2 < n then
                        set ch3 to text.slice(s, i + 2, 1)
                        set bs3 to bytes.from_text(ch3)
                        set cp3 to -1
                        if length(bs3) is 3 then
                            set cp3 to (bs3[0] - 224) * 4096 + (bs3[1] - 128) * 64 + (bs3[2] - 128)
                        end
                        if cp3 >= 4520 and cp3 <= 4546 then
                            set t_index to cp3 - 4519
                            set advance to 3
                        end
                    end
                    set syllable to 44032 + (l_index * 21 + v_index) * 28 + t_index
                    // encode syllable cp to utf8
                    set b0 to 224 + math.floor(syllable / 4096)
                    set b1 to 128 + math.floor(syllable / 64) % 64
                    set b2 to 128 + syllable % 64
                    append("out", bytes.text([b0, b1, b2]))
                    set i to i + advance
                    set consumed to yes
                end
            end
            if consumed is no and cp >= 44032 and cp <= 55203 and (cp - 44032) % 28 is 0 and i + 1 < n then
                set ch2 to text.slice(s, i + 1, 1)
                set bs2 to bytes.from_text(ch2)
                set cp2 to -1
                if length(bs2) is 3 then
                    set cp2 to (bs2[0] - 224) * 4096 + (bs2[1] - 128) * 64 + (bs2[2] - 128)
                end
                if cp2 >= 4520 and cp2 <= 4546 then
                    set syllable to cp + (cp2 - 4519)
                    set b0 to 224 + math.floor(syllable / 4096)
                    set b1 to 128 + math.floor(syllable / 64) % 64
                    set b2 to 128 + syllable % 64
                    append("out", bytes.text([b0, b1, b2]))
                    set i to i + 2
                    set consumed to yes
                end
            end
            if consumed is no then
                append("out", ch)
                set i to i + 1
            end
        end
        give back text.join(out, "")
    end

    // Single-probe precheck covering every character class that can require
    // canonical decomposition, mark reordering, or jamo/Indic composition.
    // Most ASCII and non-Latin tokens fail this probe and return unchanged
    // without per-character interpreter work.
    constant BM25_CANONICAL_SPECIAL_PATTERN to "[À-ÅÇ-ÏÑ-ÖÙ-Ýà-åç-ïñ-öù-ýÿ-ďĒ-ĥĨ-İĴ-ķĹ-ľŃ-ňŌ-őŔ-ťŨ-žƠơƯưǍ-ǜǞ-ǣǦ-ǰǴǵǸ-țȞȟȦ-ȳ̀́̓̈́ʹ;΅-ΊΌΎ-ΐΪ-ΰϊ-ώϓϔЀЁЃЇЌ-ЎЙйѐёѓїќ-ўѶѷӁӂӐ-ӓӖӗӚ-ӟӢ-ӧӪ-ӵӸӹآ-ئۀۂۓऩऱऴक़-य़োৌড়ঢ়য়ਲ਼ਸ਼ਖ਼-ਜ਼ਫ਼ୈୋୌଡ଼ଢ଼ஔொ-ௌైೀೇೈೊೋൊ-ൌේො-ෞགྷཌྷདྷབྷཛྷཀྵཱཱིུྲྀླཱྀྀྒྷྜྷྡྷྦྷྫྷྐྵဦᬆᬈᬊᬌᬎᬒᬻᬽᭀᭁᭃḀ-ẙẛẠ-ỹἀ-ἕἘ-Ἕἠ-ὅὈ-Ὅὐ-ὗὙὛὝὟ-ώᾀ-ᾴᾶ-ᾼι῁-ῄῆ-ΐῖ-Ί῝-`ῲ-ῴῶ-´  ΩKÅ↚↛↮⇍-⇏∄∉∌∤∦≁≄≇≉≠≢≭-≱≴≵≸≹⊀⊁⊄⊅⊈⊉⊬-⊯⋠-⋣⋪-⋭〈〉⫝̸がぎぐげござじずぜぞだぢづでどばぱびぴぶぷべぺぼぽゔゞガギグゲゴザジズゼゾダヂヅデドバパビピブプベペボポヴヷ-ヺヾ豈-嗀塚晴凞-羽蘒諸逸都飯-舘並-龎יִײַשׁ-זּטּ-לּמּנּסּףּפּצּ-פֿ𐗉𐗤𑂚𑂜𑂫𑄮𑄯𑍋𑍌𑎃𑎅𑎎𑎑𑏅𑏇𑏈𑒻𑒼𑒾𑖺𑖻𑤸𖄡-𖄨𖵨-𖵪𝅗𝅥-𝅘𝅥𝅲𝆹𝅥-𝆺𝅥𝅯丽-𪘀\\pMᄀ-ᇿোେெேెಿೆെേෙ]"

    // Expand precomposed characters to their full canonical decomposition
    // before reordering/composing marks. Hangul syllables decompose
    // algorithmically (L V [T]); other entries use bounded sorted-table
    // lookup. The expansion is bounded by the Unicode NFD expansion ceiling
    // so adversarial mark clusters stay linear.
    set _bm25_decompose_chars to to(value)
        set bm25_dc_out to []
        set bm25_dc_cache to collections.defaultdict(nothing)
        set bm25_dc_cache_size to 0
        set bm25_dc_i to 0
        set bm25_dc_n to length(value)
        while bm25_dc_i < bm25_dc_n
            set bm25_dc_ch to text.slice(value, bm25_dc_i, 1)
            set bm25_dc_cp to _bm25_char_codepoint(bm25_dc_ch)
            if bm25_dc_cp >= 44032 and bm25_dc_cp <= 55203 then
                // Algorithmic Hangul syllable decomposition: S = LV or LVT.
                set bm25_dc_sindex to bm25_dc_cp - 44032
                set bm25_dc_l to 4352 + math.floor(bm25_dc_sindex / 588)
                set bm25_dc_v to 4449 + math.floor((bm25_dc_sindex % 588) / 28)
                set bm25_dc_t to bm25_dc_sindex % 28
                append("bm25_dc_out", bytes.text([224 + math.floor(bm25_dc_l / 4096), 128 + math.floor(bm25_dc_l / 64) % 64, 128 + bm25_dc_l % 64]))
                append("bm25_dc_out", bytes.text([224 + math.floor(bm25_dc_v / 4096), 128 + math.floor(bm25_dc_v / 64) % 64, 128 + bm25_dc_v % 64]))
                if bm25_dc_t > 0 then
                    set bm25_dc_tcp to 4519 + bm25_dc_t
                    append("bm25_dc_out", bytes.text([224 + math.floor(bm25_dc_tcp / 4096), 128 + math.floor(bm25_dc_tcp / 64) % 64, 128 + bm25_dc_tcp % 64]))
                end
            else
                set bm25_dc_pos to collections.get(bm25_dc_cache, "k:" + bm25_dc_ch).value
                if bm25_dc_pos is nothing then
                    set bm25_dc_pos to _bm25_sorted_key_pos(_bm25_decomp_keys, bm25_dc_cp)
                    if bm25_dc_pos is nothing then
                        set bm25_dc_pos to -1
                    end
                    // Per-call memo (never module-global), bounded to 256
                    // entries per invocation so concurrent callers cannot race
                    // on shared cache state.
                    if bm25_dc_cache_size < 256 then
                        set bm25_dc_cache to collections.put(bm25_dc_cache, "k:" + bm25_dc_ch, bm25_dc_pos)
                        set bm25_dc_cache_size to bm25_dc_cache_size + 1
                    end
                end
                if bm25_dc_pos is -1 then
                    append("bm25_dc_out", bm25_dc_ch)
                else
                    set bm25_dc_part to text.slice(_bm25_decomp_values, bm25_dc_pos * BM25_DECOMP_SLOT_WIDTH, BM25_DECOMP_SLOT_WIDTH)
                    set bm25_dc_j to 0
                    while bm25_dc_j < BM25_DECOMP_SLOT_WIDTH
                        set bm25_dc_piece to text.slice(bm25_dc_part, bm25_dc_j, 1)
                        if bm25_dc_piece is not "\u0000" then
                            append("bm25_dc_out", bm25_dc_piece)
                        end
                        set bm25_dc_j to bm25_dc_j + 1
                    end
                end
            end
            if length(bm25_dc_out) > BM25_MAX_DECOMPOSED_CHARS then
                _bm25_fail("normalized text must contain at most " + to_text(BM25_MAX_DECOMPOSED_CHARS) + " characters")
            end
            set bm25_dc_i to bm25_dc_i + 1
        end
        give back text.join(bm25_dc_out, "")
    end

    set _bm25_canonical_compose to to(value)
        if not regex.is_match(value, BM25_CANONICAL_SPECIAL_PATTERN) then
            give back value
        end
        set bm25_cc_value to _bm25_decompose_chars(value)
        set bm25_cc_n to length(bm25_cc_value)
        if bm25_cc_n < 2 then
            give back bm25_cc_value
        end
        // Fast path: without any combining mark there is nothing to reorder or
        // compose, so avoid per-character regex probes for non-Latin scripts
        // and emoji-heavy corpora. But Hangul jamo and Indic two-part vowels
        // need composition even without \pM marks.
        set bm25_cc_has_mark to regex.is_match(bm25_cc_value, "\\pM")
        set bm25_cc_has_hangul to no
        if bm25_cc_has_mark is no then
            // quick check for Hangul jamo / Indic two-part vowel ranges by
            // attempting composition pass only when needed
            set bm25_cc_has_hangul to regex.is_match(bm25_cc_value, "[\u1100-\u11FF\u09C7\u09BE\u0B47\u0BC6\u0BC7\u0C46\u0CBF\u0CC6\u0D46\u0D47\u0DD9]")
        end
        if bm25_cc_has_mark is no and bm25_cc_has_hangul is no then
            give back bm25_cc_value
        end
        set bm25_cc_out to []
        set bm25_cc_i to 0
        while bm25_cc_i < bm25_cc_n
            set bm25_cc_ch to text.slice(bm25_cc_value, bm25_cc_i, 1)
            if _bm25_is_mark(bm25_cc_ch) then
                set bm25_cc_lead to []
                set bm25_cc_j to bm25_cc_i
                while bm25_cc_j < bm25_cc_n
                    set bm25_cc_next to text.slice(bm25_cc_value, bm25_cc_j, 1)
                    if not _bm25_is_mark(bm25_cc_next) then
                        break
                    end
                    append("bm25_cc_lead", bm25_cc_next)
                    set bm25_cc_j to bm25_cc_j + 1
                end
                for each bm25_cc_sorted_mark in _bm25_sort_marks(bm25_cc_lead)
                    append("bm25_cc_out", bm25_cc_sorted_mark)
                end
                set bm25_cc_i to bm25_cc_j
            else
                set bm25_cc_marks to []
                set bm25_cc_j to bm25_cc_i + 1
                while bm25_cc_j < bm25_cc_n
                    set bm25_cc_next to text.slice(bm25_cc_value, bm25_cc_j, 1)
                    if not _bm25_is_mark(bm25_cc_next) then
                        break
                    end
                    append("bm25_cc_marks", bm25_cc_next)
                    set bm25_cc_j to bm25_cc_j + 1
                end
                set bm25_cc_sorted to _bm25_sort_marks(bm25_cc_marks)
                set bm25_cc_base to bm25_cc_ch
                set bm25_cc_tail to []
                set bm25_cc_last_ccc to 0
                for each bm25_cc_mark in bm25_cc_sorted
                    set bm25_cc_mark_ccc to _bm25_mark_class(bm25_cc_mark)
                    if bm25_cc_mark_ccc is 0 then
                        // A class-0 mark is a delimiter/starter, not a
                        // composable marking character: flush the current
                        // starter cluster and begin a new one.
                        append("bm25_cc_out", bm25_cc_base)
                        for each bm25_cc_pending in bm25_cc_tail
                            append("bm25_cc_out", bm25_cc_pending)
                        end
                        set bm25_cc_base to bm25_cc_mark
                        set bm25_cc_tail to []
                        set bm25_cc_last_ccc to 0
                    else
                        // Unicode canonical blocking: a mark is blocked only
                        // when the previous non-zero combining class is >=
                        // this mark's class. A failed (non-composing) mark
                        // with a lower class must not block a later
                        // higher-class mark from composing with the starter.
                        set bm25_cc_blocked to no
                        if bm25_cc_last_ccc is not 0 and bm25_cc_last_ccc >= bm25_cc_mark_ccc then
                            set bm25_cc_blocked to yes
                        end
                        if not bm25_cc_blocked then
                            set bm25_cc_joined to _bm25_compose_latin(bm25_cc_base, bm25_cc_mark)
                            if bm25_cc_joined is not "" then
                                set bm25_cc_base to bm25_cc_joined
                                // A composed mark is absorbed into the starter,
                                // so it does not block a later mark with the
                                // same combining class (e.g. o + circumflex +
                                // acute must still compose to U+1ED1).
                                set bm25_cc_last_ccc to 0
                            else
                                append("bm25_cc_tail", bm25_cc_mark)
                                set bm25_cc_last_ccc to bm25_cc_mark_ccc
                            end
                        else
                            append("bm25_cc_tail", bm25_cc_mark)
                            set bm25_cc_last_ccc to bm25_cc_mark_ccc
                        end
                    end
                end
                append("bm25_cc_out", bm25_cc_base)
                for each bm25_cc_pending in bm25_cc_tail
                    append("bm25_cc_out", bm25_cc_pending)
                end
                set bm25_cc_i to bm25_cc_j
            end
        end
        set bm25_cc_joined to text.join(bm25_cc_out, "")
        // Indic two-part vowel composition (linear pass)
        if regex.is_match(bm25_cc_joined, "[\u09C7\u0B47\u0BC6\u0BC7\u0C46\u0CBF\u0CC6\u0CCA\u0D46\u0D47\u0DD9\u0DDC]") then
            set bm25_cc_parts to []
            set bm25_cc_k to 0
            set bm25_cc_m to length(bm25_cc_joined)
            while bm25_cc_k < bm25_cc_m
                set bm25_cc_cur to text.slice(bm25_cc_joined, bm25_cc_k, 1)
                if bm25_cc_k + 1 < bm25_cc_m then
                    set bm25_cc_next2 to text.slice(bm25_cc_joined, bm25_cc_k + 1, 1)
                    set bm25_cc_pair to _bm25_compose_indic_two_part(bm25_cc_cur, bm25_cc_next2)
                    if bm25_cc_pair is not "" then
                        append("bm25_cc_parts", bm25_cc_pair)
                        set bm25_cc_k to bm25_cc_k + 2
                    else
                        append("bm25_cc_parts", bm25_cc_cur)
                        set bm25_cc_k to bm25_cc_k + 1
                    end
                else
                    append("bm25_cc_parts", bm25_cc_cur)
                    set bm25_cc_k to bm25_cc_k + 1
                end
            end
            set bm25_cc_joined to text.join(bm25_cc_parts, "")
        end
        set bm25_cc_joined to _bm25_compose_hangul(bm25_cc_joined)
        give back bm25_cc_joined
    end

    // Explicit normalization policy: tokens are trimmed, compatibility-folded
    // (fullwidth ASCII, ideographic space, Latin ligatures), lowercased when
    // requested, then canonically composed for Latin base+mark sequences.
    // The same policy applies to queries, documents, lists and stopwords.
    set _bm25_normalize_token to to(raw, lower)
        set bm25_nt_value to text.trim(raw)
        if bm25_nt_value is "" then
            // A whitespace-only raw token still validates as UTF-8 before
            // returning the empty normalized token.
            if length(raw) > 0 then
                _bm25_validate_utf8(raw)
            end
            give back ""
        end
        // If trimming dropped edge characters, validate the entire raw token
        // so an invalid byte stripped at an edge cannot bypass validation.
        if length(bm25_nt_value) is not length(raw) then
            _bm25_validate_utf8(raw)
        end
        // UTF-8 is byte-length-preserving for ASCII; any non-ASCII character
        // expands to two or more bytes. Pure ASCII validates the byte list
        // already fetched for this length check. Non-ASCII tokens fall through
        // to compatibility folding, whose decoder validates UTF-8 in the same
        // pass instead of scanning the token twice.
        set bm25_nt_bytes to bytes.from_text(bm25_nt_value)
        if length(bm25_nt_bytes) is length(bm25_nt_value) then
            // Callers validate the complete input before normalization runs;
            // this path stays fast for large pure-ASCII list corpora.
            if lower then
                give back lowercase(bm25_nt_value)
            end
            give back bm25_nt_value
        end
        set bm25_nt_value to _bm25_compat_fold(bm25_nt_value)
        if lower then
            set bm25_nt_value to _bm25_lowercase_text(bm25_nt_value)
        end
        set bm25_nt_value to _bm25_canonical_compose(bm25_nt_value)
        // Compatibility folding can synthesize ASCII spaces from
        // characters such as U+3000. Re-trim after folding/lowercasing so
        // list tokens and text-tokenized input agree on token keys.
        give back text.trim(bm25_nt_value)
    end

    set _bm25_lowercase to to(options)
        set bm25_lc_values to _bm25_option_values(options, ["lowercase", "lower"])
        if length(bm25_lc_values) is 0 then
            give back yes
        end
        for each bm25_lc_value in bm25_lc_values
            _bm25_yes_no(bm25_lc_value, "lowercase")
        end
        give back bm25_lc_values[0]
    end

    set _bm25_keep_numbers to to(options)
        set bm25_kn_values to _bm25_option_values(options, ["keep_numbers", "keep_numeric"])
        if length(bm25_kn_values) is 0 then
            give back yes
        end
        for each bm25_kn_value in bm25_kn_values
            _bm25_yes_no(bm25_kn_value, "keep_numbers")
        end
        give back bm25_kn_values[0]
    end

    set _bm25_min_length to to(options)
        set bm25_ml_values to _bm25_option_values(options, ["min_length", "min_len"])
        if length(bm25_ml_values) is 0 then
            give back 1
        end
        for each bm25_ml_candidate in bm25_ml_values
            if bm25_ml_candidate is yes then
                _bm25_fail("min_length must be a whole number")
            end
            if bm25_ml_candidate is no then
                _bm25_fail("min_length must be a whole number")
            end
            if not _bm25_is_finite(bm25_ml_candidate) then
                _bm25_fail("min_length must be a whole number")
            end
            if bm25_ml_candidate % 1 is not 0 then
                _bm25_fail("min_length must be a whole number")
            end
            if bm25_ml_candidate < 0 then
                _bm25_fail("min_length must not be negative")
            end
            if bm25_ml_candidate > BM25_MAX_COUNT then
                _bm25_fail("min_length must be at most " + to_text(BM25_MAX_COUNT))
            end
        end
        give back bm25_ml_values[0]
    end

    set _bm25_stopwords_from to to(bm25_sw_raw, lower)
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
        // Validate every raw stopword entry before any join so a list of many
        // large (or non-text) entries cannot force an unbounded aggregate
        // string allocation ahead of the per-entry budgets below.
        set bm25_sw_pre_chars to 0
        for each bm25_sw_pre_item in bm25_sw_raw
            if not is_text(bm25_sw_pre_item) then
                _bm25_fail("stopwords must be text or a list of text")
            end
            _bm25_guard_token_chars(bm25_sw_pre_item, "stopwords")
            set bm25_sw_pre_chars to bm25_sw_pre_chars + length(bm25_sw_pre_item)
            if bm25_sw_pre_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            _bm25_validate_utf8(bm25_sw_pre_item)
        end
        set bm25_sw_out to []
        set bm25_sw_chars to 0
        set bm25_sw_raw_chars to 0
        set bm25_sw_norm_chars to 0
        for each bm25_sw_item in bm25_sw_raw
            if not is_text(bm25_sw_item) then
                _bm25_fail("stopwords must be text or a list of text")
            end
            _bm25_guard_token_chars(bm25_sw_item, "stopwords")
            set bm25_sw_raw_chars to bm25_sw_raw_chars + length(bm25_sw_item)
            if bm25_sw_raw_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            set bm25_sw_norm_chars to bm25_sw_norm_chars + _bm25_normalize_token_work(bm25_sw_item)
            _bm25_guard_normalize_work(bm25_sw_norm_chars)
            set bm25_sw_word to _bm25_normalize_token(bm25_sw_item, lower)
            _bm25_guard_token_chars(bm25_sw_word, "stopwords")
            set bm25_sw_chars to bm25_sw_chars + length(bm25_sw_word)
            if bm25_sw_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            if bm25_sw_word is not "" then
                set bm25_sw_has_content to regex.is_match(bm25_sw_word, ASCII_ALNUM_PATTERN)
                if bm25_sw_has_content is no then
                    set bm25_sw_has_content to _bm25_has_content(bm25_sw_word)
                end
                if bm25_sw_has_content then
                    append("bm25_sw_out", bm25_sw_word)
                end
            end
        end
        give back bm25_sw_out
    end

    set _bm25_stopwords to to(options, lower)
        set bm25_sw_candidates to []
        if is_record(options) then
            set bm25_sw_option_keys to keys(options)
            for each bm25_sw_name in ["stopwords", "stop_words", "stop"]
                if bm25_sw_name is in bm25_sw_option_keys then
                    set bm25_sw_candidate to collections.field(options, bm25_sw_name)
                    if bm25_sw_candidate is nothing then
                        _bm25_fail("stopwords must be text or a list of text")
                    end
                    append("bm25_sw_candidates", bm25_sw_candidate)
                end
            end
        end
        if length(bm25_sw_candidates) is 0 then
            give back []
        end
        // Validate every present alias fully before selecting the canonical one.
        set bm25_sw_selected to nothing
        set bm25_sw_first to yes
        for each bm25_sw_value in bm25_sw_candidates
            set bm25_sw_parsed to _bm25_stopwords_from(bm25_sw_value, lower)
            if bm25_sw_first then
                set bm25_sw_selected to bm25_sw_parsed
                set bm25_sw_first to no
            end
        end
        give back bm25_sw_selected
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
            _bm25_validate_utf8(value)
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
            // Validate every raw list token before trimming or normalization.
            set bm25_rt_raw_chars to 0
            for each bm25_rt_item in value
                if not is_text(bm25_rt_item) then
                    _bm25_fail(label + " must be text or a list of text tokens")
                end
                _bm25_guard_token_chars(bm25_rt_item, label + " token")
                _bm25_validate_utf8(bm25_rt_item)
                set bm25_rt_raw_chars to bm25_rt_raw_chars + length(bm25_rt_item)
                if bm25_rt_raw_chars > BM25_MAX_INPUT_CHARS then
                    _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
            end
            set bm25_rt_out to []
            set bm25_rt_chars to 0
            for each bm25_rt_item in value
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

    // Bounded stable bottom-up byte-order merge sort. No host `sort` is ever
    // called on attacker-controlled keys. Each real key comparison is charged
    // (1 + min byte length) before it executes and the sort fails closed the
    // moment the budget would be exceeded, so adversarial shared-prefix lists
    // cannot force superlinear byte scanning ahead of budget enforcement.
    set _bm25_sort_values_budgeted to to(values, label, budget)
        set bm25_svb_n to length(values)
        set bm25_svb_limit to BM25_MAX_COMPARE_CHARS
        if budget is not nothing then
            set bm25_svb_limit to budget
        end
        if bm25_svb_n < 2 then
            give back values
        end
        set bm25_svb_src to []
        for each bm25_svb_value in values
            set bm25_svb_key to bytes.from_text(bm25_svb_value)
            append("bm25_svb_src", {
                text: bm25_svb_value,
                key: bm25_svb_key,
                key_len: length(bm25_svb_key)
            })
        end
        set bm25_svb_used to 0
        set bm25_svb_width to 1
        while bm25_svb_width < bm25_svb_n
            set bm25_svb_dst to []
            set bm25_svb_start to 0
            while bm25_svb_start < bm25_svb_n
                set bm25_svb_mid to bm25_svb_start + bm25_svb_width
                if bm25_svb_mid > bm25_svb_n then
                    set bm25_svb_mid to bm25_svb_n
                end
                set bm25_svb_end to bm25_svb_mid + bm25_svb_width
                if bm25_svb_end > bm25_svb_n then
                    set bm25_svb_end to bm25_svb_n
                end
                set bm25_svb_i to bm25_svb_start
                set bm25_svb_j to bm25_svb_mid
                while bm25_svb_i < bm25_svb_mid and bm25_svb_j < bm25_svb_end
                    set bm25_svb_left to bm25_svb_src[bm25_svb_i]
                    set bm25_svb_right to bm25_svb_src[bm25_svb_j]
                    set bm25_svb_min to bm25_svb_left.key_len
                    if bm25_svb_right.key_len < bm25_svb_min then
                        set bm25_svb_min to bm25_svb_right.key_len
                    end
                    set bm25_svb_used to bm25_svb_used + 1 + bm25_svb_min
                    if bm25_svb_used > bm25_svb_limit then
                        _bm25_fail(label + " requires more than " + to_text(bm25_svb_limit) + " byte comparisons")
                    end
                    if _bm25_compare_bytes(bm25_svb_left.key, bm25_svb_right.key) <= 0 then
                        append("bm25_svb_dst", bm25_svb_left)
                        set bm25_svb_i to bm25_svb_i + 1
                    else
                        append("bm25_svb_dst", bm25_svb_right)
                        set bm25_svb_j to bm25_svb_j + 1
                    end
                end
                while bm25_svb_i < bm25_svb_mid
                    append("bm25_svb_dst", bm25_svb_src[bm25_svb_i])
                    set bm25_svb_i to bm25_svb_i + 1
                end
                while bm25_svb_j < bm25_svb_end
                    append("bm25_svb_dst", bm25_svb_src[bm25_svb_j])
                    set bm25_svb_j to bm25_svb_j + 1
                end
                set bm25_svb_start to bm25_svb_end
            end
            set bm25_svb_src to bm25_svb_dst
            set bm25_svb_width to bm25_svb_width * 2
        end
        set bm25_svb_out to []
        for each bm25_svb_item in bm25_svb_src
            append("bm25_svb_out", bm25_svb_item.text)
        end
        give back bm25_svb_out
    end

    set _bm25_sorted_unique to to(values)
        set bm25_su_sorted to _bm25_sort_values_budgeted(values, "stopword sorting", nothing)
        // Linear dedup compares adjacent equal-prefix strings; charge the
        // observed byte lengths so equality scans stay inside the same budget.
        set bm25_su_checks to 0
        set bm25_su_out to []
        for each bm25_su_item in bm25_su_sorted
            set bm25_su_len to length(bm25_su_out)
            if bm25_su_len is 0 then
                append("bm25_su_out", bm25_su_item)
            else
                set bm25_su_prev to bm25_su_out[bm25_su_len - 1]
                set bm25_su_a_len to length(bytes.from_text(bm25_su_prev))
                set bm25_su_b_len to length(bytes.from_text(bm25_su_item))
                set bm25_su_min to bm25_su_a_len
                if bm25_su_b_len < bm25_su_min then
                    set bm25_su_min to bm25_su_b_len
                end
                set bm25_su_checks to bm25_su_checks + 1 + bm25_su_min
                if bm25_su_checks > BM25_MAX_COMPARE_CHARS then
                    _bm25_fail("stopword sorting requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
                end
                if bm25_su_prev is not bm25_su_item then
                    append("bm25_su_out", bm25_su_item)
                end
            end
        end
        give back bm25_su_out
    end

    set _bm25_stop_lookup_cost to to(count)
        if count <= 0 then
            give back 0
        end
        set bm25_slc_cost to 1
        set bm25_slc_span to count
        while bm25_slc_span > 1
            set bm25_slc_span to math.floor((bm25_slc_span + 1) / 2)
            set bm25_slc_cost to bm25_slc_cost + 1
        end
        give back bm25_slc_cost
    end

    // Per-lookup character cost: the binary search charges one comparison per
    // probe, each scanning min(token, stopword) bytes, plus the two endpoint
    // equality checks and two sorted-range comparisons that precede it.
    set _bm25_stop_token_work to to(prepared, token_len)
        if prepared.stop_count is 0 then
            give back 0
        end
        set bm25_stw_len to token_len
        if prepared.stop_max_len < bm25_stw_len then
            set bm25_stw_len to prepared.stop_max_len
        end
        give back (prepared.stop_cost + 4) * (1 + bm25_stw_len)
    end

    // UTF-8 byte bound for normalized comparison budgets: at most 3 normalized
    // code points per raw code point, each at most 4 bytes.
    set _bm25_normalized_byte_bound to to(raw_len)
        give back raw_len * 12
    end

    // Charge normalization work before tokens are accepted: pure ASCII skips
    // the Unicode table paths and costs the base per-character rate; non-ASCII
    // text also pays for bounded sorted-table binary-search probes and mark
    // handling. Empty tokens skip normalization entirely in list corpus paths,
    // so they cost zero. Each token is charged individually so callers can
    // enforce the budget incrementally.
    set _bm25_normalize_token_work to to(token)
        set bm25_ntw_len to length(token)
        if bm25_ntw_len is 0 then
            give back 0
        end
        set bm25_ntw_work to bm25_ntw_len * BM25_NORMALIZE_OPS_PER_CHAR
        if regex.is_match(token, NON_ASCII_PATTERN) then
            // Table probes for each raw non-ASCII character. Tokens that
            // actually enter canonical decomposition/mark handling (the same
            // precheck used by _bm25_canonical_compose) additionally pay
            // explicitly for the worst-case four-code-point NFD expansion and
            // per-expanded-character mark sorting/composition work. Plain
            // non-Latin characters that skip that path keep the lighter rate.
            set bm25_ntw_work to bm25_ntw_work + bm25_ntw_len * BM25_NORMALIZE_TABLE_OPS_PER_CHAR
            if regex.is_match(token, BM25_CANONICAL_SPECIAL_PATTERN) then
                set bm25_ntw_work to bm25_ntw_work + bm25_ntw_len * BM25_MAX_NFD_EXPANSION * BM25_NORMALIZE_EXPANDED_OPS_PER_CHAR
                set bm25_ntw_work to bm25_ntw_work + bm25_ntw_len * BM25_MARK_SORT_OPS_PER_CHAR
            end
        end
        give back bm25_ntw_work
    end

    set _bm25_normalize_work to to(raw)
        set bm25_nw_total to 0
        for each bm25_nw_token in raw
            set bm25_nw_total to bm25_nw_total + _bm25_normalize_token_work(bm25_nw_token)
        end
        give back bm25_nw_total
    end

    set _bm25_guard_normalize_work to to(work)
        if work > BM25_MAX_NORMALIZE_CHARS then
            _bm25_fail("text normalization requires more than " + to_text(BM25_MAX_NORMALIZE_CHARS) + " character operations")
        end
        give back nothing
    end

    set _bm25_stop_work to to(raw, prepared)
        if prepared.stop_count is 0 then
            give back 0
        end
        set bm25_swk_total to 0
        for each bm25_swk_token in raw
            set bm25_swk_total to bm25_swk_total + _bm25_stop_token_work(prepared, _bm25_normalized_byte_bound(length(bm25_swk_token)))
        end
        give back bm25_swk_total
    end

    // Enforce stopword filtering budgets incrementally so an adversarial
    // document cannot perform up to a full document of extra comparisons
    // before the end-of-document check rejects it.
    set _bm25_guard_stop_budget to to(checks, chars, cost)
        if checks * cost > BM25_MAX_WORK_CELLS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_WORK_CELLS) + " comparisons")
        end
        if chars > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
        end
        give back nothing
    end

    set _bm25_prepare to to(options)
        set bm25_p_opts to _bm25_options(options)
        set bm25_p_lower to _bm25_lowercase(bm25_p_opts)
        set bm25_p_min to _bm25_min_length(bm25_p_opts)
        set bm25_p_numbers to _bm25_keep_numbers(bm25_p_opts)
        set bm25_p_stopwords to _bm25_sorted_unique(_bm25_stopwords(bm25_p_opts, bm25_p_lower))
        set bm25_p_stop_bytes to []
        for each bm25_p_stopword in bm25_p_stopwords
            // Explicit empty guard: byte-range probes index [0] below, so the
            // prepared stopword set must never contain an empty string.
            if bm25_p_stopword is "" then
                _bm25_fail("stopwords must not contain empty terms")
            end
            set bm25_p_stop_bytes_item to bytes.from_text(bm25_p_stopword)
            if length(bm25_p_stop_bytes_item) is 0 then
                _bm25_fail("stopwords must not contain empty terms")
            end
            append("bm25_p_stop_bytes", bm25_p_stop_bytes_item)
        end
        set bm25_p_stop_min_first to 0
        set bm25_p_stop_max_first to 0
        set bm25_p_stop_max_len to 0
        if length(bm25_p_stop_bytes) > 0 then
            if length(bm25_p_stop_bytes[0]) is 0 then
                _bm25_fail("stopwords must not contain empty terms")
            end
            if length(bm25_p_stop_bytes[length(bm25_p_stop_bytes) - 1]) is 0 then
                _bm25_fail("stopwords must not contain empty terms")
            end
            set bm25_p_stop_min_first to bm25_p_stop_bytes[0][0]
            set bm25_p_stop_max_first to bm25_p_stop_bytes[length(bm25_p_stop_bytes) - 1][0]
        end
        for each bm25_p_stopword_len in bm25_p_stop_bytes
            set bm25_p_stop_len to length(bm25_p_stopword_len)
            if bm25_p_stop_len > bm25_p_stop_max_len then
                set bm25_p_stop_max_len to bm25_p_stop_len
            end
        end
        give back {
            options: bm25_p_opts,
            lower: bm25_p_lower,
            min_length: bm25_p_min,
            keep_numbers: bm25_p_numbers,
            stopwords: bm25_p_stopwords,
            stop_bytes: bm25_p_stop_bytes,
            stop_min_first: bm25_p_stop_min_first,
            stop_max_first: bm25_p_stop_max_first,
            stop_count: length(bm25_p_stopwords),
            stop_cost: _bm25_stop_lookup_cost(length(bm25_p_stopwords)),
            stop_max_len: bm25_p_stop_max_len
        }
    end

    set _bm25_compare_bytes to to(a, b)
        set bm25_cb_a_len to length(a)
        set bm25_cb_b_len to length(b)
        set bm25_cb_limit to bm25_cb_a_len
        if bm25_cb_b_len < bm25_cb_limit then
            set bm25_cb_limit to bm25_cb_b_len
        end
        set bm25_cb_index to 0
        while bm25_cb_index < bm25_cb_limit
            set bm25_cb_a_byte to a[bm25_cb_index]
            set bm25_cb_b_byte to b[bm25_cb_index]
            if bm25_cb_a_byte < bm25_cb_b_byte then
                give back -1
            end
            if bm25_cb_a_byte > bm25_cb_b_byte then
                give back 1
            end
            set bm25_cb_index to bm25_cb_index + 1
        end
        if bm25_cb_a_len < bm25_cb_b_len then
            give back -1
        end
        if bm25_cb_a_len > bm25_cb_b_len then
            give back 1
        end
        give back 0
    end

    // Bounded O(log n) membership check over sorted unique stopwords using a
    // comparator/lexicographic byte search with no per-probe allocations.
    // Sorted-range early exits keep out-of-range tokens cheap.
    set _bm25_sorted_contains to to(values, value_bytes, target, target_bytes)
        set bm25_sc_hi to length(values)
        if bm25_sc_hi is 0 then
            give back no
        end
        if length(target_bytes) is 0 then
            give back no
        end
        if target is values[0] then
            give back yes
        end
        if target is values[bm25_sc_hi - 1] then
            give back yes
        end
        if _bm25_compare_bytes(target_bytes, value_bytes[0]) < 0 then
            give back no
        end
        if _bm25_compare_bytes(value_bytes[bm25_sc_hi - 1], target_bytes) < 0 then
            give back no
        end
        set bm25_sc_lo to 0
        while bm25_sc_lo < bm25_sc_hi
            set bm25_sc_mid to math.floor((bm25_sc_lo + bm25_sc_hi) / 2)
            set bm25_sc_cmp to _bm25_compare_bytes(target_bytes, value_bytes[bm25_sc_mid])
            if bm25_sc_cmp is 0 then
                give back yes
            end
            if bm25_sc_cmp < 0 then
                set bm25_sc_hi to bm25_sc_mid
            else
                set bm25_sc_lo to bm25_sc_mid + 1
            end
        end
        give back no
    end

    set _bm25_is_stopword to to(prepared, token)
        if prepared.stop_count is 0 then
            give back no
        end
        // Explicit empty guard before the first-byte range probe below.
        if token is "" then
            give back no
        end
        set bm25_is_bytes to bytes.from_text(token)
        if length(bm25_is_bytes) is 0 then
            give back no
        end
        // O(1) first-byte range exit rejects most non-stopwords before the
        // comparator search without allocating per-probe lists.
        if bm25_is_bytes[0] < prepared.stop_min_first then
            give back no
        end
        if bm25_is_bytes[0] > prepared.stop_max_first then
            give back no
        end
        give back _bm25_sorted_contains(prepared.stopwords, prepared.stop_bytes, token, bm25_is_bytes)
    end

    // Prefix memo-map keys so attacker-controlled token text can never collide
    // with host collection/prototype property names (for example __proto__ or
    // constructor) in runtimes implementing maps as prototype-backed objects.
    set _bm25_cache_key to to(value)
        give back "k:" + value
    end

    set _bm25_terms_from_raw to to(raw, prepared)
        set bm25_tp_out to []
        set bm25_tp_cache to collections.defaultdict(no)
        set bm25_tp_cache_size to 0
        set bm25_tp_last_raw to nothing
        set bm25_tp_last_result to nothing
        for each bm25_tp_item in raw
            _bm25_guard_token_chars(bm25_tp_item, "text token")
            if bm25_tp_item is bm25_tp_last_raw then
                set bm25_tp_cached_result to bm25_tp_last_result
            else
                set bm25_tp_found to collections.get(bm25_tp_cache, _bm25_cache_key(bm25_tp_item))
                if bm25_tp_found.value is not no then
                    set bm25_tp_cached_result to bm25_tp_found.value
                else
                    set bm25_tp_token to _bm25_normalize_token(bm25_tp_item, prepared.lower)
                    set bm25_tp_keep to no
                    if bm25_tp_token is not "" then
                        _bm25_guard_token_chars(bm25_tp_token, "text token")
                        if length(bm25_tp_token) >= prepared.min_length then
                            set bm25_tp_has_content to regex.is_match(bm25_tp_token, ASCII_ALNUM_PATTERN)
                            if bm25_tp_has_content is no then
                                set bm25_tp_has_content to _bm25_has_content(bm25_tp_token)
                            end
                            if bm25_tp_has_content then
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
                                    if _bm25_is_stopword(prepared, bm25_tp_token) then
                                        set bm25_tp_keep to no
                                    end
                                end
                            end
                        end
                    end
                    set bm25_tp_cached_result to {clean: bm25_tp_token, keep: bm25_tp_keep}
                    if bm25_tp_cache_size < 4096 then
                        set bm25_tp_cache to collections.put(bm25_tp_cache, _bm25_cache_key(bm25_tp_item), bm25_tp_cached_result)
                        set bm25_tp_cache_size to bm25_tp_cache_size + 1
                    end
                end
                set bm25_tp_last_raw to bm25_tp_item
                set bm25_tp_last_result to bm25_tp_cached_result
            end
            if bm25_tp_cached_result.keep then
                append("bm25_tp_out", bm25_tp_cached_result.clean)
            end
        end
        give back bm25_tp_out
    end

    set _bm25_terms_prepared to to(value, prepared)
        set bm25_tprep_raw to _bm25_raw_terms(value, "text")
        set bm25_tprep_norm to 0
        for each bm25_tprep_token in bm25_tprep_raw
            set bm25_tprep_len to length(bm25_tprep_token)
            if bm25_tprep_len > 0 then
                set bm25_tprep_norm to bm25_tprep_norm + _bm25_normalize_token_work(bm25_tprep_token)
                if bm25_tprep_norm > BM25_MAX_NORMALIZE_CHARS then
                    _bm25_fail("text normalization requires more than " + to_text(BM25_MAX_NORMALIZE_CHARS) + " character operations")
                end
            end
        end
        if length(bm25_tprep_raw) * prepared.stop_cost > BM25_MAX_WORK_CELLS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_WORK_CELLS) + " comparisons")
        end
        if _bm25_stop_work(bm25_tprep_raw, prepared) > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
        end
        give back _bm25_terms_from_raw(bm25_tprep_raw, prepared)
    end

    set _bm25_terms to to(value, options)
        give back _bm25_terms_prepared(value, _bm25_prepare(options))
    end

    // Order-preserving deduplication backed by a hash map: membership is O(1)
    // per token (plus its length) instead of an O(n) list scan, so large
    // repeated queries cannot force quadratic string comparisons.
    set _bm25_unique to to(values)
        set bm25_u_out to []
        set bm25_u_seen to collections.defaultdict(no)
        for each bm25_u_item in values
            set bm25_u_flag to collections.get(bm25_u_seen, _bm25_cache_key(bm25_u_item))
            if bm25_u_flag.value is no then
                set bm25_u_seen to collections.put(bm25_u_seen, _bm25_cache_key(bm25_u_item), yes)
                append("bm25_u_out", bm25_u_item)
            end
        end
        give back bm25_u_out
    end

    set _bm25_tf_entries to to(terms)
        // Count terms with keyed maps, then byte-order sort only the distinct
        // terms under the exact per-comparison budget. first records the first
        // appearance position so the final list stays in first-appearance order.
        set bm25_te_counts to collections.defaultdict(0)
        set bm25_te_firsts to collections.defaultdict(nothing)
        set bm25_te_unique to []
        set bm25_te_index to 0
        for each bm25_te_term in terms
            set bm25_te_key to _bm25_cache_key(bm25_te_term)
            set bm25_te_found to collections.get(bm25_te_counts, bm25_te_key)
            if bm25_te_found.value is 0 then
                append("bm25_te_unique", bm25_te_term)
                set bm25_te_firsts to collections.put(bm25_te_firsts, bm25_te_key, bm25_te_index)
                set bm25_te_counts to collections.put(bm25_te_counts, bm25_te_key, 1)
            else
                set bm25_te_counts to collections.put(bm25_te_counts, bm25_te_key, bm25_te_found.value + 1)
            end
            set bm25_te_index to bm25_te_index + 1
        end
        set bm25_te_sorted to _bm25_sort_values_budgeted(bm25_te_unique, "term frequency sorting", nothing)
        set bm25_te_groups to []
        for each bm25_te_term in bm25_te_sorted
            set bm25_te_key to _bm25_cache_key(bm25_te_term)
            append("bm25_te_groups", {
                term: bm25_te_term,
                count: collections.get(bm25_te_counts, bm25_te_key).value,
                first: collections.get(bm25_te_firsts, bm25_te_key).value
            })
        end
        give back sort(bm25_te_groups, "first")
    end

    set _bm25_documents to to(corpus, prepared)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        if length(corpus) > BM25_MAX_DOCUMENTS then
            _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_DOCUMENTS) + " documents")
        end
        // Bounded type preflight: validate nested token types (and per-document
        // token caps) before any earlier document's character/normalization
        // budgets can fail, while capping how many nested tokens this pass may
        // visit. Once the aggregate raw-token ceiling is crossed the pass stops
        // descending into token lists and reports the raw-token budget error.
        set bm25_d_type_raw to 0
        set bm25_d_type_over to no
        for each bm25_d_pre_item in corpus
            if is_list(bm25_d_pre_item) then
                if length(bm25_d_pre_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                if bm25_d_type_over is no then
                    for each bm25_d_pre_token in bm25_d_pre_item
                        if not is_text(bm25_d_pre_token) then
                            _bm25_fail("corpus must be a list of documents")
                        end
                        if bm25_d_type_over is no then
                            set bm25_d_type_raw to bm25_d_type_raw + 1
                            if bm25_d_type_raw > BM25_MAX_CORPUS_RAW_TOKENS then
                                set bm25_d_type_over to yes
                            end
                        end
                    end
                end
            else if not is_text(bm25_d_pre_item) then
                _bm25_fail("corpus must be a list of documents")
            end
        end
        if bm25_d_type_over then
            _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
        end
        set bm25_d_pre_raw to 0
        set bm25_d_pre_chars to 0
        set bm25_d_pre_norm_ops to 0
        for each bm25_d_pre_item in corpus
            if is_list(bm25_d_pre_item) then
                if length(bm25_d_pre_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                set bm25_d_pre_doc_chars to 0
                // Enforce type, token/raw/document/corpus character,
                // normalization, and containment budgets before any UTF-8
                // scan or byte-list allocation on untrusted list tokens.
                for each bm25_d_pre_token in bm25_d_pre_item
                    if not is_text(bm25_d_pre_token) then
                        _bm25_fail("corpus must be a list of documents")
                    end
                    set bm25_d_pre_token_len to length(bm25_d_pre_token)
                    if bm25_d_pre_token_len > BM25_MAX_TOKEN_CHARS then
                        _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                    end
                    set bm25_d_pre_raw to bm25_d_pre_raw + 1
                    if bm25_d_pre_raw > BM25_MAX_CORPUS_RAW_TOKENS then
                        _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                    end
                    // Validate UTF-8 before any regex/normalization-budget
                    // probe so malformed bytes never reach the host regex
                    // engine or normalization work first.
                    _bm25_validate_utf8(bm25_d_pre_token)
                    if bm25_d_pre_token_len > 0 then
                        set bm25_d_pre_norm_ops to bm25_d_pre_norm_ops + _bm25_normalize_token_work(bm25_d_pre_token)
                    end
                    set bm25_d_pre_doc_chars to bm25_d_pre_doc_chars + bm25_d_pre_token_len
                    set bm25_d_pre_chars to bm25_d_pre_chars + bm25_d_pre_token_len
                    if bm25_d_pre_doc_chars > BM25_MAX_INPUT_CHARS then
                        // Oversized documents fail normalization first when
                        // both budgets trip on the same token.
                        _bm25_guard_normalize_work(bm25_d_pre_norm_ops)
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                    end
                    if bm25_d_pre_chars > BM25_MAX_CORPUS_CHARS then
                        _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                    end
                    _bm25_guard_normalize_work(bm25_d_pre_norm_ops)
                end
            else if not is_text(bm25_d_pre_item) then
                _bm25_fail("corpus must be a list of documents")
            end
        end
        set bm25_d_out to []
        set bm25_d_total to 0
        set bm25_d_raw_total to 0
        set bm25_d_chars to 0
        set bm25_d_stop_checks to 0
        set bm25_d_stop_chars to 0
        set bm25_d_norm_chars to 0
        // Per-call memo for repeated list tokens: normalization and filtering
        // depend only on the raw token and the prepared options, so repeated
        // tokens can reuse the exact prior result. Bounded so unique-token
        // corpora do not retain an unbounded record cache.
        set bm25_d_cache to collections.defaultdict(no)
        set bm25_d_cache_size to 0
        set bm25_d_last_raw to nothing
        set bm25_d_last_result to nothing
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
                    _bm25_validate_utf8(bm25_d_item)
                    _bm25_guard_text_token_count(bm25_d_item, "corpus document")
                    set bm25_d_raw to _bm25_nonempty_tokens(regex.split(bm25_d_item, SPLIT_PATTERN))
                    if length(bm25_d_raw) > BM25_MAX_TOKENS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                    end
                    set bm25_d_norm_chars to bm25_d_norm_chars + _bm25_normalize_work(bm25_d_raw)
                    _bm25_guard_normalize_work(bm25_d_norm_chars)
                    if prepared.stop_count > 0 then
                        set bm25_d_stop_checks to bm25_d_stop_checks + length(bm25_d_raw)
                        set bm25_d_stop_chars to bm25_d_stop_chars + _bm25_stop_work(bm25_d_raw, prepared)
                        _bm25_guard_stop_budget(bm25_d_stop_checks, bm25_d_stop_chars, prepared.stop_cost)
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
                    set bm25_d_token_raw_len to length(bm25_d_token)
                    if bm25_d_token_raw_len > BM25_MAX_TOKEN_CHARS then
                        _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                    end
                    // Validate UTF-8 before any normalization/regex work on list tokens.
                    _bm25_validate_utf8(bm25_d_token)
                    // Guard normalization work incrementally before the token
                    // is normalized, matching the incremental stopword budget.
                    // Empty tokens skip normalization entirely and cost zero.
                    if bm25_d_token_raw_len > 0 then
                        set bm25_d_norm_chars to bm25_d_norm_chars + _bm25_normalize_token_work(bm25_d_token)
                        if bm25_d_norm_chars > BM25_MAX_NORMALIZE_CHARS then
                            _bm25_fail("text normalization requires more than " + to_text(BM25_MAX_NORMALIZE_CHARS) + " character operations")
                        end
                    end
                    set bm25_d_item_chars to bm25_d_item_chars + bm25_d_token_raw_len
                    if bm25_d_item_chars > BM25_MAX_INPUT_CHARS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                    end
                    if prepared.stop_count > 0 then
                        set bm25_d_stop_checks to bm25_d_stop_checks + 1
                        set bm25_d_stop_bound to bm25_d_token_raw_len * 12
                        if prepared.stop_max_len < bm25_d_stop_bound then
                            set bm25_d_stop_bound to prepared.stop_max_len
                        end
                        set bm25_d_stop_chars to bm25_d_stop_chars + (prepared.stop_cost + 4) * (1 + bm25_d_stop_bound)
                        if bm25_d_stop_checks * prepared.stop_cost > BM25_MAX_WORK_CELLS then
                            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_WORK_CELLS) + " comparisons")
                        end
                        if bm25_d_stop_chars > BM25_MAX_COMPARE_CHARS then
                            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
                        end
                    end
                    // An empty raw token is valid UTF-8 and can never yield a
                    // kept term; skip normalization calls so large empty-token
                    // documents stay linear without per-token allocation.
                    if bm25_d_token_raw_len > 0 then
                        set bm25_d_cached_result to nothing
                        if bm25_d_token is bm25_d_last_raw then
                            set bm25_d_cached_result to bm25_d_last_result
                        else
                            set bm25_d_cached_found to collections.get(bm25_d_cache, _bm25_cache_key(bm25_d_token))
                            if bm25_d_cached_found.value is not no then
                                set bm25_d_cached_result to bm25_d_cached_found.value
                            else
                                set bm25_d_token_clean to _bm25_normalize_token(bm25_d_token, prepared.lower)
                                set bm25_d_token_len to length(bm25_d_token_clean)
                                if bm25_d_token_len > BM25_MAX_TOKEN_CHARS then
                                    _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                                end
                                set bm25_d_keep to no
                                if bm25_d_token_len > 0 then
                                    if bm25_d_token_len >= prepared.min_length then
                                        set bm25_d_has_content to regex.is_match(bm25_d_token_clean, ASCII_ALNUM_PATTERN)
                                        if bm25_d_has_content is no then
                                            set bm25_d_has_content to _bm25_has_content(bm25_d_token_clean)
                                        end
                                        if bm25_d_has_content then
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
                                                if _bm25_is_stopword(prepared, bm25_d_token_clean) then
                                                    set bm25_d_keep to no
                                                end
                                            end
                                        end
                                    end
                                end
                                set bm25_d_cached_result to {clean: bm25_d_token_clean, keep: bm25_d_keep}
                                if bm25_d_cache_size < 4096 then
                                    set bm25_d_cache to collections.put(bm25_d_cache, _bm25_cache_key(bm25_d_token), bm25_d_cached_result)
                                    set bm25_d_cache_size to bm25_d_cache_size + 1
                                end
                            end
                            set bm25_d_last_raw to bm25_d_token
                            set bm25_d_last_result to bm25_d_cached_result
                        end
                        if bm25_d_cached_result.keep then
                            append("bm25_d_terms", bm25_d_cached_result.clean)
                        end
                    end
                end
                // Every raw list token was UTF-8 validated up front in the
                // preflight pass, before any trim/normalize/regex work.
                _bm25_guard_normalize_work(bm25_d_norm_chars)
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
            _bm25_guard_stop_budget(bm25_d_stop_checks, bm25_d_stop_chars, prepared.stop_cost)
            append("bm25_d_out", bm25_d_terms)
        end
        give back bm25_d_out
    end

    set _bm25_raw_token_count to to(value)
        _bm25_validate_utf8(value)
        set bm25_rtc_norm to text.trim(regex.replace(value, SPLIT_PATTERN, " "))
        if bm25_rtc_norm is "" then
            give back 0
        end
        give back text.count(bm25_rtc_norm, " ") + 1
    end

    set _bm25_query_unique to to(query, prepared)
        // Enforce the query token cap before normalization/tokenization so an
        // over-cap list or text query cannot force up to BM25_MAX_TOKENS
        // normalizations, stopword scans, or deduplication work first.
        if is_list(query) then
            if length(query) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        else if is_text(query) then
            _bm25_guard_chars(query, "query")
            if _bm25_raw_token_count(query) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        end
        set bm25_qu_terms to _bm25_terms_prepared(query, prepared)
        if length(bm25_qu_terms) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        set bm25_qu_chars to 0
        for each bm25_qu_term in bm25_qu_terms
            set bm25_qu_chars to bm25_qu_chars + length(bytes.from_text(bm25_qu_term))
        end
        if bm25_qu_chars * 2 > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("query requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
        end
        set bm25_qu_unique to _bm25_unique(bm25_qu_terms)
        if length(bm25_qu_unique) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        give back bm25_qu_unique
    end

    set _bm25_guard_work to to(unique_terms, documents, extra_terms, prepared, scan_passes)
        set bm25_gw_doc_count to length(documents)
        set bm25_gw_corpus_tokens to 0
        set bm25_gw_doc_max to 0
        set bm25_gw_term_count to length(unique_terms)
        // Byte lengths are only consulted by the character-comparison budget
        // when the query has terms. For an empty query, the work-cell budget
        // only needs the corpus token count (plus stopword cost), which avoids
        // per-token UTF-8 allocations on large corpora.
        if bm25_gw_term_count is 0 and prepared.stop_cost is 0 then
            give back nothing
        end
        for each bm25_gw_doc in documents
            for each bm25_gw_tok in bm25_gw_doc
                set bm25_gw_corpus_tokens to bm25_gw_corpus_tokens + 1
                if bm25_gw_term_count > 0 then
                    set bm25_gw_len to length(bytes.from_text(bm25_gw_tok))
                    if bm25_gw_len > bm25_gw_doc_max then
                        set bm25_gw_doc_max to bm25_gw_len
                    end
                end
            end
        end
        set bm25_gw_extra_count to 0
        set bm25_gw_extra_max to 0
        if extra_terms is not nothing then
            for each bm25_gw_extra in extra_terms
                set bm25_gw_extra_count to bm25_gw_extra_count + 1
                if bm25_gw_term_count > 0 then
                    set bm25_gw_len to length(bytes.from_text(bm25_gw_extra))
                    if bm25_gw_len > bm25_gw_extra_max then
                        set bm25_gw_extra_max to bm25_gw_len
                    end
                end
            end
        end
        // Charge one cell per scanned corpus document even when it has no
        // tokens, so empty and short-document corpora cannot bypass the
        // per-document scan cost. rank_corpus charges every document; the
        // score_doc extra-document path keeps its single-document exact
        // boundary contract.
        set bm25_gw_doc_overhead to 0
        if extra_terms is nothing then
            set bm25_gw_doc_overhead to bm25_gw_doc_count
        else if bm25_gw_doc_count > 1 then
            set bm25_gw_doc_overhead to bm25_gw_doc_count - 1
        end
        set bm25_gw_corpus_charge to bm25_gw_corpus_tokens + bm25_gw_doc_overhead
        // Both the document-frequency scan (term in each corpus document) and
        // the term-frequency scan (each corpus document token compared to the
        // term) are charged, so scan_passes is 2 for rank_corpus where both
        // passes walk the corpus. The score_doc extra document is only
        // term-frequency scanned once.
        set bm25_gw_work to bm25_gw_term_count * bm25_gw_corpus_charge * scan_passes + bm25_gw_term_count * bm25_gw_extra_count
        if prepared.stop_cost > 0 then
            set bm25_gw_work to bm25_gw_work + (bm25_gw_corpus_charge + bm25_gw_extra_count) * prepared.stop_cost
        end
        if bm25_gw_work > BM25_MAX_WORK_CELLS then
            _bm25_fail("query and corpus require more than " + to_text(BM25_MAX_WORK_CELLS) + " term comparisons")
        end
        // Character-aware budget over normalized token lengths: each DF/TF
        // scan comparison walks min(query token bytes, corpus token bytes), so
        // long shared-prefix tokens can blow up runtime while token cells stay
        // under the cap.
        if bm25_gw_term_count > 0 then
            set bm25_gw_chars to 0
            for each bm25_gw_qterm in unique_terms
                set bm25_gw_qlen to length(bytes.from_text(bm25_gw_qterm))
                if bm25_gw_doc_max > 0 then
                    set bm25_gw_cmp to bm25_gw_qlen
                    if bm25_gw_doc_max < bm25_gw_cmp then
                        set bm25_gw_cmp to bm25_gw_doc_max
                    end
                    set bm25_gw_chars to bm25_gw_chars + bm25_gw_cmp * bm25_gw_corpus_charge * scan_passes
                end
                if bm25_gw_extra_max > 0 then
                    set bm25_gw_cmp to bm25_gw_qlen
                    if bm25_gw_extra_max < bm25_gw_cmp then
                        set bm25_gw_cmp to bm25_gw_extra_max
                    end
                    set bm25_gw_chars to bm25_gw_chars + bm25_gw_cmp * bm25_gw_extra_count
                end
                if bm25_gw_chars > BM25_MAX_COMPARE_CHARS then
                    _bm25_fail("query and corpus require more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
                end
            end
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
        set bm25_iv_d to document_frequency + 0.5
        set bm25_iv_delta to document_count - document_frequency + 0.5
        if bm25_iv_delta <= 0 then
            give back 0
        end
        // Stable log1p-style evaluation for tiny ratios near the count cap,
        // where log(n+1) - log(df+0.5) can cancel to zero in floating point.
        set bm25_iv_ratio to bm25_iv_delta / bm25_iv_d
        if bm25_iv_ratio < 0.000001 then
            set bm25_iv_r2 to bm25_iv_ratio * bm25_iv_ratio
            set bm25_iv_r3 to bm25_iv_r2 * bm25_iv_ratio
            set bm25_iv_r4 to bm25_iv_r2 * bm25_iv_r2
            set bm25_iv_r5 to bm25_iv_r4 * bm25_iv_ratio
            set bm25_iv_value to bm25_iv_ratio - bm25_iv_r2 / 2 + bm25_iv_r3 / 3 - bm25_iv_r4 / 4 + bm25_iv_r5 / 5
            if bm25_iv_value < 0 then
                give back 0
            end
            give back bm25_iv_value
        end
        // delta / d is computed directly (not n / d) so precision does not
        // collapse when n and d are both near the 2^52 count ceiling.
        set bm25_iv_value to math.log(1 + bm25_iv_ratio)
        if bm25_iv_value < 0 then
            give back 0
        end
        give back bm25_iv_value
    end

    set _bm25_k1 to to(options)
        set bm25_k1_values to _bm25_option_values(options, ["k1"])
        if length(bm25_k1_values) is 0 then
            give back DEFAULT_K1
        end
        for each bm25_k1_value in bm25_k1_values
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
        end
        give back bm25_k1_values[0]
    end

    set _bm25_b to to(options)
        set bm25_b_values to _bm25_option_values(options, ["b", "b_param"])
        if length(bm25_b_values) is 0 then
            give back DEFAULT_B
        end
        for each bm25_b_value in bm25_b_values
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
        end
        give back bm25_b_values[0]
    end

    set _bm25_use_idf to to(options)
        set bm25_ui_values to _bm25_option_values(options, ["use_idf", "idf"])
        if length(bm25_ui_values) is 0 then
            give back yes
        end
        for each bm25_ui_value in bm25_ui_values
            _bm25_yes_no(bm25_ui_value, "use_idf")
        end
        give back bm25_ui_values[0]
    end

    set _bm25_limit to to(options)
        set bm25_l_names to ["limit", "top_k", "topk"]
        set bm25_l_candidates to []
        if is_record(options) then
            set bm25_l_keys to keys(options)
            for each bm25_l_name in bm25_l_names
                if bm25_l_name is in bm25_l_keys then
                    set bm25_l_candidate to collections.field(options, bm25_l_name)
                    if bm25_l_candidate is nothing then
                        _bm25_fail("limit must be a whole number")
                    end
                    append("bm25_l_candidates", bm25_l_candidate)
                end
            end
        end
        if length(bm25_l_candidates) is 0 then
            give back nothing
        end
        // Validate every present alias before selecting the canonical one.
        set bm25_l_selected to nothing
        set bm25_l_first to yes
        for each bm25_l_value in bm25_l_candidates
            set bm25_l_int to _bm25_count(bm25_l_value, "limit")
            if bm25_l_first then
                set bm25_l_selected to bm25_l_int
                set bm25_l_first to no
            end
        end
        give back bm25_l_selected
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

    set _bm25_hex_byte to to(byte)
        set bm25_hb_digits to "0123456789abcdef"
        give back text.slice(bm25_hb_digits, math.floor(byte / 16), 1) + text.slice(bm25_hb_digits, byte % 16, 1)
    end

    // Names that can shadow record/collection APIs or prototype-like object
    // plumbing on hostile or JavaScript-like runtimes. These never take the
    // primary namedtuple path; they are routed through injective ASCII escaping
    // so record APIs/prototypes cannot be shadowed by attacker-controlled terms.
    constant BM25_PROTO_API_FIELD_NAMES to [
        "__proto__", "prototype", "constructor", "hasOwnProperty", "toString",
        "valueOf", "isPrototypeOf", "propertyIsEnumerable", "toLocaleString",
        "__defineGetter__", "__defineSetter__", "__lookupGetter__",
        "__lookupSetter__", "hasownproperty", "tostring", "valueof",
        "isprototypeof", "propertyisenumerable", "tolocalestring",
        "__class__", "__dict__", "__parent__", "_fields",
        "_field_defaults", "_asdict", "_replace", "_make", "keys", "values",
        "items", "field", "fields", "get", "set", "put", "count", "index",
        "length", "score", "class", "if", "to", "nothing", "yes", "no",
        "type", "name", "message", "stack", "then", "catch", "finally",
        "call", "apply", "bind", "arguments", "caller", "callee", "eval",
        "undefined", "null", "true", "false", "nan", "infinity", "in", "is",
        "not", "and", "or", "else", "while", "for", "each", "give", "back",
        "import", "test", "expect", "append", "break", "continue", "try",
        "problem", "error", "runtime", "math", "text", "regex", "bytes",
        "collections", "list", "record", "module", "constant", "function",
        "var", "let", "const", "new", "delete", "typeof", "instanceof",
        "void", "with", "yield", "async", "await", "this", "super",
        "extends", "static", "enum", "export", "default", "switch",
        "throw", "debugger", "do", "return", "require", "global", "window",
        "document", "console", "self",
        // Package exports and aliases.
        "rank", "idf", "tokenize", "term_freq", "score_doc", "rank_corpus",
        "idf_from_counts", "bm25_score", "rank_documents", "score_document",
        "term_frequencies", "inverse_document_frequency", "tokenise",
        // Builtins invoked on the tokenization/normalization/ranking path.
        "sort", "to_text", "is_text", "is_list", "is_record", "is_number",
        "lowercase", "contains", "join", "split", "trim", "replace",
        "starts_with", "namedtuple", "defaultdict", "from_text", "floor",
        "log", "abs", "is_match", "assert",
        // Array/prototype members that Object.prototype lacks.
        "push", "pop", "slice", "map", "filter", "reduce", "find",
        "includes", "indexOf", "forEach", "concat", "reverse", "shift",
        "unshift", "splice", "at", "every", "some", "flat",
        "limit", "offset", "size"
    ]

    // Read-only hash set built once at module load from the reserved-name
    // list above. Lookup is O(len(name)) instead of scanning ~150 entries per
    // attacker-controlled unique token, preventing shared-prefix DoS in
    // term_freq field-name validation.
    set _bm25_build_reserved_field_set to to()
        set bm25_brfs_map to collections.defaultdict(no)
        for each bm25_brfs_name in BM25_PROTO_API_FIELD_NAMES
            set bm25_brfs_map to collections.put(bm25_brfs_map, "n:" + bm25_brfs_name, yes)
        end
        give back bm25_brfs_map
    end
    set BM25_PROTO_API_FIELD_SET to _bm25_build_reserved_field_set()

    set _bm25_name_is_reserved to to(name)
        if collections.get(BM25_PROTO_API_FIELD_SET, "n:" + name).value is yes then
            give back yes
        end
        // Conservative: underscore-prefixed/internal names are never exposed as
        // direct record fields from attacker-controlled corpus tokens.
        if text.starts_with(name, "_") then
            give back yes
        end
        give back no
    end

    // Field names are deduplicated token strings; validate that they are
    // nonempty, NUL-free, unique, and not reserved/prototype-shadowing before
    // handing attacker-controlled text to collections.namedtuple. Unsafe names
    // always take the injective ASCII escaped fallback.
    set _bm25_field_names_ok to to(names)
        set bm25_fno_seen to collections.defaultdict(no)
        set bm25_fno_total to 0
        for each bm25_fno_name in names
            if not is_text(bm25_fno_name) then
                give back no
            end
            if bm25_fno_name is "" then
                give back no
            end
            set bm25_fno_total to bm25_fno_total + length(bm25_fno_name)
            if bm25_fno_total > BM25_MAX_ESCAPED_FIELD_CHARS then
                give back no
            end
            if text.count(bm25_fno_name, "\u0000") > 0 then
                give back no
            end
            if _bm25_name_is_reserved(bm25_fno_name) then
                give back no
            end
            set bm25_fno_found to collections.get(bm25_fno_seen, _bm25_cache_key(bm25_fno_name))
            if bm25_fno_found.value is yes then
                give back no
            end
            set bm25_fno_seen to collections.put(bm25_fno_seen, _bm25_cache_key(bm25_fno_name), yes)
        end
        give back yes
    end

    set _bm25_field_names_escaped to to(names)
        set bm25_fen_out to []
        set bm25_fen_seen to collections.defaultdict(no)
        set bm25_fen_index to 0
        set bm25_fen_total to 0
        for each bm25_fen_name in names
            set bm25_fen_bytes to bytes.from_text(bm25_fen_name)
            if length(bm25_fen_bytes) * 2 + 1 > BM25_MAX_FIELD_NAME_CHARS then
                _bm25_fail("term frequency field name is too long to escape")
            end
            // Build escaped names with list/join so assembling each name is
            // linear in its byte length instead of O(L^2) string copying.
            set bm25_fen_chunks to ["x"]
            for each bm25_fen_byte in bm25_fen_bytes
                append("bm25_fen_chunks", _bm25_hex_byte(bm25_fen_byte))
            end
            set bm25_fen_encoded to text.join(bm25_fen_chunks, "")
            set bm25_fen_found to collections.get(bm25_fen_seen, _bm25_cache_key(bm25_fen_encoded))
            if bm25_fen_found.value is yes then
                // Hex encodings contain no underscore, and the global index
                // makes suffixed names unique in one pass: a suffixed name can
                // never collide with an unsuffixed hex name, and each suffix
                // value is emitted at most once.
                set bm25_fen_encoded to bm25_fen_encoded + "_" + to_text(bm25_fen_index)
                set bm25_fen_index to bm25_fen_index + 1
                if length(bm25_fen_encoded) > BM25_MAX_FIELD_NAME_CHARS then
                    _bm25_fail("term frequency field name is too long to escape")
                end
                if collections.get(bm25_fen_seen, _bm25_cache_key(bm25_fen_encoded)).value is yes then
                    _bm25_fail("term frequency field names could not be escaped uniquely")
                end
            end
            set bm25_fen_total to bm25_fen_total + length(bm25_fen_encoded)
            if bm25_fen_total > BM25_MAX_ESCAPED_FIELD_CHARS then
                _bm25_fail("term frequency field names require more than " + to_text(BM25_MAX_ESCAPED_FIELD_CHARS) + " escaped characters")
            end
            set bm25_fen_seen to collections.put(bm25_fen_seen, _bm25_cache_key(bm25_fen_encoded), yes)
            append("bm25_fen_out", bm25_fen_encoded)
        end
        give back bm25_fen_out
    end

    // Unconditional record-integrity check: every field must exist in exact
    // name order with the exact value, re-enumeration must be stable, and
    // field lookups after API calls must still return the exact values.
    // Exported for direct hostile-record regression testing.
    set _bm25_record_integrity_ok to to(record, names, values)
        if is_record(record) is no then
            give back no
        end
        set bm25_ri_names_len to length(names)
        if length(values) is not bm25_ri_names_len then
            give back no
        end
        set bm25_ri_keys to keys(record)
        if length(bm25_ri_keys) is not bm25_ri_names_len then
            give back no
        end
        set bm25_ri_index to 0
        while bm25_ri_index < bm25_ri_names_len
            if bm25_ri_keys[bm25_ri_index] is not names[bm25_ri_index] then
                give back no
            end
            if collections.field(record, names[bm25_ri_index]) is not values[bm25_ri_index] then
                give back no
            end
            set bm25_ri_index to bm25_ri_index + 1
        end
        set bm25_ri_keys_again to keys(record)
        if length(bm25_ri_keys_again) is not bm25_ri_names_len then
            give back no
        end
        set bm25_ri_index to 0
        while bm25_ri_index < bm25_ri_names_len
            if bm25_ri_keys_again[bm25_ri_index] is not names[bm25_ri_index] then
                give back no
            end
            if collections.field(record, bm25_ri_keys_again[bm25_ri_index]) is not values[bm25_ri_index] then
                give back no
            end
            set bm25_ri_index to bm25_ri_index + 1
        end
        give back yes
    end

    // Build a record (through collections.namedtuple by default or through an
    // injected factory for hostile-runtime regression tests) and verify it
    // unconditionally. The empty-record probe always runs: a runtime that
    // leaks inherited/prototype keys into records is rejected and the caller
    // falls back to the injective ASCII path or fails closed.
    set _bm25_verified_frequency_record to to(names, values, factory)
        set bm25_vfr_record to nothing
        try
            if factory is nothing then
                set bm25_vfr_record to collections.namedtuple(names, values)
            else
                set bm25_vfr_record to factory(names, values)
            end
        catch problem
            give back nothing
        end
        try
            if _bm25_record_integrity_ok(bm25_vfr_record, names, values) is no then
                give back nothing
            end
        catch problem
            give back nothing
        end
        try
            set bm25_vfr_empty to nothing
            if factory is nothing then
                set bm25_vfr_empty to collections.namedtuple([], [])
            else
                set bm25_vfr_empty to factory([], [])
            end
            if is_record(bm25_vfr_empty) is no then
                give back nothing
            end
            if length(keys(bm25_vfr_empty)) is not 0 then
                give back nothing
            end
            // Re-enumerate and re-read after the empty-record probe.
            if _bm25_record_integrity_ok(bm25_vfr_record, names, values) is no then
                give back nothing
            end
        catch problem
            give back nothing
        end
        give back bm25_vfr_record
    end

    set _bm25_build_frequency_record to to(names, values)
        set bm25_bfr_raw_names to names
        set bm25_bfr_record to nothing
        // Enforce the aggregate field-name character budget before either
        // namedtuple path. Primary names skip escaping, so without this check
        // the primary path could hand an unbounded aggregate of attacker
        // controlled names to collections.namedtuple even though the escaped
        // fallback is bounded.
        set bm25_bfr_name_total to 0
        for each bm25_bfr_name in names
            if is_text(bm25_bfr_name) then
                set bm25_bfr_name_total to bm25_bfr_name_total + length(bm25_bfr_name)
                if bm25_bfr_name_total > BM25_MAX_ESCAPED_FIELD_CHARS then
                    _bm25_fail("term frequency field names require more than " + to_text(BM25_MAX_ESCAPED_FIELD_CHARS) + " characters")
                end
            end
        end
        if _bm25_field_names_ok(names) then
            set bm25_bfr_record to _bm25_verified_frequency_record(names, values)
        end
        if bm25_bfr_record is not nothing then
            give back bm25_bfr_record
        end
        // Fallback strictly ASCII injective field names ordered by bytes. The
        // whole fallback, including namedtuple creation, is wrapped and its
        // values are verified exactly like the primary path.
        set bm25_bfr_escaped to nothing
        try
            set bm25_bfr_escaped to _bm25_field_names_escaped(bm25_bfr_raw_names)
        catch problem
            set bm25_bfr_escaped to nothing
        end
        if bm25_bfr_escaped is not nothing then
            set bm25_bfr_record to _bm25_verified_frequency_record(bm25_bfr_escaped, values)
        end
        if bm25_bfr_record is nothing then
            _bm25_fail("term frequency field names could not be represented safely")
        end
        give back bm25_bfr_record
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
        give back _bm25_build_frequency_record(bm25_tf_names, bm25_tf_values)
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
        if is_list(term) then
            if length(term) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("idf term must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        else if is_text(term) then
            _bm25_guard_chars(term, "idf term")
            if _bm25_raw_token_count(term) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("idf term must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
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
        _bm25_guard_work(bm25_i_terms, bm25_i_docs, nothing, bm25_i_prepared, 1)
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
        _bm25_guard_work(bm25_s_query, bm25_s_docs, bm25_s_document, bm25_s_prepared, 1)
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
        _bm25_guard_work(bm25_r_query, bm25_r_docs, nothing, bm25_r_prepared, 2)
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
                // Candidate documents are already copied once per corpus entry,
                // so each ranked result reuses its private copy without a
                // second deep copy on the hot path.
                set bm25_r_item to {index: bm25_r_tied.index, score: bm25_r_tied.score, document: bm25_r_tied.document}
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
