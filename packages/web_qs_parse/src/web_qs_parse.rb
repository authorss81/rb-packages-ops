module web_qs_parse
    to _qs_fail(reason)
        assert(no, "web_qs_parse: " + reason)
        give back nothing
    end

    to _qs_is_unreserved(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        give back no
    end

    to _qs_hex_value(character)
        set hexv_digit to text.index_of("0123456789abcdef", lowercase(character))
        give back hexv_digit
    end

    to _qs_form_encode(value)
        if value is nothing then
            set fe_text to ""
        else if is_text(value) then
            set fe_text to value
        else
            set fe_text to to_text(value)
        end
        set fe_output to ""
        for each fe_byte in bytes.from_text(fe_text)
            if fe_byte is 32 then
                set fe_output to fe_output + "+"
            else if _qs_is_unreserved(fe_byte) then
                set fe_output to fe_output + bytes.text([fe_byte])
            else
                set fe_output to fe_output + "%" + uppercase(hex.encode([fe_byte]))
            end
        end
        give back fe_output
    end

    to _qs_percent_decode(value, plus_to_space)
        if value is nothing then
            set pd_text to ""
        else if is_text(value) then
            set pd_text to value
        else
            set pd_text to to_text(value)
        end
        set pd_output to []
        set pd_index to 0
        set pd_total to length(pd_text)
        while pd_index is less than pd_total
            set pd_character to text.slice(pd_text, pd_index, 1)
            if pd_character is "+" and plus_to_space then
                set pd_output to push(pd_output, 32)
                set pd_index to pd_index + 1
            else if pd_character is "%" then
                if pd_index + 2 is greater than or equal to pd_total then
                    _qs_fail("invalid percent-encoding at position " + to_text(pd_index))
                end
                set pd_high to _qs_hex_value(text.slice(pd_text, pd_index + 1, 1))
                set pd_low to _qs_hex_value(text.slice(pd_text, pd_index + 2, 1))
                if pd_high is nothing or pd_low is nothing then
                    _qs_fail("invalid percent-encoding at position " + to_text(pd_index))
                end
                set pd_output to push(pd_output, pd_high * 16 + pd_low)
                set pd_index to pd_index + 3
            else
                for each pd_byte in bytes.from_text(pd_character)
                    set pd_output to push(pd_output, pd_byte)
                end
                set pd_index to pd_index + 1
            end
        end
        set pd_result to nothing
        try
            set pd_result to bytes.text(pd_output)
        catch error
            _qs_fail("percent-decoded input is not valid UTF-8")
        end
        give back pd_result
    end

    to _qs_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to _qs_has(record, key)
        give back key is in keys(record)
    end

    to _qs_get(record, key, fallback)
        if _qs_has(record, key) then
            give back collections.field(record, key)
        end
        give back fallback
    end

    to _qs_empty_record()
        give back collections.namedtuple([], [])
    end

    to _qs_record_set(record, key, value)
        if not is_record(record) then
            set rs_record to _qs_empty_record()
        else
            set rs_record to record
        end
        set rs_names to keys(rs_record)
        set rs_values to []
        set rs_found to no
        for each rs_name in rs_names
            if rs_name is key then
                set rs_values to push(rs_values, value)
                set rs_found to yes
            else
                set rs_values to push(rs_values, collections.field(rs_record, rs_name))
            end
        end
        if rs_found is no then
            set rs_names to push(rs_names, key)
            set rs_values to push(rs_values, value)
        end
        give back collections.namedtuple(rs_names, rs_values)
    end

    to _qs_separator(options)
        set sep_value to _qs_option(options, "separator", "&")
        if not is_text(sep_value) then
            _qs_fail("separator must be text")
        end
        if sep_value is "" then
            give back "&"
        end
        give back sep_value
    end

    to _qs_parse_pairs(query, separator, keep_blank)
        set pp_separator to separator
        if not is_text(pp_separator) then
            _qs_fail("separator must be text")
        end
        if pp_separator is "" then
            set pp_separator to "&"
        end
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            _qs_fail("a query string must be text")
        end
        set pp_text to query
        if starts_with(pp_text, "?") then
            set pp_text to text.slice(pp_text, 1, length(pp_text) - 1)
        end
        set pp_hash to text.index_of(pp_text, "#")
        if pp_hash is not nothing then
            set pp_text to text.slice(pp_text, 0, pp_hash)
        end
        if pp_text is "" then
            give back []
        end
        set pp_result to []
        for each pp_part in text.split(pp_text, pp_separator)
            if pp_part is not "" then
                set pp_equals to text.index_of(pp_part, "=")
                if pp_equals is nothing then
                    set pp_key to _qs_percent_decode(pp_part, yes)
                    set pp_value to ""
                else
                    set pp_key to _qs_percent_decode(text.slice(pp_part, 0, pp_equals), yes)
                    set pp_value to _qs_percent_decode(text.slice(pp_part, pp_equals + 1, length(pp_part) - pp_equals - 1), yes)
                end
                if keep_blank is not no or pp_value is not "" then
                    set pp_result to push(pp_result, [pp_key, pp_value])
                end
            end
        end
        give back pp_result
    end

    to parse_qs(query, options)
        set pq_keep to _qs_option(options, "keep_blank_values", yes)
        set pq_separator to _qs_separator(options)
        set pq_pairs to _qs_parse_pairs(query, pq_separator, pq_keep)
        set pq_result to _qs_empty_record()
        for each pq_pair in pq_pairs
            set pq_key to pq_pair[0]
            set pq_value to pq_pair[1]
            if _qs_has(pq_result, pq_key) then
                set pq_existing to collections.field(pq_result, pq_key)
                if is_list(pq_existing) then
                    set pq_next to push(pq_existing, pq_value)
                else
                    set pq_next to [pq_existing, pq_value]
                end
                set pq_result to _qs_record_set(pq_result, pq_key, pq_next)
            else
                set pq_result to _qs_record_set(pq_result, pq_key, [pq_value])
            end
        end
        give back pq_result
    end

    to _qs_is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end

    to _qs_is_digit_text(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        set idt_index to 0
        while idt_index is less than length(value)
            if not _qs_is_digit(text.slice(value, idt_index, 1)) then
                give back no
            end
            set idt_index to idt_index + 1
        end
        give back yes
    end

    to _qs_is_array_index(value)
        if not _qs_is_digit_text(value) then
            give back no
        end
        if length(value) is greater than 1 and text.slice(value, 0, 1) is "0" then
            give back no
        end
        give back yes
    end

    to _qs_list_set(items, index, value)
        set ls_result to []
        set ls_index to 0
        while ls_index is less than length(items)
            if ls_index is index then
                set ls_result to push(ls_result, value)
            else
                set ls_result to push(ls_result, items[ls_index])
            end
            set ls_index to ls_index + 1
        end
        if index is length(items) then
            set ls_result to push(ls_result, value)
        end
        give back ls_result
    end

    to _qs_new_container(next_segment)
        if next_segment is "" then
            give back []
        end
        if _qs_is_array_index(next_segment) then
            give back []
        end
        give back _qs_empty_record()
    end

    to _qs_key_text(value)
        if value is nothing then
            give back ""
        end
        if is_text(value) then
            give back value
        end
        give back to_text(value)
    end

    to _qs_is_key_scalar(value)
        if value is nothing then
            give back yes
        end
        if is_text(value) or is_number(value) then
            give back yes
        end
        if value is yes or value is no then
            give back yes
        end
        give back no
    end

    to _qs_split_key(raw_key)
        set raw_key to _qs_key_text(raw_key)
        set sk_first to text.index_of(raw_key, "[")
        if sk_first is nothing then
            give back [raw_key]
        end
        set sk_path to [text.slice(raw_key, 0, sk_first)]
        set sk_pos to sk_first
        set sk_total to length(raw_key)
        while sk_pos is less than sk_total
            set sk_character to text.slice(raw_key, sk_pos, 1)
            if sk_character is not "[" then
                set sk_suffix to text.slice(raw_key, sk_pos, sk_total - sk_pos)
                set sk_next to text.index_of(sk_suffix, "[")
                if sk_next is nothing then
                    set sk_pos to sk_total
                else
                    set sk_pos to sk_pos + sk_next
                end
            else
                set sk_rest to text.slice(raw_key, sk_pos, sk_total - sk_pos)
                set sk_close to text.index_of(sk_rest, "]")
                if sk_close is nothing then
                    set sk_last to length(sk_path) - 1
                    set sk_path to _qs_list_set(sk_path, sk_last, sk_path[sk_last] + sk_rest)
                    set sk_pos to sk_total
                else
                    set sk_segment to text.slice(sk_rest, 1, sk_close - 1)
                    set sk_path to push(sk_path, sk_segment)
                    set sk_pos to sk_pos + sk_close + 1
                end
            end
        end
        give back sk_path
    end

    to _qs_prefix(path, count)
        set pf_result to []
        set pf_index to 0
        while pf_index is less than count
            set pf_result to push(pf_result, path[pf_index])
            set pf_index to pf_index + 1
        end
        give back pf_result
    end

    to _qs_append_path(path, key)
        set ap_result to []
        for each ap_item in path
            set ap_result to push(ap_result, ap_item)
        end
        give back push(ap_result, key)
    end

    to _qs_without_last(items)
        set wl_result to []
        set wl_index to 0
        while wl_index is less than length(items) - 1
            set wl_result to push(wl_result, items[wl_index])
            set wl_index to wl_index + 1
        end
        give back wl_result
    end

    to _qs_get_path(root, path)
        set gp_current to root
        set gp_index to 0
        while gp_index is less than length(path)
            set gp_part to path[gp_index]
            if is_list(gp_current) then
                if gp_part is "" then
                    if length(gp_current) is 0 then
                        give back nothing
                    end
                    set gp_current to gp_current[length(gp_current) - 1]
                    set gp_index to gp_index + 1
                else if _qs_is_array_index(gp_part) then
                    set gp_position to to_number(gp_part)
                    if gp_position is greater than or equal to length(gp_current) then
                        give back nothing
                    end
                    set gp_current to gp_current[gp_position]
                    set gp_index to gp_index + 1
                else
                    give back nothing
                end
            else if is_record(gp_current) then
                if not _qs_has(gp_current, gp_part) then
                    give back nothing
                end
                set gp_current to collections.field(gp_current, gp_part)
                set gp_index to gp_index + 1
            else
                give back nothing
            end
        end
        give back gp_current
    end

    to _qs_list_to_record(items)
        set ltr_names to []
        set ltr_values to []
        set ltr_index to 0
        while ltr_index is less than length(items)
            if items[ltr_index] is not nothing then
                set ltr_names to push(ltr_names, to_text(ltr_index))
                set ltr_values to push(ltr_values, items[ltr_index])
            end
            set ltr_index to ltr_index + 1
        end
        give back collections.namedtuple(ltr_names, ltr_values)
    end

    to _qs_put_child(container, key, value, combine, max_index, append_empty)
        if is_list(container) then
            if key is "" then
                give back push(container, value)
            end
            if not _qs_is_array_index(key) then
                set pc_record to _qs_list_to_record(container)
                give back _qs_record_set(pc_record, key, value)
            end
            set pc_index to to_number(key)
            if pc_index is greater than max_index then
                _qs_fail("array index " + key + " exceeds max_array_index " + to_text(max_index))
            end
            set pc_padded to container
            while length(pc_padded) <= pc_index
                set pc_padded to push(pc_padded, nothing)
            end
            give back _qs_list_set(pc_padded, pc_index, value)
        end
        if not is_record(container) then
            _qs_fail("cannot write a key into " + type_of(container))
        end
        set pc_key to key
        if pc_key is "" and append_empty is yes then
            set pc_next to 0
            for each pc_name in keys(container)
                if _qs_is_array_index(pc_name) then
                    set pc_number to to_number(pc_name)
                    if pc_number is greater than or equal to pc_next then
                        set pc_next to pc_number + 1
                    end
                end
            end
            set pc_key to to_text(pc_next)
        end
        if combine is yes and _qs_has(container, pc_key) then
            set pc_existing to collections.field(container, pc_key)
            if is_list(pc_existing) then
                give back _qs_record_set(container, pc_key, push(pc_existing, value))
            end
            if is_record(pc_existing) then
                give back _qs_record_set(container, pc_key, value)
            end
            give back _qs_record_set(container, pc_key, [pc_existing, value])
        end
        give back _qs_record_set(container, pc_key, value)
    end

    to _qs_set_path(root, path, value, combine_leaf, max_index)
        if length(path) is 0 then
            give back value
        end
        set sp_built to value
        set sp_depth to length(path) - 1
        while sp_depth is greater than or equal to 0
            set sp_key to path[sp_depth]
            if sp_depth is 0 then
                set sp_parent to root
            else
                set sp_prefix to _qs_prefix(path, sp_depth)
                if sp_depth > 1 and sp_prefix[length(sp_prefix) - 1] is "" then
                    set sp_parent to _qs_new_container(sp_key)
                else
                    set sp_parent to _qs_get_path(root, sp_prefix)
                    if sp_parent is nothing then
                        set sp_parent to _qs_new_container(sp_key)
                else if not is_record(sp_parent) and not is_list(sp_parent) then
                    if sp_key is "" then
                        set sp_parent to [sp_parent]
                    else
                        set sp_parent to _qs_new_container(sp_key)
                    end
                end
                end
            end
            set sp_combine to no
            if combine_leaf is yes and sp_depth is length(path) - 1 then
                set sp_combine to yes
            end
            set sp_append_empty to no
            if sp_key is "" and sp_depth is greater than 0 then
                set sp_append_empty to yes
            end
            set sp_built to _qs_put_child(sp_parent, sp_key, sp_built, sp_combine, max_index, sp_append_empty)
            set sp_depth to sp_depth - 1
        end
        give back sp_built
    end

    to _qs_max_array_index(options)
        set mai_value to _qs_option(options, "max_array_index", 10000)
        if is_number(mai_value) then
            if mai_value is not math.floor(mai_value) then
                _qs_fail("max_array_index must be a whole number")
            end
            if mai_value is less than 0 then
                _qs_fail("max_array_index must not be negative")
            end
            give back mai_value
        end
        if is_text(mai_value) and _qs_is_digit_text(mai_value) then
            give back to_number(mai_value)
        end
        _qs_fail("max_array_index must be a non-negative whole number")
        give back 0
    end

    to parse_nested(query, options)
        set pn_keep to _qs_option(options, "keep_blank_values", yes)
        set pn_separator to _qs_separator(options)
        set pn_max to _qs_max_array_index(options)
        set pn_pairs to _qs_parse_pairs(query, pn_separator, pn_keep)
        set pn_root to _qs_empty_record()
        for each pn_pair in pn_pairs
            set pn_path to _qs_split_key(pn_pair[0])
            set pn_root to _qs_set_path(pn_root, pn_path, pn_pair[1], yes, pn_max)
        end
        give back pn_root
    end

    to _qs_is_pair_record(value)
        if not is_record(value) then
            give back no
        end
        if not _qs_has(value, "key") then
            give back no
        end
        for each pr_name in keys(value)
            if pr_name is not "key" and pr_name is not "value" then
                give back no
            end
        end
        give back yes
    end

    to _qs_is_pair_item(item)
        if is_record(item) then
            give back _qs_is_pair_record(item)
        end
        if is_list(item) then
            give back length(item) is greater than or equal to 2
        end
        give back no
    end

    to _qs_is_collection_item(item)
        if is_text(item) then
            give back yes
        end
        if is_record(item) then
            give back not _qs_is_pair_record(item)
        end
        if is_list(item) then
            give back length(item) is 0
        end
        give back no
    end

    to _qs_pair_item_entries(items)
        set pie_entries to []
        for each pie_item in items
            if is_record(pie_item) then
                if not _qs_is_pair_record(pie_item) then
                    _qs_fail("a parameter record needs a key field and only key/value fields")
                end
                set pie_key to collections.field(pie_item, "key")
                set pie_value to _qs_get(pie_item, "value", nothing)
            else if is_list(pie_item) then
                if length(pie_item) is not 2 then
                    _qs_fail("a parameter pair needs exactly a key and a value")
                end
                set pie_key to pie_item[0]
                set pie_value to pie_item[1]
            else
                _qs_fail("a parameter item must be a record or a pair")
            end
            if not _qs_is_key_scalar(pie_key) then
                _qs_fail("a parameter key must be text, a number, a boolean, or nothing")
            end
            set pie_entries to push(pie_entries, {key: _qs_key_text(pie_key), value: pie_value})
        end
        give back pie_entries
    end

    to _qs_all_pair_items(items)
        for each ap_item in items
            if not _qs_is_pair_item(ap_item) then
                give back no
            end
        end
        give back yes
    end

    to _qs_all_collection_items(items)
        for each ac_item in items
            if not _qs_is_collection_item(ac_item) then
                give back no
            end
        end
        give back yes
    end

    to _qs_entries_from_single(value, separator)
        if value is nothing then
            give back []
        end
        if is_list(value) then
            if length(value) is 0 then
                give back []
            end
        end
        if is_text(value) then
            set efs_entries to []
            for each efs_pair in _qs_parse_pairs(value, separator, yes)
                set efs_entries to push(efs_entries, {key: efs_pair[0], value: efs_pair[1]})
            end
            give back efs_entries
        end
        if is_record(value) then
            set efs_entries to []
            for each efs_key in keys(value)
                set efs_entries to push(efs_entries, {key: efs_key, value: collections.field(value, efs_key)})
            end
            give back efs_entries
        end
        _qs_fail("expected a record, a query string, a pair list, or nothing")
        give back []
    end

    to _qs_entries_to_record(entries, max_index)
        set etr_record to _qs_empty_record()
        for each etr_entry in entries
            set etr_path to _qs_split_key(etr_entry.key)
            set etr_record to _qs_set_path(etr_record, etr_path, etr_entry.value, yes, max_index)
        end
        give back etr_record
    end

    to _qs_merge_records(base, overlay, max_index)
        set mrg_result to base
        set mrg_stack to [{kind: "visit", target: base, source: overlay, path: []}]
        while length(mrg_stack) is greater than 0
            set mrg_task to mrg_stack[length(mrg_stack) - 1]
            set mrg_stack to _qs_without_last(mrg_stack)
            if mrg_task.kind is "visit" then
                set mrg_stack to push(mrg_stack, {kind: "apply", target: mrg_task.target, source: mrg_task.source, path: mrg_task.path})
                for each mrg_key in keys(mrg_task.source)
                    set mrg_source_value to collections.field(mrg_task.source, mrg_key)
                    if _qs_has(mrg_task.target, mrg_key) then
                        set mrg_target_value to collections.field(mrg_task.target, mrg_key)
                        if is_record(mrg_target_value) and is_record(mrg_source_value) then
                            set mrg_child_path to _qs_append_path(mrg_task.path, mrg_key)
                            set mrg_stack to push(mrg_stack, {kind: "visit", target: mrg_target_value, source: mrg_source_value, path: mrg_child_path})
                        end
                    end
                end
            else
                for each mrg_key in keys(mrg_task.source)
                    set mrg_source_value to collections.field(mrg_task.source, mrg_key)
                    set mrg_value to mrg_source_value
                    if _qs_has(mrg_task.target, mrg_key) then
                        set mrg_target_value to collections.field(mrg_task.target, mrg_key)
                        if is_record(mrg_target_value) and is_record(mrg_source_value) then
                            set mrg_child_path to _qs_append_path(mrg_task.path, mrg_key)
                            set mrg_value to _qs_get_path(mrg_result, mrg_child_path)
                            if mrg_value is nothing then
                                set mrg_value to mrg_source_value
                            end
                        end
                    end
                    set mrg_apply_path to _qs_append_path(mrg_task.path, mrg_key)
                    set mrg_result to _qs_set_path(mrg_result, mrg_apply_path, mrg_value, no, max_index)
                end
            end
        end
        give back mrg_result
    end

    to _qs_collection_to_record(value, max_index)
        set ctr_stack to [value]
        set ctr_result to _qs_empty_record()
        while length(ctr_stack) is greater than 0
            set ctr_item to ctr_stack[length(ctr_stack) - 1]
            set ctr_stack to _qs_without_last(ctr_stack)
            if is_list(ctr_item) then
                if length(ctr_item) is greater than 0 then
                    if _qs_all_pair_items(ctr_item) then
                        set ctr_part to _qs_entries_to_record(_qs_pair_item_entries(ctr_item), max_index)
                        set ctr_result to _qs_merge_records(ctr_result, ctr_part, max_index)
                    else if _qs_all_collection_items(ctr_item) then
                        set ctr_index to length(ctr_item) - 1
                        while ctr_index is greater than or equal to 0
                            set ctr_stack to push(ctr_stack, ctr_item[ctr_index])
                            set ctr_index to ctr_index - 1
                        end
                    else
                        _qs_fail("a parameter list must contain only pairs or only collections")
                    end
                end
            else
                set ctr_part to _qs_entries_to_record(_qs_entries_from_single(ctr_item, "&"), max_index)
                set ctr_result to _qs_merge_records(ctr_result, ctr_part, max_index)
            end
        end
        give back ctr_result
    end

    to merge_params(base, overlay, options)
        set mp_max to _qs_max_array_index(options)
        set mp_base to _qs_collection_to_record(base, mp_max)
        set mp_overlay to _qs_collection_to_record(overlay, mp_max)
        give back _qs_merge_records(mp_base, mp_overlay, mp_max)
    end

    to _qs_add_pair(pairs, key, value)
        set ap_encoded_key to _qs_form_encode(key)
        if value is nothing then
            give back push(pairs, ap_encoded_key + "=")
        end
        give back push(pairs, ap_encoded_key + "=" + _qs_form_encode(value))
    end

    to _qs_stringify_value(pairs, key, value, options)
        set sv_pairs to pairs
        set sv_stack to [{key: key, value: value, force_indices: no}]
        while length(sv_stack) is greater than 0
            set sv_task to sv_stack[length(sv_stack) - 1]
            set sv_stack to _qs_without_last(sv_stack)
            if is_record(sv_task.value) then
                set sv_children to keys(sv_task.value)
                set sv_index to length(sv_children) - 1
                while sv_index is greater than or equal to 0
                    set sv_child to sv_children[sv_index]
                    set sv_child_key to sv_task.key + "[" + sv_child + "]"
                    set sv_stack to push(sv_stack, {key: sv_child_key, value: collections.field(sv_task.value, sv_child), force_indices: no})
                    set sv_index to sv_index - 1
                end
            else if is_list(sv_task.value) then
                set sv_has_container to no
                set sv_has_hole to no
                for each sv_item in sv_task.value
                    if is_record(sv_item) or is_list(sv_item) then
                        set sv_has_container to yes
                    end
                    if sv_item is nothing then
                        set sv_has_hole to yes
                    end
                end
                set sv_use_indices to no
                if sv_has_container is yes then
                    set sv_use_indices to yes
                end
                if sv_has_hole is yes then
                    set sv_use_indices to yes
                end
                if sv_task.force_indices is yes then
                    set sv_use_indices to yes
                end
                if _qs_option(options, "indices", no) is yes then
                    set sv_use_indices to yes
                end
                set sv_index to length(sv_task.value) - 1
                while sv_index is greater than or equal to 0
                    set sv_item to sv_task.value[sv_index]
                    if sv_item is not nothing then
                        if sv_use_indices is yes then
                            set sv_item_key to sv_task.key + "[" + to_text(sv_index) + "]"
                        else
                            set sv_item_key to sv_task.key
                        end
                        set sv_stack to push(sv_stack, {key: sv_item_key, value: sv_item, force_indices: sv_use_indices})
                    end
                    set sv_index to sv_index - 1
                end
            else
                set sv_pairs to _qs_add_pair(sv_pairs, sv_task.key, sv_task.value)
            end
        end
        give back sv_pairs
    end

    to stringify_qs(input, options)
        set sq_separator to _qs_separator(options)
        if input is nothing then
            give back ""
        end
        set sq_pairs to []
        if is_text(input) then
            for each sq_pair in _qs_parse_pairs(input, sq_separator, yes)
                set sq_pairs to _qs_add_pair(sq_pairs, sq_pair[0], sq_pair[1])
            end
        else if is_record(input) then
            for each sq_key in keys(input)
                set sq_pairs to _qs_stringify_value(sq_pairs, sq_key, collections.field(input, sq_key), options)
            end
        else if is_list(input) then
            if length(input) is greater than 0 then
                if _qs_all_pair_items(input) then
                    for each sq_entry in _qs_pair_item_entries(input)
                        set sq_pairs to _qs_stringify_value(sq_pairs, sq_entry.key, sq_entry.value, options)
                    end
                else if _qs_all_collection_items(input) then
                    for each sq_item in input
                        for each sq_entry in _qs_entries_from_single(sq_item, sq_separator)
                            set sq_pairs to _qs_stringify_value(sq_pairs, sq_entry.key, sq_entry.value, options)
                        end
                    end
                else
                    _qs_fail("a parameter list must contain only pairs or only collections")
                end
            end
        else
            _qs_fail("stringify_qs expects a record, a list, a query string, or nothing")
        end
        if _qs_option(options, "sort", no) is yes then
            set sq_pairs to sort(sq_pairs)
        end
        give back text.join(sq_pairs, "&")
    end

    export parse_qs, stringify_qs, parse_nested, merge_params
end
