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
    constant SGM_MAX_ALTERNATIVES to 10000
    constant SGM_MAX_EXPANSION_STEPS to 50000
    constant SGM_MAX_EXPANSION_BYTES to 16777216
    constant SGM_MAX_EXPANSION_WORK to 2200000
    constant SGM_MAX_SEQUENCE_NODES to 2048
    constant SGM_MAX_POSIX_NAME_LENGTH to 6
    to _sgm_fail(reason)
        assert(no, "sys_glob_match: " + reason)
        give back nothing
    end
    to _sgm_require_text(value, label)
        if not is_text(value) then
            _sgm_fail(label + " must be text")
        end
        if text.contains(value, SGM_NUL) then
            _sgm_fail(label + " must not contain a NUL character")
        end
        give back value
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
        end
        if sgm_cs_width is 0 then
            give back index + 1
        end
        if index + sgm_cs_width > total then
            give back total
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
    to _sgm_parse_class(data, start, path_mode)
        set sgm_pc_total to length(data)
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
        while sgm_pc_index < sgm_pc_count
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
            if sgm_pc_is_range is yes then
                append("sgm_pc_pieces", "-")
            else if sgm_pc_token.posix is yes then
                append("sgm_pc_pieces", sgm_pc_token.character)
            else if sgm_pc_token.character is "-" and sgm_pc_token.escaped is no then
                append("sgm_pc_pieces", "\\-")
            else if sgm_pc_token.escaped is yes then
                append("sgm_pc_pieces", _sgm_class_escape(sgm_pc_token.character))
            else
                append("sgm_pc_pieces", _sgm_class_member(sgm_pc_token.character))
            end
            set sgm_pc_index to sgm_pc_index + 1
        end
        set sgm_pc_prefix to ""
        if sgm_pc_negated then
            set sgm_pc_prefix to "^"
            if path_mode then
                set sgm_pc_prefix to "^/"
            end
        end
        give back {regex: "[" + sgm_pc_prefix + join(sgm_pc_pieces, "") + "]", next_index: sgm_pc_position}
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
    to _sgm_check_simple_budget(segments)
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
    to _sgm_ast_sequence(nodes, combos, total_bytes)
        if length(nodes) is 0 then
            give back {options: [""], combos: 1, bytes: 0, steps: 0}
        end
        if length(nodes) is 1 then
            give back {options: nodes[0].options, combos: combos, bytes: total_bytes, steps: 0}
        end
        set sgm_as_steps to 0
        set sgm_as_projected to 1
        for each sgm_as_node in nodes
            set sgm_as_steps to sgm_as_steps + sgm_as_projected * length(sgm_as_node.options)
            if sgm_as_steps > SGM_MAX_EXPANSION_STEPS then
                _sgm_fail("glob brace expansion exceeds the step budget")
            end
            set sgm_as_projected to sgm_as_projected * length(sgm_as_node.options)
        end
        set sgm_as_results to [""]
        set sgm_as_work to 0
        for each sgm_as_node in nodes
            set sgm_as_next to []
            for each sgm_as_result in sgm_as_results
                for each sgm_as_option in sgm_as_node.options
                    set sgm_as_work to sgm_as_work + length(bytes.from_text(sgm_as_result)) + length(bytes.from_text(sgm_as_option))
                    if sgm_as_work > SGM_MAX_EXPANSION_WORK then
                        _sgm_fail("glob brace expansion exceeds the work budget")
                    end
                    set sgm_as_next to push(sgm_as_next, sgm_as_result + sgm_as_option)
                end
            end
            set sgm_as_results to sgm_as_next
        end
        give back {options: sgm_as_results, combos: combos, bytes: total_bytes, steps: sgm_as_steps}
    end
    to _sgm_ast_finish_part(nodes, combos, total_bytes, pending_text)
        set sgm_ap_flushed to _sgm_ast_flush(nodes, combos, total_bytes, pending_text)
        give back _sgm_ast_sequence(sgm_ap_flushed.nodes, sgm_ap_flushed.combos, sgm_ap_flushed.bytes)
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
    to _sgm_expand_braces(pattern)
        set sgm_eb_data to bytes.from_text(pattern)
        set sgm_eb_total to length(sgm_eb_data)
        if _sgm_has_brace(sgm_eb_data, sgm_eb_total) is no then
            give back [pattern]
        end
        if _sgm_has_unclosed_brace(sgm_eb_data, sgm_eb_total) then
            give back [pattern]
        end
        set sgm_eb_stack to collections.deque([])
        set sgm_eb_nodes to []
        set sgm_eb_combos to 1
        set sgm_eb_bytes to 0
        set sgm_eb_text to ""
        set sgm_eb_parts to []
        set sgm_eb_parts_combos to 0
        set sgm_eb_parts_bytes to 0
        set sgm_eb_steps to 0
        set sgm_eb_index to 0
        while sgm_eb_index < sgm_eb_total
            set sgm_eb_byte to sgm_eb_data[sgm_eb_index]
            if sgm_eb_byte is 92 then
                set sgm_eb_stop to _sgm_char_stop(sgm_eb_data, sgm_eb_index + 1, sgm_eb_total)
                set sgm_eb_text to sgm_eb_text + _sgm_byte_text(sgm_eb_data, sgm_eb_index, sgm_eb_stop)
                set sgm_eb_index to sgm_eb_stop
            else if sgm_eb_byte is 123 then
                set sgm_eb_flushed to _sgm_ast_flush(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, sgm_eb_text)
                set sgm_eb_nodes to sgm_eb_flushed.nodes
                set sgm_eb_combos to sgm_eb_flushed.combos
                set sgm_eb_bytes to sgm_eb_flushed.bytes
                set sgm_eb_text to ""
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
                set sgm_eb_finished to _sgm_ast_finish_part(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, sgm_eb_text)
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
                set sgm_eb_text to ""
                set sgm_eb_index to sgm_eb_index + 1
            else if sgm_eb_byte is 125 and length(sgm_eb_stack) > 0 then
                set sgm_eb_finished to _sgm_ast_finish_part(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, sgm_eb_text)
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
                set sgm_eb_text to ""
                set sgm_eb_index to sgm_eb_index + 1
            else
                set sgm_eb_stop to _sgm_char_stop(sgm_eb_data, sgm_eb_index, sgm_eb_total)
                set sgm_eb_text to sgm_eb_text + _sgm_byte_text(sgm_eb_data, sgm_eb_index, sgm_eb_stop)
                set sgm_eb_index to sgm_eb_stop
            end
        end
        set sgm_eb_finished to _sgm_ast_finish_part(sgm_eb_nodes, sgm_eb_combos, sgm_eb_bytes, sgm_eb_text)
        set sgm_eb_steps to sgm_eb_steps + sgm_eb_finished.steps
        if sgm_eb_steps > SGM_MAX_EXPANSION_STEPS then
            _sgm_fail("glob brace expansion exceeds the step budget")
        end
        give back sgm_eb_finished.options
    end
    to _sgm_glob_body(data, path_mode)
        set sgm_gb_total to length(data)
        set sgm_gb_pieces to []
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
                    append("sgm_gb_pieces", _sgm_regex_escape(_sgm_byte_text(data, sgm_gb_index + 1, sgm_gb_stop)))
                    set sgm_gb_index to sgm_gb_stop
                else
                    append("sgm_gb_pieces", "\\\\")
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
                        append("sgm_gb_pieces", "(?:[\\s\\S]*/)?")
                        set sgm_gb_index to sgm_gb_index + 1
                    else
                        append("sgm_gb_pieces", "[\\s\\S]*")
                    end
                else
                    if path_mode then
                        append("sgm_gb_pieces", "[^/]*")
                    else
                        append("sgm_gb_pieces", "[\\s\\S]*")
                    end
                end
            else if sgm_gb_byte is 63 then
                if path_mode then
                    append("sgm_gb_pieces", "[^/]")
                else
                    append("sgm_gb_pieces", "[\\s\\S]")
                end
                set sgm_gb_index to sgm_gb_index + 1
            else if sgm_gb_byte is 91 then
                if sgm_gb_index >= sgm_gb_last_close then
                    append("sgm_gb_pieces", "\\[")
                    set sgm_gb_index to sgm_gb_index + 1
                else
                    set sgm_gb_parsed to _sgm_parse_class(data, sgm_gb_index, path_mode)
                    if sgm_gb_parsed is nothing then
                        append("sgm_gb_pieces", "\\[")
                        set sgm_gb_index to sgm_gb_index + 1
                    else
                        append("sgm_gb_pieces", sgm_gb_parsed.regex)
                        set sgm_gb_index to sgm_gb_parsed.next_index
                    end
                end
            else
                set sgm_gb_stop to _sgm_char_stop(data, sgm_gb_index, sgm_gb_total)
                append("sgm_gb_pieces", _sgm_regex_escape(_sgm_byte_text(data, sgm_gb_index, sgm_gb_stop)))
                set sgm_gb_index to sgm_gb_stop
            end
        end
        give back join(sgm_gb_pieces, "")
    end
    to _sgm_compile_expanded(expanded, path_mode)
        set sgm_cx_parts to []
        set sgm_cx_index to 0
        while sgm_cx_index < length(expanded)
            set sgm_cx_data to bytes.from_text(expanded[sgm_cx_index])
            append("sgm_cx_parts", _sgm_glob_body(sgm_cx_data, path_mode))
            set sgm_cx_index to sgm_cx_index + 1
        end
        if length(sgm_cx_parts) is 1 then
            give back "^" + sgm_cx_parts[0] + "$"
        end
        give back "^(?:" + join(sgm_cx_parts, "|") + ")$"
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
                set sgm_pbc_parsed to _sgm_parse_class(sgm_pbc_data, sgm_pbc_index, no)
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
    to _sgm_compile_direct(pattern, path_mode)
        set sgm_cd_simple to _sgm_simple_segments(pattern)
        if sgm_cd_simple is nothing then
            give back nothing
        end
        for each sgm_cd_segment in sgm_cd_simple.segments
            if sgm_cd_segment.kind is "group" then
                for each sgm_cd_part in sgm_cd_segment.parts
                    if _sgm_plain_part(sgm_cd_part) is no then
                        give back nothing
                    end
                end
            else
                set sgm_cd_data to bytes.from_text(sgm_cd_segment.value)
                if _sgm_piece_brackets_closed(sgm_cd_segment.value) is no then
                    give back nothing
                end
                if length(sgm_cd_data) > 0 then
                    set sgm_cd_last to sgm_cd_data[length(sgm_cd_data) - 1]
                    if sgm_cd_last is 92 then
                        give back nothing
                    end
                end
            end
        end
        _sgm_check_simple_budget(sgm_cd_simple.segments)
        set sgm_cd_pieces to []
        set sgm_cd_index to 0
        while sgm_cd_index < length(sgm_cd_simple.segments)
            set sgm_cd_segment to sgm_cd_simple.segments[sgm_cd_index]
            if sgm_cd_segment.kind is "group" then
                set sgm_cd_parts to []
                for each sgm_cd_part in sgm_cd_segment.parts
                    set sgm_cd_parts to push(sgm_cd_parts, _sgm_glob_body(bytes.from_text(sgm_cd_part), path_mode))
                end
                append("sgm_cd_pieces", "(?:" + join(sgm_cd_parts, "|") + ")")
            else
                if sgm_cd_index + 1 < length(sgm_cd_simple.segments) then
                    set sgm_cd_next to sgm_cd_simple.segments[sgm_cd_index + 1]
                    if sgm_cd_next.kind is "group" then
                        if ends_with(sgm_cd_segment.value, "**") then
                            give back nothing
                        end
                        if ends_with(sgm_cd_segment.value, "*") and _sgm_star_bridge(sgm_cd_simple.segments, sgm_cd_index + 1) then
                            give back nothing
                        end
                    end
                end
                append("sgm_cd_pieces", _sgm_glob_body(bytes.from_text(sgm_cd_segment.value), path_mode))
            end
            set sgm_cd_index to sgm_cd_index + 1
        end
        give back "^" + join(sgm_cd_pieces, "") + "$"
    end
    to _sgm_direct_alternatives(pattern)
        set sgm_da_simple to _sgm_simple_segments(pattern)
        if sgm_da_simple is nothing then
            _sgm_fail("glob direct alternatives require balanced brace groups")
        end
        _sgm_check_simple_budget(sgm_da_simple.segments)
        set sgm_da_results to [""]
        set sgm_da_work to 0
        for each sgm_da_segment in sgm_da_simple.segments
            set sgm_da_next to []
            if sgm_da_segment.kind is "group" then
                for each sgm_da_result in sgm_da_results
                    for each sgm_da_part in sgm_da_segment.parts
                        set sgm_da_work to sgm_da_work + length(bytes.from_text(sgm_da_result)) + length(bytes.from_text(sgm_da_part))
                        if sgm_da_work > SGM_MAX_EXPANSION_WORK then
                            _sgm_fail("glob brace expansion exceeds the work budget")
                        end
                        set sgm_da_next to push(sgm_da_next, sgm_da_result + sgm_da_part)
                    end
                end
            else
                for each sgm_da_result in sgm_da_results
                    set sgm_da_work to sgm_da_work + length(bytes.from_text(sgm_da_result)) + length(bytes.from_text(sgm_da_segment.value))
                    if sgm_da_work > SGM_MAX_EXPANSION_WORK then
                        _sgm_fail("glob brace expansion exceeds the work budget")
                    end
                    set sgm_da_next to push(sgm_da_next, sgm_da_result + sgm_da_segment.value)
                end
            end
            set sgm_da_results to sgm_da_next
        end
        give back sgm_da_results
    end
    to _sgm_compile_expression(pattern)
        _sgm_require_text(pattern, "glob pattern")
        set sgm_ce_path_mode to text.contains(pattern, "/")
        set sgm_ce_direct to _sgm_compile_direct(pattern, sgm_ce_path_mode)
        if sgm_ce_direct is not nothing then
            give back sgm_ce_direct
        end
        give back _sgm_compile_expanded(_sgm_expand_braces(pattern), sgm_ce_path_mode)
    end
    to _sgm_is_pattern(pattern)
        _sgm_require_text(pattern, "glob pattern")
        set sgm_ip_data to bytes.from_text(pattern)
        set sgm_ip_total to length(sgm_ip_data)
        set sgm_ip_braces_literal to _sgm_has_unclosed_brace(sgm_ip_data, sgm_ip_total)
        set sgm_ip_index to 0
        while sgm_ip_index < sgm_ip_total
            set sgm_ip_byte to sgm_ip_data[sgm_ip_index]
            if sgm_ip_byte is 92 then
                set sgm_ip_index to _sgm_char_stop(sgm_ip_data, sgm_ip_index + 1, sgm_ip_total)
            else if sgm_ip_byte is 42 or sgm_ip_byte is 63 or sgm_ip_byte is 91 then
                give back yes
            else if sgm_ip_byte is 123 and sgm_ip_braces_literal is no then
                give back yes
            else
                set sgm_ip_index to _sgm_char_stop(sgm_ip_data, sgm_ip_index, sgm_ip_total)
            end
        end
        give back no
    end
    to _sgm_record_fields(value, label)
        if not is_record(value) then
            _sgm_fail(label + " must be a compiled glob record")
        end
        if not ("pattern" is in keys(value)) then
            _sgm_fail(label + " must contain a pattern field; raw regex records are not accepted")
        end
        set sgm_rf_pattern to collections.field(value, "pattern")
        _sgm_require_text(sgm_rf_pattern, label + " pattern")
        set sgm_rf_regex to nothing
        if "regex" is in keys(value) then
            set sgm_rf_regex to collections.field(value, "regex")
            _sgm_require_text(sgm_rf_regex, label + " regex")
            set sgm_rf_expected to _sgm_compile_expression(sgm_rf_pattern)
            if sgm_rf_regex is not sgm_rf_expected then
                _sgm_fail(label + " regex does not agree with its pattern")
            end
        end
        give back {pattern: sgm_rf_pattern, regex: sgm_rf_regex}
    end
    to _sgm_expression_from(value, label)
        if is_record(value) then
            set sgm_ef_fields to _sgm_record_fields(value, label)
            if sgm_ef_fields.regex is not nothing then
                give back sgm_ef_fields.regex
            end
            give back _sgm_compile_expression(sgm_ef_fields.pattern)
        end
        _sgm_require_text(value, label)
        give back _sgm_compile_expression(value)
    end
    to _sgm_regex_matches(expression, subject)
        if regex.is_match(subject, expression) then
            give back yes
        end
        give back no
    end
    to _sgm_compiled_record(pattern)
        set sgm_cr_path_mode to text.contains(pattern, "/")
        set sgm_cr_regex to _sgm_compile_direct(pattern, sgm_cr_path_mode)
        if sgm_cr_regex is not nothing then
            set sgm_cr_alternatives to _sgm_direct_alternatives(pattern)
            give back {pattern: pattern, regex: sgm_cr_regex, path_mode: sgm_cr_path_mode, alternatives: sgm_cr_alternatives}
        end
        set sgm_cr_expanded to _sgm_expand_braces(pattern)
        set sgm_cr_regex to _sgm_compile_expanded(sgm_cr_expanded, sgm_cr_path_mode)
        give back {pattern: pattern, regex: sgm_cr_regex, path_mode: sgm_cr_path_mode, alternatives: sgm_cr_expanded}
    end
    to glob_compile(pattern)
        if is_record(pattern) then
            set sgm_gc_fields to _sgm_record_fields(pattern, "glob_compile record")
            give back _sgm_compiled_record(sgm_gc_fields.pattern)
        end
        _sgm_require_text(pattern, "glob pattern")
        give back _sgm_compiled_record(pattern)
    end
    to glob_to_regex(pattern)
        if is_record(pattern) then
            give back _sgm_expression_from(pattern, "compiled glob")
        end
        _sgm_require_text(pattern, "glob pattern")
        give back _sgm_compile_expression(pattern)
    end
    to glob_is_pattern(pattern)
        if is_record(pattern) then
            set sgm_gip_fields to _sgm_record_fields(pattern, "compiled glob")
            give back _sgm_is_pattern(sgm_gip_fields.pattern)
        end
        _sgm_require_text(pattern, "glob pattern")
        give back _sgm_is_pattern(pattern)
    end
    to glob_is_match(first, second)
        if is_record(first) then
            _sgm_require_text(second, "glob subject")
            give back _sgm_regex_matches(_sgm_expression_from(first, "compiled glob"), second)
        end
        if is_record(second) then
            _sgm_require_text(first, "glob subject")
            give back _sgm_regex_matches(_sgm_expression_from(second, "compiled glob"), first)
        end
        _sgm_require_text(first, "glob_is_match first argument")
        _sgm_require_text(second, "glob_is_match second argument")
        give back _sgm_regex_matches(_sgm_compile_expression(first), second)
    end
    to glob_match_list(first, second)
        set sgm_ml_pattern to first
        set sgm_ml_items to second
        if is_list(first) and not is_list(second) then
            set sgm_ml_pattern to second
            set sgm_ml_items to first
        end
        _sgm_require_list(sgm_ml_items, "glob_match_list items")
        for each sgm_ml_item in sgm_ml_items
            _sgm_require_text(sgm_ml_item, "glob_match_list item")
        end
        set sgm_ml_expressions to []
        if is_list(sgm_ml_pattern) then
            for each sgm_ml_candidate in sgm_ml_pattern
                set sgm_ml_expressions to push(sgm_ml_expressions, _sgm_expression_from(sgm_ml_candidate, "glob pattern"))
            end
        else
            set sgm_ml_expressions to push(sgm_ml_expressions, _sgm_expression_from(sgm_ml_pattern, "glob pattern"))
        end
        set sgm_ml_result to []
        for each sgm_ml_item in sgm_ml_items
            set sgm_ml_matched to no
            for each sgm_ml_active_expression in sgm_ml_expressions
                if sgm_ml_matched is no then
                    if _sgm_regex_matches(sgm_ml_active_expression, sgm_ml_item) is yes then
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
    to glob_escape(value)
        _sgm_require_text(value, "glob_escape text")
        set sgm_ge_data to bytes.from_text(value)
        set sgm_ge_total to length(sgm_ge_data)
        set sgm_ge_index to 0
        set sgm_ge_pieces to []
        while sgm_ge_index < sgm_ge_total
            set sgm_ge_byte to sgm_ge_data[sgm_ge_index]
            if sgm_ge_byte is 92 or sgm_ge_byte is 42 or sgm_ge_byte is 63 or sgm_ge_byte is 91 or sgm_ge_byte is 93 or sgm_ge_byte is 123 or sgm_ge_byte is 125 then
                append("sgm_ge_pieces", "\\")
            end
            set sgm_ge_stop to _sgm_char_stop(sgm_ge_data, sgm_ge_index, sgm_ge_total)
            append("sgm_ge_pieces", _sgm_byte_text(sgm_ge_data, sgm_ge_index, sgm_ge_stop))
            set sgm_ge_index to sgm_ge_stop
        end
        give back join(sgm_ge_pieces, "")
    end
    export glob_compile, glob_is_match, glob_match_list, glob_escape
    export glob_to_regex, glob_is_pattern
end
