// sys_glob_match - pure Redblue glob pattern matching.
//
// The matcher supports shell wildcards, character classes, path aware
// wildcards, globstars, brace alternatives, and escaping. Patterns are
// translated into anchored regular expressions and evaluated with the Redblue
// regex module, so no host FFI or external process is involved.
//
// Semantics follow the POSIX shell globbing rules and the conventions used by
// Go path.Match (BSD-3-Clause), Rust globset (MIT/Apache-2.0), Python fnmatch
// (PSF-2.0), and the MIT licensed sys_glob package in this repository. See
// rb.toml for attribution.
//
// This is a matcher, not a filesystem traversal guard. Path mode only keeps a
// single `*` or `?` inside one slash-delimited segment; it does not normalize,
// reject, or otherwise interpret `.` and `..` segments or absolute paths.
module sys_glob_match
    constant SGM_REGEX_SPECIAL to "\\.^$|?*+()[]{}"
    constant SGM_NUL to bytes.text([0])
    constant SGM_POSIX_CLASSES to ["alnum", "alpha", "ascii", "blank", "cntrl", "digit", "graph", "lower", "print", "punct", "space", "upper", "word", "xdigit"]
    constant SGM_WINDOWS_DEVICE_NAMES to ["con", "prn", "aux", "nul", "clock$", "conin$", "conout$", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8", "com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]
    constant SGM_MAX_ALTERNATIVES to 10000
    constant SGM_MAX_EXPANSION_STEPS to 50000
    constant SGM_MAX_EXPANSION_BYTES to 16777216
    constant SGM_MAX_EXPANSION_WORK to 2200000
    constant SGM_MAX_SEQUENCE_NODES to 2048
    constant SGM_MAX_POSIX_NAME_LENGTH to 6
    constant SGM_MAX_PATTERN_BYTES to 65536
    constant SGM_MAX_SUBJECT_BYTES to 65536
    constant SGM_MAX_REGEX_BYTES to 262144
    constant SGM_MAX_MATCH_WORK to 1000000
    constant SGM_MAX_LIST_ITEMS to 4096
    constant SGM_MAX_LIST_PATTERNS to 1024
    constant SGM_MAX_LIST_SUBJECT_BYTES to 1048576
    constant SGM_MAX_LIST_PAIRS to 100000
    constant SGM_MAX_LIST_WORK to 1000000
    constant SGM_MAX_LIST_PATTERN_BYTES to 16384
    constant SGM_MAX_LIST_COMPILE_WORK to 3000000
    to _sgm_fail(reason)
        assert(no, "sys_glob_match: " + reason)
        give back nothing
    end
    to _sgm_budget_new()
        give back {pattern_bytes: 0, compile_work: 0, pattern_byte_limit: SGM_MAX_PATTERN_BYTES, work_limit: 100000000, is_list: no}
    end
    to _sgm_budget_new_list()
        give back {pattern_bytes: 0, compile_work: 0, pattern_byte_limit: SGM_MAX_LIST_PATTERN_BYTES, work_limit: SGM_MAX_LIST_COMPILE_WORK, is_list: yes}
    end
    to _sgm_budget_pattern(budget, pattern)
        set sgm_bp_bytes to budget.pattern_bytes + length(bytes.from_text(pattern))
        if sgm_bp_bytes > budget.pattern_byte_limit then
            if budget.is_list then
                _sgm_fail("glob_match_list patterns exceed the " + to_text(budget.pattern_byte_limit) + " aggregate byte limit")
            end
            _sgm_fail("glob pattern exceeds the " + to_text(budget.pattern_byte_limit) + " byte limit")
        end
        give back {pattern_bytes: sgm_bp_bytes, compile_work: budget.compile_work, pattern_byte_limit: budget.pattern_byte_limit, work_limit: budget.work_limit, is_list: budget.is_list}
    end
    to _sgm_budget_work(budget, amount)
        set sgm_bw_work to budget.compile_work + amount
        if sgm_bw_work > budget.work_limit then
            if budget.is_list then
                _sgm_fail("glob_match_list exceeds the total compile work budget: glob brace expansion exceeds the work budget")
            end
            _sgm_fail("glob pattern exceeds the total compile work budget: glob brace expansion exceeds the work budget")
        end
        give back {pattern_bytes: budget.pattern_bytes, compile_work: sgm_bw_work, pattern_byte_limit: budget.pattern_byte_limit, work_limit: budget.work_limit, is_list: budget.is_list}
    end
    to _sgm_utf8_valid(data, total)
        set sgm_uv_index to 0
        while sgm_uv_index < total
            set sgm_uv_byte to data[sgm_uv_index]
            if sgm_uv_byte < 128 then
                set sgm_uv_index to sgm_uv_index + 1
            else if sgm_uv_byte >= 194 and sgm_uv_byte <= 223 then
                if sgm_uv_index + 1 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                if sgm_uv_next < 128 or sgm_uv_next > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 2
            else if sgm_uv_byte is 224 then
                if sgm_uv_index + 2 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                set sgm_uv_tail to data[sgm_uv_index + 2]
                if sgm_uv_next < 160 or sgm_uv_next > 191 or sgm_uv_tail < 128 or sgm_uv_tail > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 3
            else if sgm_uv_byte >= 225 and sgm_uv_byte <= 236 then
                if sgm_uv_index + 2 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                set sgm_uv_tail to data[sgm_uv_index + 2]
                if sgm_uv_next < 128 or sgm_uv_next > 191 or sgm_uv_tail < 128 or sgm_uv_tail > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 3
            else if sgm_uv_byte is 237 then
                if sgm_uv_index + 2 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                set sgm_uv_tail to data[sgm_uv_index + 2]
                if sgm_uv_next < 128 or sgm_uv_next > 159 or sgm_uv_tail < 128 or sgm_uv_tail > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 3
            else if sgm_uv_byte >= 238 and sgm_uv_byte <= 239 then
                if sgm_uv_index + 2 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                set sgm_uv_tail to data[sgm_uv_index + 2]
                if sgm_uv_next < 128 or sgm_uv_next > 191 or sgm_uv_tail < 128 or sgm_uv_tail > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 3
            else if sgm_uv_byte is 240 then
                if sgm_uv_index + 3 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                set sgm_uv_tail to data[sgm_uv_index + 2]
                set sgm_uv_last to data[sgm_uv_index + 3]
                if sgm_uv_next < 144 or sgm_uv_next > 191 or sgm_uv_tail < 128 or sgm_uv_tail > 191 or sgm_uv_last < 128 or sgm_uv_last > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 4
            else if sgm_uv_byte >= 241 and sgm_uv_byte <= 243 then
                if sgm_uv_index + 3 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                set sgm_uv_tail to data[sgm_uv_index + 2]
                set sgm_uv_last to data[sgm_uv_index + 3]
                if sgm_uv_next < 128 or sgm_uv_next > 191 or sgm_uv_tail < 128 or sgm_uv_tail > 191 or sgm_uv_last < 128 or sgm_uv_last > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 4
            else if sgm_uv_byte is 244 then
                if sgm_uv_index + 3 >= total then
                    give back no
                end
                set sgm_uv_next to data[sgm_uv_index + 1]
                set sgm_uv_tail to data[sgm_uv_index + 2]
                set sgm_uv_last to data[sgm_uv_index + 3]
                if sgm_uv_next < 128 or sgm_uv_next > 143 or sgm_uv_tail < 128 or sgm_uv_tail > 191 or sgm_uv_last < 128 or sgm_uv_last > 191 then
                    give back no
                end
                set sgm_uv_index to sgm_uv_index + 4
            else
                give back no
            end
        end
        give back yes
    end
    to _sgm_require_text(value, label, max_bytes)
        if not is_text(value) then
            _sgm_fail(label + " must be text")
        end
        // Bound character count before any O(n) scan or byte copy. UTF-8
        // encodes every code point in at least one byte, so this rejects huge
        // inputs without touching the rest of the string.
        if length(value) > max_bytes then
            _sgm_fail(label + " must be at most " + to_text(max_bytes) + " bytes")
        end
        if text.contains(value, SGM_NUL) then
            _sgm_fail(label + " must not contain a NUL character")
        end
        set sgm_rt_data to bytes.from_text(value)
        if _sgm_utf8_valid(sgm_rt_data, length(sgm_rt_data)) is no then
            _sgm_fail(label + " must be valid UTF-8 text")
        end
        // With at most max_bytes code points the byte copy is bounded by
        // 4*max_bytes; reject multi-byte expansions beyond the byte cap.
        if length(sgm_rt_data) > max_bytes then
            _sgm_fail(label + " must be at most " + to_text(max_bytes) + " bytes")
        end
        give back value
    end
    to _sgm_require_pattern(value, label)
        _sgm_require_text(value, label, SGM_MAX_PATTERN_BYTES)
        give back value
    end
    to _sgm_require_subject(value, label)
        _sgm_require_text(value, label, SGM_MAX_SUBJECT_BYTES)
        give back value
    end
    to _sgm_check_regex_size(expression)
        if length(bytes.from_text(expression)) > SGM_MAX_REGEX_BYTES then
            _sgm_fail("compiled glob regex exceeds the " + to_text(SGM_MAX_REGEX_BYTES) + " byte limit")
        end
        give back expression
    end
    to _sgm_append_regex_piece(pieces, piece, used)
        set sgm_arp_bytes to used + length(bytes.from_text(piece))
        if sgm_arp_bytes > SGM_MAX_REGEX_BYTES then
            _sgm_fail("compiled glob regex exceeds the " + to_text(SGM_MAX_REGEX_BYTES) + " byte limit")
        end
        give back {pieces: push(pieces, piece), bytes: sgm_arp_bytes}
    end
    to _sgm_check_regex_total(total)
        if total > SGM_MAX_REGEX_BYTES then
            _sgm_fail("compiled glob regex exceeds the " + to_text(SGM_MAX_REGEX_BYTES) + " byte limit")
        end
        give back total
    end
    to _sgm_require_list(value, label)
        if not is_list(value) then
            _sgm_fail(label + " must be a list")
        end
        give back value
    end
    to _sgm_byte_at(data, index, total)
        if index >= 0 and index < total then
            give back data[index]
        end
        give back -1
    end
    to _sgm_byte_slice(data, start, stop)
        set sgm_bs_result to []
        set sgm_bs_index to start
        while sgm_bs_index < stop
            append("sgm_bs_result", data[sgm_bs_index])
            set sgm_bs_index to sgm_bs_index + 1
        end
        give back sgm_bs_result
    end
    to _sgm_byte_text(data, start, stop)
        give back bytes.text(_sgm_byte_slice(data, start, stop))
    end
    to _sgm_char_stop(data, index, total)
        if index >= total then
            give back total
        end
        set sgm_cs_byte to data[index]
        if sgm_cs_byte < 128 then
            give back index + 1
        end
        set sgm_cs_width to 0
        if sgm_cs_byte >= 194 and sgm_cs_byte <= 223 then
            set sgm_cs_width to 2
        else if sgm_cs_byte >= 224 and sgm_cs_byte <= 239 then
            set sgm_cs_width to 3
        else if sgm_cs_byte >= 240 and sgm_cs_byte <= 244 then
            set sgm_cs_width to 4
        else
            give back index + 1
        end
        if index + sgm_cs_width > total then
            give back index + 1
        end
        if sgm_cs_byte is 224 and (data[index + 1] < 160 or data[index + 1] > 191) then
            give back index + 1
        end
        if sgm_cs_byte is 237 and (data[index + 1] < 128 or data[index + 1] > 159) then
            give back index + 1
        end
        if sgm_cs_byte is 240 and (data[index + 1] < 144 or data[index + 1] > 191) then
            give back index + 1
        end
        if sgm_cs_byte is 244 and (data[index + 1] < 128 or data[index + 1] > 143) then
            give back index + 1
        end
        set sgm_cs_offset to 1
        while sgm_cs_offset < sgm_cs_width
            set sgm_cs_next to data[index + sgm_cs_offset]
            if sgm_cs_next < 128 or sgm_cs_next > 191 then
                give back index + 1
            end
            set sgm_cs_offset to sgm_cs_offset + 1
        end
        give back index + sgm_cs_width
    end
    to _sgm_regex_escape(character)
        if text.contains(SGM_REGEX_SPECIAL, character) then
            give back "\\" + character
        end
        give back character
    end
    to _sgm_class_member(character)
        if character is "\\" then
            give back "\\\\"
        end
        if character is "]" then
            give back "\\]"
        end
        if character is "[" then
            give back "\\["
        end
        if character is "^" then
            give back "\\^"
        end
        if character is "&" then
            give back "\\&"
        end
        if character is "~" then
            give back "\\~"
        end
        give back character
    end
    to _sgm_class_escape(character)
        if character is "-" then
            give back "\\-"
        end
        give back _sgm_class_member(character)
    end
    to _sgm_class_is_endpoint(token)
        if token.character is "-" then
            give back no
        end
        if token.posix is yes then
            give back no
        end
        give back yes
    end
    to _sgm_parse_posix_class(data, position, total)
        if position + 1 >= total then
            give back nothing
        end
        if data[position + 1] is not 58 then
            give back nothing
        end
        set sgm_pp_start to position + 2
        set sgm_pp_index to sgm_pp_start
        while sgm_pp_index < total and sgm_pp_index - sgm_pp_start <= SGM_MAX_POSIX_NAME_LENGTH
            set sgm_pp_byte to data[sgm_pp_index]
            if sgm_pp_byte is 58 then
                break
            end
            if sgm_pp_byte < 97 or sgm_pp_byte > 122 then
                give back nothing
            end
            set sgm_pp_index to sgm_pp_index + 1
        end
        if sgm_pp_index >= total then
            give back nothing
        end
        if data[sgm_pp_index] is not 58 then
            give back nothing
        end
        if sgm_pp_index + 1 >= total then
            give back nothing
        end
        if data[sgm_pp_index + 1] is not 93 then
            give back nothing
        end
        set sgm_pp_name to _sgm_byte_text(data, sgm_pp_start, sgm_pp_index)
        if not (sgm_pp_name is in SGM_POSIX_CLASSES) then
            give back nothing
        end
        give back {text: "[:" + sgm_pp_name + ":]", next_index: sgm_pp_index + 2}
    end
    to _sgm_class_ascending(first, second)
        set sgm_ca_sorted to sort([first.character, second.character])
        if sgm_ca_sorted[0] is first.character then
            give back yes
        end
        give back no
    end
    to _sgm_class_range_has_slash(first, second)
        set sgm_crhs_sorted to sort([first.character, second.character, "/"])
        if sgm_crhs_sorted[1] is "/" then
            give back yes
        end
        give back no
    end
    to _sgm_posix_path_piece(token, safe_mode)
        if token is "[:ascii:]" then
            if safe_mode then
                give back "\\x00-\\x2e\\x30-\\x5b\\x5d-\\x7f"
            end
            give back "\\x00-\\x2e\\x30-\\x7f"
        end
        if token is "[:graph:]" then
            if safe_mode then
                give back "\\x21-\\x2e\\x30-\\x5b\\x5d-\\x7e"
            end
            give back "\\x21-\\x2e\\x30-\\x7e"
        end
        if token is "[:print:]" then
            if safe_mode then
                give back "\\x20-\\x2e\\x30-\\x5b\\x5d-\\x7e"
            end
            give back "\\x20-\\x2e\\x30-\\x7e"
        end
        if token is "[:punct:]" then
            if safe_mode then
                give back "\\x21-\\x2e\\x3a-\\x40\\x5b\\x5d-\\x60\\x7b-\\x7e"
            end
            give back "\\x21-\\x2e\\x3a-\\x40\\x5b-\\x60\\x7b-\\x7e"
        end
        give back token
    end
    to _sgm_path_star(safe_mode)
        if safe_mode then
            give back "[^/\\\\]*"
        end
        give back "[^/]*"
    end
    to _sgm_path_question(safe_mode)
        if safe_mode then
            give back "[^/\\\\]"
        end
        give back "[^/]"
    end
    to _sgm_path_class_prefix(safe_mode)
        if safe_mode then
            give back "^/\\\\"
        end
        give back "^/"
    end
    to _sgm_class_range_has_char(first, second, target)
        set sgm_crhc_sorted to sort([first, second, target])
        if sgm_crhc_sorted[1] is target then
            give back yes
        end
        give back no
    end
    to _sgm_class_range_pieces(first, second, safe_mode)
        set sgm_crrp_pieces to []
        set sgm_crrp_start to first.character
        set sgm_crrp_end to second.character
        set sgm_crrp_has_slash to _sgm_class_range_has_char(sgm_crrp_start, sgm_crrp_end, "/")
        set sgm_crrp_has_bs to no
        if safe_mode then
            set sgm_crrp_has_bs to _sgm_class_range_has_char(sgm_crrp_start, sgm_crrp_end, "\\")
        end
        if sgm_crrp_has_slash is no and sgm_crrp_has_bs is no then
            give back ["-"]
        end
        set sgm_crrp_cursor to sgm_crrp_start
        set sgm_crrp_done to no
        if sgm_crrp_has_slash is yes then
            if sgm_crrp_start is not "/" then
                if sgm_crrp_cursor is "." then
                    append("sgm_crrp_pieces", ".")
                else if sgm_crrp_cursor is not "/" then
                    append("sgm_crrp_pieces", _sgm_class_member(sgm_crrp_cursor) + "-.")
                end
            end
            if sgm_crrp_end is "/" then
                set sgm_crrp_done to yes
            else
                set sgm_crrp_cursor to "0"
            end
        end
        if sgm_crrp_done is no and sgm_crrp_has_bs is yes then
            if sgm_crrp_cursor is not "\\" then
                if sgm_crrp_cursor is "[" then
                    append("sgm_crrp_pieces", _sgm_class_member("["))
                else
                    append("sgm_crrp_pieces", _sgm_class_member(sgm_crrp_cursor) + "-" + _sgm_class_member("["))
                end
            end
            if sgm_crrp_end is "\\" then
                set sgm_crrp_done to yes
            else
                set sgm_crrp_cursor to "]"
            end
        end
        if sgm_crrp_done is no then
            if sgm_crrp_cursor is sgm_crrp_end then
                append("sgm_crrp_pieces", _sgm_class_member(sgm_crrp_cursor))
            else
                append("sgm_crrp_pieces", _sgm_class_member(sgm_crrp_cursor) + "-" + _sgm_class_member(sgm_crrp_end))
            end
        end
        give back sgm_crrp_pieces
    end
    to _sgm_parse_class(data, start, path_mode, safe_mode)
        set sgm_pc_total to length(data)
        set sgm_pc_position to start + 1
        if sgm_pc_position >= sgm_pc_total then
            give back nothing
        end
        set sgm_pc_probe to sgm_pc_position
        set sgm_pc_has_close to no
        while sgm_pc_probe < sgm_pc_total
            if data[sgm_pc_probe] is 92 then
                set sgm_pc_probe to _sgm_char_stop(data, sgm_pc_probe + 1, sgm_pc_total)
            else if data[sgm_pc_probe] is 93 then
                set sgm_pc_has_close to yes
                break
            else
                set sgm_pc_probe to _sgm_char_stop(data, sgm_pc_probe, sgm_pc_total)
            end
        end
        if sgm_pc_has_close is no then
            give back nothing
        end
        set sgm_pc_negated to no
        set sgm_pc_first to data[sgm_pc_position]
        if sgm_pc_first is 33 or sgm_pc_first is 94 then
            set sgm_pc_negated to yes
            set sgm_pc_position to sgm_pc_position + 1
        end
        set sgm_pc_tokens to []
        set sgm_pc_closed to no
        while sgm_pc_position < sgm_pc_total
            set sgm_pc_byte to data[sgm_pc_position]
            if sgm_pc_byte is 93 and length(sgm_pc_tokens) > 0 then
                set sgm_pc_closed to yes
                set sgm_pc_position to sgm_pc_position + 1
                break
            end
            if sgm_pc_byte is 92 then
                if sgm_pc_position + 1 < sgm_pc_total then
                    set sgm_pc_stop to _sgm_char_stop(data, sgm_pc_position + 1, sgm_pc_total)
                    set sgm_pc_tokens to push(sgm_pc_tokens, {character: _sgm_byte_text(data, sgm_pc_position + 1, sgm_pc_stop), escaped: yes, posix: no})
                    set sgm_pc_position to sgm_pc_stop
                else
                    set sgm_pc_tokens to push(sgm_pc_tokens, {character: "\\", escaped: no, posix: no})
                    set sgm_pc_position to sgm_pc_position + 1
                end
            else if sgm_pc_byte is 91 then
                set sgm_pc_posix to _sgm_parse_posix_class(data, sgm_pc_position, sgm_pc_total)
                if sgm_pc_posix is not nothing then
                    set sgm_pc_tokens to push(sgm_pc_tokens, {character: sgm_pc_posix.text, escaped: no, posix: yes})
                    set sgm_pc_position to sgm_pc_posix.next_index
                else
                    set sgm_pc_tokens to push(sgm_pc_tokens, {character: "[", escaped: no, posix: no})
                    set sgm_pc_position to sgm_pc_position + 1
                end
            else
                set sgm_pc_stop to _sgm_char_stop(data, sgm_pc_position, sgm_pc_total)
                set sgm_pc_tokens to push(sgm_pc_tokens, {character: _sgm_byte_text(data, sgm_pc_position, sgm_pc_stop), escaped: no, posix: no})
                set sgm_pc_position to sgm_pc_stop
            end
        end
        if not sgm_pc_closed then
            give back nothing
        end
        if length(sgm_pc_tokens) is 0 then
            give back nothing
        end
        set sgm_pc_pieces to []
        set sgm_pc_index to 0
        set sgm_pc_count to length(sgm_pc_tokens)
        set sgm_pc_skip_next to no
        while sgm_pc_index < sgm_pc_count
            if sgm_pc_skip_next then
                set sgm_pc_skip_next to no
                set sgm_pc_index to sgm_pc_index + 1
            else
                set sgm_pc_token to sgm_pc_tokens[sgm_pc_index]
                set sgm_pc_is_range to no
                if sgm_pc_token.character is "-" and sgm_pc_token.escaped is no then
                    if sgm_pc_index > 0 and sgm_pc_index + 1 < sgm_pc_count then
                        set sgm_pc_previous to sgm_pc_tokens[sgm_pc_index - 1]
                        set sgm_pc_next to sgm_pc_tokens[sgm_pc_index + 1]
                        if _sgm_class_is_endpoint(sgm_pc_previous) is yes and _sgm_class_is_endpoint(sgm_pc_next) is yes then
                            if _sgm_class_ascending(sgm_pc_previous, sgm_pc_next) is yes then
                                set sgm_pc_is_range to yes
                            end
                        end
                    end
                end
                set sgm_pc_skip_slash to no
                if path_mode and not sgm_pc_negated then
                    if sgm_pc_token.posix is no and sgm_pc_token.character is "/" then
                        set sgm_pc_skip_slash to yes
                    end
                    if safe_mode and sgm_pc_token.posix is no and sgm_pc_token.character is "\\" then
                        set sgm_pc_skip_slash to yes
                    end
                end
                if sgm_pc_is_range is yes then
                    set sgm_pc_previous to sgm_pc_tokens[sgm_pc_index - 1]
                    set sgm_pc_next to sgm_pc_tokens[sgm_pc_index + 1]
                    if path_mode and not sgm_pc_negated then
                        set sgm_pc_range_pieces to _sgm_class_range_pieces(sgm_pc_previous, sgm_pc_next, safe_mode)
                        if length(sgm_pc_range_pieces) is 1 and sgm_pc_range_pieces[0] is "-" then
                            append("sgm_pc_pieces", "-")
                        else
                            set sgm_pc_pieces to take(sgm_pc_pieces, length(sgm_pc_pieces) - 1)
                            for each sgm_pc_range_piece in sgm_pc_range_pieces
                                append("sgm_pc_pieces", sgm_pc_range_piece)
                            end
                            set sgm_pc_skip_next to yes
                        end
                    else
                        append("sgm_pc_pieces", "-")
                    end
                else if sgm_pc_skip_slash is yes then
                    // Positive classes in path mode never consume a separator.
                else if sgm_pc_token.posix is yes then
                    if path_mode and not sgm_pc_negated then
                        append("sgm_pc_pieces", _sgm_posix_path_piece(sgm_pc_token.character, safe_mode))
                    else
                        append("sgm_pc_pieces", sgm_pc_token.character)
                    end
                else if sgm_pc_token.character is "-" and sgm_pc_token.escaped is no then
                    append("sgm_pc_pieces", "\\-")
                else if sgm_pc_token.escaped is yes then
                    append("sgm_pc_pieces", _sgm_class_escape(sgm_pc_token.character))
                else
                    append("sgm_pc_pieces", _sgm_class_member(sgm_pc_token.character))
                end
                set sgm_pc_index to sgm_pc_index + 1
            end
        end
        set sgm_pc_prefix to ""
        if sgm_pc_negated then
            set sgm_pc_prefix to "^"
            if path_mode then
                set sgm_pc_prefix to _sgm_path_class_prefix(safe_mode)
            end
        end
        set sgm_pc_body to join(sgm_pc_pieces, "")
        if path_mode and not sgm_pc_negated and sgm_pc_body is "" then
            set sgm_pc_regex to "[^\\s\\S]"
        else
            set sgm_pc_regex to "[" + sgm_pc_prefix + sgm_pc_body + "]"
        end
        give back {regex: sgm_pc_regex, next_index: sgm_pc_position}
    end
    to _sgm_has_unclosed_brace(data, total)
        set sgm_ub_depth to 0
        set sgm_ub_index to 0
        while sgm_ub_index < total
            set sgm_ub_byte to data[sgm_ub_index]
            if sgm_ub_byte is 92 then
                set sgm_ub_index to _sgm_char_stop(data, sgm_ub_index + 1, total)
            else if sgm_ub_byte is 123 then
                set sgm_ub_depth to sgm_ub_depth + 1
                set sgm_ub_index to sgm_ub_index + 1
            else if sgm_ub_byte is 125 then
                if sgm_ub_depth > 0 then
                    set sgm_ub_depth to sgm_ub_depth - 1
                end
                set sgm_ub_index to sgm_ub_index + 1
            else
                set sgm_ub_index to _sgm_char_stop(data, sgm_ub_index, total)
            end
        end
        give back sgm_ub_depth > 0
    end
    to _sgm_simple_segments(pattern)
        set sgm_ss_data to bytes.from_text(pattern)
        set sgm_ss_total to length(sgm_ss_data)
        set sgm_ss_segments to []
        set sgm_ss_literal_start to 0
        set sgm_ss_index to 0
        while sgm_ss_index < sgm_ss_total
            set sgm_ss_byte to sgm_ss_data[sgm_ss_index]
            if sgm_ss_byte is 92 then
                set sgm_ss_index to _sgm_char_stop(sgm_ss_data, sgm_ss_index + 1, sgm_ss_total)
            else if sgm_ss_byte is 123 then
                if sgm_ss_index > sgm_ss_literal_start then
                    set sgm_ss_segments to push(sgm_ss_segments, {kind: "text", value: _sgm_byte_text(sgm_ss_data, sgm_ss_literal_start, sgm_ss_index)})
                end
                set sgm_ss_part_start to sgm_ss_index + 1
                set sgm_ss_part_index to sgm_ss_part_start
                set sgm_ss_parts to []
                set sgm_ss_closed to no
                while sgm_ss_part_index < sgm_ss_total
                    set sgm_ss_part_byte to sgm_ss_data[sgm_ss_part_index]
                    if sgm_ss_part_byte is 92 then
                        set sgm_ss_part_index to _sgm_char_stop(sgm_ss_data, sgm_ss_part_index + 1, sgm_ss_total)
                    else if sgm_ss_part_byte is 123 then
                        give back nothing
                    else if sgm_ss_part_byte is 125 then
                        set sgm_ss_parts to push(sgm_ss_parts, _sgm_byte_text(sgm_ss_data, sgm_ss_part_start, sgm_ss_part_index))
                        set sgm_ss_closed to yes
                        set sgm_ss_part_index to sgm_ss_part_index + 1
                        break
                    else if sgm_ss_part_byte is 44 then
                        set sgm_ss_parts to push(sgm_ss_parts, _sgm_byte_text(sgm_ss_data, sgm_ss_part_start, sgm_ss_part_index))
                        set sgm_ss_part_start to sgm_ss_part_index + 1
                        set sgm_ss_part_index to sgm_ss_part_index + 1
                    else
                        set sgm_ss_part_index to _sgm_char_stop(sgm_ss_data, sgm_ss_part_index, sgm_ss_total)
                    end
                end
                if not sgm_ss_closed then
                    give back nothing
                end
                set sgm_ss_segments to push(sgm_ss_segments, {kind: "group", parts: sgm_ss_parts})
                set sgm_ss_index to sgm_ss_part_index
                set sgm_ss_literal_start to sgm_ss_index
            else
                set sgm_ss_index to _sgm_char_stop(sgm_ss_data, sgm_ss_index, sgm_ss_total)
            end
            if length(sgm_ss_segments) > SGM_MAX_SEQUENCE_NODES then
                _sgm_fail("glob brace expansion exceeds the work budget")
            end
        end
        if sgm_ss_literal_start < sgm_ss_total then
            set sgm_ss_segments to push(sgm_ss_segments, {kind: "text", value: _sgm_byte_text(sgm_ss_data, sgm_ss_literal_start, sgm_ss_total)})
        end
        if length(sgm_ss_segments) > SGM_MAX_SEQUENCE_NODES then
            _sgm_fail("glob brace expansion exceeds the work budget")
        end
        give back {segments: sgm_ss_segments}
    end
    to _sgm_check_simple_budget(segments, budget)
        set sgm_cb_count to 1
        set sgm_cb_literal_bytes to 0
        for each sgm_cb_segment in segments
            if sgm_cb_segment.kind is "group" then
                set sgm_cb_count to sgm_cb_count * length(sgm_cb_segment.parts)
                if sgm_cb_count > SGM_MAX_ALTERNATIVES then
                    _sgm_fail("glob brace expansion exceeds the 10000 alternative limit")
                end
            else
                set sgm_cb_literal_bytes to sgm_cb_literal_bytes + length(bytes.from_text(sgm_cb_segment.value))
            end
        end
        set sgm_cb_steps to 0
        set sgm_cb_active to 1
        for each sgm_cb_segment in segments
            if sgm_cb_segment.kind is "group" then
                set sgm_cb_steps to sgm_cb_steps + sgm_cb_active * length(sgm_cb_segment.parts)
                set sgm_cb_active to sgm_cb_active * length(sgm_cb_segment.parts)
            else
                set sgm_cb_steps to sgm_cb_steps + sgm_cb_active
            end
            if sgm_cb_steps > SGM_MAX_EXPANSION_STEPS then
                _sgm_fail("glob brace expansion exceeds the step budget")
            end
        end
        set sgm_cb_total_bytes to sgm_cb_count * sgm_cb_literal_bytes
        for each sgm_cb_segment in segments
            if sgm_cb_segment.kind is "group" then
                set sgm_cb_part_bytes to 0
                for each sgm_cb_part in sgm_cb_segment.parts
                    set sgm_cb_part_bytes to sgm_cb_part_bytes + length(bytes.from_text(sgm_cb_part))
                end
                set sgm_cb_total_bytes to sgm_cb_total_bytes + math.floor(sgm_cb_count / length(sgm_cb_segment.parts)) * sgm_cb_part_bytes
            end
        end
        if sgm_cb_total_bytes > SGM_MAX_EXPANSION_BYTES then
            _sgm_fail("glob brace expansion exceeds the byte budget")
        end
        set sgm_cb_results to 1
        set sgm_cb_length_sum to 0
        set sgm_cb_work to 0
        for each sgm_cb_segment in segments
            if sgm_cb_segment.kind is "group" then
                set sgm_cb_part_count to length(sgm_cb_segment.parts)
                set sgm_cb_part_bytes to 0
                for each sgm_cb_part in sgm_cb_segment.parts
                    set sgm_cb_part_bytes to sgm_cb_part_bytes + length(bytes.from_text(sgm_cb_part))
                end
                set sgm_cb_length_sum to sgm_cb_part_count * sgm_cb_length_sum + sgm_cb_results * sgm_cb_part_bytes
                set sgm_cb_results to sgm_cb_results * sgm_cb_part_count
            else
                set sgm_cb_text_bytes to length(bytes.from_text(sgm_cb_segment.value))
                set sgm_cb_length_sum to sgm_cb_length_sum + sgm_cb_results * sgm_cb_text_bytes
            end
            set sgm_cb_delta to sgm_cb_length_sum
            set sgm_cb_work to sgm_cb_work + sgm_cb_delta
            if sgm_cb_work > SGM_MAX_EXPANSION_WORK then
                _sgm_fail("glob brace expansion exceeds the work budget")
            end
            set budget to _sgm_budget_work(budget, sgm_cb_delta)
        end
        give back budget
    end
    to _sgm_ast_append(nodes, combos, total_bytes, node)
        if length(nodes) >= SGM_MAX_SEQUENCE_NODES then
            _sgm_fail("glob brace expansion exceeds the work budget")
        end
        set sgm_aa_combos to combos * node.combos
        set sgm_aa_bytes to node.combos * total_bytes + combos * node.bytes
        if sgm_aa_combos > SGM_MAX_ALTERNATIVES then
            _sgm_fail("glob brace expansion exceeds the 10000 alternative limit")
        end
        if sgm_aa_bytes > SGM_MAX_EXPANSION_BYTES then
            _sgm_fail("glob brace expansion exceeds the byte budget")
        end
        give back {nodes: push(nodes, node), combos: sgm_aa_combos, bytes: sgm_aa_bytes}
    end
    to _sgm_ast_flush(nodes, combos, total_bytes, pending_text)
        if pending_text is "" then
            give back {nodes: nodes, combos: combos, bytes: total_bytes}
        end
        set sgm_af_node to {kind: "text", options: [pending_text], combos: 1, bytes: length(bytes.from_text(pending_text))}
        give back _sgm_ast_append(nodes, combos, total_bytes, sgm_af_node)
    end
    to _sgm_ast_sequence(nodes, combos, total_bytes, budget)
        if length(nodes) is 0 then
            give back {options: [""], combos: 1, bytes: 0, steps: 0, budget: budget}
        end
        if length(nodes) is 1 then
            give back {options: nodes[0].options, combos: combos, bytes: total_bytes, steps: 0, budget: budget}
        end
        set sgm_as_steps to 0
        set sgm_as_projected to 1
        for each sgm_as_node in nodes
            set sgm_as_steps to sgm_as_steps + sgm_as_projected * length(sgm_as_node.options)
            if sgm_as_steps > SGM_MAX_EXPANSION_STEPS then
                _sgm_fail("glob brace expansion exceeds the step budget")
            end
            set budget to _sgm_budget_work(budget, sgm_as_projected)
            set sgm_as_projected to sgm_as_projected * length(sgm_as_node.options)
        end
        set sgm_as_results to [""]
        set sgm_as_work to 0
        for each sgm_as_node in nodes
            set sgm_as_next to []
            for each sgm_as_result in sgm_as_results
                for each sgm_as_option in sgm_as_node.options
                    set sgm_as_piece_cost to length(bytes.from_text(sgm_as_result)) + length(bytes.from_text(sgm_as_option))
                    set sgm_as_work to sgm_as_work + sgm_as_piece_cost
                    if sgm_as_work > SGM_MAX_EXPANSION_WORK then
                        _sgm_fail("glob brace expansion exceeds the work budget")
                    end
                    set budget to _sgm_budget_work(budget, sgm_as_piece_cost)
                    set sgm_as_next to push(sgm_as_next, sgm_as_result + sgm_as_option)
                end
            end
            set sgm_as_results to sgm_as_next
        end
        give back {options: sgm_as_results, combos: combos, bytes: total_bytes, steps: sgm_as_steps, budget: budget}
    end
    to _sgm_ast_finish_part(nodes, combos, total_bytes, pending_text, budget)
        set sgm_ap_flushed to _sgm_ast_flush(nodes, combos, total_bytes, pending_text)
        give back _sgm_ast_sequence(sgm_ap_flushed.nodes, sgm_ap_flushed.combos, sgm_ap_flushed.bytes, budget)
    end
    to _sgm_has_brace(data, total)
        set sgm_hb_index to 0
        while sgm_hb_index < total
            set sgm_hb_byte to data[sgm_hb_index]
            if sgm_hb_byte is 92 then
                set sgm_hb_index to _sgm_char_stop(data, sgm_hb_index + 1, total)
            else if sgm_hb_byte is 123 then
                give back yes
            else
                set sgm_hb_index to _sgm_char_stop(data, sgm_hb_index, total)
            end
        end
        give back no
    end
    to _sgm_expand_braces(pattern, budget)
        set sgm_eb_data to bytes.from_text(pattern)
        set sgm_eb_total to length(sgm_eb_data)
        set budget to _sgm_budget_work(budget, sgm_eb_total)
        if _sgm_has_brace(sgm_eb_data, sgm_eb_total) is no then
            give back {options: [pattern], budget: budget}
        end
        if _sgm_has_unclosed_brace(sgm_eb_data, sgm_eb_total) then
            give back {options: [pattern], budget: budget}
        end
        set sgm_eb_stack to collections.deque([])
        set sgm_eb_nodes to []
        set sgm_eb_combos to 1
        set sgm_eb_bytes to 0
        set sgm_eb_chunks to []
        set sgm_eb_parts to []
        set sgm_eb_parts_combos to 0
        set sgm_eb_parts_bytes to 0
        set sgm_eb_steps to 0
        set sgm_eb_index to 0
        while sgm_eb_index < sgm_eb_total
            set sgm_eb_byte to sgm_eb_data[sgm_eb_index]
            if sgm_eb_byte is 92 then
                set sgm_eb_stop to _sgm_char_stop(sgm_eb_data, sgm_eb_index + 1, sgm_eb_total)
                append("sgm_eb_chunks", _sgm_byte_text(sgm_eb_data, sgm_eb_index, sgm_eb_stop))
                set sgm_eb_index to sgm_eb_stop
            else if sgm_eb_byte is 123 then
                set sgm_eb_flushed to _sgm_ast_flush(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, text.join(sgm_eb_chunks, ""))
                set sgm_eb_nodes to sgm_eb_flushed.nodes
                set sgm_eb_combos to sgm_eb_flushed.combos
                set sgm_eb_bytes to sgm_eb_flushed.bytes
                set sgm_eb_chunks to []
                set sgm_eb_frame to {nodes: sgm_eb_nodes, combos: sgm_eb_combos, bytes: sgm_eb_bytes, parts: sgm_eb_parts, parts_combos: sgm_eb_parts_combos, parts_bytes: sgm_eb_parts_bytes}
                set sgm_eb_stack to collections.push_right(sgm_eb_stack, sgm_eb_frame)
                set sgm_eb_nodes to []
                set sgm_eb_combos to 1
                set sgm_eb_bytes to 0
                set sgm_eb_parts to []
                set sgm_eb_parts_combos to 0
                set sgm_eb_parts_bytes to 0
                set sgm_eb_index to sgm_eb_index + 1
            else if sgm_eb_byte is 44 and length(sgm_eb_stack) > 0 then
                set sgm_eb_finished to _sgm_ast_finish_part(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, text.join(sgm_eb_chunks, ""), budget)
                set budget to sgm_eb_finished.budget
                set sgm_eb_steps to sgm_eb_steps + sgm_eb_finished.steps
                if sgm_eb_steps > SGM_MAX_EXPANSION_STEPS then
                    _sgm_fail("glob brace expansion exceeds the step budget")
                end
                set sgm_eb_parts to push(sgm_eb_parts, sgm_eb_finished.options)
                set sgm_eb_parts_combos to sgm_eb_parts_combos + sgm_eb_finished.combos
                set sgm_eb_parts_bytes to sgm_eb_parts_bytes + sgm_eb_finished.bytes
                if sgm_eb_parts_combos > SGM_MAX_ALTERNATIVES then
                    _sgm_fail("glob brace expansion exceeds the 10000 alternative limit")
                end
                if sgm_eb_parts_bytes > SGM_MAX_EXPANSION_BYTES then
                    _sgm_fail("glob brace expansion exceeds the byte budget")
                end
                set sgm_eb_nodes to []
                set sgm_eb_combos to 1
                set sgm_eb_bytes to 0
                set sgm_eb_chunks to []
                set sgm_eb_index to sgm_eb_index + 1
            else if sgm_eb_byte is 125 and length(sgm_eb_stack) > 0 then
                set sgm_eb_finished to _sgm_ast_finish_part(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, text.join(sgm_eb_chunks, ""), budget)
                set budget to sgm_eb_finished.budget
                set sgm_eb_steps to sgm_eb_steps + sgm_eb_finished.steps
                if sgm_eb_steps > SGM_MAX_EXPANSION_STEPS then
                    _sgm_fail("glob brace expansion exceeds the step budget")
                end
                set sgm_eb_parts to push(sgm_eb_parts, sgm_eb_finished.options)
                set sgm_eb_parts_combos to sgm_eb_parts_combos + sgm_eb_finished.combos
                set sgm_eb_parts_bytes to sgm_eb_parts_bytes + sgm_eb_finished.bytes
                if sgm_eb_parts_combos > SGM_MAX_ALTERNATIVES then
                    _sgm_fail("glob brace expansion exceeds the 10000 alternative limit")
                end
                if sgm_eb_parts_bytes > SGM_MAX_EXPANSION_BYTES then
                    _sgm_fail("glob brace expansion exceeds the byte budget")
                end
                if length(sgm_eb_parts) is 1 then
                    set sgm_eb_group_options to sgm_eb_parts[0]
                else
                    set sgm_eb_group_options to []
                    for each sgm_eb_part_options in sgm_eb_parts
                        for each sgm_eb_part_option in sgm_eb_part_options
                            set sgm_eb_group_options to push(sgm_eb_group_options, sgm_eb_part_option)
                        end
                    end
                    set sgm_eb_steps to sgm_eb_steps + sgm_eb_parts_combos
                    if sgm_eb_steps > SGM_MAX_EXPANSION_STEPS then
                        _sgm_fail("glob brace expansion exceeds the step budget")
                    end
                end
                set sgm_eb_group to {kind: "group", options: sgm_eb_group_options, combos: sgm_eb_parts_combos, bytes: sgm_eb_parts_bytes}
                set sgm_eb_popped to collections.pop_right(sgm_eb_stack)
                set sgm_eb_frame to sgm_eb_popped.value
                set sgm_eb_stack to sgm_eb_popped.deque
                set sgm_eb_nodes to sgm_eb_frame.nodes
                set sgm_eb_combos to sgm_eb_frame.combos
                set sgm_eb_bytes to sgm_eb_frame.bytes
                set sgm_eb_parts to sgm_eb_frame.parts
                set sgm_eb_parts_combos to sgm_eb_frame.parts_combos
                set sgm_eb_parts_bytes to sgm_eb_frame.parts_bytes
                set sgm_eb_appended to _sgm_ast_append(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, sgm_eb_group)
                set sgm_eb_nodes to sgm_eb_appended.nodes
                set sgm_eb_combos to sgm_eb_appended.combos
                set sgm_eb_bytes to sgm_eb_appended.bytes
                set sgm_eb_chunks to []
                set sgm_eb_index to sgm_eb_index + 1
            else
                set sgm_eb_stop to _sgm_char_stop(sgm_eb_data, sgm_eb_index, sgm_eb_total)
                append("sgm_eb_chunks", _sgm_byte_text(sgm_eb_data, sgm_eb_index, sgm_eb_stop))
                set sgm_eb_index to sgm_eb_stop
            end
        end
        set sgm_eb_finished to _sgm_ast_finish_part(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, text.join(sgm_eb_chunks, ""), budget)
        set budget to sgm_eb_finished.budget
        set sgm_eb_steps to sgm_eb_steps + sgm_eb_finished.steps
        if sgm_eb_steps > SGM_MAX_EXPANSION_STEPS then
            _sgm_fail("glob brace expansion exceeds the step budget")
        end
        give back {options: sgm_eb_finished.options, budget: budget}
    end
    to _sgm_glob_body(data, path_mode, safe_mode)
        set sgm_gb_total to length(data)
        set sgm_gb_pieces to []
        set sgm_gb_bytes to 0
        set sgm_gb_last_close to -1
        set sgm_gb_scan to 0
        while sgm_gb_scan < sgm_gb_total
            set sgm_gb_scan_byte to data[sgm_gb_scan]
            if sgm_gb_scan_byte is 92 then
                set sgm_gb_scan to _sgm_char_stop(data, sgm_gb_scan + 1, sgm_gb_total)
            else
                if sgm_gb_scan_byte is 93 then
                    set sgm_gb_last_close to sgm_gb_scan
                end
                set sgm_gb_scan to _sgm_char_stop(data, sgm_gb_scan, sgm_gb_total)
            end
        end
        set sgm_gb_index to 0
        while sgm_gb_index < sgm_gb_total
            set sgm_gb_byte to data[sgm_gb_index]
            if sgm_gb_byte is 92 then
                if sgm_gb_index + 1 < sgm_gb_total then
                    set sgm_gb_stop to _sgm_char_stop(data, sgm_gb_index + 1, sgm_gb_total)
                    set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, _sgm_regex_escape(_sgm_byte_text(data, sgm_gb_index + 1, sgm_gb_stop)), sgm_gb_bytes)
                    set sgm_gb_pieces to sgm_gb_added.pieces
                    set sgm_gb_bytes to sgm_gb_added.bytes
                    set sgm_gb_index to sgm_gb_stop
                else
                    set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "\\\\", sgm_gb_bytes)
                    set sgm_gb_pieces to sgm_gb_added.pieces
                    set sgm_gb_bytes to sgm_gb_added.bytes
                    set sgm_gb_index to sgm_gb_index + 1
                end
            else if sgm_gb_byte is 42 then
                set sgm_gb_stars to 0
                while _sgm_byte_at(data, sgm_gb_index, sgm_gb_total) is 42
                    set sgm_gb_stars to sgm_gb_stars + 1
                    set sgm_gb_index to sgm_gb_index + 1
                end
                if sgm_gb_stars >= 2 then
                    if _sgm_byte_at(data, sgm_gb_index, sgm_gb_total) is 47 then
                        if safe_mode then
                            set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "(?:[\\s\\S]*[/\\\\])?", sgm_gb_bytes)
                        else
                            set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "(?:[\\s\\S]*/)?", sgm_gb_bytes)
                        end
                        set sgm_gb_pieces to sgm_gb_added.pieces
                        set sgm_gb_bytes to sgm_gb_added.bytes
                        set sgm_gb_index to sgm_gb_index + 1
                    else
                        set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "[\\s\\S]*", sgm_gb_bytes)
                        set sgm_gb_pieces to sgm_gb_added.pieces
                        set sgm_gb_bytes to sgm_gb_added.bytes
                    end
                else
                    if path_mode then
                        set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, _sgm_path_star(safe_mode), sgm_gb_bytes)
                    else
                        set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "[\\s\\S]*", sgm_gb_bytes)
                    end
                    set sgm_gb_pieces to sgm_gb_added.pieces
                    set sgm_gb_bytes to sgm_gb_added.bytes
                end
            else if sgm_gb_byte is 63 then
                if path_mode then
                    set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, _sgm_path_question(safe_mode), sgm_gb_bytes)
                else
                    set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "[\\s\\S]", sgm_gb_bytes)
                end
                set sgm_gb_pieces to sgm_gb_added.pieces
                set sgm_gb_bytes to sgm_gb_added.bytes
                set sgm_gb_index to sgm_gb_index + 1
            else if sgm_gb_byte is 91 then
                if sgm_gb_index >= sgm_gb_last_close then
                    set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "\\[", sgm_gb_bytes)
                    set sgm_gb_pieces to sgm_gb_added.pieces
                    set sgm_gb_bytes to sgm_gb_added.bytes
                    set sgm_gb_index to sgm_gb_index + 1
                else
                    set sgm_gb_parsed to _sgm_parse_class(data, sgm_gb_index, path_mode, safe_mode)
                    if sgm_gb_parsed is nothing then
                        set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "\\[", sgm_gb_bytes)
                        set sgm_gb_pieces to sgm_gb_added.pieces
                        set sgm_gb_bytes to sgm_gb_added.bytes
                        set sgm_gb_index to sgm_gb_index + 1
                    else
                        set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, sgm_gb_parsed.regex, sgm_gb_bytes)
                        set sgm_gb_pieces to sgm_gb_added.pieces
                        set sgm_gb_bytes to sgm_gb_added.bytes
                        set sgm_gb_index to sgm_gb_parsed.next_index
                    end
                end
            else
                set sgm_gb_stop to _sgm_char_stop(data, sgm_gb_index, sgm_gb_total)
                set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, _sgm_regex_escape(_sgm_byte_text(data, sgm_gb_index, sgm_gb_stop)), sgm_gb_bytes)
                set sgm_gb_pieces to sgm_gb_added.pieces
                set sgm_gb_bytes to sgm_gb_added.bytes
                set sgm_gb_index to sgm_gb_stop
            end
        end
        give back join(sgm_gb_pieces, "")
    end
    to _sgm_compile_expanded(expanded, path_mode, safe_mode, budget)
        set sgm_cx_parts to []
        set sgm_cx_bytes to 0
        set sgm_cx_index to 0
        set sgm_cx_count to length(expanded)
        while sgm_cx_index < sgm_cx_count
            set sgm_cx_data to bytes.from_text(expanded[sgm_cx_index])
            set sgm_cx_body to _sgm_glob_body(sgm_cx_data, path_mode, safe_mode)
            set sgm_cx_body_bytes to length(bytes.from_text(sgm_cx_body))
            if sgm_cx_count is 1 then
                _sgm_check_regex_total(sgm_cx_body_bytes + 2)
            else
                set sgm_cx_projected to sgm_cx_bytes + sgm_cx_body_bytes
                if sgm_cx_index > 0 then
                    set sgm_cx_projected to sgm_cx_projected + 1
                end
                _sgm_check_regex_total(sgm_cx_projected + 6)
                set sgm_cx_bytes to sgm_cx_projected
            end
            set budget to _sgm_budget_work(budget, length(sgm_cx_data) + sgm_cx_body_bytes + 1)
            set sgm_cx_parts to push(sgm_cx_parts, sgm_cx_body)
            set sgm_cx_index to sgm_cx_index + 1
        end
        if sgm_cx_count is 1 then
            give back {regex: "^" + sgm_cx_parts[0] + "$", budget: budget}
        end
        give back {regex: "^(?:" + join(sgm_cx_parts, "|") + ")$", budget: budget}
    end
    to _sgm_plain_part(value)
        if text.contains(value, "*") or text.contains(value, "?") or text.contains(value, "[") or text.contains(value, "]") or text.contains(value, "\\") or text.contains(value, "{") or text.contains(value, "}") then
            give back no
        end
        give back yes
    end
    to _sgm_piece_brackets_closed(value)
        set sgm_pbc_data to bytes.from_text(value)
        set sgm_pbc_total to length(sgm_pbc_data)
        set sgm_pbc_index to 0
        while sgm_pbc_index < sgm_pbc_total
            set sgm_pbc_byte to sgm_pbc_data[sgm_pbc_index]
            if sgm_pbc_byte is 92 then
                set sgm_pbc_index to _sgm_char_stop(sgm_pbc_data, sgm_pbc_index + 1, sgm_pbc_total)
            else if sgm_pbc_byte is 91 then
                set sgm_pbc_parsed to _sgm_parse_class(sgm_pbc_data, sgm_pbc_index, no, no)
                if sgm_pbc_parsed is nothing then
                    give back no
                end
                set sgm_pbc_index to sgm_pbc_parsed.next_index
            else
                set sgm_pbc_index to _sgm_char_stop(sgm_pbc_data, sgm_pbc_index, sgm_pbc_total)
            end
        end
        give back yes
    end
    to _sgm_group_can_be_empty(group)
        for each sgm_gce_part in group.parts
            if sgm_gce_part is "" then
                give back yes
            end
        end
        give back no
    end
    to _sgm_star_bridge(segments, start)
        set sgm_sb_index to start
        set sgm_sb_total to length(segments)
        while sgm_sb_index < sgm_sb_total
            set sgm_sb_segment to segments[sgm_sb_index]
            if sgm_sb_segment.kind is "group" then
                if _sgm_group_can_be_empty(sgm_sb_segment) is no then
                    give back no
                end
                set sgm_sb_index to sgm_sb_index + 1
            else
                if starts_with(sgm_sb_segment.value, "*") then
                    give back yes
                end
                give back no
            end
        end
        give back no
    end
    to _sgm_compile_direct(pattern, path_mode, safe_mode, budget)
        set budget to _sgm_budget_work(budget, length(pattern) + 1)
        set sgm_cd_simple to _sgm_simple_segments(pattern)
        if sgm_cd_simple is nothing then
            give back {regex: nothing, budget: budget}
        end
        for each sgm_cd_segment in sgm_cd_simple.segments
            if sgm_cd_segment.kind is "group" then
                for each sgm_cd_part in sgm_cd_segment.parts
                    if _sgm_plain_part(sgm_cd_part) is no then
                        give back {regex: nothing, budget: budget}
                    end
                end
            else
                set sgm_cd_data to bytes.from_text(sgm_cd_segment.value)
                if _sgm_piece_brackets_closed(sgm_cd_segment.value) is no then
                    give back {regex: nothing, budget: budget}
                end
                if length(sgm_cd_data) > 0 then
                    set sgm_cd_last to sgm_cd_data[length(sgm_cd_data) - 1]
                    if sgm_cd_last is 92 then
                        give back {regex: nothing, budget: budget}
                    end
                end
            end
        end
        set budget to _sgm_check_simple_budget(sgm_cd_simple.segments, budget)
        set sgm_cd_pieces to []
        set sgm_cd_bytes to 0
        set sgm_cd_index to 0
        while sgm_cd_index < length(sgm_cd_simple.segments)
            set sgm_cd_segment to sgm_cd_simple.segments[sgm_cd_index]
            if sgm_cd_segment.kind is "group" then
                set budget to _sgm_budget_work(budget, 1)
                set sgm_cd_parts to []
                set sgm_cd_parts_bytes to 0
                for each sgm_cd_part in sgm_cd_segment.parts
                    set sgm_cd_body to _sgm_glob_body(bytes.from_text(sgm_cd_part), path_mode, safe_mode)
                    set sgm_cd_parts_bytes to sgm_cd_parts_bytes + length(bytes.from_text(sgm_cd_body))
                    set sgm_cd_parts to push(sgm_cd_parts, sgm_cd_body)
                end
                set sgm_cd_separators to 0
                if length(sgm_cd_parts) > 0 then
                    set sgm_cd_separators to length(sgm_cd_parts) - 1
                end
                set sgm_cd_group_bytes to 4 + sgm_cd_parts_bytes + sgm_cd_separators
                _sgm_check_regex_total(sgm_cd_bytes + sgm_cd_group_bytes)
                set sgm_cd_added to _sgm_append_regex_piece(sgm_cd_pieces, "(?:" + join(sgm_cd_parts, "|") + ")", sgm_cd_bytes)
                set sgm_cd_pieces to sgm_cd_added.pieces
                set sgm_cd_bytes to sgm_cd_added.bytes
            else
                if sgm_cd_index + 1 < length(sgm_cd_simple.segments) then
                    set sgm_cd_next to sgm_cd_simple.segments[sgm_cd_index + 1]
                    if sgm_cd_next.kind is "group" then
                        if ends_with(sgm_cd_segment.value, "**") then
                            give back {regex: nothing, budget: budget}
                        end
                        if ends_with(sgm_cd_segment.value, "*") and _sgm_star_bridge(sgm_cd_simple.segments, sgm_cd_index + 1) then
                            give back {regex: nothing, budget: budget}
                        end
                    end
                end
                set sgm_cd_added to _sgm_append_regex_piece(sgm_cd_pieces, _sgm_glob_body(bytes.from_text(sgm_cd_segment.value), path_mode, safe_mode), sgm_cd_bytes)
                set sgm_cd_pieces to sgm_cd_added.pieces
                set sgm_cd_bytes to sgm_cd_added.bytes
                set budget to _sgm_budget_work(budget, length(bytes.from_text(sgm_cd_segment.value)) + 1)
            end
            set sgm_cd_index to sgm_cd_index + 1
        end
        _sgm_check_regex_total(sgm_cd_bytes + 2)
        give back {regex: "^" + join(sgm_cd_pieces, "") + "$", budget: budget}
    end
    to _sgm_direct_alternatives(pattern, budget)
        set sgm_da_simple to _sgm_simple_segments(pattern)
        if sgm_da_simple is nothing then
            _sgm_fail("glob direct alternatives require balanced brace groups")
        end
        set budget to _sgm_check_simple_budget(sgm_da_simple.segments, budget)
        set sgm_da_results to [""]
        set sgm_da_work to 0
        for each sgm_da_segment in sgm_da_simple.segments
            set sgm_da_next to []
            if sgm_da_segment.kind is "group" then
                for each sgm_da_result in sgm_da_results
                    for each sgm_da_part in sgm_da_segment.parts
                        set sgm_da_piece_cost to length(bytes.from_text(sgm_da_result)) + length(bytes.from_text(sgm_da_part))
                        set sgm_da_work to sgm_da_work + sgm_da_piece_cost
                        if sgm_da_work > SGM_MAX_EXPANSION_WORK then
                            _sgm_fail("glob brace expansion exceeds the work budget")
                        end
                        set budget to _sgm_budget_work(budget, sgm_da_piece_cost)
                        set sgm_da_next to push(sgm_da_next, sgm_da_result + sgm_da_part)
                    end
                end
            else
                for each sgm_da_result in sgm_da_results
                    set sgm_da_piece_cost to length(bytes.from_text(sgm_da_result)) + length(bytes.from_text(sgm_da_segment.value))
                    set sgm_da_work to sgm_da_work + sgm_da_piece_cost
                    if sgm_da_work > SGM_MAX_EXPANSION_WORK then
                        _sgm_fail("glob brace expansion exceeds the work budget")
                    end
                    set budget to _sgm_budget_work(budget, sgm_da_piece_cost)
                    set sgm_da_next to push(sgm_da_next, sgm_da_result + sgm_da_segment.value)
                end
            end
            set sgm_da_results to sgm_da_next
        end
        give back {alternatives: sgm_da_results, budget: budget}
    end
    to _sgm_path_dot_segment(data, start, stop)
        set sgm_pds_pieces to []
        set sgm_pds_index to start
        while sgm_pds_index < stop
            if data[sgm_pds_index] is 92 then
                if sgm_pds_index + 1 < stop then
                    set sgm_pds_next to _sgm_char_stop(data, sgm_pds_index + 1, stop)
                    append("sgm_pds_pieces", _sgm_byte_text(data, sgm_pds_index + 1, sgm_pds_next))
                    set sgm_pds_index to sgm_pds_next
                else
                    append("sgm_pds_pieces", "\\")
                    set sgm_pds_index to sgm_pds_index + 1
                end
            else
                set sgm_pds_next to _sgm_char_stop(data, sgm_pds_index, stop)
                append("sgm_pds_pieces", _sgm_byte_text(data, sgm_pds_index, sgm_pds_next))
                set sgm_pds_index to sgm_pds_next
            end
        end
        set sgm_pds_text to join(sgm_pds_pieces, "")
        if sgm_pds_text is "." then
            give back yes
        end
        if sgm_pds_text is ".." then
            give back yes
        end
        give back no
    end
    to _sgm_windows_drive_prefix(data, total)
        if total < 2 then
            give back no
        end
        set sgm_wdp_first to data[0]
        if not ((sgm_wdp_first >= 65 and sgm_wdp_first <= 90) or (sgm_wdp_first >= 97 and sgm_wdp_first <= 122)) then
            give back no
        end
        if data[1] is not 58 then
            give back no
        end
        give back yes
    end
    to _sgm_ascii_lower(value)
        set sgm_al_data to bytes.from_text(value)
        set sgm_al_total to length(sgm_al_data)
        set sgm_al_result to []
        set sgm_al_index to 0
        while sgm_al_index < sgm_al_total
            set sgm_al_byte to sgm_al_data[sgm_al_index]
            if sgm_al_byte >= 65 and sgm_al_byte <= 90 then
                set sgm_al_byte to sgm_al_byte + 32
            end
            append("sgm_al_result", sgm_al_byte)
            set sgm_al_index to sgm_al_index + 1
        end
        give back bytes.text(sgm_al_result)
    end
    to _sgm_windows_device_name(segment)
        set sgm_wdn_data to bytes.from_text(segment)
        set sgm_wdn_total to length(sgm_wdn_data)
        set sgm_wdn_base_end to sgm_wdn_total
        set sgm_wdn_index to 0
        while sgm_wdn_index < sgm_wdn_total
            if sgm_wdn_data[sgm_wdn_index] is 46 then
                set sgm_wdn_base_end to sgm_wdn_index
                break
            end
            set sgm_wdn_index to sgm_wdn_index + 1
        end
        while sgm_wdn_base_end > 0
            if sgm_wdn_data[sgm_wdn_base_end - 1] is not 32 then
                break
            end
            set sgm_wdn_base_end to sgm_wdn_base_end - 1
        end
        set sgm_wdn_base to _sgm_ascii_lower(_sgm_byte_text(sgm_wdn_data, 0, sgm_wdn_base_end))
        if sgm_wdn_base is in SGM_WINDOWS_DEVICE_NAMES then
            give back yes
        end
        give back no
    end
    to _sgm_path_segment_windows_safe(data, start, stop, is_pattern)
        if stop <= start then
            give back yes
        end
        set sgm_psw_chars to []
        set sgm_psw_dynamic to no
        set sgm_psw_last_close to -1
        if is_pattern then
            set sgm_psw_scan to start
            while sgm_psw_scan < stop
                if data[sgm_psw_scan] is 92 then
                    set sgm_psw_scan to _sgm_char_stop(data, sgm_psw_scan + 1, stop)
                else
                    if data[sgm_psw_scan] is 93 then
                        set sgm_psw_last_close to sgm_psw_scan
                    end
                    set sgm_psw_scan to _sgm_char_stop(data, sgm_psw_scan, stop)
                end
            end
        end
        set sgm_psw_index to start
        while sgm_psw_index < stop
            set sgm_psw_byte to data[sgm_psw_index]
            if is_pattern and sgm_psw_byte is 92 then
                if sgm_psw_index + 1 < stop then
                    set sgm_psw_next to _sgm_char_stop(data, sgm_psw_index + 1, stop)
                    append("sgm_psw_chars", _sgm_byte_text(data, sgm_psw_index + 1, sgm_psw_next))
                    set sgm_psw_index to sgm_psw_next
                else
                    append("sgm_psw_chars", "\\")
                    set sgm_psw_index to sgm_psw_index + 1
                end
            else if is_pattern and sgm_psw_byte is 91 then
                if sgm_psw_index < sgm_psw_last_close then
                    set sgm_psw_class to _sgm_parse_class(data, sgm_psw_index, yes, yes)
                    if sgm_psw_class is nothing then
                        append("sgm_psw_chars", "[")
                        set sgm_psw_index to sgm_psw_index + 1
                    else
                        set sgm_psw_dynamic to yes
                        set sgm_psw_index to sgm_psw_class.next_index
                    end
                else
                    append("sgm_psw_chars", "[")
                    set sgm_psw_index to sgm_psw_index + 1
                end
            else
                if sgm_psw_byte is 58 then
                    give back no
                end
                if is_pattern and (sgm_psw_byte is 42 or sgm_psw_byte is 63 or sgm_psw_byte is 123 or sgm_psw_byte is 125) then
                    set sgm_psw_dynamic to yes
                end
                set sgm_psw_next to _sgm_char_stop(data, sgm_psw_index, stop)
                append("sgm_psw_chars", _sgm_byte_text(data, sgm_psw_index, sgm_psw_next))
                set sgm_psw_index to sgm_psw_next
            end
        end
        set sgm_psw_text to join(sgm_psw_chars, "")
        set sgm_psw_bytes to bytes.from_text(sgm_psw_text)
        set sgm_psw_total to length(sgm_psw_bytes)
        if sgm_psw_total > 0 then
            // Windows strips trailing dots and spaces. Reject segments that
            // canonicalize to the current directory or a parent traversal.
            set sgm_psw_trim to sgm_psw_total
            while sgm_psw_trim > 0
                set sgm_psw_last to sgm_psw_bytes[sgm_psw_trim - 1]
                if sgm_psw_last is not 46 then
                    if sgm_psw_last is not 32 then
                        break
                    end
                end
                set sgm_psw_trim to sgm_psw_trim - 1
            end
            if sgm_psw_trim is 0 then
                // An all-dots segment of length one or two is "." or "..".
                // Longer all-dot names (e.g. "...") are ordinary POSIX file
                // names and stay allowed; any other segment that trims away
                // (e.g. only spaces or trailing-space dots) is rejected.
                if sgm_psw_total < 3 then
                    give back no
                end
                set sgm_psw_dot_only to yes
                set sgm_psw_dot_index to 0
                while sgm_psw_dot_index < sgm_psw_total
                    if sgm_psw_bytes[sgm_psw_dot_index] is not 46 then
                        set sgm_psw_dot_only to no
                        break
                    end
                    set sgm_psw_dot_index to sgm_psw_dot_index + 1
                end
                if sgm_psw_dot_only is no then
                    give back no
                end
            end
            if sgm_psw_trim is 1 then
                if sgm_psw_bytes[0] is 46 then
                    give back no
                end
            end
            if sgm_psw_trim is 2 then
                if sgm_psw_bytes[0] is 46 and sgm_psw_bytes[1] is 46 then
                    give back no
                end
            end
        end
        if sgm_psw_dynamic is no then
            if _sgm_windows_device_name(sgm_psw_text) is yes then
                give back no
            end
        end
        give back yes
    end
    to _sgm_path_pattern_safe(pattern)
        set sgm_pps_data to bytes.from_text(pattern)
        set sgm_pps_total to length(sgm_pps_data)
        if sgm_pps_total is 0 then
            give back yes
        end
        if sgm_pps_data[0] is 47 then
            give back no
        end
        if sgm_pps_data[0] is 92 then
            // A leading backslash that escapes a glob metacharacter is an
            // ordinary literal escape, not a Windows rooted separator. Keep
            // rejecting non-metacharacter and separator escapes such as "\a",
            // "\\server" and "\/".
            if sgm_pps_total < 2 then
                give back no
            end
            set sgm_pps_escaped to sgm_pps_data[1]
            if not (sgm_pps_escaped is 42 or sgm_pps_escaped is 63 or sgm_pps_escaped is 91 or sgm_pps_escaped is 93 or sgm_pps_escaped is 123 or sgm_pps_escaped is 125) then
                give back no
            end
        end
        if _sgm_windows_drive_prefix(sgm_pps_data, sgm_pps_total) is yes then
            give back no
        end
        set sgm_pps_last_close to -1
        set sgm_pps_scan to 0
        while sgm_pps_scan < sgm_pps_total
            if sgm_pps_data[sgm_pps_scan] is 92 then
                set sgm_pps_scan to _sgm_char_stop(sgm_pps_data, sgm_pps_scan + 1, sgm_pps_total)
            else
                if sgm_pps_data[sgm_pps_scan] is 93 then
                    set sgm_pps_last_close to sgm_pps_scan
                end
                set sgm_pps_scan to _sgm_char_stop(sgm_pps_data, sgm_pps_scan, sgm_pps_total)
            end
        end
        set sgm_pps_start to 0
        set sgm_pps_index to 0
        while sgm_pps_index < sgm_pps_total
            set sgm_pps_byte to sgm_pps_data[sgm_pps_index]
            if sgm_pps_byte is 92 then
                if sgm_pps_index + 1 >= sgm_pps_total then
                    // A trailing backslash is a literal separator; trailing
                    // separators are allowed only after a safe segment.
                    if sgm_pps_index - sgm_pps_start is 0 then
                        give back no
                    end
                    if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_index) is yes then
                        give back no
                    end
                    if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, yes) is no then
                        give back no
                    end
                    set sgm_pps_start to sgm_pps_total
                    set sgm_pps_index to sgm_pps_total
                else
                    set sgm_pps_next_stop to _sgm_char_stop(sgm_pps_data, sgm_pps_index + 1, sgm_pps_total)
                    set sgm_pps_next_byte to sgm_pps_data[sgm_pps_index + 1]
                    if sgm_pps_next_byte is 92 or sgm_pps_next_byte is 47 then
                        // Escaped backslash or slash is still a literal path
                        // separator; validate the segment before it.
                        if sgm_pps_index - sgm_pps_start is 0 then
                            give back no
                        end
                        if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_index) is yes then
                            give back no
                        end
                        if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, yes) is no then
                            give back no
                        end
                        set sgm_pps_start to sgm_pps_next_stop
                        set sgm_pps_index to sgm_pps_next_stop
                    else
                        set sgm_pps_index to sgm_pps_next_stop
                    end
                end
            else if sgm_pps_byte is 47 then
                if sgm_pps_index - sgm_pps_start is 0 then
                    give back no
                end
                if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_index) is yes then
                    give back no
                end
                if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, yes) is no then
                    give back no
                end
                set sgm_pps_start to sgm_pps_index + 1
                set sgm_pps_index to sgm_pps_index + 1
            else if sgm_pps_byte is 91 then
                // Parse bracket classes atomically: slash and dot bytes inside
                // a class are not path separators or literal dot segments.
                if sgm_pps_index < sgm_pps_last_close then
                    set sgm_pps_class to _sgm_parse_class(sgm_pps_data, sgm_pps_index, yes, yes)
                    if sgm_pps_class is nothing then
                        set sgm_pps_index to _sgm_char_stop(sgm_pps_data, sgm_pps_index, sgm_pps_total)
                    else
                        set sgm_pps_index to sgm_pps_class.next_index
                    end
                else
                    set sgm_pps_index to _sgm_char_stop(sgm_pps_data, sgm_pps_index, sgm_pps_total)
                end
            else
                set sgm_pps_index to _sgm_char_stop(sgm_pps_data, sgm_pps_index, sgm_pps_total)
            end
        end
        if sgm_pps_start < sgm_pps_total then
            if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_total) is yes then
                give back no
            end
            if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_total, yes) is no then
                give back no
            end
        end
        give back yes
    end
    to _sgm_path_subject_safe(subject)
        set sgm_pss_data to bytes.from_text(subject)
        set sgm_pss_total to length(sgm_pss_data)
        if sgm_pss_total is 0 then
            give back yes
        end
        if sgm_pss_data[0] is 47 or sgm_pss_data[0] is 92 then
            give back no
        end
        if _sgm_windows_drive_prefix(sgm_pss_data, sgm_pss_total) is yes then
            give back no
        end
        set sgm_pss_start to 0
        set sgm_pss_index to 0
        while sgm_pss_index < sgm_pss_total
            if sgm_pss_data[sgm_pss_index] is 47 or sgm_pss_data[sgm_pss_index] is 92 then
                set sgm_pss_length to sgm_pss_index - sgm_pss_start
                if sgm_pss_length is 0 then
                    give back no
                end
                if sgm_pss_length is 1 then
                    if sgm_pss_data[sgm_pss_start] is 46 then
                        give back no
                    end
                else if sgm_pss_length is 2 then
                    if sgm_pss_data[sgm_pss_start] is 46 then
                        if sgm_pss_data[sgm_pss_start + 1] is 46 then
                            give back no
                        end
                    end
                end
                if _sgm_path_segment_windows_safe(sgm_pss_data, sgm_pss_start, sgm_pss_index, no) is no then
                    give back no
                end
                set sgm_pss_start to sgm_pss_index + 1
                set sgm_pss_index to sgm_pss_index + 1
            else
                set sgm_pss_index to _sgm_char_stop(sgm_pss_data, sgm_pss_index, sgm_pss_total)
            end
        end
        if sgm_pss_start < sgm_pss_total then
            set sgm_pss_length to sgm_pss_total - sgm_pss_start
            if sgm_pss_length is 1 then
                if sgm_pss_data[sgm_pss_start] is 46 then
                    give back no
                end
            else if sgm_pss_length is 2 then
                if sgm_pss_data[sgm_pss_start] is 46 then
                    if sgm_pss_data[sgm_pss_start + 1] is 46 then
                        give back no
                    end
                end
            end
            if _sgm_path_segment_windows_safe(sgm_pss_data, sgm_pss_start, sgm_pss_total, no) is no then
                give back no
            end
        end
        give back yes
    end
    to _sgm_compile_expression_work(pattern, safe_mode, budget)
        _sgm_require_pattern(pattern, "glob pattern")
        if safe_mode then
            if _sgm_path_pattern_safe(pattern) is no then
                _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
            end
        end
        set sgm_ce_path_mode to text.contains(pattern, "/") or safe_mode
        set sgm_ce_direct_result to _sgm_compile_direct(pattern, sgm_ce_path_mode, safe_mode, budget)
        set budget to sgm_ce_direct_result.budget
        set sgm_ce_direct to sgm_ce_direct_result.regex
        if sgm_ce_direct is not nothing then
            if safe_mode then
                set sgm_ce_alt_result to _sgm_direct_alternatives(pattern, budget)
                set budget to sgm_ce_alt_result.budget
                for each sgm_ce_alternative in sgm_ce_alt_result.alternatives
                    if _sgm_path_pattern_safe(sgm_ce_alternative) is no then
                        _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
                    end
                end
            end
            give back {regex: _sgm_check_regex_size(sgm_ce_direct), budget: budget}
        end
        set sgm_ce_expand_result to _sgm_expand_braces(pattern, budget)
        set budget to sgm_ce_expand_result.budget
        set sgm_ce_expanded to sgm_ce_expand_result.options
        if safe_mode then
            for each sgm_ce_alternative in sgm_ce_expanded
                if _sgm_path_pattern_safe(sgm_ce_alternative) is no then
                    _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
                end
            end
        end
        set sgm_ce_compile_result to _sgm_compile_expanded(sgm_ce_expanded, sgm_ce_path_mode, safe_mode, budget)
        give back {regex: _sgm_check_regex_size(sgm_ce_compile_result.regex), budget: sgm_ce_compile_result.budget}
    end
    to _sgm_compile_expression(pattern, safe_mode, budget)
        _sgm_require_pattern(pattern, "glob pattern")
        set budget to _sgm_budget_pattern(budget, pattern)
        give back _sgm_compile_expression_work(pattern, safe_mode, budget)
    end
    to _sgm_bracket_scan(data, start)
        set sgm_bsc_total to length(data)
        set sgm_bsc_position to start + 1
        if sgm_bsc_position < sgm_bsc_total then
            if data[sgm_bsc_position] is 33 or data[sgm_bsc_position] is 94 then
                set sgm_bsc_position to sgm_bsc_position + 1
            end
        end
        set sgm_bsc_tokens to 0
        set sgm_bsc_malformed to no
        while sgm_bsc_position < sgm_bsc_total
            set sgm_bsc_byte to data[sgm_bsc_position]
            if sgm_bsc_byte is 93 and sgm_bsc_tokens > 0 then
                if sgm_bsc_malformed then
                    give back {valid: no, next_index: sgm_bsc_position + 1}
                end
                give back {valid: yes, next_index: sgm_bsc_position + 1}
            end
            if sgm_bsc_byte is 92 then
                if sgm_bsc_position + 1 < sgm_bsc_total then
                    set sgm_bsc_position to _sgm_char_stop(data, sgm_bsc_position + 1, sgm_bsc_total)
                    set sgm_bsc_tokens to sgm_bsc_tokens + 1
                else
                    set sgm_bsc_tokens to sgm_bsc_tokens + 1
                    set sgm_bsc_position to sgm_bsc_position + 1
                end
            else if sgm_bsc_byte is 91 then
                set sgm_bsc_posix to _sgm_parse_posix_class(data, sgm_bsc_position, sgm_bsc_total)
                if sgm_bsc_posix is nothing then
                    if sgm_bsc_position + 1 < sgm_bsc_total then
                        if data[sgm_bsc_position + 1] is 58 then
                            set sgm_bsc_malformed to yes
                        end
                    end
                    set sgm_bsc_tokens to sgm_bsc_tokens + 1
                    set sgm_bsc_position to sgm_bsc_position + 1
                else
                    set sgm_bsc_tokens to sgm_bsc_tokens + 1
                    set sgm_bsc_position to sgm_bsc_posix.next_index
                end
            else
                set sgm_bsc_position to _sgm_char_stop(data, sgm_bsc_position, sgm_bsc_total)
                set sgm_bsc_tokens to sgm_bsc_tokens + 1
            end
        end
        give back {valid: no, next_index: start + 1}
    end
    to _sgm_is_pattern(pattern)
        _sgm_require_pattern(pattern, "glob pattern")
        set sgm_ip_data to bytes.from_text(pattern)
        set sgm_ip_total to length(sgm_ip_data)
        set sgm_ip_braces_literal to _sgm_has_unclosed_brace(sgm_ip_data, sgm_ip_total)
        set sgm_ip_last_close to -1
        set sgm_ip_walk to 0
        while sgm_ip_walk < sgm_ip_total
            if sgm_ip_data[sgm_ip_walk] is 92 then
                set sgm_ip_walk to _sgm_char_stop(sgm_ip_data, sgm_ip_walk + 1, sgm_ip_total)
            else
                if sgm_ip_data[sgm_ip_walk] is 93 then
                    set sgm_ip_last_close to sgm_ip_walk
                end
                set sgm_ip_walk to _sgm_char_stop(sgm_ip_data, sgm_ip_walk, sgm_ip_total)
            end
        end
        set sgm_ip_index to 0
        while sgm_ip_index < sgm_ip_total
            set sgm_ip_byte to sgm_ip_data[sgm_ip_index]
            if sgm_ip_byte is 92 then
                set sgm_ip_index to _sgm_char_stop(sgm_ip_data, sgm_ip_index + 1, sgm_ip_total)
            else if sgm_ip_byte is 42 or sgm_ip_byte is 63 then
                give back yes
            else if sgm_ip_byte is 91 then
                if sgm_ip_index < sgm_ip_last_close then
                    set sgm_ip_scan to _sgm_bracket_scan(sgm_ip_data, sgm_ip_index)
                    if sgm_ip_scan.valid is yes then
                        give back yes
                    end
                    set sgm_ip_index to sgm_ip_scan.next_index
                else
                    set sgm_ip_index to _sgm_char_stop(sgm_ip_data, sgm_ip_index, sgm_ip_total)
                end
            else if sgm_ip_byte is 123 and sgm_ip_braces_literal is no then
                give back yes
            else
                set sgm_ip_index to _sgm_char_stop(sgm_ip_data, sgm_ip_index, sgm_ip_total)
            end
        end
        give back no
    end
    to _sgm_record_fields(value, label, budget)
        if not is_record(value) then
            _sgm_fail(label + " must be a compiled glob record")
        end
        if not ("pattern" is in keys(value)) then
            _sgm_fail(label + " must contain a pattern field; raw regex records are not accepted")
        end
        set sgm_rf_pattern to collections.field(value, "pattern")
        _sgm_require_pattern(sgm_rf_pattern, label + " pattern")
        set budget to _sgm_budget_pattern(budget, sgm_rf_pattern)
        set sgm_rf_safe to no
        if "path_safe" is in keys(value) then
            if collections.field(value, "path_safe") is yes then
                set sgm_rf_safe to yes
            end
        end
        set sgm_rf_regex to nothing
        if "regex" is in keys(value) then
            set sgm_rf_regex to collections.field(value, "regex")
            _sgm_require_text(sgm_rf_regex, label + " regex", SGM_MAX_REGEX_BYTES)
            _sgm_check_regex_size(sgm_rf_regex)
            set sgm_rf_expected_result to _sgm_compile_expression_work(sgm_rf_pattern, sgm_rf_safe, budget)
            set budget to sgm_rf_expected_result.budget
            if sgm_rf_regex is not sgm_rf_expected_result.regex then
                _sgm_fail(label + " regex does not agree with its pattern")
            end
        end
        give back {pattern: sgm_rf_pattern, regex: sgm_rf_regex, safe: sgm_rf_safe, budget: budget}
    end
    to _sgm_expression_from(value, label, requested_safe, budget)
        if is_record(value) then
            set sgm_ef_fields to _sgm_record_fields(value, label, budget)
            set budget to sgm_ef_fields.budget
            set sgm_ef_safe to sgm_ef_fields.safe or requested_safe
            if sgm_ef_fields.regex is not nothing and sgm_ef_safe is sgm_ef_fields.safe then
                give back {regex: sgm_ef_fields.regex, safe: sgm_ef_safe, budget: budget}
            end
            set sgm_ef_compiled to _sgm_compile_expression_work(sgm_ef_fields.pattern, sgm_ef_safe, budget)
            give back {regex: sgm_ef_compiled.regex, safe: sgm_ef_safe, budget: sgm_ef_compiled.budget}
        end
        _sgm_require_pattern(value, label)
        set sgm_ef_compiled to _sgm_compile_expression(value, requested_safe, budget)
        give back {regex: sgm_ef_compiled.regex, safe: requested_safe, budget: sgm_ef_compiled.budget}
    end
    to _sgm_regex_complexity(expression)
        set sgm_rc_data to bytes.from_text(expression)
        set sgm_rc_total to length(sgm_rc_data)
        set sgm_rc_index to 0
        set sgm_rc_in_class to no
        set sgm_rc_branch_factor to 1
        set sgm_rc_branch_stars to 0
        set sgm_rc_has_alt to no
        set sgm_rc_stack to []
        while sgm_rc_index < sgm_rc_total
            set sgm_rc_byte to sgm_rc_data[sgm_rc_index]
            if sgm_rc_in_class then
                if sgm_rc_byte is 92 then
                    if sgm_rc_index + 1 < sgm_rc_total then
                        set sgm_rc_index to sgm_rc_index + 2
                    else
                        set sgm_rc_index to sgm_rc_index + 1
                    end
                else
                    if sgm_rc_byte is 93 then
                        set sgm_rc_in_class to no
                    end
                    set sgm_rc_index to sgm_rc_index + 1
                end
            else if sgm_rc_byte is 92 then
                if sgm_rc_index + 1 < sgm_rc_total then
                    set sgm_rc_index to sgm_rc_index + 2
                else
                    set sgm_rc_index to sgm_rc_index + 1
                end
            else if sgm_rc_byte is 91 then
                set sgm_rc_in_class to yes
                set sgm_rc_index to sgm_rc_index + 1
            else if sgm_rc_byte is 40 then
                // Each frame tracks the branch state outside the group and
                // the maxima seen across the group's alternation branches.
                set sgm_rc_stack to push(sgm_rc_stack, {outer_factor: sgm_rc_branch_factor, outer_stars: sgm_rc_branch_stars, max_factor: 0, max_stars: 0, branches: 1})
                set sgm_rc_branch_factor to 1
                set sgm_rc_branch_stars to 0
                set sgm_rc_index to sgm_rc_index + 1
                if sgm_rc_index + 1 < sgm_rc_total then
                    if sgm_rc_data[sgm_rc_index] is 63 and sgm_rc_data[sgm_rc_index + 1] is 58 then
                        set sgm_rc_index to sgm_rc_index + 2
                    end
                end
            else if sgm_rc_byte is 124 then
                if length(sgm_rc_stack) > 0 then
                    set sgm_rc_top to sgm_rc_stack[length(sgm_rc_stack) - 1]
                    set sgm_rc_new_max_factor to sgm_rc_top.max_factor
                    if sgm_rc_branch_factor > sgm_rc_new_max_factor then
                        set sgm_rc_new_max_factor to sgm_rc_branch_factor
                    end
                    set sgm_rc_new_max_stars to sgm_rc_top.max_stars
                    if sgm_rc_branch_stars > sgm_rc_new_max_stars then
                        set sgm_rc_new_max_stars to sgm_rc_branch_stars
                    end
                    set sgm_rc_stack to chain(take(sgm_rc_stack, length(sgm_rc_stack) - 1), [{outer_factor: sgm_rc_top.outer_factor, outer_stars: sgm_rc_top.outer_stars, max_factor: sgm_rc_new_max_factor, max_stars: sgm_rc_new_max_stars, branches: sgm_rc_top.branches + 1}])
                    set sgm_rc_branch_factor to 1
                    set sgm_rc_branch_stars to 0
                    set sgm_rc_has_alt to yes
                else
                    set sgm_rc_branch_factor to sgm_rc_branch_factor * 2
                    if sgm_rc_branch_factor > 1000000000 then
                        set sgm_rc_branch_factor to 1000000001
                    end
                    set sgm_rc_has_alt to yes
                end
                set sgm_rc_index to sgm_rc_index + 1
            else if sgm_rc_byte is 41 then
                if length(sgm_rc_stack) > 0 then
                    set sgm_rc_top to sgm_rc_stack[length(sgm_rc_stack) - 1]
                    set sgm_rc_group_max_factor to sgm_rc_top.max_factor
                    if sgm_rc_branch_factor > sgm_rc_group_max_factor then
                        set sgm_rc_group_max_factor to sgm_rc_branch_factor
                    end
                    set sgm_rc_group_max_stars to sgm_rc_top.max_stars
                    if sgm_rc_branch_stars > sgm_rc_group_max_stars then
                        set sgm_rc_group_max_stars to sgm_rc_branch_stars
                    end
                    set sgm_rc_stack to take(sgm_rc_stack, length(sgm_rc_stack) - 1)
                    set sgm_rc_group_factor to sgm_rc_group_max_factor * sgm_rc_top.branches
                    if sgm_rc_group_factor > 1000000000 then
                        set sgm_rc_group_factor to 1000000001
                    end
                    set sgm_rc_branch_factor to sgm_rc_top.outer_factor * sgm_rc_group_factor
                    if sgm_rc_branch_factor > 1000000000 then
                        set sgm_rc_branch_factor to 1000000001
                    end
                    set sgm_rc_branch_stars to sgm_rc_top.outer_stars + sgm_rc_group_max_stars
                    if sgm_rc_top.branches > 1 then
                        set sgm_rc_has_alt to yes
                    end
                end
                set sgm_rc_index to sgm_rc_index + 1
            else
                if sgm_rc_byte is 42 then
                    set sgm_rc_branch_stars to sgm_rc_branch_stars + 1
                end
                set sgm_rc_index to sgm_rc_index + 1
            end
        end
        if sgm_rc_branch_factor > 1000000000 then
            set sgm_rc_branch_factor to 1000000001
        end
        set sgm_rc_factor to sgm_rc_branch_factor * (1 + sgm_rc_branch_stars)
        if sgm_rc_factor > 1000000000 then
            set sgm_rc_factor to 1000000001
        end
        set sgm_rc_literal to _sgm_regex_literal_bound(sgm_rc_data)
        set sgm_rc_common to _sgm_regex_common_literal_bound(sgm_rc_data)
        give back {factor: sgm_rc_factor, stars: sgm_rc_branch_stars, literal: sgm_rc_literal, common_literal: sgm_rc_common, regex_bytes: sgm_rc_total}
    end
    to _sgm_regex_literal_bound(data)
        // Maximum literal bytes along any alternation branch, including
        // literals before the first group and after the last group. Regex
        // metacharacters, quantifiers and character classes are not literal
        // bytes; escaped regex punctuation reflects one literal byte.
        set sgm_rl_total to length(data)
        set sgm_rl_index to 0
        set sgm_rl_literal to 0
        set sgm_rl_stack to []
        while sgm_rl_index < sgm_rl_total
            set sgm_rl_byte to data[sgm_rl_index]
            if sgm_rl_byte is 92 then
                set sgm_rl_literal to sgm_rl_literal + 1
                if sgm_rl_index + 1 < sgm_rl_total then
                    set sgm_rl_index to sgm_rl_index + 2
                else
                    set sgm_rl_index to sgm_rl_index + 1
                end
            else if sgm_rl_byte is 91 then
                // Skip character classes as a single predicate; the class
                // source bytes are accounted for by regex_bytes instead.
                set sgm_rl_index to sgm_rl_index + 1
                while sgm_rl_index < sgm_rl_total
                    if data[sgm_rl_index] is 92 then
                        if sgm_rl_index + 1 < sgm_rl_total then
                            set sgm_rl_index to sgm_rl_index + 2
                        else
                            set sgm_rl_index to sgm_rl_index + 1
                        end
                    else if data[sgm_rl_index] is 93 then
                        set sgm_rl_index to sgm_rl_index + 1
                        break
                    else
                        set sgm_rl_index to sgm_rl_index + 1
                    end
                end
            else if sgm_rl_byte is 40 then
                set sgm_rl_stack to push(sgm_rl_stack, {base_lit: sgm_rl_literal, max_lit: 0})
                set sgm_rl_literal to 0
                set sgm_rl_index to sgm_rl_index + 1
                if sgm_rl_index + 1 < sgm_rl_total then
                    if data[sgm_rl_index] is 63 and data[sgm_rl_index + 1] is 58 then
                        set sgm_rl_index to sgm_rl_index + 2
                    end
                end
            else if sgm_rl_byte is 124 then
                if length(sgm_rl_stack) > 0 then
                    set sgm_rl_top to sgm_rl_stack[length(sgm_rl_stack) - 1]
                    if sgm_rl_literal > sgm_rl_top.max_lit then
                        set sgm_rl_stack to chain(take(sgm_rl_stack, length(sgm_rl_stack) - 1), [{base_lit: sgm_rl_top.base_lit, max_lit: sgm_rl_literal}])
                    end
                    set sgm_rl_literal to 0
                end
                set sgm_rl_index to sgm_rl_index + 1
            else if sgm_rl_byte is 41 then
                if length(sgm_rl_stack) > 0 then
                    set sgm_rl_top to sgm_rl_stack[length(sgm_rl_stack) - 1]
                    set sgm_rl_group_max to sgm_rl_top.max_lit
                    if sgm_rl_literal > sgm_rl_group_max then
                        set sgm_rl_group_max to sgm_rl_literal
                    end
                    set sgm_rl_stack to take(sgm_rl_stack, length(sgm_rl_stack) - 1)
                    set sgm_rl_literal to sgm_rl_top.base_lit + sgm_rl_group_max
                end
                set sgm_rl_index to sgm_rl_index + 1
            else
                if sgm_rl_byte is 43 or sgm_rl_byte is 63 or sgm_rl_byte is 94 or sgm_rl_byte is 36 or sgm_rl_byte is 42 then
                    set sgm_rl_index to sgm_rl_index + 1
                else
                    set sgm_rl_literal to sgm_rl_literal + 1
                    set sgm_rl_index to sgm_rl_index + 1
                end
            end
        end
        give back sgm_rl_literal
    end
    to _sgm_regex_common_literal_bound(data)
        // Literal bytes outside any group are shared by every alternation
        // branch and must be charged once, not multiplied by the branch count.
        set sgm_rcl_total to length(data)
        set sgm_rcl_index to 0
        set sgm_rcl_depth to 0
        set sgm_rcl_common to 0
        while sgm_rcl_index < sgm_rcl_total
            set sgm_rcl_byte to data[sgm_rcl_index]
            if sgm_rcl_byte is 92 then
                if sgm_rcl_depth is 0 then
                    set sgm_rcl_common to sgm_rcl_common + 1
                end
                if sgm_rcl_index + 1 < sgm_rcl_total then
                    set sgm_rcl_index to sgm_rcl_index + 2
                else
                    set sgm_rcl_index to sgm_rcl_index + 1
                end
            else if sgm_rcl_byte is 91 then
                set sgm_rcl_index to sgm_rcl_index + 1
                while sgm_rcl_index < sgm_rcl_total
                    if data[sgm_rcl_index] is 92 then
                        if sgm_rcl_index + 1 < sgm_rcl_total then
                            set sgm_rcl_index to sgm_rcl_index + 2
                        else
                            set sgm_rcl_index to sgm_rcl_index + 1
                        end
                    else if data[sgm_rcl_index] is 93 then
                        set sgm_rcl_index to sgm_rcl_index + 1
                        break
                    else
                        set sgm_rcl_index to sgm_rcl_index + 1
                    end
                end
            else if sgm_rcl_byte is 40 then
                set sgm_rcl_depth to sgm_rcl_depth + 1
                set sgm_rcl_index to sgm_rcl_index + 1
                if sgm_rcl_index + 1 < sgm_rcl_total then
                    if data[sgm_rcl_index] is 63 and data[sgm_rcl_index + 1] is 58 then
                        set sgm_rcl_index to sgm_rcl_index + 2
                    end
                end
            else if sgm_rcl_byte is 41 then
                if sgm_rcl_depth > 0 then
                    set sgm_rcl_depth to sgm_rcl_depth - 1
                end
                set sgm_rcl_index to sgm_rcl_index + 1
            else
                if sgm_rcl_byte is 43 or sgm_rcl_byte is 63 or sgm_rcl_byte is 94 or sgm_rcl_byte is 36 or sgm_rcl_byte is 42 or sgm_rcl_byte is 124 then
                    set sgm_rcl_index to sgm_rcl_index + 1
                else
                    if sgm_rcl_depth is 0 then
                        set sgm_rcl_common to sgm_rcl_common + 1
                    end
                    set sgm_rcl_index to sgm_rcl_index + 1
                end
            end
        end
        give back sgm_rcl_common
    end
    to _sgm_match_work_estimate(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal)
        // With unbounded wildcards the engine can retry each literal byte at
        // every subject position (subject x literal backtracking), multiplied
        // by alternation branches. Without wildcards, regex matching is
        // linear-ish; shared prefix/suffix literals are charged once while
        // per-branch literals scale with the alternation factor, and the full
        // regex length is always included.
        if stars > 0 then
            give back factor * (subject_bytes + 1) * (literal_bytes + 1) + regex_bytes
        end
        set sgm_mwe_branch to literal_bytes - common_literal
        if sgm_mwe_branch < 0 then
            set sgm_mwe_branch to 0
        end
        give back subject_bytes + common_literal + factor * (sgm_mwe_branch + 1) + regex_bytes
    end
    to _sgm_list_work_estimate(factor, stars, subject_bytes, literal_bytes)
        // Aggregate list accounting keeps the historical per-candidate charge;
        // full backtracking/literal and allocation budgets are enforced by
        // _sgm_check_match_metrics on every attempted match.
        if stars > 0 then
            give back factor * (subject_bytes + literal_bytes)
        end
        give back subject_bytes + factor * literal_bytes
    end
    to _sgm_star_allocation_work(stars, subject_bytes)
        // Number of ways subject bytes can be allocated across `stars`
        // unbounded wildcards: C(subject + stars - 1, stars - 1). Evaluate the
        // binomial incrementally and stop as soon as the budget is exceeded.
        if stars < 2 then
            give back 1
        end
        set sgm_saw_n to subject_bytes + stars - 1
        set sgm_saw_r to stars - 1
        if subject_bytes < sgm_saw_r then
            set sgm_saw_r to subject_bytes
        end
        set sgm_saw_value to 1
        set sgm_saw_index to 1
        while sgm_saw_index <= sgm_saw_r
            set sgm_saw_value to sgm_saw_value * (sgm_saw_n - sgm_saw_r + sgm_saw_index) / sgm_saw_index
            if sgm_saw_value > SGM_MAX_MATCH_WORK then
                give back SGM_MAX_MATCH_WORK + 1
            end
            set sgm_saw_index to sgm_saw_index + 1
        end
        give back sgm_saw_value
    end
    to _sgm_check_match_metrics(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal)
        if _sgm_match_work_estimate(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal) > SGM_MAX_MATCH_WORK then
            _sgm_fail("glob match exceeds the work budget")
        end
        // Sequence of unbounded wildcards creates split/allocation ambiguity
        // in a backtracking engine. Charge the bounded binomial allocation
        // count instead of rejecting every pattern with a fixed star count.
        if _sgm_star_allocation_work(stars, subject_bytes) > SGM_MAX_MATCH_WORK then
            _sgm_fail("glob match exceeds the work budget")
        end
    end
    to _sgm_check_match_work(expression, subject)
        set sgm_cmw_complexity to _sgm_regex_complexity(expression)
        set sgm_cmw_bytes to length(bytes.from_text(subject))
        _sgm_check_match_metrics(sgm_cmw_complexity.factor, sgm_cmw_complexity.stars, sgm_cmw_bytes, sgm_cmw_complexity.literal, sgm_cmw_complexity.regex_bytes, sgm_cmw_complexity.common_literal)
    end
    to _sgm_regex_matches_checked(expression, subject, safe_mode, factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal)
        if safe_mode and _sgm_path_subject_safe(subject) is no then
            give back no
        end
        _sgm_check_match_metrics(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal)
        if regex.is_match(subject, expression) then
            give back yes
        end
        give back no
    end
    to _sgm_regex_matches(expression, subject, safe_mode)
        set sgm_rm_complexity to _sgm_regex_complexity(expression)
        set sgm_rm_bytes to length(bytes.from_text(subject))
        give back _sgm_regex_matches_checked(expression, subject, safe_mode, sgm_rm_complexity.factor, sgm_rm_complexity.stars, sgm_rm_bytes, sgm_rm_complexity.literal, sgm_rm_complexity.regex_bytes, sgm_rm_complexity.common_literal)
    end
    to _sgm_compiled_record(pattern, safe_mode, budget)
        _sgm_require_pattern(pattern, "glob pattern")
        set budget to _sgm_budget_pattern(budget, pattern)
        if safe_mode and _sgm_path_pattern_safe(pattern) is no then
            _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
        end
        set sgm_cr_path_mode to text.contains(pattern, "/") or safe_mode
        set sgm_cr_direct_result to _sgm_compile_direct(pattern, sgm_cr_path_mode, safe_mode, budget)
        set budget to sgm_cr_direct_result.budget
        set sgm_cr_regex to sgm_cr_direct_result.regex
        if sgm_cr_regex is not nothing then
            set sgm_cr_alt_result to _sgm_direct_alternatives(pattern, budget)
            set budget to sgm_cr_alt_result.budget
            set sgm_cr_alternatives to sgm_cr_alt_result.alternatives
            if safe_mode then
                for each sgm_cr_alternative in sgm_cr_alternatives
                    if _sgm_path_pattern_safe(sgm_cr_alternative) is no then
                        _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
                    end
                end
            end
            _sgm_check_regex_size(sgm_cr_regex)
            give back {result: {pattern: pattern, regex: sgm_cr_regex, path_mode: sgm_cr_path_mode, path_safe: safe_mode, alternatives: sgm_cr_alternatives}, budget: budget}
        end
        set sgm_cr_expand_result to _sgm_expand_braces(pattern, budget)
        set budget to sgm_cr_expand_result.budget
        set sgm_cr_expanded to sgm_cr_expand_result.options
        if safe_mode then
            for each sgm_cr_alternative in sgm_cr_expanded
                if _sgm_path_pattern_safe(sgm_cr_alternative) is no then
                    _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
                end
            end
        end
        set sgm_cr_compile_result to _sgm_compile_expanded(sgm_cr_expanded, sgm_cr_path_mode, safe_mode, budget)
        set sgm_cr_regex to _sgm_check_regex_size(sgm_cr_compile_result.regex)
        give back {result: {pattern: pattern, regex: sgm_cr_regex, path_mode: sgm_cr_path_mode, path_safe: safe_mode, alternatives: sgm_cr_expanded}, budget: sgm_cr_compile_result.budget}
    end
    to glob_compile(pattern)
        if is_record(pattern) then
            set sgm_gc_fields to _sgm_record_fields(pattern, "glob_compile record", _sgm_budget_new())
            set sgm_gc_compiled to _sgm_compiled_record(sgm_gc_fields.pattern, sgm_gc_fields.safe, _sgm_budget_new())
            give back sgm_gc_compiled.result
        end
        set sgm_gc_compiled to _sgm_compiled_record(pattern, no, _sgm_budget_new())
        give back sgm_gc_compiled.result
    end
    to glob_compile_path(pattern)
        if is_record(pattern) then
            set sgm_gcp_fields to _sgm_record_fields(pattern, "glob_compile_path record", _sgm_budget_new())
            set sgm_gcp_compiled to _sgm_compiled_record(sgm_gcp_fields.pattern, yes, _sgm_budget_new())
            give back sgm_gcp_compiled.result
        end
        set sgm_gcp_compiled to _sgm_compiled_record(pattern, yes, _sgm_budget_new())
        give back sgm_gcp_compiled.result
    end
    to glob_to_regex(pattern)
        if is_record(pattern) then
            give back _sgm_expression_from(pattern, "compiled glob", no, _sgm_budget_new()).regex
        end
        give back _sgm_compile_expression(pattern, no, _sgm_budget_new()).regex
    end
    to glob_to_regex_path(pattern)
        if is_record(pattern) then
            give back _sgm_expression_from(pattern, "compiled glob", yes, _sgm_budget_new()).regex
        end
        give back _sgm_compile_expression(pattern, yes, _sgm_budget_new()).regex
    end
    to glob_is_pattern(pattern)
        if is_record(pattern) then
            set sgm_gip_fields to _sgm_record_fields(pattern, "compiled glob", _sgm_budget_new())
            give back _sgm_is_pattern(sgm_gip_fields.pattern)
        end
        give back _sgm_is_pattern(pattern)
    end
    to _sgm_is_match_impl(first, second, safe_mode)
        if is_record(first) then
            _sgm_require_subject(second, "glob subject")
            set sgm_im_expr to _sgm_expression_from(first, "compiled glob", safe_mode, _sgm_budget_new())
            give back _sgm_regex_matches(sgm_im_expr.regex, second, sgm_im_expr.safe)
        end
        if is_record(second) then
            _sgm_require_subject(first, "glob subject")
            set sgm_im_expr to _sgm_expression_from(second, "compiled glob", safe_mode, _sgm_budget_new())
            give back _sgm_regex_matches(sgm_im_expr.regex, first, sgm_im_expr.safe)
        end
        _sgm_require_pattern(first, "glob_is_match first argument")
        _sgm_require_subject(second, "glob_is_match second argument")
        set sgm_im_compiled to _sgm_compile_expression(first, safe_mode, _sgm_budget_new())
        give back _sgm_regex_matches(sgm_im_compiled.regex, second, safe_mode)
    end
    to glob_is_match(first, second)
        give back _sgm_is_match_impl(first, second, no)
    end
    to glob_is_match_path(first, second)
        give back _sgm_is_match_impl(first, second, yes)
    end
    to _sgm_match_list_impl(first, second, safe_mode)
        set sgm_ml_pattern to first
        set sgm_ml_items to second
        if is_list(first) and not is_list(second) then
            set sgm_ml_pattern to second
            set sgm_ml_items to first
        end
        _sgm_require_list(sgm_ml_items, "glob_match_list items")
        if length(sgm_ml_items) > SGM_MAX_LIST_ITEMS then
            _sgm_fail("glob_match_list items exceed the " + to_text(SGM_MAX_LIST_ITEMS) + " item limit")
        end
        set sgm_ml_subject_bytes to 0
        for each sgm_ml_item in sgm_ml_items
            _sgm_require_subject(sgm_ml_item, "glob_match_list item")
            set sgm_ml_subject_bytes to sgm_ml_subject_bytes + length(bytes.from_text(sgm_ml_item))
            if sgm_ml_subject_bytes > SGM_MAX_LIST_SUBJECT_BYTES then
                _sgm_fail("glob_match_list items exceed the " + to_text(SGM_MAX_LIST_SUBJECT_BYTES) + " aggregate byte limit")
            end
        end
        if is_list(sgm_ml_pattern) then
            if length(sgm_ml_pattern) > SGM_MAX_LIST_PATTERNS then
                _sgm_fail("glob_match_list patterns exceed the " + to_text(SGM_MAX_LIST_PATTERNS) + " pattern limit")
            end
        end
        set sgm_ml_pattern_count to 1
        if is_list(sgm_ml_pattern) then
            set sgm_ml_pattern_count to length(sgm_ml_pattern)
        end
        if sgm_ml_pattern_count * length(sgm_ml_items) > SGM_MAX_LIST_PAIRS then
            _sgm_fail("glob_match_list exceeds the pattern/item pair budget: glob match exceeds the work budget")
        end
        set sgm_ml_expressions to []
        set sgm_ml_compile_budget to _sgm_budget_new_list()
        if is_list(sgm_ml_pattern) then
            for each sgm_ml_candidate in sgm_ml_pattern
                set sgm_ml_expression to _sgm_expression_from(sgm_ml_candidate, "glob pattern", safe_mode, sgm_ml_compile_budget)
                set sgm_ml_compile_budget to sgm_ml_expression.budget
                set sgm_ml_complexity to _sgm_regex_complexity(sgm_ml_expression.regex)
                set sgm_ml_expressions to push(sgm_ml_expressions, {regex: sgm_ml_expression.regex, safe: sgm_ml_expression.safe, factor: sgm_ml_complexity.factor, stars: sgm_ml_complexity.stars, literal: sgm_ml_complexity.literal, common_literal: sgm_ml_complexity.common_literal, regex_bytes: sgm_ml_complexity.regex_bytes})
            end
        else
            set sgm_ml_expression to _sgm_expression_from(sgm_ml_pattern, "glob pattern", safe_mode, sgm_ml_compile_budget)
            set sgm_ml_compile_budget to sgm_ml_expression.budget
            set sgm_ml_complexity to _sgm_regex_complexity(sgm_ml_expression.regex)
            set sgm_ml_expressions to push(sgm_ml_expressions, {regex: sgm_ml_expression.regex, safe: sgm_ml_expression.safe, factor: sgm_ml_complexity.factor, stars: sgm_ml_complexity.stars, literal: sgm_ml_complexity.literal, common_literal: sgm_ml_complexity.common_literal, regex_bytes: sgm_ml_complexity.regex_bytes})
        end
        set sgm_ml_aggregate_work to 0
        set sgm_ml_result to []
        for each sgm_ml_item in sgm_ml_items
            set sgm_ml_matched to no
            set sgm_ml_item_bytes to length(bytes.from_text(sgm_ml_item))
            for each sgm_ml_active_expression in sgm_ml_expressions
                if sgm_ml_matched is no then
                    set sgm_ml_attempt_work to _sgm_list_work_estimate(sgm_ml_active_expression.factor, sgm_ml_active_expression.stars, sgm_ml_item_bytes, sgm_ml_active_expression.literal) + 1
                    set sgm_ml_aggregate_work to sgm_ml_aggregate_work + sgm_ml_attempt_work
                    if sgm_ml_aggregate_work > SGM_MAX_LIST_WORK then
                        _sgm_fail("glob_match_list exceeds the total match work budget: glob match exceeds the work budget")
                    end
                    if _sgm_regex_matches_checked(sgm_ml_active_expression.regex, sgm_ml_item, sgm_ml_active_expression.safe, sgm_ml_active_expression.factor, sgm_ml_active_expression.stars, sgm_ml_item_bytes, sgm_ml_active_expression.literal, sgm_ml_active_expression.regex_bytes, sgm_ml_active_expression.common_literal) is yes then
                        set sgm_ml_matched to yes
                    end
                end
            end
            if sgm_ml_matched is yes then
                set sgm_ml_result to push(sgm_ml_result, sgm_ml_item)
            end
        end
        give back sgm_ml_result
    end
    to glob_match_list(first, second)
        give back _sgm_match_list_impl(first, second, no)
    end
    to glob_match_list_path(first, second)
        give back _sgm_match_list_impl(first, second, yes)
    end
    to glob_escape(value)
        _sgm_require_pattern(value, "glob_escape text")
        set sgm_ge_data to bytes.from_text(value)
        set sgm_ge_total to length(sgm_ge_data)
        set sgm_ge_index to 0
        set sgm_ge_bytes to 0
        set sgm_ge_pieces to []
        while sgm_ge_index < sgm_ge_total
            set sgm_ge_byte to sgm_ge_data[sgm_ge_index]
            set sgm_ge_stop to _sgm_char_stop(sgm_ge_data, sgm_ge_index, sgm_ge_total)
            set sgm_ge_added to sgm_ge_stop - sgm_ge_index
            if sgm_ge_byte is 92 or sgm_ge_byte is 42 or sgm_ge_byte is 63 or sgm_ge_byte is 91 or sgm_ge_byte is 93 or sgm_ge_byte is 123 or sgm_ge_byte is 125 then
                set sgm_ge_added to sgm_ge_added + 1
            end
            if sgm_ge_bytes + sgm_ge_added > SGM_MAX_PATTERN_BYTES then
                _sgm_fail("glob_escape escaped output must be at most " + to_text(SGM_MAX_PATTERN_BYTES) + " bytes: escaped pattern exceeds the pattern byte limit")
            end
            if sgm_ge_added > (sgm_ge_stop - sgm_ge_index) then
                append("sgm_ge_pieces", "\\")
            end
            append("sgm_ge_pieces", _sgm_byte_text(sgm_ge_data, sgm_ge_index, sgm_ge_stop))
            set sgm_ge_bytes to sgm_ge_bytes + sgm_ge_added
            set sgm_ge_index to sgm_ge_stop
        end
        give back join(sgm_ge_pieces, "")
    end
    export glob_compile, glob_compile_path, glob_is_match, glob_is_match_path, glob_match_list, glob_match_list_path, glob_escape
    export glob_to_regex, glob_to_regex_path, glob_is_pattern
end
