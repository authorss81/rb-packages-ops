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
// Truly path-safe APIs (glob_compile_path, glob_is_match_path,
// glob_match_list_path) reject relative traversal, empty/dot/trailing-dot,
// Windows drive/device, control-character (including DEL and UTF-8 C1),
// Unicode bidi/format-control, and confusable-dot hazards before compiling or
// matching. Path-safe compiled records expose
// no raw regex text: they are non-bypassable matcher descriptors that always
// apply the subject guard, so callers cannot extract a raw regex and skip path
// validation. The legacy raw path-regex text compilers were removed for that
// reason; use glob_compile_path / glob_is_match_path / glob_match_list_path,
// and glob_path_subject_safe(subject) when validating a subject directly.
// Hidden-file policy is uniform across *, ?, bracket classes and **: leading
// dots are allowed, but subjects with dot-only segments, trailing dots, or
// trailing spaces are rejected by the subject guard.
module sys_glob_match
    constant SGM_REGEX_SPECIAL to "\\.^$|?*+()[]{}"
    constant SGM_NUL to bytes.text([0])
    constant SGM_POSIX_CLASSES to ["alnum", "alpha", "ascii", "blank", "cntrl", "digit", "graph", "lower", "print", "punct", "space", "upper", "word", "xdigit"]
    constant SGM_WINDOWS_DEVICE_NAMES to ["con", "prn", "aux", "nul", "clock$", "conin$", "conout$", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8", "com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9", "com¹", "com²", "com³", "lpt¹", "lpt²", "lpt³"]
    constant SGM_MAX_ALTERNATIVES to 10000
    constant SGM_MAX_EXPANSION_STEPS to 50000
    constant SGM_MAX_EXPANSION_BYTES to 16777216
    constant SGM_MAX_EXPANSION_WORK to 2200000
    constant SGM_MAX_SEQUENCE_NODES to 2048
    constant SGM_MAX_POSIX_NAME_LENGTH to 6
    constant SGM_MAX_PATTERN_BYTES to 65536
    constant SGM_MAX_SUBJECT_BYTES to 65536
    constant SGM_MAX_REGEX_BYTES to 262144
    constant SGM_MAX_COMPILE_WORK to 100000000
    constant SGM_MAX_MATCH_WORK to 1000000
    constant SGM_MAX_LIST_ITEMS to 4096
    constant SGM_MAX_LIST_PATTERNS to 1024
    constant SGM_MAX_LIST_SUBJECT_BYTES to 1048576
    constant SGM_MAX_LIST_PAIRS to 100000
    constant SGM_MAX_LIST_WORK to 1000000
    constant SGM_MAX_LIST_PATTERN_BYTES to 16384
    constant SGM_MAX_LIST_COMPILE_WORK to 3000000
    constant SGM_DEVICE_PROBE_WORK to 256
    // Redblue numbers are IEEE-754 doubles. Every budget comparison stays
    // exact by saturating intermediate arithmetic at 2^53 - 1, far above all
    // configured work/byte budgets but still exactly representable.
    constant SGM_SAFE_INT_MAX to 9007199254740991
    to _sgm_fail(reason)
        assert(no, "sys_glob_match: " + reason)
        give back nothing
    end
    to _sgm_sat_add(first, second)
        if first <= 0 then
            if second <= 0 then
                give back 0
            end
            if second >= SGM_SAFE_INT_MAX then
                give back SGM_SAFE_INT_MAX
            end
            give back second
        end
        if second <= 0 then
            if first >= SGM_SAFE_INT_MAX then
                give back SGM_SAFE_INT_MAX
            end
            give back first
        end
        if first >= SGM_SAFE_INT_MAX or second >= SGM_SAFE_INT_MAX then
            give back SGM_SAFE_INT_MAX
        end
        if first > SGM_SAFE_INT_MAX - second then
            give back SGM_SAFE_INT_MAX
        end
        give back first + second
    end
    to _sgm_sat_mul(first, second)
        if first <= 0 or second <= 0 then
            give back 0
        end
        if first >= SGM_SAFE_INT_MAX or second >= SGM_SAFE_INT_MAX then
            give back SGM_SAFE_INT_MAX
        end
        if first > SGM_SAFE_INT_MAX / second then
            give back SGM_SAFE_INT_MAX
        end
        give back first * second
    end
    to _sgm_budget_new()
        give back {pattern_bytes: 0, compile_work: 0, pattern_byte_limit: SGM_MAX_PATTERN_BYTES, work_limit: SGM_MAX_COMPILE_WORK, is_list: no}
    end
    to _sgm_budget_new_list()
        give back {pattern_bytes: 0, compile_work: 0, pattern_byte_limit: SGM_MAX_LIST_PATTERN_BYTES, work_limit: SGM_MAX_LIST_COMPILE_WORK, is_list: yes}
    end
    to _sgm_budget_pattern(budget, pattern)
        set sgm_bp_bytes to _sgm_sat_add(budget.pattern_bytes, length(bytes.from_text(pattern)))
        if sgm_bp_bytes > budget.pattern_byte_limit then
            if budget.is_list then
                _sgm_fail("glob_match_list patterns exceed the " + to_text(budget.pattern_byte_limit) + " aggregate byte limit")
            end
            _sgm_fail("glob pattern exceeds the " + to_text(budget.pattern_byte_limit) + " byte limit")
        end
        give back {pattern_bytes: sgm_bp_bytes, compile_work: budget.compile_work, pattern_byte_limit: budget.pattern_byte_limit, work_limit: budget.work_limit, is_list: budget.is_list}
    end
    to _sgm_budget_work(budget, amount)
        set sgm_bw_work to _sgm_sat_add(budget.compile_work, amount)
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
    to _sgm_class_has_literal_colon(data, start, stop)
        // Detect colon bytes that are literal class members rather than part
        // of a valid POSIX class token or a safe range endpoint. Ranges
        // exclude colons from their emitted pieces, so an unescaped colon
        // that is a valid range endpoint cannot make the class match a colon.
        // Escaped colons still count as literal members.
        set sgm_chlc_tokens to []
        set sgm_chlc_index to start + 1
        set sgm_chlc_limit to stop - 1
        while sgm_chlc_index < sgm_chlc_limit
            set sgm_chlc_byte to data[sgm_chlc_index]
            if sgm_chlc_byte is 92 then
                if sgm_chlc_index + 1 < sgm_chlc_limit then
                    set sgm_chlc_next to _sgm_char_stop(data, sgm_chlc_index + 1, sgm_chlc_limit)
                    set sgm_chlc_tokens to push(sgm_chlc_tokens, {character: _sgm_byte_text(data, sgm_chlc_index + 1, sgm_chlc_next), escaped: yes, posix: no})
                    set sgm_chlc_index to sgm_chlc_next
                else
                    set sgm_chlc_tokens to push(sgm_chlc_tokens, {character: "\\", escaped: no, posix: no})
                    set sgm_chlc_index to sgm_chlc_index + 1
                end
            else if sgm_chlc_byte is 91 then
                set sgm_chlc_posix to _sgm_parse_posix_class(data, sgm_chlc_index, stop)
                if sgm_chlc_posix is not nothing then
                    set sgm_chlc_tokens to push(sgm_chlc_tokens, {character: sgm_chlc_posix.text, escaped: no, posix: yes})
                    set sgm_chlc_index to sgm_chlc_posix.next_index
                else
                    set sgm_chlc_tokens to push(sgm_chlc_tokens, {character: "[", escaped: no, posix: no})
                    set sgm_chlc_index to sgm_chlc_index + 1
                end
            else
                set sgm_chlc_next to _sgm_char_stop(data, sgm_chlc_index, sgm_chlc_limit)
                set sgm_chlc_tokens to push(sgm_chlc_tokens, {character: _sgm_byte_text(data, sgm_chlc_index, sgm_chlc_next), escaped: no, posix: no})
                set sgm_chlc_index to sgm_chlc_next
            end
        end
        set sgm_chlc_count to length(sgm_chlc_tokens)
        set sgm_chlc_i to 0
        while sgm_chlc_i < sgm_chlc_count
            set sgm_chlc_token to sgm_chlc_tokens[sgm_chlc_i]
            if sgm_chlc_token.character is ":" and sgm_chlc_token.posix is no then
                if sgm_chlc_token.escaped is yes then
                    give back yes
                end
                set sgm_chlc_range_end to no
                if sgm_chlc_i >= 2 then
                    set sgm_chlc_dash to sgm_chlc_tokens[sgm_chlc_i - 1]
                    if sgm_chlc_dash.character is "-" and sgm_chlc_dash.escaped is no and sgm_chlc_dash.posix is no then
                        set sgm_chlc_left to sgm_chlc_tokens[sgm_chlc_i - 2]
                        if _sgm_class_is_endpoint(sgm_chlc_left) is yes and _sgm_class_ascending(sgm_chlc_left, sgm_chlc_token) is yes then
                            set sgm_chlc_range_end to yes
                        end
                    end
                end
                if sgm_chlc_range_end is no and sgm_chlc_i + 2 < sgm_chlc_count then
                    set sgm_chlc_dash to sgm_chlc_tokens[sgm_chlc_i + 1]
                    if sgm_chlc_dash.character is "-" and sgm_chlc_dash.escaped is no and sgm_chlc_dash.posix is no then
                        set sgm_chlc_right to sgm_chlc_tokens[sgm_chlc_i + 2]
                        if _sgm_class_is_endpoint(sgm_chlc_right) is yes and _sgm_class_ascending(sgm_chlc_token, sgm_chlc_right) is yes then
                            set sgm_chlc_range_end to yes
                        end
                    end
                end
                if sgm_chlc_range_end is no then
                    give back yes
                end
            end
            set sgm_chlc_i to sgm_chlc_i + 1
        end
        give back no
    end
    to _sgm_class_ascending(first, second)
        set sgm_ca_sorted to sort([first.character, second.character])
        if sgm_ca_sorted[0] is first.character then
            give back yes
        end
        give back no
    end
    to _sgm_posix_path_piece(token, safe_mode)
        if token is "[:ascii:]" then
            if safe_mode then
                give back "\\x20-\\x2e\\x30-\\x39\\x3b-\\x5b\\x5d-\\x7e"
            end
            give back "\\x00-\\x2e\\x30-\\x7f"
        end
        if token is "[:graph:]" then
            if safe_mode then
                give back "\\x21-\\x2e\\x30-\\x39\\x3b-\\x5b\\x5d-\\x7e"
            end
            give back "\\x21-\\x2e\\x30-\\x7e"
        end
        if token is "[:print:]" then
            if safe_mode then
                give back "\\x20-\\x2e\\x30-\\x39\\x3b-\\x5b\\x5d-\\x7e"
            end
            give back "\\x20-\\x2e\\x30-\\x7e"
        end
        if token is "[:punct:]" then
            if safe_mode then
                give back "\\x21-\\x2e\\x3b-\\x40\\x5b\\x5d-\\x60\\x7b-\\x7e"
            end
            give back "\\x21-\\x2e\\x3a-\\x40\\x5b-\\x60\\x7b-\\x7e"
        end
        if safe_mode and token is "[:cntrl:]" then
            give back ""
        end
        if safe_mode and token is "[:space:]" then
            give back "\\x20"
        end
        if safe_mode and token is "[:blank:]" then
            give back "\\x20"
        end
        give back token
    end
    to _sgm_path_star(safe_mode)
        if safe_mode then
            // Wildcard token expansion keeps dots confined to a leading
            // unambiguous prefix so adjacent unbounded quantifiers cannot
            // backtrack quadratically, and rejects dot-only wildcard matches.
            // Literal dots and bracket classes are guarded at match time by
            // the non-bypassable path matcher via _sgm_path_subject_safe.
            give back "(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*)?"
        end
        give back "[^/]*"
    end
    to _sgm_path_question(safe_mode)
        if safe_mode then
            give back "[^/\\\\:" + "\\p{" + "Cc}" + "]"
        end
        give back "[^/]"
    end
    to _sgm_path_class_prefix(safe_mode)
        if safe_mode then
            give back "^/\\\\:" + "\\p{" + "Cc}" + ""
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
    to _sgm_class_range_pieces_plain(first, second, safe_mode)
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
    to _sgm_class_range_pieces(first, second, safe_mode)
        // Path-safe positive classes must never be able to consume a colon:
        // Windows drive prefixes and alternate data streams are unsafe in a
        // relative segment. Split any range that straddles ':' into the
        // portions below and above it, then apply the separator exclusions.
        if safe_mode is no then
            give back _sgm_class_range_pieces_plain(first, second, safe_mode)
        end
        if _sgm_class_range_has_char(first.character, second.character, ":") is no then
            give back _sgm_class_range_pieces_plain(first, second, safe_mode)
        end
        set sgm_crp_pieces to []
        set sgm_crp_sorted to sort([first.character, second.character, ":"])
        set sgm_crp_low to sgm_crp_sorted[0]
        set sgm_crp_high to sgm_crp_sorted[2]
        if sgm_crp_low is not ":" then
            set sgm_crp_left_end to "9"
            set sgm_crp_left_pieces to _sgm_class_range_pieces_plain({character: sgm_crp_low}, {character: sgm_crp_left_end}, safe_mode)
            if length(sgm_crp_left_pieces) is 1 and sgm_crp_left_pieces[0] is "-" then
                if sgm_crp_low is sgm_crp_left_end then
                    append("sgm_crp_pieces", _sgm_class_member(sgm_crp_low))
                else
                    append("sgm_crp_pieces", _sgm_class_member(sgm_crp_low) + "-" + _sgm_class_member(sgm_crp_left_end))
                end
            else
                for each sgm_crp_left in sgm_crp_left_pieces
                    append("sgm_crp_pieces", sgm_crp_left)
                end
            end
        end
        if sgm_crp_high is not ":" then
            set sgm_crp_right_start to ";"
            set sgm_crp_right_pieces to _sgm_class_range_pieces_plain({character: sgm_crp_right_start}, {character: sgm_crp_high}, safe_mode)
            if length(sgm_crp_right_pieces) is 1 and sgm_crp_right_pieces[0] is "-" then
                if sgm_crp_right_start is sgm_crp_high then
                    append("sgm_crp_pieces", _sgm_class_member(sgm_crp_right_start))
                else
                    append("sgm_crp_pieces", _sgm_class_member(sgm_crp_right_start) + "-" + _sgm_class_member(sgm_crp_high))
                end
            else
                for each sgm_crp_right in sgm_crp_right_pieces
                    append("sgm_crp_pieces", sgm_crp_right)
                end
            end
        end
        give back sgm_crp_pieces
    end
    to _sgm_class_token_skipped(token, path_mode, safe_mode, negated)
        if path_mode is no or negated is yes then
            give back no
        end
        if token.posix is yes then
            give back no
        end
        if token.character is "/" then
            give back yes
        end
        if safe_mode is yes and token.character is "\\" then
            give back yes
        end
        if safe_mode is yes and token.character is ":" then
            give back yes
        end
        give back no
    end
    to _sgm_class_close_map(data, total)
        // Precompute the closing class end for every byte position in one
        // backwards linear pass. POSIX class tokens and escapes consume their
        // contents just like the class parser, so every parser loop can reject
        // malformed bracket starts with one O(1) lookup instead of rescanning
        // the remaining pattern for each '[' byte.
        if total is 0 or text.contains(bytes.text(data), "[") is no then
            give back []
        end
        set sgm_ccm_closes_reversed to []
        set sgm_ccm_classes_reversed to []
        set sgm_ccm_index to total
        while sgm_ccm_index >= 0
            set sgm_ccm_close to -1
            set sgm_ccm_class to -1
            if sgm_ccm_index < total then
                set sgm_ccm_byte to data[sgm_ccm_index]
                if sgm_ccm_byte is 93 then
                    set sgm_ccm_close to sgm_ccm_index
                else
                    set sgm_ccm_next to sgm_ccm_index + 1
                    if sgm_ccm_byte is 92 then
                        if sgm_ccm_next < total then
                            if data[sgm_ccm_next] >= 128 then
                                set sgm_ccm_next to _sgm_char_stop(data, sgm_ccm_next, total)
                            else
                                set sgm_ccm_next to sgm_ccm_next + 1
                            end
                        else
                            set sgm_ccm_next to total
                        end
                    else if sgm_ccm_byte is 91 then
                        if sgm_ccm_next < total then
                            if data[sgm_ccm_next] is 58 then
                                set sgm_ccm_posix to _sgm_parse_posix_class(data, sgm_ccm_index, total)
                                if sgm_ccm_posix is not nothing then
                                    set sgm_ccm_next to sgm_ccm_posix.next_index
                                end
                            end
                        end
                    else if sgm_ccm_byte >= 128 then
                        set sgm_ccm_next to _sgm_char_stop(data, sgm_ccm_index, total)
                    end
                    set sgm_ccm_close to sgm_ccm_closes_reversed[total - sgm_ccm_next]
                end
                if sgm_ccm_byte is 91 and sgm_ccm_index + 1 < total then
                    set sgm_ccm_first to sgm_ccm_index + 1
                    if data[sgm_ccm_first] is 33 or data[sgm_ccm_first] is 94 then
                        set sgm_ccm_first to sgm_ccm_first + 1
                    end
                    if sgm_ccm_first < total then
                        set sgm_ccm_first_byte to data[sgm_ccm_first]
                        set sgm_ccm_after to sgm_ccm_first + 1
                        if sgm_ccm_first_byte is 92 then
                            set sgm_ccm_after to _sgm_char_stop(data, sgm_ccm_first + 1, total)
                        else if sgm_ccm_first_byte is 91 then
                            if sgm_ccm_after < total then
                                if data[sgm_ccm_after] is 58 then
                                    set sgm_ccm_first_posix to _sgm_parse_posix_class(data, sgm_ccm_first, total)
                                    if sgm_ccm_first_posix is not nothing then
                                        set sgm_ccm_after to sgm_ccm_first_posix.next_index
                                    end
                                end
                            end
                        else if sgm_ccm_first_byte >= 128 then
                            set sgm_ccm_after to _sgm_char_stop(data, sgm_ccm_first, total)
                        end
                        set sgm_ccm_found to sgm_ccm_closes_reversed[total - sgm_ccm_after]
                        if sgm_ccm_found >= 0 then
                            set sgm_ccm_class to sgm_ccm_found + 1
                        end
                    end
                end
            end
            append("sgm_ccm_closes_reversed", sgm_ccm_close)
            append("sgm_ccm_classes_reversed", sgm_ccm_class)
            set sgm_ccm_index to sgm_ccm_index - 1
        end
        give back reverse(sgm_ccm_classes_reversed)
    end
    to _sgm_parse_class(data, start, path_mode, safe_mode, closes)
        give back _sgm_parse_class_ex(data, start, path_mode, safe_mode, closes)
    end
    to _sgm_class_range_emit(pieces, first_character, second_character, safe_mode)
        set sgm_cre_sub to _sgm_class_range_pieces({character: first_character}, {character: second_character}, safe_mode)
        if length(sgm_cre_sub) is 0 then
            give back pieces
        end
        if length(sgm_cre_sub) is 1 and sgm_cre_sub[0] is "-" then
            set sgm_cre_first to _sgm_class_escape(first_character)
            set sgm_cre_second to _sgm_class_escape(second_character)
            append("pieces", sgm_cre_first + "-" + sgm_cre_second)
            give back pieces
        end
        for each sgm_cre_piece in sgm_cre_sub
            append("pieces", sgm_cre_piece)
        end
        give back pieces
    end
    to _sgm_class_range_emit_raw(pieces, first_character, second_character)
        append("pieces", _sgm_class_escape(first_character) + "-" + _sgm_class_escape(second_character))
        give back pieces
    end
    to _sgm_parse_class_ex(data, start, path_mode, safe_mode, closes)
        set sgm_pc_total to length(data)
        if start < 0 or start >= sgm_pc_total then
            give back nothing
        end
        if closes[start] < 0 then
            give back nothing
        end
        set sgm_pc_position to start + 1
        if sgm_pc_position >= sgm_pc_total then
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
        set sgm_pc_prev_consumed to no
        while sgm_pc_index < sgm_pc_count
            if sgm_pc_skip_next then
                set sgm_pc_skip_next to no
                set sgm_pc_prev_consumed to yes
                set sgm_pc_index to sgm_pc_index + 1
            else
                set sgm_pc_token to sgm_pc_tokens[sgm_pc_index]
                set sgm_pc_is_range to no
                if sgm_pc_token.character is "-" and sgm_pc_token.escaped is no then
                    if sgm_pc_index > 0 and sgm_pc_index + 1 < sgm_pc_count and sgm_pc_prev_consumed is no then
                        set sgm_pc_previous to sgm_pc_tokens[sgm_pc_index - 1]
                        set sgm_pc_next to sgm_pc_tokens[sgm_pc_index + 1]
                        if _sgm_class_is_endpoint(sgm_pc_previous) is yes and _sgm_class_is_endpoint(sgm_pc_next) is yes then
                            if _sgm_class_ascending(sgm_pc_previous, sgm_pc_next) is yes then
                                // A range whose start endpoint is skipped (a
                                // separator byte in a positive path class) is
                                // still a range; the skipped endpoint is simply
                                // dropped from the emitted character set.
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
                    if safe_mode and sgm_pc_token.posix is no and sgm_pc_token.character is ":" then
                        set sgm_pc_skip_slash to yes
                    end
                end
                if sgm_pc_is_range is yes then
                    set sgm_pc_previous to sgm_pc_tokens[sgm_pc_index - 1]
                    set sgm_pc_next to sgm_pc_tokens[sgm_pc_index + 1]
                    // Any range replaces both endpoint tokens. A range whose
                    // start endpoint was skipped (a separator byte in a
                    // positive path class) has no previous piece to remove,
                    // and a range fully inside excluded separators contributes
                    // no pieces at all.
                    set sgm_pc_prev_skipped to _sgm_class_token_skipped(sgm_pc_previous, path_mode, safe_mode, sgm_pc_negated)
                    if sgm_pc_prev_skipped is no then
                        set sgm_pc_pieces to take(sgm_pc_pieces, length(sgm_pc_pieces) - 1)
                    end
                    if path_mode and not sgm_pc_negated then
                        set sgm_pc_pieces to _sgm_class_range_emit(sgm_pc_pieces, sgm_pc_previous.character, sgm_pc_next.character, safe_mode)
                    else
                        set sgm_pc_pieces to _sgm_class_range_emit_raw(sgm_pc_pieces, sgm_pc_previous.character, sgm_pc_next.character)
                    end
                    set sgm_pc_skip_next to yes
                else if sgm_pc_skip_slash is yes then
                    // Positive classes in path mode never consume a separator.
                else if sgm_pc_token.posix is yes then
                    if path_mode and not sgm_pc_negated then
                        append("sgm_pc_pieces", _sgm_posix_path_piece(sgm_pc_token.character, safe_mode))
                    else
                        append("sgm_pc_pieces", sgm_pc_token.character)
                    end
                else if sgm_pc_token.character is "-" and sgm_pc_token.escaped is no then
                    if sgm_pc_prev_consumed then
                        // A hyphen directly after a consumed range endpoint
                        // stays a literal class member between chained ranges
                        // and regex engines parse it as a literal there.
                        append("sgm_pc_pieces", "-")
                    else
                        append("sgm_pc_pieces", "\\-")
                    end
                else if sgm_pc_token.escaped is yes then
                    append("sgm_pc_pieces", _sgm_class_escape(sgm_pc_token.character))
                else
                    append("sgm_pc_pieces", _sgm_class_member(sgm_pc_token.character))
                end
                set sgm_pc_prev_consumed to no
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
    to _sgm_has_unclosed_brace(data, total, closes)
        set sgm_ub_depth to 0
        set sgm_ub_index to 0
        while sgm_ub_index < total
            set sgm_ub_byte to data[sgm_ub_index]
            if sgm_ub_byte is 92 then
                set sgm_ub_index to _sgm_char_stop(data, sgm_ub_index + 1, total)
            else if sgm_ub_byte is 91 then
                set sgm_ub_class_end to closes[sgm_ub_index]
                if sgm_ub_class_end < 0 then
                    set sgm_ub_index to sgm_ub_index + 1
                else
                    set sgm_ub_index to sgm_ub_class_end
                end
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
        set sgm_ss_closes to _sgm_class_close_map(sgm_ss_data, sgm_ss_total)
        while sgm_ss_index < sgm_ss_total
            set sgm_ss_byte to sgm_ss_data[sgm_ss_index]
            if sgm_ss_byte is 92 then
                set sgm_ss_index to _sgm_char_stop(sgm_ss_data, sgm_ss_index + 1, sgm_ss_total)
            else if sgm_ss_byte is 91 then
                set sgm_ss_class_end to sgm_ss_closes[sgm_ss_index]
                if sgm_ss_class_end < 0 then
                    set sgm_ss_index to sgm_ss_index + 1
                else
                    set sgm_ss_index to sgm_ss_class_end
                end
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
                    else if sgm_ss_part_byte is 91 then
                        set sgm_ss_part_end to sgm_ss_closes[sgm_ss_part_index]
                        if sgm_ss_part_end < 0 then
                            set sgm_ss_part_index to sgm_ss_part_index + 1
                        else
                            set sgm_ss_part_index to sgm_ss_part_end
                        end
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
    to _sgm_has_brace(data, total, closes)
        set sgm_hb_index to 0
        while sgm_hb_index < total
            set sgm_hb_byte to data[sgm_hb_index]
            if sgm_hb_byte is 92 then
                set sgm_hb_index to _sgm_char_stop(data, sgm_hb_index + 1, total)
            else if sgm_hb_byte is 91 then
                set sgm_hb_class_end to closes[sgm_hb_index]
                if sgm_hb_class_end < 0 then
                    set sgm_hb_index to sgm_hb_index + 1
                else
                    set sgm_hb_index to sgm_hb_class_end
                end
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
        set sgm_eb_closes to _sgm_class_close_map(sgm_eb_data, sgm_eb_total)
        set budget to _sgm_budget_work(budget, sgm_eb_total)
        if _sgm_has_brace(sgm_eb_data, sgm_eb_total, sgm_eb_closes) is no then
            give back {options: [pattern], budget: budget}
        end
        if _sgm_has_unclosed_brace(sgm_eb_data, sgm_eb_total, sgm_eb_closes) then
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
            else if sgm_eb_byte is 91 then
                set sgm_eb_class_end to sgm_eb_closes[sgm_eb_index]
                if sgm_eb_class_end < 0 then
                    set sgm_eb_stop to _sgm_char_stop(sgm_eb_data, sgm_eb_index, sgm_eb_total)
                    append("sgm_eb_chunks", _sgm_byte_text(sgm_eb_data, sgm_eb_index, sgm_eb_stop))
                    set sgm_eb_index to sgm_eb_stop
                else
                    append("sgm_eb_chunks", _sgm_byte_text(sgm_eb_data, sgm_eb_index, sgm_eb_class_end))
                    set sgm_eb_index to sgm_eb_class_end
                end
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
    to _sgm_ascii_upper(value)
        set sgm_au_data to bytes.from_text(value)
        set sgm_au_total to length(sgm_au_data)
        set sgm_au_result to []
        set sgm_au_index to 0
        while sgm_au_index < sgm_au_total
            set sgm_au_byte to sgm_au_data[sgm_au_index]
            if sgm_au_byte >= 97 and sgm_au_byte <= 122 then
                set sgm_au_byte to sgm_au_byte - 32
            end
            append("sgm_au_result", sgm_au_byte)
            set sgm_au_index to sgm_au_index + 1
        end
        give back bytes.text(sgm_au_result)
    end
    to _sgm_path_segments(data)
        set sgm_ps_total to length(data)
        set sgm_ps_closes to _sgm_class_close_map(data, sgm_ps_total)
        set sgm_ps_segments to []
        set sgm_ps_start to 0
        set sgm_ps_index to 0
        while sgm_ps_index < sgm_ps_total
            set sgm_ps_byte to data[sgm_ps_index]
            if sgm_ps_byte is 92 then
                if sgm_ps_index + 1 < sgm_ps_total and data[sgm_ps_index + 1] is 47 then
                    append("sgm_ps_segments", _sgm_byte_text(data, sgm_ps_start, sgm_ps_index))
                    set sgm_ps_index to sgm_ps_index + 2
                    set sgm_ps_start to sgm_ps_index
                else
                    set sgm_ps_index to _sgm_char_stop(data, sgm_ps_index + 1, sgm_ps_total)
                end
            else if sgm_ps_byte is 91 then
                set sgm_ps_class_end to sgm_ps_closes[sgm_ps_index]
                if sgm_ps_class_end < 0 then
                    set sgm_ps_index to sgm_ps_index + 1
                else
                    set sgm_ps_index to sgm_ps_class_end
                end
            else if sgm_ps_byte is 47 then
                append("sgm_ps_segments", _sgm_byte_text(data, sgm_ps_start, sgm_ps_index))
                set sgm_ps_index to sgm_ps_index + 1
                set sgm_ps_start to sgm_ps_index
            else
                set sgm_ps_index to _sgm_char_stop(data, sgm_ps_index, sgm_ps_total)
            end
        end
        append("sgm_ps_segments", _sgm_byte_text(data, sgm_ps_start, sgm_ps_total))
        give back sgm_ps_segments
    end
    to _sgm_glob_body(data, path_mode, safe_mode)
        set sgm_gb_total to length(data)
        set sgm_gb_closes to _sgm_class_close_map(data, sgm_gb_total)
        set sgm_gb_pieces to []
        set sgm_gb_bytes to 0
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
                            set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*[\\\\/])*", sgm_gb_bytes)
                        else
                            set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "(?:[\\s\\S]*/)?", sgm_gb_bytes)
                        end
                        set sgm_gb_pieces to sgm_gb_added.pieces
                        set sgm_gb_bytes to sgm_gb_added.bytes
                        set sgm_gb_index to sgm_gb_index + 1
                    else
                        if safe_mode then
                            set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "(?:(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*[\\\\/])*(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*)?)", sgm_gb_bytes)
                        else
                            set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "[\\s\\S]*", sgm_gb_bytes)
                        end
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
                set sgm_gb_class_end to sgm_gb_closes[sgm_gb_index]
                if sgm_gb_class_end < 0 then
                    set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, "\\[", sgm_gb_bytes)
                    set sgm_gb_pieces to sgm_gb_added.pieces
                    set sgm_gb_bytes to sgm_gb_added.bytes
                    set sgm_gb_index to sgm_gb_index + 1
                else
                    set sgm_gb_parsed to _sgm_parse_class(data, sgm_gb_index, path_mode, safe_mode, sgm_gb_closes)
                    set sgm_gb_added to _sgm_append_regex_piece(sgm_gb_pieces, sgm_gb_parsed.regex, sgm_gb_bytes)
                    set sgm_gb_pieces to sgm_gb_added.pieces
                    set sgm_gb_bytes to sgm_gb_added.bytes
                    set sgm_gb_index to sgm_gb_class_end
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
                _sgm_check_regex_total(sgm_cx_body_bytes + 4)
            else
                set sgm_cx_projected to sgm_cx_bytes + sgm_cx_body_bytes
                if sgm_cx_index > 0 then
                    set sgm_cx_projected to sgm_cx_projected + 1
                end
                _sgm_check_regex_total(sgm_cx_projected + 7)
                set sgm_cx_bytes to sgm_cx_projected
            end
            set budget to _sgm_budget_work(budget, length(sgm_cx_data) + sgm_cx_body_bytes + 1)
            set sgm_cx_parts to push(sgm_cx_parts, sgm_cx_body)
            set sgm_cx_index to sgm_cx_index + 1
        end
        if sgm_cx_count is 1 then
            give back {regex: "\\A" + sgm_cx_parts[0] + "\\z", budget: budget}
        end
        give back {regex: "\\A(?:" + join(sgm_cx_parts, "|") + ")\\z", budget: budget}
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
        set sgm_pbc_closes to _sgm_class_close_map(sgm_pbc_data, sgm_pbc_total)
        set sgm_pbc_index to 0
        while sgm_pbc_index < sgm_pbc_total
            set sgm_pbc_byte to sgm_pbc_data[sgm_pbc_index]
            if sgm_pbc_byte is 92 then
                set sgm_pbc_index to _sgm_char_stop(sgm_pbc_data, sgm_pbc_index + 1, sgm_pbc_total)
            else if sgm_pbc_byte is 91 then
                set sgm_pbc_class_end to sgm_pbc_closes[sgm_pbc_index]
                if sgm_pbc_class_end < 0 then
                    give back no
                end
                set sgm_pbc_index to sgm_pbc_class_end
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
        _sgm_check_regex_total(sgm_cd_bytes + 4)
        give back {regex: "\\A" + join(sgm_cd_pieces, "") + "\\z", budget: budget}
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
        if not (sgm_wdp_first >= 65 and sgm_wdp_first <= 90 or sgm_wdp_first >= 97 and sgm_wdp_first <= 122) then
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
    to _sgm_path_segment_windows_safe(data, start, stop, is_pattern, closes)
        if stop <= start then
            give back yes
        end
        set sgm_psw_chars to []
        set sgm_psw_dynamic to no
        set sgm_psw_index to start
        while sgm_psw_index < stop
            set sgm_psw_byte to data[sgm_psw_index]
            if is_pattern and sgm_psw_byte is 92 then
                if sgm_psw_index + 1 < stop then
                    set sgm_psw_next to _sgm_char_stop(data, sgm_psw_index + 1, stop)
                    // An escaped colon is still a literal Windows-unsafe
                    // segment character, exactly like an unescaped one.
                    if data[sgm_psw_index + 1] is 58 then
                        give back no
                    end
                    append("sgm_psw_chars", _sgm_byte_text(data, sgm_psw_index + 1, sgm_psw_next))
                    set sgm_psw_index to sgm_psw_next
                else
                    append("sgm_psw_chars", "\\")
                    set sgm_psw_index to sgm_psw_index + 1
                end
            else if is_pattern and sgm_psw_byte is 91 then
                set sgm_psw_class_end to closes[sgm_psw_index]
                if sgm_psw_class_end < 0 then
                    append("sgm_psw_chars", "[")
                    set sgm_psw_index to sgm_psw_index + 1
                else
                    // A colon member inside a bracket class is still a
                    // Windows-unsafe segment character. Valid POSIX
                    // classes such as [[:alpha:]] remain allowed because
                    // their colons are syntax, not literal members.
                    if _sgm_class_has_literal_colon(data, sgm_psw_index, sgm_psw_class_end) is yes then
                        give back no
                    end
                    set sgm_psw_dynamic to yes
                    // Record the class as a dynamic trailing token so a
                    // preceding literal dot/space is not mistaken for a
                    // trailing-dot/trailing-space segment ending.
                    append("sgm_psw_chars", "a")
                    set sgm_psw_index to sgm_psw_class_end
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
            // Windows strips trailing dots and spaces. Reject any segment
            // whose canonical form drops bytes, including all-dot names,
            // trailing-dot/space names, "." and "..". Also reject a canonical
            // "." or ".." explicitly as traversal markers.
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
            if sgm_psw_trim < sgm_psw_total then
                give back no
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
    to _sgm_path_segment_regex_safe(data, start, stop, budget)
        if stop <= start then
            give back {safe: yes, budget: budget}
        end
        set sgm_psr_text to _sgm_byte_text(data, start, stop)
        if text.contains(sgm_psr_text, "*") is no and text.contains(sgm_psr_text, "?") is no and text.contains(sgm_psr_text, "[") is no then
            give back {safe: yes, budget: budget}
        end
        set sgm_psr_body to _sgm_glob_body(bytes.from_text(sgm_psr_text), yes, yes)
        set sgm_psr_expr to "\\A" + sgm_psr_body + "\\z"
        set budget to _sgm_budget_work(budget, length(bytes.from_text(sgm_psr_expr)) + 1)
        // Dot-only subject segments and wildcard-expanded device names are
        // rejected by _sgm_path_subject_safe at match time; do not reject a
        // valid pattern merely because its class can also match a dot (for
        // example [[:punct:]] or [.-0]) or its wildcard can expand to a device
        // name. The path matcher contract applies this guard on every match.
        if text.contains(sgm_psr_text, "*") is no and text.contains(sgm_psr_text, "?") is no then
            // Bracket-class segments cannot rely on wildcard expansion, so a
            // concrete reserved device name must be rejected outright.
            if length(bytes.from_text(sgm_psr_expr)) <= SGM_MAX_REGEX_BYTES then
                for each sgm_psr_device in SGM_WINDOWS_DEVICE_NAMES
                    set budget to _sgm_budget_work(budget, SGM_DEVICE_PROBE_WORK)
                    set sgm_psr_match to no
                    try
                        set sgm_psr_match to regex.is_match(sgm_psr_device, sgm_psr_expr)
                    catch problem
                        _sgm_fail("glob path device-name probe failed")
                    end
                    if sgm_psr_match is yes then
                        give back {safe: no, budget: budget}
                    end
                    set budget to _sgm_budget_work(budget, SGM_DEVICE_PROBE_WORK)
                    set sgm_psr_match to no
                    try
                        set sgm_psr_match to regex.is_match(_sgm_ascii_upper(sgm_psr_device), sgm_psr_expr)
                    catch problem
                        _sgm_fail("glob path device-name probe failed")
                    end
                    if sgm_psr_match is yes then
                        give back {safe: no, budget: budget}
                    end
                end
            end
        end
        give back {safe: yes, budget: budget}
    end
    to _sgm_path_has_control(data, total)
        set sgm_phc_index to 0
        while sgm_phc_index < total
            set sgm_phc_byte to data[sgm_phc_index]
            if sgm_phc_byte < 32 or sgm_phc_byte is 127 then
                give back yes
            end
            if sgm_phc_byte < 128 then
                set sgm_phc_index to sgm_phc_index + 1
            else
                set sgm_phc_decoded to _sgm_utf8_decode_at(data, sgm_phc_index, total)
                if sgm_phc_decoded.codepoint < 0 then
                    give back yes
                end
                if sgm_phc_decoded.codepoint >= 128 and sgm_phc_decoded.codepoint <= 159 then
                    give back yes
                end
                if _sgm_path_unicode_unsafe(sgm_phc_decoded.codepoint) is yes then
                    give back yes
                end
                if sgm_phc_decoded.next <= sgm_phc_index then
                    give back yes
                end
                set sgm_phc_index to sgm_phc_decoded.next
            end
        end
        give back no
    end
    to _sgm_utf8_decode_at(data, index, total)
        set sgm_uda_first to data[index]
        if sgm_uda_first < 128 then
            give back {codepoint: sgm_uda_first, next: index + 1}
        end
        if sgm_uda_first >= 194 and sgm_uda_first <= 223 then
            if index + 1 >= total then
                give back {codepoint: -1, next: index + 1}
            end
            set sgm_uda_second to data[index + 1]
            give back {codepoint: (sgm_uda_first - 192) * 64 + (sgm_uda_second - 128), next: index + 2}
        end
        if sgm_uda_first >= 224 and sgm_uda_first <= 239 then
            if index + 2 >= total then
                give back {codepoint: -1, next: index + 1}
            end
            set sgm_uda_second to data[index + 1]
            set sgm_uda_third to data[index + 2]
            give back {codepoint: (sgm_uda_first - 224) * 4096 + (sgm_uda_second - 128) * 64 + (sgm_uda_third - 128), next: index + 3}
        end
        if sgm_uda_first >= 240 and sgm_uda_first <= 244 then
            if index + 3 >= total then
                give back {codepoint: -1, next: index + 1}
            end
            set sgm_uda_second to data[index + 1]
            set sgm_uda_third to data[index + 2]
            set sgm_uda_fourth to data[index + 3]
            give back {codepoint: (sgm_uda_first - 240) * 262144 + (sgm_uda_second - 128) * 4096 + (sgm_uda_third - 128) * 64 + (sgm_uda_fourth - 128), next: index + 4}
        end
        give back {codepoint: -1, next: index + 1}
    end
    to _sgm_path_unicode_unsafe(codepoint)
        if codepoint < 0 then
            give back yes
        end
        // Bidi controls, Unicode format controls (general category Cf), and
        // line/paragraph separators can spoof displayed path text or hide
        // traversal components. Reject them in both path-safe patterns and
        // subjects.
        if codepoint is 173 then
            give back yes
        end
        if codepoint >= 1536 and codepoint <= 1541 then
            give back yes
        end
        if codepoint is 1564 then
            give back yes
        end
        if codepoint is 1757 then
            give back yes
        end
        if codepoint is 1807 then
            give back yes
        end
        if codepoint >= 2192 and codepoint <= 2193 then
            give back yes
        end
        if codepoint is 2274 then
            give back yes
        end
        if codepoint is 6158 then
            give back yes
        end
        if codepoint >= 8203 and codepoint <= 8207 then
            give back yes
        end
        if codepoint >= 8232 and codepoint <= 8238 then
            give back yes
        end
        if codepoint >= 8288 and codepoint <= 8303 then
            give back yes
        end
        if codepoint is 65279 then
            give back yes
        end
        if codepoint >= 65529 and codepoint <= 65531 then
            give back yes
        end
        if codepoint is 69821 or codepoint is 69837 then
            give back yes
        end
        if codepoint >= 78896 and codepoint <= 78943 then
            give back yes
        end
        if codepoint >= 113824 and codepoint <= 113827 then
            give back yes
        end
        if codepoint >= 119155 and codepoint <= 119162 then
            give back yes
        end
        if codepoint is 917505 then
            give back yes
        end
        if codepoint >= 917536 and codepoint <= 917631 then
            give back yes
        end
        // Confusable dot characters: reject dot-lookalikes in path-safe
        // patterns and subjects so fullwidth/ideographic dots cannot masquerade
        // as traversal or trailing-dot segments.
        if codepoint is 1793 or codepoint is 1794 then
            give back yes
        end
        if codepoint >= 5867 and codepoint <= 5869 then
            give back yes
        end
        if codepoint is 8228 or codepoint is 8231 then
            give back yes
        end
        if codepoint is 12290 then
            give back yes
        end
        if codepoint is 65106 then
            give back yes
        end
        if codepoint is 65294 then
            give back yes
        end
        if codepoint is 65377 then
            give back yes
        end
        give back no
    end
    to _sgm_path_pattern_safe(pattern, budget)
        set sgm_pps_data to bytes.from_text(pattern)
        set sgm_pps_total to length(sgm_pps_data)
        if sgm_pps_total is 0 then
            give back {safe: yes, budget: budget}
        end
        if _sgm_path_has_control(sgm_pps_data, sgm_pps_total) is yes then
            give back {safe: no, budget: budget}
        end
        if sgm_pps_data[0] is 47 then
            give back {safe: no, budget: budget}
        end
        if sgm_pps_data[0] is 92 then
            // A leading backslash that escapes a glob metacharacter is an
            // ordinary literal escape, not a Windows rooted separator. Keep
            // rejecting non-metacharacter and separator escapes such as "\a",
            // "\\server" and "\/".
            if sgm_pps_total < 2 then
                give back {safe: no, budget: budget}
            end
            set sgm_pps_escaped to sgm_pps_data[1]
            if not (sgm_pps_escaped is 42 or sgm_pps_escaped is 63 or sgm_pps_escaped is 91 or sgm_pps_escaped is 93 or sgm_pps_escaped is 123 or sgm_pps_escaped is 125) then
                give back {safe: no, budget: budget}
            end
        end
        if _sgm_windows_drive_prefix(sgm_pps_data, sgm_pps_total) is yes then
            give back {safe: no, budget: budget}
        end
        set sgm_pps_closes to _sgm_class_close_map(sgm_pps_data, sgm_pps_total)
        set sgm_pps_start to 0
        set sgm_pps_index to 0
        while sgm_pps_index < sgm_pps_total
            set sgm_pps_byte to sgm_pps_data[sgm_pps_index]
            if sgm_pps_byte is 92 then
                if sgm_pps_index + 1 >= sgm_pps_total then
                    // A trailing escape compiles to a literal backslash,
                    // which is outside the path separator policy.
                    give back {safe: no, budget: budget}
                else
                    set sgm_pps_next_stop to _sgm_char_stop(sgm_pps_data, sgm_pps_index + 1, sgm_pps_total)
                    set sgm_pps_next_byte to sgm_pps_data[sgm_pps_index + 1]
                    if sgm_pps_next_byte is 92 then
                        // An escaped backslash is a literal separator in the
                        // portable path syntax; validate the segment before it
                        // and continue with the next segment.
                        if sgm_pps_index - sgm_pps_start is 0 then
                            give back {safe: no, budget: budget}
                        end
                        if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_index) is yes then
                            give back {safe: no, budget: budget}
                        end
                        if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, yes, sgm_pps_closes) is no then
                            give back {safe: no, budget: budget}
                        end
                        set sgm_pps_seg to _sgm_path_segment_regex_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, budget)
                        set budget to sgm_pps_seg.budget
                        if sgm_pps_seg.safe is no then
                            give back {safe: no, budget: budget}
                        end
                        set sgm_pps_start to sgm_pps_next_stop
                        set sgm_pps_index to sgm_pps_next_stop
                    else if sgm_pps_next_byte is 47 then
                        // Escaped slash is the portable separator alias and
                        // compiles to a literal "/", so validate the segment
                        // before it.
                        if sgm_pps_index - sgm_pps_start is 0 then
                            give back {safe: no, budget: budget}
                        end
                        if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_index) is yes then
                            give back {safe: no, budget: budget}
                        end
                        if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, yes, sgm_pps_closes) is no then
                            give back {safe: no, budget: budget}
                        end
                        set sgm_pps_seg to _sgm_path_segment_regex_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, budget)
                        set budget to sgm_pps_seg.budget
                        if sgm_pps_seg.safe is no then
                            give back {safe: no, budget: budget}
                        end
                        set sgm_pps_start to sgm_pps_next_stop
                        set sgm_pps_index to sgm_pps_next_stop
                    else
                        set sgm_pps_index to sgm_pps_next_stop
                    end
                end
            else if sgm_pps_byte is 47 then
                if sgm_pps_index - sgm_pps_start is 0 then
                    give back {safe: no, budget: budget}
                end
                if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_index) is yes then
                    give back {safe: no, budget: budget}
                end
                if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, yes, sgm_pps_closes) is no then
                    give back {safe: no, budget: budget}
                end
                set sgm_pps_seg to _sgm_path_segment_regex_safe(sgm_pps_data, sgm_pps_start, sgm_pps_index, budget)
                set budget to sgm_pps_seg.budget
                if sgm_pps_seg.safe is no then
                    give back {safe: no, budget: budget}
                end
                set sgm_pps_start to sgm_pps_index + 1
                set sgm_pps_index to sgm_pps_index + 1
            else if sgm_pps_byte is 91 then
                // Skip bracket classes atomically: slash and dot bytes inside
                // a class are not path separators or literal dot segments.
                set sgm_pps_class_end to sgm_pps_closes[sgm_pps_index]
                if sgm_pps_class_end < 0 then
                    set sgm_pps_index to _sgm_char_stop(sgm_pps_data, sgm_pps_index, sgm_pps_total)
                else
                    set sgm_pps_index to sgm_pps_class_end
                end
            else
                set sgm_pps_index to _sgm_char_stop(sgm_pps_data, sgm_pps_index, sgm_pps_total)
            end
        end
        if sgm_pps_start < sgm_pps_total then
            if _sgm_path_dot_segment(sgm_pps_data, sgm_pps_start, sgm_pps_total) is yes then
                give back {safe: no, budget: budget}
            end
            if _sgm_path_segment_windows_safe(sgm_pps_data, sgm_pps_start, sgm_pps_total, yes, sgm_pps_closes) is no then
                give back {safe: no, budget: budget}
            end
            set sgm_pps_seg to _sgm_path_segment_regex_safe(sgm_pps_data, sgm_pps_start, sgm_pps_total, budget)
            set budget to sgm_pps_seg.budget
            if sgm_pps_seg.safe is no then
                give back {safe: no, budget: budget}
            end
        end
        give back {safe: yes, budget: budget}
    end
    to _sgm_path_subject_safe(subject)
        set sgm_pss_data to bytes.from_text(subject)
        set sgm_pss_total to length(sgm_pss_data)
        if sgm_pss_total is 0 then
            give back yes
        end
        if _sgm_path_has_control(sgm_pss_data, sgm_pss_total) is yes then
            give back no
        end
        // Lexical separator policy: both "/" and "\" separate path
        // segments; either leading separator is a rooted/absolute path and
        // therefore unsafe. Backslashes are never literal subject bytes.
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
                if _sgm_path_segment_windows_safe(sgm_pss_data, sgm_pss_start, sgm_pss_index, no, []) is no then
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
            if _sgm_path_segment_windows_safe(sgm_pss_data, sgm_pss_start, sgm_pss_total, no, []) is no then
                give back no
            end
        end
        give back yes
    end
    to _sgm_path_pattern_safe_budgeted(pattern, budget)
        // Charge the complete path validation up front: every byte can begin
        // a segment, and each bracket-class segment scans the Windows
        // device-name table and compiles a regex probe. Charge a conservative
        // probe estimate from the bracket count before scanning so a pattern
        // packed with tiny class-only segments cannot force hundreds of
        // thousands of probes, while the per-probe charges inside
        // _sgm_path_segment_regex_safe meter the live work end to end.
        set sgm_ppsb_data to bytes.from_text(pattern)
        set sgm_ppsb_bytes to length(sgm_ppsb_data)
        set sgm_ppsb_classes to 0
        set sgm_ppsb_index to 0
        while sgm_ppsb_index < sgm_ppsb_bytes
            if sgm_ppsb_data[sgm_ppsb_index] is 91 then
                set sgm_ppsb_classes to sgm_ppsb_classes + 1
            end
            set sgm_ppsb_index to sgm_ppsb_index + 1
        end
        set budget to _sgm_budget_work(budget, _sgm_sat_mul(sgm_ppsb_bytes, 3 + length(SGM_WINDOWS_DEVICE_NAMES)))
        set sgm_ppsb_probe_work to _sgm_sat_mul(sgm_ppsb_classes, length(SGM_WINDOWS_DEVICE_NAMES))
        set sgm_ppsb_probe_work to _sgm_sat_mul(sgm_ppsb_probe_work, 2 * SGM_DEVICE_PROBE_WORK)
        set budget to _sgm_budget_work(budget, sgm_ppsb_probe_work)
        set sgm_ppsb_result to _sgm_path_pattern_safe(pattern, budget)
        give back {safe: sgm_ppsb_result.safe, budget: sgm_ppsb_result.budget}
    end
    to _sgm_compile_expression_work(pattern, safe_mode, budget)
        _sgm_require_pattern(pattern, "glob pattern")
        if safe_mode then
            set sgm_ce_safe to _sgm_path_pattern_safe_budgeted(pattern, budget)
            set budget to sgm_ce_safe.budget
            if sgm_ce_safe.safe is no then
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
                    set sgm_ce_alt_safe to _sgm_path_pattern_safe_budgeted(sgm_ce_alternative, budget)
                    set budget to sgm_ce_alt_safe.budget
                    if sgm_ce_alt_safe.safe is no then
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
                set sgm_ce_expanded_safe to _sgm_path_pattern_safe_budgeted(sgm_ce_alternative, budget)
                set budget to sgm_ce_expanded_safe.budget
                if sgm_ce_expanded_safe.safe is no then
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
    to _sgm_is_pattern(pattern, budget)
        _sgm_require_pattern(pattern, "glob pattern")
        set sgm_ip_data to bytes.from_text(pattern)
        set sgm_ip_total to length(sgm_ip_data)
        set budget to _sgm_budget_work(budget, _sgm_sat_add(_sgm_sat_mul(sgm_ip_total, 8), 32))
        set sgm_ip_closes to _sgm_class_close_map(sgm_ip_data, sgm_ip_total)
        set sgm_ip_braces_literal to _sgm_has_unclosed_brace(sgm_ip_data, sgm_ip_total, sgm_ip_closes)
        set sgm_ip_index to 0
        while sgm_ip_index < sgm_ip_total
            set sgm_ip_byte to sgm_ip_data[sgm_ip_index]
            if sgm_ip_byte is 92 then
                set sgm_ip_index to _sgm_char_stop(sgm_ip_data, sgm_ip_index + 1, sgm_ip_total)
            else if sgm_ip_byte is 42 or sgm_ip_byte is 63 then
                give back yes
            else if sgm_ip_byte is 91 then
                // The shared class map classifies malformed POSIX classes
                // such as [[:bogus:]] exactly as the compiler does.
                if sgm_ip_closes[sgm_ip_index] >= 0 then
                    give back yes
                end
                set sgm_ip_index to sgm_ip_index + 1
            else if sgm_ip_byte is 123 and sgm_ip_braces_literal is no then
                give back yes
            else
                set sgm_ip_index to _sgm_char_stop(sgm_ip_data, sgm_ip_index, sgm_ip_total)
            end
        end
        give back no
    end
    to _sgm_record_meta(value, label, budget)
        if not is_record(value) then
            _sgm_fail(label + " must be a compiled glob record")
        end
        if not ("pattern" is in keys(value)) then
            _sgm_fail(label + " must contain a pattern field; raw regex records are not accepted")
        end
        set sgm_rm_pattern to collections.field(value, "pattern")
        _sgm_require_pattern(sgm_rm_pattern, label + " pattern")
        set budget to _sgm_budget_pattern(budget, sgm_rm_pattern)
        set sgm_rm_safe to no
        if "path_safe" is in keys(value) then
            set sgm_rm_path_safe to collections.field(value, "path_safe")
            if not (sgm_rm_path_safe is yes or sgm_rm_path_safe is no) then
                _sgm_fail(label + " path_safe must be yes or no")
            end
            if sgm_rm_path_safe is yes then
                set sgm_rm_safe to yes
            end
        end
        set sgm_rm_regex to nothing
        if "regex" is in keys(value) then
            set sgm_rm_regex to collections.field(value, "regex")
            _sgm_require_text(sgm_rm_regex, label + " regex", SGM_MAX_REGEX_BYTES)
            _sgm_check_regex_size(sgm_rm_regex)
        end
        give back {pattern: sgm_rm_pattern, regex: sgm_rm_regex, safe: sgm_rm_safe, budget: budget}
    end
    to _sgm_record_fields(value, label, budget)
        set sgm_rf_meta to _sgm_record_meta(value, label, budget)
        set budget to sgm_rf_meta.budget
        if sgm_rf_meta.regex is not nothing then
            set sgm_rf_expected_result to _sgm_compile_expression_work(sgm_rf_meta.pattern, sgm_rf_meta.safe, budget)
            set budget to sgm_rf_expected_result.budget
            if sgm_rf_meta.regex is not sgm_rf_expected_result.regex then
                _sgm_fail(label + " regex does not agree with its pattern")
            end
        end
        give back {pattern: sgm_rf_meta.pattern, regex: sgm_rf_meta.regex, safe: sgm_rf_meta.safe, budget: budget}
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
    to _sgm_regex_guard_at(data, index, total, guard)
        set sgm_rga_needle to bytes.from_text(guard)
        set sgm_rga_length to length(sgm_rga_needle)
        if index + sgm_rga_length > total then
            give back no
        end
        set sgm_rga_offset to 0
        while sgm_rga_offset < sgm_rga_length
            if data[index + sgm_rga_offset] is not sgm_rga_needle[sgm_rga_offset] then
                give back no
            end
            set sgm_rga_offset to sgm_rga_offset + 1
        end
        give back yes
    end
    to _sgm_regex_guard_metrics(text)
        // Measure a guard scaffold structurally instead of collapsing it to a
        // single wildcard: every unbounded quantifier and group nesting level
        // inside the scaffold adds real engine choice depth.
        set sgm_rgm_data to bytes.from_text(text)
        set sgm_rgm_total to length(sgm_rgm_data)
        set sgm_rgm_index to 0
        set sgm_rgm_in_class to no
        set sgm_rgm_depth to 0
        set sgm_rgm_max_depth to 0
        set sgm_rgm_quantifiers to 0
        while sgm_rgm_index < sgm_rgm_total
            set sgm_rgm_byte to sgm_rgm_data[sgm_rgm_index]
            if sgm_rgm_in_class then
                if sgm_rgm_byte is 92 then
                    set sgm_rgm_index to sgm_rgm_index + 2
                else
                    if sgm_rgm_byte is 93 then
                        set sgm_rgm_in_class to no
                    end
                    set sgm_rgm_index to sgm_rgm_index + 1
                end
            else if sgm_rgm_byte is 92 then
                set sgm_rgm_index to sgm_rgm_index + 2
            else if sgm_rgm_byte is 91 then
                set sgm_rgm_in_class to yes
                set sgm_rgm_index to sgm_rgm_index + 1
            else if sgm_rgm_byte is 40 then
                set sgm_rgm_depth to sgm_rgm_depth + 1
                if sgm_rgm_depth > sgm_rgm_max_depth then
                    set sgm_rgm_max_depth to sgm_rgm_depth
                end
                set sgm_rgm_index to sgm_rgm_index + 1
                if sgm_rgm_index + 1 < sgm_rgm_total then
                    if sgm_rgm_data[sgm_rgm_index] is 63 and sgm_rgm_data[sgm_rgm_index + 1] is 58 then
                        set sgm_rgm_index to sgm_rgm_index + 2
                    end
                end
            else if sgm_rgm_byte is 41 then
                if sgm_rgm_depth > 0 then
                    set sgm_rgm_depth to sgm_rgm_depth - 1
                end
                set sgm_rgm_index to sgm_rgm_index + 1
            else if sgm_rgm_byte is 42 or sgm_rgm_byte is 43 or sgm_rgm_byte is 63 then
                set sgm_rgm_quantifiers to sgm_rgm_quantifiers + 1
                set sgm_rgm_index to sgm_rgm_index + 1
            else
                set sgm_rgm_index to sgm_rgm_index + 1
            end
        end
        give back {quantifiers: sgm_rgm_quantifiers, depth: sgm_rgm_max_depth}
    end
    to _sgm_regex_nested_group_weight(data)
        // Conservative structural work estimate for any grouped quantifiers,
        // independent of the exact guard token spelling. Every quantifier that
        // lives inside at least one group is multiplied by the maximum group
        // nesting depth, so nested unbounded scaffolds cannot be collapsed to
        // a single simple wildcard even if their text later changes.
        set sgm_ngw_total to length(data)
        set sgm_ngw_index to 0
        set sgm_ngw_depth to 0
        set sgm_ngw_max_depth to 0
        set sgm_ngw_quantifiers to 0
        while sgm_ngw_index < sgm_ngw_total
            set sgm_ngw_byte to data[sgm_ngw_index]
            if sgm_ngw_byte is 92 then
                if sgm_ngw_index + 1 < sgm_ngw_total then
                    set sgm_ngw_index to sgm_ngw_index + 2
                else
                    set sgm_ngw_index to sgm_ngw_index + 1
                end
            else if sgm_ngw_byte is 91 then
                set sgm_ngw_index to sgm_ngw_index + 1
                while sgm_ngw_index < sgm_ngw_total
                    if data[sgm_ngw_index] is 92 then
                        set sgm_ngw_index to sgm_ngw_index + 2
                    else
                        if data[sgm_ngw_index] is 93 then
                            set sgm_ngw_index to sgm_ngw_index + 1
                            break
                        end
                        set sgm_ngw_index to sgm_ngw_index + 1
                    end
                end
            else if sgm_ngw_byte is 40 then
                set sgm_ngw_depth to sgm_ngw_depth + 1
                if sgm_ngw_depth > sgm_ngw_max_depth then
                    set sgm_ngw_max_depth to sgm_ngw_depth
                end
                set sgm_ngw_index to sgm_ngw_index + 1
                if sgm_ngw_index + 1 < sgm_ngw_total then
                    if data[sgm_ngw_index] is 63 and data[sgm_ngw_index + 1] is 58 then
                        set sgm_ngw_index to sgm_ngw_index + 2
                    end
                end
            else if sgm_ngw_byte is 41 then
                if sgm_ngw_depth > 0 then
                    set sgm_ngw_depth to sgm_ngw_depth - 1
                end
                set sgm_ngw_index to sgm_ngw_index + 1
            else if sgm_ngw_byte is 42 or sgm_ngw_byte is 43 or sgm_ngw_byte is 63 then
                if sgm_ngw_depth > 0 then
                    set sgm_ngw_quantifiers to sgm_ngw_quantifiers + 1
                end
                set sgm_ngw_index to sgm_ngw_index + 1
            else
                set sgm_ngw_index to sgm_ngw_index + 1
            end
        end
        if sgm_ngw_quantifiers is 0 or sgm_ngw_max_depth is 0 then
            give back 0
        end
        give back _sgm_sat_mul(sgm_ngw_quantifiers, sgm_ngw_max_depth)
    end
    to _sgm_regex_complexity(expression)
        set sgm_rc_data to bytes.from_text(expression)
        set sgm_rc_total to length(sgm_rc_data)
        set sgm_rc_star_full to "(?:(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*[\\\\/])*(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*)?)"
        set sgm_rc_star_dirs to "(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*[\\\\/])*"
        set sgm_rc_star_guard to "(?:\\.*[^./\\\\:" + "\\p{" + "Cc}" + "][^/\\\\:" + "\\p{" + "Cc}" + "]*)?"
        set sgm_rc_full_len to length(bytes.from_text(sgm_rc_star_full))
        set sgm_rc_dirs_len to length(bytes.from_text(sgm_rc_star_dirs))
        set sgm_rc_guard_len to length(bytes.from_text(sgm_rc_star_guard))
        // Derive the guard metrics from the same constant scaffolds used for
        // guard detection so the strings and their measured complexity cannot
        // drift apart.
        set sgm_rc_full_metrics to {quantifiers: 6, depth: 2}
        set sgm_rc_dirs_metrics to {quantifiers: 3, depth: 1}
        set sgm_rc_guard_metrics to {quantifiers: 3, depth: 1}
        set sgm_rc_index to 0
        set sgm_rc_in_class to no
        set sgm_rc_branch_factor to 1
        set sgm_rc_branch_stars to 0
        set sgm_rc_has_alt to no
        set sgm_rc_stack to []
        set sgm_rc_guard_tokens to 0
        set sgm_rc_guard_quantifiers to 0
        set sgm_rc_guard_depth to 0
        set sgm_rc_guard_weight to 0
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
                set sgm_rc_matched_guard to no
                if sgm_rc_index + 1 < sgm_rc_total then
                    if sgm_rc_data[sgm_rc_index + 1] is 63 then
                        if _sgm_regex_guard_at(sgm_rc_data, sgm_rc_index, sgm_rc_total, sgm_rc_star_full) then
                            set sgm_rc_matched_guard to yes
                            set sgm_rc_guard_tokens to sgm_rc_guard_tokens + 1
                            set sgm_rc_guard_quantifiers to sgm_rc_guard_quantifiers + sgm_rc_full_metrics.quantifiers
                            if sgm_rc_full_metrics.depth > sgm_rc_guard_depth then
                                set sgm_rc_guard_depth to sgm_rc_full_metrics.depth
                            end
                            set sgm_rc_guard_weight to sgm_rc_guard_weight + sgm_rc_full_metrics.quantifiers * sgm_rc_full_metrics.depth
                            set sgm_rc_branch_stars to sgm_rc_branch_stars + 1
                            set sgm_rc_index to sgm_rc_index + sgm_rc_full_len
                        else if _sgm_regex_guard_at(sgm_rc_data, sgm_rc_index, sgm_rc_total, sgm_rc_star_dirs) then
                            set sgm_rc_matched_guard to yes
                            set sgm_rc_guard_tokens to sgm_rc_guard_tokens + 1
                            set sgm_rc_guard_quantifiers to sgm_rc_guard_quantifiers + sgm_rc_dirs_metrics.quantifiers
                            if sgm_rc_dirs_metrics.depth > sgm_rc_guard_depth then
                                set sgm_rc_guard_depth to sgm_rc_dirs_metrics.depth
                            end
                            set sgm_rc_guard_weight to sgm_rc_guard_weight + sgm_rc_dirs_metrics.quantifiers * sgm_rc_dirs_metrics.depth
                            set sgm_rc_branch_stars to sgm_rc_branch_stars + 1
                            set sgm_rc_index to sgm_rc_index + sgm_rc_dirs_len
                        else if _sgm_regex_guard_at(sgm_rc_data, sgm_rc_index, sgm_rc_total, sgm_rc_star_guard) then
                            set sgm_rc_matched_guard to yes
                            set sgm_rc_guard_tokens to sgm_rc_guard_tokens + 1
                            set sgm_rc_guard_quantifiers to sgm_rc_guard_quantifiers + sgm_rc_guard_metrics.quantifiers
                            if sgm_rc_guard_metrics.depth > sgm_rc_guard_depth then
                                set sgm_rc_guard_depth to sgm_rc_guard_metrics.depth
                            end
                            set sgm_rc_guard_weight to sgm_rc_guard_weight + sgm_rc_guard_metrics.quantifiers * sgm_rc_guard_metrics.depth
                            set sgm_rc_branch_stars to sgm_rc_branch_stars + 1
                            set sgm_rc_index to sgm_rc_index + sgm_rc_guard_len
                        end
                    end
                end
                if sgm_rc_matched_guard is no then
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
                    set sgm_rc_branch_factor to _sgm_sat_mul(sgm_rc_branch_factor, 2)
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
                    set sgm_rc_group_factor to _sgm_sat_mul(sgm_rc_group_max_factor, sgm_rc_top.branches)
                    if sgm_rc_group_factor > 1000000000 then
                        set sgm_rc_group_factor to 1000000001
                    end
                    set sgm_rc_branch_factor to _sgm_sat_mul(sgm_rc_top.outer_factor, sgm_rc_group_factor)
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
        set sgm_rc_factor to _sgm_sat_mul(sgm_rc_branch_factor, 1 + sgm_rc_branch_stars)
        if sgm_rc_factor > 1000000000 then
            set sgm_rc_factor to 1000000001
        end
        set sgm_rc_literal to _sgm_regex_literal_bound(sgm_rc_data)
        set sgm_rc_common to _sgm_regex_common_literal_bound(sgm_rc_data)
        set sgm_rc_regex_bytes to length(bytes.from_text(expression))
        set sgm_rc_nested_weight to _sgm_regex_nested_group_weight(sgm_rc_data)
        if sgm_rc_nested_weight > sgm_rc_guard_weight then
            set sgm_rc_guard_weight to sgm_rc_nested_weight
        end
        give back {factor: sgm_rc_factor, stars: sgm_rc_branch_stars, literal: sgm_rc_literal, common_literal: sgm_rc_common, regex_bytes: sgm_rc_regex_bytes, guards: sgm_rc_guard_tokens, guard_quantifiers: sgm_rc_guard_quantifiers, guard_depth: sgm_rc_guard_depth, guard_weight: sgm_rc_guard_weight}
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
                if sgm_rl_index + 1 < sgm_rl_total then
                    if data[sgm_rl_index + 1] is 65 or data[sgm_rl_index + 1] is 122 then
                        set sgm_rl_index to sgm_rl_index + 2
                    else
                        set sgm_rl_literal to sgm_rl_literal + 1
                        set sgm_rl_index to sgm_rl_index + 2
                    end
                else
                    set sgm_rl_literal to sgm_rl_literal + 1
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
                if sgm_rcl_index + 1 < sgm_rcl_total then
                    if data[sgm_rcl_index + 1] is 65 or data[sgm_rcl_index + 1] is 122 then
                        set sgm_rcl_index to sgm_rcl_index + 2
                    else
                        if sgm_rcl_depth is 0 then
                            set sgm_rcl_common to sgm_rcl_common + 1
                        end
                        set sgm_rcl_index to sgm_rcl_index + 2
                    end
                else
                    if sgm_rcl_depth is 0 then
                        set sgm_rcl_common to sgm_rcl_common + 1
                    end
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
    to _sgm_gcd(first, second)
        set sgm_g_residue to first
        set sgm_g_divisor to second
        while sgm_g_divisor > 0
            set sgm_g_next to sgm_g_residue % sgm_g_divisor
            set sgm_g_residue to sgm_g_divisor
            set sgm_g_divisor to sgm_g_next
        end
        give back sgm_g_residue
    end
    to _sgm_match_work_estimate(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal, guard_weight)
        // With unbounded wildcards the engine can retry each literal byte at
        // every subject position (subject x literal backtracking), multiplied
        // by alternation branches. Path-safe wildcard scaffolds add nested
        // guard quantifiers whose cost scales with guard depth and subject
        // length, so charge guard_weight * (subject + 1) explicitly instead
        // of collapsing the scaffold to one wildcard. Without wildcards, regex
        // matching is linear-ish; shared prefix/suffix literals are charged
        // once while per-branch literals scale with the alternation factor,
        // and the full regex length is always included. Every product/sum is
        // saturated at SGM_SAFE_INT_MAX so comparisons against the match
        // budget remain exact on IEEE-754 Number runtimes.
        set sgm_mwe_subject to _sgm_sat_add(subject_bytes, 1)
        set sgm_mwe_guard to _sgm_sat_mul(guard_weight, sgm_mwe_subject)
        if stars > 0 then
            set sgm_mwe_work to _sgm_sat_mul(factor, sgm_mwe_subject)
            set sgm_mwe_work to _sgm_sat_mul(sgm_mwe_work, _sgm_sat_add(literal_bytes, 1))
            set sgm_mwe_work to _sgm_sat_add(sgm_mwe_work, sgm_mwe_guard)
            give back _sgm_sat_add(sgm_mwe_work, regex_bytes)
        end
        set sgm_mwe_branch to literal_bytes - common_literal
        if sgm_mwe_branch < 0 then
            set sgm_mwe_branch to 0
        end
        set sgm_mwe_work to _sgm_sat_add(subject_bytes, common_literal)
        set sgm_mwe_branch_work to _sgm_sat_mul(factor, _sgm_sat_add(sgm_mwe_branch, 1))
        set sgm_mwe_work to _sgm_sat_add(sgm_mwe_work, sgm_mwe_branch_work)
        set sgm_mwe_work to _sgm_sat_add(sgm_mwe_work, sgm_mwe_guard)
        give back _sgm_sat_add(sgm_mwe_work, regex_bytes)
    end
    to _sgm_list_work_estimate(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal, path_safe, guard_weight)
        // Charge the aggregate list budget with the same conservative metric
        // enforced by _sgm_check_match_metrics on every attempted match,
        // including the backtracking literal factor, regex size, bounded
        // wildcard allocation ambiguity, nested guard quantifiers, and
        // path-subject validation scan.
        set sgm_lwe_work to _sgm_match_work_estimate(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal, guard_weight)
        set sgm_lwe_alloc to _sgm_star_allocation_work(stars, subject_bytes, literal_bytes, guard_weight)
        if sgm_lwe_alloc > sgm_lwe_work then
            set sgm_lwe_work to sgm_lwe_alloc
        end
        if path_safe then
            set sgm_lwe_work to _sgm_sat_add(sgm_lwe_work, _sgm_sat_add(subject_bytes, 1))
        end
        give back sgm_lwe_work
    end
    to _sgm_star_allocation_work(stars, subject_bytes, literal_bytes, guard_weight)
        // Integer work model for sequential unbounded wildcards. Each extra
        // wildcard doubles the number of anchor/split configurations, which is
        // charged against literal anchors, plus one measured scan per star over
        // the subject. Even a single wildcard whose path-safe guard contains
        // nested unbounded quantifiers pays a guard scan over the subject.
        set sgm_saw_side to _sgm_sat_add(subject_bytes, 1)
        if stars < 2 then
            give back _sgm_sat_add(1, _sgm_sat_mul(guard_weight, sgm_saw_side))
        end
        set sgm_saw_quad to _sgm_sat_mul(sgm_saw_side, sgm_saw_side)
        if sgm_saw_quad > SGM_MAX_MATCH_WORK then
            give back SGM_MAX_MATCH_WORK + 1
        end
        // Combinatorial split locations: C(subject + stars - 1, stars - 1).
        set sgm_saw_n to _sgm_sat_add(subject_bytes, stars - 1)
        set sgm_saw_r to stars - 1
        if subject_bytes < sgm_saw_r then
            set sgm_saw_r to subject_bytes
        end
        set sgm_saw_value to 1
        set sgm_saw_index to 1
        while sgm_saw_index <= sgm_saw_r
            // Exact multiplicative recurrence with gcd reduction: the product
            // stays far below 2^53 for bounded inputs, and the explicit
            // threshold comparison makes the saturation guard exact even if a
            // helper is called directly with larger values.
            set sgm_saw_numerator to sgm_saw_n - sgm_saw_r + sgm_saw_index
            set sgm_saw_denominator to sgm_saw_index
            set sgm_saw_divisor to _sgm_gcd(sgm_saw_numerator, sgm_saw_denominator)
            set sgm_saw_numerator to sgm_saw_numerator / sgm_saw_divisor
            set sgm_saw_denominator to sgm_saw_denominator / sgm_saw_divisor
            set sgm_saw_divisor to _sgm_gcd(sgm_saw_value, sgm_saw_denominator)
            set sgm_saw_value to sgm_saw_value / sgm_saw_divisor
            set sgm_saw_denominator to sgm_saw_denominator / sgm_saw_divisor
            set sgm_saw_product to _sgm_sat_mul(sgm_saw_value, sgm_saw_numerator)
            set sgm_saw_limit to _sgm_sat_mul(SGM_MAX_MATCH_WORK, sgm_saw_denominator)
            if sgm_saw_product > sgm_saw_limit then
                give back SGM_MAX_MATCH_WORK + 1
            end
            set sgm_saw_value to sgm_saw_product / sgm_saw_denominator
            if sgm_saw_value > SGM_MAX_MATCH_WORK then
                give back SGM_MAX_MATCH_WORK + 1
            end
            set sgm_saw_index to sgm_saw_index + 1
        end
        if sgm_saw_value > sgm_saw_quad then
            give back sgm_saw_value
        end
        give back sgm_saw_quad
    end
    to _sgm_check_match_metrics(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal, guard_weight)
        if _sgm_match_work_estimate(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal, guard_weight) > SGM_MAX_MATCH_WORK then
            _sgm_fail("glob match exceeds the work budget")
        end
        // Sequence of unbounded wildcards creates split/allocation ambiguity
        // in a backtracking engine. Charge the bounded integer work model
        // instead of rejecting every pattern with a fixed star count.
        if _sgm_star_allocation_work(stars, subject_bytes, literal_bytes, guard_weight) > SGM_MAX_MATCH_WORK then
            _sgm_fail("glob match exceeds the work budget")
        end
    end
    to _sgm_check_match_work(expression, subject)
        set sgm_cmw_complexity to _sgm_regex_complexity(expression)
        set sgm_cmw_bytes to length(bytes.from_text(subject))
        _sgm_check_match_metrics(sgm_cmw_complexity.factor, sgm_cmw_complexity.stars, sgm_cmw_bytes, sgm_cmw_complexity.literal, sgm_cmw_complexity.regex_bytes, sgm_cmw_complexity.common_literal, sgm_cmw_complexity.guard_weight)
    end
    to _sgm_regex_matches_checked(expression, subject, safe_mode, factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal, guard_weight)
        if safe_mode and _sgm_path_subject_safe(subject) is no then
            give back no
        end
        _sgm_check_match_metrics(factor, stars, subject_bytes, literal_bytes, regex_bytes, common_literal, guard_weight)
        set sgm_rmc_matched to no
        try
            set sgm_rmc_matched to regex.is_match(subject, expression)
        catch problem
            _sgm_fail("glob regex evaluation failed")
        end
        if sgm_rmc_matched then
            give back yes
        end
        give back no
    end
    to _sgm_regex_matches(expression, subject, safe_mode)
        set sgm_rm_complexity to _sgm_regex_complexity(expression)
        set sgm_rm_bytes to length(bytes.from_text(subject))
        give back _sgm_regex_matches_checked(expression, subject, safe_mode, sgm_rm_complexity.factor, sgm_rm_complexity.stars, sgm_rm_bytes, sgm_rm_complexity.literal, sgm_rm_complexity.regex_bytes, sgm_rm_complexity.common_literal, sgm_rm_complexity.guard_weight)
    end
    to _sgm_compiled_record(pattern, safe_mode, budget)
        _sgm_require_pattern(pattern, "glob pattern")
        set budget to _sgm_budget_pattern(budget, pattern)
        give back _sgm_compiled_record_charged(pattern, safe_mode, budget)
    end
    to _sgm_compiled_record_result(pattern, regex, path_mode, safe_mode, alternatives)
        // Path-safe records deliberately omit the raw regex field so callers
        // cannot bypass the subject guard by pulling regex text out and using
        // regex.is_match directly. Matching APIs recompile from pattern and
        // apply _sgm_path_subject_safe; default unsafe records still expose
        // their regex for backwards compatibility.
        if safe_mode then
            give back {pattern: pattern, path_mode: path_mode, path_safe: safe_mode, alternatives: alternatives}
        end
        give back {pattern: pattern, regex: regex, path_mode: path_mode, path_safe: safe_mode, alternatives: alternatives}
    end
    to _sgm_compiled_record_charged(pattern, safe_mode, budget)
        if safe_mode then
            set sgm_cr_safe to _sgm_path_pattern_safe_budgeted(pattern, budget)
            set budget to sgm_cr_safe.budget
            if sgm_cr_safe.safe is no then
                _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
            end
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
                    set sgm_cr_alt_safe to _sgm_path_pattern_safe_budgeted(sgm_cr_alternative, budget)
                    set budget to sgm_cr_alt_safe.budget
                    if sgm_cr_alt_safe.safe is no then
                        _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
                    end
                end
            end
            _sgm_check_regex_size(sgm_cr_regex)
            set sgm_cr_result to _sgm_compiled_record_result(pattern, sgm_cr_regex, sgm_cr_path_mode, safe_mode, sgm_cr_alternatives)
            give back {result: sgm_cr_result, regex: sgm_cr_regex, budget: budget}
        end
        set sgm_cr_expand_result to _sgm_expand_braces(pattern, budget)
        set budget to sgm_cr_expand_result.budget
        set sgm_cr_expanded to sgm_cr_expand_result.options
        if safe_mode then
            for each sgm_cr_alternative in sgm_cr_expanded
                set sgm_cr_expanded_safe to _sgm_path_pattern_safe_budgeted(sgm_cr_alternative, budget)
                set budget to sgm_cr_expanded_safe.budget
                if sgm_cr_expanded_safe.safe is no then
                    _sgm_fail("glob path pattern must be relative and free of dot traversal segments")
                end
            end
        end
        set sgm_cr_compile_result to _sgm_compile_expanded(sgm_cr_expanded, sgm_cr_path_mode, safe_mode, budget)
        set sgm_cr_regex to _sgm_check_regex_size(sgm_cr_compile_result.regex)
        set sgm_cr_result to _sgm_compiled_record_result(pattern, sgm_cr_regex, sgm_cr_path_mode, safe_mode, sgm_cr_expanded)
        give back {result: sgm_cr_result, regex: sgm_cr_regex, budget: sgm_cr_compile_result.budget}
    end
    to glob_compile(pattern)
        if is_record(pattern) then
            set sgm_gc_meta to _sgm_record_meta(pattern, "glob_compile record", _sgm_budget_new())
            set sgm_gc_compiled to _sgm_compiled_record_charged(sgm_gc_meta.pattern, sgm_gc_meta.safe, sgm_gc_meta.budget)
            if sgm_gc_meta.regex is not nothing then
                if sgm_gc_meta.regex is not sgm_gc_compiled.regex then
                    _sgm_fail("glob_compile record regex does not agree with its pattern")
                end
            end
            give back sgm_gc_compiled.result
        end
        set sgm_gc_compiled to _sgm_compiled_record(pattern, no, _sgm_budget_new())
        give back sgm_gc_compiled.result
    end
    to glob_compile_path(pattern)
        if is_record(pattern) then
            set sgm_gcp_meta to _sgm_record_meta(pattern, "glob_compile_path record", _sgm_budget_new())
            set sgm_gcp_budget to sgm_gcp_meta.budget
            if sgm_gcp_meta.regex is not nothing and sgm_gcp_meta.safe is no then
                set sgm_gcp_expected to _sgm_compile_expression_work(sgm_gcp_meta.pattern, no, sgm_gcp_budget)
                set sgm_gcp_budget to sgm_gcp_expected.budget
                if sgm_gcp_meta.regex is not sgm_gcp_expected.regex then
                    _sgm_fail("glob_compile_path record regex does not agree with its pattern")
                end
            end
            set sgm_gcp_compiled to _sgm_compiled_record_charged(sgm_gcp_meta.pattern, yes, sgm_gcp_budget)
            if sgm_gcp_meta.regex is not nothing and sgm_gcp_meta.safe is yes then
                if sgm_gcp_meta.regex is not sgm_gcp_compiled.regex then
                    _sgm_fail("glob_compile_path record regex does not agree with its pattern")
                end
            end
            give back sgm_gcp_compiled.result
        end
        set sgm_gcp_compiled to _sgm_compiled_record(pattern, yes, _sgm_budget_new())
        give back sgm_gcp_compiled.result
    end
    to glob_to_regex(pattern)
        if is_record(pattern) then
            set sgm_gtr_meta to _sgm_record_meta(pattern, "compiled glob", _sgm_budget_new())
            if sgm_gtr_meta.safe is yes then
                _sgm_fail("path-safe compiled glob is a non-bypassable matcher and has no raw regex")
            end
            give back _sgm_expression_from(pattern, "compiled glob", no, _sgm_budget_new()).regex
        end
        give back _sgm_compile_expression(pattern, no, _sgm_budget_new()).regex
    end
    to glob_path_subject_safe(subject)
        _sgm_require_subject(subject, "glob subject")
        give back _sgm_path_subject_safe(subject)
    end
    to glob_is_pattern(pattern)
        if is_record(pattern) then
            set sgm_gip_fields to _sgm_record_fields(pattern, "compiled glob", _sgm_budget_new())
            give back _sgm_is_pattern(sgm_gip_fields.pattern, _sgm_budget_new())
        end
        give back _sgm_is_pattern(pattern, _sgm_budget_new())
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
    to _sgm_list_contains_record(items)
        set sgm_lcr_seen to 0
        for each sgm_lcr_item in items
            if sgm_lcr_seen >= SGM_MAX_LIST_ITEMS then
                break
            end
            set sgm_lcr_seen to sgm_lcr_seen + 1
            if is_record(sgm_lcr_item) then
                give back yes
            end
        end
        give back no
    end
    to _sgm_match_list_impl(first, second, safe_mode)
        // Canonical order is (patterns, items). When the first argument is an
        // item list and the second is a single pattern/record, the reversed
        // shape is accepted. When both arguments are lists, canonical order is
        // kept except for the unambiguous reversal where the first non-empty
        // list has no compiled records and the second contains a compiled
        // record (records cannot be item values). Two plain text lists are
        // never reversed and always use canonical (patterns, items) order.
        // Enforce the hard list length cap on both inputs before any
        // orientation scan can walk the lists.
        if is_list(first) then
            if length(first) > SGM_MAX_LIST_ITEMS then
                _sgm_fail("glob_match_list items exceed the " + to_text(SGM_MAX_LIST_ITEMS) + " item limit")
            end
        end
        if is_list(second) then
            if length(second) > SGM_MAX_LIST_ITEMS then
                _sgm_fail("glob_match_list items exceed the " + to_text(SGM_MAX_LIST_ITEMS) + " item limit")
            end
        end
        set sgm_ml_pattern to first
        set sgm_ml_items to second
        if is_list(first) and not is_list(second) then
            set sgm_ml_pattern to second
            set sgm_ml_items to first
        else if is_list(first) and is_list(second) then
            if length(first) > 0 and _sgm_list_contains_record(first) is no and _sgm_list_contains_record(second) is yes then
                set sgm_ml_pattern to second
                set sgm_ml_items to first
            end
        end
        _sgm_require_list(sgm_ml_items, "glob_match_list items")
        if length(sgm_ml_items) > SGM_MAX_LIST_ITEMS then
            _sgm_fail("glob_match_list items exceed the " + to_text(SGM_MAX_LIST_ITEMS) + " item limit")
        end
        set sgm_ml_subject_bytes to 0
        for each sgm_ml_item in sgm_ml_items
            _sgm_require_subject(sgm_ml_item, "glob_match_list item")
            set sgm_ml_subject_bytes to _sgm_sat_add(sgm_ml_subject_bytes, length(bytes.from_text(sgm_ml_item)))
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
        if _sgm_sat_mul(sgm_ml_pattern_count, length(sgm_ml_items)) > SGM_MAX_LIST_PAIRS then
            _sgm_fail("glob_match_list exceeds the pattern/item pair budget: glob match exceeds the work budget")
        end
        set sgm_ml_expressions to []
        set sgm_ml_compile_budget to _sgm_budget_new_list()
        if is_list(sgm_ml_pattern) then
            for each sgm_ml_candidate in sgm_ml_pattern
                set sgm_ml_expression to _sgm_expression_from(sgm_ml_candidate, "glob pattern", safe_mode, sgm_ml_compile_budget)
                set sgm_ml_compile_budget to sgm_ml_expression.budget
                set sgm_ml_complexity to _sgm_regex_complexity(sgm_ml_expression.regex)
                set sgm_ml_expressions to push(sgm_ml_expressions, {regex: sgm_ml_expression.regex, safe: sgm_ml_expression.safe, factor: sgm_ml_complexity.factor, stars: sgm_ml_complexity.stars, literal: sgm_ml_complexity.literal, common_literal: sgm_ml_complexity.common_literal, regex_bytes: sgm_ml_complexity.regex_bytes, guard_weight: sgm_ml_complexity.guard_weight})
            end
        else
            set sgm_ml_expression to _sgm_expression_from(sgm_ml_pattern, "glob pattern", safe_mode, sgm_ml_compile_budget)
            set sgm_ml_compile_budget to sgm_ml_expression.budget
            set sgm_ml_complexity to _sgm_regex_complexity(sgm_ml_expression.regex)
            set sgm_ml_expressions to push(sgm_ml_expressions, {regex: sgm_ml_expression.regex, safe: sgm_ml_expression.safe, factor: sgm_ml_complexity.factor, stars: sgm_ml_complexity.stars, literal: sgm_ml_complexity.literal, common_literal: sgm_ml_complexity.common_literal, regex_bytes: sgm_ml_complexity.regex_bytes, guard_weight: sgm_ml_complexity.guard_weight})
        end
        set sgm_ml_aggregate_work to 0
        set sgm_ml_result to []
        for each sgm_ml_item in sgm_ml_items
            set sgm_ml_matched to no
            set sgm_ml_item_bytes to length(bytes.from_text(sgm_ml_item))
            for each sgm_ml_active_expression in sgm_ml_expressions
                if sgm_ml_matched is no then
                    set sgm_ml_attempt_work to _sgm_sat_add(_sgm_list_work_estimate(sgm_ml_active_expression.factor, sgm_ml_active_expression.stars, sgm_ml_item_bytes, sgm_ml_active_expression.literal, sgm_ml_active_expression.regex_bytes, sgm_ml_active_expression.common_literal, sgm_ml_active_expression.safe, sgm_ml_active_expression.guard_weight), 1)
                    set sgm_ml_aggregate_work to _sgm_sat_add(sgm_ml_aggregate_work, sgm_ml_attempt_work)
                    if sgm_ml_aggregate_work > SGM_MAX_LIST_WORK then
                        _sgm_fail("glob_match_list exceeds the total match work budget: glob match exceeds the work budget")
                    end
                    if _sgm_regex_matches_checked(sgm_ml_active_expression.regex, sgm_ml_item, sgm_ml_active_expression.safe, sgm_ml_active_expression.factor, sgm_ml_active_expression.stars, sgm_ml_item_bytes, sgm_ml_active_expression.literal, sgm_ml_active_expression.regex_bytes, sgm_ml_active_expression.common_literal, sgm_ml_active_expression.guard_weight) is yes then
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
            if sgm_ge_added > sgm_ge_stop - sgm_ge_index then
                append("sgm_ge_pieces", "\\")
            end
            append("sgm_ge_pieces", _sgm_byte_text(sgm_ge_data, sgm_ge_index, sgm_ge_stop))
            set sgm_ge_bytes to sgm_ge_bytes + sgm_ge_added
            set sgm_ge_index to sgm_ge_stop
        end
        give back join(sgm_ge_pieces, "")
    end
    export glob_compile, glob_compile_path, glob_is_match, glob_is_match_path, glob_match_list, glob_match_list_path, glob_escape
    export glob_to_regex, glob_path_subject_safe, glob_is_pattern
end
