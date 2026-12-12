// sys_path_walk - deterministic POSIX path traversal and glob matching.
//
// The implementation works entirely on path text; it never touches the host
// file system. A caller supplies the directory entries (for example from a
// build manifest or a captured listing) and the package orders, normalizes,
// filters and matches them deterministically.
//
// The glob engine is a pure Redblue port of the semantics used by the MIT
// licensed sys_glob package in this repository, which in turn follows the
// shell globbing rules documented by POSIX. Path normalization and relative
// path calculation follow the well-tested conventions of Python os.path,
// Go path/filepath and Rust pathdiff. See rb.toml for attribution.
module sys_path_walk
    constant SPW_REGEX_SPECIAL to "\\.^$|?*+()[]{}"
    constant SPW_NUL to bytes.text([0])
    to spw_fail(reason)
        assert(no, "sys_path_walk: " + reason)
        give back nothing
    end
    to spw_require_text(value, label)
        if not is_text(value) then
            spw_fail(label + " must be text")
        end
        if text.contains(value, SPW_NUL) then
            spw_fail(label + " must not contain a NUL character")
        end
        give back value
    end
    to spw_require_list(value, label)
        if not is_list(value) then
            spw_fail(label + " must be a list")
        end
        give back value
    end
    to spw_is_yes(value)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_text(value) then
            set spw_iy_word to lowercase(text.trim(value))
            if spw_iy_word is "yes" or spw_iy_word is "true" or spw_iy_word is "1" or spw_iy_word is "on" then
                give back yes
            end
        end
        give back no
    end
    to spw_list_drop_first(items)
        set spw_ldf_result to []
        set spw_ldf_position to 0
        for each spw_ldf_item in items
            if spw_ldf_position > 0 then
                set spw_ldf_result to push(spw_ldf_result, spw_ldf_item)
            end
            set spw_ldf_position to spw_ldf_position + 1
        end
        give back spw_ldf_result
    end
    to spw_list_drop_last(items)
        set spw_ldl_result to []
        set spw_ldl_position to 0
        set spw_ldl_limit to length(items) - 1
        while spw_ldl_position < spw_ldl_limit
            set spw_ldl_result to push(spw_ldl_result, items[spw_ldl_position])
            set spw_ldl_position to spw_ldl_position + 1
        end
        give back spw_ldl_result
    end
    to spw_list_dedupe_sorted(items)
        set spw_lds_result to []
        for each spw_lds_item in items
            if length(spw_lds_result) is 0 then
                set spw_lds_result to push(spw_lds_result, spw_lds_item)
            else if spw_lds_result[length(spw_lds_result) - 1] is not spw_lds_item then
                set spw_lds_result to push(spw_lds_result, spw_lds_item)
            end
        end
        give back spw_lds_result
    end
    to spw_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end
    // ---------------------------------------------------------------------
    // Glob engine
    // ---------------------------------------------------------------------
    to spw_glob_char_at(pattern, index, total)
        if index >= 0 and index < total then
            give back text.slice(pattern, index, 1)
        end
        give back ""
    end
    to spw_glob_regex_escape(character)
        if text.contains(SPW_REGEX_SPECIAL, character) then
            give back "\\" + character
        end
        give back character
    end
    to spw_glob_class_member(character)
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
    to spw_glob_class_escape(character)
        if character is "-" then
            give back "\\-"
        end
        give back spw_glob_class_member(character)
    end
    to spw_glob_class_is_endpoint(token)
        if token.character is "-" then
            give back no
        end
        give back yes
    end
    to spw_glob_class_ascending(first, second)
        set spw_ca_sorted to sort([first.character, second.character])
        if spw_ca_sorted[0] is first.character then
            give back yes
        end
        give back no
    end
    to spw_glob_parse_class(pattern, start, path_mode)
        set spw_pc_total to length(pattern)
        set spw_pc_position to start + 1
        if spw_pc_position >= spw_pc_total then
            give back nothing
        end
        set spw_pc_negated to no
        set spw_pc_first to text.slice(pattern, spw_pc_position, 1)
        if spw_pc_first is "!" or spw_pc_first is "^" then
            set spw_pc_negated to yes
            set spw_pc_position to spw_pc_position + 1
        end
        set spw_pc_tokens to []
        set spw_pc_closed to no
        while spw_pc_position < spw_pc_total
            set spw_pc_character to text.slice(pattern, spw_pc_position, 1)
            if spw_pc_character is "]" and length(spw_pc_tokens) > 0 then
                set spw_pc_closed to yes
                set spw_pc_position to spw_pc_position + 1
                break
            end
            if spw_pc_character is "\\" then
                if spw_pc_position + 1 < spw_pc_total then
                    set spw_pc_tokens to push(spw_pc_tokens, {character: text.slice(pattern, spw_pc_position + 1, 1), escaped: yes})
                    set spw_pc_position to spw_pc_position + 2
                else
                    set spw_pc_tokens to push(spw_pc_tokens, {character: "\\", escaped: no})
                    set spw_pc_position to spw_pc_position + 1
                end
            else
                set spw_pc_tokens to push(spw_pc_tokens, {character: spw_pc_character, escaped: no})
                set spw_pc_position to spw_pc_position + 1
            end
        end
        if not spw_pc_closed then
            give back nothing
        end
        if length(spw_pc_tokens) is 0 then
            give back nothing
        end
        set spw_pc_body to ""
        set spw_pc_index to 0
        set spw_pc_count to length(spw_pc_tokens)
        while spw_pc_index < spw_pc_count
            set spw_pc_token to spw_pc_tokens[spw_pc_index]
            set spw_pc_is_range to no
            if spw_pc_token.character is "-" and spw_pc_token.escaped is no then
                if spw_pc_index > 0 and spw_pc_index + 1 < spw_pc_count then
                    set spw_pc_previous to spw_pc_tokens[spw_pc_index - 1]
                    set spw_pc_next to spw_pc_tokens[spw_pc_index + 1]
                    if spw_glob_class_is_endpoint(spw_pc_previous) is yes and spw_glob_class_is_endpoint(spw_pc_next) is yes then
                        if spw_glob_class_ascending(spw_pc_previous, spw_pc_next) is yes then
                            set spw_pc_is_range to yes
                        end
                    end
                end
            end
            if spw_pc_is_range is yes then
                set spw_pc_body to spw_pc_body + "-"
            else if spw_pc_token.character is "-" and spw_pc_token.escaped is no then
                set spw_pc_body to spw_pc_body + "\\-"
            else if spw_pc_token.escaped is yes then
                set spw_pc_body to spw_pc_body + spw_glob_class_escape(spw_pc_token.character)
            else
                set spw_pc_body to spw_pc_body + spw_glob_class_member(spw_pc_token.character)
            end
            set spw_pc_index to spw_pc_index + 1
        end
        set spw_pc_prefix to ""
        if spw_pc_negated then
            set spw_pc_prefix to "^"
            if path_mode then
                set spw_pc_prefix to "^/"
            end
        end
        give back {regex: "[" + spw_pc_prefix + spw_pc_body + "]", next_index: spw_pc_position}
    end
    to spw_glob_parse_brace(pattern, start)
        set spw_pb_total to length(pattern)
        set spw_pb_position to start + 1
        set spw_pb_depth to 1
        set spw_pb_part_start to start + 1
        set spw_pb_parts to []
        set spw_pb_found to no
        while spw_pb_position < spw_pb_total
            set spw_pb_character to text.slice(pattern, spw_pb_position, 1)
            if spw_pb_character is "\\" then
                set spw_pb_position to spw_pb_position + 2
            else
                if spw_pb_character is "{" then
                    set spw_pb_depth to spw_pb_depth + 1
                    set spw_pb_position to spw_pb_position + 1
                else
                    if spw_pb_character is "}" then
                        set spw_pb_depth to spw_pb_depth - 1
                        if spw_pb_depth is 0 then
                            set spw_pb_parts to push(spw_pb_parts, text.slice(pattern, spw_pb_part_start, spw_pb_position - spw_pb_part_start))
                            set spw_pb_found to yes
                            break
                        end
                        set spw_pb_position to spw_pb_position + 1
                    else
                        if spw_pb_character is "," and spw_pb_depth is 1 then
                            set spw_pb_parts to push(spw_pb_parts, text.slice(pattern, spw_pb_part_start, spw_pb_position - spw_pb_part_start))
                            set spw_pb_part_start to spw_pb_position + 1
                        end
                        set spw_pb_position to spw_pb_position + 1
                    end
                end
            end
        end
        if not spw_pb_found then
            give back nothing
        end
        if length(spw_pb_parts) < 2 then
            give back nothing
        end
        give back {parts: spw_pb_parts, next_index: spw_pb_position + 1}
    end
    to spw_glob_first_brace(pattern)
        set spw_fb_total to length(pattern)
        set spw_fb_index to 0
        while spw_fb_index < spw_fb_total
            set spw_fb_character to text.slice(pattern, spw_fb_index, 1)
            if spw_fb_character is "\\" then
                set spw_fb_index to spw_fb_index + 2
            else
                if spw_fb_character is "{" then
                    set spw_fb_parsed to spw_glob_parse_brace(pattern, spw_fb_index)
                    if spw_fb_parsed is not nothing then
                        give back {start: spw_fb_index, parts: spw_fb_parsed.parts, next_index: spw_fb_parsed.next_index}
                    end
                end
                set spw_fb_index to spw_fb_index + 1
            end
        end
        give back nothing
    end
    to spw_glob_expand_braces(pattern)
        set spw_eb_pending to [pattern]
        set spw_eb_result to []
        set spw_eb_guard to 0
        while length(spw_eb_pending) > 0
            set spw_eb_guard to spw_eb_guard + 1
            if spw_eb_guard > 10000 then
                for each spw_eb_rest in spw_eb_pending
                    set spw_eb_result to push(spw_eb_result, spw_eb_rest)
                end
                set spw_eb_pending to []
                break
            end
            set spw_eb_current to spw_eb_pending[0]
            set spw_eb_pending to spw_list_drop_first(spw_eb_pending)
            set spw_eb_parsed to spw_glob_first_brace(spw_eb_current)
            if spw_eb_parsed is nothing then
                set spw_eb_result to push(spw_eb_result, spw_eb_current)
            else
                set spw_eb_prefix to text.slice(spw_eb_current, 0, spw_eb_parsed.start)
                set spw_eb_suffix to text.slice(spw_eb_current, spw_eb_parsed.next_index, length(spw_eb_current) - spw_eb_parsed.next_index)
                for each spw_eb_alt in spw_eb_parsed.parts
                    set spw_eb_pending to push(spw_eb_pending, spw_eb_prefix + spw_eb_alt + spw_eb_suffix)
                end
            end
        end
        give back spw_eb_result
    end
    to spw_glob_body(pattern, path_mode)
        set spw_gb_total to length(pattern)
        set spw_gb_result to ""
        set spw_gb_index to 0
        while spw_gb_index < spw_gb_total
            set spw_gb_character to text.slice(pattern, spw_gb_index, 1)
            if spw_gb_character is "\\" then
                if spw_gb_index + 1 < spw_gb_total then
                    set spw_gb_result to spw_gb_result + spw_glob_regex_escape(text.slice(pattern, spw_gb_index + 1, 1))
                    set spw_gb_index to spw_gb_index + 2
                else
                    set spw_gb_result to spw_gb_result + "\\\\"
                    set spw_gb_index to spw_gb_index + 1
                end
            else
                if spw_gb_character is "*" then
                    set spw_gb_stars to 0
                    while spw_gb_index < spw_gb_total and spw_glob_char_at(pattern, spw_gb_index, spw_gb_total) is "*"
                        set spw_gb_stars to spw_gb_stars + 1
                        set spw_gb_index to spw_gb_index + 1
                    end
                    if spw_gb_stars >= 2 then
                        if spw_glob_char_at(pattern, spw_gb_index, spw_gb_total) is "/" then
                            set spw_gb_result to spw_gb_result + "(?:.*/)?"
                            set spw_gb_index to spw_gb_index + 1
                        else
                            set spw_gb_result to spw_gb_result + ".*"
                        end
                    else
                        if path_mode then
                            set spw_gb_result to spw_gb_result + "[^/]*"
                        else
                            set spw_gb_result to spw_gb_result + ".*"
                        end
                    end
                else
                    if spw_gb_character is "?" then
                        if path_mode then
                            set spw_gb_result to spw_gb_result + "[^/]"
                        else
                            set spw_gb_result to spw_gb_result + "."
                        end
                        set spw_gb_index to spw_gb_index + 1
                    else
                        if spw_gb_character is "[" then
                            set spw_gb_parsed to spw_glob_parse_class(pattern, spw_gb_index, path_mode)
                            if spw_gb_parsed is nothing then
                                set spw_gb_result to spw_gb_result + "\\["
                                set spw_gb_index to spw_gb_index + 1
                            else
                                set spw_gb_result to spw_gb_result + spw_gb_parsed.regex
                                set spw_gb_index to spw_gb_parsed.next_index
                            end
                        else
                            set spw_gb_result to spw_gb_result + spw_glob_regex_escape(spw_gb_character)
                            set spw_gb_index to spw_gb_index + 1
                        end
                    end
                end
            end
        end
        give back spw_gb_result
    end
    to glob_to_regex(pattern)
        spw_require_text(pattern, "glob pattern")
        set spw_gtr_expanded to spw_glob_expand_braces(pattern)
        set spw_gtr_parts to []
        for each spw_gtr_item in spw_gtr_expanded
            set spw_gtr_path_mode to text.contains(spw_gtr_item, "/")
            set spw_gtr_parts to push(spw_gtr_parts, spw_glob_body(spw_gtr_item, spw_gtr_path_mode))
        end
        if length(spw_gtr_parts) is 1 then
            give back "^" + spw_gtr_parts[0] + "$"
        end
        give back "^(?:" + join(spw_gtr_parts, "|") + ")$"
    end
    to is_glob_pattern(pattern)
        spw_require_text(pattern, "glob pattern")
        set spw_igp_total to length(pattern)
        set spw_igp_index to 0
        while spw_igp_index < spw_igp_total
            set spw_igp_character to text.slice(pattern, spw_igp_index, 1)
            if spw_igp_character is "\\" then
                set spw_igp_index to spw_igp_index + 2
            else
                if spw_igp_character is "*" or spw_igp_character is "?" or spw_igp_character is "[" then
                    give back yes
                end
                if spw_igp_character is "{" then
                    set spw_igp_parsed to spw_glob_parse_brace(pattern, spw_igp_index)
                    if spw_igp_parsed is not nothing then
                        give back yes
                    end
                end
                set spw_igp_index to spw_igp_index + 1
            end
        end
        give back no
    end
    to spw_glob_looks_like_pattern(value)
        if is_glob_pattern(value) is yes then
            give back yes
        end
        set spw_lp_total to length(value)
        set spw_lp_index to 0
        while spw_lp_index < spw_lp_total
            set spw_lp_character to text.slice(value, spw_lp_index, 1)
            if spw_lp_character is "\\" and spw_lp_index + 1 < spw_lp_total then
                give back yes
            else
                set spw_lp_index to spw_lp_index + 1
            end
        end
        give back no
    end
    to spw_glob_matches(pattern, subject)
        set spw_gm_expression to glob_to_regex(pattern)
        try
            if regex.is_match(subject, spw_gm_expression) is yes then
                give back yes
            end
        catch spw_gm_problem
            give back no
        end
        give back no
    end
    to glob_match(first, second)
        spw_require_text(first, "glob_match first argument")
        spw_require_text(second, "glob_match second argument")
        set spw_globm_first_is_pattern to spw_glob_looks_like_pattern(first)
        set spw_globm_second_is_pattern to spw_glob_looks_like_pattern(second)
        if spw_globm_first_is_pattern is no and spw_globm_second_is_pattern is yes then
            give back spw_glob_matches(second, first)
        end
        if spw_globm_first_is_pattern is yes and spw_globm_second_is_pattern is yes then
            if spw_glob_matches(first, second) is yes then
                give back yes
            end
            give back spw_glob_matches(second, first)
        end
        if spw_globm_first_is_pattern is no and spw_globm_second_is_pattern is no then
            if first is second then
                give back yes
            end
            give back no
        end
        give back spw_glob_matches(first, second)
    end
    // ---------------------------------------------------------------------
    // Path normalization, basename and relative calculation
    // ---------------------------------------------------------------------
    to normalize_path(path)
        spw_require_text(path, "path")
        if path is "" then
            give back "."
        end
        set spw_np_absolute to starts_with(path, "/")
        set spw_np_parts to text.split(path, "/")
        set spw_np_stack to []
        for each spw_np_part in spw_np_parts
            if spw_np_part is ".." then
                set spw_np_can_cancel to no
                if length(spw_np_stack) > 0 then
                    if spw_np_stack[length(spw_np_stack) - 1] is not ".." then
                        set spw_np_can_cancel to yes
                    end
                end
                if spw_np_can_cancel is yes then
                    set spw_np_stack to spw_list_drop_last(spw_np_stack)
                else if spw_np_absolute is no then
                    set spw_np_stack to push(spw_np_stack, "..")
                end
            else if spw_np_part is not "" and spw_np_part is not "." then
                set spw_np_stack to push(spw_np_stack, spw_np_part)
            end
        end
        set spw_np_joined to join(spw_np_stack, "/")
        if spw_np_absolute is yes then
            if spw_np_joined is "" then
                give back "/"
            end
            give back "/" + spw_np_joined
        end
        if spw_np_joined is "" then
            give back "."
        end
        give back spw_np_joined
    end
    to spw_path_segments(path)
        set spw_ps_result to []
        for each spw_ps_part in text.split(path, "/")
            if spw_ps_part is not "" and spw_ps_part is not "." then
                set spw_ps_result to push(spw_ps_result, spw_ps_part)
            end
        end
        give back spw_ps_result
    end
    to basename(path)
        spw_require_text(path, "path")
        if path is "" then
            give back ""
        end
        set spw_bn_end to length(path)
        while spw_bn_end > 1 and text.slice(path, spw_bn_end - 1, 1) is "/"
            set spw_bn_end to spw_bn_end - 1
        end
        if spw_bn_end is 1 and text.slice(path, 0, 1) is "/" then
            give back "/"
        end
        set spw_bn_trimmed to text.slice(path, 0, spw_bn_end)
        set spw_bn_slash to text.last_index_of(spw_bn_trimmed, "/")
        if spw_bn_slash is nothing then
            give back spw_bn_trimmed
        end
        give back text.slice(spw_bn_trimmed, spw_bn_slash + 1, length(spw_bn_trimmed) - spw_bn_slash - 1)
    end
    to dirname(path)
        spw_require_text(path, "path")
        set spw_dn_normalized to normalize_path(path)
        if spw_dn_normalized is "/" or spw_dn_normalized is "." then
            give back spw_dn_normalized
        end
        set spw_dn_slash to text.last_index_of(spw_dn_normalized, "/")
        if spw_dn_slash is nothing then
            give back "."
        end
        if spw_dn_slash is 0 then
            give back "/"
        end
        give back text.slice(spw_dn_normalized, 0, spw_dn_slash)
    end
    to spw_path_is_under(path, root)
        if root is "/" then
            if starts_with(path, "/") then
                give back yes
            end
            give back no
        end
        if path is root then
            give back yes
        end
        if starts_with(path, root + "/") then
            give back yes
        end
        give back no
    end
    to spw_path_relative_slice(path, root)
        if root is "/" then
            if path is "/" then
                give back "."
            end
            give back text.slice(path, 1, length(path) - 1)
        end
        give back text.slice(path, length(root) + 1, length(path) - length(root) - 1)
    end
    to relative_to(path, base)
        spw_require_text(path, "path")
        spw_require_text(base, "base path")
        set spw_rt_path to normalize_path(path)
        set spw_rt_base to normalize_path(base)
        set spw_rt_path_absolute to starts_with(spw_rt_path, "/")
        set spw_rt_base_absolute to starts_with(spw_rt_base, "/")
        if spw_rt_path_absolute is not spw_rt_base_absolute then
            give back spw_rt_path
        end
        if spw_rt_path is spw_rt_base then
            give back "."
        end
        set spw_rt_path_parts to spw_path_segments(spw_rt_path)
        set spw_rt_base_parts to spw_path_segments(spw_rt_base)
        set spw_rt_common to 0
        while spw_rt_common < length(spw_rt_path_parts) and spw_rt_common < length(spw_rt_base_parts)
            if spw_rt_path_parts[spw_rt_common] is not spw_rt_base_parts[spw_rt_common] then
                break
            end
            set spw_rt_common to spw_rt_common + 1
        end
        set spw_rt_result to []
        set spw_rt_index to spw_rt_common
        while spw_rt_index < length(spw_rt_base_parts)
            set spw_rt_result to push(spw_rt_result, "..")
            set spw_rt_index to spw_rt_index + 1
        end
        set spw_rt_index to spw_rt_common
        while spw_rt_index < length(spw_rt_path_parts)
            set spw_rt_result to push(spw_rt_result, spw_rt_path_parts[spw_rt_index])
            set spw_rt_index to spw_rt_index + 1
        end
        if length(spw_rt_result) is 0 then
            give back "."
        end
        give back join(spw_rt_result, "/")
    end
    // ---------------------------------------------------------------------
    // Extension filtering
    // ---------------------------------------------------------------------
    to spw_extension_parts(value)
        if is_text(value) then
            if text.contains(value, ",") then
                give back text.split(value, ",")
            end
            give back [value]
        end
        if is_list(value) then
            give back value
        end
        spw_fail("extensions must be text or a list")
        give back []
    end
    to spw_extension_list(value)
        if is_list(value) then
            if length(value) is 0 then
                give back []
            end
        end
        set spw_el_parts to spw_extension_parts(value)
        set spw_el_result to []
        for each spw_el_part in spw_el_parts
            spw_require_text(spw_el_part, "extension")
            set spw_el_normalized to text.trim(spw_el_part)
            while starts_with(spw_el_normalized, ".")
                set spw_el_normalized to text.slice(spw_el_normalized, 1, length(spw_el_normalized) - 1)
            end
            if spw_el_normalized is "" then
                spw_fail("extension must not be empty")
            end
            set spw_el_result to push(spw_el_result, lowercase(spw_el_normalized))
        end
        if length(spw_el_result) is 0 then
            spw_fail("extensions must not be empty")
        end
        give back spw_el_result
    end
    to spw_extension_of(path)
        set spw_eo_name to basename(path)
        if spw_eo_name is "" then
            give back ""
        end
        set spw_eo_dot to text.last_index_of(spw_eo_name, ".")
        if spw_eo_dot is nothing then
            give back ""
        end
        if spw_eo_dot is 0 then
            give back ""
        end
        if spw_eo_dot is length(spw_eo_name) - 1 then
            give back ""
        end
        give back lowercase(text.slice(spw_eo_name, spw_eo_dot + 1, length(spw_eo_name) - spw_eo_dot - 1))
    end
    to spw_extension_match(path, extensions)
        set spw_em_name to lowercase(basename(path))
        for each spw_em_extension in extensions
            if spw_em_extension is "*" then
                if spw_extension_of(path) is not "" then
                    give back yes
                end
            else if text.contains(spw_em_extension, ".") then
                set spw_em_suffix to "." + spw_em_extension
                if ends_with(spw_em_name, spw_em_suffix) and length(spw_em_name) > length(spw_em_suffix) then
                    give back yes
                end
            else
                if spw_extension_of(path) is spw_em_extension then
                    give back yes
                end
            end
        end
        give back no
    end
    to filter_ext(entries, extensions)
        spw_require_list(entries, "entries")
        set spw_fe_extensions to spw_extension_list(extensions)
        set spw_fe_result to []
        for each spw_fe_entry in entries
            spw_require_text(spw_fe_entry, "entry path")
            if spw_extension_match(spw_fe_entry, spw_fe_extensions) then
                set spw_fe_result to push(spw_fe_result, spw_fe_entry)
            end
        end
        give back spw_fe_result
    end
    // ---------------------------------------------------------------------
    // Deterministic directory traversal
    // ---------------------------------------------------------------------
    to spw_has_hidden_segment(path)
        for each spw_hh_part in text.split(path, "/")
            if starts_with(spw_hh_part, ".") and spw_hh_part is not "." and spw_hh_part is not ".." then
                give back yes
            end
        end
        give back no
    end
    to spw_pattern_matches(pattern, subject)
        if pattern is nothing then
            give back yes
        end
        if is_list(pattern) then
            for each spw_pm_item in pattern
                if spw_pattern_matches(spw_pm_item, subject) is yes then
                    give back yes
                end
            end
            give back no
        end
        spw_require_text(pattern, "glob pattern")
        give back glob_match(pattern, subject)
    end
    to walk_entries(entries, root, pattern)
        spw_require_list(entries, "entries")
        set spw_we_options to nothing
        set spw_we_root to root
        set spw_we_pattern to pattern
        if is_record(root) then
            set spw_we_options to root
            set spw_we_root to spw_option(spw_we_options, "root", "")
            if spw_we_pattern is nothing then
                set spw_we_pattern to spw_option(spw_we_options, "pattern", nothing)
            end
            if spw_we_pattern is nothing then
                set spw_we_pattern to spw_option(spw_we_options, "glob", nothing)
            end
        else if is_record(pattern) then
            set spw_we_options to pattern
            if spw_we_pattern is nothing or is_record(spw_we_pattern) then
                set spw_we_pattern to spw_option(spw_we_options, "pattern", nothing)
            end
            if spw_we_pattern is nothing then
                set spw_we_pattern to spw_option(spw_we_options, "glob", nothing)
            end
        end
        if spw_we_options is nothing and spw_we_root is not nothing and is_text(spw_we_root) and spw_we_pattern is nothing then
            if is_glob_pattern(spw_we_root) is yes then
                set spw_we_pattern to spw_we_root
                set spw_we_root to ""
            end
        end
        if spw_we_root is nothing then
            set spw_we_root to ""
        end
        spw_require_text(spw_we_root, "walk root")
        set spw_we_recursive to yes
        set spw_we_include_hidden to yes
        set spw_we_relative to yes
        set spw_we_extensions to nothing
        if spw_we_options is not nothing then
            set spw_we_recursive to spw_is_yes(spw_option(spw_we_options, "recursive", yes))
            set spw_we_include_hidden to spw_is_yes(spw_option(spw_we_options, "include_hidden", yes))
            set spw_we_relative to spw_is_yes(spw_option(spw_we_options, "relative", yes))
            set spw_we_extensions to spw_option(spw_we_options, "extensions", nothing)
        end
        if spw_we_extensions is not nothing then
            set spw_we_extensions to spw_extension_list(spw_we_extensions)
        end
        if spw_we_pattern is not nothing then
            if is_list(spw_we_pattern) then
                for each spw_we_pattern_item in spw_we_pattern
                    spw_require_text(spw_we_pattern_item, "glob pattern")
                end
            else
                spw_require_text(spw_we_pattern, "glob pattern")
            end
        end
        set spw_we_root_normalized to normalize_path(spw_we_root)
        set spw_we_has_root to no
        if spw_we_root is not "" and spw_we_root_normalized is not "." then
            set spw_we_has_root to yes
        end
        set spw_we_result to []
        for each spw_we_entry in entries
            spw_require_text(spw_we_entry, "entry path")
            if spw_we_entry is not "" then
                set spw_we_entry_normalized to normalize_path(spw_we_entry)
                if spw_we_entry_normalized is not "." then
                    set spw_we_include to yes
                    set spw_we_subject to spw_we_entry_normalized
                    if spw_we_has_root is yes then
                        if spw_path_is_under(spw_we_entry_normalized, spw_we_root_normalized) is no then
                            set spw_we_include to no
                        else if spw_we_entry_normalized is spw_we_root_normalized then
                            set spw_we_include to no
                        else
                            set spw_we_subject to spw_path_relative_slice(spw_we_entry_normalized, spw_we_root_normalized)
                        end
                    end
                    if spw_we_include is yes and spw_we_recursive is no then
                        if text.contains(spw_we_subject, "/") then
                            set spw_we_include to no
                        end
                    end
                    if spw_we_include is yes and spw_we_include_hidden is no then
                        if spw_has_hidden_segment(spw_we_subject) then
                            set spw_we_include to no
                        end
                    end
                    if spw_we_include is yes and spw_we_extensions is not nothing then
                        if spw_extension_match(spw_we_subject, spw_we_extensions) is no then
                            set spw_we_include to no
                        end
                    end
                    if spw_we_include is yes then
                        if spw_pattern_matches(spw_we_pattern, spw_we_subject) is yes then
                            if spw_we_has_root is yes and spw_we_relative is yes then
                                set spw_we_result to push(spw_we_result, spw_we_subject)
                            else
                                set spw_we_result to push(spw_we_result, spw_we_entry_normalized)
                            end
                        end
                    end
                end
            end
        end
        give back spw_list_dedupe_sorted(sort(spw_we_result))
    end
    export glob_match, glob_to_regex, is_glob_pattern
    export normalize_path, basename, dirname, relative_to
    export filter_ext, walk_entries
end
