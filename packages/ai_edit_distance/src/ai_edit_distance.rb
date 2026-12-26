
module ai_edit_distance
    constant AED_MAX_TEXT_LENGTH to 1024
    constant AED_MAX_WORK_CELLS to 250000
    constant AED_MAX_HAMMING_LENGTH to 4096
    constant AED_MAX_DISPLAY_LENGTH to 40
    constant AED_MAX_METRIC_LENGTH to 64
    constant AED_CONTROL_CHARS to "\u0000\u0001\u0002\u0003\u0004\u0005\u0006\u0007\u0008\u0009\u000a\u000b\u000c\u000d\u000e\u000f\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b\u001c\u001d\u001e\u001f\u007f\u0080\u0081\u0082\u0083\u0084\u0085\u0086\u0087\u0088\u0089\u008a\u008b\u008c\u008d\u008e\u008f\u0090\u0091\u0092\u0093\u0094\u0095\u0096\u0097\u0098\u0099\u009a\u009b\u009c\u009d\u009e\u009f\u00ad\u061c\u180e\u200b\u200c\u200d\u200e\u200f\u2028\u2029\u202a\u202b\u202c\u202d\u202e\u2060\u2061\u2062\u2063\u2064\u2065\u2066\u2067\u2068\u2069\u206a\u206b\u206c\u206d\u206e\u206f\ufeff\ufff9\ufffa\ufffb𑂽𑃍𓐰𓐱𓐲𓐳𓐴𓐵𓐶𓐷𓐸𓐹𓐺𓐻𓐼𓐽𓐾𓐿𛲠𛲡𛲢𛲣𝅳𝅴𝅵𝅶𝅷𝅸𝅹𝅺󠀀󠀁󠀂󠀃󠀄󠀅󠀆󠀇󠀈󠀉󠀊󠀋󠀌󠀍󠀎󠀏󠀐󠀑󠀒󠀓󠀔󠀕󠀖󠀗󠀘󠀙󠀚󠀛󠀜󠀝󠀞󠀟󠀠󠀡󠀢󠀣󠀤󠀥󠀦󠀧󠀨󠀩󠀪󠀫󠀬󠀭󠀮󠀯󠀰󠀱󠀲󠀳󠀴󠀵󠀶󠀷󠀸󠀹󠀺󠀻󠀼󠀽󠀾󠀿󠁀󠁁󠁂󠁃󠁄󠁅󠁆󠁇󠁈󠁉󠁊󠁋󠁌󠁍󠁎󠁏󠁐󠁑󠁒󠁓󠁔󠁕󠁖󠁗󠁘󠁙󠁚󠁛󠁜󠁝󠁞󠁟󠁠󠁡󠁢󠁣󠁤󠁥󠁦󠁧󠁨󠁩󠁪󠁫󠁬󠁭󠁮󠁯󠁰󠁱󠁲󠁳󠁴󠁵󠁶󠁷󠁸󠁹󠁺󠁻󠁼󠁽󠁾󠁿᠋᠌᠍͏ᅟᅠㅤﾠ󠄀󠄁󠄂󠄃󠄄󠄅󠄆󠄇󠄈󠄉󠄊󠄋󠄌󠄍󠄎󠄏󠄐󠄑󠄒󠄓󠄔󠄕󠄖󠄗󠄘󠄙󠄚󠄛󠄜󠄝󠄞󠄟󠄠󠄡󠄢󠄣󠄤󠄥󠄦󠄧󠄨󠄩󠄪󠄫󠄬󠄭󠄮󠄯󠄰󠄱󠄲󠄳󠄴󠄵󠄶󠄷󠄸󠄹󠄺󠄻󠄼󠄽󠄾󠄿󠅀󠅁󠅂󠅃󠅄󠅅󠅆󠅇󠅈󠅉󠅊󠅋󠅌󠅍󠅎󠅏󠅐󠅑󠅒󠅓󠅔󠅕󠅖󠅗󠅘󠅙󠅚󠅛󠅜󠅝󠅞󠅟󠅠󠅡󠅢󠅣󠅤󠅥󠅦󠅧󠅨󠅩󠅪󠅫󠅬󠅭󠅮󠅯󠅰󠅱󠅲󠅳󠅴󠅵󠅶󠅷󠅸󠅹󠅺󠅻󠅼󠅽󠅾󠅿󠆀󠆁󠆂󠆃󠆄󠆅󠆆󠆇󠆈󠆉󠆊󠆋󠆌󠆍󠆎󠆏󠆐󠆑󠆒󠆓󠆔󠆕󠆖󠆗󠆘󠆙󠆚󠆛󠆜󠆝󠆞󠆟󠆠󠆡󠆢󠆣󠆤󠆥󠆦󠆧󠆨󠆩󠆪󠆫󠆬󠆭󠆮󠆯󠆰󠆱󠆲󠆳󠆴󠆵󠆶󠆷󠆸󠆹󠆺󠆻󠆼󠆽󠆾󠆿󠇀󠇁󠇂󠇃󠇄󠇅󠇆󠇇󠇈󠇉󠇊󠇋󠇌󠇍󠇎󠇏󠇐󠇑󠇒󠇓󠇔󠇕󠇖󠇗󠇘󠇙󠇚󠇛󠇜󠇝󠇞󠇟󠇠󠇡󠇢󠇣󠇤󠇥󠇦󠇧󠇨󠇩󠇪󠇫󠇬󠇭󠇮󠇯﷐﷑﷒﷓﷔﷕﷖﷗﷘﷙﷚﷛﷜﷝﷞﷟﷠﷡﷢﷣﷤﷥﷦﷧﷨﷩﷪﷫﷬﷭﷮﷯￾￿🿾🿿𯿾𯿿𿿾𿿿񏿾񏿿񟿾񟿿񯿾񯿿񿿾񿿿򏿾򏿿򟿾򟿿򯿾򯿿򿿾򿿿󏿾󏿿󟿾󟿿󯿾󯿿󿿾󿿿􏿾􏿿"

    to _aed_fail(reason)
        set aed_fail_message to "ai_edit_distance: " + reason
        // Fail-closed Runtime failure contract: assert(no, ...) is the normal
        // catchable error, while the non-numeric conversion, missing record
        // field, and out-of-bounds access below are independent guaranteed
        // Runtime failures so a host that disables assertions cannot continue.
        assert(no, aed_fail_message)
        set aed_fail_number to to_number(aed_fail_message)
        set aed_fail_field to collections.field({}, aed_fail_message)
        set aed_fail_empty to []
        set aed_fail_guard to aed_fail_empty[length(aed_fail_empty) + 1]
        give back aed_fail_guard
    end

    to _aed_text(value, label)
        if not is_text(value) then
            give back _aed_fail(label + " must be text")
        end
        give back value
    end

    to _aed_display(value)
        set aed_display_size to length(value)
        if aed_display_size > AED_MAX_DISPLAY_LENGTH then
            set aed_display_size to AED_MAX_DISPLAY_LENGTH
        end
        set aed_display_text to text.slice(value, 0, aed_display_size)
        if length(value) > AED_MAX_DISPLAY_LENGTH then
            set aed_display_text to aed_display_text + "..."
        end
        set aed_display_out to ""
        set aed_display_index to 0
        while aed_display_index < length(aed_display_text)
            set aed_display_char to text.slice(aed_display_text, aed_display_index, 1)
            if aed_display_char is "\n" then
                set aed_display_out to aed_display_out + "\\n"
            else if aed_display_char is "\r" then
                set aed_display_out to aed_display_out + "\\r"
            else if aed_display_char is "\t" then
                set aed_display_out to aed_display_out + "\\t"
            else if aed_display_char is "\u0000" then
                set aed_display_out to aed_display_out + "\\0"
            else if aed_display_char is "\\" then
                set aed_display_out to aed_display_out + "\\\\"
            else if aed_display_char is "\"" then
                set aed_display_out to aed_display_out + "\\\""
            else if text.index_of(AED_CONTROL_CHARS, aed_display_char) is not nothing then
                set aed_display_out to aed_display_out + "?"
            else
                set aed_display_out to aed_display_out + aed_display_char
            end
            set aed_display_index to aed_display_index + 1
        end
        give back aed_display_out
    end

    to _aed_guard_length(first, second, operation)
        if length(first) > AED_MAX_TEXT_LENGTH or length(second) > AED_MAX_TEXT_LENGTH then
            give back _aed_fail(operation + " input must be at most " + to_text(AED_MAX_TEXT_LENGTH) + " codepoints")
        end
        give back nothing
    end

    to _aed_guard_work(first, second, operation)
        _aed_guard_length(first, second, operation)
        if length(first) * length(second) > AED_MAX_WORK_CELLS then
            give back _aed_fail(operation + " input requires more than " + to_text(AED_MAX_WORK_CELLS) + " comparison cells")
        end
        give back nothing
    end

    to _aed_guard_hamming_length(first, second)
        set aed_ghl_span to length(first)
        if length(second) > aed_ghl_span then
            set aed_ghl_span to length(second)
        end
        if aed_ghl_span > AED_MAX_HAMMING_LENGTH then
            give back _aed_fail("hamming input must be at most " + to_text(AED_MAX_HAMMING_LENGTH) + " codepoints")
        end
        give back nothing
    end

    to _aed_min2(first, second)
        if first < second then
            give back first
        end
        give back second
    end

    to _aed_min3(first, second, third)
        give back _aed_min2(_aed_min2(first, second), third)
    end

    to _aed_min4(first, second, third, fourth)
        give back _aed_min2(_aed_min3(first, second, third), fourth)
    end

    to levenshtein(first, second)
        set aed_lev_a to _aed_text(first, "first")
        set aed_lev_b to _aed_text(second, "second")
        set aed_lev_la to length(aed_lev_a)
        set aed_lev_lb to length(aed_lev_b)
        _aed_guard_work(aed_lev_a, aed_lev_b, "levenshtein")
        if aed_lev_a is aed_lev_b then
            give back 0
        end
        if aed_lev_la is 0 then
            give back aed_lev_lb
        end
        if aed_lev_lb is 0 then
            give back aed_lev_la
        end

        if aed_lev_la > aed_lev_lb then
            set aed_lev_swap to aed_lev_a
            set aed_lev_a to aed_lev_b
            set aed_lev_b to aed_lev_swap
            set aed_lev_la to length(aed_lev_a)
            set aed_lev_lb to length(aed_lev_b)
        end

        set aed_lev_previous to []
        set aed_lev_column to 0
        while aed_lev_column <= aed_lev_lb
            set aed_lev_previous to push(aed_lev_previous, aed_lev_column)
            set aed_lev_column to aed_lev_column + 1
        end

        set aed_lev_row to 1
        while aed_lev_row <= aed_lev_la
            set aed_lev_current to [aed_lev_row]
            set aed_lev_char to text.slice(aed_lev_a, aed_lev_row - 1, 1)
            set aed_lev_column to 1
            while aed_lev_column <= aed_lev_lb
                set aed_lev_other to text.slice(aed_lev_b, aed_lev_column - 1, 1)
                set aed_lev_cost to 1
                if aed_lev_char is aed_lev_other then
                    set aed_lev_cost to 0
                end
                set aed_lev_delete to aed_lev_previous[aed_lev_column] + 1
                set aed_lev_insert to aed_lev_current[aed_lev_column - 1] + 1
                set aed_lev_change to aed_lev_previous[aed_lev_column - 1] + aed_lev_cost
                set aed_lev_best to _aed_min3(aed_lev_delete, aed_lev_insert, aed_lev_change)
                set aed_lev_current to push(aed_lev_current, aed_lev_best)
                set aed_lev_column to aed_lev_column + 1
            end
            set aed_lev_previous to aed_lev_current
            set aed_lev_row to aed_lev_row + 1
        end

        give back aed_lev_previous[aed_lev_lb]
    end

    to damerau_levenshtein(first, second)
        set aed_dl_a to _aed_text(first, "first")
        set aed_dl_b to _aed_text(second, "second")
        set aed_dl_la to length(aed_dl_a)
        set aed_dl_lb to length(aed_dl_b)
        _aed_guard_work(aed_dl_a, aed_dl_b, "damerau_levenshtein")
        if aed_dl_a is aed_dl_b then
            give back 0
        end
        if aed_dl_la is 0 then
            give back aed_dl_lb
        end
        if aed_dl_lb is 0 then
            give back aed_dl_la
        end

        set aed_dl_maxdist to aed_dl_la + aed_dl_lb

        set aed_dl_row0 to []
        set aed_dl_column to 0
        while aed_dl_column <= aed_dl_lb + 1
            set aed_dl_row0 to push(aed_dl_row0, aed_dl_maxdist)
            set aed_dl_column to aed_dl_column + 1
        end

        set aed_dl_row1 to [aed_dl_maxdist]
        set aed_dl_column to 0
        while aed_dl_column <= aed_dl_lb
            set aed_dl_row1 to push(aed_dl_row1, aed_dl_column)
            set aed_dl_column to aed_dl_column + 1
        end

        set aed_dl_rows to [aed_dl_row0, aed_dl_row1]
        set aed_dl_last to collections.defaultdict(0)

        set aed_dl_row to 1
        while aed_dl_row <= aed_dl_la
            set aed_dl_current to [aed_dl_maxdist, aed_dl_row]
            set aed_dl_db to 0
            set aed_dl_char to text.slice(aed_dl_a, aed_dl_row - 1, 1)
            set aed_dl_column to 1
            while aed_dl_column <= aed_dl_lb
                set aed_dl_other to text.slice(aed_dl_b, aed_dl_column - 1, 1)
                set aed_dl_k to collections.get(aed_dl_last, aed_dl_other).value
                set aed_dl_l to aed_dl_db
                set aed_dl_cost to 1
                if aed_dl_char is aed_dl_other then
                    set aed_dl_cost to 0
                    set aed_dl_db to aed_dl_column
                end
                set aed_dl_change to aed_dl_rows[aed_dl_row][aed_dl_column] + aed_dl_cost
                set aed_dl_insert to aed_dl_current[aed_dl_column] + 1
                set aed_dl_delete to aed_dl_rows[aed_dl_row][aed_dl_column + 1] + 1
                set aed_dl_transpose to aed_dl_rows[aed_dl_k][aed_dl_l] + (aed_dl_row - aed_dl_k - 1) + 1 + (aed_dl_column - aed_dl_l - 1)
                set aed_dl_best to _aed_min4(aed_dl_change, aed_dl_insert, aed_dl_delete, aed_dl_transpose)
                set aed_dl_current to push(aed_dl_current, aed_dl_best)
                set aed_dl_column to aed_dl_column + 1
            end
            set aed_dl_rows to push(aed_dl_rows, aed_dl_current)
            set aed_dl_last to collections.put(aed_dl_last, aed_dl_char, aed_dl_row)
            set aed_dl_row to aed_dl_row + 1
        end

        give back aed_dl_rows[aed_dl_la + 1][aed_dl_lb + 1]
    end

    to _aed_jaro_direction(first, second)
        set aed_j_la to length(first)
        set aed_j_lb to length(second)
        _aed_guard_length(first, second, "jaro_winkler")
        if first is second then
            give back 1.0
        end
        if aed_j_la is 0 or aed_j_lb is 0 then
            give back 0.0
        end

        set aed_j_span to aed_j_la
        if aed_j_lb > aed_j_span then
            set aed_j_span to aed_j_lb
        end
        set aed_j_window to floor(aed_j_span / 2) - 1
        if aed_j_window < 0 then
            set aed_j_window to 0
        end

        set aed_j_positions to collections.defaultdict(0)
        set aed_j_index to 0
        while aed_j_index < aed_j_lb
            set aed_j_char to text.slice(second, aed_j_index, 1)
            set aed_j_list to collections.get(aed_j_positions, aed_j_char).value
            if aed_j_list is 0 then
                set aed_j_list to []
            end
            set aed_j_list to push(aed_j_list, aed_j_index)
            set aed_j_positions to collections.put(aed_j_positions, aed_j_char, aed_j_list)
            set aed_j_index to aed_j_index + 1
        end

        set aed_j_cursors to collections.defaultdict(0)
        set aed_j_used to collections.defaultdict(0)
        set aed_j_matched_a to []
        set aed_j_matches to 0
        set aed_j_work to 0
        set aed_j_index to 0
        while aed_j_index < aed_j_la
            set aed_j_start to aed_j_index - aed_j_window
            if aed_j_start < 0 then
                set aed_j_start to 0
            end
            set aed_j_stop to aed_j_index + aed_j_window + 1
            if aed_j_stop > aed_j_lb then
                set aed_j_stop to aed_j_lb
            end
            set aed_j_char to text.slice(first, aed_j_index, 1)
            set aed_j_list to collections.get(aed_j_positions, aed_j_char).value
            if aed_j_list is not 0 then
                set aed_j_cursor to collections.get(aed_j_cursors, aed_j_char).value
                set aed_j_searching to yes
                while aed_j_cursor < length(aed_j_list) and aed_j_searching is yes
                    set aed_j_work to aed_j_work + 1
                    if aed_j_work > AED_MAX_WORK_CELLS then
                        give back _aed_fail("jaro_winkler input requires more than " + to_text(AED_MAX_WORK_CELLS) + " comparison cells")
                    end
                    set aed_j_other to aed_j_list[aed_j_cursor]
                    if aed_j_other < aed_j_start then
                        set aed_j_cursor to aed_j_cursor + 1
                    else if aed_j_other >= aed_j_stop then
                        set aed_j_searching to no
                    else
                        set aed_j_used to collections.put(aed_j_used, aed_j_other, 1)
                        set aed_j_matched_a to push(aed_j_matched_a, aed_j_index)
                        set aed_j_matches to aed_j_matches + 1
                        set aed_j_cursor to aed_j_cursor + 1
                        set aed_j_searching to no
                    end
                end
                set aed_j_cursors to collections.put(aed_j_cursors, aed_j_char, aed_j_cursor)
            end
            set aed_j_index to aed_j_index + 1
        end

        if aed_j_matches is 0 then
            give back 0.0
        end

        set aed_j_matched_b to []
        set aed_j_other to 0
        while aed_j_other < aed_j_lb
            if collections.get(aed_j_used, aed_j_other).value is 1 then
                set aed_j_matched_b to push(aed_j_matched_b, aed_j_other)
            end
            set aed_j_other to aed_j_other + 1
        end

        set aed_j_transpositions to 0
        set aed_j_index to 0
        while aed_j_index < aed_j_matches
            if text.slice(first, aed_j_matched_a[aed_j_index], 1) is not text.slice(second, aed_j_matched_b[aed_j_index], 1) then
                set aed_j_transpositions to aed_j_transpositions + 1
            end
            set aed_j_index to aed_j_index + 1
        end
        set aed_j_transpositions to floor(aed_j_transpositions / 2)

        set aed_j_score to ((aed_j_matches / aed_j_la) + (aed_j_matches / aed_j_lb) + ((aed_j_matches - aed_j_transpositions) / aed_j_matches)) / 3

        set aed_j_prefix to 0
        set aed_j_limit to aed_j_la
        if aed_j_lb < aed_j_limit then
            set aed_j_limit to aed_j_lb
        end
        if aed_j_limit > 4 then
            set aed_j_limit to 4
        end
        set aed_j_index to 0
        while aed_j_index < aed_j_limit
            if text.slice(first, aed_j_index, 1) is text.slice(second, aed_j_index, 1) then
                set aed_j_prefix to aed_j_prefix + 1
                set aed_j_index to aed_j_index + 1
            else
                set aed_j_index to aed_j_limit
            end
        end

        set aed_j_winkler to aed_j_score
        if aed_j_score > 0.7 then
            set aed_j_winkler to aed_j_score + aed_j_prefix * 0.1 * (1 - aed_j_score)
        end
        if aed_j_winkler > 1.0 then
            set aed_j_winkler to 1.0
        end
        give back aed_j_winkler
    end

    to _aed_jaro(first, second)
        _aed_guard_length(first, second, "jaro_winkler")
        set aed_j_sym_forward to _aed_jaro_direction(first, second)
        set aed_j_sym_reverse to _aed_jaro_direction(second, first)
        give back (aed_j_sym_forward + aed_j_sym_reverse) / 2
    end

    to jaro_winkler(first, second)
        set aed_jw_a to _aed_text(first, "first")
        set aed_jw_b to _aed_text(second, "second")
        give back _aed_jaro(aed_jw_a, aed_jw_b)
    end

    to hamming(first, second)
        set aed_h_a to _aed_text(first, "first")
        set aed_h_b to _aed_text(second, "second")
        if length(aed_h_a) is not length(aed_h_b) then
            give back _aed_fail("hamming distance requires equal-length text")
        end
        _aed_guard_hamming_length(aed_h_a, aed_h_b)
        if aed_h_a is aed_h_b then
            give back 0
        end
        set aed_h_total to 0
        set aed_h_index to 0
        while aed_h_index < length(aed_h_a)
            if text.slice(aed_h_a, aed_h_index, 1) is not text.slice(aed_h_b, aed_h_index, 1) then
                set aed_h_total to aed_h_total + 1
            end
            set aed_h_index to aed_h_index + 1
        end
        give back aed_h_total
    end

    to _aed_metric(metric)
        if metric is nothing then
            give back "levenshtein"
        end
        if not is_text(metric) then
            give back _aed_fail("metric must be text")
        end
        if length(metric) > AED_MAX_METRIC_LENGTH then
            give back _aed_fail("unknown distance metric: " + _aed_display(metric))
        end
        set aed_m_name to lowercase(metric)
        if aed_m_name is "levenshtein" or aed_m_name is "edit" then
            give back "levenshtein"
        end
        if aed_m_name is "damerau" or aed_m_name is "damerau_levenshtein" or aed_m_name is "damerau-levenshtein" or aed_m_name is "dl" then
            give back "damerau"
        end
        if aed_m_name is "hamming" then
            give back "hamming"
        end
        if aed_m_name is "jaro_winkler" or aed_m_name is "jaro-winkler" or aed_m_name is "jaro" then
            give back "jaro_winkler"
        end
        give back _aed_fail("unknown distance metric: " + _aed_display(metric))
    end

    to normalized_distance(first, second, metric)
        set aed_nd_a to _aed_text(first, "first")
        set aed_nd_b to _aed_text(second, "second")
        set aed_nd_metric to _aed_metric(metric)
        if aed_nd_metric is "jaro_winkler" then
            _aed_guard_length(aed_nd_a, aed_nd_b, "jaro_winkler")
        else if aed_nd_metric is "hamming" then
            if length(aed_nd_a) is not length(aed_nd_b) then
                give back _aed_fail("hamming distance requires equal-length text")
            end
            _aed_guard_hamming_length(aed_nd_a, aed_nd_b)
        else if aed_nd_metric is "damerau" then
            _aed_guard_work(aed_nd_a, aed_nd_b, "damerau_levenshtein")
        else
            _aed_guard_work(aed_nd_a, aed_nd_b, "levenshtein")
        end
        if aed_nd_a is aed_nd_b then
            give back 0.0
        end

        if aed_nd_metric is "jaro_winkler" then
            set aed_nd_distance to 1.0 - _aed_jaro(aed_nd_a, aed_nd_b)
            if aed_nd_distance < 0 then
                set aed_nd_distance to 0
            end
            if aed_nd_distance > 1 then
                set aed_nd_distance to 1
            end
            give back aed_nd_distance
        end

        if aed_nd_metric is "hamming" then
            if length(aed_nd_a) is not length(aed_nd_b) then
                give back _aed_fail("hamming distance requires equal-length text")
            end
            if length(aed_nd_a) is 0 then
                give back 0.0
            end
            give back hamming(aed_nd_a, aed_nd_b) / length(aed_nd_a)
        end

        set aed_nd_span to length(aed_nd_a)
        if length(aed_nd_b) > aed_nd_span then
            set aed_nd_span to length(aed_nd_b)
        end
        if aed_nd_span is 0 then
            give back 0.0
        end

        set aed_nd_raw to 0
        if aed_nd_metric is "damerau" then
            set aed_nd_raw to damerau_levenshtein(aed_nd_a, aed_nd_b)
        else
            set aed_nd_raw to levenshtein(aed_nd_a, aed_nd_b)
        end
        give back aed_nd_raw / aed_nd_span
    end

    export levenshtein, damerau_levenshtein, jaro_winkler, hamming, normalized_distance
end
