import decimal
import time
module data_toml_parse
    constant DTP_BARE_KEY_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"
    constant DTP_HEX_CHARS to "0123456789abcdef"
    constant DTP_WRAPPER_TAG to nothing
    constant DTP_BUILDER_TAG to nothing
    constant DTP_MAX_DEPTH to 1024
    constant DTP_MAX_SOURCE_LENGTH to 1048576
    constant DTP_MAX_KEY_LENGTH to 1024
    constant DTP_MAX_TOKEN_LENGTH to 65536
    constant DTP_MAX_FLOAT_LENGTH to 4096
    constant DTP_MAX_INDEX to 1073741823
    constant DTP_MAX_HASH_COLLISIONS to 256

    set _dtp_source to ""
    set _dtp_chars to []
    set _dtp_char_sizes to []
    set _dtp_forbidden_controls to bytes.text([0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 127])
    set _dtp_pos to 0
    set _dtp_total to 0
    set _dtp_out_lines to []
    set _dtp_build_size to 0
    set _dtp_out_size to 0
    set _dtp_active to no
    set _dtp_busy to no
    set _dtp_hash_entropy to time.now()
    set _dtp_hash_seed to (floor(random_number() * 2147483000) + _dtp_hash_entropy.seconds + _dtp_hash_entropy.nanoseconds) % 2147483647
    if _dtp_hash_seed is 0 then
        set _dtp_hash_seed to 1
    end
    set _dtp_hash_base to 257 + floor(random_number() * 3920000)
    set _dtp_hash_mul to 257 + floor(random_number() * 3920000)
    set _dtp_hash_serial to 0

    to _dtp_location()
        if _dtp_active is no then
            give back ""
        end
        set loc_pos to _dtp_pos
        if loc_pos is less than 0 then
            set loc_pos to 0
        end
        if loc_pos is greater than _dtp_total then
            set loc_pos to _dtp_total
        end
        set loc_line to 1
        set loc_column to 1
        set loc_index to 0
        while loc_index is less than loc_pos
            if _dtp_char_at(loc_index) is "\n" then
                set loc_line to loc_line + 1
                set loc_column to 1
            else
                set loc_column to loc_column + 1
            end
            set loc_index to loc_index + 1
        end
        give back " at line " + to_text(loc_line) + ", column " + to_text(loc_column)
    end

    to _dtp_reset_state()
        set _dtp_source to ""
        set _dtp_chars to []
        set _dtp_char_sizes to []
        set _dtp_pos to 0
        set _dtp_total to 0
        set _dtp_out_lines to []
        set _dtp_build_size to 0
        set _dtp_out_size to 0
        set _dtp_active to no
    end

    to _dtp_snapshot_state()
        give back [_dtp_source, _dtp_chars, _dtp_pos, _dtp_total, _dtp_out_lines, _dtp_build_size, _dtp_out_size, _dtp_active, _dtp_char_sizes, _dtp_hash_seed, _dtp_hash_serial, _dtp_hash_base, _dtp_hash_mul]
    end

    to _dtp_restore_state(snapshot)
        if snapshot is nothing then
            give back nothing
        end
        set _dtp_source to snapshot[0]
        set _dtp_chars to snapshot[1]
        set _dtp_pos to snapshot[2]
        set _dtp_total to snapshot[3]
        set _dtp_out_lines to snapshot[4]
        set _dtp_build_size to snapshot[5]
        set _dtp_out_size to snapshot[6]
        set _dtp_active to snapshot[7]
        set _dtp_char_sizes to snapshot[8]
        set _dtp_hash_seed to snapshot[9]
        set _dtp_hash_serial to snapshot[10]
        set _dtp_hash_base to snapshot[11]
        set _dtp_hash_mul to snapshot[12]
        give back nothing
    end

    to _dtp_lock(operation)
        if _dtp_busy is yes then
            assert(no, "data_toml_parse: cannot re-enter " + operation + " while another operation is active")
        end
        set _dtp_busy to yes
        give back nothing
    end

    to _dtp_unlock()
        set _dtp_busy to no
        give back nothing
    end

    to _dtp_advance_hash_seed()
        set _dtp_hash_serial to _dtp_hash_serial + 1
        set _dtp_hash_seed to (_dtp_hash_seed + _dtp_hash_serial * 2654435761) % 2147483647
        if _dtp_hash_seed is 0 then
            set _dtp_hash_seed to 1
        end
        give back nothing
    end

    to _dtp_fail(reason)
        set fail_location to _dtp_location()
        _dtp_reset_state()
        assert(no, "data_toml_parse: " + reason + fail_location)
        give back nothing
    end

    to _dtp_empty_record()
        give back collections.namedtuple([], [])
    end

    to _dtp_byte_len(value)
        set bl_bytes to might fail bytes.from_text(value)
        if bl_bytes is nothing then
            give back length(value)
        end
        give back length(bl_bytes)
    end

    to _dtp_utf8_len(character)
        set ul_bytes to might fail bytes.from_text(character)
        if ul_bytes is nothing then
            give back length(character)
        end
        give back length(ul_bytes)
    end

    to _dtp_excerpt(value)
        set ex_text to to_text(value)
        if length(ex_text) is less than or equal to 64 then
            give back ex_text
        end
        give back text.slice(ex_text, 0, 64) + "..."
    end

    to _dtp_hash_text(key)
        set ht_text to key
        if not is_text(ht_text) then
            set ht_text to to_text(ht_text)
        end
        set ht_bytes to might fail bytes.from_text(ht_text)
        if ht_bytes is nothing then
            give back 0
        end
        set ht_hash to _dtp_hash_seed
        set ht_index to 0
        while ht_index is less than length(ht_bytes)
            set ht_hash to (ht_hash * _dtp_hash_base + ht_bytes[ht_index] + 1) % 2147483647
            set ht_index to ht_index + 1
        end
        set ht_hash to (ht_hash * _dtp_hash_mul + _dtp_hash_seed) % 2147483647
        give back ht_hash
    end

    to _dtp_map_lookup(map_root, key)
        set ml_node to map_root
        set ml_hash to _dtp_hash_text(key)
        while ml_node is not nothing
            if ml_node.kind is "leaf" then
                for each ml_item in ml_node.items
                    if ml_item.key is key then
                        give back ml_item
                    end
                end
                give back nothing
            end
            set ml_bit to ml_hash % 2
            set ml_hash to floor(ml_hash / 2)
            if ml_bit is 0 then
                set ml_node to ml_node.left
            else
                set ml_node to ml_node.right
            end
        end
        give back nothing
    end

    to _dtp_map_leaf_update(items, key, value)
        set lu_items to []
        set lu_found to no
        for each lu_item in items
            if lu_item.key is key then
                append("lu_items", {key: key, value: value})
                set lu_found to yes
            else
                append("lu_items", lu_item)
            end
        end
        if lu_found is no then
            set lu_prefixed to [{key: key, value: value}]
            for each lu_item in items
                append("lu_prefixed", lu_item)
            end
            give back lu_prefixed
        end
        give back lu_items
    end

    to _dtp_map_put(map_root, key, value)
        set mp_hash to _dtp_hash_text(key)
        set mp_node to map_root
        set mp_depth to 0
        set mp_hash_bits to mp_hash
        set mp_paths to []
        set mp_dirs to []
        set mp_descending to yes
        while mp_descending is yes
            if mp_node is nothing then
                set mp_node to {kind: "leaf", hash: mp_hash_bits, items: [{key: key, value: value}]}
                set mp_descending to no
            else if mp_node.kind is "leaf" then
                set mp_found to nothing
                for each mp_item in mp_node.items
                    if mp_item.key is key then
                        set mp_found to mp_item
                    end
                end
                if mp_found is not nothing then
                    set mp_node to {kind: "leaf", hash: mp_node.hash, items: _dtp_map_leaf_update(mp_node.items, key, value)}
                    set mp_descending to no
                else
                    if length(mp_node.items) is greater than or equal to DTP_MAX_HASH_COLLISIONS then
                        _dtp_fail("TOML table has too many colliding keys")
                    end
                    set mp_old_bits to mp_node.hash
                    set mp_new_bits to mp_hash_bits
                    set mp_split_depth to mp_depth
                    set mp_split_dirs to []
                    set mp_splitting to yes
                    while mp_splitting is yes
                        if mp_old_bits is mp_new_bits or mp_split_depth is greater than or equal to 31 then
                            set mp_leaf_items to [{key: key, value: value}]
                            for each mp_old_item in mp_node.items
                                append("mp_leaf_items", mp_old_item)
                            end
                            set mp_node to {kind: "leaf", hash: mp_old_bits, items: mp_leaf_items}
                            set mp_splitting to no
                        else
                            set mp_old_bit to mp_old_bits % 2
                            set mp_new_bit to mp_new_bits % 2
                            if mp_old_bit is mp_new_bit then
                                append("mp_split_dirs", mp_old_bit)
                                set mp_old_bits to floor(mp_old_bits / 2)
                                set mp_new_bits to floor(mp_new_bits / 2)
                                set mp_split_depth to mp_split_depth + 1
                            else
                                set mp_old_child to {kind: "leaf", hash: floor(mp_old_bits / 2), items: mp_node.items}
                                set mp_new_child to {kind: "leaf", hash: floor(mp_new_bits / 2), items: [{key: key, value: value}]}
                                if mp_old_bit is 0 then
                                    set mp_node to {kind: "branch", left: mp_old_child, right: mp_new_child}
                                else
                                    set mp_node to {kind: "branch", left: mp_new_child, right: mp_old_child}
                                end
                                set mp_splitting to no
                            end
                        end
                    end
                    set mp_wrap_index to length(mp_split_dirs) - 1
                    while mp_wrap_index is greater than or equal to 0
                        if mp_split_dirs[mp_wrap_index] is 0 then
                            set mp_node to {kind: "branch", left: mp_node, right: nothing}
                        else
                            set mp_node to {kind: "branch", left: nothing, right: mp_node}
                        end
                        set mp_wrap_index to mp_wrap_index - 1
                    end
                    set mp_descending to no
                end
            else
                append("mp_paths", mp_node)
                set mp_bit to mp_hash_bits % 2
                append("mp_dirs", mp_bit)
                set mp_hash_bits to floor(mp_hash_bits / 2)
                set mp_depth to mp_depth + 1
                if mp_bit is 0 then
                    set mp_node to mp_node.left
                else
                    set mp_node to mp_node.right
                end
            end
        end
        set mp_rebuild_index to length(mp_paths) - 1
        while mp_rebuild_index is greater than or equal to 0
            set mp_parent to mp_paths[mp_rebuild_index]
            if mp_dirs[mp_rebuild_index] is 0 then
                set mp_node to {kind: "branch", left: mp_node, right: mp_parent.right}
            else
                set mp_node to {kind: "branch", left: mp_parent.left, right: mp_node}
            end
            set mp_rebuild_index to mp_rebuild_index - 1
        end
        give back mp_node
    end

    to _dtp_new_builder()
        give back collections.namedtuple(["__dtp_builder__", "head", "map"], [DTP_BUILDER_TAG, nothing, nothing])
    end

    to _dtp_builder_shape_valid(value)
        if not is_record(value) then
            give back no
        end
        set bv_keys to keys(value)
        if length(bv_keys) is not 3 then
            give back no
        end
        for each bv_required in ["__dtp_builder__", "head", "map"]
            if not contains(bv_keys, bv_required) then
                give back no
            end
        end
        try
            if collections.field(value, "__dtp_builder__") is not DTP_BUILDER_TAG then
                give back no
            end
            set bv_head to collections.field(value, "head")
            if bv_head is not nothing and not is_record(bv_head) then
                give back no
            end
            set bv_map to collections.field(value, "map")
            if bv_map is not nothing and not is_record(bv_map) then
                give back no
            end
        catch problem
            give back no
        end
        give back yes
    end

    to _dtp_has_builder_marker(value)
        if not is_record(value) then
            give back no
        end
        if not contains(keys(value), "__dtp_builder__") then
            give back no
        end
        set hbm_tag to might fail collections.field(value, "__dtp_builder__")
        if hbm_tag is nothing then
            give back yes
        end
        give back no
    end

    to _dtp_is_builder(value)
        give back _dtp_builder_shape_valid(value)
    end

    to _dtp_builder_head(value)
        give back collections.field(value, "head")
    end

    to _dtp_builder_map(value)
        give back collections.field(value, "map")
    end

    to _dtp_builder_with(value, head, map_root)
        give back collections.namedtuple(["__dtp_builder__", "head", "map"], [DTP_BUILDER_TAG, head, map_root])
    end

    to _dtp_builder_names(value)
        set bn_reversed to []
        set bn_node to _dtp_builder_head(value)
        while bn_node is not nothing
            append("bn_reversed", bn_node.key)
            set bn_node to bn_node.next
        end
        set bn_names to []
        set bn_index to length(bn_reversed) - 1
        while bn_index is greater than or equal to 0
            append("bn_names", bn_reversed[bn_index])
            set bn_index to bn_index - 1
        end
        give back bn_names
    end

    to _dtp_builder_values(value)
        set bv_names to _dtp_builder_names(value)
        set bv_map to _dtp_builder_map(value)
        set bv_values to []
        set bv_index to 0
        while bv_index is less than length(bv_names)
            set bv_entry to _dtp_map_lookup(bv_map, bv_names[bv_index])
            if bv_entry is nothing then
                append("bv_values", nothing)
            else
                append("bv_values", bv_entry.value)
            end
            set bv_index to bv_index + 1
        end
        give back bv_values
    end

    to _dtp_is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end

    to _dtp_is_hex_char(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefABCDEF", character) is nothing then
            give back no
        end
        give back yes
    end

    to _dtp_is_bare_char(character)
        if character is "" then
            give back no
        end
        if text.index_of(DTP_BARE_KEY_CHARS, character) is nothing then
            give back no
        end
        give back yes
    end

    to _dtp_is_forbidden_control(character)
        if character is "" then
            give back no
        end
        if text.index_of(_dtp_forbidden_controls, character) is nothing then
            give back no
        end
        give back yes
    end

    to _dtp_has(record, key)
        if _dtp_is_builder(record) then
            give back _dtp_map_lookup(_dtp_builder_map(record), key) is not nothing
        end
        give back contains(keys(record), key)
    end

    to _dtp_field(record, key)
        if _dtp_is_builder(record) then
            set df_entry to _dtp_map_lookup(_dtp_builder_map(record), key)
            if df_entry is not nothing then
                give back df_entry.value
            end
            _dtp_fail("missing field '" + _dtp_excerpt(key) + "'")
        end
        give back collections.field(record, key)
    end

    to _dtp_wrap(kind, value, raw)
        give back collections.namedtuple(["__dtp_wrapper__", "kind", "value", "raw"], [DTP_WRAPPER_TAG, kind, value, raw])
    end

    to _dtp_has_wrapper_marker(value)
        if not is_record(value) then
            give back no
        end
        if not contains(keys(value), "__dtp_wrapper__") then
            give back no
        end
        set hwm_tag to might fail collections.field(value, "__dtp_wrapper__")
        if hwm_tag is nothing then
            give back yes
        end
        give back no
    end

    to _dtp_wrapper_shape_valid(wrapper)
        if not is_record(wrapper) then
            give back no
        end
        set wv_keys to keys(wrapper)
        if length(wv_keys) is not 4 then
            give back no
        end
        for each wv_required in ["__dtp_wrapper__", "kind", "value", "raw"]
            if not contains(wv_keys, wv_required) then
                give back no
            end
        end
        try
            if collections.field(wrapper, "__dtp_wrapper__") is not DTP_WRAPPER_TAG then
                give back no
            end
        catch problem
            give back no
        end
        give back yes
    end

    to _dtp_is_wrapper(value)
        give back _dtp_wrapper_shape_valid(value)
    end

    to _dtp_list_set(items, index, value)
        set ls_result to []
        set ls_index to 0
        while ls_index is less than length(items)
            if ls_index is index then
                append("ls_result", value)
            else
                append("ls_result", items[ls_index])
            end
            set ls_index to ls_index + 1
        end
        give back ls_result
    end

    to _dtp_value_in_ancestors(ancestors, value)
        if ancestors is nothing then
            give back no
        end
        for each va_value in ancestors
            if va_value is value then
                give back yes
            end
        end
        give back no
    end

    to _dtp_extend_ancestors(ancestors, value)
        set ea_result to []
        if ancestors is not nothing then
            for each ea_value in ancestors
                append("ea_result", ea_value)
            end
        end
        append("ea_result", value)
        give back ea_result
    end

    to _dtp_untag(value, exact)
        set ut_stack to collections.deque([{kind: "visit", value: value, depth: 0, ancestors: nothing}])
        set ut_results to collections.deque()
        while length(ut_stack) is greater than 0
            set ut_popped to collections.pop_right(ut_stack)
            set ut_task to ut_popped.value
            set ut_stack to ut_popped.deque
            if ut_task.kind is "visit" then
                set ut_value to ut_task.value
                if _dtp_is_wrapper(ut_value) then
                    if exact is yes and collections.field(ut_value, "kind") is "integer" then
                        set ut_exact_value to _dtp_exact_integer(collections.field(ut_value, "raw"))
                        set ut_results to collections.push_right(ut_results, ut_exact_value)
                    else
                        set ut_results to collections.push_right(ut_results, collections.field(ut_value, "value"))
                    end
                else if is_record(ut_value) then
                    if ut_task.depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    if _dtp_value_in_ancestors(ut_task.ancestors, ut_value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set ut_child_ancestors to _dtp_extend_ancestors(ut_task.ancestors, ut_value)
                    set ut_names to keys(ut_value)
                    set ut_stack to collections.push_right(ut_stack, {kind: "record", names: ut_names, count: length(ut_names)})
                    set ut_index to length(ut_names) - 1
                    while ut_index is greater than or equal to 0
                        set ut_stack to collections.push_right(ut_stack, {kind: "visit", value: collections.field(ut_value, ut_names[ut_index]), depth: ut_task.depth + 1, ancestors: ut_child_ancestors})
                        set ut_index to ut_index - 1
                    end
                else if is_list(ut_value) then
                    if ut_task.depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    if _dtp_value_in_ancestors(ut_task.ancestors, ut_value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set ut_child_ancestors to _dtp_extend_ancestors(ut_task.ancestors, ut_value)
                    set ut_stack to collections.push_right(ut_stack, {kind: "list", count: length(ut_value)})
                    set ut_index to length(ut_value) - 1
                    while ut_index is greater than or equal to 0
                        set ut_stack to collections.push_right(ut_stack, {kind: "visit", value: ut_value[ut_index], depth: ut_task.depth + 1, ancestors: ut_child_ancestors})
                        set ut_index to ut_index - 1
                    end
                else
                    set ut_results to collections.push_right(ut_results, ut_value)
                end
            else if ut_task.kind is "record" then
                set ut_collected to []
                set ut_index to 0
                while ut_index is less than ut_task.count
                    set ut_result_popped to collections.pop_right(ut_results)
                    append("ut_collected", ut_result_popped.value)
                    set ut_results to ut_result_popped.deque
                    set ut_index to ut_index + 1
                end
                set ut_values to []
                set ut_index to ut_task.count - 1
                while ut_index is greater than or equal to 0
                    append("ut_values", ut_collected[ut_index])
                    set ut_index to ut_index - 1
                end
                set ut_results to collections.push_right(ut_results, collections.namedtuple(ut_task.names, ut_values))
            else if ut_task.kind is "list" then
                set ut_collected to []
                set ut_index to 0
                while ut_index is less than ut_task.count
                    set ut_result_popped to collections.pop_right(ut_results)
                    append("ut_collected", ut_result_popped.value)
                    set ut_results to ut_result_popped.deque
                    set ut_index to ut_index + 1
                end
                set ut_items to []
                set ut_index to ut_task.count - 1
                while ut_index is greater than or equal to 0
                    append("ut_items", ut_collected[ut_index])
                    set ut_index to ut_index - 1
                end
                set ut_results to collections.push_right(ut_results, ut_items)
            end
        end
        set ut_final to collections.pop_right(ut_results)
        give back ut_final.value
    end

    to _dtp_record_set(record, key, value)
        if _dtp_is_builder(record) then
            set rs_head to _dtp_builder_head(record)
            set rs_map to _dtp_builder_map(record)
            if _dtp_map_lookup(rs_map, key) is nothing then
                set rs_head to {key: key, next: rs_head}
            end
            set rs_map to _dtp_map_put(rs_map, key, value)
            give back _dtp_builder_with(record, rs_head, rs_map)
        end
        if not is_record(record) then
            set record to _dtp_empty_record()
        end
        set rs_names to keys(record)
        set rs_values to []
        set rs_found to no
        for each rs_name in rs_names
            if rs_name is key then
                append("rs_values", value)
                set rs_found to yes
            else
                append("rs_values", collections.field(record, rs_name))
            end
        end
        if rs_found is no then
            append("rs_names", key)
            append("rs_values", value)
        end
        give back collections.namedtuple(rs_names, rs_values)
    end

    to _dtp_tail(path)
        set tail_result to []
        set tail_index to 1
        while tail_index is less than length(path)
            append("tail_result", path[tail_index])
            set tail_index to tail_index + 1
        end
        give back tail_result
    end

    to _dtp_join_paths(left, right)
        set jp_result to []
        for each jp_item in left
            append("jp_result", jp_item)
        end
        for each jp_item in right
            append("jp_result", jp_item)
        end
        give back jp_result
    end

    to _dtp_is_index(value)
        if is_number(value) then
            give back yes
        end
        give back no
    end

    to _dtp_is_digit_text(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        if length(value) is greater than DTP_MAX_KEY_LENGTH then
            give back no
        end
        set idt_position to 0
        while idt_position is less than length(value)
            if not _dtp_is_digit(text.slice(value, idt_position, 1)) then
                give back no
            end
            set idt_position to idt_position + 1
        end
        give back yes
    end

    to _dtp_index_number(value)
        if not is_number(value) or not _dtp_is_finite_number(value) then
            give back nothing
        end
        if value is less than 0 or value is greater than DTP_MAX_INDEX then
            give back nothing
        end
        set in_floor to might fail floor(value)
        if in_floor is nothing or in_floor is not value then
            give back nothing
        end
        give back in_floor
    end

    to _dtp_to_index(value)
        if is_number(value) then
            give back _dtp_index_number(value)
        end
        if not is_text(value) or value is "" then
            give back nothing
        end
        set ti_total to length(value)
        if ti_total is greater than DTP_MAX_KEY_LENGTH then
            give back nothing
        end
        set ti_first to ti_total
        set ti_index to 0
        while ti_index is less than ti_total
            set ti_char to text.slice(value, ti_index, 1)
            if not _dtp_is_digit(ti_char) then
                give back nothing
            end
            if ti_first is ti_total and ti_char is not "0" then
                set ti_first to ti_index
            end
            if ti_first is not ti_total and ti_index - ti_first is greater than or equal to 10 then
                give back nothing
            end
            set ti_index to ti_index + 1
        end
        if ti_first is ti_total then
            give back 0
        end
        set ti_digits to text.slice(value, ti_first, ti_total - ti_first)
        if length(ti_digits) is greater than 10 then
            give back nothing
        end
        set ti_number to might fail to_number(ti_digits)
        if ti_number is nothing then
            give back nothing
        end
        give back _dtp_index_number(ti_number)
    end

    to _dtp_empty_for(path)
        if length(path) is greater than 0 then
            if is_number(path[0]) then
                give back []
            end
        end
        give back _dtp_new_builder()
    end

    to _dtp_get_path_mode(container, path, text_index, reject_internal)
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        set gp_current to container
        set gp_index to 0
        set gp_steps to 0
        while gp_index is less than length(path)
            set gp_steps to gp_steps + 1
            if gp_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                give back nothing
            end
            if reject_internal is yes and is_record(gp_current) then
                if _dtp_has_builder_marker(gp_current) then
                    if _dtp_is_builder(gp_current) then
                        give back nothing
                    end
                    _dtp_fail("invalid internal TOML builder")
                end
                if _dtp_has_wrapper_marker(gp_current) then
                    if _dtp_is_wrapper(gp_current) then
                        _dtp_format_wrapper(gp_current)
                        give back nothing
                    end
                    _dtp_fail("invalid internal TOML wrapper")
                end
            end
            set gp_part to path[gp_index]
            if is_list(gp_current) then
                if type_of(gp_part) is "number" or (text_index is yes and _dtp_is_digit_text(gp_part)) then
                    set gp_position to _dtp_to_index(gp_part)
                    if gp_position is nothing then
                        give back nothing
                    end
                    if gp_position is greater than or equal to length(gp_current) then
                        give back nothing
                    end
                    set gp_current to gp_current[gp_position]
                    set gp_index to gp_index + 1
                else
                    if not is_text(gp_part) then
                        give back nothing
                    end
                    if length(gp_current) is 0 then
                        give back nothing
                    end
                    set gp_current to gp_current[length(gp_current) - 1]
                end
            else if is_record(gp_current) then
                if not _dtp_has(gp_current, gp_part) then
                    give back nothing
                end
                set gp_current to _dtp_field(gp_current, gp_part)
                set gp_index to gp_index + 1
            else
                give back nothing
            end
        end
        give back gp_current
    end

    to _dtp_get_path(container, path)
        give back _dtp_get_path_mode(container, path, no, no)
    end

    to _dtp_get_path_any(container, path)
        give back _dtp_get_path_mode(container, path, yes, yes)
    end

    to _dtp_prefix(path, count)
        set prefix_result to []
        set prefix_index to 0
        while prefix_index is less than count
            append("prefix_result", path[prefix_index])
            set prefix_index to prefix_index + 1
        end
        give back prefix_result
    end

    to _dtp_path_hits_array_text(container, path)
        set ha_current to container
        set ha_index to 0
        while ha_index is less than length(path)
            set ha_part to path[ha_index]
            if is_list(ha_current) then
                if not is_number(ha_part) then
                    give back yes
                end
                set ha_position to _dtp_to_index(ha_part)
                if ha_position is nothing then
                    give back yes
                end
                if ha_position is greater than or equal to length(ha_current) then
                    give back yes
                end
                set ha_current to ha_current[ha_position]
            else if is_record(ha_current) then
                if not _dtp_has(ha_current, ha_part) then
                    give back no
                end
                set ha_current to _dtp_field(ha_current, ha_part)
            else
                give back no
            end
            set ha_index to ha_index + 1
        end
        give back no
    end

    to _dtp_put_child(container, key, value)
        if is_list(container) then
            if _dtp_is_index(key) then
                set pc_position to _dtp_to_index(key)
                if pc_position is nothing then
                    _dtp_fail("array index is out of range")
                end
                if pc_position is greater than length(container) then
                    _dtp_fail("array index is out of range")
                end
                set pc_result to []
                set pc_index to 0
                while pc_index is less than length(container)
                    if pc_index is pc_position then
                        append("pc_result", value)
                    else
                        append("pc_result", container[pc_index])
                    end
                    set pc_index to pc_index + 1
                end
                if pc_position is length(container) then
                    append("pc_result", value)
                end
                give back pc_result
            end
            if length(container) is 0 then
                _dtp_fail("cannot descend into an empty array")
            end
            set pc_last to length(container) - 1
            set pc_result to []
            set pc_index to 0
            while pc_index is less than length(container)
                if pc_index is pc_last then
                    append("pc_result", _dtp_put_child(container[pc_index], key, value))
                else
                    append("pc_result", container[pc_index])
                end
                set pc_index to pc_index + 1
            end
            give back pc_result
        end
        if not is_record(container) or _dtp_is_wrapper(container) then
            _dtp_fail("cannot write a key into " + type_of(container))
        end
        give back _dtp_record_set(container, key, value)
    end

    to _dtp_set_path(container, path, value)
        if length(path) is 0 then
            give back value
        end
        set sp_parents to [container]
        set sp_current to container
        set sp_depth to 0
        set sp_existing_depth to 0
        while sp_depth is less than length(path) - 1
            set sp_key to path[sp_depth]
            set sp_next to nothing
            set sp_descended_only to no
            if is_list(sp_current) then
                if _dtp_is_index(sp_key) then
                    set sp_position to _dtp_to_index(sp_key)
                    if sp_position is nothing then
                        _dtp_fail("array index is out of range")
                    end
                    if sp_position is less than length(sp_current) then
                        set sp_next to sp_current[sp_position]
                    end
                else if length(sp_current) is greater than 0 then
                    set sp_current to sp_current[length(sp_current) - 1]
                    set sp_descended_only to yes
                end
            else if is_record(sp_current) and not _dtp_is_wrapper(sp_current) then
                if _dtp_has(sp_current, sp_key) then
                    set sp_next to _dtp_field(sp_current, sp_key)
                end
            end
            if sp_descended_only is yes then
                set sp_existing_depth to sp_depth
            else
                if sp_next is nothing then
                    set sp_existing_depth to sp_depth
                    break
                end
                append("sp_parents", sp_next)
                set sp_current to sp_next
                set sp_depth to sp_depth + 1
                set sp_existing_depth to sp_depth
            end
        end
        set sp_built to value
        set sp_depth to length(path) - 1
        while sp_depth is greater than or equal to 0
            set sp_parent to nothing
            if sp_depth is less than or equal to sp_existing_depth then
                set sp_parent to sp_parents[sp_depth]
            else
                set sp_parent to _dtp_empty_for([path[sp_depth]])
            end
            set sp_built to _dtp_put_child(sp_parent, path[sp_depth], sp_built)
            set sp_depth to sp_depth - 1
        end
        give back sp_built
    end

    to _dtp_ensure_table(container, path, allow_array, array_tables)
        if length(path) is 0 then
            if not is_record(container) then
                _dtp_fail("a table header must name a table")
            end
            give back container
        end
        set et_root to container
        set et_depth to 0
        while et_depth is less than length(path)
            set et_prefix to _dtp_prefix(path, et_depth + 1)
            set et_existing to _dtp_get_path(et_root, et_prefix)
            if et_existing is nothing then
                set et_root to _dtp_set_path(et_root, et_prefix, _dtp_new_builder())
            else if _dtp_is_wrapper(et_existing) then
                _dtp_fail("table header reuses an existing value key")
            else if is_list(et_existing) then
                set et_list_key to _dtp_table_instance_key(container, et_prefix)
                if not _dtp_set_has(array_tables, et_list_key) then
                    _dtp_fail("a table header cannot extend a static array")
                end
                if et_depth is length(path) - 1 and allow_array is not yes then
                    _dtp_fail("a table header must name a table")
                end
            else if not is_record(et_existing) then
                _dtp_fail("table header reuses an existing value key")
            end
            set et_depth to et_depth + 1
        end
        give back et_root
    end

    to _dtp_append_instance_part(current, part)
        if current is "" then
            give back part
        end
        give back current + "|" + part
    end

    to _dtp_prefix_keys(root, path)
        set pk_keys to []
        set pk_current to root
        set pk_text to ""
        set pk_index to 0
        while pk_index is less than length(path)
            set pk_key to path[pk_index]
            set pk_handled to no
            if is_list(pk_current) then
                if _dtp_is_index(pk_key) then
                    set pk_number to _dtp_to_index(pk_key)
                    if pk_number is nothing then
                        _dtp_fail("array index is out of range")
                    end
                    set pk_text to _dtp_append_instance_part(pk_text, "i" + to_text(pk_number))
                    if pk_number is less than length(pk_current) then
                        set pk_current to pk_current[pk_number]
                    else
                        set pk_current to nothing
                    end
                    set pk_handled to yes
                else
                    set pk_last to length(pk_current) - 1
                    if pk_last is greater than or equal to 0 then
                        set pk_text to _dtp_append_instance_part(pk_text, "i" + to_text(pk_last))
                        set pk_current to pk_current[pk_last]
                    else
                        set pk_text to _dtp_append_instance_part(pk_text, "i-1")
                        set pk_current to nothing
                    end
                end
            end
            if pk_handled is no then
                set pk_text to _dtp_append_instance_part(pk_text, "k" + to_text(length(to_text(pk_key))) + ":" + to_text(pk_key))
                if pk_current is nothing then
                else if is_record(pk_current) then
                    if _dtp_has(pk_current, pk_key) then
                        set pk_current to _dtp_field(pk_current, pk_key)
                    else
                        set pk_current to nothing
                    end
                else if is_list(pk_current) then
                    if _dtp_is_index(pk_key) then
                        set pk_number to _dtp_to_index(pk_key)
                        if pk_number is nothing then
                            _dtp_fail("array index is out of range")
                        end
                        if pk_number is less than length(pk_current) then
                            set pk_current to pk_current[pk_number]
                        else
                            set pk_current to nothing
                        end
                    else
                        set pk_current to nothing
                    end
                else
                    set pk_current to nothing
                end
            end
            append("pk_keys", pk_text)
            set pk_index to pk_index + 1
        end
        give back pk_keys
    end

    to _dtp_table_instance_key(root, path)
        if length(path) is 0 then
            give back ""
        end
        set tik_keys to _dtp_prefix_keys(root, path)
        give back tik_keys[length(tik_keys) - 1]
    end

    to _dtp_new_set()
        give back nothing
    end

    to _dtp_set_has(items, value)
        if items is nothing then
            give back no
        end
        give back _dtp_map_lookup(items, value) is not nothing
    end

    to _dtp_add_unique(items, value)
        set au_set to items
        if not _dtp_set_has(au_set, value) then
            set au_set to _dtp_map_put(au_set, value, yes)
        end
        give back au_set
    end

    to _dtp_path_in_namespaces(root, path, namespace_keys)
        set pn_keys to _dtp_prefix_keys(root, path)
        for each pn_key in pn_keys
            if _dtp_set_has(namespace_keys, pn_key) then
                give back yes
            end
        end
        give back no
    end

    to _dtp_chars_from_text(value)
        set cf_bytes to might fail bytes.from_text(value)
        if cf_bytes is nothing then
            _dtp_fail("source is not valid UTF-8")
            give back []
        end
        set cf_chars to []
        set cf_sizes to []
        set cf_index to 0
        set cf_total to length(cf_bytes)
        while cf_index is less than cf_total
            set cf_byte to cf_bytes[cf_index]
            set cf_size to 1
            if cf_byte is less than 128 then
                set cf_size to 1
            else if cf_byte is greater than or equal to 194 and cf_byte is less than or equal to 223 then
                set cf_size to 2
            else if cf_byte is greater than or equal to 224 and cf_byte is less than or equal to 239 then
                set cf_size to 3
            else if cf_byte is greater than or equal to 240 and cf_byte is less than or equal to 244 then
                set cf_size to 4
            else
                _dtp_fail("source is not valid UTF-8")
                give back []
            end
            if cf_index + cf_size is greater than cf_total then
                _dtp_fail("source is not valid UTF-8")
                give back []
            end
            set cf_offset to 1
            while cf_offset is less than cf_size
                set cf_cont to cf_bytes[cf_index + cf_offset]
                set cf_min to 128
                set cf_max to 191
                if cf_offset is 1 then
                    if cf_byte is 224 then
                        set cf_min to 160
                    else if cf_byte is 237 then
                        set cf_max to 159
                    else if cf_byte is 240 then
                        set cf_min to 144
                    else if cf_byte is 244 then
                        set cf_max to 143
                    end
                end
                if cf_cont is less than cf_min or cf_cont is greater than cf_max then
                    _dtp_fail("source is not valid UTF-8")
                    give back []
                end
                set cf_offset to cf_offset + 1
            end
            set cf_part to []
            set cf_offset to 0
            while cf_offset is less than cf_size
                append("cf_part", cf_bytes[cf_index + cf_offset])
                set cf_offset to cf_offset + 1
            end
            set cf_text to might fail bytes.text(cf_part)
            if cf_text is nothing then
                _dtp_fail("source is not valid UTF-8")
                give back []
            end
            append("cf_chars", cf_text)
            append("cf_sizes", cf_size)
            set cf_index to cf_index + cf_size
        end
        set _dtp_char_sizes to cf_sizes
        give back cf_chars
    end

    to _dtp_char_size_at(index)
        if index is less than 0 or index is greater than or equal to length(_dtp_char_sizes) then
            give back 1
        end
        give back _dtp_char_sizes[index]
    end

    to _dtp_char_at(index)
        if index is less than 0 or index is greater than or equal to _dtp_total then
            give back ""
        end
        give back _dtp_chars[index]
    end

    to _dtp_peek()
        if _dtp_pos is less than 0 or _dtp_pos is greater than or equal to _dtp_total then
            give back ""
        end
        give back _dtp_chars[_dtp_pos]
    end

    to _dtp_peek_at(offset)
        set pa_index to _dtp_pos + offset
        if pa_index is less than 0 or pa_index is greater than or equal to _dtp_total then
            give back ""
        end
        give back _dtp_chars[pa_index]
    end

    to _dtp_advance(count)
        set _dtp_pos to _dtp_pos + count
    end

    to _dtp_at_end()
        give back _dtp_pos is greater than or equal to _dtp_total
    end

    to _dtp_starts_with_text(prefix)
        set sw_saved_sizes to _dtp_char_sizes
        set sw_prefix_chars to _dtp_chars_from_text(prefix)
        set _dtp_char_sizes to sw_saved_sizes
        if _dtp_pos + length(sw_prefix_chars) is greater than _dtp_total then
            give back no
        end
        set sw_index to 0
        while sw_index is less than length(sw_prefix_chars)
            if _dtp_chars[_dtp_pos + sw_index] is not sw_prefix_chars[sw_index] then
                give back no
            end
            set sw_index to sw_index + 1
        end
        give back yes
    end

    to _dtp_consume_newline()
        set cn_character to _dtp_peek()
        if cn_character is "\r" then
            if _dtp_peek_at(1) is not "\n" then
                _dtp_fail("a carriage return must be followed by a line feed")
            end
            _dtp_advance(2)
        else if cn_character is "\n" then
            _dtp_advance(1)
        end
    end

    to _dtp_skip_spaces()
        set ss_running to yes
        while ss_running is yes
            set ss_character to _dtp_peek()
            if ss_character is " " or ss_character is "\t" then
                _dtp_advance(1)
            else
                set ss_running to no
            end
        end
    end

    to _dtp_skip_comment()
        if _dtp_peek() is "#" then
            set sc_running to yes
            while sc_running is yes
                set sc_character to _dtp_peek()
                if sc_character is "" or sc_character is "\n" or sc_character is "\r" then
                    set sc_running to no
                else if _dtp_is_forbidden_control(sc_character) then
                    _dtp_fail("a comment cannot contain a raw control character")
                else
                    _dtp_advance(1)
                end
            end
        end
    end

    to _dtp_skip_document_space()
        set sd_running to yes
        while sd_running is yes
            set sd_character to _dtp_peek()
            if sd_character is " " or sd_character is "\t" or sd_character is "\n" then
                _dtp_advance(1)
            else if sd_character is "\r" then
                if _dtp_peek_at(1) is not "\n" then
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                _dtp_advance(2)
            else if sd_character is "#" then
                _dtp_skip_comment()
            else
                set sd_running to no
            end
        end
    end

    to _dtp_finish_line()
        _dtp_skip_spaces()
        _dtp_skip_comment()
        if _dtp_at_end() then
            give back nothing
        end
        set fl_character to _dtp_peek()
        if fl_character is "\n" or fl_character is "\r" then
            _dtp_consume_newline()
            give back nothing
        end
        _dtp_fail("unexpected text after a TOML expression")
    end

    to _dtp_read_hex(count)
        set rh_value to 0
        set rh_index to 0
        while rh_index is less than count
            set rh_character to _dtp_peek()
            if rh_character is "" then
                _dtp_fail("unterminated unicode escape")
            end
            set rh_digit to text.index_of(DTP_HEX_CHARS, lowercase(rh_character))
            if rh_digit is nothing then
                _dtp_fail("invalid unicode escape")
            end
            set rh_value to rh_value * 16 + rh_digit
            _dtp_advance(1)
            set rh_index to rh_index + 1
        end
        give back rh_value
    end

    to _dtp_unicode_text(codepoint)
        if codepoint is less than 0 or codepoint is greater than 1114111 then
            _dtp_fail("unicode escape is outside the valid range")
        end
        if codepoint is greater than or equal to 55296 and codepoint is less than or equal to 57343 then
            _dtp_fail("unicode escape is a surrogate")
        end
        set ut_bytes to []
        if codepoint is less than or equal to 127 then
            append("ut_bytes", codepoint)
        else if codepoint is less than or equal to 2047 then
            append("ut_bytes", 192 + floor(codepoint / 64))
            append("ut_bytes", 128 + (codepoint % 64))
        else if codepoint is less than or equal to 65535 then
            append("ut_bytes", 224 + floor(codepoint / 4096))
            append("ut_bytes", 128 + floor((codepoint % 4096) / 64))
            append("ut_bytes", 128 + (codepoint % 64))
        else
            append("ut_bytes", 240 + floor(codepoint / 262144))
            append("ut_bytes", 128 + floor((codepoint % 262144) / 4096))
            append("ut_bytes", 128 + floor((codepoint % 4096) / 64))
            append("ut_bytes", 128 + (codepoint % 64))
        end
        give back bytes.text(ut_bytes)
    end

    to _dtp_parse_escape()
        set pe_character to _dtp_peek()
        if pe_character is "b" then
            _dtp_advance(1)
            give back bytes.text([8])
        end
        if pe_character is "t" then
            _dtp_advance(1)
            give back bytes.text([9])
        end
        if pe_character is "n" then
            _dtp_advance(1)
            give back bytes.text([10])
        end
        if pe_character is "f" then
            _dtp_advance(1)
            give back bytes.text([12])
        end
        if pe_character is "r" then
            _dtp_advance(1)
            give back bytes.text([13])
        end
        if pe_character is "\"" then
            _dtp_advance(1)
            give back "\""
        end
        if pe_character is "\\" then
            _dtp_advance(1)
            give back "\\"
        end
        if pe_character is "u" then
            _dtp_advance(1)
            give back _dtp_unicode_text(_dtp_read_hex(4))
        end
        if pe_character is "U" then
            _dtp_advance(1)
            give back _dtp_unicode_text(_dtp_read_hex(8))
        end
        _dtp_fail("invalid escape sequence")
        give back ""
    end

    to _dtp_parse_basic_string(limit, limit_reason)
        _dtp_advance(1)
        set bs_parts to []
        set bs_size to 0
        set bs_running to yes
        while bs_running is yes
            set bs_character to _dtp_peek()
            if bs_character is "" then
                _dtp_fail("unterminated basic string")
            end
            if bs_character is "\"" then
                _dtp_advance(1)
                set bs_running to no
            else if bs_character is "\\" then
                _dtp_advance(1)
                set bs_escaped to _dtp_parse_escape()
                set bs_size to bs_size + _dtp_byte_len(bs_escaped)
                if bs_size is greater than limit then
                    _dtp_fail(limit_reason)
                end
                append("bs_parts", bs_escaped)
            else if bs_character is "\n" or bs_character is "\r" then
                _dtp_fail("a basic string cannot contain a newline")
            else if _dtp_is_forbidden_control(bs_character) then
                _dtp_fail("a basic string cannot contain a raw control character")
            else
                set bs_size to bs_size + _dtp_char_size_at(_dtp_pos)
                if bs_size is greater than limit then
                    _dtp_fail(limit_reason)
                end
                append("bs_parts", bs_character)
                _dtp_advance(1)
            end
        end
        give back text.join(bs_parts, "")
    end

    to _dtp_parse_literal_string(limit, limit_reason)
        _dtp_advance(1)
        set ls_parts to []
        set ls_size to 0
        set ls_running to yes
        while ls_running is yes
            set ls_character to _dtp_peek()
            if ls_character is "" then
                _dtp_fail("unterminated literal string")
            end
            if ls_character is "'" then
                _dtp_advance(1)
                set ls_running to no
            else if ls_character is "\n" or ls_character is "\r" then
                _dtp_fail("a literal string cannot contain a newline")
            else if _dtp_is_forbidden_control(ls_character) then
                _dtp_fail("a literal string cannot contain a raw control character")
            else
                set ls_size to ls_size + _dtp_char_size_at(_dtp_pos)
                if ls_size is greater than limit then
                    _dtp_fail(limit_reason)
                end
                append("ls_parts", ls_character)
                _dtp_advance(1)
            end
        end
        give back text.join(ls_parts, "")
    end

    to _dtp_try_line_continuation()
        set lc_look to _dtp_pos
        while lc_look is less than _dtp_total
            set lc_character to _dtp_char_at(lc_look)
            if lc_character is " " or lc_character is "\t" then
                set lc_look to lc_look + 1
            else
                break
            end
        end
        if lc_look is greater than or equal to _dtp_total then
            give back no
        end
        set lc_character to _dtp_char_at(lc_look)
        if lc_character is not "\n" and lc_character is not "\r" then
            give back no
        end
        set _dtp_pos to lc_look
        _dtp_consume_newline()
        set lc_running to yes
        while lc_running is yes
            set lc_character to _dtp_peek()
            if lc_character is " " or lc_character is "\t" or lc_character is "\n" then
                _dtp_advance(1)
            else if lc_character is "\r" then
                if _dtp_peek_at(1) is not "\n" then
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                _dtp_advance(2)
            else
                set lc_running to no
            end
        end
        give back yes
    end

    to _dtp_parse_multiline_basic()
        _dtp_advance(3)
        if _dtp_peek() is "\r" then
            _dtp_consume_newline()
        else if _dtp_peek() is "\n" then
            _dtp_consume_newline()
        end
        set mb_parts to []
        set mb_size to 0
        set mb_running to yes
        while mb_running is yes
            set mb_character to _dtp_peek()
            if mb_character is "" then
                _dtp_fail("unterminated multiline basic string")
            end
            if mb_character is "\"" then
                set mb_count to 0
                while _dtp_peek_at(mb_count) is "\""
                    set mb_count to mb_count + 1
                end
                if mb_count is greater than 5 then
                    _dtp_fail("a multiline basic string cannot contain more than two quotes before its closing delimiter")
                end
                if mb_count is greater than or equal to 3 then
                    set mb_extra to mb_count - 3
                    set mb_quote_index to 0
                    while mb_quote_index is less than mb_extra
                        set mb_size to mb_size + 1
                        if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                            _dtp_fail("TOML string exceeds maximum supported length")
                        end
                        append("mb_parts", "\"")
                        set mb_quote_index to mb_quote_index + 1
                    end
                    _dtp_advance(mb_count)
                    set mb_running to no
                else
                    set mb_quote_index to 0
                    while mb_quote_index is less than mb_count
                        set mb_size to mb_size + 1
                        if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                            _dtp_fail("TOML string exceeds maximum supported length")
                        end
                        append("mb_parts", "\"")
                        set mb_quote_index to mb_quote_index + 1
                    end
                    _dtp_advance(mb_count)
                end
            else if mb_character is "\\" then
                _dtp_advance(1)
                if _dtp_try_line_continuation() is no then
                    set mb_escaped to _dtp_parse_escape()
                    set mb_size to mb_size + _dtp_byte_len(mb_escaped)
                    if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                        _dtp_fail("TOML string exceeds maximum supported length")
                    end
                    append("mb_parts", mb_escaped)
                end
            else if mb_character is "\r" then
                if _dtp_peek_at(1) is not "\n" then
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                set mb_size to mb_size + 1
                if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                append("mb_parts", "\n")
                _dtp_advance(2)
            else if mb_character is "\n" then
                set mb_size to mb_size + 1
                if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                append("mb_parts", "\n")
                _dtp_advance(1)
            else if _dtp_is_forbidden_control(mb_character) then
                _dtp_fail("a multiline basic string cannot contain a raw control character")
            else
                set mb_size to mb_size + _dtp_char_size_at(_dtp_pos)
                if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                append("mb_parts", mb_character)
                _dtp_advance(1)
            end
        end
        give back text.join(mb_parts, "")
    end

    to _dtp_parse_multiline_literal()
        _dtp_advance(3)
        if _dtp_peek() is "\r" then
            _dtp_consume_newline()
        else if _dtp_peek() is "\n" then
            _dtp_consume_newline()
        end
        set ml_parts to []
        set ml_size to 0
        set ml_running to yes
        while ml_running is yes
            set ml_character to _dtp_peek()
            if ml_character is "" then
                _dtp_fail("unterminated multiline literal string")
            end
            if ml_character is "'" then
                set ml_count to 0
                while _dtp_peek_at(ml_count) is "'"
                    set ml_count to ml_count + 1
                end
                if ml_count is greater than 5 then
                    _dtp_fail("a multiline literal string cannot contain more than two quotes before its closing delimiter")
                end
                if ml_count is greater than or equal to 3 then
                    set ml_extra to ml_count - 3
                    set ml_quote_index to 0
                    while ml_quote_index is less than ml_extra
                        set ml_size to ml_size + 1
                        if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                            _dtp_fail("TOML string exceeds maximum supported length")
                        end
                        append("ml_parts", "'")
                        set ml_quote_index to ml_quote_index + 1
                    end
                    _dtp_advance(ml_count)
                    set ml_running to no
                else
                    set ml_quote_index to 0
                    while ml_quote_index is less than ml_count
                        set ml_size to ml_size + 1
                        if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                            _dtp_fail("TOML string exceeds maximum supported length")
                        end
                        append("ml_parts", "'")
                        set ml_quote_index to ml_quote_index + 1
                    end
                    _dtp_advance(ml_count)
                end
            else if ml_character is "\r" then
                if _dtp_peek_at(1) is not "\n" then
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                set ml_size to ml_size + 1
                if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                append("ml_parts", "\n")
                _dtp_advance(2)
            else if ml_character is "\n" then
                set ml_size to ml_size + 1
                if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                append("ml_parts", "\n")
                _dtp_advance(1)
            else if _dtp_is_forbidden_control(ml_character) then
                _dtp_fail("a multiline literal string cannot contain a raw control character")
            else
                set ml_size to ml_size + _dtp_char_size_at(_dtp_pos)
                if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                append("ml_parts", ml_character)
                _dtp_advance(1)
            end
        end
        give back text.join(ml_parts, "")
    end

    to _dtp_check_key_size(key)
        if _dtp_byte_len(key) is greater than DTP_MAX_KEY_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        give back key
    end

    to _dtp_parse_key()
        set pk_character to _dtp_peek()
        if pk_character is "\"" then
            if _dtp_starts_with_text("\"\"\"") then
                _dtp_fail("a key cannot be a multiline string")
            end
            give back _dtp_check_key_size(_dtp_parse_basic_string(DTP_MAX_KEY_LENGTH, "TOML key exceeds maximum supported length"))
        end
        if pk_character is "'" then
            if _dtp_starts_with_text("'''") then
                _dtp_fail("a key cannot be a multiline string")
            end
            give back _dtp_check_key_size(_dtp_parse_literal_string(DTP_MAX_KEY_LENGTH, "TOML key exceeds maximum supported length"))
        end
        set pk_parts to []
        set pk_running to yes
        while pk_running is yes
            set pk_character to _dtp_peek()
            if _dtp_is_bare_char(pk_character) then
                if length(pk_parts) is greater than or equal to DTP_MAX_KEY_LENGTH then
                    _dtp_fail("TOML key exceeds maximum supported length")
                end
                append("pk_parts", pk_character)
                _dtp_advance(1)
            else
                set pk_running to no
            end
        end
        if length(pk_parts) is 0 then
            _dtp_fail("expected a TOML key")
        end
        give back _dtp_check_key_size(text.join(pk_parts, ""))
    end

    to _dtp_parse_key_path()
        set kp_path to []
        set kp_running to yes
        while kp_running is yes
            _dtp_skip_spaces()
            set kp_key to _dtp_parse_key()
            append("kp_path", kp_key)
            _dtp_skip_spaces()
            if _dtp_peek() is "." then
                _dtp_advance(1)
            else
                set kp_running to no
            end
            if length(kp_path) is greater than DTP_MAX_DEPTH then
                _dtp_fail("maximum TOML nesting depth exceeded")
            end
        end
        give back kp_path
    end

    to _dtp_valid_underscores(token)
        set vu_text to token
        if starts_with(vu_text, "+") or starts_with(vu_text, "-") then
            set vu_text to text.slice(vu_text, 1, length(vu_text) - 1)
        end
        set vu_lower to lowercase(vu_text)
        set vu_allowed to "0123456789"
        if starts_with(vu_lower, "0x") then
            set vu_allowed to "0123456789abcdefABCDEF"
        else if starts_with(vu_lower, "0o") then
            set vu_allowed to "01234567"
        else if starts_with(vu_lower, "0b") then
            set vu_allowed to "01"
        end
        set vu_index to 0
        while vu_index is less than length(vu_text)
            if text.slice(vu_text, vu_index, 1) is "_" then
                if vu_index is 0 then
                    give back no
                end
                if vu_index is length(vu_text) - 1 then
                    give back no
                end
                set vu_previous to text.slice(vu_text, vu_index - 1, 1)
                set vu_next to text.slice(vu_text, vu_index + 1, 1)
                if text.index_of(vu_allowed, vu_previous) is nothing then
                    give back no
                end
                if text.index_of(vu_allowed, vu_next) is nothing then
                    give back no
                end
            end
            set vu_index to vu_index + 1
        end
        give back yes
    end

    to _dtp_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        set fn_result to no
        try
            if value - value is 0 then
                set fn_result to yes
            end
        catch problem
            set fn_result to no
        end
        give back fn_result
    end

    to _dtp_decimal_digits_exceed(digits, limit)
        set dd_clean to digits
        set dd_start to 0
        set dd_total to length(dd_clean)
        set dd_scanning to yes
        while dd_scanning is yes
            if dd_start is greater than or equal to dd_total - 1 then
                set dd_scanning to no
            else if text.slice(dd_clean, dd_start, 1) is "0" then
                set dd_start to dd_start + 1
            else
                set dd_scanning to no
            end
        end
        if dd_start is greater than 0 then
            set dd_clean to text.slice(dd_clean, dd_start, dd_total - dd_start)
        end
        if length(dd_clean) is greater than length(limit) then
            give back yes
        end
        if length(dd_clean) is less than length(limit) then
            give back no
        end
        set dd_index to 0
        while dd_index is less than length(dd_clean)
            set dd_left to text.index_of("0123456789", text.slice(dd_clean, dd_index, 1))
            set dd_right to text.index_of("0123456789", text.slice(limit, dd_index, 1))
            if dd_left is greater than dd_right then
                give back yes
            end
            if dd_left is less than dd_right then
                give back no
            end
            set dd_index to dd_index + 1
        end
        give back no
    end

    to _dtp_based_bits(digits, base)
        set bb_bit_parts to []
        set bb_per_digit to 1
        if base is 16 then
            set bb_per_digit to 4
        else if base is 8 then
            set bb_per_digit to 3
        end
        set bb_index to 0
        while bb_index is less than length(digits)
            set bb_char to lowercase(text.slice(digits, bb_index, 1))
            set bb_value to text.index_of(DTP_HEX_CHARS, bb_char)
            set bb_chars to []
            set bb_count to 0
            set bb_remainder to bb_value
            while bb_count is less than bb_per_digit
                append("bb_chars", to_text(bb_remainder % 2))
                set bb_remainder to floor(bb_remainder / 2)
                set bb_count to bb_count + 1
            end
            set bb_bit to bb_per_digit - 1
            while bb_bit is greater than or equal to 0
                append("bb_bit_parts", bb_chars[bb_bit])
                set bb_bit to bb_bit - 1
            end
            set bb_index to bb_index + 1
        end
        set bb_bits to text.join(bb_bit_parts, "")
        set bb_start to 0
        set bb_total to length(bb_bits)
        set bb_scanning to yes
        while bb_scanning is yes
            if bb_start is greater than or equal to bb_total then
                set bb_scanning to no
            else if text.slice(bb_bits, bb_start, 1) is "0" then
                set bb_start to bb_start + 1
            else
                set bb_scanning to no
            end
        end
        if bb_start is greater than or equal to bb_total then
            set bb_bits to ""
        else
            if bb_start is greater than 0 then
                set bb_bits to text.slice(bb_bits, bb_start, bb_total - bb_start)
            end
        end
        give back bb_bits
    end

    to _dtp_integer_out_of_range(digits, base, negative)
        if base is 10 then
            if negative is yes then
                give back _dtp_decimal_digits_exceed(digits, "9223372036854775808")
            end
            give back _dtp_decimal_digits_exceed(digits, "9223372036854775807")
        end
        set or_clean to digits
        set or_start to 0
        set or_total to length(or_clean)
        set or_scanning to yes
        while or_scanning is yes
            if or_start is greater than or equal to or_total - 1 then
                set or_scanning to no
            else if text.slice(or_clean, or_start, 1) is "0" then
                set or_start to or_start + 1
            else
                set or_scanning to no
            end
        end
        if or_start is greater than 0 then
            set or_clean to text.slice(or_clean, or_start, or_total - or_start)
        end
        if base is 16 and length(or_clean) is greater than 16 then
            give back yes
        end
        if base is 8 and length(or_clean) is greater than 21 then
            give back yes
        end
        if base is 2 and length(or_clean) is greater than 63 then
            give back yes
        end
        set or_bits to _dtp_based_bits(or_clean, base)
        if negative is yes then
            if length(or_bits) is greater than 64 then
                give back yes
            end
            if length(or_bits) is 64 then
                set or_index to 1
                while or_index is less than 64
                    if text.slice(or_bits, or_index, 1) is not "0" then
                        give back yes
                    end
                    set or_index to or_index + 1
                end
            end
            give back no
        end
        if length(or_bits) is greater than 63 then
            give back yes
        end
        give back no
    end

    to _dtp_parse_based_integer(digits, base)
        if digits is "" then
            _dtp_fail("a based integer needs at least one digit")
        end
        set bi_index to 0
        while bi_index is less than length(digits)
            set bi_character to lowercase(text.slice(digits, bi_index, 1))
            set bi_digit to text.index_of(DTP_HEX_CHARS, bi_character)
            if bi_digit is nothing then
                _dtp_fail("invalid digit in a based integer")
            end
            if bi_digit is greater than or equal to base then
                _dtp_fail("digit is too large for the integer base")
            end
            set bi_index to bi_index + 1
        end
        if _dtp_integer_out_of_range(digits, base, no) then
            _dtp_fail("integer is out of range")
        end
        set bi_clean to digits
        set bi_start to 0
        while bi_start is less than length(digits) - 1 and text.slice(digits, bi_start, 1) is "0"
            set bi_start to bi_start + 1
        end
        if bi_start is greater than 0 then
            set bi_clean to text.slice(digits, bi_start, length(digits) - bi_start)
        end
        set bi_exact to decimal.from_text("0")
        set bi_base_dec to decimal.from_text(to_text(base))
        set bi_index to 0
        while bi_index is less than length(bi_clean)
            set bi_character to lowercase(text.slice(bi_clean, bi_index, 1))
            set bi_digit to text.index_of(DTP_HEX_CHARS, bi_character)
            set bi_exact to bi_exact * bi_base_dec + decimal.from_text(to_text(bi_digit))
            set bi_index to bi_index + 1
        end
        set bi_text to might fail decimal.to_text(bi_exact)
        if bi_text is nothing then
            _dtp_fail("integer is out of range")
        end
        set bi_value to might fail to_number(bi_text)
        if bi_value is nothing or not _dtp_is_finite_number(bi_value) then
            _dtp_fail("integer is out of range")
        end
        give back bi_value
    end

    to _dtp_all_digits(value)
        if value is "" then
            give back no
        end
        set ad_index to 0
        while ad_index is less than length(value)
            if not _dtp_is_digit(text.slice(value, ad_index, 1)) then
                give back no
            end
            set ad_index to ad_index + 1
        end
        give back yes
    end

    to _dtp_valid_float(value)
        set vf_before_dot to 0
        set vf_after_dot to 0
        set vf_exponent_digits to 0
        set vf_in_fraction to no
        set vf_in_exponent to no
        set vf_sign_seen to no
        set vf_exponent_seen to no
        set vf_index to 0
        while vf_index is less than length(value)
            set vf_character to text.slice(value, vf_index, 1)
            if _dtp_is_digit(vf_character) then
                if vf_in_exponent then
                    set vf_exponent_digits to vf_exponent_digits + 1
                else if vf_in_fraction then
                    set vf_after_dot to vf_after_dot + 1
                else
                    set vf_before_dot to vf_before_dot + 1
                end
            else if vf_character is "." then
                if vf_in_exponent or vf_in_fraction then
                    give back no
                end
                if vf_before_dot is 0 then
                    give back no
                end
                set vf_in_fraction to yes
            else if lowercase(vf_character) is "e" then
                if vf_in_exponent then
                    give back no
                end
                if vf_before_dot is 0 then
                    give back no
                end
                if vf_in_fraction and vf_after_dot is 0 then
                    give back no
                end
                set vf_in_exponent to yes
                set vf_exponent_seen to yes
            else if vf_character is "+" or vf_character is "-" then
                if not vf_in_exponent then
                    give back no
                end
                if vf_sign_seen or vf_exponent_digits is greater than 0 then
                    give back no
                end
                set vf_sign_seen to yes
            else
                give back no
            end
            set vf_index to vf_index + 1
        end
        if vf_before_dot is 0 then
            give back no
        end
        if vf_in_fraction and vf_after_dot is 0 then
            give back no
        end
        if vf_exponent_seen and vf_exponent_digits is 0 then
            give back no
        end
        if not vf_exponent_seen and not vf_in_fraction then
            give back no
        end
        give back yes
    end

    to _dtp_is_leap_year(year)
        if year % 4 is not 0 then
            give back no
        end
        if year % 100 is not 0 then
            give back yes
        end
        if year % 400 is 0 then
            give back yes
        end
        give back no
    end

    to _dtp_days_in_month(year, month)
        if month is 2 then
            if _dtp_is_leap_year(year) then
                give back 29
            end
            give back 28
        end
        if month is 4 or month is 6 or month is 9 or month is 11 then
            give back 30
        end
        give back 31
    end

    to _dtp_valid_date(value)
        if length(value) is not 10 then
            give back no
        end
        if text.slice(value, 4, 1) is not "-" or text.slice(value, 7, 1) is not "-" then
            give back no
        end
        set vd_index to 0
        while vd_index is less than 10
            if vd_index is not 4 and vd_index is not 7 then
                if not _dtp_is_digit(text.slice(value, vd_index, 1)) then
                    give back no
                end
            end
            set vd_index to vd_index + 1
        end
        set vd_year to to_number(text.slice(value, 0, 4))
        set vd_month to to_number(text.slice(value, 5, 2))
        set vd_day to to_number(text.slice(value, 8, 2))
        if vd_year is less than 1 then
            give back no
        end
        if vd_month is less than 1 or vd_month is greater than 12 then
            give back no
        end
        if vd_day is less than 1 then
            give back no
        end
        if vd_day is greater than _dtp_days_in_month(vd_year, vd_month) then
            give back no
        end
        give back yes
    end

    to _dtp_valid_time(value)
        if length(value) is less than 8 then
            give back no
        end
        if text.slice(value, 2, 1) is not ":" or text.slice(value, 5, 1) is not ":" then
            give back no
        end
        if not _dtp_is_digit(text.slice(value, 0, 1)) or not _dtp_is_digit(text.slice(value, 1, 1)) then
            give back no
        end
        if not _dtp_is_digit(text.slice(value, 3, 1)) or not _dtp_is_digit(text.slice(value, 4, 1)) then
            give back no
        end
        if not _dtp_is_digit(text.slice(value, 6, 1)) or not _dtp_is_digit(text.slice(value, 7, 1)) then
            give back no
        end
        set vt_hour to to_number(text.slice(value, 0, 2))
        set vt_minute to to_number(text.slice(value, 3, 2))
        set vt_second to to_number(text.slice(value, 6, 2))
        if vt_hour is greater than 23 then
            give back no
        end
        if vt_minute is greater than 59 then
            give back no
        end
        if vt_second is greater than 60 then
            give back no
        end
        if vt_second is 60 and not (vt_hour is 23 and vt_minute is 59) then
            give back no
        end
        if length(value) is greater than 8 then
            if text.slice(value, 8, 1) is not "." then
                give back no
            end
            if length(value) is 9 then
                give back no
            end
            set vt_index to 9
            while vt_index is less than length(value)
                if not _dtp_is_digit(text.slice(value, vt_index, 1)) then
                    give back no
                end
                set vt_index to vt_index + 1
            end
        end
        give back yes
    end

    to _dtp_valid_offset(value)
        if value is "Z" or value is "z" then
            give back yes
        end
        if length(value) is not 6 then
            give back no
        end
        set vo_sign to text.slice(value, 0, 1)
        if vo_sign is not "+" and vo_sign is not "-" then
            give back no
        end
        if text.slice(value, 3, 1) is not ":" then
            give back no
        end
        if not _dtp_is_digit(text.slice(value, 1, 1)) or not _dtp_is_digit(text.slice(value, 2, 1)) then
            give back no
        end
        if not _dtp_is_digit(text.slice(value, 4, 1)) or not _dtp_is_digit(text.slice(value, 5, 1)) then
            give back no
        end
        set vo_hour to to_number(text.slice(value, 1, 2))
        set vo_minute to to_number(text.slice(value, 4, 2))
        if vo_hour is greater than 23 then
            give back no
        end
        if vo_minute is greater than 59 then
            give back no
        end
        give back yes
    end

    to _dtp_valid_datetime(value)
        set vdt_separator to nothing
        set vdt_index to 0
        while vdt_index is less than length(value) and vdt_index is less than 11
            set vdt_character to text.slice(value, vdt_index, 1)
            if vdt_character is "T" or vdt_character is "t" or vdt_character is " " then
                set vdt_separator to vdt_index
                set vdt_index to length(value)
            else
                set vdt_index to vdt_index + 1
            end
        end
        if vdt_separator is nothing then
            if _dtp_valid_date(value) then
                give back yes
            end
            if _dtp_valid_time(value) then
                give back yes
            end
            give back no
        end
        set vdt_date to text.slice(value, 0, vdt_separator)
        set vdt_time to text.slice(value, vdt_separator + 1, length(value) - vdt_separator - 1)
        if not _dtp_valid_date(vdt_date) then
            give back no
        end
        set vdt_local to vdt_time
        set vdt_offset to nothing
        if length(vdt_time) is greater than 0 and ends_with(vdt_time, "Z") then
            set vdt_offset to "Z"
            set vdt_local to text.slice(vdt_time, 0, length(vdt_time) - 1)
        else if length(vdt_time) is greater than 0 and ends_with(vdt_time, "z") then
            set vdt_offset to "z"
            set vdt_local to text.slice(vdt_time, 0, length(vdt_time) - 1)
        else
            set vdt_scan to 8
            while vdt_scan is less than length(vdt_time)
                set vdt_character to text.slice(vdt_time, vdt_scan, 1)
                if vdt_character is "+" or vdt_character is "-" then
                    set vdt_offset to text.slice(vdt_time, vdt_scan, length(vdt_time) - vdt_scan)
                    set vdt_local to text.slice(vdt_time, 0, vdt_scan)
                    set vdt_scan to length(vdt_time)
                else
                    set vdt_scan to vdt_scan + 1
                end
            end
        end
        if not _dtp_valid_time(vdt_local) then
            give back no
        end
        if vdt_offset is not nothing then
            if not _dtp_valid_offset(vdt_offset) then
                give back no
            end
        end
        give back yes
    end

    to _dtp_long_number_guard(token)
        if length(token) is less than or equal to DTP_MAX_FLOAT_LENGTH then
            give back nothing
        end
        set lg_lower to lowercase(token)
        set lg_start to text.slice(lg_lower, 0, 1)
        set lg_numeric to no
        if text.index_of("0123456789", lg_start) is not nothing then
            set lg_numeric to yes
        else if length(lg_lower) is greater than 1 and (lg_start is "+" or lg_start is "-") then
            if text.index_of("0123456789", text.slice(lg_lower, 1, 1)) is not nothing then
                set lg_numeric to yes
            end
        end
        if lg_numeric is no then
            give back nothing
        end
        set lg_rest to lg_lower
        for each lg_char in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f", "x", "o", "+", "-", "_", "."]
            set lg_rest to text.replace(lg_rest, lg_char, "")
        end
        if lg_rest is not "" then
            give back nothing
        end
        set lg_body to lg_lower
        if starts_with(lg_body, "+") or starts_with(lg_body, "-") then
            set lg_body to text.slice(lg_body, 1, length(lg_body) - 1)
        end
        if starts_with(lg_body, "0x") or starts_with(lg_body, "0o") or starts_with(lg_body, "0b") then
            set lg_limit to 16
            if starts_with(lg_body, "0o") then
                set lg_limit to 21
            else if starts_with(lg_body, "0b") then
                set lg_limit to 63
            end
            set lg_digits to text.replace(text.slice(lg_body, 2, length(lg_body) - 2), "_", "")
            if text.replace(lg_digits, "0", "") is "" or length(lg_digits) <= lg_limit then
                give back nothing
            end
            set lg_trim to length(lg_digits) - lg_limit
            set lg_index to 0
            while lg_index < lg_trim
                if text.slice(lg_digits, lg_index, 1) is not "0" then
                    _dtp_fail("integer is out of range")
                end
                set lg_index to lg_index + 1
            end
            give back nothing
        end
        if text.index_of(lg_body, ".") is not nothing or text.index_of(lg_body, "e") is not nothing then
            _dtp_fail("float is out of range")
        end
        _dtp_fail("integer is out of range")
        give back nothing
    end

    to _dtp_parse_number(token)
        _dtp_long_number_guard(token)
        if not _dtp_valid_underscores(token) then
            _dtp_fail("invalid underscore placement in a number")
        end
        set pn_text to text.replace(token, "_", "")
        set pn_sign to 1
        set pn_signed to no
        if starts_with(pn_text, "+") then
            set pn_signed to yes
            set pn_text to text.slice(pn_text, 1, length(pn_text) - 1)
        else if starts_with(pn_text, "-") then
            set pn_signed to yes
            set pn_sign to -1
            set pn_text to text.slice(pn_text, 1, length(pn_text) - 1)
        end
        if pn_text is "" then
            _dtp_fail("a number needs digits")
        end
        if starts_with(pn_text, "0x") or starts_with(pn_text, "0o") or starts_with(pn_text, "0b") then
            if pn_signed then
                _dtp_fail("a based integer cannot have a sign")
            end
        end
        if starts_with(pn_text, "0x") then
            give back _dtp_wrap("integer", _dtp_parse_based_integer(text.slice(pn_text, 2, length(pn_text) - 2), 16), pn_text)
        end
        if starts_with(pn_text, "0o") then
            give back _dtp_wrap("integer", _dtp_parse_based_integer(text.slice(pn_text, 2, length(pn_text) - 2), 8), pn_text)
        end
        if starts_with(pn_text, "0b") then
            give back _dtp_wrap("integer", _dtp_parse_based_integer(text.slice(pn_text, 2, length(pn_text) - 2), 2), pn_text)
        end
        if _dtp_all_digits(pn_text) then
            if length(pn_text) is greater than 1 and starts_with(pn_text, "0") then
                _dtp_fail("decimal integers cannot have leading zeros")
            end
            if pn_sign is -1 then
                if _dtp_integer_out_of_range(pn_text, 10, yes) then
                    _dtp_fail("integer is out of range")
                end
            else
                if _dtp_integer_out_of_range(pn_text, 10, no) then
                    _dtp_fail("integer is out of range")
                end
            end
            set pn_raw to pn_text
            if pn_sign is -1 then
                set pn_raw to "-" + pn_text
            end
            set pn_integer to might fail to_number(pn_text)
            if pn_integer is nothing or not _dtp_is_finite_number(pn_integer) then
                _dtp_fail("integer is out of range")
            end
            set pn_integer_value to nothing
            try
                set pn_integer_value to pn_sign * pn_integer
            catch problem
                set pn_integer_value to nothing
            end
            if pn_integer_value is nothing or not _dtp_is_finite_number(pn_integer_value) then
                _dtp_fail("integer is out of range")
            end
            give back _dtp_wrap("integer", pn_integer_value, pn_raw)
        end
        if _dtp_valid_float(pn_text) then
            if length(pn_text) is greater than DTP_MAX_FLOAT_LENGTH then
                _dtp_fail("float is out of range")
            end
            if starts_with(pn_text, "0") and length(pn_text) is greater than 1 then
                if _dtp_is_digit(text.slice(pn_text, 1, 1)) then
                    _dtp_fail("floats cannot have leading zeros")
                end
            end
            set pn_parsed to might fail to_number(pn_text)
            if pn_parsed is nothing or not _dtp_is_finite_number(pn_parsed) then
                _dtp_fail("float is out of range")
            end
            set pn_raw to pn_text
            if pn_sign is -1 then
                set pn_raw to "-" + pn_text
            end
            give back _dtp_wrap("float", pn_sign * pn_parsed, pn_raw)
        end
        _dtp_fail("invalid TOML number or date '" + _dtp_excerpt(token) + "'")
        give back nothing
    end

    to _dtp_parse_scalar_token(token)
        if token is "true" then
            give back yes
        end
        if token is "false" then
            give back no
        end
        if token is "inf" or token is "+inf" then
            give back _dtp_wrap("special_float", "inf", token)
        end
        if token is "-inf" then
            give back _dtp_wrap("special_float", "-inf", "-inf")
        end
        if token is "nan" or token is "+nan" or token is "-nan" then
            give back _dtp_wrap("special_float", "nan", token)
        end
        if _dtp_valid_datetime(token) then
            give back _dtp_wrap("datetime", token, token)
        end
        give back _dtp_parse_number(token)
    end

    to _dtp_skip_collection_space()
        set cs_running to yes
        while cs_running is yes
            set cs_character to _dtp_peek()
            if cs_character is " " or cs_character is "\t" or cs_character is "\n" then
                _dtp_advance(1)
            else if cs_character is "\r" then
                if _dtp_peek_at(1) is not "\n" then
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                _dtp_advance(2)
            else if cs_character is "#" then
                _dtp_skip_comment()
            else
                set cs_running to no
            end
        end
    end

    to _dtp_scan_bare_token()
        set sb_parts to []
        set sb_size to 0
        set sb_running to yes
        while sb_running is yes
            set sb_character to _dtp_peek()
            if sb_character is "" or sb_character is "," or sb_character is "]" or sb_character is "}" or sb_character is "#" or sb_character is "\n" or sb_character is "\r" or _dtp_is_forbidden_control(sb_character) then
                set sb_running to no
            else
                set sb_size to sb_size + _dtp_char_size_at(_dtp_pos)
                if sb_size is greater than DTP_MAX_TOKEN_LENGTH then
                    _dtp_fail("TOML value token exceeds maximum supported length")
                end
                append("sb_parts", sb_character)
                _dtp_advance(1)
            end
        end
        give back trim(text.join(sb_parts, ""))
    end

    to _dtp_drop_last(items)
        set drop_result to []
        set drop_index to 0
        while drop_index is less than length(items) - 1
            append("drop_result", items[drop_index])
            set drop_index to drop_index + 1
        end
        give back drop_result
    end

    to _dtp_set_last(items, value)
        set sl_result to []
        set sl_index to 0
        while sl_index is less than length(items)
            if sl_index is length(items) - 1 then
                append("sl_result", value)
            else
                append("sl_result", items[sl_index])
            end
            set sl_index to sl_index + 1
        end
        give back sl_result
    end

    to _dtp_stack_top(stack)
        set st_popped to collections.pop_right(stack)
        give back {value: st_popped.value, stack: collections.push_right(st_popped.deque, st_popped.value)}
    end

    to _dtp_stack_replace_top(stack, value)
        set sr_popped to collections.pop_right(stack)
        give back collections.push_right(sr_popped.deque, value)
    end

    to _dtp_materialize_items(item_head, item_count)
        set mi_reversed to []
        set mi_node to item_head
        while mi_node is not nothing
            append("mi_reversed", mi_node.value)
            set mi_node to mi_node.next
        end
        set mi_items to []
        set mi_index to length(mi_reversed) - 1
        while mi_index is greater than or equal to 0
            append("mi_items", mi_reversed[mi_index])
            set mi_index to mi_index - 1
        end
        give back mi_items
    end

    to _dtp_parse_value(start_depth)
        _dtp_skip_spaces()
        set vp_stack to collections.deque()
        set vp_result to nothing
        set vp_done to no
        set vp_mode to "value"
        while vp_done is no
            set vp_has_value to no
            set vp_value to nothing
            set vp_has_parent to no
            if vp_mode is "value" then
                if length(vp_stack) is greater than 0 then
                    set vp_has_parent to yes
                    set vp_top_result to _dtp_stack_top(vp_stack)
                    set vp_top to vp_top_result.value
                    set vp_stack to vp_top_result.stack
                    if vp_top.kind is "array" then
                        _dtp_skip_collection_space()
                        if _dtp_peek() is "]" then
                            _dtp_advance(1)
                            set vp_popped to collections.pop_right(vp_stack)
                            set vp_stack to vp_popped.deque
                            set vp_has_value to yes
                            set vp_value to _dtp_materialize_items(vp_top.item_head, vp_top.item_count)
                        end
                    else
                        _dtp_skip_spaces()
                    end
                else
                    _dtp_skip_spaces()
                end
                if vp_has_value is no then
                    set vp_character to _dtp_peek()
                    if vp_character is "" then
                        _dtp_fail("expected a TOML value")
                    end
                    if vp_character is "[" then
                        if length(vp_stack) is greater than or equal to DTP_MAX_DEPTH then
                            _dtp_fail("maximum TOML nesting depth exceeded")
                        end
                        if vp_has_parent is yes then
                            if vp_top.kind is "inline" then
                                set vp_container_depth to vp_top.depth + length(vp_top.path)
                            else
                                set vp_container_depth to vp_top.depth + 1
                            end
                        else
                            set vp_container_depth to start_depth
                        end
                        if vp_container_depth is greater than DTP_MAX_DEPTH then
                            _dtp_fail("maximum TOML nesting depth exceeded")
                        end
                        _dtp_advance(1)
                        set vp_stack to collections.push_right(vp_stack, {kind: "array", item_head: nothing, item_count: 0, table: _dtp_new_builder(), path: [], depth: vp_container_depth})
                    else if vp_character is "{" then
                        if length(vp_stack) is greater than or equal to DTP_MAX_DEPTH then
                            _dtp_fail("maximum TOML nesting depth exceeded")
                        end
                        if vp_has_parent is yes then
                            if vp_top.kind is "inline" then
                                set vp_container_depth to vp_top.depth + length(vp_top.path)
                            else
                                set vp_container_depth to vp_top.depth + 1
                            end
                        else
                            set vp_container_depth to start_depth
                        end
                        if vp_container_depth is greater than DTP_MAX_DEPTH then
                            _dtp_fail("maximum TOML nesting depth exceeded")
                        end
                        _dtp_advance(1)
                        set vp_stack to collections.push_right(vp_stack, {kind: "inline", items: [], table: _dtp_new_builder(), path: [], depth: vp_container_depth, immutable: _dtp_new_set()})
                        set vp_mode to "inline_key"
                    else if vp_character is "\"" then
                        if _dtp_starts_with_text("\"\"\"") then
                            set vp_value to _dtp_parse_multiline_basic()
                        else
                            set vp_value to _dtp_parse_basic_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length")
                        end
                        set vp_has_value to yes
                    else if vp_character is "'" then
                        if _dtp_starts_with_text("'''") then
                            set vp_value to _dtp_parse_multiline_literal()
                        else
                            set vp_value to _dtp_parse_literal_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length")
                        end
                        set vp_has_value to yes
                    else
                        set vp_token to _dtp_scan_bare_token()
                        if vp_token is "" then
                            _dtp_fail("expected a TOML value")
                        end
                        set vp_value to _dtp_parse_scalar_token(vp_token)
                        set vp_has_value to yes
                    end
                end
            else if vp_mode is "inline_key" or vp_mode is "inline_key_after_comma" then
                _dtp_skip_spaces()
                if _dtp_at_end() then
                    _dtp_fail("unterminated inline table")
                end
                set vp_top_result to _dtp_stack_top(vp_stack)
                set vp_top to vp_top_result.value
                set vp_stack to vp_top_result.stack
                if _dtp_peek() is "}" then
                    if vp_mode is "inline_key_after_comma" then
                        _dtp_fail("an inline table cannot end with a comma")
                    end
                    _dtp_advance(1)
                    set vp_popped to collections.pop_right(vp_stack)
                    set vp_stack to vp_popped.deque
                    set vp_has_value to yes
                    set vp_value to vp_top.table
                else
                    set vp_key_path to _dtp_parse_key_path()
                    if vp_top.depth + length(vp_key_path) is greater than DTP_MAX_DEPTH then
                        _dtp_fail("maximum TOML nesting depth exceeded")
                    end
                    _dtp_skip_spaces()
                    if _dtp_peek() is not "=" then
                        _dtp_fail("expected '=' in an inline table")
                    end
                    _dtp_advance(1)
                    _dtp_skip_spaces()
                    set vp_top.path to vp_key_path
                    set vp_stack to _dtp_stack_replace_top(vp_stack, vp_top)
                    set vp_mode to "value"
                end
            else if vp_mode is "after_array_value" then
                _dtp_skip_collection_space()
                if _dtp_at_end() then
                    _dtp_fail("unterminated array")
                end
                if _dtp_peek() is "," then
                    _dtp_advance(1)
                    set vp_mode to "value"
                else if _dtp_peek() is "]" then
                    _dtp_advance(1)
                    set vp_popped to collections.pop_right(vp_stack)
                    set vp_top to vp_popped.value
                    set vp_stack to vp_popped.deque
                    set vp_has_value to yes
                    set vp_value to _dtp_materialize_items(vp_top.item_head, vp_top.item_count)
                else
                    _dtp_fail("expected ',' or ']' in an array")
                end
            else if vp_mode is "after_inline_value" then
                _dtp_skip_spaces()
                if _dtp_at_end() then
                    _dtp_fail("unterminated inline table")
                end
                if _dtp_peek() is "," then
                    _dtp_advance(1)
                    set vp_mode to "inline_key_after_comma"
                else if _dtp_peek() is "}" then
                    _dtp_advance(1)
                    set vp_popped to collections.pop_right(vp_stack)
                    set vp_top to vp_popped.value
                    set vp_stack to vp_popped.deque
                    set vp_has_value to yes
                    set vp_value to vp_top.table
                else
                    _dtp_fail("expected ',' or '}' in an inline table")
                end
            end
            if vp_has_value is yes then
                if length(vp_stack) is 0 then
                    set vp_result to vp_value
                    set vp_done to yes
                else
                    set vp_top_result to _dtp_stack_top(vp_stack)
                    set vp_top to vp_top_result.value
                    set vp_stack to vp_top_result.stack
                    if vp_top.kind is "array" then
                        set vp_top.item_head to {value: vp_value, next: vp_top.item_head}
                        set vp_top.item_count to vp_top.item_count + 1
                        set vp_stack to _dtp_stack_replace_top(vp_stack, vp_top)
                        set vp_mode to "after_array_value"
                    else
                        if _dtp_path_in_namespaces(vp_top.table, vp_top.path, vp_top.immutable) then
                            _dtp_fail("an inline table is immutable")
                        end
                        if _dtp_get_path(vp_top.table, vp_top.path) is not nothing then
                            _dtp_fail("duplicate key in an inline table")
                        end
                        if _dtp_path_hits_array_text(vp_top.table, vp_top.path) then
                            _dtp_fail("dotted keys cannot extend an inline array")
                        end
                        if vp_top.depth + length(vp_top.path) is greater than DTP_MAX_DEPTH then
                            _dtp_fail("maximum TOML nesting depth exceeded")
                        end
                        set vp_top.table to _dtp_set_path(vp_top.table, vp_top.path, vp_value)
                        if is_record(vp_value) and not _dtp_is_wrapper(vp_value) then
                            set vp_value_key to _dtp_table_instance_key(vp_top.table, vp_top.path)
                            set vp_top.immutable to _dtp_add_unique(vp_top.immutable, vp_value_key)
                        end
                        set vp_stack to _dtp_stack_replace_top(vp_stack, vp_top)
                        set vp_mode to "after_inline_value"
                    end
                end
            end
        end
        give back vp_result
    end

    to _dtp_parse_array_table_header()
        _dtp_advance(2)
        set ath_path to _dtp_parse_key_path()
        _dtp_skip_spaces()
        if _dtp_peek() is not "]" then
            _dtp_fail("expected ']]' to close an array table header")
        end
        _dtp_advance(1)
        if _dtp_peek() is not "]" then
            _dtp_fail("expected ']]' to close an array table header")
        end
        _dtp_advance(1)
        _dtp_finish_line()
        give back ath_path
    end

    to _dtp_parse_table_header()
        _dtp_advance(1)
        set th_path to _dtp_parse_key_path()
        _dtp_skip_spaces()
        if _dtp_peek() is not "]" then
            _dtp_fail("expected ']' to close a table header")
        end
        _dtp_advance(1)
        _dtp_finish_line()
        give back th_path
    end

    to _dtp_finalize(value)
        set fz_stack to collections.deque([{kind: "visit", value: value}])
        set fz_results to collections.deque()
        while length(fz_stack) is greater than 0
            set fz_popped to collections.pop_right(fz_stack)
            set fz_task to fz_popped.value
            set fz_stack to fz_popped.deque
            if fz_task.kind is "visit" then
                set fz_value to fz_task.value
                if _dtp_is_wrapper(fz_value) then
                    set fz_results to collections.push_right(fz_results, fz_value)
                else if _dtp_is_builder(fz_value) then
                    set fz_names to _dtp_builder_names(fz_value)
                    set fz_values to _dtp_builder_values(fz_value)
                    set fz_stack to collections.push_right(fz_stack, {kind: "record", names: fz_names, count: length(fz_names)})
                    set fz_index to length(fz_names) - 1
                    while fz_index is greater than or equal to 0
                        set fz_stack to collections.push_right(fz_stack, {kind: "visit", value: fz_values[fz_index]})
                        set fz_index to fz_index - 1
                    end
                else if is_record(fz_value) then
                    set fz_names to keys(fz_value)
                    set fz_stack to collections.push_right(fz_stack, {kind: "record", names: fz_names, count: length(fz_names)})
                    set fz_index to length(fz_names) - 1
                    while fz_index is greater than or equal to 0
                        set fz_stack to collections.push_right(fz_stack, {kind: "visit", value: collections.field(fz_value, fz_names[fz_index])})
                        set fz_index to fz_index - 1
                    end
                else if is_list(fz_value) then
                    set fz_stack to collections.push_right(fz_stack, {kind: "list", count: length(fz_value)})
                    set fz_index to length(fz_value) - 1
                    while fz_index is greater than or equal to 0
                        set fz_stack to collections.push_right(fz_stack, {kind: "visit", value: fz_value[fz_index]})
                        set fz_index to fz_index - 1
                    end
                else
                    set fz_results to collections.push_right(fz_results, fz_value)
                end
            else if fz_task.kind is "record" then
                set fz_collected to []
                set fz_index to 0
                while fz_index is less than fz_task.count
                    set fz_result_popped to collections.pop_right(fz_results)
                    append("fz_collected", fz_result_popped.value)
                    set fz_results to fz_result_popped.deque
                    set fz_index to fz_index + 1
                end
                set fz_values to []
                set fz_index to fz_task.count - 1
                while fz_index is greater than or equal to 0
                    append("fz_values", fz_collected[fz_index])
                    set fz_index to fz_index - 1
                end
                set fz_results to collections.push_right(fz_results, collections.namedtuple(fz_task.names, fz_values))
            else if fz_task.kind is "list" then
                set fz_collected to []
                set fz_index to 0
                while fz_index is less than fz_task.count
                    set fz_result_popped to collections.pop_right(fz_results)
                    append("fz_collected", fz_result_popped.value)
                    set fz_results to fz_result_popped.deque
                    set fz_index to fz_index + 1
                end
                set fz_items to []
                set fz_index to fz_task.count - 1
                while fz_index is greater than or equal to 0
                    append("fz_items", fz_collected[fz_index])
                    set fz_index to fz_index - 1
                end
                set fz_results to collections.push_right(fz_results, fz_items)
            end
        end
        set fz_final to collections.pop_right(fz_results)
        give back fz_final.value
    end

    to _dtp_parse_impl(source)
        _dtp_reset_state()
        if not is_text(source) then
            _dtp_fail("parse_toml expects text")
        end
        set pi_source_bytes to might fail bytes.from_text(source)
        if pi_source_bytes is nothing then
            _dtp_fail("source is not valid UTF-8")
        end
        if length(pi_source_bytes) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML source exceeds maximum supported size")
        end
        if starts_with(source, bytes.text([239, 187, 191])) then
            set source to text.slice(source, 1, length(source) - 1)
            set pi_source_bytes to bytes.from_text(source)
            if length(pi_source_bytes) is greater than DTP_MAX_SOURCE_LENGTH then
                _dtp_fail("TOML source exceeds maximum supported size")
            end
        end
        set _dtp_source to source
        set _dtp_chars to _dtp_chars_from_text(source)
        set _dtp_pos to 0
        set _dtp_total to length(_dtp_chars)
        set _dtp_active to yes
        set pt_root to _dtp_new_builder()
        set pt_current_path to []
        set pt_defined_tables to _dtp_new_set()
        set pt_dotted_tables to _dtp_new_set()
        set pt_inline_tables to _dtp_new_set()
        set pt_array_tables to _dtp_new_set()
        set pt_running to yes
        while pt_running is yes
            _dtp_skip_document_space()
            if _dtp_at_end() then
                set pt_running to no
            else if _dtp_peek() is "[" then
                if _dtp_peek_at(1) is "[" then
                    set pt_path to _dtp_parse_array_table_header()
                    if length(pt_path) is 0 then
                        _dtp_fail("an array table header needs a key")
                    end
                    set pt_array_key to _dtp_table_instance_key(pt_root, pt_path)
                    if _dtp_path_in_namespaces(pt_root, pt_path, pt_inline_tables) then
                        _dtp_fail("an array table header cannot redefine an inline table")
                    end
                    set pt_parent_path to []
                    set pt_path_index to 0
                    while pt_path_index is less than length(pt_path) - 1
                        append("pt_parent_path", pt_path[pt_path_index])
                        set pt_path_index to pt_path_index + 1
                    end
                    set pt_root to _dtp_ensure_table(pt_root, pt_parent_path, yes, pt_array_tables)
                    set pt_parent to _dtp_get_path(pt_root, pt_parent_path)
                    if is_list(pt_parent) then
                        if length(pt_parent) is 0 then
                            _dtp_fail("cannot append an array table to an empty array")
                        end
                        set pt_parent to pt_parent[length(pt_parent) - 1]
                    end
                    if not is_record(pt_parent) then
                        _dtp_fail("an array table parent must be a table")
                    end
                    set pt_key to pt_path[length(pt_path) - 1]
                    set pt_array to nothing
                    if _dtp_has(pt_parent, pt_key) then
                        set pt_array to _dtp_field(pt_parent, pt_key)
                        if not is_list(pt_array) then
                            _dtp_fail("an array table reuses an existing non-array key")
                        end
                        if not _dtp_set_has(pt_array_tables, pt_array_key) then
                            _dtp_fail("an array table cannot extend a statically defined array")
                        end
                    else
                        set pt_array to []
                    end
                    set pt_new_index to length(pt_array)
                    append("pt_array", _dtp_new_builder())
                    set pt_root to _dtp_set_path(pt_root, pt_path, pt_array)
                    set pt_array_tables to _dtp_add_unique(pt_array_tables, pt_array_key)
                    set pt_current_path to _dtp_join_paths(pt_path, [pt_new_index])
                else
                    set pt_path to _dtp_parse_table_header()
                    if length(pt_path) is 0 then
                        _dtp_fail("a table header needs a key")
                    end
                    set pt_table_key to _dtp_table_instance_key(pt_root, pt_path)
                    if _dtp_path_in_namespaces(pt_root, pt_path, pt_inline_tables) then
                        _dtp_fail("a table header cannot redefine an inline table")
                    end
                    if _dtp_set_has(pt_dotted_tables, pt_table_key) then
                        _dtp_fail("a table header cannot redefine a table created by dotted keys")
                    end
                    if _dtp_set_has(pt_defined_tables, pt_table_key) then
                        _dtp_fail("table is defined more than once")
                    end
                    set pt_defined_tables to _dtp_add_unique(pt_defined_tables, pt_table_key)
                    set pt_root to _dtp_ensure_table(pt_root, pt_path, no, pt_array_tables)
                    set pt_current_path to pt_path
                end
            else
                set pt_key_path to _dtp_parse_key_path()
                _dtp_skip_spaces()
                if _dtp_peek() is not "=" then
                    _dtp_fail("expected '=' after a TOML key")
                end
                _dtp_advance(1)
                _dtp_skip_spaces()
                if _dtp_at_end() or _dtp_peek() is "\n" or _dtp_peek() is "\r" or _dtp_peek() is "#" then
                    _dtp_fail("a TOML key needs a value")
                end
                set pt_value to _dtp_parse_value(length(pt_current_path) + length(pt_key_path))
                set pt_full_path to _dtp_join_paths(pt_current_path, pt_key_path)
                if length(pt_full_path) is greater than DTP_MAX_DEPTH then
                    _dtp_fail("maximum TOML nesting depth exceeded")
                end
                if _dtp_path_in_namespaces(pt_root, pt_full_path, pt_inline_tables) then
                    _dtp_fail("an inline table is immutable")
                end
                set pt_prefix_keys_before to _dtp_prefix_keys(pt_root, pt_full_path)
                set pt_prefix_depth to 1
                while pt_prefix_depth is less than length(pt_full_path)
                    if pt_prefix_depth is greater than length(pt_current_path) then
                        set pt_prefix_key to pt_prefix_keys_before[pt_prefix_depth - 1]
                        if _dtp_set_has(pt_defined_tables, pt_prefix_key) then
                            _dtp_fail("dotted keys cannot redefine an explicit table")
                        end
                    end
                    set pt_prefix_depth to pt_prefix_depth + 1
                end
                if _dtp_get_path(pt_root, pt_full_path) is not nothing then
                    _dtp_fail("duplicate TOML key")
                end
                set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                if _dtp_path_hits_array_text(pt_current_table, pt_key_path) then
                    _dtp_fail("dotted keys cannot extend an array")
                end
                set pt_root to _dtp_set_path(pt_root, pt_full_path, pt_value)
                set pt_prefix_keys_after to _dtp_prefix_keys(pt_root, pt_full_path)
                if length(pt_key_path) is greater than 1 then
                    set pt_prefix_depth to 1
                    while pt_prefix_depth is less than length(pt_full_path)
                        if pt_prefix_depth is greater than length(pt_current_path) then
                            set pt_prefix_key to pt_prefix_keys_after[pt_prefix_depth - 1]
                            set pt_dotted_tables to _dtp_add_unique(pt_dotted_tables, pt_prefix_key)
                        end
                        set pt_prefix_depth to pt_prefix_depth + 1
                    end
                end
                if is_record(pt_value) and not _dtp_is_wrapper(pt_value) then
                    set pt_value_key to pt_prefix_keys_after[length(pt_prefix_keys_after) - 1]
                    set pt_inline_tables to _dtp_add_unique(pt_inline_tables, pt_value_key)
                end
                _dtp_finish_line()
            end
        end
        set pt_final to _dtp_finalize(pt_root)
        _dtp_reset_state()
        give back pt_final
    end

    to parse_toml(source)
        _dtp_lock("parse_toml")
        set pt_snapshot to nothing
        set pt_result to nothing
        try
            _dtp_advance_hash_seed()
            set pt_snapshot to _dtp_snapshot_state()
            _dtp_reset_state()
            set pt_result to _dtp_parse_impl(source)
            _dtp_reset_state()
        finally
            _dtp_restore_state(pt_snapshot)
            _dtp_unlock()
        end
        give back pt_result
    end

    to _dtp_is_table_array(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        for each ta_item in value
            if not is_record(ta_item) or _dtp_is_wrapper(ta_item) then
                give back no
            end
        end
        give back yes
    end

    to _dtp_hex4(code)
        set h4_result to ""
        set h4_remaining to code
        set h4_index to 0
        while h4_index is less than 4
            set h4_digit to h4_remaining % 16
            set h4_result to text.slice(DTP_HEX_CHARS, h4_digit, 1) + h4_result
            set h4_remaining to floor(h4_remaining / 16)
            set h4_index to h4_index + 1
        end
        give back h4_result
    end

    to _dtp_quote_string(value, budget)
        if _dtp_byte_len(value) is greater than budget then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        set qs_parts to ["\""]
        set qs_size to 1
        set qs_index to 0
        while qs_index is less than length(value)
            set qs_character to text.slice(value, qs_index, 1)
            set qs_bytes to might fail bytes.from_text(qs_character)
            if qs_bytes is nothing then
                _dtp_fail("TOML text is not valid UTF-8")
                give back ""
            end
            set qs_piece to qs_character
            if length(qs_bytes) is 1 then
                set qs_code to qs_bytes[0]
                if qs_code is 8 then
                    set qs_piece to "\\b"
                else if qs_code is 9 then
                    set qs_piece to "\\t"
                else if qs_code is 10 then
                    set qs_piece to "\\n"
                else if qs_code is 12 then
                    set qs_piece to "\\f"
                else if qs_code is 13 then
                    set qs_piece to "\\r"
                else if qs_code is 34 then
                    set qs_piece to "\\\""
                else if qs_code is 92 then
                    set qs_piece to "\\\\"
                else if qs_code is less than 32 or qs_code is 127 then
                    set qs_piece to "\\u" + _dtp_hex4(qs_code)
                end
            end
            set qs_piece_size to length(qs_bytes)
            if qs_piece is not qs_character then
                set qs_piece_size to length(qs_piece)
            end
            set qs_size to qs_size + qs_piece_size
            if qs_size is greater than budget then
                _dtp_fail("TOML output exceeds maximum supported size")
            end
            append("qs_parts", qs_piece)
            set qs_index to qs_index + 1
        end
        append("qs_parts", "\"")
        give back text.join(qs_parts, "")
    end

    to _dtp_digits_in_base(digits, base)
        if digits is "" then
            give back no
        end
        set db_index to 0
        while db_index is less than length(digits)
            set db_digit to text.index_of(DTP_HEX_CHARS, lowercase(text.slice(digits, db_index, 1)))
            if db_digit is nothing then
                give back no
            end
            if db_digit is greater than or equal to base then
                give back no
            end
            set db_index to db_index + 1
        end
        give back yes
    end

    to _dtp_valid_integer_raw(raw)
        if not is_text(raw) or raw is "" then
            give back no
        end
        if text.index_of(raw, "_") is not nothing or starts_with(raw, "+") then
            give back no
        end
        set ir_text to raw
        set ir_negative to no
        if starts_with(ir_text, "-") then
            set ir_negative to yes
            set ir_text to text.slice(ir_text, 1, length(ir_text) - 1)
        end
        if ir_text is "" then
            give back no
        end
        if starts_with(ir_text, "0x") then
            if ir_negative then
                give back no
            end
            give back _dtp_digits_in_base(text.slice(ir_text, 2, length(ir_text) - 2), 16)
        end
        if starts_with(ir_text, "0o") then
            if ir_negative then
                give back no
            end
            give back _dtp_digits_in_base(text.slice(ir_text, 2, length(ir_text) - 2), 8)
        end
        if starts_with(ir_text, "0b") then
            if ir_negative then
                give back no
            end
            give back _dtp_digits_in_base(text.slice(ir_text, 2, length(ir_text) - 2), 2)
        end
        if not _dtp_all_digits(ir_text) then
            give back no
        end
        if length(ir_text) is greater than 1 and starts_with(ir_text, "0") then
            give back no
        end
        give back yes
    end

    to _dtp_integer_raw_in_range(raw)
        set irr_text to raw
        set irr_negative to no
        if starts_with(irr_text, "-") then
            set irr_negative to yes
            set irr_text to text.slice(irr_text, 1, length(irr_text) - 1)
        end
        set irr_base to 10
        if starts_with(irr_text, "0x") then
            set irr_base to 16
            set irr_text to text.slice(irr_text, 2, length(irr_text) - 2)
        else if starts_with(irr_text, "0o") then
            set irr_base to 8
            set irr_text to text.slice(irr_text, 2, length(irr_text) - 2)
        else if starts_with(irr_text, "0b") then
            set irr_base to 2
            set irr_text to text.slice(irr_text, 2, length(irr_text) - 2)
        end
        give back not _dtp_integer_out_of_range(irr_text, irr_base, irr_negative)
    end

    to _dtp_valid_float_raw(raw)
        if not is_text(raw) or raw is "" then
            give back no
        end
        if text.index_of(raw, "_") is not nothing or starts_with(raw, "+") then
            give back no
        end
        set fr_text to raw
        if starts_with(fr_text, "-") then
            set fr_text to text.slice(fr_text, 1, length(fr_text) - 1)
        end
        if fr_text is "" or length(fr_text) is greater than DTP_MAX_FLOAT_LENGTH or not _dtp_valid_float(fr_text) then
            give back no
        end
        if starts_with(fr_text, "0") and length(fr_text) is greater than 1 and _dtp_is_digit(text.slice(fr_text, 1, 1)) then
            give back no
        end
        give back yes
    end

    to _dtp_valid_special_float_raw(raw)
        give back contains(["inf", "+inf", "-inf", "nan", "+nan", "-nan"], raw)
    end

    to _dtp_float_raw_overflows(raw)
        if not _dtp_valid_float_raw(raw) then
            give back no
        end
        set fo_text to text.replace(raw, "_", "")
        set fo_parsed to might fail to_number(fo_text)
        if fo_parsed is nothing or not _dtp_is_finite_number(fo_parsed) then
            give back yes
        end
        give back no
    end

    to _dtp_integer_canonical(raw)
        set ic_text to text.replace(raw, "_", "")
        if starts_with(ic_text, "+") then
            set ic_text to text.slice(ic_text, 1, length(ic_text) - 1)
        end
        set ic_body to ic_text
        if starts_with(ic_body, "-") then
            set ic_body to text.slice(ic_body, 1, length(ic_body) - 1)
        end
        if not _dtp_all_digits(ic_body) then
            give back nothing
        end
        give back ic_text
    end

    to _dtp_exact_integer(raw)
        set ei_canonical to _dtp_integer_canonical(raw)
        if ei_canonical is not nothing then
            give back decimal.from_text(ei_canonical)
        end
        set ei_text to lowercase(text.replace(raw, "_", ""))
        set ei_base to 16
        if starts_with(ei_text, "0x") then
            set ei_base to 16
            set ei_text to text.slice(ei_text, 2, length(ei_text) - 2)
        else if starts_with(ei_text, "0o") then
            set ei_base to 8
            set ei_text to text.slice(ei_text, 2, length(ei_text) - 2)
        else if starts_with(ei_text, "0b") then
            set ei_base to 2
            set ei_text to text.slice(ei_text, 2, length(ei_text) - 2)
        end
        set ei_value to decimal.from_text("0")
        set ei_base_dec to decimal.from_text(to_text(ei_base))
        set ei_index to 0
        while ei_index is less than length(ei_text)
            set ei_digit to text.index_of(DTP_HEX_CHARS, text.slice(ei_text, ei_index, 1))
            if ei_digit is nothing then
                _dtp_fail("invalid internal integer value")
            end
            set ei_value to ei_value * ei_base_dec + decimal.from_text(to_text(ei_digit))
            set ei_index to ei_index + 1
        end
        give back ei_value
    end

    to _dtp_exact_integer_number(raw)
        set ein_exact to might fail _dtp_exact_integer(raw)
        if ein_exact is nothing then
            give back nothing
        end
        set ein_text to might fail decimal.to_text(ein_exact)
        if ein_text is nothing then
            give back nothing
        end
        set ein_number to might fail to_number(ein_text)
        if ein_number is nothing or not _dtp_is_finite_number(ein_number) then
            give back nothing
        end
        give back ein_number
    end

    to _dtp_format_integer(value, raw)
        set fi_value_text to to_text(value)
        set fi_raw_text to _dtp_integer_canonical(raw)
        if fi_raw_text is not nothing then
            if fi_raw_text is not fi_value_text then
                give back fi_raw_text
            end
        else if value is greater than 9007199254740991 or value is less than -9007199254740991 then
            if _dtp_valid_integer_raw(raw) then
                give back raw
            end
        end
        give back fi_value_text
    end

    to _dtp_format_float(value, raw)
        set ff_text to raw
        if ff_text is "" then
            set ff_text to to_text(value)
        end
        if text.index_of(ff_text, ".") is nothing and text.index_of(lowercase(ff_text), "e") is nothing then
            set ff_text to ff_text + ".0"
        end
        give back ff_text
    end

    to _dtp_expected_special_float(raw)
        if raw is "inf" or raw is "+inf" then
            give back "inf"
        end
        if raw is "-inf" then
            give back "-inf"
        end
        if raw is "nan" or raw is "+nan" or raw is "-nan" then
            give back "nan"
        end
        give back nothing
    end

    to _dtp_format_wrapper(wrapper)
        if not _dtp_wrapper_shape_valid(wrapper) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        set fw_kind to collections.field(wrapper, "kind")
        set fw_value to collections.field(wrapper, "value")
        set fw_raw to collections.field(wrapper, "raw")
        if not is_text(fw_kind) or not is_text(fw_raw) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        if _dtp_byte_len(fw_raw) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("invalid internal TOML wrapper")
        end
        if fw_kind is "integer" then
            if not is_number(fw_value) or not _dtp_is_finite_number(fw_value) then
                _dtp_fail("invalid internal integer value")
            end
            if not _dtp_valid_integer_raw(fw_raw) or not _dtp_integer_raw_in_range(fw_raw) then
                _dtp_fail("invalid internal integer value")
            end
            set iw_expected to _dtp_exact_integer_number(fw_raw)
            if iw_expected is nothing or iw_expected is not fw_value then
                _dtp_fail("invalid internal integer value")
            end
            give back _dtp_format_integer(fw_value, fw_raw)
        end
        if fw_kind is "float" then
            if not is_number(fw_value) or not _dtp_is_finite_number(fw_value) then
                _dtp_fail("invalid internal float value")
            end
            if not _dtp_valid_float_raw(fw_raw) then
                _dtp_fail("invalid internal float value")
            end
            set fl_text to text.replace(fw_raw, "_", "")
            if starts_with(fl_text, "+") then
                set fl_text to text.slice(fl_text, 1, length(fl_text) - 1)
            end
            set fl_parsed to might fail to_number(fl_text)
            if fl_parsed is nothing or not _dtp_is_finite_number(fl_parsed) or fl_parsed is not fw_value then
                _dtp_fail("invalid internal float value")
            end
            give back _dtp_format_float(fw_value, fw_raw)
        end
        if fw_kind is "datetime" then
            if not _dtp_valid_datetime(fw_raw) then
                _dtp_fail("invalid internal datetime value")
            end
            if not is_text(fw_value) or fw_value is not fw_raw then
                _dtp_fail("invalid internal datetime value")
            end
            give back fw_raw
        end
        if fw_kind is "float_overflow" then
            _dtp_fail("invalid internal overflowing float value")
        end
        if fw_kind is "special_float" then
            if not _dtp_valid_special_float_raw(fw_raw) then
                _dtp_fail("invalid internal special float value")
            end
            set sf_expected to _dtp_expected_special_float(fw_raw)
            if sf_expected is nothing or not is_text(fw_value) or fw_value is not sf_expected then
                _dtp_fail("invalid internal special float value")
            end
            give back fw_raw
        end
        _dtp_fail("invalid internal TOML value kind")
        give back ""
    end

    to _dtp_validate_wrapper_tree(value, start_depth)
        set vw_stack to collections.deque([{kind: "visit", value: value, depth: start_depth, ancestors: nothing}])
        while length(vw_stack) is greater than 0
            set vw_popped to collections.pop_right(vw_stack)
            set vw_task to vw_popped.value
            set vw_stack to vw_popped.deque
            set vw_value to vw_task.value
            if _dtp_is_wrapper(vw_value) then
                _dtp_format_wrapper(vw_value)
                if collections.field(vw_value, "kind") is "float_overflow" then
                    _dtp_fail("invalid internal overflowing float value")
                end
            else if _dtp_has_builder_marker(vw_value) then
                _dtp_fail("invalid internal TOML builder")
            else if _dtp_has_wrapper_marker(vw_value) then
                _dtp_fail("invalid internal TOML wrapper")
            else if is_record(vw_value) then
                if vw_task.depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                if _dtp_value_in_ancestors(vw_task.ancestors, vw_value) then
                    _dtp_fail("TOML value contains a cycle")
                end
                set vw_child_ancestors to _dtp_extend_ancestors(vw_task.ancestors, vw_value)
                for each vw_name in keys(vw_value)
                    set vw_stack to collections.push_right(vw_stack, {kind: "visit", value: collections.field(vw_value, vw_name), depth: vw_task.depth + 1, ancestors: vw_child_ancestors})
                end
            else if is_list(vw_value) then
                if vw_task.depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                if _dtp_value_in_ancestors(vw_task.ancestors, vw_value) then
                    _dtp_fail("TOML value contains a cycle")
                end
                set vw_child_ancestors to _dtp_extend_ancestors(vw_task.ancestors, vw_value)
                set vw_index to 0
                while vw_index is less than length(vw_value)
                    set vw_stack to collections.push_right(vw_stack, {kind: "visit", value: vw_value[vw_index], depth: vw_task.depth + 1, ancestors: vw_child_ancestors})
                    set vw_index to vw_index + 1
                end
            end
        end
        give back nothing
    end

    to _dtp_lookup_impl(table, path, fallback, exact)
        set _dtp_active to no
        if not is_record(table) then
            give back fallback
        end
        if _dtp_has_builder_marker(table) or _dtp_has_wrapper_marker(table) then
            _dtp_fail("invalid internal TOML value")
        end
        set tg_path to path
        if is_text(tg_path) then
            if tg_path is "" then
                set tg_path to []
            else if _dtp_has(table, tg_path) then
                set tg_exact_raw to collections.field(table, tg_path)
                _dtp_validate_wrapper_tree(tg_exact_raw, 1)
                set tg_exact to _dtp_untag(tg_exact_raw, exact)
                if tg_exact is nothing then
                    give back fallback
                end
                give back tg_exact
            else
                set tg_path to text.split(tg_path, ".")
            end
        end
        if not is_list(tg_path) then
            give back fallback
        end
        set tg_value to _dtp_get_path_any(table, tg_path)
        if tg_value is nothing then
            give back fallback
        end
        _dtp_validate_wrapper_tree(tg_value, length(tg_path))
        set tg_result to _dtp_untag(tg_value, exact)
        give back tg_result
    end

    to _dtp_lookup(table, path, fallback, exact)
        _dtp_lock("toml_get")
        set tg_snapshot to nothing
        set tg_result to fallback
        try
            set tg_snapshot to _dtp_snapshot_state()
            set tg_result to _dtp_lookup_impl(table, path, fallback, exact)
        finally
            _dtp_restore_state(tg_snapshot)
            _dtp_unlock()
        end
        give back tg_result
    end

    to toml_get(table, path, fallback)
        give back _dtp_lookup(table, path, fallback, no)
    end

    to toml_get_exact(table, path, fallback)
        give back _dtp_lookup(table, path, fallback, yes)
    end

    to toml_table_keys(table, path)
        _dtp_lock("toml_table_keys")
        set tk_snapshot to nothing
        set tk_result to []
        try
            set tk_snapshot to _dtp_snapshot_state()
            set _dtp_active to no
            set tk_table to table
            set tk_skip to no
            if path is not nothing then
                if is_text(path) then
                    if path is not "" then
                        set tk_table to _dtp_lookup_impl(table, path, nothing, no)
                    end
                else if is_list(path) then
                    set tk_table to _dtp_lookup_impl(table, path, nothing, no)
                else
                    set tk_skip to yes
                end
            end
            if tk_skip is no and is_record(tk_table) then
                _dtp_validate_wrapper_tree(tk_table, 0)
                set tk_result to keys(tk_table)
            end
        finally
            _dtp_restore_state(tk_snapshot)
            _dtp_unlock()
        end
        give back tk_result
    end

    to _dtp_format_key(key)
        if not is_text(key) then
            set key to to_text(key)
        end
        if _dtp_byte_len(key) is greater than DTP_MAX_KEY_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        set fk_valid to yes
        if key is "" then
            set fk_valid to no
        end
        set fk_index to 0
        while fk_index is less than length(key)
            if not _dtp_is_bare_char(text.slice(key, fk_index, 1)) then
                set fk_valid to no
            end
            set fk_index to fk_index + 1
        end
        if fk_valid then
            give back key
        end
        give back _dtp_quote_string(key, DTP_MAX_SOURCE_LENGTH)
    end

    to _dtp_format_path(path)
        set fp_parts to []
        for each fp_key in path
            append("fp_parts", _dtp_format_key(fp_key))
        end
        give back text.join(fp_parts, ".")
    end

    to _dtp_format_decimal_text(value)
        set fd_text to decimal.to_text(value)
        set fd_negative to no
        set fd_digits to fd_text
        if starts_with(fd_digits, "-") then
            set fd_negative to yes
            set fd_digits to text.slice(fd_digits, 1, length(fd_digits) - 1)
        else if starts_with(fd_digits, "+") then
            set fd_digits to text.slice(fd_digits, 1, length(fd_digits) - 1)
        end
        if not _dtp_all_digits(fd_digits) or _dtp_integer_out_of_range(fd_digits, 10, fd_negative) then
            _dtp_fail("cannot serialize an integer outside the TOML range")
        end
        give back fd_text
    end

    to _dtp_format_number(value)
        if not is_number(value) or not _dtp_is_finite_number(value) then
            _dtp_fail("cannot serialize a non-finite number")
        end
        set fn_text to to_text(value)
        if text.index_of(fn_text, ".") is nothing and text.index_of(lowercase(fn_text), "e") is nothing then
            set fn_digits to fn_text
            set fn_negative to no
            if starts_with(fn_digits, "-") then
                set fn_negative to yes
                set fn_digits to text.slice(fn_digits, 1, length(fn_digits) - 1)
            else if starts_with(fn_digits, "+") then
                set fn_digits to text.slice(fn_digits, 1, length(fn_digits) - 1)
            end
            if not _dtp_all_digits(fn_digits) or _dtp_integer_out_of_range(fn_digits, 10, fn_negative) then
                _dtp_fail("cannot serialize an integer outside the TOML range")
            end
        end
        give back fn_text
    end

    to _dtp_build_remaining()
        set br_left to DTP_MAX_SOURCE_LENGTH - _dtp_build_size
        if br_left is less than 0 then
            set br_left to 0
        end
        give back br_left
    end

    to _dtp_out_remaining()
        set or_left to DTP_MAX_SOURCE_LENGTH - _dtp_out_size
        if or_left is less than 0 then
            set or_left to 0
        end
        give back or_left
    end

    to _dtp_add_fragment(parts, piece)
        set af_bytes to _dtp_byte_len(piece)
        if _dtp_build_size + af_bytes is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        set _dtp_build_size to _dtp_build_size + af_bytes
        append("parts", piece)
        give back parts
    end

    to _dtp_out_append(line)
        set _dtp_out_size to _dtp_out_size + _dtp_byte_len(line) + 1
        if _dtp_out_size is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        append("_dtp_out_lines", line)
    end

    to _dtp_format_value(value, start_depth)
        set fv_stack to collections.deque([{kind: "value", value: value, depth: start_depth, ancestors: []}])
        set fv_parts to []
        set _dtp_build_size to 0
        while length(fv_stack) is greater than 0
            set fv_popped to collections.pop_right(fv_stack)
            set fv_task to fv_popped.value
            set fv_stack to fv_popped.deque
            set fv_piece to nothing
            if fv_task.kind is "text" then
                set fv_piece to fv_task.text
            else
                set fv_value to fv_task.value
                if fv_value is nothing then
                    _dtp_fail("TOML has no null value")
                else if _dtp_is_wrapper(fv_value) then
                    set fv_piece to _dtp_format_wrapper(fv_value)
                else if type_of(fv_value) is "yes/no" then
                    if fv_value is yes then
                        set fv_piece to "true"
                    else
                        set fv_piece to "false"
                    end
                else if is_text(fv_value) then
                    set fv_piece to _dtp_quote_string(fv_value, _dtp_build_remaining())
                else if is_number(fv_value) then
                    set fv_piece to _dtp_format_number(fv_value)
                else if type_of(fv_value) is "decimal" then
                    set fv_piece to _dtp_format_decimal_text(fv_value)
                else if is_record(fv_value) then
                    if fv_task.depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    if _dtp_value_in_ancestors(fv_task.ancestors, fv_value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set fv_child_ancestors to _dtp_extend_ancestors(fv_task.ancestors, fv_value)
                    set fv_child_depth to fv_task.depth + 1
                    set fv_keys to keys(fv_value)
                    if length(fv_keys) is 0 then
                        set fv_piece to "{}"
                    else
                        if length(fv_keys) * 7 is greater than _dtp_build_remaining() + 2 then
                            _dtp_fail("TOML output exceeds maximum supported size")
                        end
                        set fv_piece to "{ "
                        set fv_stack to collections.push_right(fv_stack, {kind: "text", text: " }"})
                        set fv_index to length(fv_keys) - 1
                        while fv_index is greater than or equal to 0
                            set fv_key to fv_keys[fv_index]
                            set fv_stack to collections.push_right(fv_stack, {kind: "value", value: _dtp_field(fv_value, fv_key), depth: fv_child_depth, ancestors: fv_child_ancestors})
                            set fv_stack to collections.push_right(fv_stack, {kind: "text", text: " = "})
                            set fv_stack to collections.push_right(fv_stack, {kind: "text", text: _dtp_format_key(fv_key)})
                            if fv_index is greater than 0 then
                                set fv_stack to collections.push_right(fv_stack, {kind: "text", text: ", "})
                            end
                            set fv_index to fv_index - 1
                        end
                    end
                else if is_list(fv_value) then
                    if fv_task.depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    if _dtp_value_in_ancestors(fv_task.ancestors, fv_value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set fv_child_ancestors to _dtp_extend_ancestors(fv_task.ancestors, fv_value)
                    set fv_child_depth to fv_task.depth + 1
                    if length(fv_value) is 0 then
                        set fv_piece to "[]"
                    else
                        if length(fv_value) * 3 is greater than _dtp_build_remaining() + 2 then
                            _dtp_fail("TOML output exceeds maximum supported size")
                        end
                        set fv_piece to "["
                        set fv_stack to collections.push_right(fv_stack, {kind: "text", text: "]"})
                        set fv_index to length(fv_value) - 1
                        while fv_index is greater than or equal to 0
                            set fv_stack to collections.push_right(fv_stack, {kind: "value", value: fv_value[fv_index], depth: fv_child_depth, ancestors: fv_child_ancestors})
                            if fv_index is greater than 0 then
                                set fv_stack to collections.push_right(fv_stack, {kind: "text", text: ", "})
                            end
                            set fv_index to fv_index - 1
                        end
                    end
                else
                    _dtp_fail("cannot serialize a TOML value of type " + type_of(fv_value))
                end
            end
            if fv_piece is not nothing then
                set fv_bytes to _dtp_byte_len(fv_piece)
                if _dtp_build_size + fv_bytes is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML output exceeds maximum supported size")
                end
                set _dtp_build_size to _dtp_build_size + fv_bytes
                append("fv_parts", fv_piece)
            end
        end
        give back text.join(fv_parts, "")
    end

    to _dtp_emit_table(record, path)
        set em_stack to collections.deque([{kind: "table", record: record, path: path, value: nothing, item: nothing, depth: 0, ancestors: [record]}])
        while length(em_stack) is greater than 0
            set em_popped to collections.pop_right(em_stack)
            set em_task to em_popped.value
            set em_stack to em_popped.deque
            if em_task.kind is "table" then
                set em_keys to keys(em_task.record)
                if length(em_keys) > 0 and length(em_keys) * 4 is greater than _dtp_out_remaining() + 2 then
                    _dtp_fail("TOML output exceeds maximum supported size")
                end
                set em_scalars to []
                set em_tables to []
                for each em_key in em_keys
                    set em_value to _dtp_field(em_task.record, em_key)
                    if is_record(em_value) and not _dtp_is_wrapper(em_value) then
                        append("em_tables", em_key)
                    else if _dtp_is_table_array(em_value) then
                        append("em_tables", em_key)
                    else
                        append("em_scalars", em_key)
                    end
                end
                for each em_key in em_scalars
                    set em_line to _dtp_format_key(em_key) + " = " + _dtp_format_value(_dtp_field(em_task.record, em_key), em_task.depth + 1)
                    _dtp_out_append(em_line)
                end
                set em_index to length(em_tables) - 1
                while em_index is greater than or equal to 0
                    set em_key to em_tables[em_index]
                    set em_child_path to _dtp_join_paths(em_task.path, [em_key])
                    set em_stack to collections.push_right(em_stack, {kind: "entry", record: nothing, path: em_child_path, value: _dtp_field(em_task.record, em_key), item: nothing, depth: em_task.depth + 1, ancestors: em_task.ancestors})
                    set em_index to em_index - 1
                end
            else if em_task.kind is "entry" then
                if is_record(em_task.value) and not _dtp_is_wrapper(em_task.value) then
                    if em_task.depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    if _dtp_value_in_ancestors(em_task.ancestors, em_task.value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set em_child_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.value)
                    if length(_dtp_out_lines) is greater than 0 then
                        _dtp_out_append("")
                    end
                    _dtp_out_append("[" + _dtp_format_path(em_task.path) + "]")
                    set em_stack to collections.push_right(em_stack, {kind: "table", record: em_task.value, path: em_task.path, value: nothing, item: nothing, depth: em_task.depth, ancestors: em_child_ancestors})
                else
                    if length(em_task.value) * 4 is greater than _dtp_out_remaining() + 2 then
                        _dtp_fail("TOML output exceeds maximum supported size")
                    end
                    set em_index to length(em_task.value) - 1
                    while em_index is greater than or equal to 0
                        set em_stack to collections.push_right(em_stack, {kind: "array_item", record: nothing, path: em_task.path, value: nothing, item: em_task.value[em_index], depth: em_task.depth, ancestors: em_task.ancestors})
                        set em_index to em_index - 1
                    end
                end
            else if em_task.kind is "array_item" then
                if em_task.depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                if _dtp_value_in_ancestors(em_task.ancestors, em_task.item) then
                    _dtp_fail("TOML value contains a cycle")
                end
                set em_item_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.item)
                if length(_dtp_out_lines) is greater than 0 then
                    _dtp_out_append("")
                end
                _dtp_out_append("[[" + _dtp_format_path(em_task.path) + "]]")
                set em_stack to collections.push_right(em_stack, {kind: "table", record: em_task.item, path: em_task.path, value: nothing, item: nothing, depth: em_task.depth, ancestors: em_item_ancestors})
            end
        end
    end

    to _dtp_stringify_impl(value)
        _dtp_reset_state()
        if not is_record(value) then
            _dtp_fail("toml_stringify expects a table record")
        end
        _dtp_validate_wrapper_tree(value, 0)
        _dtp_emit_table(value, [])
        set ts_result to text.join(_dtp_out_lines, "\n")
        if _dtp_byte_len(ts_result) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        _dtp_reset_state()
        give back ts_result
    end

    to toml_stringify(value)
        _dtp_lock("toml_stringify")
        set ts_snapshot to nothing
        set ts_final to ""
        try
            set ts_snapshot to _dtp_snapshot_state()
            _dtp_reset_state()
            set ts_final to _dtp_stringify_impl(value)
            _dtp_reset_state()
        finally
            _dtp_restore_state(ts_snapshot)
            _dtp_unlock()
        end
        give back ts_final
    end

    export parse_toml, toml_get, toml_get_exact, toml_table_keys, toml_stringify
end
