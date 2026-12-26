import decimal
import time
module data_toml_parse
    constant DTP_BARE_KEY_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"
    constant DTP_HEX_CHARS to "0123456789abcdef"
    constant DTP_MAX_DEPTH to 1024
    constant DTP_MAX_SOURCE_LENGTH to 1048576
    constant DTP_MAX_KEY_LENGTH to 1024
    constant DTP_MAX_TOKEN_LENGTH to 65536
    constant DTP_MAX_NUMBER_TOKEN_LENGTH to 1024
    constant DTP_MAX_FLOAT_EXPONENT_DIGITS to 32
    constant DTP_MAX_FLOAT_EXPONENT_SCAN_DIGITS to 64
    constant DTP_MAX_TRAVERSAL_NODES to 65536
    constant DTP_MAX_MIRROR_NODES to 24576
    constant DTP_MAX_INTEGER_RAW_LENGTH to 65536
    constant DTP_MAX_VALIDATION_WORK to 2097152
    constant DTP_MAX_FINALIZE_WORK to 2097152
    constant DTP_MAX_PARSE_WORK to 8388608
    constant DTP_MAX_LOOKUP_WORK to 8388608
    constant DTP_MAX_PARSE_NODES to 32768
    constant DTP_MAX_PREFIX_ENTRIES to 4096
    constant DTP_MAX_HASH_CHAIN to 16
    constant DTP_MAX_PATH_TEXT_LENGTH to 1050625
    constant DTP_MAX_SAFE_INTEGER to 9007199254740991
    constant DTP_MAX_LIST_INDEX to 1048576
    constant DTP_MAX_INDEX_DIGITS to 16
    constant DTP_MAX_AUTH_TEXT_LENGTH to 4096
    constant DTP_MAX_AUTH_MESSAGE_BYTES to 2097152
    constant DTP_MAX_CYCLE_CHECK_WORK to 4194304
    constant DTP_MAX_SLOT_TEXT_LENGTH to 65536

    set _dtp_bootstrap_capability to uuid.generate()
    set _dtp_source to ""
    set _dtp_source_bytes to []
    set _dtp_ascii_source to no
    set _dtp_chars to []
    set _dtp_char_sizes to []
    set _dtp_forbidden_controls to bytes.text([0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 127])
    set _dtp_pos to 0
    set _dtp_total to 0
    set _dtp_out_lines to []
    set _dtp_build_size to 0
    set _dtp_out_size to 0
    set _dtp_active to no
    set _dtp_prefix_ids to nothing
    set _dtp_prefix_values to nothing
    set _dtp_prefix_serial to 0
    set _dtp_key_registry to nothing
    set _dtp_parse_nodes to 0
    set _dtp_parse_work to 0
    set _dtp_auth_work to 0
    set _dtp_auth_budget_active to no
    set _dtp_cycle_budget_active to no
    set _dtp_speculative to no
    set _dtp_bare_slots to []
    set _dtp_bare_slot_seed to -1
    set _dtp_ascii_chars to []
    set _dtp_bom_offset to 0
    set _dtp_call_busy to no
    set _dtp_call_serial to 0
    set _dtp_call_token to nothing
    set _dtp_cycle_work_left to DTP_MAX_CYCLE_CHECK_WORK
    set _dtp_decimal_bounds_ready to no
    set _dtp_decimal_min to nothing
    set _dtp_decimal_max to nothing

    to _dtp_char_at(index)
        if index is less than 0 or index is greater than or equal to _dtp_total then
            give back ""
        end
        give back text.slice(_dtp_source, index, 1)
    end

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
        if loc_line is 1 and _dtp_bom_offset is greater than 0 then
            // A stripped UTF-8 BOM is still one source character, so report
            // first-line columns against the original (unstripped) offsets.
            set loc_column to loc_column + _dtp_bom_offset
        end
        give back " at line " + to_text(loc_line) + ", column " + to_text(loc_column)
    end

    to _dtp_reset_state()
        // Internal reset helper: only an active capability-guarded public call
        // may mutate parser-global containers, so direct module calls cannot
        // clear or poison state owned by another operation.
        if _dtp_call_busy is not yes then
            give back nothing
        end
        set _dtp_source to ""
        set _dtp_source_bytes to []
        set _dtp_ascii_source to no
        set _dtp_chars to []
        set _dtp_char_sizes to []
        set _dtp_pos to 0
        set _dtp_total to 0
        set _dtp_out_lines to []
        set _dtp_build_size to 0
        set _dtp_out_size to 0
        set _dtp_active to no
        set _dtp_prefix_ids to nothing
        set _dtp_prefix_values to nothing
        set _dtp_prefix_serial to 0
        set _dtp_key_registry to nothing
        set _dtp_parse_nodes to 0
        set _dtp_parse_work to 0
        set _dtp_speculative to no
        set _dtp_bare_slots to []
        set _dtp_bare_slot_seed to -1
        set _dtp_ascii_chars to []
        set _dtp_bom_offset to 0
        set _dtp_cycle_work_left to DTP_MAX_CYCLE_CHECK_WORK
    end

    to _dtp_decimal_to_text_bounded(value)
        // Pre-check the built-in decimal range and bound the resulting text
        // before formatting, so hostile or malformed decimal values cannot
        // reach an unbounded decimal.to_text allocation. The maximum decimal
        // magnitude is 128-bit and scale is at most 18, so in-range text is
        // bounded well below DTP_MAX_NUMBER_TOKEN_LENGTH.
        if type_of(value) is not "decimal" then
            give back nothing
        end
        if _dtp_decimal_bounds_ready is not yes then
            set db_min to might fail decimal.from_text("-170141183460469231731687303715884105728")
            set db_max to might fail decimal.from_text("170141183460469231731687303715884105727")
            if db_min is nothing or db_max is nothing then
                give back nothing
            end
            set _dtp_decimal_min to db_min
            set _dtp_decimal_max to db_max
            set _dtp_decimal_bounds_ready to yes
        end
        set db_out_of_range to no
        try
            if value is greater than _dtp_decimal_max then
                set db_out_of_range to yes
            end
            if value is less than _dtp_decimal_min then
                set db_out_of_range to yes
            end
        catch problem
            give back nothing
        end
        if db_out_of_range is yes then
            give back nothing
        end
        set db_text to might fail decimal.to_text(value)
        if db_text is nothing or not is_text(db_text) or length(db_text) is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
            give back nothing
        end
        give back db_text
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

    to _dtp_state_number_ok(value, minimum, maximum)
        if not is_number(value) then
            give back no
        end
        if not _dtp_is_finite_number(value) then
            give back no
        end
        if floor(value) is not value then
            give back no
        end
        if value is less than minimum or value is greater than maximum then
            give back no
        end
        give back yes
    end

    to _dtp_state_bool_ok(value)
        if value is yes or value is no then
            give back yes
        end
        give back no
    end

    to _dtp_utf8_len_bounded(value, max_bytes)
        // Validate and count UTF-8 bytes in bounded character chunks so an
        // attacker cannot force a full multi-byte allocation for oversized
        // text before the byte cap is checked. Returns -1 on invalid text and
        // -2 when valid text exceeds max_bytes.
        if not is_text(value) then
            give back -1
        end
        set ulb_chars to length(value)
        if ulb_chars is greater than max_bytes then
            give back -2
        end
        set ulb_total to 0
        set ulb_index to 0
        while ulb_index is less than ulb_chars
            set ulb_chunk_len to ulb_chars - ulb_index
            if ulb_chunk_len is greater than 1024 then
                set ulb_chunk_len to 1024
            end
            set ulb_chunk to text.slice(value, ulb_index, ulb_chunk_len)
            set ulb_bytes to might fail bytes.from_text(ulb_chunk)
            if ulb_bytes is nothing then
                give back -1
            end
            set ulb_total to ulb_total + length(ulb_bytes)
            if ulb_total is greater than max_bytes then
                give back -2
            end
            set ulb_index to ulb_index + ulb_chunk_len
        end
        give back ulb_total
    end

    to _dtp_fail(reason)
        set fail_location to _dtp_location()
        _dtp_reset_state()
        assert(no, "data_toml_parse: " + reason + fail_location)
        // Defense in depth: assertions can be disabled in production builds.
        // Indexing an empty list raises unconditionally, so callers can never
        // continue with reset parser state after a validation failure.
        set df_fail_guard to [][0]
        give back df_fail_guard
    end

    to _dtp_capability_fail()
        // Raise without resetting module state: an outer call may still own it.
        assert(no, "data_toml_parse: invalid internal TOML capability")
        set cf_guard to [][0]
        give back cf_guard
    end

    to _dtp_require_active_call_context()
        // Zero-argument gate for heavy/internal state helpers that are invoked
        // from many active-call internals. Direct module-name calls when no
        // capability-guarded public call owns parser state fail closed.
        if _dtp_call_busy is not yes or _dtp_call_token is nothing then
            _dtp_capability_fail()
        end
        if _dtp_secret_ready is not yes or not is_text(_dtp_internal_secret) then
            _dtp_capability_fail()
        end
        give back nothing
    end

    to _dtp_copy_state_value(value)
        _dtp_require_active_call_context()
        // Iterative, bounded, cycle-safe deep copy for parser state snapshots.
        // A hostile or accidentally cyclic state value must never recurse
        // without limit or overflow the host stack; shared node and depth
        // budgets fail closed cleanly before any partial result is returned.
        set csv_stack to collections.deque([{kind: "visit", value: value, depth: 0, ancestors: nothing}])
        set csv_results to collections.deque()
        // Reservation-based accounting: a node is counted when its visit task
        // is queued, before any sibling tasks are pushed or allocated.
        set csv_nodes to 1
        if csv_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
            _dtp_fail("TOML state copy exceeds maximum supported size")
        end
        while length(csv_stack) is greater than 0
            set csv_popped to collections.pop_right(csv_stack)
            set csv_stack to csv_popped.deque
            set csv_task to csv_popped.value
            if csv_task.kind is "visit" then
                if csv_task.depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML state copy exceeds maximum depth")
                end
                set csv_value to csv_task.value
                set csv_next_ancestors to nothing
                if is_list(csv_value) or is_record(csv_value) then
                    set csv_seen to csv_task.ancestors
                    if csv_seen is not nothing then
                        set csv_seen_index to 0
                        while csv_seen_index < length(csv_seen)
                            if csv_seen[csv_seen_index] is csv_value then
                                _dtp_fail("TOML state copy detected a cycle")
                            end
                            set csv_seen_index to csv_seen_index + 1
                        end
                    end
                    set csv_next_ancestors to [csv_value]
                    if csv_seen is not nothing then
                        for each csv_ancestor in csv_seen
                            append("csv_next_ancestors", csv_ancestor)
                        end
                    end
                end
                if is_list(csv_value) then
                    set csv_count to length(csv_value)
                    if csv_nodes + csv_count is greater than DTP_MAX_TRAVERSAL_NODES then
                        _dtp_fail("TOML state copy exceeds maximum supported size")
                    end
                    set csv_nodes to csv_nodes + csv_count
                    set csv_stack to collections.push_right(csv_stack, {kind: "list", count: csv_count})
                    set csv_index to csv_count - 1
                    while csv_index is greater than or equal to 0
                        set csv_stack to collections.push_right(csv_stack, {kind: "visit", value: csv_value[csv_index], depth: csv_task.depth + 1, ancestors: csv_next_ancestors})
                        set csv_index to csv_index - 1
                    end
                else if is_record(csv_value) then
                    set csv_record_keys to keys(csv_value)
                    if length(csv_record_keys) is 2 and contains(csv_record_keys, "entries") and contains(csv_record_keys, "factory") then
                        set csv_entries to collections.field(csv_value, "entries")
                        if not is_list(csv_entries) then
                            _dtp_fail("invalid internal TOML state")
                        end
                        set csv_count to length(csv_entries)
                        if csv_nodes + csv_count * 2 is greater than DTP_MAX_TRAVERSAL_NODES then
                            _dtp_fail("TOML state copy exceeds maximum supported size")
                        end
                        set csv_nodes to csv_nodes + csv_count * 2
                        set csv_stack to collections.push_right(csv_stack, {kind: "map", count: csv_count, factory: collections.field(csv_value, "factory")})
                        set csv_index to csv_count - 1
                        while csv_index is greater than or equal to 0
                            set csv_entry to csv_entries[csv_index]
                            if not is_list(csv_entry) or length(csv_entry) is not 2 then
                                _dtp_fail("invalid internal TOML state")
                            end
                            set csv_stack to collections.push_right(csv_stack, {kind: "visit", value: csv_entry[1], depth: csv_task.depth + 1, ancestors: csv_next_ancestors})
                            set csv_stack to collections.push_right(csv_stack, {kind: "visit", value: csv_entry[0], depth: csv_task.depth + 1, ancestors: csv_next_ancestors})
                            set csv_index to csv_index - 1
                        end
                    else
                        set csv_count to length(csv_record_keys)
                        if csv_nodes + csv_count is greater than DTP_MAX_TRAVERSAL_NODES then
                            _dtp_fail("TOML state copy exceeds maximum supported size")
                        end
                        set csv_nodes to csv_nodes + csv_count
                        set csv_stack to collections.push_right(csv_stack, {kind: "record", names: csv_record_keys, count: csv_count})
                        set csv_index to csv_count - 1
                        while csv_index is greater than or equal to 0
                            set csv_stack to collections.push_right(csv_stack, {kind: "visit", value: collections.field(csv_value, csv_record_keys[csv_index]), depth: csv_task.depth + 1, ancestors: csv_next_ancestors})
                            set csv_index to csv_index - 1
                        end
                    end
                else
                    set csv_results to collections.push_right(csv_results, csv_value)
                end
            else if csv_task.kind is "list" then
                set csv_collected to []
                set csv_index to 0
                while csv_index < csv_task.count
                    set csv_popped_result to collections.pop_right(csv_results)
                    append("csv_collected", csv_popped_result.value)
                    set csv_results to csv_popped_result.deque
                    set csv_index to csv_index + 1
                end
                set csv_items to []
                set csv_index to csv_task.count - 1
                while csv_index is greater than or equal to 0
                    append("csv_items", csv_collected[csv_index])
                    set csv_index to csv_index - 1
                end
                set csv_results to collections.push_right(csv_results, csv_items)
            else if csv_task.kind is "record" then
                set csv_collected to []
                set csv_index to 0
                while csv_index < csv_task.count
                    set csv_popped_result to collections.pop_right(csv_results)
                    append("csv_collected", csv_popped_result.value)
                    set csv_results to csv_popped_result.deque
                    set csv_index to csv_index + 1
                end
                set csv_values to []
                set csv_index to csv_task.count - 1
                while csv_index is greater than or equal to 0
                    append("csv_values", csv_collected[csv_index])
                    set csv_index to csv_index - 1
                end
                set csv_results to collections.push_right(csv_results, collections.namedtuple(csv_task.names, csv_values))
            else if csv_task.kind is "map" then
                set csv_collected to []
                set csv_pair_count to csv_task.count * 2
                set csv_index to 0
                while csv_index < csv_pair_count
                    set csv_popped_result to collections.pop_right(csv_results)
                    append("csv_collected", csv_popped_result.value)
                    set csv_results to csv_popped_result.deque
                    set csv_index to csv_index + 1
                end
                set csv_pairs to []
                set csv_index to csv_pair_count - 1
                while csv_index is greater than or equal to 0
                    append("csv_pairs", csv_collected[csv_index])
                    set csv_index to csv_index - 1
                end
                set csv_map to collections.defaultdict(csv_task.factory)
                set csv_index to 0
                while csv_index < csv_task.count
                    set csv_map to collections.put(csv_map, csv_pairs[csv_index * 2], csv_pairs[csv_index * 2 + 1])
                    set csv_index to csv_index + 1
                end
                set csv_results to collections.push_right(csv_results, csv_map)
            end
        end
        set csv_final to collections.pop_right(csv_results)
        give back csv_final.value
    end

    to _dtp_parse_budget_check()
        if _dtp_active is not yes then
            give back nothing
        end
        if _dtp_parse_work is greater than DTP_MAX_PARSE_WORK then
            _dtp_fail("TOML parse work exceeds maximum supported size")
        end
        if _dtp_parse_nodes is greater than DTP_MAX_PARSE_NODES then
            _dtp_fail("TOML document node count exceeds maximum supported size")
        end
        give back nothing
    end

    to _dtp_parse_charge(amount)
        if _dtp_active is not yes then
            give back nothing
        end
        set _dtp_parse_work to _dtp_parse_work + amount
        // Enforce budgets incrementally during speculative flat-array attempts
        // too: a hostile array prefix must abort as soon as it crosses a limit
        // instead of parsing to completion before the post-attempt check.
        _dtp_parse_budget_check()
        give back nothing
    end

    to _dtp_lookup_work_check(work)
        if work is greater than DTP_MAX_LOOKUP_WORK then
            _dtp_fail("TOML lookup exceeds maximum supported work")
        end
        give back nothing
    end

    to _dtp_parse_node_charge()
        if _dtp_active is not yes then
            give back nothing
        end
        set _dtp_parse_nodes to _dtp_parse_nodes + 1
        _dtp_parse_budget_check()
        give back nothing
    end

    to _dtp_empty_record()
        give back collections.namedtuple([], [])
    end

    to _dtp_byte_len(value)
        if not is_text(value) then
            _dtp_fail("text is not valid UTF-8")
        end
        // Validate and count UTF-8 bytes in bounded chunks before allocating
        // any byte view. Checking only the character count first allowed a
        // multi-byte string up to DTP_MAX_PATH_TEXT_LENGTH characters to
        // allocate ~4x that many bytes before callers enforced the byte cap.
        set bl_len to _dtp_utf8_len_bounded(value, DTP_MAX_PATH_TEXT_LENGTH)
        if bl_len is -2 then
            _dtp_fail("text exceeds maximum supported size")
        end
        if bl_len is less than 0 then
            _dtp_fail("text is not valid UTF-8")
        end
        give back bl_len
    end

    to _dtp_utf8_len(character)
        if not is_text(character) then
            _dtp_fail("text is not valid UTF-8")
        end
        set ul_bytes to might fail bytes.from_text(character)
        if ul_bytes is nothing then
            _dtp_fail("text is not valid UTF-8")
        end
        give back length(ul_bytes)
    end

    to _dtp_excerpt(value)
        set ex_text to ""
        if value is not nothing then
            if is_text(value) then
                set ex_text to value
            else
                // Never call generic to_text on arbitrary composites/objects:
                // render only a short bounded type label for diagnostics.
                set ex_type to type_of(value)
                if is_text(ex_type) and length(ex_type) is less than or equal to 64 then
                    set ex_text to "<" + ex_type + ">"
                else
                    set ex_text to "<non-text>"
                end
            end
        end
        set ex_hex to "0123456789abcdef"
        set ex_parts to []
        set ex_index to 0
        set ex_limit to 64
        set ex_encoded to 0
        set ex_truncated to no
        while ex_index is less than length(ex_text)
            if ex_index is greater than or equal to ex_limit or ex_encoded is greater than or equal to 160 then
                set ex_truncated to yes
                break
            end
            set ex_character to text.slice(ex_text, ex_index, 1)
            set ex_piece to ""
            set ex_char_bytes to might fail bytes.from_text(ex_character)
            if ex_char_bytes is nothing then
                give back "<invalid utf-8>"
            end
            set ex_code to 0
            set ex_escape_control to no
            if length(ex_char_bytes) is 1 then
                set ex_code to ex_char_bytes[0]
            else if length(ex_char_bytes) is 2 then
                set ex_code to (ex_char_bytes[0] - 192) * 64 + (ex_char_bytes[1] - 128)
            else if length(ex_char_bytes) is 3 then
                set ex_code to (ex_char_bytes[0] - 224) * 4096 + (ex_char_bytes[1] - 128) * 64 + (ex_char_bytes[2] - 128)
            else if length(ex_char_bytes) is 4 then
                set ex_code to (ex_char_bytes[0] - 240) * 262144 + (ex_char_bytes[1] - 128) * 4096 + (ex_char_bytes[2] - 128) * 64 + (ex_char_bytes[3] - 128)
            end
            // Escape C0/C1/DEL and Unicode line/format/bidi controls so
            // hostile tokens cannot inject terminal escapes or log forgery
            // characters into exception messages.
            // Escape C0/C1/DEL, Unicode line/paragraph separators, all
            // general-category Cf format characters (soft hyphen, Arabic
            // letter mark/prepended marks, Syriac abbreviation mark, Mongolian
            // vowel separator U+180E, zero-width/bidi controls, BOM, interlinear
            // annotation anchors, tag characters U+E0000-U+E007F), variation
            // selectors, surrogate code points and the deprecated format block.
            if (ex_code is greater than or equal to 128 and ex_code is less than or equal to 159) or ex_code is 173 or ex_code is 1564 or ex_code is 3840 or (ex_code is greater than or equal to 1536 and ex_code is less than or equal to 1541) or ex_code is 1757 or ex_code is 1807 or (ex_code is greater than or equal to 2192 and ex_code is less than or equal to 2193) or ex_code is 2274 or ex_code is 6158 or (ex_code is greater than or equal to 8192 and ex_code is less than or equal to 8207) or (ex_code is greater than or equal to 8232 and ex_code is less than or equal to 8238) or (ex_code is greater than or equal to 8288 and ex_code is less than or equal to 8303) or (ex_code is greater than or equal to 65024 and ex_code is less than or equal to 65039) or (ex_code is greater than or equal to 65216 and ex_code is less than or equal to 65219) or ex_code is 65279 or (ex_code is greater than or equal to 65529 and ex_code is less than or equal to 65531) or (ex_code is greater than or equal to 55296 and ex_code is less than or equal to 57343) or ex_code is 69821 or ex_code is 69837 or (ex_code is greater than or equal to 78896 and ex_code is less than or equal to 78911) or (ex_code is greater than or equal to 113824 and ex_code is less than or equal to 113827) or (ex_code is greater than or equal to 119155 and ex_code is less than or equal to 119162) or (ex_code is greater than or equal to 917504 and ex_code is less than or equal to 917631) or (ex_code is greater than or equal to 917760 and ex_code is less than or equal to 917999) then
                set ex_escape_control to yes
            end
            if ex_character is "\\" then
                set ex_piece to "\\\\"
            else if ex_character is "'" then
                set ex_piece to "\\'"
            else if ex_character is "\"" then
                set ex_piece to "\\\""
            else if ex_character is "\n" then
                set ex_piece to "\\n"
            else if ex_character is "\r" then
                set ex_piece to "\\r"
            else if ex_character is "\t" then
                set ex_piece to "\\t"
            else if ex_code is less than 32 or ex_code is 127 then
                set ex_piece to "\\x" + text.slice(ex_hex, floor(ex_code / 16), 1) + text.slice(ex_hex, ex_code % 16, 1)
            else if ex_escape_control is yes then
                if ex_code is less than or equal to 65535 then
                    set ex_piece to "\\u" + text.slice(ex_hex, floor(ex_code / 4096) % 16, 1) + text.slice(ex_hex, floor(ex_code / 256) % 16, 1) + text.slice(ex_hex, floor(ex_code / 16) % 16, 1) + text.slice(ex_hex, ex_code % 16, 1)
                else
                    set ex_piece to "\\U" + text.slice(ex_hex, floor(ex_code / 268435456) % 16, 1) + text.slice(ex_hex, floor(ex_code / 16777216) % 16, 1) + text.slice(ex_hex, floor(ex_code / 1048576) % 16, 1) + text.slice(ex_hex, floor(ex_code / 65536) % 16, 1) + text.slice(ex_hex, floor(ex_code / 4096) % 16, 1) + text.slice(ex_hex, floor(ex_code / 256) % 16, 1) + text.slice(ex_hex, floor(ex_code / 16) % 16, 1) + text.slice(ex_hex, ex_code % 16, 1)
                end
            else
                set ex_piece to ex_character
            end
            append("ex_parts", ex_piece)
            set ex_encoded to ex_encoded + length(ex_piece)
            set ex_index to ex_index + 1
        end
        set ex_result to text.join(ex_parts, "")
        if ex_truncated is yes then
            set ex_result to ex_result + "..."
        end
        give back ex_result
    end

    to _dtp_hex_to_bytes(hex_text)
        if not is_text(hex_text) then
            give back nothing
        end
        if length(hex_text) % 2 is not 0 then
            give back nothing
        end
        set hb_result to nothing
        try
            set hb_result to hex.decode(lowercase(hex_text))
        catch problem
            set hb_result to nothing
        end
        if not is_list(hb_result) then
            give back nothing
        end
        set hb_index to 0
        while hb_index < length(hb_result)
            set hb_byte to hb_result[hb_index]
            if not is_number(hb_byte) or hb_byte < 0 or hb_byte > 255 or hb_byte is not floor(hb_byte) then
                give back nothing
            end
            set hb_index to hb_index + 1
        end
        give back hb_result
    end

    to _dtp_byte_xor(left, right)
        set bx_result to 0
        set bx_bit to 1
        set bx_left to left
        set bx_right to right
        while bx_bit <= 128
            if (bx_left % 2) is not (bx_right % 2) then
                set bx_result to bx_result + bx_bit
            end
            set bx_left to floor(bx_left / 2)
            set bx_right to floor(bx_right / 2)
            set bx_bit to bx_bit * 2
        end
        give back bx_result
    end

    to _dtp_valid_byte_list(value, max_length)
        // Validate every byte before any arithmetic/chaining: only finite
        // integral numbers in [0, 255] are accepted.
        if not is_list(value) then
            give back no
        end
        if length(value) is greater than max_length then
            give back no
        end
        set vbl_index to 0
        while vbl_index is less than length(value)
            if not _dtp_state_number_ok(value[vbl_index], 0, 255) then
                give back no
            end
            set vbl_index to vbl_index + 1
        end
        give back yes
    end

    to _dtp_hmac_sha256_hex(key_bytes, message)
        // Standard RFC 2104 HMAC-SHA-256 over byte lists / UTF-8 text bytes.
        // Caller-supplied key utility with no process secret and no parser
        // global mutation; fails closed (nothing) on malformed/oversized input.
        if not is_list(key_bytes) then
            give back nothing
        end
        if length(key_bytes) is 0 then
            give back nothing
        end
        if not _dtp_valid_byte_list(key_bytes, DTP_MAX_AUTH_MESSAGE_BYTES) then
            give back nothing
        end
        if is_text(message) then
            if length(message) is greater than DTP_MAX_AUTH_MESSAGE_BYTES then
                give back nothing
            end
            if _dtp_utf8_len_bounded(message, DTP_MAX_AUTH_MESSAGE_BYTES) is less than 0 then
                give back nothing
            end
        else if is_list(message) then
            if not _dtp_valid_byte_list(message, DTP_MAX_AUTH_MESSAGE_BYTES) then
                give back nothing
            end
        else
            give back nothing
        end
        set hm_key to key_bytes
        if length(hm_key) is greater than 64 then
            set hm_hashed_key to nothing
            try
                set hm_hashed_key to _dtp_hex_to_bytes(hash_sha256(hm_key))
            catch problem
                set hm_hashed_key to nothing
            end
            if hm_hashed_key is nothing then
                give back nothing
            end
            set hm_key to hm_hashed_key
        end
        set hm_pad to []
        set hm_index to 0
        while hm_index < 64
            if hm_index < length(hm_key) then
                append("hm_pad", hm_key[hm_index])
            else
                append("hm_pad", 0)
            end
            set hm_index to hm_index + 1
        end
        set hm_inner_key to []
        set hm_outer_key to []
        set hm_index to 0
        while hm_index < 64
            append("hm_inner_key", _dtp_byte_xor(hm_pad[hm_index], 54))
            append("hm_outer_key", _dtp_byte_xor(hm_pad[hm_index], 92))
            set hm_index to hm_index + 1
        end
        set hm_message_bytes to message
        if is_text(message) then
            set hm_message_bytes to might fail bytes.from_text(message)
            if hm_message_bytes is nothing then
                give back nothing
            end
            if length(hm_message_bytes) is greater than DTP_MAX_AUTH_MESSAGE_BYTES then
                give back nothing
            end
        end
        if not is_list(hm_message_bytes) or not _dtp_valid_byte_list(hm_message_bytes, DTP_MAX_AUTH_MESSAGE_BYTES) then
            give back nothing
        end
        set hm_inner_digest to nothing
        try
            set hm_inner_digest to _dtp_hex_to_bytes(hash_sha256(chain(hm_inner_key, hm_message_bytes)))
        catch problem
            set hm_inner_digest to nothing
        end
        if hm_inner_digest is nothing then
            give back nothing
        end
        set hm_outer_digest to nothing
        try
            set hm_outer_digest to hash_sha256(chain(hm_outer_key, hm_inner_digest))
        catch problem
            set hm_outer_digest to nothing
        end
        if not is_text(hm_outer_digest) or length(hm_outer_digest) is not 64 then
            give back nothing
        end
        give back lowercase(hm_outer_digest)
    end

    to _dtp_const_eq_text(left, right)
        // Compare fixed-size SHA-256 digests in constant time so no loop or
        // branch depends on the secret operand's length or content. Input
        // length is public metadata: oversized attacker text is rejected by
        // the documented public DTP_MAX_AUTH_TEXT_LENGTH bound before any
        // byte allocation, while internal capabilities/frames/digests are
        // fixed-width values minted by this module.
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if _dtp_utf8_len_bounded(left, DTP_MAX_AUTH_TEXT_LENGTH) is less than 0 then
            give back no
        end
        if _dtp_utf8_len_bounded(right, DTP_MAX_AUTH_TEXT_LENGTH) is less than 0 then
            give back no
        end
        set ce_left_hash to nothing
        try
            set ce_left_hash to hash_sha256(left)
        catch problem
            set ce_left_hash to nothing
        end
        set ce_right_hash to nothing
        try
            set ce_right_hash to hash_sha256(right)
        catch problem
            set ce_right_hash to nothing
        end
        if not is_text(ce_left_hash) or not is_text(ce_right_hash) then
            give back no
        end
        if length(ce_left_hash) is not 64 or length(ce_right_hash) is not 64 then
            give back no
        end
        set ce_left to _dtp_hex_to_bytes(lowercase(ce_left_hash))
        set ce_right to _dtp_hex_to_bytes(lowercase(ce_right_hash))
        if not is_list(ce_left) or not is_list(ce_right) then
            give back no
        end
        if length(ce_left) is not 32 or length(ce_right) is not 32 then
            give back no
        end
        set ce_accum to 0
        set ce_index to 0
        while ce_index < 32
            set ce_delta to ce_left[ce_index] - ce_right[ce_index]
            set ce_accum to ce_accum + ce_delta * ce_delta
            set ce_index to ce_index + 1
        end
        if ce_accum is 0 then
            give back yes
        end
        give back no
    end

    // Hash salts and private marker field names are derived exclusively from
    // the OS-CSPRNG capability secret in _dtp_ensure_secret/_dtp_derive_hash_salts.
    // These defaults are replaced before any authenticated wrapper/builder
    // operation can run; if entropy is unavailable the module fails closed.
    set _dtp_hash_seed to 1
    set _dtp_hash_base to 257
    set _dtp_hash_mul to 263
    set _dtp_hash_serial to 0
    set _dtp_field_nonce to 0
    set _dtp_wrapper_field to "dtpw_uninitialized"
    set _dtp_builder_field to "dtpb_uninitialized"
    set _dtp_array_field to "dtpa_uninitialized"
    set _dtp_array_tag to ""
    // Private capability values. Wrapper tags are keyed HMAC-SHA-256 MACs over
    // the exact (kind, value, raw) content and marker namespace, and builder
    // tags are keyed HMAC-SHA-256 digests too. The secret and marker field
    // names live only in module-private state and are never returned by any
    // callable; minting entry points additionally require the parse-phase
    // capability. Wrapper authentication is stateless: no wrapper payloads
    // are retained across parses, so arbitrary parsing cannot grow a
    // module-global cache. Entropy comes from the OS CSPRNG (uuid.generate);
    // if it is unavailable we fail closed at every wrapper/auth entry point
    // instead of falling back to a predictable constant.
    set _dtp_internal_secret to nothing
    set _dtp_internal_secret_bytes to nothing
    set _dtp_secret_ready to no
    set _dtp_secret_initialized to no
    set _dtp_builder_tag to ""
    set _dtp_hmac_ipad_bytes to []
    set _dtp_hmac_opad_bytes to []
    set _dtp_builder_tag_bytes to []

    to _dtp_derive_hash_salts(capability)
        // Derive per-parse hash salts from the CSPRNG capability secret and a
        // fresh CSPRNG nonce. No predictable time/random state or simple seed
        // displacement is ever used for bucket placement. Direct callers
        // cannot rotate global hash salts without the module-private capability.
        if _dtp_secret_ready is not yes or not is_text(_dtp_internal_secret) then
            _dtp_capability_fail()
        end
        if not is_text(capability) then
            _dtp_capability_fail()
        end
        if not _dtp_const_eq_text(capability, _dtp_internal_secret) then
            _dtp_capability_fail()
        end
        set dhs_nonce to nothing
        try
            set dhs_nonce to uuid.generate()
        catch problem
            set dhs_nonce to nothing
        end
        if not is_text(dhs_nonce) or dhs_nonce is "" then
            give back no
        end
        set dhs_digest to nothing
        try
            set dhs_digest to hash_sha256("dtp-hash-salt-v3:" + _dtp_internal_secret + ":" + to_text(_dtp_hash_serial) + ":" + dhs_nonce)
        catch problem
            set dhs_digest to nothing
        end
        if not is_text(dhs_digest) or length(dhs_digest) is not 64 then
            give back no
        end
        set dhs_bytes to _dtp_hex_to_bytes(lowercase(dhs_digest))
        if not is_list(dhs_bytes) or length(dhs_bytes) is not 32 then
            give back no
        end
        set dhs_seed to 1 + ((dhs_bytes[0] * 65536 + dhs_bytes[1] * 256 + dhs_bytes[2]) % 2147483646)
        set dhs_base to 257 + ((dhs_bytes[3] * 65536 + dhs_bytes[4] * 256 + dhs_bytes[5]) % 3920000)
        set dhs_mul to 257 + ((dhs_bytes[6] * 65536 + dhs_bytes[7] * 256 + dhs_bytes[8]) % 3920000)
        set _dtp_hash_seed to dhs_seed
        set _dtp_hash_base to dhs_base
        set _dtp_hash_mul to dhs_mul
        give back yes
    end

    to _dtp_capability_valid(capability)
        if _dtp_secret_ready is not yes then
            give back no
        end
        if not is_text(capability) then
            give back no
        end
        if not is_text(_dtp_internal_secret) then
            give back no
        end
        give back _dtp_const_eq_text(capability, _dtp_internal_secret)
    end

    to _dtp_frame_valid(frame)
        if _dtp_call_busy is not yes then
            give back no
        end
        if not is_text(frame) then
            give back no
        end
        if not is_text(_dtp_call_token) then
            give back no
        end
        give back _dtp_const_eq_text(frame, _dtp_call_token)
    end

    to _dtp_require_active_call(capability, frame)
        // Snapshot/restore mutate module-global parser state and are only
        // valid inside a capability-guarded public call. Both the module
        // capability and the per-call frame must match the active call;
        // direct module calls cannot mint either secret value.
        if not _dtp_capability_valid(capability) then
            _dtp_capability_fail()
        end
        if not _dtp_frame_valid(frame) then
            _dtp_capability_fail()
        end
        give back nothing
    end

    to _dtp_snapshot_state(capability, frame)
        _dtp_require_active_call(capability, frame)
        // Hash seed/serial are process-level hardening state and intentionally
        // excluded: parse calls advance them and that must survive restore.
        // Every mutable parser state container is deep-copied so later
        // speculative in-place mutation cannot leak through the snapshot.
        give back [_dtp_source, _dtp_copy_state_value(_dtp_chars), _dtp_pos, _dtp_total, _dtp_copy_state_value(_dtp_out_lines), _dtp_build_size, _dtp_out_size, _dtp_active, _dtp_copy_state_value(_dtp_char_sizes), _dtp_copy_state_value(_dtp_prefix_ids), _dtp_copy_state_value(_dtp_prefix_values), _dtp_prefix_serial, _dtp_copy_state_value(_dtp_source_bytes), _dtp_ascii_source, _dtp_parse_nodes, _dtp_parse_work, _dtp_bom_offset, _dtp_speculative, _dtp_copy_state_value(_dtp_key_registry), _dtp_auth_work, _dtp_copy_state_value(_dtp_bare_slots), _dtp_bare_slot_seed, _dtp_copy_state_value(_dtp_ascii_chars), _dtp_cycle_work_left]
    end

    to _dtp_end_call(capability, frame)
        // A direct call cannot release another call's guard: both the private
        // capability and the per-call frame token must match.
        if not _dtp_capability_valid(capability) then
            _dtp_capability_fail()
        end
        if not _dtp_frame_valid(frame) then
            _dtp_capability_fail()
        end
        set _dtp_call_busy to no
        set _dtp_call_token to nothing
        give back nothing
    end

    to _dtp_busy_fail()
        // Raise without resetting module state: the outer call still owns it.
        assert(no, "data_toml_parse: concurrent or reentrant TOML API call is not supported")
        set bf_guard to [][0]
        give back bf_guard
    end

    to _dtp_begin_call(capability)
        // Guard the public API with an unforgeable module-private capability
        // and mint a fresh per-call frame token. Direct module calls without
        // the capability fail closed and never touch the busy lock.
        if not _dtp_capability_valid(capability) then
            _dtp_capability_fail()
        end
        if _dtp_call_busy is yes then
            _dtp_busy_fail()
        end
        set _dtp_call_serial to _dtp_call_serial + 1
        set _dtp_call_token to _dtp_internal_secret + ":" + to_text(_dtp_call_serial)
        set _dtp_call_busy to yes
        give back _dtp_call_token
    end

    to _dtp_hmac_secret_hex(message, capability)
        // Fast path for the process-private HMAC key whose ipad/opad blocks
        // are precomputed once when the CSPRNG secret is derived. The private
        // capability check keeps this helper from acting as an external MAC
        // oracle even though module-prefixed names are callable in Redblue.
        if not is_text(capability) then
            give back nothing
        end
        if _dtp_secret_ready is not yes or not is_text(_dtp_internal_secret) then
            give back nothing
        end
        if not _dtp_const_eq_text(capability, _dtp_internal_secret) then
            give back nothing
        end
        if is_text(message) then
            if length(message) is greater than DTP_MAX_AUTH_MESSAGE_BYTES then
                give back nothing
            end
            if _dtp_utf8_len_bounded(message, DTP_MAX_AUTH_MESSAGE_BYTES) is less than 0 then
                give back nothing
            end
        end
        set hs_message_bytes to message
        if is_text(message) then
            set hs_message_bytes to might fail bytes.from_text(message)
            if hs_message_bytes is nothing then
                give back nothing
            end
        end
        if not is_list(hs_message_bytes) or not _dtp_valid_byte_list(hs_message_bytes, DTP_MAX_AUTH_MESSAGE_BYTES) then
            give back nothing
        end
        set hs_inner to nothing
        try
            set hs_inner to _dtp_hex_to_bytes(hash_sha256(chain(_dtp_hmac_ipad_bytes, hs_message_bytes)))
        catch problem
            set hs_inner to nothing
        end
        if hs_inner is nothing then
            give back nothing
        end
        set hs_outer to nothing
        try
            set hs_outer to hash_sha256(chain(_dtp_hmac_opad_bytes, hs_inner))
        catch problem
            set hs_outer to nothing
        end
        if not is_text(hs_outer) or length(hs_outer) is not 64 then
            give back nothing
        end
        give back lowercase(hs_outer)
    end

    to _dtp_ensure_secret(capability)
        // Lazily derive the process-private wrapper key from the OS CSPRNG.
        // Only public API entry points pass the process-private bootstrap
        // capability minted at module load; direct module calls without it
        // fail closed instead of forcing secret initialization or rotating
        // global state. Missing entropy leaves the module unready.
        if not is_text(capability) or not is_text(_dtp_bootstrap_capability) then
            _dtp_capability_fail()
        end
        if not _dtp_const_eq_text(capability, _dtp_bootstrap_capability) then
            _dtp_capability_fail()
        end
        if _dtp_secret_initialized is yes and _dtp_secret_ready is yes then
            give back nothing
        end
        // Never mark initialization complete until every derivation stage has
        // succeeded. A transient CSPRNG/hash failure leaves this false so a
        // later call retries instead of permanently bricking the module.
        set _dtp_secret_initialized to no
        set _dtp_internal_secret to nothing
        set _dtp_internal_secret_bytes to nothing
        set _dtp_secret_ready to no
        set _dtp_builder_tag to ""
        set _dtp_builder_tag_bytes to []
        set _dtp_hmac_ipad_bytes to []
        set _dtp_hmac_opad_bytes to []
        set es_samples to []
        set es_attempt to 0
        while es_attempt < 8 and length(es_samples) < 3
            set es_candidate to nothing
            try
                set es_candidate to uuid.generate()
            catch problem
                set es_candidate to nothing
            end
            if is_text(es_candidate) and length(es_candidate) >= 32 then
                if not contains(es_samples, es_candidate) then
                    append("es_samples", es_candidate)
                end
            end
            set es_attempt to es_attempt + 1
        end
        if length(es_samples) is 3 then
            set es_secret_candidate to nothing
            try
                set es_secret_candidate to hash_sha256("dtp-v3-csprng-key:" + text.join(es_samples, "|"))
            catch problem
                set es_secret_candidate to nothing
            end
            if is_text(es_secret_candidate) and length(es_secret_candidate) is 64 then
                set es_bytes to _dtp_hex_to_bytes(lowercase(es_secret_candidate))
                if es_bytes is not nothing and length(es_bytes) is 32 then
                    set _dtp_internal_secret to lowercase(es_secret_candidate)
                    set _dtp_internal_secret_bytes to es_bytes
                    set _dtp_secret_ready to yes
                end
            end
        end
        if _dtp_secret_ready is yes then
            set es_pad to []
            set es_pad_index to 0
            while es_pad_index < 64
                if es_pad_index < length(_dtp_internal_secret_bytes) then
                    append("es_pad", _dtp_internal_secret_bytes[es_pad_index])
                else
                    append("es_pad", 0)
                end
                set es_pad_index to es_pad_index + 1
            end
            set es_ipad to []
            set es_opad to []
            set es_pad_index to 0
            while es_pad_index < 64
                append("es_ipad", _dtp_byte_xor(es_pad[es_pad_index], 54))
                append("es_opad", _dtp_byte_xor(es_pad[es_pad_index], 92))
                set es_pad_index to es_pad_index + 1
            end
            set _dtp_hmac_ipad_bytes to es_ipad
            set _dtp_hmac_opad_bytes to es_opad
            // Derive private marker names and the initial dictionary/map hash
            // salts from the OS-CSPRNG secret instead of time/weak RNG so
            // chosen-key collision attacks cannot predict bucket placement or
            // forge internal marker names.
            set es_marker_digest to nothing
            try
                set es_marker_digest to hash_sha256("dtp-markers-v2:" + _dtp_internal_secret)
            catch problem
                set es_marker_digest to nothing
            end
            if is_text(es_marker_digest) and length(es_marker_digest) is 64 then
                set _dtp_wrapper_field to "dtpw_" + text.slice(es_marker_digest, 0, 16)
                set _dtp_builder_field to "dtpb_" + text.slice(es_marker_digest, 16, 16)
                set _dtp_array_field to "dtpa_" + text.slice(es_marker_digest, 32, 16)
                set _dtp_array_tag to "a2_" + text.slice(es_marker_digest, 48, 12)
            else
                set _dtp_internal_secret to nothing
                set _dtp_internal_secret_bytes to nothing
                set _dtp_secret_ready to no
                give back nothing
            end
            if _dtp_derive_hash_salts(_dtp_internal_secret) is not yes then
                set _dtp_internal_secret to nothing
                set _dtp_internal_secret_bytes to nothing
                set _dtp_secret_ready to no
                give back nothing
            end
            set es_builder_mac to _dtp_hmac_secret_hex("dtp-builder:" + _dtp_builder_field, _dtp_internal_secret)
            if is_text(es_builder_mac) and length(es_builder_mac) is 64 then
                set es_builder_bytes to _dtp_hex_to_bytes(es_builder_mac)
                if is_list(es_builder_bytes) and length(es_builder_bytes) is 32 then
                    // Pack the 32-byte HMAC digest into seven exact 40-bit
                    // integer chunks so fixed-width constant-time comparison
                    // stays cheap (7 iterations) on hot builder paths.
                    set es_chunks to []
                    set es_chunk_index to 0
                    while es_chunk_index < length(es_builder_bytes)
                        set es_chunk_value to 0
                        set es_chunk_count to 0
                        while es_chunk_count < 5 and es_chunk_index < length(es_builder_bytes)
                            set es_chunk_value to es_chunk_value * 256 + es_builder_bytes[es_chunk_index]
                            set es_chunk_index to es_chunk_index + 1
                            set es_chunk_count to es_chunk_count + 1
                        end
                        append("es_chunks", es_chunk_value)
                    end
                    if length(es_chunks) is 7 then
                        set _dtp_builder_tag to es_chunks
                        set _dtp_builder_tag_bytes to es_builder_bytes
                    else
                        set _dtp_builder_tag to ""
                        set _dtp_builder_tag_bytes to []
                    end
                else
                    set _dtp_builder_tag to ""
                    set _dtp_builder_tag_bytes to []
                end
            else
                set _dtp_builder_tag to ""
                set _dtp_builder_tag_bytes to []
            end
            if not is_list(_dtp_builder_tag) or length(_dtp_builder_tag) is not 7 then
                set _dtp_internal_secret to nothing
                set _dtp_internal_secret_bytes to nothing
                set _dtp_secret_ready to no
                set _dtp_builder_tag to ""
                set _dtp_builder_tag_bytes to []
                set _dtp_hmac_ipad_bytes to []
                set _dtp_hmac_opad_bytes to []
            end
        end
        if _dtp_secret_ready is yes and is_list(_dtp_builder_tag) and length(_dtp_builder_tag) is 7 then
            set _dtp_secret_initialized to yes
        else
            set _dtp_secret_initialized to no
        end
        give back nothing
    end

    to _dtp_const_eq_builder_tag(tag)
        // Fixed-width constant-time comparison of the process builder tag
        // against the precomputed private seven-chunk HMAC digest. Length is
        // public and fixed; equal-length lists compare all chunks after
        // validating every caller-supplied chunk as an integer in [0, 2^40).
        // Entire diff computation is wrapped so malformed external chunks
        // fail closed as "no" without leaking inconsistent error types.
        if _dtp_secret_ready is not yes then
            give back no
        end
        if not is_list(tag) then
            give back no
        end
        if length(tag) is not 7 or length(_dtp_builder_tag) is not 7 then
            give back no
        end
        set cbt_diff to 0
        set cbt_index to 0
        while cbt_index < 7
            set cbt_chunk to tag[cbt_index]
            if not is_number(cbt_chunk) then
                give back no
            end
            // Reject NaN/Infinity without the overhead of helper calls; both
            // fail the self-difference test. Then enforce the public 40-bit
            // integer chunk range before squaring so squaring cannot overflow.
            if cbt_chunk - cbt_chunk is not 0 then
                give back no
            end
            if cbt_chunk < 0 or cbt_chunk >= 1099511627776 then
                give back no
            end
            if cbt_chunk is not floor(cbt_chunk) then
                give back no
            end
            set cbt_expected to _dtp_builder_tag[cbt_index]
            if not is_number(cbt_expected) then
                give back no
            end
            set cbt_delta to cbt_chunk - cbt_expected
            if cbt_delta - cbt_delta is not 0 then
                give back no
            end
            set cbt_diff to cbt_diff + cbt_delta * cbt_delta
            set cbt_index to cbt_index + 1
        end
        if cbt_diff is 0 then
            give back yes
        end
        give back no
    end

    to _dtp_hash_text(key)
        _dtp_require_active_call_context()
        // Keys are text only. Never call generic to_text on arbitrary
        // composites (type aliasing/cycle/unbounded allocation hazard), and
        // bound UTF-8 bytes before conversion.
        if not is_text(key) then
            _dtp_fail("TOML keys must be text")
        end
        set ht_byte_len to _dtp_utf8_len_bounded(key, DTP_MAX_SLOT_TEXT_LENGTH)
        if ht_byte_len is -2 then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        if ht_byte_len is less than 0 then
            _dtp_fail("text is not valid UTF-8")
        end
        // No memoized hash cache: comparing candidate text entries was more
        // expensive than hashing for long keys.
        set ht_bytes to might fail bytes.from_text(key)
        if ht_bytes is nothing then
            _dtp_fail("text is not valid UTF-8")
        end
        _dtp_parse_charge(length(ht_bytes) + 1)
        set ht_hash to _dtp_hash_seed
        set ht_index to 0
        while ht_index is less than length(ht_bytes)
            set ht_hash to (ht_hash * _dtp_hash_base + ht_bytes[ht_index] + 1) % 2147483647
            set ht_index to ht_index + 1
        end
        set ht_hash to (ht_hash * _dtp_hash_mul + _dtp_hash_seed) % 2147483647
        give back ht_hash
    end

    to _dtp_map_slot(key)
        _dtp_require_active_call_context()
        // Maps are exact-key Redblue records. Slots require text keys without
        // coercing arbitrary composites (which would alias number 1 and text
        // "1" and could reach unbounded to_text on cyclic/huge inputs).
        if not is_text(key) then
            _dtp_fail("TOML keys must be text")
        end
        set ms_byte_len to _dtp_utf8_len_bounded(key, DTP_MAX_SLOT_TEXT_LENGTH)
        if ms_byte_len is -2 then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        if ms_byte_len is less than 0 then
            _dtp_fail("text is not valid UTF-8")
        end
        _dtp_parse_charge(ms_byte_len + 1)
        give back {key: key}
    end

    to _dtp_map_entry_missing(entry)
        _dtp_require_active_call_context()
        if entry is nothing then
            give back yes
        end
        if entry[0] is nothing then
            give back yes
        end
        give back no
    end

    to _dtp_map_lookup_slot(map_root, slot)
        _dtp_require_active_call_context()
        if map_root is nothing then
            give back nothing
        end
        set mls_value to nothing
        try
            set mls_value to collections.field(map_root.core, slot.key)
        catch problem
            give back nothing
        end
        if mls_value is nothing then
            give back nothing
        end
        give back [mls_value]
    end

    to _dtp_map_put_slot_status(map_root, slot, value)
        _dtp_require_active_call_context()
        set mps_key to slot.key
        if map_root is nothing then
            set mps_names to [mps_key]
            set mps_vals to [value]
            give back [no, {names: mps_names, vals: mps_vals, core: collections.namedtuple(mps_names, mps_vals)}]
        end
        set mps_present to no
        set mps_old to nothing
        try
            set mps_old to collections.field(map_root.core, mps_key)
            set mps_present to yes
        catch problem
            set mps_present to no
        end
        set mps_found to no
        if mps_present is yes and mps_old is not nothing then
            set mps_found to yes
        end
        if mps_present is yes then
            set mps_names to map_root.names
            set mps_vals to []
            set mps_index to 0
            _dtp_parse_charge(length(mps_names) + 1)
            while mps_index is less than length(mps_names)
                if mps_names[mps_index] is mps_key then
                    append("mps_vals", value)
                else
                    append("mps_vals", collections.field(map_root.core, mps_names[mps_index]))
                end
                set mps_index to mps_index + 1
            end
            give back [mps_found, {names: mps_names, vals: mps_vals, core: collections.namedtuple(mps_names, mps_vals)}]
        end
        // Redblue list assignment/append preserves value semantics, so the
        // new map snapshot never mutates an existing map's names/vals lists.
        set mps_names to map_root.names
        _dtp_parse_charge(length(mps_names) + 1)
        append("mps_names", mps_key)
        set mps_vals to map_root.vals
        append("mps_vals", value)
        give back [mps_found, {names: mps_names, vals: mps_vals, core: collections.namedtuple(mps_names, mps_vals)}]
    end

    to _dtp_map_add_slot_status(map_root, slot, value)
        _dtp_require_active_call_context()
        // Insert-only variant: when the key already exists the original map is
        // returned unchanged, avoiding a rebuild for set membership and for
        // builder membership where latest values live in the linked head.
        set mas_key to slot.key
        if map_root is nothing then
            set mas_names to [mas_key]
            set mas_vals to [value]
            give back [no, {names: mas_names, vals: mas_vals, core: collections.namedtuple(mas_names, mas_vals)}]
        end
        set mas_present to no
        set mas_old to nothing
        try
            set mas_old to collections.field(map_root.core, mas_key)
            set mas_present to yes
        catch problem
            set mas_present to no
        end
        if mas_present is yes then
            set mas_found to no
            if mas_old is not nothing then
                set mas_found to yes
            end
            give back [mas_found, map_root]
        end
        // Redblue list assignment/append preserves value semantics, so the
        // new map snapshot never mutates an existing map's names/vals lists.
        set mas_names to map_root.names
        _dtp_parse_charge(length(mas_names) + 1)
        append("mas_names", mas_key)
        set mas_vals to map_root.vals
        append("mas_vals", value)
        give back [no, {names: mas_names, vals: mas_vals, core: collections.namedtuple(mas_names, mas_vals)}]
    end

    to _dtp_map_put_slot(map_root, slot, value)
        _dtp_require_active_call_context()
        set mps_result to _dtp_map_put_slot_status(map_root, slot, value)
        give back mps_result[1]
    end

    to _dtp_map_lookup(map_root, key)
        _dtp_require_active_call_context()
        if map_root is nothing then
            give back nothing
        end
        give back _dtp_map_lookup_slot(map_root, _dtp_map_slot(key))
    end

    to _dtp_map_put(map_root, key, value)
        _dtp_require_active_call_context()
        set mp_slot to _dtp_map_slot(key)
        set mp_result to _dtp_map_put_slot_status(map_root, mp_slot, value)
        if _dtp_active is yes and mp_result[0] is no then
            _dtp_parse_node_charge()
        end
        give back mp_result[1]
    end

    to _dtp_require_parse_phase()
        if _dtp_active is not yes then
            _dtp_fail("internal parser capability is unavailable")
        end
        give back nothing
    end

    to _dtp_new_builder()
        _dtp_require_parse_phase()
        _dtp_parse_node_charge()
        give back collections.namedtuple([_dtp_builder_field, "head", "map"], [_dtp_builder_tag, nothing, nothing])
    end

    to _dtp_is_array_builder(value)
        if not is_record(value) then
            give back no
        end
        if _dtp_array_tag is "" then
            give back no
        end
        set iab_keys to keys(value)
        if length(iab_keys) is not 3 then
            give back no
        end
        if not contains(iab_keys, _dtp_array_field) or not contains(iab_keys, "tail") or not contains(iab_keys, "count") then
            give back no
        end
        set iab_tag to nothing
        try
            set iab_tag to collections.field(value, _dtp_array_field)
        catch problem
            give back no
        end
        if not is_text(iab_tag) or iab_tag is not _dtp_array_tag then
            give back no
        end
        give back yes
    end

    to _dtp_new_array_builder()
        _dtp_require_parse_phase()
        if _dtp_array_tag is "" then
            _dtp_fail("invalid internal TOML array")
        end
        give back collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, nothing, 0])
    end

    to _dtp_array_builder_count(array)
        give back collections.field(array, "count")
    end

    to _dtp_array_builder_last(array)
        set abl_count to _dtp_array_builder_count(array)
        if abl_count is less than 1 then
            _dtp_fail("an array table parent must be a table")
        end
        set abl_tail to collections.field(array, "tail")
        give back collections.field(abl_tail, "value")
    end

    to _dtp_array_builder_append(array, value)
        _dtp_parse_node_charge()
        set aba_old_tail to collections.field(array, "tail")
        set aba_tail to {value: value, prev: aba_old_tail}
        set aba_count to _dtp_array_builder_count(array) + 1
        give back collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, aba_tail, aba_count])
    end

    to _dtp_builder_shape_valid(value)
        if not is_record(value) then
            give back no
        end
        set bv_keys to keys(value)
        if length(bv_keys) is not 3 then
            give back no
        end
        for each bv_required in [_dtp_builder_field, "head", "map"]
            if not contains(bv_keys, bv_required) then
                give back no
            end
        end
        if _dtp_secret_ready is not yes then
            give back no
        end
        try
            set bv_tag to collections.field(value, _dtp_builder_field)
        catch problem
            give back no
        end
        if not _dtp_const_eq_builder_tag(bv_tag) then
            give back no
        end
        give back yes
    end

    to _dtp_is_builder(value)
        if not is_record(value) then
            give back no
        end
        if _dtp_secret_ready is not yes then
            give back no
        end
        set ib_tag to nothing
        try
            set ib_tag to collections.field(value, _dtp_builder_field)
        catch problem
            give back no
        end
        if _dtp_const_eq_builder_tag(ib_tag) then
            give back yes
        end
        give back no
    end

    to _dtp_builder_head(value)
        give back collections.field(value, "head")
    end

    to _dtp_builder_map(value)
        give back collections.field(value, "map")
    end

    to _dtp_builder_with(value, head, map_root)
        _dtp_require_parse_phase()
        give back collections.namedtuple([_dtp_builder_field, "head", "map"], [_dtp_builder_tag, head, map_root])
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

    to _dtp_builder_names_values(value)
        // Traverse the linked-order head once. Overwrites append an update
        // marker at the head instead of rebuilding the list; the original
        // insertion position is preserved and the latest value wins.
        set bnv_reversed to []
        set bnv_node to _dtp_builder_head(value)
        set bnv_has_update to no
        while bnv_node is not nothing
            append("bnv_reversed", bnv_node)
            if bnv_node.update is yes then
                set bnv_has_update to yes
            end
            set bnv_node to bnv_node.next
        end
        set bnv_updates to nothing
        if bnv_has_update is yes then
            set bnv_updates to collections.defaultdict(nothing)
            set bnv_index to length(bnv_reversed) - 1
            while bnv_index is greater than or equal to 0
                set bnv_node to bnv_reversed[bnv_index]
                if bnv_node.update is yes then
                    set bnv_updates to collections.put(bnv_updates, bnv_node.slot, bnv_node.value)
                end
                set bnv_index to bnv_index - 1
            end
        end
        set bnv_names to []
        set bnv_values to []
        set bnv_index to length(bnv_reversed) - 1
        while bnv_index is greater than or equal to 0
            set bnv_node to bnv_reversed[bnv_index]
            if bnv_node.update is no then
                append("bnv_names", bnv_node.key)
                if bnv_updates is nothing then
                    append("bnv_values", bnv_node.value)
                else
                    set bnv_updated to collections.get(bnv_updates, bnv_node.slot)
                    if bnv_updated is nothing or bnv_updated.value is nothing then
                        append("bnv_values", bnv_node.value)
                    else
                        append("bnv_values", bnv_updated.value)
                    end
                end
            end
            set bnv_index to bnv_index - 1
        end
        give back [bnv_names, bnv_values]
    end

    to _dtp_builder_values(value)
        set bv_pair to _dtp_builder_names_values(value)
        give back bv_pair[1]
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

    to _dtp_strip_leading_zeros(value)
        if value is "" or not starts_with(value, "0") then
            give back value
        end
        set slz_length to length(value)
        if slz_length is 1 then
            give back value
        end
        // Use consistent character indexing throughout. Leading zeros are
        // ASCII so byte indices happened to match on ASCII prefixes, but a
        // single indexing discipline removes any multibyte ambiguity.
        set slz_index to 0
        while slz_index is less than slz_length - 1 and text.slice(value, slz_index, 1) is "0"
            set slz_index to slz_index + 1
        end
        if slz_index is 0 then
            give back value
        end
        give back text.slice(value, slz_index, slz_length - slz_index)
    end

    to _dtp_has_legacy_nil_marker(value, record_keys, marker)
        if not contains(record_keys, marker) then
            give back no
        end
        set hlm_tag to might fail collections.field(value, marker)
        if hlm_tag is nothing then
            give back yes
        end
        give back no
    end

    to _dtp_public_typed_record(kind, value, raw)
        // Public representation for typed TOML values that need their TOML
        // spelling preserved (datetimes, non-canonical floats, based integers,
        // and special floats). It is an opaque object rather than a record or
        // list, so ordinary TOML tables/arrays can never collide with it and
        // no private marker or authentication metadata is exposed.
        give back collections.deque([kind, value, raw])
    end

    to _dtp_public_typed_parts(value)
        if type_of(value) is not "object" then
            give back nothing
        end
        set ptp_len to nothing
        try
            set ptp_len to length(value)
        catch problem
            give back nothing
        end
        if ptp_len is not 3 then
            give back nothing
        end
        set ptp_raw_result to nothing
        set ptp_value_result to nothing
        set ptp_kind_result to nothing
        try
            set ptp_raw_result to collections.pop_right(value)
            set ptp_value_result to collections.pop_right(ptp_raw_result.deque)
            set ptp_kind_result to collections.pop_right(ptp_value_result.deque)
        catch problem
            give back nothing
        end
        set ptp_remaining to nothing
        try
            set ptp_remaining to length(ptp_kind_result.deque)
        catch problem
            give back nothing
        end
        if ptp_remaining is not 0 then
            give back nothing
        end
        give back {kind: ptp_kind_result.value, value: ptp_value_result.value, raw: ptp_raw_result.value}
    end

    to _dtp_public_special_float(value, raw)
        give back _dtp_public_typed_record("special_float", value, raw)
    end

    to _dtp_is_public_typed_value(value)
        set ptv_parts to _dtp_public_typed_parts(value)
        if ptv_parts is nothing then
            give back no
        end
        set ptv_kind to ptv_parts.kind
        if ptv_kind is "integer" or ptv_kind is "float" or ptv_kind is "datetime" or ptv_kind is "special_float" then
            give back yes
        end
        give back no
    end

    to _dtp_is_public_special_float(value)
        if not _dtp_is_public_typed_value(value) then
            give back no
        end
        give back _dtp_public_typed_parts(value).kind is "special_float"
    end

    to _dtp_wrapper_value_text(value)
        if is_text(value) then
            if _dtp_utf8_len_bounded(value, DTP_MAX_SOURCE_LENGTH) is less than 0 then
                give back "invalid"
            end
            give back "t:" + value
        end
        if type_of(value) is "decimal" then
            set wv_decimal_text to _dtp_decimal_to_text_bounded(value)
            if wv_decimal_text is nothing then
                give back "invalid"
            end
            if _dtp_utf8_len_bounded(wv_decimal_text, DTP_MAX_SOURCE_LENGTH) is less than 0 then
                give back "invalid"
            end
            give back "d:" + wv_decimal_text
        end
        if is_number(value) then
            set wv_number_text to might fail to_text(value)
            if wv_number_text is nothing then
                give back "invalid"
            end
            if _dtp_utf8_len_bounded(wv_number_text, DTP_MAX_SOURCE_LENGTH) is less than 0 then
                give back "invalid"
            end
            give back "n:" + wv_number_text
        end
        if type_of(value) is "yes/no" then
            give back "o:" + to_text(value)
        end
        if value is nothing then
            give back "z"
        end
        // Arbitrary records/lists/objects are not valid wrapper payloads and
        // must never reach unbounded to_text() before authentication.
        give back "invalid"
    end

    to _dtp_wrapper_digest(kind, value, raw, capability)
        // The keyed MAC helper is itself guarded by a process-private
        // capability so callers cannot use it as a signing oracle even though
        // module functions are addressable by name. Validate the capability
        // before deriving any MAC or touching secret-dependent state.
        if not is_text(capability) then
            _dtp_fail("invalid internal wrapper capability")
        end
        if _dtp_secret_ready is not yes or not is_text(_dtp_internal_secret) then
            _dtp_fail("invalid internal wrapper capability")
        end
        if not _dtp_const_eq_text(capability, _dtp_internal_secret) then
            _dtp_fail("invalid internal wrapper capability")
        end
        set wd_kind_text to kind
        set wd_raw_text to raw
        if not is_text(wd_kind_text) or not is_text(wd_raw_text) then
            give back nothing
        end
        set wd_kind_bytes to _dtp_utf8_len_bounded(wd_kind_text, 64)
        if wd_kind_bytes is less than 0 then
            give back nothing
        end
        set wd_raw_bytes to _dtp_utf8_len_bounded(wd_raw_text, DTP_MAX_SOURCE_LENGTH)
        if wd_raw_bytes is less than 0 then
            give back nothing
        end
        set wd_value_text to _dtp_wrapper_value_text(value)
        if wd_value_text is "invalid" then
            give back nothing
        end
        set wd_value_bytes to _dtp_utf8_len_bounded(wd_value_text, DTP_MAX_SOURCE_LENGTH + 2)
        if wd_value_bytes is less than 0 then
            give back nothing
        end
        // Charge authentication work before concatenating the metadata or
        // running the HMAC so hostile wrapper-shaped records cannot force
        // uncharged hashing/allocation during validation and lookup.
        if _dtp_active is no and _dtp_auth_budget_active is yes then
            set _dtp_auth_work to _dtp_auth_work + wd_raw_bytes * 8 + wd_kind_bytes + wd_value_bytes
            if _dtp_auth_work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
        end
        if wd_kind_bytes + wd_raw_bytes + wd_value_bytes + 256 is greater than DTP_MAX_AUTH_MESSAGE_BYTES then
            give back nothing
        end
        set wd_meta to _dtp_wrapper_field + ":" + to_text(length(wd_kind_text)) + ":" + wd_kind_text + ":" + to_text(type_of(value)) + ":" + to_text(length(wd_value_text)) + ":" + wd_value_text + ":" + to_text(length(wd_raw_text)) + ":" + wd_raw_text
        set wd_bytes to might fail bytes.from_text(wd_meta)
        if wd_bytes is nothing then
            give back nothing
        end
        set wd_mac to _dtp_hmac_secret_hex(wd_bytes, capability)
        if not is_text(wd_mac) or length(wd_mac) is not 64 then
            give back nothing
        end
        give back lowercase(wd_mac)
    end

    to _dtp_wrapper_register(kind, value, raw)
        _dtp_require_parse_phase()
        set wr_digest to _dtp_wrapper_digest(kind, value, raw, _dtp_internal_secret)
        if wr_digest is nothing then
            _dtp_fail("text is not valid UTF-8")
        end
        give back "w2:" + wr_digest
    end

    to _dtp_wrapper_tag_value(kind, value, raw)
        _dtp_require_parse_phase()
        if not is_text(kind) or not is_text(raw) then
            give back "w2:invalid"
        end
        if _dtp_utf8_len_bounded(kind, 64) is less than 0 or _dtp_utf8_len_bounded(raw, DTP_MAX_SOURCE_LENGTH) is less than 0 then
            give back "w2:invalid"
        end
        if is_text(value) then
            if _dtp_utf8_len_bounded(value, DTP_MAX_SOURCE_LENGTH) is less than 0 then
                give back "w2:invalid"
            end
        end
        give back _dtp_wrapper_register(kind, value, raw)
    end

    to _dtp_wrap(kind, value, raw)
        _dtp_require_parse_phase()
        // Public typed value records use a documented fixed authentication
        // field name. The private marker name is never stored in any record
        // returned to callers, so callers cannot discover or collide with it.
        give back collections.namedtuple([_dtp_wrapper_field, "kind", "value", "raw"], [_dtp_wrapper_tag_value(kind, value, raw), kind, value, raw])
    end

    to _dtp_is_wrapper(value)
        if not is_record(value) then
            give back no
        end
        set iw_tag to nothing
        try
            set iw_tag to collections.field(value, _dtp_wrapper_field)
        catch problem
            give back no
        end
        if not is_text(iw_tag) or not starts_with(iw_tag, "w2:") then
            give back no
        end
        if length(iw_tag) is not 67 then
            give back no
        end
        try
            set iw_kind to collections.field(value, "kind")
            set iw_value to collections.field(value, "value")
            set iw_raw to collections.field(value, "raw")
        catch problem
            give back no
        end
        if not is_text(iw_kind) or not is_text(iw_raw) then
            give back no
        end
        // Bound validation work by UTF-8 bytes before touching arbitrary
        // caller-supplied raw or value text so huge wrapper payloads reject
        // before hashing or allocation.
        if _dtp_utf8_len_bounded(iw_kind, 64) is less than 0 or _dtp_utf8_len_bounded(iw_raw, DTP_MAX_SOURCE_LENGTH) is less than 0 then
            give back no
        end
        if is_text(iw_value) then
            if _dtp_utf8_len_bounded(iw_value, DTP_MAX_SOURCE_LENGTH) is less than 0 then
                give back no
            end
        end
        // Stateless keyed-authentication check: recompute the HMAC-SHA-256
        // tag from the exact content. No tag/payload cache is retained across
        // parse calls, so copied tags cannot be replayed for different content
        // and invented tags cannot validate.
        set iw_digest to _dtp_wrapper_digest(iw_kind, iw_value, iw_raw, _dtp_internal_secret)
        if iw_digest is nothing then
            give back no
        end
        if not _dtp_const_eq_text(iw_tag, "w2:" + iw_digest) then
            give back no
        end
        give back yes
    end

    to _dtp_wrapper_shape_valid(wrapper)
        if not is_record(wrapper) then
            give back no
        end
        set wv_keys to keys(wrapper)
        if length(wv_keys) is not 4 then
            give back no
        end
        if not contains(wv_keys, _dtp_wrapper_field) then
            give back no
        end
        for each wv_required_key in ["kind", "value", "raw"]
            if not contains(wv_keys, wv_required_key) then
                give back no
            end
        end
        if not _dtp_is_wrapper(wrapper) then
            give back no
        end
        try
            set wv_kind_check to collections.field(wrapper, "kind")
            set wv_value_check to collections.field(wrapper, "value")
            set wv_raw_check to collections.field(wrapper, "raw")
        catch problem
            give back no
        end
        give back yes
    end

    to _dtp_reserved_key_message(key)
        if key is _dtp_builder_field then
            give back "invalid internal TOML builder"
        end
        if key is _dtp_wrapper_field then
            give back "invalid internal TOML wrapper"
        end
        if key is _dtp_array_field then
            give back "invalid internal TOML array"
        end
        // Only the current process-private randomized marker names are
        // reserved. User TOML keys that merely share a "dtpw_"/"dtpb_"/"dtpa_"
        // prefix (for example a quoted "dtpw_config") are ordinary data.
        give back ""
    end

    to _dtp_reject_reserved_record_keys(record_keys)
        for each rrk_key in record_keys
            set rrk_message to _dtp_reserved_key_message(rrk_key)
            if rrk_message is not "" then
                _dtp_fail(rrk_message)
            end
        end
        give back nothing
    end

    to _dtp_reject_public_internal(value)
        if not is_record(value) then
            give back nothing
        end
        set rp_keys to keys(value)
        _dtp_reject_reserved_record_keys(rp_keys)
        if _dtp_is_wrapper(value) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        // Reject legacy null-tagged internal markers (TOML itself has no null,
        // so arbitrary valid TOML keys never reach these branches).
        if _dtp_has_legacy_nil_marker(value, rp_keys, "__dtp_builder__") then
            _dtp_fail("invalid internal TOML builder")
        end
        if _dtp_has_legacy_nil_marker(value, rp_keys, "__dtp_wrapper__") then
            _dtp_fail("invalid internal TOML wrapper")
        end
        give back nothing
    end

    to _dtp_has_direct_field(record, key)
        if not is_record(record) then
            give back no
        end
        set hdf_found to no
        try
            collections.field(record, key)
            set hdf_found to yes
        catch problem
            set hdf_found to no
        end
        give back hdf_found
    end

    to _dtp_has_builder_marker(value)
        if not is_record(value) then
            give back no
        end
        give back _dtp_has_direct_field(value, _dtp_builder_field)
    end

    to _dtp_has(record, key)
        if not is_record(record) then
            give back no
        end
        if _dtp_is_builder(record) then
            give back _dtp_map_lookup(_dtp_builder_map(record), key) is not nothing
        end
        give back _dtp_has_direct_field(record, key)
    end

    to _dtp_field(record, key)
        if _dtp_is_builder(record) then
            set df_node to _dtp_builder_head(record)
            while df_node is not nothing
                // Builder presence is O(1) via the key map, but reading the
                // latest value and insertion order walks the linked head.
                // Charge every visited link so wide-table lookups cannot hide
                // O(N*M) quadratic work outside the parse work budget.
                _dtp_parse_charge(1)
                if df_node.key is key then
                    give back df_node.value
                end
                set df_node to df_node.next
            end
            _dtp_fail("missing field '" + _dtp_excerpt(key) + "'")
        end
        give back collections.field(record, key)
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

    to _dtp_composite_equal_bounded(left, right, limit)
        _dtp_require_active_call_context()
        // Bounded iterative structural equality for composite cycle checks.
        // Uses explicit reservation-based work budgets instead of native deep
        // `is` or unbounded queued tasks. Returns [equal, used, truncated];
        // truncated=yes means the limit was reached before equality decided.
        if limit is less than 1 then
            give back [no, 0, yes]
        end
        if not ((is_record(left) and is_record(right)) or (is_list(left) and is_list(right))) then
            give back [no, 1, no]
        end
        set ce_work to collections.deque([[left, right]])
        // Root task is already reserved.
        set ce_used to 1
        while length(ce_work) is greater than 0
            set ce_popped to collections.pop_right(ce_work)
            set ce_work to ce_popped.deque
            set ce_task to ce_popped.value
            set ce_left to ce_task[0]
            set ce_right to ce_task[1]
            if is_list(ce_left) or is_list(ce_right) then
                if not is_list(ce_left) or not is_list(ce_right) then
                    give back [no, ce_used, no]
                end
                set ce_left_len to length(ce_left)
                if ce_left_len is not length(ce_right) then
                    give back [no, ce_used, no]
                end
                // Reserve every child comparison before pushing any task.
                if ce_used + ce_left_len is greater than limit then
                    give back [no, limit, yes]
                end
                set ce_used to ce_used + ce_left_len
                set ce_index to 0
                while ce_index is less than ce_left_len
                    set ce_work to collections.push_right(ce_work, [ce_left[ce_index], ce_right[ce_index]])
                    set ce_index to ce_index + 1
                end
            else if is_record(ce_left) or is_record(ce_right) then
                if not is_record(ce_left) or not is_record(ce_right) then
                    give back [no, ce_used, no]
                end
                // Charge key enumeration before allocating/comparing key
                // lists, and compare names with an explicit bounded loop.
                set ce_left_keys to keys(ce_left)
                set ce_used to ce_used + length(ce_left_keys) + 1
                if ce_used is greater than limit then
                    give back [no, limit, yes]
                end
                set ce_right_keys to keys(ce_right)
                set ce_used to ce_used + length(ce_right_keys) + 1
                if ce_used is greater than limit then
                    give back [no, limit, yes]
                end
                set ce_left_count to length(ce_left_keys)
                if ce_left_count is not length(ce_right_keys) then
                    give back [no, ce_used, no]
                end
                set ce_key_index to 0
                while ce_key_index < ce_left_count
                    set ce_used to ce_used + 1
                    if ce_used is greater than limit then
                        give back [no, limit, yes]
                    end
                    set ce_key_left to ce_left_keys[ce_key_index]
                    set ce_key_right to ce_right_keys[ce_key_index]
                    if ce_key_left is not ce_key_right then
                        give back [no, ce_used, no]
                    end
                    // Reserve the pushed child comparison before pushing.
                    set ce_used to ce_used + 1
                    if ce_used is greater than limit then
                        give back [no, limit, yes]
                    end
                    set ce_work to collections.push_right(ce_work, [collections.field(ce_left, ce_key_left), collections.field(ce_right, ce_key_left)])
                    set ce_key_index to ce_key_index + 1
                end
            else
                if ce_left is not ce_right then
                    give back [no, ce_used, no]
                end
            end
        end
        give back [yes, ce_used, no]
    end

    to _dtp_snapshot_nested_valid(value, node_limit, byte_limit)
        _dtp_require_active_call_context()
        // Validate a complete nested snapshot payload before any copy or
        // restore. Bound nodes, text bytes and depth against the remaining
        // snapshot-wide budget, and enforce exact internal map-record shape
        // and supported scalar types so type-confused snapshots can never
        // reach _dtp_restore_state.
        set snv_stack to collections.deque([{value: value, depth: 0}])
        set snv_nodes to 1
        if snv_nodes is greater than node_limit then
            give back [no, 0, 0]
        end
        set snv_bytes to 0
        while length(snv_stack) is greater than 0
            set snv_popped to collections.pop_right(snv_stack)
            set snv_task to snv_popped.value
            set snv_stack to snv_popped.deque
            set snv_current to snv_task.value
            set snv_depth to snv_task.depth
            if snv_depth is greater than DTP_MAX_DEPTH then
                give back [no, 0, 0]
            end
            if is_text(snv_current) then
                set snv_text_bytes to _dtp_utf8_len_bounded(snv_current, byte_limit)
                if snv_text_bytes is less than 0 then
                    give back [no, 0, 0]
                end
                set snv_bytes to snv_bytes + snv_text_bytes
                if snv_bytes is greater than byte_limit then
                    give back [no, 0, 0]
                end
            else if is_list(snv_current) then
                set snv_count to length(snv_current)
                if snv_nodes + snv_count is greater than node_limit then
                    give back [no, 0, 0]
                end
                set snv_nodes to snv_nodes + snv_count
                set snv_index to 0
                while snv_index is less than snv_count
                    set snv_stack to collections.push_right(snv_stack, {value: snv_current[snv_index], depth: snv_depth + 1})
                    set snv_index to snv_index + 1
                end
            else if is_record(snv_current) then
                set snv_record_keys to keys(snv_current)
                if length(snv_record_keys) is not 3 then
                    give back [no, 0, 0]
                end
                if not contains(snv_record_keys, "names") or not contains(snv_record_keys, "vals") or not contains(snv_record_keys, "core") then
                    give back [no, 0, 0]
                end
                set snv_names to collections.field(snv_current, "names")
                set snv_vals to collections.field(snv_current, "vals")
                set snv_core to collections.field(snv_current, "core")
                if not is_list(snv_names) or not is_list(snv_vals) or not is_record(snv_core) then
                    give back [no, 0, 0]
                end
                set snv_count to length(snv_names)
                if length(snv_vals) is not snv_count then
                    give back [no, 0, 0]
                end
                set snv_core_keys to keys(snv_core)
                if length(snv_core_keys) is not snv_count then
                    give back [no, 0, 0]
                end
                if snv_nodes + snv_count * 2 is greater than node_limit then
                    give back [no, 0, 0]
                end
                set snv_nodes to snv_nodes + snv_count * 2
                set snv_index to 0
                while snv_index < snv_count
                    set snv_name to snv_names[snv_index]
                    if not is_text(snv_name) then
                        give back [no, 0, 0]
                    end
                    if snv_core_keys[snv_index] is not snv_name then
                        give back [no, 0, 0]
                    end
                    set snv_core_value to collections.field(snv_core, snv_name)
                    set snv_val_value to snv_vals[snv_index]
                    set snv_core_is_composite to is_record(snv_core_value) or is_list(snv_core_value)
                    set snv_val_is_composite to is_record(snv_val_value) or is_list(snv_val_value)
                    if snv_core_is_composite is no and snv_val_is_composite is no then
                        if snv_core_value is not snv_val_value then
                            give back [no, 0, 0]
                        end
                    else
                        if not ((is_record(snv_core_value) and is_record(snv_val_value)) or (is_list(snv_core_value) and is_list(snv_val_value))) then
                            give back [no, 0, 0]
                        end
                        set snv_eq_limit to node_limit - snv_nodes
                        if snv_eq_limit is less than 1 then
                            give back [no, 0, 0]
                        end
                        set snv_eq_result to _dtp_composite_equal_bounded(snv_core_value, snv_val_value, snv_eq_limit)
                        if snv_eq_result[0] is not yes then
                            give back [no, 0, 0]
                        end
                        set snv_nodes to snv_nodes + snv_eq_result[1]
                        if snv_nodes is greater than node_limit then
                            give back [no, 0, 0]
                        end
                    end
                    set snv_stack to collections.push_right(snv_stack, {value: snv_name, depth: snv_depth + 1})
                    set snv_stack to collections.push_right(snv_stack, {value: snv_val_value, depth: snv_depth + 1})
                    set snv_index to snv_index + 1
                end
            else if is_number(snv_current) then
                if not _dtp_state_number_ok(snv_current, 0 - 9007199254740991, 9007199254740991) then
                    give back [no, 0, 0]
                end
            else if snv_current is not nothing and snv_current is not yes and snv_current is not no then
                give back [no, 0, 0]
            end
        end
        give back [yes, snv_nodes, snv_bytes]
    end

    to _dtp_snapshot_shape_valid(snapshot)
        _dtp_require_active_call_context()
        if not is_list(snapshot) then
            give back no
        end
        if length(snapshot) is not 24 then
            give back no
        end
        if not is_text(snapshot[0]) then
            give back no
        end
        if length(snapshot[0]) is greater than DTP_MAX_SOURCE_LENGTH then
            give back no
        end
        if _dtp_utf8_len_bounded(snapshot[0], DTP_MAX_SOURCE_LENGTH) is less than 0 then
            give back no
        end
        for each ssv_list_index in [1, 4, 8, 12, 20, 22]
            if not is_list(snapshot[ssv_list_index]) then
                give back no
            end
            if length(snapshot[ssv_list_index]) is greater than DTP_MAX_TRAVERSAL_NODES then
                give back no
            end
        end
        for each ssv_char_index in [1, 22]
            for each ssv_char in snapshot[ssv_char_index]
                if not is_text(ssv_char) then
                    give back no
                end
                if length(ssv_char) is not 1 then
                    give back no
                end
            end
        end
        for each ssv_line_index in [4, 20]
            for each ssv_line in snapshot[ssv_line_index]
                if not is_text(ssv_line) then
                    give back no
                end
            end
        end
        for each ssv_size in snapshot[8]
            if not _dtp_state_number_ok(ssv_size, 1, 4) then
                give back no
            end
        end
        for each ssv_byte in snapshot[12]
            if not _dtp_state_number_ok(ssv_byte, 0, 255) then
                give back no
            end
        end
        if snapshot[9] is not nothing and not is_list(snapshot[9]) and not is_record(snapshot[9]) then
            give back no
        end
        if snapshot[10] is not nothing and not is_list(snapshot[10]) and not is_record(snapshot[10]) then
            give back no
        end
        if snapshot[18] is not nothing and not is_record(snapshot[18]) and type_of(snapshot[18]) is not "object" then
            give back no
        end
        set ssv_total_nodes to 0
        set ssv_total_bytes to 0
        for each ssv_nested_index in [1, 4, 8, 9, 10, 12, 18, 20, 22]
            if snapshot[ssv_nested_index] is not nothing then
                set ssv_remaining_nodes to DTP_MAX_TRAVERSAL_NODES - ssv_total_nodes
                set ssv_remaining_bytes to DTP_MAX_SOURCE_LENGTH - ssv_total_bytes
                set ssv_nested_result to _dtp_snapshot_nested_valid(snapshot[ssv_nested_index], ssv_remaining_nodes, ssv_remaining_bytes)
                if ssv_nested_result[0] is not yes then
                    give back no
                end
                set ssv_total_nodes to ssv_total_nodes + ssv_nested_result[1]
                set ssv_total_bytes to ssv_total_bytes + ssv_nested_result[2]
            end
        end
        if not _dtp_state_number_ok(snapshot[2], 0, DTP_MAX_SOURCE_LENGTH) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[3], 0, DTP_MAX_SOURCE_LENGTH) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[5], 0, DTP_MAX_SOURCE_LENGTH) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[6], 0, DTP_MAX_SOURCE_LENGTH) then
            give back no
        end
        if not _dtp_state_bool_ok(snapshot[7]) or not _dtp_state_bool_ok(snapshot[13]) or not _dtp_state_bool_ok(snapshot[17]) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[11], 0, 9007199254740991) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[14], 0, DTP_MAX_PARSE_NODES) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[15], 0, DTP_MAX_PARSE_WORK) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[16], 0, 16) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[19], 0, DTP_MAX_VALIDATION_WORK) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[21], 0 - 1, 9007199254740991) then
            give back no
        end
        if not _dtp_state_number_ok(snapshot[23], 0, DTP_MAX_CYCLE_CHECK_WORK) then
            give back no
        end
        give back yes
    end

    to _dtp_restore_state(snapshot, capability, frame)
        _dtp_require_active_call(capability, frame)
        if not _dtp_snapshot_shape_valid(snapshot) then
            _dtp_capability_fail()
        end
        // Validate the complete shape before assigning any global field so a
        // malformed snapshot can never partially corrupt parser state.
        set _dtp_source to snapshot[0]
        set _dtp_chars to _dtp_copy_state_value(snapshot[1])
        set _dtp_pos to snapshot[2]
        set _dtp_total to snapshot[3]
        set _dtp_out_lines to _dtp_copy_state_value(snapshot[4])
        set _dtp_build_size to snapshot[5]
        set _dtp_out_size to snapshot[6]
        set _dtp_active to snapshot[7]
        set _dtp_char_sizes to _dtp_copy_state_value(snapshot[8])
        set _dtp_prefix_ids to _dtp_copy_state_value(snapshot[9])
        set _dtp_prefix_values to _dtp_copy_state_value(snapshot[10])
        set _dtp_prefix_serial to snapshot[11]
        set _dtp_source_bytes to _dtp_copy_state_value(snapshot[12])
        set _dtp_ascii_source to snapshot[13]
        set _dtp_parse_nodes to snapshot[14]
        set _dtp_parse_work to snapshot[15]
        set _dtp_bom_offset to snapshot[16]
        set _dtp_speculative to snapshot[17]
        set _dtp_key_registry to _dtp_copy_state_value(snapshot[18])
        set _dtp_auth_work to snapshot[19]
        set _dtp_bare_slots to _dtp_copy_state_value(snapshot[20])
        set _dtp_bare_slot_seed to snapshot[21]
        set _dtp_ascii_chars to _dtp_copy_state_value(snapshot[22])
        set _dtp_cycle_work_left to snapshot[23]
        give back nothing
    end

    to _dtp_composite_weight_bounded(value, limit)
        _dtp_require_active_call_context()
        // Deterministic structural weight used only to cheaply reject
        // unequal composite cycle candidates before bounded equality. Equal
        // composites always have equal weight. Returns -1 if the traversal
        // would exceed the supplied work limit.
        if limit is less than 1 then
            give back -1
        end
        set cwb_used to 0
        set cwb_stack to collections.deque([value])
        while length(cwb_stack) is greater than 0
            set cwb_popped to collections.pop_right(cwb_stack)
            set cwb_stack to cwb_popped.deque
            set cwb_current to cwb_popped.value
            set cwb_used to cwb_used + 1
            if cwb_used is greater than limit then
                give back -1
            end
            if is_list(cwb_current) then
                set cwb_count to length(cwb_current)
                set cwb_used to cwb_used + cwb_count
                if cwb_used is greater than limit then
                    give back -1
                end
                set cwb_index to 0
                while cwb_index is less than cwb_count
                    set cwb_stack to collections.push_right(cwb_stack, cwb_current[cwb_index])
                    set cwb_index to cwb_index + 1
                end
            else if is_record(cwb_current) then
                set cwb_keys to keys(cwb_current)
                set cwb_count to length(cwb_keys)
                set cwb_used to cwb_used + cwb_count
                if cwb_used is greater than limit then
                    give back -1
                end
                set cwb_index to 0
                while cwb_index is less than cwb_count
                    set cwb_stack to collections.push_right(cwb_stack, collections.field(cwb_current, cwb_keys[cwb_index]))
                    set cwb_index to cwb_index + 1
                end
            end
        end
        give back cwb_used
    end

    to _dtp_mirror_weight(mirror)
        if is_list(mirror) then
            give back mirror[0]
        end
        give back 1
    end

    to _dtp_tree_weight_mirror(value)
        _dtp_require_active_call_context()
        // One linear bottom-up pass producing a mirror tree carrying each
        // node's structural weight. Traversals then know child weights and
        // ancestor weights in O(1), instead of recomputing subtrees.
        set twm_stack to collections.deque([{phase: "enter", value: value}])
        set twm_results to collections.deque()
        // Reserve nodes when enqueueing children so a hostile wide record
        // cannot push millions of tasks before the mirror limit is checked.
        set twm_nodes to 1
        if twm_nodes is greater than DTP_MAX_MIRROR_NODES then
            _dtp_fail("TOML value traversal exceeds maximum supported size")
        end
        while length(twm_stack) is greater than 0
            set twm_popped to collections.pop_right(twm_stack)
            set twm_stack to twm_popped.deque
            set twm_task to twm_popped.value
            if twm_task.phase is "enter" then
                set twm_current to twm_task.value
                if is_list(twm_current) then
                    set twm_count to length(twm_current)
                    if twm_nodes + twm_count is greater than DTP_MAX_MIRROR_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set twm_nodes to twm_nodes + twm_count
                    set twm_stack to collections.push_right(twm_stack, {phase: "list", count: twm_count})
                    set twm_index to 0
                    while twm_index is less than twm_count
                        set twm_stack to collections.push_right(twm_stack, {phase: "enter", value: twm_current[twm_index]})
                        set twm_index to twm_index + 1
                    end
                else if is_record(twm_current) then
                    set twm_names to keys(twm_current)
                    set twm_count to length(twm_names)
                    if twm_nodes + twm_count is greater than DTP_MAX_MIRROR_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set twm_nodes to twm_nodes + twm_count
                    set twm_stack to collections.push_right(twm_stack, {phase: "record", names: twm_names, count: twm_count})
                    set twm_index to 0
                    while twm_index is less than twm_count
                        set twm_stack to collections.push_right(twm_stack, {phase: "enter", value: collections.field(twm_current, twm_names[twm_index])})
                        set twm_index to twm_index + 1
                    end
                else
                    set twm_results to collections.push_right(twm_results, 1)
                end
            else if twm_task.phase is "list" then
                set twm_count to twm_task.count
                set twm_children to []
                set twm_total to 1 + twm_count
                set twm_index to 0
                while twm_index is less than twm_count
                    set twm_child_popped to collections.pop_right(twm_results)
                    set twm_results to twm_child_popped.deque
                    set twm_child_mirror to twm_child_popped.value
                    append("twm_children", twm_child_mirror)
                    set twm_total to twm_total + _dtp_mirror_weight(twm_child_mirror)
                    set twm_index to twm_index + 1
                end
                set twm_results to collections.push_right(twm_results, [twm_total, "l", twm_children])
            else
                set twm_count to twm_task.count
                set twm_names to twm_task.names
                set twm_children to []
                set twm_total to 1 + twm_count
                set twm_index to 0
                while twm_index is less than twm_count
                    set twm_child_popped to collections.pop_right(twm_results)
                    set twm_results to twm_child_popped.deque
                    set twm_child_mirror to twm_child_popped.value
                    append("twm_children", twm_child_mirror)
                    set twm_total to twm_total + _dtp_mirror_weight(twm_child_mirror)
                    set twm_index to twm_index + 1
                end
                set twm_child_record to collections.namedtuple(twm_names, twm_children)
                set twm_results to collections.push_right(twm_results, [twm_total, "r", twm_child_record])
            end
        end
        set twm_root_popped to collections.pop_right(twm_results)
        set twm_results to twm_root_popped.deque
        give back twm_root_popped.value
    end

    to _dtp_cycle_check_weighted(ancestors, value, value_weight, limit)
        _dtp_require_active_call_context()
        // Returns [found, used, exhausted] using a precomputed structural
        // weight for value. Traversal ancestors carry cached weights and are
        // monotonic (parent weight > child weight), allowing O(1) rejection of
        // all finite-tree descendants before any deep composite equality.
        if limit is less than 1 then
            give back [no, 0, yes]
        end
        if ancestors is nothing then
            give back [no, 0, no]
        end
        set ccw_remaining to limit
        set ccw_used to 0
        set ccw_value_is_record to is_record(value)
        set ccw_value_is_list to is_list(value)
        set ccw_value_is_composite to no
        if ccw_value_is_record is yes or ccw_value_is_list is yes then
            set ccw_value_is_composite to yes
        end
        if is_list(ancestors) then
            for each ccw_ancestor in ancestors
                if ccw_remaining is less than 1 then
                    give back [no, ccw_used, yes]
                end
                set ccw_remaining to ccw_remaining - 1
                set ccw_used to ccw_used + 1
                set ccw_ancestor_is_record to is_record(ccw_ancestor)
                set ccw_ancestor_is_list to is_list(ccw_ancestor)
                if (ccw_value_is_record is yes and ccw_ancestor_is_record is yes) or (ccw_value_is_list is yes and ccw_ancestor_is_list is yes) then
                    set ccw_ancestor_weight to _dtp_composite_weight_bounded(ccw_ancestor, ccw_remaining)
                    if ccw_ancestor_weight is less than 0 then
                        give back [no, ccw_used, yes]
                    end
                    set ccw_remaining to ccw_remaining - ccw_ancestor_weight
                    set ccw_used to ccw_used + ccw_ancestor_weight
                    if ccw_ancestor_weight is value_weight then
                        if ccw_remaining is less than 1 then
                            give back [no, ccw_used, yes]
                        end
                        set ccw_result to _dtp_composite_equal_bounded(ccw_ancestor, value, ccw_remaining)
                        set ccw_used to ccw_used + ccw_result[1]
                        set ccw_remaining to ccw_remaining - ccw_result[1]
                        if ccw_result[0] is yes then
                            give back [yes, ccw_used, no]
                        end
                        if ccw_result[2] is yes then
                            give back [no, ccw_used, yes]
                        end
                    end
                else if ccw_value_is_composite is no and ccw_ancestor_is_record is no and ccw_ancestor_is_list is no then
                    if ccw_ancestor is value then
                        give back [yes, ccw_used, no]
                    end
                end
            end
            give back [no, ccw_used, no]
        end
        // Linked traversal ancestors. For finite values every ancestor has a
        // strictly larger weight than any descendant, so a single cached
        // comparison safely proves no ancestor can be structurally equal.
        if ccw_value_is_composite is yes then
            set ccw_first to ancestors
            if _dtp_has(ccw_first, "weight") then
                if value_weight is less than ccw_first.weight then
                    give back [no, 1, no]
                end
            end
        end
        set ccw_node to ancestors
        while ccw_node is not nothing
            if ccw_remaining is less than 1 then
                give back [no, ccw_used, yes]
            end
            set ccw_remaining to ccw_remaining - 1
            set ccw_used to ccw_used + 1
            set ccw_ancestor to ccw_node.value
            set ccw_ancestor_is_record to is_record(ccw_ancestor)
            set ccw_ancestor_is_list to is_list(ccw_ancestor)
            if (ccw_value_is_record is yes and ccw_ancestor_is_record is yes) or (ccw_value_is_list is yes and ccw_ancestor_is_list is yes) then
                if _dtp_has(ccw_node, "weight") then
                    set ccw_ancestor_weight to ccw_node.weight
                else
                    set ccw_ancestor_weight to _dtp_composite_weight_bounded(ccw_ancestor, ccw_remaining)
                    if ccw_ancestor_weight is less than 0 then
                        give back [no, ccw_used, yes]
                    end
                    set ccw_remaining to ccw_remaining - ccw_ancestor_weight
                    set ccw_used to ccw_used + ccw_ancestor_weight
                end
                if ccw_ancestor_weight is value_weight then
                    if ccw_remaining is less than 1 then
                        give back [no, ccw_used, yes]
                    end
                    set ccw_result to _dtp_composite_equal_bounded(ccw_ancestor, value, ccw_remaining)
                    set ccw_used to ccw_used + ccw_result[1]
                    set ccw_remaining to ccw_remaining - ccw_result[1]
                    if ccw_result[0] is yes then
                        give back [yes, ccw_used, no]
                    end
                    if ccw_result[2] is yes then
                        give back [no, ccw_used, yes]
                    end
                end
            else if ccw_value_is_composite is no and ccw_ancestor_is_record is no and ccw_ancestor_is_list is no then
                if ccw_ancestor is value then
                    give back [yes, ccw_used, no]
                end
            end
            set ccw_node to ccw_node.next
        end
        give back [no, ccw_used, no]
    end

    to _dtp_cycle_check_and_weight(ancestors, value, limit)
        _dtp_require_active_call_context()
        // Returns [found, used, weight, exhausted] when computing weight on
        // demand for direct helper callers.
        if limit is less than 1 then
            give back [no, 0, 0, yes]
        end
        set ccw_value_weight to 0
        set ccw_pre_used to 0
        if is_record(value) or is_list(value) then
            set ccw_value_weight to _dtp_composite_weight_bounded(value, limit)
            if ccw_value_weight is less than 0 then
                give back [no, limit, 0, yes]
            end
            set ccw_pre_used to ccw_value_weight
        end
        if ancestors is nothing then
            give back [no, ccw_pre_used, ccw_value_weight, no]
        end
        set ccw_remaining to limit - ccw_pre_used
        set ccw_weighted to _dtp_cycle_check_weighted(ancestors, value, ccw_value_weight, ccw_remaining)
        set ccw_total_used to ccw_pre_used + ccw_weighted[1]
        if ccw_weighted[0] is yes then
            give back [yes, ccw_total_used, ccw_value_weight, no]
        end
        if ccw_weighted[2] is yes then
            give back [no, ccw_total_used, ccw_value_weight, yes]
        end
        give back [no, ccw_total_used, ccw_value_weight, no]
    end

    to _dtp_value_in_ancestors_bounded(ancestors, value, limit)
        _dtp_require_active_call_context()
        // Returns [found, used]. Kept for direct internal callers/tests.
        if ancestors is nothing then
            if is_record(value) or is_list(value) then
                set vab_weight to _dtp_composite_weight_bounded(value, limit)
                if vab_weight is less than 0 then
                    give back [no, limit]
                end
                give back [no, vab_weight]
            end
            give back [no, 0]
        end
        set vab_result to _dtp_cycle_check_and_weight(ancestors, value, limit)
        give back [vab_result[0], vab_result[1]]
    end

    to _dtp_value_in_ancestors(ancestors, value)
        _dtp_require_active_call_context()
        if ancestors is nothing then
            give back no
        end
        set va_result to _dtp_cycle_check_and_weight(ancestors, value, DTP_MAX_CYCLE_CHECK_WORK)
        if va_result[0] is yes then
            give back yes
        end
        if va_result[3] is yes then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        give back no
    end

    to _dtp_cycle_budget_reset()
        _dtp_require_active_call_context()
        if _dtp_cycle_budget_active is yes then
            set _dtp_cycle_work_left to DTP_MAX_CYCLE_CHECK_WORK
        end
        give back nothing
    end

    to _dtp_cycle_check_traversal_weighted(ancestors, value, weight)
        _dtp_require_active_call_context()
        // Returns [found_cycle, weight] using an O(1) precomputed weight and
        // fails closed if the shared cycle-check budget cannot finish.
        if _dtp_cycle_budget_active is yes then
            if _dtp_cycle_work_left is less than 1 then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set cctw_result to _dtp_cycle_check_weighted(ancestors, value, weight, _dtp_cycle_work_left)
            if cctw_result[0] is yes then
                set _dtp_cycle_work_left to _dtp_cycle_work_left - cctw_result[1]
                give back [yes, weight]
            end
            if cctw_result[2] is yes then
                set _dtp_cycle_work_left to 0
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set _dtp_cycle_work_left to _dtp_cycle_work_left - cctw_result[1]
            give back [no, weight]
        end
        set cctw_local to _dtp_cycle_check_weighted(ancestors, value, weight, DTP_MAX_CYCLE_CHECK_WORK)
        if cctw_local[0] is yes then
            give back [yes, weight]
        end
        if cctw_local[2] is yes then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        give back [no, weight]
    end

    to _dtp_cycle_check_traversal(ancestors, value)
        _dtp_require_active_call_context()
        // Direct helper compatibility: computes weight and returns [found, weight].
        if _dtp_cycle_budget_active is yes then
            if _dtp_cycle_work_left is less than 1 then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set cct_result to _dtp_cycle_check_and_weight(ancestors, value, _dtp_cycle_work_left)
            if cct_result[0] is yes then
                set _dtp_cycle_work_left to _dtp_cycle_work_left - cct_result[1]
                give back [yes, cct_result[2]]
            end
            if cct_result[3] is yes then
                set _dtp_cycle_work_left to 0
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set _dtp_cycle_work_left to _dtp_cycle_work_left - cct_result[1]
            give back [no, cct_result[2]]
        end
        set cct_local to _dtp_cycle_check_and_weight(ancestors, value, DTP_MAX_CYCLE_CHECK_WORK)
        if cct_local[0] is yes then
            give back [yes, cct_local[2]]
        end
        if cct_local[3] is yes then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        give back [no, cct_local[2]]
    end

    to _dtp_value_in_ancestors_traversal(ancestors, value)
        _dtp_require_active_call_context()
        set vat_result to _dtp_cycle_check_traversal(ancestors, value)
        give back vat_result[0]
    end

    to _dtp_extend_ancestors(ancestors, value, weight)
        give back {value: value, weight: weight, next: ancestors}
    end

    to _dtp_descend_ancestors(ancestors, value, weight)
        give back {value: value, weight: weight, next: ancestors}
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
        if not is_text(raw) then
            _dtp_fail("invalid internal integer value")
        end
        if _dtp_byte_len(raw) is greater than DTP_MAX_INTEGER_RAW_LENGTH then
            _dtp_fail("invalid internal integer value")
        end
        set ei_canonical to _dtp_integer_canonical(raw)
        if ei_canonical is not nothing then
            set ei_sign to ""
            set ei_digits to ei_canonical
            if starts_with(ei_digits, "-") then
                set ei_sign to "-"
                set ei_digits to text.slice(ei_digits, 1, length(ei_digits) - 1)
            end
            set ei_digits to _dtp_strip_leading_zeros(ei_digits)
            // decimal is 128-bit (~39 decimal digits). Reject longer
            // spellings before conversion and wrap the constructor so an
            // unrepresentable value fails through _dtp_fail (with state
            // reset/cleanup) rather than leaking a raw host exception.
            if ei_digits is "" or length(ei_digits) is greater than 39 then
                _dtp_fail("invalid internal integer value")
            end
            set ei_dec to might fail decimal.from_text(ei_sign + ei_digits)
            if ei_dec is nothing then
                _dtp_fail("invalid internal integer value")
            end
            give back ei_dec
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
        set ei_digits to _dtp_strip_leading_zeros(ei_text)
        if ei_digits is "" then
            _dtp_fail("invalid internal integer value")
        end
        set ei_limit to 63
        if ei_base is 16 then
            set ei_limit to 16
        else if ei_base is 8 then
            set ei_limit to 21
        end
        if length(ei_digits) is greater than ei_limit then
            _dtp_fail("invalid internal integer value")
        end
        set ei_value to decimal.from_text("0")
        set ei_base_dec to decimal.from_text(to_text(ei_base))
        set ei_index to 0
        while ei_index is less than length(ei_digits)
            set ei_digit to text.index_of(DTP_HEX_CHARS, text.slice(ei_digits, ei_index, 1))
            if ei_digit is nothing then
                _dtp_fail("invalid internal integer value")
            end
            set ei_value to ei_value * ei_base_dec + decimal.from_text(to_text(ei_digit))
            set ei_index to ei_index + 1
        end
        give back ei_value
    end

    to _dtp_decimal_digits_exceed(digits, limit)
        set dd_clean to _dtp_strip_leading_zeros(digits)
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

    to _dtp_integer_exact_text(raw)
        set iet_exact to _dtp_exact_integer(raw)
        set iet_text to _dtp_decimal_to_text_bounded(iet_exact)
        if iet_text is nothing then
            _dtp_fail("invalid internal integer value")
        end
        give back iet_text
    end

    to _dtp_integer_text_safe(text)
        set its_digits to text
        if starts_with(its_digits, "-") then
            set its_digits to text.slice(its_digits, 1, length(its_digits) - 1)
        end
        give back not _dtp_decimal_digits_exceed(its_digits, "9007199254740991")
    end

    to _dtp_safe_integer(raw, value)
        // Always derive the exact integer from the authoritative raw spelling.
        // The wrapper value is kept as an exact decimal for internal metadata,
        // while public non-exact lookups return a small exact number only when
        // the value fits safely in the binary floating-point range.
        set si_exact to might fail _dtp_exact_integer(raw)
        if si_exact is nothing then
            _dtp_fail("invalid internal integer value")
        end
        set si_text to might fail decimal.to_text(si_exact)
        if si_text is nothing then
            give back si_exact
        end
        if not _dtp_integer_text_safe(si_text) then
            give back si_exact
        end
        set si_number to might fail to_number(si_text)
        if si_number is nothing or not _dtp_is_finite_number(si_number) then
            give back si_exact
        end
        give back si_number
    end

    to _dtp_reject_reserved_key(key)
        // Central enforcement for parser-internal marker names. Every parse
        // commit path (fast scalar assignments, flat parsing, table creation
        // and general key/value insertion) goes through this check so TOML
        // keys can never be mistaken for internal builder/array/wrapper state.
        set rk_message to _dtp_reserved_key_message(key)
        if rk_message is not "" then
            _dtp_fail(rk_message)
        end
        give back nothing
    end

    to _dtp_record_set(record, key, value)
        _dtp_require_active_call_context()
        _dtp_reject_reserved_key(key)
        if _dtp_is_builder(record) then
            // The insertion-only map backs presence checks; the linked list
            // caches latest values and insertion order for finalization.
            set rs_head to _dtp_builder_head(record)
            set rs_map to _dtp_builder_map(record)
            set rs_slot to _dtp_map_slot(key)
            set rs_result to _dtp_map_add_slot_status(rs_map, rs_slot, yes)
            if rs_result[0] is no then
                _dtp_parse_node_charge()
                set rs_head to {key: key, value: value, slot: rs_slot, update: no, next: rs_head}
            else
                set rs_head to {key: key, value: value, slot: rs_slot, update: yes, next: rs_head}
            end
            set rs_map to rs_result[1]
            give back _dtp_builder_with(record, rs_head, rs_map)
        end
        if not is_record(record) then
            set record to _dtp_empty_record()
        end
        set rs_names to keys(record)
        set rs_values to []
        set rs_found to no
        _dtp_parse_charge(length(rs_names) + 1)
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

    to _dtp_builder_put_new(builder, key, value)
        _dtp_require_active_call_context()
        // Fast path for scalar assignments: one slot hash, duplicate check,
        // node charge and map put without re-hashing the key twice.
        _dtp_reject_reserved_key(key)
        set bpn_slot to _dtp_map_slot(key)
        set bpn_map to _dtp_builder_map(builder)
        set bpn_result to _dtp_map_add_slot_status(bpn_map, bpn_slot, yes)
        if bpn_result[0] is yes then
            _dtp_fail("duplicate TOML key")
        end
        _dtp_parse_node_charge()
        set bpn_map to bpn_result[1]
        set bpn_head to {key: key, value: value, slot: bpn_slot, update: no, next: _dtp_builder_head(builder)}
        give back _dtp_builder_with(builder, bpn_head, bpn_map)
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
        // Strict array-index predicate: only finite, non-negative, integral
        // numbers inside the list-index bound are indexes. Fractional, NaN,
        // infinite, negative and huge values are never coerced to an index.
        if not is_number(value) then
            give back no
        end
        if not _dtp_is_finite_number(value) then
            give back no
        end
        if floor(value) is not value then
            give back no
        end
        if value is less than 0 then
            give back no
        end
        if value is greater than DTP_MAX_LIST_INDEX then
            give back no
        end
        give back yes
    end

    to _dtp_is_digit_text(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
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

    to _dtp_to_index(value)
        if is_number(value) then
            give back value
        end
        give back to_number(value)
    end

    to _dtp_array_builder_get(array, index)
        set abg_count to _dtp_array_builder_count(array)
        if not _dtp_is_index(index) then
            give back {found: no, value: nothing}
        end
        set abg_index to _dtp_to_index(index)
        if abg_index is less than 0 or abg_index is greater than or equal to abg_count then
            give back {found: no, value: nothing}
        end
        set abg_steps to abg_count - 1 - abg_index
        set abg_node to collections.field(array, "tail")
        set abg_walked to 0
        while abg_walked < abg_steps
            _dtp_parse_charge(1)
            set abg_node to collections.field(abg_node, "prev")
            set abg_walked to abg_walked + 1
        end
        if abg_node is nothing then
            give back {found: no, value: nothing}
        end
        give back {found: yes, value: collections.field(abg_node, "value")}
    end

    to _dtp_array_builder_set(array, index, value)
        set abs_count to _dtp_array_builder_count(array)
        if not _dtp_is_index(index) then
            _dtp_fail("array index is out of range")
        end
        set abs_index to _dtp_to_index(index)
        if abs_index is less than 0 or abs_index is greater than abs_count then
            _dtp_fail("array index is out of range")
        end
        if abs_index is abs_count then
            give back _dtp_array_builder_append(array, value)
        end
        set abs_dist to abs_count - 1 - abs_index
        if abs_dist is 0 then
            set abs_old_tail to collections.field(array, "tail")
            set abs_new_tail to {value: value, prev: collections.field(abs_old_tail, "prev")}
            give back collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, abs_new_tail, abs_count])
        end
        set abs_suffix to []
        set abs_node to collections.field(array, "tail")
        set abs_step to 0
        while abs_step < abs_dist
            _dtp_parse_charge(1)
            append("abs_suffix", collections.field(abs_node, "value"))
            set abs_node to collections.field(abs_node, "prev")
            set abs_step to abs_step + 1
        end
        if abs_node is nothing then
            _dtp_fail("array index is out of range")
        end
        set abs_rebuilt to {value: value, prev: collections.field(abs_node, "prev")}
        set abs_step to abs_dist - 1
        while abs_step is greater than or equal to 0
            _dtp_parse_charge(1)
            set abs_rebuilt to {value: abs_suffix[abs_step], prev: abs_rebuilt}
            set abs_step to abs_step - 1
        end
        give back collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, abs_rebuilt, abs_count])
    end

    to _dtp_index_text_value(value)
        // Bounded, digit-only coercion of a text path segment. Returns nothing
        // for non-digits, over-long digit runs and values past the index bound
        // so huge path segments can never reach to_number/floor.
        if not is_text(value) then
            give back nothing
        end
        if length(value) is 0 then
            give back nothing
        end
        if length(value) is greater than DTP_MAX_INDEX_DIGITS then
            give back nothing
        end
        if not _dtp_is_digit_text(value) then
            give back nothing
        end
        set itv_number to might fail to_number(value)
        if itv_number is nothing then
            give back nothing
        end
        if not _dtp_is_index(itv_number) then
            give back nothing
        end
        give back itv_number
    end

    to _dtp_empty_for(path)
        if length(path) is greater than 0 then
            if is_number(path[0]) then
                give back []
            end
        end
        give back _dtp_new_builder()
    end

    to _dtp_path_state_found(value)
        give back {status: "found", value: value}
    end

    to _dtp_path_state_missing()
        give back {status: "missing", value: nothing}
    end

    to _dtp_path_state_invalid(reason)
        give back {status: "invalid", value: nothing, reason: reason}
    end

    to _dtp_get_path_state(container, path, text_index, reject_internal)
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        _dtp_parse_charge(length(path) + 1)
        set gp_work to length(path) + 1
        _dtp_lookup_work_check(gp_work)
        set gp_current to container
        set gp_index to 0
        set gp_steps to 0
        while gp_index is less than length(path)
            set gp_steps to gp_steps + 1
            if gp_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                _dtp_fail("TOML path exceeds maximum depth")
            end
            set gp_part to path[gp_index]
            set gp_part_work to 1
            if is_text(gp_part) then
                set gp_part_bytes to _dtp_byte_len(gp_part)
                if gp_part_bytes is greater than DTP_MAX_KEY_LENGTH then
                    _dtp_fail("TOML path segment exceeds maximum supported length")
                end
                set gp_part_work to gp_part_work + gp_part_bytes
            end
            set gp_work to gp_work + gp_part_work
            _dtp_lookup_work_check(gp_work)
            if is_list(gp_current) then
                // Array traversal requires a strict non-negative integral
                // index. Non-index text or arbitrary values are a missing
                // lookup, never an implicit fallback to the last element.
                set gp_position to nothing
                if type_of(gp_part) is "number" then
                    if not _dtp_is_index(gp_part) then
                        give back _dtp_path_state_invalid("TOML path array index is invalid")
                    end
                    set gp_position to gp_part
                else if text_index is yes and is_text(gp_part) and _dtp_is_digit_text(gp_part) then
                    set gp_position to _dtp_index_text_value(gp_part)
                    if gp_position is nothing then
                        give back _dtp_path_state_invalid("TOML path array index is invalid")
                    end
                else if is_text(gp_part) then
                    give back _dtp_path_state_missing()
                else
                    give back _dtp_path_state_invalid("TOML path array index has invalid type")
                end
                if gp_position is greater than or equal to length(gp_current) then
                    give back _dtp_path_state_missing()
                end
                set gp_current to gp_current[gp_position]
                set gp_index to gp_index + 1
            else if _dtp_is_array_builder(gp_current) then
                if reject_internal is yes then
                    _dtp_fail("invalid internal TOML array")
                end
                set gp_position to nothing
                if type_of(gp_part) is "number" then
                    if not _dtp_is_index(gp_part) then
                        give back _dtp_path_state_invalid("TOML path array index is invalid")
                    end
                    set gp_position to gp_part
                else if text_index is yes and is_text(gp_part) and _dtp_is_digit_text(gp_part) then
                    set gp_position to _dtp_index_text_value(gp_part)
                    if gp_position is nothing then
                        give back _dtp_path_state_invalid("TOML path array index is invalid")
                    end
                else if is_text(gp_part) then
                    give back _dtp_path_state_missing()
                else
                    give back _dtp_path_state_invalid("TOML path array index has invalid type")
                end
                if gp_position is greater than or equal to _dtp_array_builder_count(gp_current) then
                    give back _dtp_path_state_missing()
                end
                set gp_get to _dtp_array_builder_get(gp_current, gp_position)
                if gp_get.found is no then
                    give back _dtp_path_state_missing()
                end
                set gp_current to gp_get.value
                set gp_index to gp_index + 1
            else if is_record(gp_current) then
                if _dtp_is_public_typed_value(gp_current) then
                    _dtp_fail("invalid internal TOML wrapper")
                end
                if not is_text(gp_part) then
                    give back _dtp_path_state_invalid("TOML path table key is not text")
                end
                if reject_internal is yes then
                    // Public traversal must inspect record key names for
                    // forged internal markers. Charge the full key count and
                    // key text work before doing that scan so repeated path
                    // probes stay bounded and visibly accounted for.
                    set gp_keys to keys(gp_current)
                    set gp_key_charge to length(gp_keys) + 1
                    set gp_work to gp_work + gp_key_charge
                    _dtp_parse_charge(gp_key_charge)
                    _dtp_lookup_work_check(gp_work)
                    if _dtp_has_builder_marker(gp_current) or _dtp_is_builder(gp_current) or _dtp_has_legacy_nil_marker(gp_current, gp_keys, "__dtp_builder__") then
                        _dtp_fail("invalid internal TOML builder")
                    end
                    if _dtp_has_legacy_nil_marker(gp_current, gp_keys, "__dtp_wrapper__") then
                        _dtp_fail("invalid internal TOML wrapper")
                    end
                    _dtp_reject_reserved_record_keys(gp_keys)
                end
                if not _dtp_has(gp_current, gp_part) then
                    give back _dtp_path_state_missing()
                end
                set gp_current to _dtp_field(gp_current, gp_part)
                set gp_index to gp_index + 1
            else
                give back _dtp_path_state_missing()
            end
        end
        give back _dtp_path_state_found(gp_current)
    end

    to _dtp_get_path_mode(container, path, text_index, reject_internal)
        set gp_state to _dtp_get_path_state(container, path, text_index, reject_internal)
        if gp_state.status is "found" then
            give back gp_state.value
        end
        // Both missing and invalid path states fail closed as an absent value;
        // budget/depth violations already failed loudly inside the walker.
        give back nothing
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
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        _dtp_parse_charge(length(path) + 1)
        set ha_work to length(path) + 1
        _dtp_lookup_work_check(ha_work)
        set ha_current to container
        set ha_index to 0
        set ha_steps to 0
        while ha_index is less than length(path)
            set ha_steps to ha_steps + 1
            if ha_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                _dtp_fail("TOML path exceeds maximum depth")
            end
            set ha_part to path[ha_index]
            set ha_work to ha_work + 1
            if is_text(ha_part) then
                set ha_part_bytes to _dtp_byte_len(ha_part)
                if ha_part_bytes is greater than DTP_MAX_KEY_LENGTH then
                    _dtp_fail("TOML path segment exceeds maximum supported length")
                end
                set ha_work to ha_work + ha_part_bytes
            end
            _dtp_lookup_work_check(ha_work)
            if is_list(ha_current) then
                if not _dtp_is_index(ha_part) then
                    give back yes
                end
                set ha_position to _dtp_to_index(ha_part)
                if ha_position is less than 0 or ha_position is greater than or equal to length(ha_current) then
                    give back yes
                end
                set ha_current to ha_current[ha_position]
            else if _dtp_is_array_builder(ha_current) then
                if not _dtp_is_index(ha_part) then
                    give back yes
                end
                set ha_get to _dtp_array_builder_get(ha_current, ha_part)
                if ha_get.found is no then
                    give back yes
                end
                set ha_current to ha_get.value
            else if is_record(ha_current) then
                set ha_is_builder to _dtp_is_builder(ha_current)
                if ha_is_builder is yes then
                    // Authenticated internal builders have already rejected
                    // reserved user keys at insertion time; membership is O(1)
                    // through the builder map without enumerating fields.
                    if not _dtp_has(ha_current, ha_part) then
                        give back no
                    end
                    set ha_current to _dtp_field(ha_current, ha_part)
                else
                    if _dtp_active is yes then
                        // Parser-created tables validate every key at parse
                        // time, so repeated path probes during a parse must
                        // not re-enumerate all existing fields (quadratic).
                        if _dtp_has_direct_field(ha_current, _dtp_builder_field) then
                            _dtp_fail("invalid internal TOML builder")
                        end
                        if _dtp_is_public_typed_value(ha_current) then
                            give back yes
                        end
                        if not _dtp_has(ha_current, ha_part) then
                            give back no
                        end
                        set ha_current to _dtp_field(ha_current, ha_part)
                    else
                        set ha_keys to keys(ha_current)
                        set ha_key_charge to length(ha_keys) + 1
                        for each ha_key in ha_keys
                            if is_text(ha_key) then
                                set ha_key_charge to ha_key_charge + length(ha_key)
                            end
                        end
                        set ha_work to ha_work + ha_key_charge
                        _dtp_parse_charge(ha_key_charge)
                        _dtp_lookup_work_check(ha_work)
                        if contains(ha_keys, _dtp_builder_field) then
                            _dtp_fail("invalid internal TOML builder")
                        end
                        if _dtp_has_legacy_nil_marker(ha_current, ha_keys, "__dtp_builder__") then
                            _dtp_fail("invalid internal TOML builder")
                        end
                        if _dtp_has_legacy_nil_marker(ha_current, ha_keys, "__dtp_wrapper__") then
                            _dtp_fail("invalid internal TOML wrapper")
                        end
                        _dtp_reject_reserved_record_keys(ha_keys)
                        if _dtp_is_public_typed_value(ha_current) then
                            give back yes
                        end
                        if not _dtp_has(ha_current, ha_part) then
                            give back no
                        end
                        set ha_current to _dtp_field(ha_current, ha_part)
                    end
                end
            else
                give back no
            end
            set ha_index to ha_index + 1
        end
        give back no
    end

    to _dtp_put_child(container, key, value)
        set pc_levels to []
        set pc_current to container
        set pc_done to no
        set pc_depth to 0
        set pc_work to 1
        while pc_done is no
            if is_list(pc_current) then
                set pc_depth to pc_depth + 1
                if pc_depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                set pc_work to pc_work + length(pc_current) + 1
                _dtp_lookup_work_check(pc_work)
                if _dtp_is_index(key) then
                    set pc_position to _dtp_to_index(key)
                    if pc_position is less than 0 or pc_position is greater than length(pc_current) then
                        _dtp_fail("array index is out of range")
                    end
                    set pc_result to []
                    set pc_index to 0
                    while pc_index is less than length(pc_current)
                        _dtp_parse_charge(1)
                        if pc_index is pc_position then
                            append("pc_result", value)
                        else
                            append("pc_result", pc_current[pc_index])
                        end
                        set pc_index to pc_index + 1
                    end
                    if pc_position is length(pc_current) then
                        _dtp_parse_charge(1)
                        append("pc_result", value)
                    end
                    set pc_current to pc_result
                    set pc_done to yes
                else if is_number(key) then
                    _dtp_fail("array index is out of range")
                else if length(pc_current) is 0 then
                    _dtp_fail("cannot descend into an empty array")
                else
                    append("pc_levels", {kind: "list", value: pc_current})
                    set pc_current to pc_current[length(pc_current) - 1]
                end
            else if _dtp_is_array_builder(pc_current) then
                set pc_depth to pc_depth + 1
                if pc_depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                set pc_work to pc_work + _dtp_array_builder_count(pc_current) + 1
                _dtp_lookup_work_check(pc_work)
                if _dtp_is_index(key) then
                    set pc_current to _dtp_array_builder_set(pc_current, key, value)
                    set pc_done to yes
                else if is_number(key) then
                    _dtp_fail("array index is out of range")
                else if _dtp_array_builder_count(pc_current) is 0 then
                    _dtp_fail("cannot descend into an empty array")
                else
                    append("pc_levels", {kind: "array", value: pc_current})
                    set pc_current to _dtp_array_builder_last(pc_current)
                end
            else
                if not is_record(pc_current) or _dtp_is_wrapper(pc_current) then
                    _dtp_fail("cannot write a key into " + type_of(pc_current))
                end
                set pc_current to _dtp_record_set(pc_current, key, value)
                set pc_done to yes
            end
        end
        set pc_level_index to length(pc_levels) - 1
        set pc_total_work to pc_work
        while pc_level_index is greater than or equal to 0
            set pc_level_rec to pc_levels[pc_level_index]
            if pc_level_rec.kind is "list" then
                set pc_level to pc_level_rec.value
                set pc_last to length(pc_level) - 1
                set pc_rebuilt to []
                set pc_index to 0
                while pc_index is less than length(pc_level)
                    if pc_index is pc_last then
                        append("pc_rebuilt", pc_current)
                    else
                        append("pc_rebuilt", pc_level[pc_index])
                    end
                    set pc_index to pc_index + 1
                end
                set pc_current to pc_rebuilt
                set pc_total_work to pc_total_work + length(pc_level) + 1
                _dtp_parse_charge(length(pc_level) + 1)
                _dtp_lookup_work_check(pc_total_work)
            else
                set pc_level to pc_level_rec.value
                set pc_old_tail to collections.field(pc_level, "tail")
                set pc_new_tail to {value: pc_current, prev: collections.field(pc_old_tail, "prev")}
                set pc_current to collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, pc_new_tail, _dtp_array_builder_count(pc_level)])
                set pc_total_work to pc_total_work + 1
                _dtp_parse_charge(1)
                _dtp_lookup_work_check(pc_total_work)
            end
            set pc_level_index to pc_level_index - 1
        end
        give back pc_current
    end

    to _dtp_set_path(container, path, value)
        if length(path) is 0 then
            give back value
        end
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        set sp_parents to [container]
        set sp_current to container
        set sp_depth to 0
        set sp_existing_depth to 0
        set sp_steps to 0
        set sp_work to 1
        while sp_depth is less than length(path) - 1
            set sp_steps to sp_steps + 1
            if sp_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                _dtp_fail("TOML path exceeds maximum depth")
            end
            set sp_key to path[sp_depth]
            set sp_step_charge to 1
            if is_text(sp_key) then
                set sp_step_charge to sp_step_charge + _dtp_byte_len(sp_key)
            end
            set sp_work to sp_work + sp_step_charge
            _dtp_parse_charge(sp_step_charge)
            _dtp_lookup_work_check(sp_work)
            set sp_next to nothing
            set sp_descended_only to no
            if is_list(sp_current) then
                if _dtp_is_index(sp_key) then
                    set sp_position to _dtp_to_index(sp_key)
                    if sp_position is greater than or equal to 0 and sp_position is less than length(sp_current) then
                        set sp_next to sp_current[sp_position]
                    end
                else if is_number(sp_key) then
                    _dtp_fail("array index is out of range")
                else if length(sp_current) is greater than 0 then
                    set sp_current to sp_current[length(sp_current) - 1]
                    set sp_descended_only to yes
                end
            else if _dtp_is_array_builder(sp_current) then
                if _dtp_is_index(sp_key) then
                    set sp_get to _dtp_array_builder_get(sp_current, sp_key)
                    if sp_get.found is yes then
                        set sp_next to sp_get.value
                    end
                else if is_number(sp_key) then
                    _dtp_fail("array index is out of range")
                else if _dtp_array_builder_count(sp_current) is greater than 0 then
                    set sp_current to _dtp_array_builder_last(sp_current)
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
                if sp_depth is less than length(path) - 1 then
                    if not is_list(sp_next) and not _dtp_is_array_builder(sp_next) then
                        if not is_record(sp_next) or _dtp_is_wrapper(sp_next) then
                            _dtp_fail("dotted keys cannot extend a scalar value")
                        end
                    end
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

    to _dtp_set_has(items, value)
        _dtp_require_active_call_context()
        if items is nothing then
            give back no
        end
        give back _dtp_map_lookup(items, value) is not nothing
    end

    to _dtp_get_header_parent(container, path)
        // Resolve a table-header parent path that may traverse one or more
        // active array-of-tables instances. Each list segment descends into
        // its most recent element, matching TOML's implicit latest-instance
        // semantics for nested headers such as [[a]] then [[a.b.c]].
        set hp_current to container
        set hp_index to 0
        while hp_index is less than length(path)
            _dtp_parse_charge(1)
            if is_list(hp_current) then
                if length(hp_current) is 0 then
                    _dtp_fail("an array table parent must be a table")
                end
                set hp_current to hp_current[length(hp_current) - 1]
            else if _dtp_is_array_builder(hp_current) then
                set hp_current to _dtp_array_builder_last(hp_current)
            end
            set hp_key to path[hp_index]
            if not is_record(hp_current) or _dtp_is_wrapper(hp_current) then
                _dtp_fail("an array table parent must be a table")
            end
            if not _dtp_has(hp_current, hp_key) then
                _dtp_fail("an array table parent must be a table")
            end
            set hp_current to _dtp_field(hp_current, hp_key)
            set hp_index to hp_index + 1
        end
        if is_list(hp_current) then
            if length(hp_current) is 0 then
                _dtp_fail("an array table parent must be a table")
            end
            set hp_current to hp_current[length(hp_current) - 1]
        else if _dtp_is_array_builder(hp_current) then
            set hp_current to _dtp_array_builder_last(hp_current)
        end
        if not is_record(hp_current) or _dtp_is_wrapper(hp_current) then
            _dtp_fail("an array table parent must be a table")
        end
        give back hp_current
    end

    to _dtp_append_instance_part(current, part)
        _dtp_parse_charge(1)
        if current is "" then
            give back part
        end
        give back current + "|" + part
    end

    to _dtp_prefix_reserve()
        if _dtp_prefix_serial is greater than or equal to DTP_MAX_PREFIX_ENTRIES then
            _dtp_fail("TOML prefix table exceeds maximum supported size")
        end
        set _dtp_prefix_serial to _dtp_prefix_serial + 1
        give back to_text(_dtp_prefix_serial - 1)
    end

    to _dtp_key_part_hash(key)
        _dtp_require_active_call_context()
        // Keys are interned by a length plus two independently salted 31-bit
        // hashes instead of the raw key text. This bounds stored path-ID keys
        // to a constant size so lookups stay O(1) in key length and never
        // grow quadratic with depth, while ~62 bits of hash make collisions
        // negligible even at the 4096 prefix-entry ceiling. Both hashes run
        // in a single byte pass and still charge work by key length.
        if not is_text(key) then
            _dtp_fail("TOML keys must be text")
        end
        set kph_byte_len to _dtp_utf8_len_bounded(key, DTP_MAX_SLOT_TEXT_LENGTH)
        if kph_byte_len is -2 then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        if kph_byte_len is less than 0 then
            _dtp_fail("text is not valid UTF-8")
        end
        set kph_text to key
        set kph_bytes to might fail bytes.from_text(kph_text)
        if kph_bytes is nothing then
            _dtp_fail("text is not valid UTF-8")
        end
        _dtp_parse_charge((length(kph_bytes) + 1) * 2)
        set kph_first to _dtp_hash_seed
        set kph_second to _dtp_hash_seed
        set kph_index to 0
        while kph_index is less than length(kph_bytes)
            set kph_byte to kph_bytes[kph_index]
            set kph_first to (kph_first * _dtp_hash_base + kph_byte + 1) % 2147483647
            set kph_second to (kph_second * _dtp_hash_mul + kph_byte + 3) % 2147483647
            set kph_index to kph_index + 1
        end
        set kph_first to (kph_first * _dtp_hash_mul + _dtp_hash_seed) % 2147483647
        set kph_second to (kph_second * _dtp_hash_base + _dtp_hash_seed + 1) % 2147483647
        set kph_base to "h" + to_text(length(kph_bytes)) + ":" + to_text(kph_first) + ":" + to_text(kph_second)
        // Collision-check the hash against the exact key text so two distinct
        // keys can never share a path/table identity even if the hash collides.
        set kph_bucket to _dtp_map_lookup(_dtp_key_registry, kph_base)
        set kph_entries to nothing
        if kph_bucket is not nothing then
            set kph_entries to kph_bucket[0]
        end
        if kph_entries is nothing then
            set kph_reg_result to _dtp_map_put_slot_status(_dtp_key_registry, _dtp_map_slot(kph_base), [[kph_text, 0]])
            set _dtp_key_registry to kph_reg_result[1]
            give back kph_base
        end
        set kph_index to 0
        while kph_index is less than length(kph_entries)
            if kph_index is greater than or equal to DTP_MAX_HASH_CHAIN then
                _dtp_fail("TOML key registry exceeds maximum supported collision work")
            end
            set kph_entry to kph_entries[kph_index]
            _dtp_parse_charge(length(kph_text) + 1)
            if kph_entry[0] is kph_text then
                if kph_entry[1] is 0 then
                    give back kph_base
                end
                give back kph_base + ":" + to_text(kph_entry[1])
            end
            set kph_index to kph_index + 1
        end
        if length(kph_entries) is greater than or equal to DTP_MAX_HASH_CHAIN then
            _dtp_fail("TOML key registry exceeds maximum supported collision work")
        end
        set kph_suffix to length(kph_entries)
        append("kph_entries", [kph_text, kph_suffix])
        set kph_reg_result to _dtp_map_put_slot_status(_dtp_key_registry, _dtp_map_slot(kph_base), kph_entries)
        set _dtp_key_registry to kph_reg_result[1]
        give back kph_base + ":" + to_text(kph_suffix)
    end

    to _dtp_prefix_child(parent_id, marker, part)
        _dtp_parse_charge(1)
        set pc_child_key to parent_id + "|" + marker + "|" + part
        set pc_slot to _dtp_map_slot(pc_child_key)
        set pc_entry to _dtp_map_lookup_slot(_dtp_prefix_ids, pc_slot)
        if pc_entry is nothing then
            set pc_child_id to _dtp_prefix_reserve()
            set pc_add_result to _dtp_map_add_slot_status(_dtp_prefix_ids, pc_slot, pc_child_id)
            set _dtp_prefix_ids to pc_add_result[1]
            give back pc_child_id
        end
        give back pc_entry[0]
    end

    to _dtp_prefix_keys(root, path)
        set pk_keys to []
        set pk_current to root
        set pk_parent_id to "root"
        set pk_index to 0
        while pk_index is less than length(path)
            _dtp_parse_charge(1)
            set pk_key to path[pk_index]
            set pk_handled to no
            if is_list(pk_current) then
                if is_number(pk_key) and not _dtp_is_index(pk_key) then
                    _dtp_fail("array index is out of range")
                end
                if _dtp_is_index(pk_key) then
                    set pk_number to _dtp_to_index(pk_key)
                    set pk_part to "i" + to_text(pk_number)
                    if pk_number is less than length(pk_current) then
                        set pk_current to pk_current[pk_number]
                    else
                        set pk_current to nothing
                    end
                    set pk_parent_id to _dtp_prefix_child(pk_parent_id, "l", pk_part)
                    set pk_handled to yes
                else
                    // Array-of-tables fallback: scope the remaining key to the
                    // last element (like _dtp_get_path_mode) but do NOT consume
                    // the segment. The key itself is encoded below, so sibling
                    // headers such as [a.b] and [a.c] stay distinct while
                    // repeated instances of [[a]] remain separated by index.
                    set pk_last to length(pk_current) - 1
                    if pk_last is greater than or equal to 0 then
                        set pk_current to pk_current[pk_last]
                        set pk_parent_id to _dtp_prefix_child(pk_parent_id, "l", "i" + to_text(pk_last))
                    else
                        set pk_current to nothing
                        set pk_parent_id to _dtp_prefix_child(pk_parent_id, "l", "i-1")
                    end
                end
            else if _dtp_is_array_builder(pk_current) then
                if is_number(pk_key) and not _dtp_is_index(pk_key) then
                    _dtp_fail("array index is out of range")
                end
                if _dtp_is_index(pk_key) then
                    set pk_number to _dtp_to_index(pk_key)
                    set pk_part to "i" + to_text(pk_number)
                    if pk_number is less than _dtp_array_builder_count(pk_current) then
                        set pk_get to _dtp_array_builder_get(pk_current, pk_number)
                        if pk_get.found is yes then
                            set pk_current to pk_get.value
                        else
                            set pk_current to nothing
                        end
                    else
                        set pk_current to nothing
                    end
                    set pk_parent_id to _dtp_prefix_child(pk_parent_id, "l", pk_part)
                    set pk_handled to yes
                else
                    set pk_last to _dtp_array_builder_count(pk_current) - 1
                    if pk_last is greater than or equal to 0 then
                        set pk_current to _dtp_array_builder_last(pk_current)
                        set pk_parent_id to _dtp_prefix_child(pk_parent_id, "l", "i" + to_text(pk_last))
                    else
                        set pk_current to nothing
                        set pk_parent_id to _dtp_prefix_child(pk_parent_id, "l", "i-1")
                    end
                end
            end
            if pk_handled is no then
                set pk_part to "k" + _dtp_key_part_hash(pk_key)
                if pk_current is nothing then
                else if _dtp_is_array_builder(pk_current) then
                    if _dtp_is_index(pk_key) then
                        set pk_get to _dtp_array_builder_get(pk_current, pk_key)
                        if pk_get.found is yes then
                            set pk_current to pk_get.value
                        else
                            set pk_current to nothing
                        end
                    else
                        set pk_current to nothing
                    end
                else if is_record(pk_current) then
                    if _dtp_has(pk_current, pk_key) then
                        set pk_current to _dtp_field(pk_current, pk_key)
                    else
                        set pk_current to nothing
                    end
                else if is_list(pk_current) then
                    if _dtp_is_index(pk_key) then
                        set pk_number to _dtp_to_index(pk_key)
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
                set pk_parent_id to _dtp_prefix_child(pk_parent_id, "r", pk_part)
            end
            append("pk_keys", pk_parent_id)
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

    to _dtp_ensure_table(container, path, allow_array, array_tables)
        if length(path) is 0 then
            if not is_record(container) then
                _dtp_fail("a table header must name a table")
            end
            give back container
        end
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        // Single incremental descent. The previous implementation re-walked
        // every prefix from the root at each depth, which was quadratic in
        // path depth times key length. Descend once, and when the first
        // missing level is reached attach the whole remaining chain with one
        // _dtp_set_path call.
        set et_root to container
        set et_current to container
        set et_depth to 0
        set et_steps to 0
        set et_work to 1
        while et_depth is less than length(path)
            set et_steps to et_steps + 1
            if et_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                _dtp_fail("TOML path exceeds maximum depth")
            end
            set et_key to path[et_depth]
            set et_step_charge to 1
            if is_text(et_key) then
                set et_step_charge to et_step_charge + _dtp_byte_len(et_key)
            end
            set et_work to et_work + et_step_charge
            _dtp_parse_charge(et_step_charge)
            _dtp_lookup_work_check(et_work)
            set et_next to nothing
            set et_consumed to yes
            if is_list(et_current) then
                if _dtp_is_index(et_key) then
                    set et_position to _dtp_to_index(et_key)
                    if et_position is less than length(et_current) then
                        set et_next to et_current[et_position]
                    end
                else if length(et_current) is greater than 0 then
                    set et_next to et_current[length(et_current) - 1]
                    set et_consumed to no
                end
            else if _dtp_is_array_builder(et_current) then
                if _dtp_is_index(et_key) then
                    set et_get to _dtp_array_builder_get(et_current, et_key)
                    if et_get.found is yes then
                        set et_next to et_get.value
                    end
                else if _dtp_array_builder_count(et_current) is greater than 0 then
                    set et_next to _dtp_array_builder_last(et_current)
                    set et_consumed to no
                end
            else if is_record(et_current) then
                if _dtp_is_wrapper(et_current) then
                    _dtp_fail("table header reuses an existing value key")
                end
                if _dtp_has(et_current, et_key) then
                    set et_next to _dtp_field(et_current, et_key)
                end
            end
            if et_consumed is no then
                if et_next is nothing then
                    _dtp_fail("table header reuses an existing value key")
                end
                set et_current to et_next
            else
                if et_next is nothing then
                    set et_root to _dtp_set_path(et_root, path, _dtp_new_builder())
                    give back et_root
                end
                if _dtp_is_wrapper(et_next) then
                    _dtp_fail("table header reuses an existing value key")
                else if is_list(et_next) or _dtp_is_array_builder(et_next) then
                    set et_prefix to _dtp_prefix(path, et_depth + 1)
                    set et_list_key to _dtp_table_instance_key(container, et_prefix)
                    if not _dtp_set_has(array_tables, et_list_key) then
                        _dtp_fail("a table header cannot extend a static array")
                    end
                    if et_depth is length(path) - 1 and allow_array is not yes then
                        _dtp_fail("a table header must name a table")
                    end
                else if not is_record(et_next) then
                    _dtp_fail("table header reuses an existing value key")
                end
                set et_current to et_next
                set et_depth to et_depth + 1
            end
        end
        give back et_root
    end

    to _dtp_prefix_ids_records(path, start_depth, parent_id)
        set pr_ids to []
        set pr_parent to parent_id
        set pr_index to start_depth
        while pr_index is less than length(path)
            _dtp_parse_charge(1)
            set pr_key to path[pr_index]
            set pr_part to "k" + _dtp_key_part_hash(pr_key)
            set pr_child_id to _dtp_prefix_child(pr_parent, "r", pr_part)
            set pr_parent to pr_child_id
            append("pr_ids", pr_child_id)
            set pr_index to pr_index + 1
        end
        give back pr_ids
    end

    to _dtp_new_set()
        give back nothing
    end

    to _dtp_add_unique(items, value)
        _dtp_require_active_call_context()
        set au_slot to _dtp_map_slot(value)
        set au_result to _dtp_map_add_slot_status(items, au_slot, yes)
        if _dtp_active is yes and au_result[0] is no then
            _dtp_parse_node_charge()
        end
        give back au_result[1]
    end

    to _dtp_set_put_checked(items, value)
        _dtp_require_active_call_context()
        // Return [already_present, updated_set] with an insertion-only put.
        set spc_slot to _dtp_map_slot(value)
        set spc_result to _dtp_map_add_slot_status(items, spc_slot, yes)
        if _dtp_active is yes and spc_result[0] is no then
            _dtp_parse_node_charge()
        end
        give back spc_result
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

    to _dtp_prefix_keys_in_namespace(prefix_keys, namespace_keys, start_index)
        set pn_index to start_index
        while pn_index is less than length(prefix_keys)
            if _dtp_set_has(namespace_keys, prefix_keys[pn_index]) then
                give back yes
            end
            set pn_index to pn_index + 1
        end
        give back no
    end

    to _dtp_dotted_prefix_conflict(container, path)
        // Walk a dotted path once and fail when an existing non-table value
        // (scalar, wrapper or list) would be overwritten by an implicit table.
        if length(path) is less than 2 then
            give back no
        end
        set dpc_current to container
        set dpc_index to 0
        while dpc_index is less than length(path) - 1
            if not is_record(dpc_current) or _dtp_is_wrapper(dpc_current) or _dtp_is_array_builder(dpc_current) then
                give back no
            end
            set dpc_key to path[dpc_index]
            if not _dtp_has(dpc_current, dpc_key) then
                give back no
            end
            set dpc_next to _dtp_field(dpc_current, dpc_key)
            if is_record(dpc_next) and not _dtp_is_wrapper(dpc_next) and not _dtp_is_array_builder(dpc_next) then
                set dpc_current to dpc_next
            else
                give back yes
            end
            set dpc_index to dpc_index + 1
        end
        give back no
    end

    to _dtp_paths_equal(left, right)
        if left is nothing or right is nothing then
            give back no
        end
        if length(left) is not length(right) then
            give back no
        end
        set pe_index to 0
        while pe_index is less than length(left)
            if left[pe_index] is not right[pe_index] then
                give back no
            end
            set pe_index to pe_index + 1
        end
        give back yes
    end

    to _dtp_common_prefix_length(left, right)
        if left is nothing or right is nothing then
            give back 0
        end
        set cp_limit to length(left)
        if length(right) is less than cp_limit then
            set cp_limit to length(right)
        end
        set cp_index to 0
        while cp_index is less than cp_limit
            if left[cp_index] is not right[cp_index] then
                give back cp_index
            end
            set cp_index to cp_index + 1
        end
        give back cp_limit
    end

    to _dtp_char_sizes_from_text(value)
        set cs_bytes to might fail bytes.from_text(value)
        if cs_bytes is nothing then
            _dtp_fail("source is not valid UTF-8")
            give back []
        end
        set cs_sizes to []
        if length(cs_bytes) is length(value) then
            give back cs_sizes
        end
        set cs_index to 0
        set cs_total to length(cs_bytes)
        while cs_index is less than cs_total
            set cs_byte to cs_bytes[cs_index]
            if cs_byte is less than 128 then
                append("cs_sizes", 1)
                set cs_index to cs_index + 1
            else
                set cs_size to 1
                if cs_byte is greater than or equal to 194 and cs_byte is less than or equal to 223 then
                    set cs_size to 2
                else if cs_byte is greater than or equal to 224 and cs_byte is less than or equal to 239 then
                    set cs_size to 3
                else if cs_byte is greater than or equal to 240 and cs_byte is less than or equal to 244 then
                    set cs_size to 4
                else
                    _dtp_fail("source is not valid UTF-8")
                    give back []
                end
                if cs_index + cs_size is greater than cs_total then
                    _dtp_fail("source is not valid UTF-8")
                    give back []
                end
                set cs_offset to 1
                while cs_offset is less than cs_size
                    set cs_cont to cs_bytes[cs_index + cs_offset]
                    set cs_min to 128
                    set cs_max to 191
                    if cs_offset is 1 then
                        if cs_byte is 224 then
                            set cs_min to 160
                        else if cs_byte is 237 then
                            set cs_max to 159
                        else if cs_byte is 240 then
                            set cs_min to 144
                        else if cs_byte is 244 then
                            set cs_max to 143
                        end
                    end
                    if cs_cont is less than cs_min or cs_cont is greater than cs_max then
                        _dtp_fail("source is not valid UTF-8")
                        give back []
                    end
                    set cs_offset to cs_offset + 1
                end
                append("cs_sizes", cs_size)
                set cs_index to cs_index + cs_size
            end
        end
        give back cs_sizes
    end

    to _dtp_char_size_at(index)
        if length(_dtp_char_sizes) is 0 then
            give back 1
        end
        if index is less than 0 or index is greater than or equal to length(_dtp_char_sizes) then
            give back 1
        end
        give back _dtp_char_sizes[index]
    end

    to _dtp_peek()
        if _dtp_pos is less than 0 or _dtp_pos is greater than or equal to _dtp_total then
            give back ""
        end
        give back text.slice(_dtp_source, _dtp_pos, 1)
    end

    to _dtp_peek_at(offset)
        set pa_index to _dtp_pos + offset
        if pa_index is less than 0 or pa_index is greater than or equal to _dtp_total then
            give back ""
        end
        give back text.slice(_dtp_source, pa_index, 1)
    end

    to _dtp_advance(count)
        set _dtp_pos to _dtp_pos + count
    end

    to _dtp_at_end()
        give back _dtp_pos is greater than or equal to _dtp_total
    end

    to _dtp_starts_with_text(prefix)
        if _dtp_pos is less than 0 then
            give back no
        end
        if _dtp_pos + length(prefix) is greater than _dtp_total then
            give back no
        end
        give back starts_with(text.slice(_dtp_source, _dtp_pos, length(prefix)), prefix)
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
        set ss_source to _dtp_source
        set ss_total to _dtp_total
        set ss_pos to _dtp_pos
        set ss_bytes to _dtp_source_bytes
        if _dtp_ascii_source is yes then
            while ss_pos is greater than or equal to 0 and ss_pos is less than ss_total
                set ss_byte to ss_bytes[ss_pos]
                if ss_byte is not 32 and ss_byte is not 9 then
                    break
                end
                set ss_pos to ss_pos + 1
            end
            set _dtp_pos to ss_pos
            give back nothing
        end
        set ss_running to yes
        while ss_running is yes
            if ss_pos is less than 0 or ss_pos is greater than or equal to ss_total then
                set ss_running to no
            else
                set ss_character to text.slice(ss_source, ss_pos, 1)
                if ss_character is " " or ss_character is "\t" then
                    set ss_pos to ss_pos + 1
                else
                    set ss_running to no
                end
            end
        end
        set _dtp_pos to ss_pos
    end

    to _dtp_skip_comment()
        set sc_source to _dtp_source
        set sc_bytes to _dtp_source_bytes
        set sc_total to _dtp_total
        set sc_pos to _dtp_pos
        set sc_has_hash to no
        if _dtp_ascii_source is yes then
            if sc_pos is greater than or equal to 0 and sc_pos is less than sc_total then
                if sc_bytes[sc_pos] is 35 then
                    set sc_has_hash to yes
                end
            end
            if sc_has_hash is yes then
                set sc_running to yes
                while sc_running is yes
                    if sc_pos is greater than or equal to sc_total then
                        set sc_running to no
                    else
                        set sc_byte to sc_bytes[sc_pos]
                        if sc_byte is 10 or sc_byte is 13 then
                            set sc_running to no
                        else if sc_byte is 127 then
                            set _dtp_pos to sc_pos
                            _dtp_fail("a comment cannot contain a raw control character")
                        else if sc_byte is less than 32 and sc_byte is not 9 then
                            set _dtp_pos to sc_pos
                            _dtp_fail("a comment cannot contain a raw control character")
                        else
                            set sc_pos to sc_pos + 1
                        end
                    end
                end
            end
            set _dtp_pos to sc_pos
            give back nothing
        end
        if sc_pos is greater than or equal to 0 then
            if sc_pos is less than sc_total then
                if text.slice(sc_source, sc_pos, 1) is "#" then
                    set sc_has_hash to yes
                end
            end
        end
        if sc_has_hash is yes then
            set sc_running to yes
            while sc_running is yes
                if sc_pos is greater than or equal to sc_total then
                    set sc_running to no
                else
                    set sc_character to text.slice(sc_source, sc_pos, 1)
                    if sc_character is "" or sc_character is "\n" or sc_character is "\r" then
                        set sc_running to no
                    else if text.index_of(_dtp_forbidden_controls, sc_character) is not nothing then
                        set _dtp_pos to sc_pos
                        _dtp_fail("a comment cannot contain a raw control character")
                    else
                        set sc_pos to sc_pos + 1
                    end
                end
            end
        end
        set _dtp_pos to sc_pos
    end

    to _dtp_skip_document_space()
        set sd_source to _dtp_source
        set sd_bytes to _dtp_source_bytes
        set sd_total to _dtp_total
        set sd_pos to _dtp_pos
        if _dtp_ascii_source is yes then
            set sd_running to yes
            while sd_running is yes
                if sd_pos is less than 0 or sd_pos is greater than or equal to sd_total then
                    set sd_running to no
                else
                    set sd_byte to sd_bytes[sd_pos]
                    if sd_byte is 32 or sd_byte is 9 or sd_byte is 10 then
                        set sd_pos to sd_pos + 1
                    else if sd_byte is 13 then
                        if sd_pos + 1 is greater than or equal to sd_total then
                            set _dtp_pos to sd_pos
                            _dtp_fail("a carriage return must be followed by a line feed")
                        end
                        if sd_bytes[sd_pos + 1] is not 10 then
                            set _dtp_pos to sd_pos
                            _dtp_fail("a carriage return must be followed by a line feed")
                        end
                        set sd_pos to sd_pos + 2
                    else if sd_byte is 35 then
                        set _dtp_pos to sd_pos
                        _dtp_skip_comment()
                        set sd_pos to _dtp_pos
                    else
                        set sd_running to no
                    end
                end
            end
            set _dtp_pos to sd_pos
            give back nothing
        end
        set sd_running to yes
        while sd_running is yes
            if sd_pos is less than 0 or sd_pos is greater than or equal to sd_total then
                set sd_running to no
            else
                set sd_character to text.slice(sd_source, sd_pos, 1)
                if sd_character is " " or sd_character is "\t" or sd_character is "\n" then
                    set sd_pos to sd_pos + 1
                else if sd_character is "\r" then
                    set sd_cr_ok to no
                    if sd_pos + 1 is less than sd_total then
                        if text.slice(sd_source, sd_pos + 1, 1) is "\n" then
                            set sd_cr_ok to yes
                        end
                    end
                    if sd_cr_ok is no then
                        set _dtp_pos to sd_pos
                        _dtp_fail("a carriage return must be followed by a line feed")
                    end
                    set sd_pos to sd_pos + 2
                else if sd_character is "#" then
                    set _dtp_pos to sd_pos
                    _dtp_skip_comment()
                    set sd_pos to _dtp_pos
                else
                    set sd_running to no
                end
            end
        end
        set _dtp_pos to sd_pos
    end

    to _dtp_finish_line()
        set fl_source to _dtp_source
        set fl_bytes to _dtp_source_bytes
        set fl_total to _dtp_total
        set fl_pos to _dtp_pos
        if _dtp_ascii_source is yes then
            while fl_pos is greater than or equal to 0 and fl_pos is less than fl_total
                set fl_byte to fl_bytes[fl_pos]
                if fl_byte is not 32 and fl_byte is not 9 then
                    break
                end
                set fl_pos to fl_pos + 1
            end
            set fl_is_comment to no
            if fl_pos is greater than or equal to 0 and fl_pos is less than fl_total then
                if fl_bytes[fl_pos] is 35 then
                    set fl_is_comment to yes
                end
            end
            if fl_is_comment is yes then
                set _dtp_pos to fl_pos
                _dtp_skip_comment()
                set fl_pos to _dtp_pos
            end
            if fl_pos is greater than or equal to fl_total then
                set _dtp_pos to fl_pos
                give back nothing
            end
            set fl_byte to fl_bytes[fl_pos]
            if fl_byte is 10 then
                set _dtp_pos to fl_pos + 1
                give back nothing
            end
            if fl_byte is 13 then
                if fl_pos + 1 is greater than or equal to fl_total then
                    set _dtp_pos to fl_pos
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                if fl_bytes[fl_pos + 1] is not 10 then
                    set _dtp_pos to fl_pos
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                set _dtp_pos to fl_pos + 2
                give back nothing
            end
            set _dtp_pos to fl_pos
            _dtp_fail("unexpected text after a TOML expression")
            give back nothing
        end
        while fl_pos is greater than or equal to 0 and fl_pos is less than fl_total
            set fl_character to text.slice(fl_source, fl_pos, 1)
            if fl_character is " " or fl_character is "\t" then
                set fl_pos to fl_pos + 1
            else
                break
            end
        end
        set fl_is_comment to no
        if fl_pos is greater than or equal to 0 then
            if fl_pos is less than fl_total then
                if text.slice(fl_source, fl_pos, 1) is "#" then
                    set fl_is_comment to yes
                end
            end
        end
        if fl_is_comment is yes then
            set _dtp_pos to fl_pos
            _dtp_skip_comment()
            set fl_pos to _dtp_pos
        end
        if fl_pos is greater than or equal to fl_total then
            set _dtp_pos to fl_pos
            give back nothing
        end
        set fl_character to text.slice(fl_source, fl_pos, 1)
        if fl_character is "\n" then
            set _dtp_pos to fl_pos + 1
            give back nothing
        end
        if fl_character is "\r" then
            set fl_cr_ok to no
            if fl_pos + 1 is less than fl_total then
                if text.slice(fl_source, fl_pos + 1, 1) is "\n" then
                    set fl_cr_ok to yes
                end
            end
            if fl_cr_ok is no then
                set _dtp_pos to fl_pos
                _dtp_fail("a carriage return must be followed by a line feed")
            end
            set _dtp_pos to fl_pos + 2
            give back nothing
        end
        set _dtp_pos to fl_pos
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
        set bs_source to _dtp_source
        set bs_total to _dtp_total
        set bs_pos to _dtp_pos + 1
        set bs_parts to []
        set bs_size to 0
        set bs_running to yes
        while bs_running is yes
            if bs_pos is less than 0 or bs_pos is greater than or equal to bs_total then
                set _dtp_pos to bs_pos
                _dtp_fail("unterminated basic string")
            end
            set bs_character to text.slice(bs_source, bs_pos, 1)
            if bs_character is "\"" then
                set bs_pos to bs_pos + 1
                set bs_running to no
            else if bs_character is "\\" then
                set bs_pos to bs_pos + 1
                set _dtp_pos to bs_pos
                set bs_escaped to _dtp_parse_escape()
                set bs_size to bs_size + _dtp_byte_len(bs_escaped)
                if bs_size is greater than limit then
                    _dtp_fail(limit_reason)
                end
                append("bs_parts", bs_escaped)
                set bs_pos to _dtp_pos
            else if bs_character is "\n" or bs_character is "\r" then
                set _dtp_pos to bs_pos
                _dtp_fail("a basic string cannot contain a newline")
            else if text.index_of(_dtp_forbidden_controls, bs_character) is not nothing then
                set _dtp_pos to bs_pos
                _dtp_fail("a basic string cannot contain a raw control character")
            else
                set bs_size to bs_size + _dtp_char_size_at(bs_pos)
                if bs_size is greater than limit then
                    set _dtp_pos to bs_pos
                    _dtp_fail(limit_reason)
                end
                append("bs_parts", bs_character)
                set bs_pos to bs_pos + 1
            end
        end
        set _dtp_pos to bs_pos
        give back text.join(bs_parts, "")
    end

    to _dtp_parse_literal_string(limit, limit_reason)
        set ls_source to _dtp_source
        set ls_total to _dtp_total
        set ls_pos to _dtp_pos + 1
        set ls_parts to []
        set ls_size to 0
        set ls_running to yes
        while ls_running is yes
            if ls_pos is less than 0 or ls_pos is greater than or equal to ls_total then
                set _dtp_pos to ls_pos
                _dtp_fail("unterminated literal string")
            end
            set ls_character to text.slice(ls_source, ls_pos, 1)
            if ls_character is "'" then
                set ls_pos to ls_pos + 1
                set ls_running to no
            else if ls_character is "\n" or ls_character is "\r" then
                set _dtp_pos to ls_pos
                _dtp_fail("a literal string cannot contain a newline")
            else if text.index_of(_dtp_forbidden_controls, ls_character) is not nothing then
                set _dtp_pos to ls_pos
                _dtp_fail("a literal string cannot contain a raw control character")
            else
                set ls_size to ls_size + _dtp_char_size_at(ls_pos)
                if ls_size is greater than limit then
                    set _dtp_pos to ls_pos
                    _dtp_fail(limit_reason)
                end
                append("ls_parts", ls_character)
                set ls_pos to ls_pos + 1
            end
        end
        set _dtp_pos to ls_pos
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
        set pk_start to _dtp_pos
        set pk_pos to _dtp_pos
        set pk_total to _dtp_total
        if _dtp_ascii_source is yes then
            set pk_bytes to _dtp_source_bytes
            set pk_running to yes
            while pk_running is yes
                if pk_pos is less than 0 or pk_pos is greater than or equal to pk_total then
                    set pk_running to no
                else
                    set pk_byte to pk_bytes[pk_pos]
                    if (pk_byte is greater than or equal to 48 and pk_byte is less than or equal to 57) or (pk_byte is greater than or equal to 65 and pk_byte is less than or equal to 90) or (pk_byte is greater than or equal to 97 and pk_byte is less than or equal to 122) or pk_byte is 95 or pk_byte is 45 then
                        if pk_pos - pk_start is greater than or equal to DTP_MAX_KEY_LENGTH then
                            set _dtp_pos to pk_pos
                            _dtp_fail("TOML key exceeds maximum supported length")
                        end
                        set pk_pos to pk_pos + 1
                    else
                        set pk_running to no
                    end
                end
            end
            set _dtp_pos to pk_pos
            if pk_pos - pk_start is 0 then
                _dtp_fail("expected a TOML key")
            end
            give back text.slice(_dtp_source, pk_start, pk_pos - pk_start)
        end
        set pk_source to _dtp_source
        set pk_running to yes
        while pk_running is yes
            if pk_pos is less than 0 or pk_pos is greater than or equal to pk_total then
                set pk_running to no
            else
                set pk_character to text.slice(pk_source, pk_pos, 1)
                if text.index_of(DTP_BARE_KEY_CHARS, pk_character) is nothing then
                    set pk_running to no
                else
                    if pk_pos - pk_start is greater than or equal to DTP_MAX_KEY_LENGTH then
                        set _dtp_pos to pk_pos
                        _dtp_fail("TOML key exceeds maximum supported length")
                    end
                    set pk_pos to pk_pos + 1
                end
            end
        end
        set _dtp_pos to pk_pos
        if pk_pos - pk_start is 0 then
            _dtp_fail("expected a TOML key")
        end
        set pk_key to text.slice(pk_source, pk_start, pk_pos - pk_start)
        give back _dtp_check_key_size(pk_key)
    end

    to _dtp_parse_key_path()
        set kp_path to []
        set kp_running to yes
        while kp_running is yes
            _dtp_parse_charge(1)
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
        if text.index_of(token, "_") is nothing then
            give back yes
        end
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
        set or_clean to _dtp_strip_leading_zeros(digits)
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
        set bi_bytes to might fail bytes.from_text(digits)
        if bi_bytes is nothing then
            _dtp_fail("invalid digit in a based integer")
        end
        set bi_index to 0
        set bi_clean_start to -1
        while bi_index is less than length(bi_bytes)
            set bi_code to bi_bytes[bi_index]
            set bi_digit to -1
            if bi_code is greater than or equal to 48 and bi_code is less than or equal to 57 then
                set bi_digit to bi_code - 48
            else if bi_code is greater than or equal to 97 and bi_code is less than or equal to 102 then
                set bi_digit to bi_code - 87
            else if bi_code is greater than or equal to 65 and bi_code is less than or equal to 70 then
                set bi_digit to bi_code - 55
            end
            if bi_digit is less than 0 then
                _dtp_fail("invalid digit in a based integer")
            end
            if bi_digit is greater than or equal to base then
                _dtp_fail("digit is too large for the integer base")
            end
            if bi_clean_start is less than 0 and bi_digit is not 0 then
                set bi_clean_start to bi_index
            end
            set bi_index to bi_index + 1
        end
        if bi_clean_start is less than 0 then
            set bi_clean to "0"
        else if bi_clean_start is greater than 0 then
            set bi_clean to text.slice(digits, bi_clean_start, length(digits) - bi_clean_start)
        else
            set bi_clean to digits
        end
        if _dtp_integer_out_of_range(bi_clean, base, no) then
            _dtp_fail("integer is out of range")
        end
        set bi_limit to 63
        if base is 16 then
            set bi_limit to 16
        else if base is 8 then
            set bi_limit to 21
        end
        if length(bi_clean) is greater than bi_limit then
            _dtp_fail("integer is out of range")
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
        // Preserve the exact decimal object end-to-end; never round a 64-bit
        // integer through binary floating point.
        give back bi_exact
    end

    to _dtp_valid_float(value)
        set vf_before_dot to 0
        set vf_after_dot to 0
        set vf_exponent_digits to 0
        set vf_exponent_significant to 0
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
                    if vf_exponent_digits is greater than DTP_MAX_FLOAT_EXPONENT_SCAN_DIGITS then
                        give back no
                    end
                    // TOML allows zero-prefixed exponent digits; only the
                    // significant digits count toward the range bound.
                    if vf_exponent_significant is greater than 0 or vf_character is not "0" then
                        set vf_exponent_significant to vf_exponent_significant + 1
                        if vf_exponent_significant is greater than DTP_MAX_FLOAT_EXPONENT_DIGITS then
                            give back no
                        end
                    end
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

    to _dtp_valid_time_with_offset(value, offset)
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
        if vt_second is 60 then
            set vt_leap_ok to no
            if offset is nothing then
                if vt_hour is 23 and vt_minute is 59 then
                    set vt_leap_ok to yes
                end
            else
                set vt_offset_minutes to 0
                if offset is not "Z" and offset is not "z" then
                    set vt_offset_hour to to_number(text.slice(offset, 1, 2))
                    set vt_offset_minute to to_number(text.slice(offset, 4, 2))
                    set vt_offset_minutes to vt_offset_hour * 60 + vt_offset_minute
                    if text.slice(offset, 0, 1) is "-" then
                        set vt_offset_minutes to 0 - vt_offset_minutes
                    end
                end
                set vt_utc_minutes to vt_hour * 60 + vt_minute - vt_offset_minutes
                while vt_utc_minutes is less than 0
                    set vt_utc_minutes to vt_utc_minutes + 1440
                end
                while vt_utc_minutes is greater than or equal to 1440
                    set vt_utc_minutes to vt_utc_minutes - 1440
                end
                if vt_utc_minutes is 23 * 60 + 59 then
                    set vt_leap_ok to yes
                end
            end
            if vt_leap_ok is no then
                give back no
            end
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

    to _dtp_valid_time(value)
        give back _dtp_valid_time_with_offset(value, nothing)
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
        if vdt_offset is not nothing then
            if not _dtp_valid_offset(vdt_offset) then
                give back no
            end
        end
        if not _dtp_valid_time_with_offset(vdt_local, vdt_offset) then
            give back no
        end
        give back yes
    end

    to _dtp_parse_number(token)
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
            set pn_integer_value to _dtp_exact_integer(pn_raw)
            give back _dtp_wrap("integer", pn_integer_value, pn_raw)
        end
        if _dtp_valid_float(pn_text) then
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

    to _dtp_try_ascii_small_integer()
        if _dtp_ascii_source is no then
            give back nothing
        end
        set asi_bytes to _dtp_source_bytes
        set asi_total to _dtp_total
        set asi_pos to _dtp_pos
        if asi_pos is less than 0 or asi_pos is greater than or equal to asi_total then
            give back nothing
        end
        set asi_start to asi_pos
        set asi_byte to asi_bytes[asi_pos]
        if asi_byte is 45 then
            if asi_pos + 1 is greater than or equal to asi_total then
                give back nothing
            end
            set asi_pos to asi_pos + 1
            set asi_byte to asi_bytes[asi_pos]
            if asi_byte is 48 then
                if asi_pos + 1 is less than asi_total then
                    set asi_next to asi_bytes[asi_pos + 1]
                    if asi_next is greater than or equal to 48 and asi_next is less than or equal to 57 then
                        give back nothing
                    end
                end
            end
        else if asi_byte is 48 then
            if asi_pos + 1 is less than asi_total then
                set asi_next to asi_bytes[asi_pos + 1]
                if asi_next is greater than or equal to 48 and asi_next is less than or equal to 57 then
                    give back nothing
                end
            end
        end
        if asi_byte is less than 48 or asi_byte is greater than 57 then
            give back nothing
        end
        set asi_digits to 0
        set asi_scanning to yes
        while asi_scanning is yes
            if asi_pos is greater than or equal to asi_total then
                set asi_scanning to no
            else
                set asi_byte to asi_bytes[asi_pos]
                if asi_byte is greater than or equal to 48 and asi_byte is less than or equal to 57 then
                    set asi_digits to asi_digits + 1
                    if asi_digits is greater than 15 then
                        give back nothing
                    end
                    set asi_pos to asi_pos + 1
                else
                    set asi_scanning to no
                end
            end
        end
        if asi_pos is less than asi_total then
            set asi_byte to asi_bytes[asi_pos]
            if asi_byte is not 32 and asi_byte is not 9 and asi_byte is not 10 and asi_byte is not 13 and asi_byte is not 44 and asi_byte is not 93 and asi_byte is not 125 and asi_byte is not 35 then
                give back nothing
            end
        end
        set asi_token to text.slice(_dtp_source, asi_start, asi_pos - asi_start)
        set _dtp_pos to asi_pos
        set asi_value to to_number(asi_token)
        if asi_token is "-0" then
            give back _dtp_wrap("integer", _dtp_exact_integer(asi_token), asi_token)
        end
        // The accepted token has at most 15 digits (always below 2^53), so
        // this plain number is exact; larger integers take the wrapper path.
        give back asi_value
    end

    to _dtp_try_fast_decimal_integer(token)
        set fd_len to length(token)
        if fd_len is 0 or fd_len is greater than 16 then
            give back nothing
        end
        set fd_bytes to might fail bytes.from_text(token)
        if fd_bytes is nothing or length(fd_bytes) is not fd_len then
            give back nothing
        end
        set fd_start to 0
        if fd_bytes[0] is 45 then
            if fd_len is 1 then
                give back nothing
            end
            set fd_start to 1
        else if fd_bytes[0] is 43 then
            give back nothing
        end
        set fd_digits to fd_len - fd_start
        if fd_digits is greater than 15 then
            give back nothing
        end
        if fd_digits is greater than 1 and fd_bytes[fd_start] is 48 then
            give back nothing
        end
        set fd_index to fd_start
        while fd_index is less than fd_len
            set fd_byte to fd_bytes[fd_index]
            if fd_byte is less than 48 or fd_byte is greater than 57 then
                give back nothing
            end
            set fd_index to fd_index + 1
        end
        give back _dtp_wrap("integer", _dtp_exact_integer(token), token)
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
        set st_fast_int to _dtp_try_fast_decimal_integer(token)
        if st_fast_int is not nothing then
            give back st_fast_int
        end
        if length(token) is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
            set st_cap_text to token
            if starts_with(st_cap_text, "+") or starts_with(st_cap_text, "-") then
                set st_cap_text to text.slice(st_cap_text, 1, length(st_cap_text) - 1)
            end
            if length(st_cap_text) is greater than 0 and _dtp_is_digit(text.slice(st_cap_text, 0, 1)) then
                set st_cap_lower to lowercase(st_cap_text)
                if not starts_with(st_cap_lower, "0x") and not starts_with(st_cap_lower, "0o") and not starts_with(st_cap_lower, "0b") then
                    _dtp_fail("TOML value token exceeds maximum supported length")
                end
            end
        end
        set st_dt_candidate to no
        if length(token) is greater than or equal to 8 then
            if text.index_of(token, ":") is not nothing then
                set st_dt_candidate to yes
            else if text.index_of(token, "-") is not nothing then
                set st_dt_candidate to yes
            end
        end
        if st_dt_candidate is yes then
            if _dtp_valid_datetime(token) then
                give back _dtp_wrap("datetime", token, token)
            end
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

    to _dtp_is_date_prefix(value)
        if length(value) is not 10 then
            give back no
        end
        if text.slice(value, 4, 1) is not "-" or text.slice(value, 7, 1) is not "-" then
            give back no
        end
        set dp_index to 0
        while dp_index is less than 10
            if dp_index is not 4 and dp_index is not 7 then
                if not _dtp_is_digit(text.slice(value, dp_index, 1)) then
                    give back no
                end
            end
            set dp_index to dp_index + 1
        end
        give back yes
    end

    to _dtp_scan_bare_token()
        set sb_start to _dtp_pos
        set sb_pos to _dtp_pos
        set sb_total to _dtp_total
        set sb_source to _dtp_source
        set sb_size to 0
        if _dtp_ascii_source is yes then
            set sb_bytes to _dtp_source_bytes
            set sb_running to yes
            while sb_running is yes
                if sb_pos is less than 0 or sb_pos is greater than or equal to sb_total then
                    set sb_running to no
                else
                    set sb_byte to sb_bytes[sb_pos]
                    if sb_byte is greater than 32 and sb_byte is less than 127 and sb_byte is not 35 and sb_byte is not 44 and sb_byte is not 93 and sb_byte is not 125 then
                        set sb_size to sb_size + 1
                        if sb_size is greater than DTP_MAX_TOKEN_LENGTH then
                            set _dtp_pos to sb_pos
                            _dtp_fail("TOML value token exceeds maximum supported length")
                        end
                        set sb_pos to sb_pos + 1
                    else if sb_byte is 32 then
                        set sb_date_space to no
                        if _dtp_is_date_prefix(text.slice(sb_source, sb_start, sb_pos - sb_start)) then
                            if sb_pos + 1 is less than sb_total then
                                set sb_next_byte to sb_bytes[sb_pos + 1]
                                if sb_next_byte is greater than or equal to 48 and sb_next_byte is less than or equal to 57 then
                                    set sb_date_space to yes
                                end
                            end
                        end
                        if sb_date_space is yes then
                            set sb_size to sb_size + 1
                            if sb_size is greater than DTP_MAX_TOKEN_LENGTH then
                                set _dtp_pos to sb_pos
                                _dtp_fail("TOML value token exceeds maximum supported length")
                            end
                            set sb_pos to sb_pos + 1
                        else
                            set sb_running to no
                        end
                    else
                        set sb_running to no
                    end
                end
            end
            set _dtp_pos to sb_pos
            give back trim(text.slice(sb_source, sb_start, sb_pos - sb_start))
        end
        set sb_running to yes
        while sb_running is yes
            if sb_pos is less than 0 or sb_pos is greater than or equal to sb_total then
                set sb_running to no
            else
                set sb_character to text.slice(sb_source, sb_pos, 1)
                if sb_character is " " or sb_character is "\t" then
                    set sb_date_space to no
                    if sb_character is " " then
                        if _dtp_is_date_prefix(text.slice(sb_source, sb_start, sb_pos - sb_start)) then
                            if sb_pos + 1 is less than sb_total then
                                set sb_next to text.slice(sb_source, sb_pos + 1, 1)
                                if text.index_of("0123456789", sb_next) is not nothing then
                                    set sb_date_space to yes
                                end
                            end
                        end
                    end
                    if sb_date_space is yes then
                        set sb_size to sb_size + _dtp_char_size_at(sb_pos)
                        if sb_size is greater than DTP_MAX_TOKEN_LENGTH then
                            set _dtp_pos to sb_pos
                            _dtp_fail("TOML value token exceeds maximum supported length")
                        end
                        set sb_pos to sb_pos + 1
                    else
                        set sb_running to no
                    end
                else if sb_character is "" or sb_character is "," or sb_character is "]" or sb_character is "}" or sb_character is "#" or sb_character is "\n" or sb_character is "\r" or text.index_of(_dtp_forbidden_controls, sb_character) is not nothing then
                    set sb_running to no
                else
                    set sb_size to sb_size + _dtp_char_size_at(sb_pos)
                    if sb_size is greater than DTP_MAX_TOKEN_LENGTH then
                        set _dtp_pos to sb_pos
                        _dtp_fail("TOML value token exceeds maximum supported length")
                    end
                    set sb_pos to sb_pos + 1
                end
            end
        end
        set _dtp_pos to sb_pos
        give back trim(text.slice(sb_source, sb_start, sb_pos - sb_start))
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

    to _dtp_materialize_items(prefix, item_head, item_count)
        set mi_reversed to []
        set mi_node to item_head
        while mi_node is not nothing
            append("mi_reversed", mi_node.value)
            set mi_node to mi_node.next
        end
        set mi_items to []
        if prefix is not nothing then
            set mi_prefix_index to 0
            while mi_prefix_index is less than length(prefix)
                append("mi_items", prefix[mi_prefix_index])
                set mi_prefix_index to mi_prefix_index + 1
            end
        end
        set mi_index to length(mi_reversed) - 1
        while mi_index is greater than or equal to 0
            append("mi_items", mi_reversed[mi_index])
            set mi_index to mi_index - 1
        end
        give back mi_items
    end

    to _dtp_flat_result(ok, value, items, start_nodes, start_work)
        give back {ok: ok, value: value, items: items, nodes: _dtp_parse_nodes - start_nodes, work: _dtp_parse_work - start_work}
    end

    to _dtp_try_flat_array(start_depth)
        // Account for all scalar work/nodes consumed by this speculative
        // attempt and return exact deltas. The caller commits them once
        // through a single ownership boundary; on fallback the returned
        // items are the already-parsed scalar prefix the general parser owns.
        set fa_start_nodes to _dtp_parse_nodes
        set fa_start_work to _dtp_parse_work
        _dtp_advance(1)
        set fa_items to []
        _dtp_skip_collection_space()
        if _dtp_peek() is "]" then
            _dtp_advance(1)
            give back _dtp_flat_result(yes, fa_items, [], fa_start_nodes, fa_start_work)
        end
        if start_depth is greater than DTP_MAX_DEPTH then
            _dtp_fail("maximum TOML nesting depth exceeded")
        end
        set fa_running to yes
        while fa_running is yes
            set fa_character to _dtp_peek()
            if fa_character is "" or fa_character is "," or fa_character is "]" then
                _dtp_fail("expected a TOML value")
            end
            if fa_character is "[" or fa_character is "{" then
                give back _dtp_flat_result(no, nothing, fa_items, fa_start_nodes, fa_start_work)
            end
            _dtp_parse_charge(1)
            set fa_value to nothing
            if fa_character is "\"" then
                if _dtp_starts_with_text("\"\"\"") then
                    set fa_value to _dtp_parse_multiline_basic()
                else
                    set fa_value to _dtp_parse_basic_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length")
                end
            else if fa_character is "'" then
                if _dtp_starts_with_text("'''") then
                    set fa_value to _dtp_parse_multiline_literal()
                else
                    set fa_value to _dtp_parse_literal_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length")
                end
            else
                if _dtp_ascii_source is yes and ((fa_character is "-") or (_dtp_is_digit(fa_character))) then
                    set fa_fast_int to _dtp_try_ascii_small_integer()
                    if fa_fast_int is not nothing then
                        set fa_value to fa_fast_int
                    end
                end
                if fa_value is nothing then
                    set fa_token to _dtp_scan_bare_token()
                    if fa_token is "" then
                        _dtp_fail("expected a TOML value")
                    end
                    set fa_value to _dtp_parse_scalar_token(fa_token)
                end
            end
            _dtp_parse_node_charge()
            append("fa_items", fa_value)
            _dtp_skip_collection_space()
            if _dtp_at_end() then
                _dtp_fail("unterminated array")
            end
            if _dtp_peek() is "," then
                _dtp_advance(1)
                _dtp_skip_collection_space()
                if _dtp_peek() is "]" then
                    _dtp_advance(1)
                    set fa_running to no
                end
            else if _dtp_peek() is "]" then
                _dtp_advance(1)
                set fa_running to no
            else
                _dtp_fail("expected ',' or ']' in an array")
            end
        end
        give back _dtp_flat_result(yes, fa_items, [], fa_start_nodes, fa_start_work)
    end

    to _dtp_parse_value(start_depth)
        _dtp_skip_spaces()
        set vp_first to _dtp_peek()
        if vp_first is "[" then
            set fa_base_nodes to _dtp_parse_nodes
            set fa_base_work to _dtp_parse_work
            set _dtp_speculative to yes
            set fa_try to _dtp_try_flat_array(start_depth)
            set _dtp_speculative to no
            // Single budget ownership boundary: discard speculative counter
            // mutations and commit the measured nodes/work exactly once. On
            // fallback fa_prefix_owned holds the scalar prefix already parsed
            // and paid for, so the general parser adopts it without reparsing.
            set _dtp_parse_nodes to fa_base_nodes + fa_try.nodes
            set _dtp_parse_work to fa_base_work + fa_try.work
            _dtp_parse_budget_check()
            if fa_try.ok is yes then
                give back fa_try.value
            end
            set fa_prefix_owned to fa_try.items
        else if vp_first is not "{" then
            if vp_first is "" then
                _dtp_fail("expected a TOML value")
            end
            if vp_first is "\"" then
                if _dtp_starts_with_text("\"\"\"") then
                    give back _dtp_parse_multiline_basic()
                end
                give back _dtp_parse_basic_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length")
            end
            if vp_first is "'" then
                if _dtp_starts_with_text("'''") then
                    give back _dtp_parse_multiline_literal()
                end
                give back _dtp_parse_literal_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length")
            end
            if _dtp_ascii_source is yes and ((vp_first is "-") or (_dtp_is_digit(vp_first))) then
                set vp_fast_int to _dtp_try_ascii_small_integer()
                if vp_fast_int is not nothing then
                    give back vp_fast_int
                end
            end
            set vp_fast_token to _dtp_scan_bare_token()
            if vp_fast_token is "" then
                _dtp_fail("expected a TOML value")
            end
            give back _dtp_parse_scalar_token(vp_fast_token)
        end
        if vp_first is "[" then
            // Adopt the owned scalar prefix into the general array frame;
            // materialization emits it first and linked-tail items after it.
            set vp_stack to collections.deque([{kind: "array", item_head: nothing, item_count: length(fa_prefix_owned), prefix: fa_prefix_owned, table: _dtp_new_builder(), path: [], depth: start_depth}])
        else
            set vp_stack to collections.deque()
        end

        set vp_result to nothing
        set vp_done to no
        set vp_mode to "value"
        while vp_done is no
            _dtp_parse_charge(1)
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
                            set vp_value to _dtp_materialize_items(vp_top.prefix, vp_top.item_head, vp_top.item_count)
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
                        set vp_stack to collections.push_right(vp_stack, {kind: "array", item_head: nothing, item_count: 0, prefix: [], table: _dtp_new_builder(), path: [], depth: vp_container_depth})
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
                        set vp_fast_int to nothing
                        if _dtp_ascii_source is yes and ((vp_character is "-") or _dtp_is_digit(vp_character)) then
                            set vp_fast_int to _dtp_try_ascii_small_integer()
                        end
                        if vp_fast_int is not nothing then
                            set vp_value to vp_fast_int
                        else
                            set vp_token to _dtp_scan_bare_token()
                            if vp_token is "" then
                                _dtp_fail("expected a TOML value")
                            end
                            set vp_value to _dtp_parse_scalar_token(vp_token)
                        end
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
                    set vp_value to _dtp_materialize_items(vp_top.prefix, vp_top.item_head, vp_top.item_count)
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
                        _dtp_parse_node_charge()
                        set vp_top.item_head to {value: vp_value, next: vp_top.item_head}
                        set vp_top.item_count to vp_top.item_count + 1
                        set vp_stack to _dtp_stack_replace_top(vp_stack, vp_top)
                        set vp_mode to "after_array_value"
                    else
                        if _dtp_path_in_namespaces(vp_top.table, vp_top.path, vp_top.immutable) then
                            _dtp_fail("an inline table is immutable")
                        end
                        if _dtp_dotted_prefix_conflict(vp_top.table, vp_top.path) then
                            _dtp_fail("dotted keys cannot extend a scalar value")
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

    to _dtp_finalize_ready(value)
        if _dtp_is_wrapper(value) then
            give back no
        end
        if _dtp_is_array_builder(value) then
            give back no
        end
        if is_list(value) then
            set fr_index to 0
            set fr_count to length(value)
            if fr_count is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            while fr_index is less than fr_count
                set fr_item to value[fr_index]
                if _dtp_is_wrapper(fr_item) then
                    give back no
                else if is_record(fr_item) or is_list(fr_item) then
                    give back no
                else
                    set fr_index to fr_index + 1
                end
            end
            give back yes
        end
        if is_record(value) then
            give back no
        end
        give back yes
    end

    to _dtp_try_fast_top_level_assignment()
        // Fast path for the common top-level "bare_key = small_integer" line.
        // It leaves parser state untouched and returns nothing on any other
        // syntax so the general parser reports the exact TOML error.
        if _dtp_ascii_source is no then
            give back nothing
        end
        set fta_bytes to _dtp_source_bytes
        set fta_total to _dtp_total
        set fta_start to _dtp_pos
        if fta_start is less than 0 or fta_start is greater than or equal to fta_total then
            give back nothing
        end
        set fta_pos to fta_start
        set fta_scanning to yes
        while fta_scanning is yes
            if fta_pos is greater than or equal to fta_total then
                set fta_scanning to no
            else
                set fta_byte to fta_bytes[fta_pos]
                if (fta_byte is greater than or equal to 48 and fta_byte is less than or equal to 57) or (fta_byte is greater than or equal to 65 and fta_byte is less than or equal to 90) or (fta_byte is greater than or equal to 97 and fta_byte is less than or equal to 122) or fta_byte is 95 or fta_byte is 45 then
                    set fta_pos to fta_pos + 1
                else
                    set fta_scanning to no
                end
            end
        end
        set fta_key_len to fta_pos - fta_start
        if fta_key_len is 0 or fta_key_len is greater than DTP_MAX_KEY_LENGTH then
            give back nothing
        end
        set fta_key to text.slice(_dtp_source, fta_start, fta_key_len)
        while fta_pos is less than fta_total and (fta_bytes[fta_pos] is 32 or fta_bytes[fta_pos] is 9)
            set fta_pos to fta_pos + 1
        end
        if fta_pos is greater than or equal to fta_total or fta_bytes[fta_pos] is not 61 then
            give back nothing
        end
        set fta_pos to fta_pos + 1
        while fta_pos is less than fta_total and (fta_bytes[fta_pos] is 32 or fta_bytes[fta_pos] is 9)
            set fta_pos to fta_pos + 1
        end
        set _dtp_pos to fta_pos
        set fta_value to _dtp_try_ascii_small_integer()
        if fta_value is nothing then
            set _dtp_pos to fta_start
            give back nothing
        end
        set fta_after to _dtp_pos
        if fta_after is less than fta_total then
            set fta_delim to fta_bytes[fta_after]
            if fta_delim is not 32 and fta_delim is not 9 and fta_delim is not 10 and fta_delim is not 13 and fta_delim is not 35 then
                set _dtp_pos to fta_start
                give back nothing
            end
        end
        _dtp_reject_reserved_key(fta_key)
        give back [fta_key, fta_value]
    end

    to _dtp_try_parse_simple_flat()
        // Bulk fast path for documents made only of top-level
        // "bare_key = small_integer" assignments (with optional spaces, blank
        // lines and comments).  It builds the final record directly and falls
        // back to the full parser for every edge case so error messages and
        // duplicate-key diagnostics stay exact.
        if _dtp_ascii_source is not yes then
            give back nothing
        end
        set sf_bytes to _dtp_source_bytes
        set sf_total to length(sf_bytes)
        set sf_pos to 0
        set sf_names to []
        set sf_vals to []
        set sf_count to 0
        while sf_pos is less than sf_total
            set sf_scanning to yes
            while sf_scanning is yes
                if sf_pos is greater than or equal to sf_total then
                    set sf_scanning to no
                else
                    set sf_byte to sf_bytes[sf_pos]
                    if sf_byte is 32 or sf_byte is 9 then
                        set sf_pos to sf_pos + 1
                    else
                        set sf_scanning to no
                    end
                end
            end
            if sf_pos is greater than or equal to sf_total then
                break
            end
            set sf_byte to sf_bytes[sf_pos]
            if sf_byte is 10 then
                set sf_pos to sf_pos + 1
            else if sf_byte is 13 then
                if sf_pos + 1 is greater than or equal to sf_total then
                    give back nothing
                end
                if sf_bytes[sf_pos + 1] is not 10 then
                    give back nothing
                end
                set sf_pos to sf_pos + 2
            else if sf_byte is 35 then
                set sf_pos to sf_pos + 1
                set sf_scanning to yes
                while sf_scanning is yes
                    if sf_pos is greater than or equal to sf_total then
                        set sf_scanning to no
                    else
                        set sf_byte to sf_bytes[sf_pos]
                        if sf_byte is 10 or sf_byte is 13 then
                            set sf_scanning to no
                        else if sf_byte is 127 or (sf_byte is less than 32 and sf_byte is not 9) then
                            give back nothing
                        else
                            set sf_pos to sf_pos + 1
                        end
                    end
                end
            else
                set sf_key_start to sf_pos
                set sf_scanning to yes
                while sf_scanning is yes
                    if sf_pos is greater than or equal to sf_total then
                        set sf_scanning to no
                    else
                        set sf_byte to sf_bytes[sf_pos]
                        if (sf_byte is greater than or equal to 48 and sf_byte is less than or equal to 57) or (sf_byte is greater than or equal to 65 and sf_byte is less than or equal to 90) or (sf_byte is greater than or equal to 97 and sf_byte is less than or equal to 122) or sf_byte is 95 or sf_byte is 45 then
                            set sf_pos to sf_pos + 1
                        else
                            set sf_scanning to no
                        end
                    end
                end
                set sf_key_len to sf_pos - sf_key_start
                if sf_key_len is 0 or sf_key_len is greater than DTP_MAX_KEY_LENGTH then
                    give back nothing
                end
                set sf_scanning to yes
                while sf_scanning is yes
                    if sf_pos is greater than or equal to sf_total then
                        set sf_scanning to no
                    else
                        set sf_byte to sf_bytes[sf_pos]
                        if sf_byte is 32 or sf_byte is 9 then
                            set sf_pos to sf_pos + 1
                        else
                            set sf_scanning to no
                        end
                    end
                end
                if sf_pos is greater than or equal to sf_total then
                    give back nothing
                end
                if sf_bytes[sf_pos] is not 61 then
                    give back nothing
                end
                set sf_pos to sf_pos + 1
                set sf_scanning to yes
                while sf_scanning is yes
                    if sf_pos is greater than or equal to sf_total then
                        set sf_scanning to no
                    else
                        set sf_byte to sf_bytes[sf_pos]
                        if sf_byte is 32 or sf_byte is 9 then
                            set sf_pos to sf_pos + 1
                        else
                            set sf_scanning to no
                        end
                    end
                end
                if sf_pos is greater than or equal to sf_total then
                    give back nothing
                end
                set sf_negative to no
                if sf_bytes[sf_pos] is 45 then
                    set sf_negative to yes
                    set sf_pos to sf_pos + 1
                    if sf_pos is greater than or equal to sf_total then
                        give back nothing
                    end
                end
                set sf_digit_byte to sf_bytes[sf_pos]
                if sf_digit_byte is less than 48 or sf_digit_byte is greater than 57 then
                    give back nothing
                end
                if sf_digit_byte is 48 then
                    if sf_pos + 1 is less than sf_total then
                        set sf_next to sf_bytes[sf_pos + 1]
                        if sf_next is greater than or equal to 48 and sf_next is less than or equal to 57 then
                            give back nothing
                        end
                    end
                end
                set sf_digits to 0
                set sf_value to 0
                set sf_scanning to yes
                while sf_scanning is yes
                    if sf_pos is greater than or equal to sf_total then
                        set sf_scanning to no
                    else
                        set sf_byte to sf_bytes[sf_pos]
                        if sf_byte is less than 48 or sf_byte is greater than 57 then
                            set sf_scanning to no
                        else
                            set sf_digits to sf_digits + 1
                            if sf_digits is greater than 15 then
                                give back nothing
                            end
                            set sf_value to sf_value * 10 + (sf_byte - 48)
                            set sf_pos to sf_pos + 1
                        end
                    end
                end
                if sf_digits is 0 then
                    give back nothing
                end
                if sf_negative is yes then
                    if sf_value is 0 then
                        // "-0" keeps the authenticated integer wrapper.
                        give back nothing
                    end
                    set sf_value to 0 - sf_value
                end
                if sf_pos is less than sf_total then
                    set sf_byte to sf_bytes[sf_pos]
                    if sf_byte is not 32 and sf_byte is not 9 and sf_byte is not 10 and sf_byte is not 13 and sf_byte is not 35 then
                        give back nothing
                    end
                end
                set sf_key to text.slice(_dtp_source, sf_key_start, sf_key_len)
                _dtp_reject_reserved_key(sf_key)
                append("sf_names", sf_key)
                append("sf_vals", sf_value)
                set sf_count to sf_count + 1
                if sf_count is greater than or equal to DTP_MAX_PARSE_NODES then
                    give back nothing
                end
                set sf_scanning to yes
                while sf_scanning is yes
                    if sf_pos is greater than or equal to sf_total then
                        set sf_scanning to no
                    else
                        set sf_byte to sf_bytes[sf_pos]
                        if sf_byte is 32 or sf_byte is 9 then
                            set sf_pos to sf_pos + 1
                        else
                            set sf_scanning to no
                        end
                    end
                end
                if sf_pos is less than sf_total then
                    if sf_bytes[sf_pos] is 35 then
                        set sf_pos to sf_pos + 1
                        set sf_scanning to yes
                        while sf_scanning is yes
                            if sf_pos is greater than or equal to sf_total then
                                set sf_scanning to no
                            else
                                set sf_byte to sf_bytes[sf_pos]
                                if sf_byte is 10 or sf_byte is 13 then
                                    set sf_scanning to no
                                else if sf_byte is 127 or (sf_byte is less than 32 and sf_byte is not 9) then
                                    give back nothing
                                else
                                    set sf_pos to sf_pos + 1
                                end
                            end
                        end
                    end
                end
                if sf_pos is less than sf_total then
                    set sf_byte to sf_bytes[sf_pos]
                    if sf_byte is 10 then
                        set sf_pos to sf_pos + 1
                    else if sf_byte is 13 then
                        if sf_pos + 1 is greater than or equal to sf_total then
                            give back nothing
                        end
                        if sf_bytes[sf_pos + 1] is not 10 then
                            give back nothing
                        end
                        set sf_pos to sf_pos + 2
                    else
                        give back nothing
                    end
                end
            end
        end
        if sf_count is 0 then
            give back nothing
        end
        try
            set sf_record to collections.namedtuple(sf_names, sf_vals)
        catch problem
            give back nothing
        end
        give back [sf_record]
    end

    to _dtp_is_table_array(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        for each ta_item in value
            if not is_record(ta_item) or _dtp_is_wrapper(ta_item) or _dtp_is_public_typed_value(ta_item) then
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
        if not is_text(value) then
            _dtp_fail("TOML text is not valid UTF-8")
        end
        // Pre-check character length before allocating the UTF-8 byte view.
        if length(value) is greater than budget then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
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
            else if length(qs_bytes) is 2 then
                if qs_bytes[0] is 194 and qs_bytes[1] is greater than or equal to 128 and qs_bytes[1] is less than or equal to 159 then
                    set qs_code to 128 + (qs_bytes[1] - 128)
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
        set db_bytes to might fail bytes.from_text(digits)
        if db_bytes is nothing then
            give back no
        end
        set db_index to 0
        while db_index is less than length(db_bytes)
            set db_code to db_bytes[db_index]
            set db_digit to -1
            if db_code is greater than or equal to 48 and db_code is less than or equal to 57 then
                set db_digit to db_code - 48
            else if db_code is greater than or equal to 97 and db_code is less than or equal to 102 then
                set db_digit to db_code - 87
            else if db_code is greater than or equal to 65 and db_code is less than or equal to 70 then
                set db_digit to db_code - 55
            end
            if db_digit is less than 0 or db_digit is greater than or equal to base then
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
        if length(raw) is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
            give back no
        end
        if text.index_of(raw, "_") is not nothing or starts_with(raw, "+") then
            give back no
        end
        set fr_text to raw
        if starts_with(fr_text, "-") then
            set fr_text to text.slice(fr_text, 1, length(fr_text) - 1)
        end
        if fr_text is "" or not _dtp_valid_float(fr_text) then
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

    to _dtp_format_integer(raw, exact_text)
        set fi_canonical to _dtp_integer_canonical(raw)
        if fi_canonical is not nothing then
            if fi_canonical is "-0" then
                give back "-0"
            end
            give back exact_text
        end
        if not _dtp_integer_text_safe(exact_text) then
            give back raw
        end
        give back exact_text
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

    to _dtp_fast_integer_raw_ok(raw)
        set fr_len to length(raw)
        if fr_len is 0 or fr_len is greater than 16 then
            give back no
        end
        set fr_bytes to might fail bytes.from_text(raw)
        if fr_bytes is nothing or length(fr_bytes) is not fr_len then
            give back no
        end
        set fr_start to 0
        if fr_bytes[0] is 45 then
            if fr_len is 1 then
                give back no
            end
            set fr_start to 1
        end
        if fr_len - fr_start is greater than 15 then
            give back no
        end
        if fr_len - fr_start is greater than 1 and fr_bytes[fr_start] is 48 then
            give back no
        end
        if fr_start is 1 and fr_len is 2 then
            if fr_bytes[1] is 48 then
                give back no
            end
        end
        set fr_index to fr_start
        while fr_index is less than fr_len
            set fr_byte to fr_bytes[fr_index]
            if fr_byte is less than 48 or fr_byte is greater than 57 then
                give back no
            end
            set fr_index to fr_index + 1
        end
        give back yes
    end

    to _dtp_wrapper_integer_value_matches(raw, value)
        if type_of(value) is not "decimal" then
            give back no
        end
        set wim_value_text to _dtp_decimal_to_text_bounded(value)
        if wim_value_text is nothing then
            give back no
        end
        set wim_exact_text to might fail _dtp_integer_exact_text(raw)
        if wim_exact_text is nothing then
            give back no
        end
        give back wim_value_text is wim_exact_text
    end

    to _dtp_format_typed_fields(kind, value, raw)
        if not is_text(kind) or not is_text(raw) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        set fw_raw_bytes to _dtp_utf8_len_bounded(raw, DTP_MAX_SOURCE_LENGTH)
        if fw_raw_bytes is less than 0 then
            _dtp_fail("invalid internal TOML wrapper")
        end
        if kind is "integer" and fw_raw_bytes is greater than DTP_MAX_INTEGER_RAW_LENGTH then
            _dtp_fail("invalid internal integer value")
        end
        if kind is "float" and fw_raw_bytes is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
            _dtp_fail("invalid internal float value")
        end
        if kind is "integer" then
            if _dtp_fast_integer_raw_ok(raw) and _dtp_wrapper_integer_value_matches(raw, value) then
                give back raw
            end
            if type_of(value) is not "decimal" then
                _dtp_fail("invalid internal integer value")
            end
            if not _dtp_valid_integer_raw(raw) or not _dtp_integer_raw_in_range(raw) then
                _dtp_fail("invalid internal integer value")
            end
            set iw_exact_text to might fail _dtp_integer_exact_text(raw)
            if iw_exact_text is nothing then
                _dtp_fail("invalid internal integer value")
            end
            set iw_cache_text to might fail decimal.to_text(value)
            if iw_cache_text is nothing then
                _dtp_fail("invalid internal integer value")
            end
            if iw_cache_text is not iw_exact_text then
                _dtp_fail("invalid internal integer value")
            end
            give back _dtp_format_integer(raw, iw_exact_text)
        end
        if kind is "float" then
            if not is_number(value) or not _dtp_is_finite_number(value) then
                _dtp_fail("invalid internal float value")
            end
            if not _dtp_valid_float_raw(raw) then
                _dtp_fail("invalid internal float value")
            end
            set fl_text to text.replace(raw, "_", "")
            if starts_with(fl_text, "+") then
                set fl_text to text.slice(fl_text, 1, length(fl_text) - 1)
            end
            set fl_parsed to might fail to_number(fl_text)
            if fl_parsed is nothing or not _dtp_is_finite_number(fl_parsed) or fl_parsed is not value then
                _dtp_fail("invalid internal float value")
            end
            give back _dtp_format_float(value, raw)
        end
        if kind is "datetime" then
            if not _dtp_valid_datetime(raw) then
                _dtp_fail("invalid internal datetime value")
            end
            if not is_text(value) or value is not raw then
                _dtp_fail("invalid internal datetime value")
            end
            give back raw
        end
        if kind is "float_overflow" then
            _dtp_fail("invalid internal overflowing float value")
        end
        if kind is "special_float" then
            if not _dtp_valid_special_float_raw(raw) then
                _dtp_fail("invalid internal special float value")
            end
            set sf_expected to _dtp_expected_special_float(raw)
            if sf_expected is nothing or not is_text(value) or value is not sf_expected then
                _dtp_fail("invalid internal special float value")
            end
            give back raw
        end
        _dtp_fail("invalid internal TOML value kind")
        give back ""
    end

    to _dtp_format_wrapper(wrapper)
        if not _dtp_wrapper_shape_valid(wrapper) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        give back _dtp_format_typed_fields(collections.field(wrapper, "kind"), collections.field(wrapper, "value"), collections.field(wrapper, "raw"))
    end

    to _dtp_format_public_typed_value(value)
        if not _dtp_is_public_typed_value(value) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        set fpt_parts to _dtp_public_typed_parts(value)
        if fpt_parts is nothing then
            _dtp_fail("invalid internal TOML wrapper")
        end
        give back _dtp_format_typed_fields(fpt_parts.kind, fpt_parts.value, fpt_parts.raw)
    end

    to _dtp_untag(value, exact)
        _dtp_cycle_budget_reset()
        set ut_root_mirror to _dtp_tree_weight_mirror(value)
        set ut_stack to collections.deque([{kind: "visit", value: value, depth: 0, ancestors: nothing, mirror: ut_root_mirror}])
        set ut_results to collections.deque()
        set ut_nodes to 0
        set ut_work to 0
        while length(ut_stack) is greater than 0
            set ut_popped to collections.pop_right(ut_stack)
            set ut_task to ut_popped.value
            set ut_stack to ut_popped.deque
            set ut_nodes to ut_nodes + 1
            if ut_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            if ut_task.kind is "visit" then
                set ut_work to ut_work + 8
                if ut_work is greater than DTP_MAX_VALIDATION_WORK then
                    _dtp_fail("TOML validation exceeds maximum supported work")
                end
            end
            if ut_task.kind is "visit" then
                set ut_value to ut_task.value
                if _dtp_is_wrapper(ut_value) then
                    if not _dtp_wrapper_shape_valid(ut_value) then
                        _dtp_fail("invalid internal TOML wrapper")
                    end
                    if collections.field(ut_value, "kind") is "integer" then
                        if exact is yes then
                            set ut_exact_value to _dtp_exact_integer(collections.field(ut_value, "raw"))
                            set ut_results to collections.push_right(ut_results, ut_exact_value)
                        else
                            set ut_safe_value to _dtp_safe_integer(collections.field(ut_value, "raw"), collections.field(ut_value, "value"))
                            set ut_results to collections.push_right(ut_results, ut_safe_value)
                        end
                    else if collections.field(ut_value, "kind") is "special_float" then
                        // Documented compatibility API: expose canonical
                        // special-float text ("inf", "-inf", "nan") from
                        // toml_get/toml_get_exact while keeping the parsed
                        // wrapper authenticated for round-tripping.
                        set ut_special_text to _dtp_expected_special_float(collections.field(ut_value, "raw"))
                        if ut_special_text is nothing then
                            _dtp_fail("invalid internal special float value")
                        end
                        set ut_results to collections.push_right(ut_results, ut_special_text)
                    else
                        if collections.field(ut_value, "kind") is "float" then
                            set ut_float_value to collections.field(ut_value, "value")
                            if not is_number(ut_float_value) or not _dtp_is_finite_number(ut_float_value) then
                                _dtp_fail("invalid internal float value")
                            end
                        end
                        set ut_results to collections.push_right(ut_results, collections.field(ut_value, "value"))
                    end
                else if _dtp_is_public_typed_value(ut_value) then
                    _dtp_format_public_typed_value(ut_value)
                    set ut_parts to _dtp_public_typed_parts(ut_value)
                    if ut_parts.kind is "integer" then
                        if exact is yes then
                            set ut_exact_value to _dtp_exact_integer(ut_parts.raw)
                            set ut_results to collections.push_right(ut_results, ut_exact_value)
                        else
                            set ut_safe_value to _dtp_safe_integer(ut_parts.raw, ut_parts.value)
                            set ut_results to collections.push_right(ut_results, ut_safe_value)
                        end
                    else if ut_parts.kind is "special_float" then
                        set ut_special_text to _dtp_expected_special_float(ut_parts.raw)
                        if ut_special_text is nothing then
                            _dtp_fail("invalid internal special float value")
                        end
                        set ut_results to collections.push_right(ut_results, ut_special_text)
                    else
                        set ut_results to collections.push_right(ut_results, ut_parts.value)
                    end
                else if is_record(ut_value) then
                    if contains(keys(ut_value), _dtp_builder_field) then
                        _dtp_fail("invalid internal TOML builder")
                    end
                    if ut_task.depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    set ut_cycle_weight to _dtp_mirror_weight(ut_task.mirror)
                    set ut_cycle to _dtp_cycle_check_traversal_weighted(ut_task.ancestors, ut_value, ut_cycle_weight)
                    if ut_cycle[0] is yes then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set ut_child_ancestors to _dtp_extend_ancestors(ut_task.ancestors, ut_value, ut_cycle_weight)
                    set ut_names to keys(ut_value)
                    set ut_stack to collections.push_right(ut_stack, {kind: "record", names: ut_names, count: length(ut_names)})
                    set ut_index to length(ut_names) - 1
                    while ut_index is greater than or equal to 0
                        set ut_stack to collections.push_right(ut_stack, {kind: "visit", value: collections.field(ut_value, ut_names[ut_index]), depth: ut_task.depth + 1, ancestors: ut_child_ancestors, mirror: collections.field(ut_task.mirror[2], ut_names[ut_index])})
                        set ut_index to ut_index - 1
                    end
                else if is_list(ut_value) then
                    if ut_task.depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    set ut_cycle_weight to _dtp_mirror_weight(ut_task.mirror)
                    set ut_cycle to _dtp_cycle_check_traversal_weighted(ut_task.ancestors, ut_value, ut_cycle_weight)
                    if ut_cycle[0] is yes then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set ut_child_ancestors to _dtp_extend_ancestors(ut_task.ancestors, ut_value, ut_cycle_weight)
                    set ut_stack to collections.push_right(ut_stack, {kind: "list", count: length(ut_value)})
                    set ut_index to length(ut_value) - 1
                    while ut_index is greater than or equal to 0
                        set ut_stack to collections.push_right(ut_stack, {kind: "visit", value: ut_value[ut_index], depth: ut_task.depth + 1, ancestors: ut_child_ancestors, mirror: ut_task.mirror[2][ut_index]})
                        set ut_index to ut_index - 1
                    end
                else if exact is yes and is_number(ut_value) then
                    set ut_num_text to to_text(ut_value)
                    if text.index_of(ut_num_text, ".") is nothing and text.index_of(lowercase(ut_num_text), "e") is nothing and not starts_with(ut_num_text, "+") then
                        set ut_num_dec to might fail decimal.from_number(ut_value)
                        if ut_num_dec is nothing then
                            set ut_results to collections.push_right(ut_results, ut_value)
                        else
                            set ut_results to collections.push_right(ut_results, ut_num_dec)
                        end
                    else
                        set ut_results to collections.push_right(ut_results, ut_value)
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

    to _dtp_validate_wrapper_known(wrapper, record_keys, work, count)
        set vk_shape_ok to no
        set vk_kind to nothing
        set vk_val to nothing
        set vk_raw_text to nothing
        if length(record_keys) is 4 and contains(record_keys, _dtp_wrapper_field) then
            try
                set vk_kind to collections.field(wrapper, "kind")
                set vk_val to collections.field(wrapper, "value")
                set vk_raw_text to collections.field(wrapper, "raw")
                set vk_shape_ok to yes
            catch
                set vk_shape_ok to no
            end
        end
        if is_text(vk_raw_text) then
            set vk_raw_bytes to _dtp_utf8_len_bounded(vk_raw_text, DTP_MAX_SOURCE_LENGTH)
            if vk_raw_bytes is less than 0 then
                _dtp_fail("invalid internal TOML wrapper")
            end
            if vk_kind is "float" and vk_raw_bytes is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
                _dtp_fail("invalid internal float value")
            end
            set work to work + vk_raw_bytes * 16 * count
            if work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
        end
        set vk_fast_valid to no
        if vk_shape_ok is yes and vk_kind is "integer" then
            if _dtp_fast_integer_raw_ok(vk_raw_text) then
                if _dtp_wrapper_integer_value_matches(vk_raw_text, vk_val) then
                    set vk_fast_valid to yes
                end
            end
        end
        if vk_fast_valid is no then
            set vk_checked to _dtp_format_wrapper(wrapper)
            if collections.field(wrapper, "kind") is "float_overflow" then
                _dtp_fail("invalid internal overflowing float value")
            end
        end
        give back work
    end

    to _dtp_validate_public_typed_known(typed_value, work, count)
        set pvt_parts to _dtp_public_typed_parts(typed_value)
        if pvt_parts is nothing then
            _dtp_fail("invalid internal TOML wrapper")
        end
        set pvt_raw to pvt_parts.raw
        set pvt_raw_bytes to 0
        if is_text(pvt_raw) then
            set pvt_raw_bytes to _dtp_utf8_len_bounded(pvt_raw, DTP_MAX_SOURCE_LENGTH)
            if pvt_raw_bytes is less than 0 then
                _dtp_fail("invalid internal TOML wrapper")
            end
        end
        set work to work + (pvt_raw_bytes * 16 + 8) * count
        if work is greater than DTP_MAX_VALIDATION_WORK then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        _dtp_format_public_typed_value(typed_value)
        give back work
    end

    to _dtp_validate_wrapper_tree(value)
        set vw_root_mirror to _dtp_tree_weight_mirror(value)
        set vw_stack to collections.push_right(collections.deque([]), [value, nothing, 0, nothing, 1, vw_root_mirror])
        set vw_nodes to 0
        set vw_work to 0
        set vw_cycle_budget to DTP_MAX_CYCLE_CHECK_WORK
        while length(vw_stack) is greater than 0
            set vw_popped to collections.pop_right(vw_stack)
            set vw_stack to vw_popped.deque
            set vw_task to vw_popped.value
            set vw_value to vw_task[0]
            set vw_task_keys to vw_task[1]
            set vw_depth to vw_task[2]
            set vw_ancestors to vw_task[3]
            set vw_mult to vw_task[4]
            set vw_task_mirror to vw_task[5]
            set vw_nodes to vw_nodes + vw_mult
            set vw_work to vw_work + 8 * vw_mult + (vw_depth + 1) * vw_mult
            if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set vw_is_list to is_list(vw_value)
            set vw_is_record to is_record(vw_value)
            set vw_is_typed to no
            if not vw_is_list and not vw_is_record and type_of(vw_value) is "object" then
                if _dtp_is_public_typed_value(vw_value) then
                    set vw_is_typed to yes
                end
            end
            set vw_cycle_weight to _dtp_mirror_weight(vw_task_mirror)
            if vw_is_typed is yes or vw_is_list is yes or vw_is_record is yes then
                if vw_cycle_budget is less than 1 then
                    _dtp_fail("TOML validation exceeds maximum supported work")
                end
                set vw_cycle_result to _dtp_cycle_check_weighted(vw_ancestors, vw_value, vw_cycle_weight, vw_cycle_budget)
                if vw_cycle_result[0] is yes then
                    _dtp_fail("TOML value contains a cycle")
                end
                if vw_cycle_result[2] is yes then
                    _dtp_fail("TOML validation exceeds maximum supported work")
                end
                set vw_cycle_budget to vw_cycle_budget - vw_cycle_result[1]
            end
            if vw_is_typed is yes then
                set vw_work to _dtp_validate_public_typed_known(vw_value, vw_work, vw_mult)
            end
            if vw_is_list is yes then
                if vw_depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                set vw_child_ancestors to _dtp_descend_ancestors(vw_ancestors, vw_value, vw_cycle_weight)
                set vw_list_len to length(vw_value)
                if vw_nodes + vw_mult * vw_list_len is greater than DTP_MAX_TRAVERSAL_NODES then
                    _dtp_fail("TOML value traversal exceeds maximum supported size")
                end
                if vw_list_len is greater than 64 then
                    set vw_work to vw_work + vw_mult * vw_list_len * 64
                    if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                        _dtp_fail("TOML validation exceeds maximum supported work")
                    end
                end
                set vw_child_depth to vw_depth + 1
                set vw_index to 0
                while vw_index is less than vw_list_len
                    set vw_child to vw_value[vw_index]
                    if is_list(vw_child) then
                        set vw_stack to collections.push_right(vw_stack, [vw_child, nothing, vw_child_depth, vw_child_ancestors, vw_mult, vw_task_mirror[2][vw_index]])
                    else if type_of(vw_child) is "object" then
                        if _dtp_is_public_typed_value(vw_child) then
                            set vw_stack to collections.push_right(vw_stack, [vw_child, nothing, vw_child_depth, vw_child_ancestors, vw_mult, vw_task_mirror[2][vw_index]])
                        else
                            set vw_nodes to vw_nodes + vw_mult
                            set vw_work to vw_work + 8 * vw_mult
                            if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                                _dtp_fail("TOML value traversal exceeds maximum supported size")
                            end
                            if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                                _dtp_fail("TOML validation exceeds maximum supported work")
                            end
                        end
                    else if is_record(vw_child) then
                        set vw_child_keys to keys(vw_child)
                        if _dtp_is_wrapper(vw_child) or contains(vw_child_keys, _dtp_wrapper_field) then
                            _dtp_fail("invalid internal TOML wrapper")
                        end
                        set vw_stack to collections.push_right(vw_stack, [vw_child, vw_child_keys, vw_child_depth, vw_child_ancestors, vw_mult, vw_task_mirror[2][vw_index]])
                    else
                        set vw_nodes to vw_nodes + vw_mult
                        set vw_work to vw_work + 8 * vw_mult
                        if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                            _dtp_fail("TOML value traversal exceeds maximum supported size")
                        end
                        if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                            _dtp_fail("TOML validation exceeds maximum supported work")
                        end
                    end
                    set vw_index to vw_index + 1
                end
            else if vw_is_record is yes then
                set vw_record_keys to vw_task_keys
                if vw_record_keys is nothing then
                    set vw_record_keys to keys(vw_value)
                end
                if _dtp_is_wrapper(vw_value) then
                    _dtp_fail("invalid internal TOML wrapper")
                end
                _dtp_reject_reserved_record_keys(vw_record_keys)
                if _dtp_has_legacy_nil_marker(vw_value, vw_record_keys, "__dtp_builder__") then
                    _dtp_fail("invalid internal TOML builder")
                end
                if _dtp_has_legacy_nil_marker(vw_value, vw_record_keys, "__dtp_wrapper__") then
                    _dtp_fail("invalid internal TOML wrapper")
                end
                if vw_depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                set vw_child_ancestors to _dtp_descend_ancestors(vw_ancestors, vw_value, vw_cycle_weight)
                if vw_nodes + vw_mult * length(vw_record_keys) is greater than DTP_MAX_TRAVERSAL_NODES then
                    _dtp_fail("TOML value traversal exceeds maximum supported size")
                end
                set vw_child_depth to vw_depth + 1
                for each vw_name in vw_record_keys
                    set vw_child to collections.field(vw_value, vw_name)
                    set vw_child_mirror to collections.field(vw_task_mirror[2], vw_name)
                    if is_list(vw_child) then
                        set vw_stack to collections.push_right(vw_stack, [vw_child, nothing, vw_child_depth, vw_child_ancestors, vw_mult, vw_child_mirror])
                    else if type_of(vw_child) is "object" then
                        if _dtp_is_public_typed_value(vw_child) then
                            set vw_stack to collections.push_right(vw_stack, [vw_child, nothing, vw_child_depth, vw_child_ancestors, vw_mult, vw_child_mirror])
                        else
                            set vw_nodes to vw_nodes + vw_mult
                            set vw_work to vw_work + 8 * vw_mult
                            if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                                _dtp_fail("TOML value traversal exceeds maximum supported size")
                            end
                            if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                                _dtp_fail("TOML validation exceeds maximum supported work")
                            end
                        end
                    else if is_record(vw_child) then
                        set vw_child_keys to keys(vw_child)
                        if _dtp_is_wrapper(vw_child) or contains(vw_child_keys, _dtp_wrapper_field) then
                            _dtp_fail("invalid internal TOML wrapper")
                        end
                        set vw_stack to collections.push_right(vw_stack, [vw_child, vw_child_keys, vw_child_depth, vw_child_ancestors, vw_mult, vw_child_mirror])
                    else
                        set vw_nodes to vw_nodes + vw_mult
                        set vw_work to vw_work + 8 * vw_mult
                        if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                            _dtp_fail("TOML value traversal exceeds maximum supported size")
                        end
                        if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                            _dtp_fail("TOML validation exceeds maximum supported work")
                        end
                    end
                end
            end
        end
        give back nothing
    end

    to _dtp_split_path_text(path_text)
        // Check character length before allocating the UTF-8 byte view so an
        // oversized attacker path is rejected without extra memory.
        if not is_text(path_text) then
            _dtp_fail("TOML path must be text")
        end
        if length(path_text) is greater than DTP_MAX_PATH_TEXT_LENGTH then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        if _dtp_byte_len(path_text) is greater than DTP_MAX_PATH_TEXT_LENGTH then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        set spt_dots to 0
        set spt_index to 0
        while spt_index is less than length(path_text)
            if text.slice(path_text, spt_index, 1) is "." then
                set spt_dots to spt_dots + 1
                if spt_dots is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML path exceeds maximum depth")
                end
            end
            set spt_index to spt_index + 1
        end
        give back text.split(path_text, ".")
    end

    to _dtp_lookup_impl(table, path, fallback, exact, frame)
        if not _dtp_frame_valid(frame) then
            _dtp_capability_fail()
        end
        set _dtp_active to no
        _dtp_reject_public_internal(table)
        if not is_record(table) then
            give back fallback
        end
        set tg_path to path
        if is_text(tg_path) then
            if tg_path is "" then
                // Dotted-text API treats the empty string as the literal
                // empty TOML key, matching list path [""], instead of
                // silently aliasing the root document.
                set tg_path to [""]
            else
                // Resolve dotted text as a nested path first. Only when no
                // nested path exists do we fall back to a literal key that
                // happens to contain dots, so a quoted "a.b" key can no
                // longer shadow the nested table [a.b].
                set tg_split to _dtp_split_path_text(tg_path)
                set tg_nested to _dtp_get_path_any(table, tg_split)
                if tg_nested is not nothing then
                    _dtp_validate_wrapper_tree(tg_nested)
                    set tg_nested_result to _dtp_untag(tg_nested, exact)
                    if tg_nested_result is not nothing then
                        give back tg_nested_result
                    end
                end
                if _dtp_has(table, tg_path) then
                    set tg_exact_raw to collections.field(table, tg_path)
                    _dtp_validate_wrapper_tree(tg_exact_raw)
                    set tg_exact to _dtp_untag(tg_exact_raw, exact)
                    if tg_exact is not nothing then
                        give back tg_exact
                    end
                end
                give back fallback
            end
        end
        if not is_list(tg_path) then
            give back fallback
        end
        set tg_value to _dtp_get_path_any(table, tg_path)
        if tg_value is nothing then
            give back fallback
        end
        _dtp_validate_wrapper_tree(tg_value)
        set tg_result to _dtp_untag(tg_value, exact)
        give back tg_result
    end

    to _dtp_lookup(table, path, fallback, exact)
        _dtp_ensure_secret(_dtp_bootstrap_capability)
        set tg_frame to _dtp_begin_call(_dtp_internal_secret)
        set tg_result to fallback
        try
            set _dtp_auth_work to 0
            set _dtp_auth_budget_active to yes
            set _dtp_cycle_budget_active to yes
            set tg_snapshot to _dtp_snapshot_state(_dtp_internal_secret, tg_frame)
            try
                set tg_result to _dtp_lookup_impl(table, path, fallback, exact, tg_frame)
            finally
                _dtp_restore_state(tg_snapshot, _dtp_internal_secret, tg_frame)
            end
        finally
            set _dtp_auth_budget_active to no
            set _dtp_cycle_budget_active to no
            _dtp_end_call(_dtp_internal_secret, tg_frame)
        end
        give back tg_result
    end

    to _dtp_format_key(key)
        if not is_text(key) then
            _dtp_fail("TOML keys must be text")
        end
        // Bound by character count before allocating the UTF-8 byte view.
        if length(key) is greater than DTP_MAX_KEY_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        set fk_bytes to might fail bytes.from_text(key)
        if fk_bytes is nothing then
            _dtp_fail("TOML key is not valid UTF-8")
        end
        set fk_length to length(fk_bytes)
        if fk_length is greater than DTP_MAX_KEY_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        set fk_valid to yes
        if fk_length is 0 then
            set fk_valid to no
        end
        set fk_index to 0
        while fk_index is less than fk_length
            set fk_byte to fk_bytes[fk_index]
            if not ((fk_byte is greater than or equal to 48 and fk_byte is less than or equal to 57) or (fk_byte is greater than or equal to 65 and fk_byte is less than or equal to 90) or (fk_byte is greater than or equal to 97 and fk_byte is less than or equal to 122) or fk_byte is 95 or fk_byte is 45) then
                set fk_valid to no
                set fk_index to fk_length
            else
                set fk_index to fk_index + 1
            end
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

    to _dtp_format_decimal_expanded(text_value)
        if not is_text(text_value) or length(text_value) is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
            _dtp_fail("cannot serialize an integer outside the TOML range")
        end
        set fd_text to text_value
        set fd_negative to no
        set fd_digits to fd_text
        if starts_with(fd_digits, "-") then
            set fd_negative to yes
            set fd_digits to text.slice(fd_digits, 1, length(fd_digits) - 1)
        else if starts_with(fd_digits, "+") then
            set fd_digits to text.slice(fd_digits, 1, length(fd_digits) - 1)
        end
        // decimal.to_text may emit exponent notation (e.g. 1.5E+3). Expand
        // it to a plain integer string so legitimate integral decimals are
        // serializable instead of being rejected as non-digits.
        set fd_had_exponent to no
        set fd_exp_mark to text.index_of(fd_digits, "e")
        if fd_exp_mark is nothing then
            set fd_exp_mark to text.index_of(fd_digits, "E")
        end
        if fd_exp_mark is not nothing then
            set fd_had_exponent to yes
            set fd_mantissa to text.slice(fd_digits, 0, fd_exp_mark)
            set fd_exp_text to text.slice(fd_digits, fd_exp_mark + 1, length(fd_digits) - fd_exp_mark - 1)
            set fd_exp_negative to no
            if starts_with(fd_exp_text, "-") then
                set fd_exp_negative to yes
                set fd_exp_text to text.slice(fd_exp_text, 1, length(fd_exp_text) - 1)
            else if starts_with(fd_exp_text, "+") then
                set fd_exp_text to text.slice(fd_exp_text, 1, length(fd_exp_text) - 1)
            end
            if length(fd_exp_text) is 0 or length(fd_exp_text) is greater than DTP_MAX_FLOAT_EXPONENT_SCAN_DIGITS or not _dtp_all_digits(fd_exp_text) then
                _dtp_fail("cannot serialize an integer outside the TOML range")
            end
            set fd_exp_text to _dtp_strip_leading_zeros(fd_exp_text)
            if length(fd_exp_text) is greater than DTP_MAX_FLOAT_EXPONENT_DIGITS then
                _dtp_fail("cannot serialize an integer outside the TOML range")
            end
            set fd_exponent to to_number(fd_exp_text)
            if fd_exp_negative is yes then
                set fd_exponent to 0 - fd_exponent
            end
            set fd_dot to text.index_of(fd_mantissa, ".")
            set fd_whole_len to length(fd_mantissa)
            if fd_dot is not nothing then
                set fd_whole_len to fd_dot
            end
            set fd_plain_parts to []
            set fd_mantissa_index to 0
            while fd_mantissa_index is less than length(fd_mantissa)
                if text.slice(fd_mantissa, fd_mantissa_index, 1) is not "." then
                    append("fd_plain_parts", text.slice(fd_mantissa, fd_mantissa_index, 1))
                end
                set fd_mantissa_index to fd_mantissa_index + 1
            end
            set fd_plain_digits to text.join(fd_plain_parts, "")
            set fd_point to fd_whole_len + fd_exponent
            if fd_point is less than 0 then
                set fd_frac_nonzero to no
                set fd_frac_index to 0
                while fd_frac_index is less than length(fd_plain_digits)
                    if text.slice(fd_plain_digits, fd_frac_index, 1) is not "0" then
                        set fd_frac_nonzero to yes
                    end
                    set fd_frac_index to fd_frac_index + 1
                end
                if fd_frac_nonzero is yes then
                    _dtp_fail("cannot serialize a fractional value as an integer")
                end
                set fd_expanded to "0"
            else if fd_point is greater than length(fd_plain_digits) then
                // Bound expanded magnitude before allocating anything: TOML
                // integers are int64 (at most 19 decimal digits), so huge
                // exponents such as 1E+60000 must reject in O(1) work.
                if fd_point is greater than 19 then
                    _dtp_fail("cannot serialize an integer outside the TOML range")
                end
                set fd_fill to fd_point - length(fd_plain_digits)
                set fd_expanded_parts to [fd_plain_digits]
                set fd_zero_count to 0
                while fd_zero_count is less than fd_fill
                    append("fd_expanded_parts", "0")
                    set fd_zero_count to fd_zero_count + 1
                end
                set fd_expanded to text.join(fd_expanded_parts, "")
            else
                set fd_expanded to text.slice(fd_plain_digits, 0, fd_point)
                set fd_fraction to text.slice(fd_plain_digits, fd_point, length(fd_plain_digits) - fd_point)
                set fd_frac_nonzero to no
                set fd_frac_index to 0
                while fd_frac_index is less than length(fd_fraction)
                    if text.slice(fd_fraction, fd_frac_index, 1) is not "0" then
                        set fd_frac_nonzero to yes
                    end
                    set fd_frac_index to fd_frac_index + 1
                end
                if fd_frac_nonzero is yes then
                    _dtp_fail("cannot serialize a fractional value as an integer")
                end
                if fd_expanded is "" then
                    set fd_expanded to "0"
                end
            end
            set fd_digits to fd_expanded
        end
        if fd_had_exponent is yes then
            set fd_digits to _dtp_strip_leading_zeros(fd_digits)
        end
        if not _dtp_all_digits(fd_digits) then
            _dtp_fail("cannot serialize an integer outside the TOML range")
        end
        if _dtp_integer_out_of_range(fd_digits, 10, fd_negative) then
            _dtp_fail("cannot serialize an integer outside the TOML range")
        end
        if fd_digits is "0" then
            give back "0"
        end
        if fd_negative is yes then
            give back "-" + fd_digits
        end
        give back fd_digits
    end

    to toml_get(table, path, fallback)
        give back _dtp_lookup(table, path, fallback, no)
    end

    to toml_get_exact(table, path, fallback)
        give back _dtp_lookup(table, path, fallback, yes)
    end

    to toml_table_keys(table, path)
        _dtp_ensure_secret(_dtp_bootstrap_capability)
        set tk_frame to _dtp_begin_call(_dtp_internal_secret)
        set tk_result to []
        try
            set _dtp_auth_work to 0
            set _dtp_auth_budget_active to yes
            set _dtp_cycle_budget_active to yes
            set tk_snapshot to _dtp_snapshot_state(_dtp_internal_secret, tk_frame)
            try
                set _dtp_active to no
                set tk_table to table
                set tk_skip to no
                if is_record(table) then
                    _dtp_reject_public_internal(table)
                    _dtp_validate_wrapper_tree(table)
                end
                if path is not nothing then
                    if is_text(path) then
                        if path is "" then
                            set tk_table to _dtp_lookup_impl(table, [""], nothing, no, tk_frame)
                        else
                            set tk_table to _dtp_lookup_impl(table, path, nothing, no, tk_frame)
                        end
                    else if is_list(path) then
                        set tk_table to _dtp_lookup_impl(table, path, nothing, no, tk_frame)
                    else
                        set tk_skip to yes
                    end
                end
                if tk_skip is no and is_record(tk_table) then
                    // Re-run public-internal marker and wrapper-tree checks on
                    // the resolved nested table, matching toml_get() semantics.
                    _dtp_reject_public_internal(tk_table)
                    _dtp_validate_wrapper_tree(tk_table)
                    if _dtp_is_wrapper(tk_table) or _dtp_is_public_typed_value(tk_table) then
                        set tk_result to []
                    else
                        set tk_result to keys(tk_table)
                    end
                end
            finally
                _dtp_restore_state(tk_snapshot, _dtp_internal_secret, tk_frame)
            end
        finally
            set _dtp_auth_budget_active to no
            set _dtp_cycle_budget_active to no
            _dtp_end_call(_dtp_internal_secret, tk_frame)
        end
        give back tk_result
    end

    to _dtp_format_decimal_text(value)
        set fdt_text to _dtp_decimal_to_text_bounded(value)
        if fdt_text is nothing or length(fdt_text) is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
            _dtp_fail("cannot serialize an integer outside the TOML range")
        end
        give back _dtp_format_decimal_expanded(fdt_text)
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
            if not _dtp_all_digits(fn_digits) then
                _dtp_fail("cannot serialize an integer outside the TOML range")
            end
            if _dtp_integer_out_of_range(fn_digits, 10, fn_negative) then
                // A plain Redblue number has no int/float tag. Whole values
                // that do not fit TOML's int64 are still valid finite floats,
                // so serialize them with an explicit float suffix instead of
                // rejecting a perfectly good float such as 1.5e20.
                give back fn_text + ".0"
            end
        end
        give back fn_text
    end

    to _dtp_public_from_wrapper(wrapper)
        if not _dtp_wrapper_shape_valid(wrapper) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        set pw_kind to collections.field(wrapper, "kind")
        set pw_value to collections.field(wrapper, "value")
        set pw_raw to collections.field(wrapper, "raw")
        if pw_kind is "integer" then
            set pw_canonical to _dtp_integer_canonical(pw_raw)
            set pw_exact_text to might fail _dtp_integer_exact_text(pw_raw)
            if pw_exact_text is not nothing then
                if pw_canonical is not nothing and pw_canonical is not "-0" and pw_canonical is pw_exact_text then
                    give back _dtp_safe_integer(pw_raw, pw_value)
                end
                if pw_canonical is nothing and _dtp_integer_text_safe(pw_exact_text) then
                    give back _dtp_safe_integer(pw_raw, pw_value)
                end
            end
            give back _dtp_public_typed_record("integer", pw_value, pw_raw)
        end
        if pw_kind is "float" then
            if is_number(pw_value) and _dtp_is_finite_number(pw_value) then
                set pw_formatted to might fail _dtp_format_number(pw_value)
                if pw_formatted is pw_raw then
                    give back pw_value
                end
            end
            give back _dtp_public_typed_record("float", pw_value, pw_raw)
        end
        if pw_kind is "datetime" or pw_kind is "special_float" then
            give back _dtp_public_typed_record(pw_kind, pw_value, pw_raw)
        end
        _dtp_fail("invalid internal TOML value kind")
        give back nothing
    end

    to _dtp_finalize(value)
        if _dtp_is_wrapper(value) then
            give back _dtp_public_from_wrapper(value)
        end
        if _dtp_is_builder(value) then
            set fz_fast_pair to _dtp_builder_names_values(value)
            set fz_fast_names to fz_fast_pair[0]
            set fz_fast_values to fz_fast_pair[1]
            set fz_fast_all to yes
            set fz_fast_work to 0
            set fz_fast_index to 0
            while fz_fast_index is less than length(fz_fast_values)
                set fz_fast_work to fz_fast_work + 1
                set fz_fast_value to fz_fast_values[fz_fast_index]
                if is_list(fz_fast_value) then
                    set fz_fast_work to fz_fast_work + length(fz_fast_value) + 1
                end
                if fz_fast_work is greater than DTP_MAX_FINALIZE_WORK then
                    _dtp_fail("TOML finalization exceeds maximum supported work")
                end
                if _dtp_finalize_ready(fz_fast_value) is no then
                    set fz_fast_all to no
                    break
                end
                set fz_fast_index to fz_fast_index + 1
            end
            if fz_fast_all is yes then
                give back collections.namedtuple(fz_fast_names, fz_fast_values)
            end
        else if is_list(value) then
            if _dtp_finalize_ready(value) is yes then
                give back value
            end
        else if not is_record(value) then
            give back value
        end
        set fz_stack to collections.deque([{kind: "visit", value: value}])
        set fz_results to collections.deque()
        set fz_work to 0
        while length(fz_stack) is greater than 0
            set fz_popped to collections.pop_right(fz_stack)
            set fz_task to fz_popped.value
            set fz_stack to fz_popped.deque
            set fz_work to fz_work + 1
            if fz_work is greater than DTP_MAX_FINALIZE_WORK then
                _dtp_fail("TOML finalization exceeds maximum supported work")
            end
            if fz_task.kind is "visit" then
                set fz_value to fz_task.value
                if _dtp_is_wrapper(fz_value) then
                    set fz_results to collections.push_right(fz_results, _dtp_public_from_wrapper(fz_value))
                else if _dtp_is_array_builder(fz_value) then
                    set fz_array_count to _dtp_array_builder_count(fz_value)
                    if fz_array_count is greater than DTP_MAX_TRAVERSAL_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set fz_array_values to []
                    set fz_array_node to collections.field(fz_value, "tail")
                    set fz_array_index to 0
                    while fz_array_index < fz_array_count
                        _dtp_parse_charge(1)
                        if fz_array_node is nothing then
                            _dtp_fail("invalid internal TOML array")
                        end
                        append("fz_array_values", collections.field(fz_array_node, "value"))
                        set fz_array_node to collections.field(fz_array_node, "prev")
                        set fz_array_index to fz_array_index + 1
                    end
                    set fz_work to fz_work + fz_array_count * 2
                    if fz_work is greater than DTP_MAX_FINALIZE_WORK then
                        _dtp_fail("TOML finalization exceeds maximum supported work")
                    end
                    set fz_stack to collections.push_right(fz_stack, {kind: "list", count: fz_array_count})
                    set fz_index to 0
                    while fz_index < fz_array_count
                        set fz_stack to collections.push_right(fz_stack, {kind: "visit", value: fz_array_values[fz_index]})
                        set fz_index to fz_index + 1
                    end
                else if _dtp_is_builder(fz_value) then
                    set fz_pair to _dtp_builder_names_values(fz_value)
                    set fz_names to fz_pair[0]
                    set fz_values to fz_pair[1]
                    set fz_name_count to length(fz_names)
                    if fz_name_count is greater than DTP_MAX_TRAVERSAL_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set fz_work to fz_work + fz_name_count * 2
                    if fz_work is greater than DTP_MAX_FINALIZE_WORK then
                        _dtp_fail("TOML finalization exceeds maximum supported work")
                    end
                    set fz_stack to collections.push_right(fz_stack, {kind: "record", names: fz_names, count: fz_name_count})
                    set fz_index to fz_name_count - 1
                    while fz_index is greater than or equal to 0
                        set fz_stack to collections.push_right(fz_stack, {kind: "visit", value: fz_values[fz_index]})
                        set fz_index to fz_index - 1
                    end
                else if is_record(fz_value) then
                    set fz_names to keys(fz_value)
                    set fz_name_count to length(fz_names)
                    if fz_name_count is greater than DTP_MAX_TRAVERSAL_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set fz_work to fz_work + fz_name_count * 2
                    if fz_work is greater than DTP_MAX_FINALIZE_WORK then
                        _dtp_fail("TOML finalization exceeds maximum supported work")
                    end
                    set fz_stack to collections.push_right(fz_stack, {kind: "record", names: fz_names, count: fz_name_count})
                    set fz_index to fz_name_count - 1
                    while fz_index is greater than or equal to 0
                        set fz_stack to collections.push_right(fz_stack, {kind: "visit", value: collections.field(fz_value, fz_names[fz_index])})
                        set fz_index to fz_index - 1
                    end
                else if is_list(fz_value) then
                    set fz_item_count to length(fz_value)
                    if fz_item_count is greater than DTP_MAX_TRAVERSAL_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set fz_work to fz_work + fz_item_count * 2
                    if fz_work is greater than DTP_MAX_FINALIZE_WORK then
                        _dtp_fail("TOML finalization exceeds maximum supported work")
                    end
                    set fz_stack to collections.push_right(fz_stack, {kind: "list", count: fz_item_count})
                    set fz_index to fz_item_count - 1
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

    to _dtp_parse_impl(source, frame)
        if not _dtp_frame_valid(frame) then
            _dtp_capability_fail()
        end
        _dtp_reset_state()
        if not is_text(source) then
            _dtp_fail("parse_toml expects text")
        end
        set _dtp_hash_serial to _dtp_hash_serial + 1
        if _dtp_derive_hash_salts(_dtp_internal_secret) is not yes then
            _dtp_fail("TOML hash salt derivation failed")
        end
        // Validate UTF-8 and byte length incrementally in bounded chunks
        // before allocating the full source byte view.
        if length(source) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML source exceeds maximum supported size")
        end
        set pi_bounded_bytes to _dtp_utf8_len_bounded(source, DTP_MAX_SOURCE_LENGTH)
        if pi_bounded_bytes is -2 then
            _dtp_fail("TOML source exceeds maximum supported size")
        end
        if pi_bounded_bytes is less than 0 then
            _dtp_fail("source is not valid UTF-8")
        end
        set pi_source_bytes to might fail bytes.from_text(source)
        if pi_source_bytes is nothing then
            _dtp_fail("source is not valid UTF-8")
        end
        if length(pi_source_bytes) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML source exceeds maximum supported size")
        end
        if length(pi_source_bytes) is greater than or equal to 3 then
            if pi_source_bytes[0] is 239 and pi_source_bytes[1] is 187 and pi_source_bytes[2] is 191 then
                set source to text.slice(source, 1, length(source) - 1)
                set _dtp_bom_offset to 1
                set pi_source_bytes to might fail bytes.from_text(source)
                if pi_source_bytes is nothing then
                    _dtp_fail("source is not valid UTF-8")
                end
                if _dtp_utf8_len_bounded(source, DTP_MAX_SOURCE_LENGTH) is less than 0 then
                    _dtp_fail("TOML source exceeds maximum supported size")
                end
                if length(pi_source_bytes) is greater than DTP_MAX_SOURCE_LENGTH then
                    _dtp_fail("TOML source exceeds maximum supported size")
                end
            end
        end
        set _dtp_source to source
        set _dtp_source_bytes to pi_source_bytes
        set _dtp_pos to 0
        set _dtp_total to length(source)
        if length(pi_source_bytes) is _dtp_total then
            set _dtp_ascii_source to yes
            set _dtp_char_sizes to []
        else
            set _dtp_ascii_source to no
            set _dtp_char_sizes to _dtp_char_sizes_from_text(source)
        end
        set _dtp_active to yes
        set pt_flat_fast to _dtp_try_parse_simple_flat()
        if pt_flat_fast is not nothing then
            _dtp_reset_state()
            give back pt_flat_fast[0]
        end
        set pt_root to _dtp_new_builder()
        set pt_current_path to []
        set pt_current_table to pt_root
        set pt_last_key_path to nothing
        set pt_last_current_path to nothing
        set pt_last_prefix_start to 0
        set pt_last_prefix_ids to nothing
        set pt_last_prefix_parent_id to "root"
        set pt_seen_keys to _dtp_new_set()
        set pt_no_lists to yes
        set pt_defined_tables to _dtp_new_set()
        set pt_dotted_tables to _dtp_new_set()
        set pt_inline_tables to _dtp_new_set()
        set pt_array_tables to _dtp_new_set()
        set pt_running to yes
        while pt_running is yes
            _dtp_parse_charge(1)
            _dtp_skip_document_space()
            if _dtp_at_end() then
                set pt_running to no
            else if _dtp_peek() is "[" then
                if _dtp_peek_at(1) is "[" then
                    set pt_path to _dtp_parse_array_table_header()
                    if length(pt_path) is 0 then
                        _dtp_fail("an array table header needs a key")
                    end
                    // Each array element occupies an extra depth level below
                    // the header path, so the combined path must stay within
                    // DTP_MAX_DEPTH.
                    if length(pt_path) is greater than or equal to DTP_MAX_DEPTH then
                        _dtp_fail("maximum TOML nesting depth exceeded")
                    end
                    set pt_array_key to _dtp_table_instance_key(pt_root, pt_path)
                    if _dtp_path_in_namespaces(pt_root, pt_path, pt_inline_tables) then
                        _dtp_fail("an array table header cannot redefine an inline table")
                    end
                    if _dtp_set_has(pt_seen_keys, pt_array_key) then
                        _dtp_fail("an array table header cannot redefine an existing value")
                    end
                    set pt_parent_path to []
                    set pt_path_index to 0
                    while pt_path_index is less than length(pt_path) - 1
                        append("pt_parent_path", pt_path[pt_path_index])
                        set pt_path_index to pt_path_index + 1
                    end
                    set pt_root to _dtp_ensure_table(pt_root, pt_parent_path, yes, pt_array_tables)
                    set pt_parent to _dtp_get_header_parent(pt_root, pt_parent_path)
                    set pt_key to pt_path[length(pt_path) - 1]
                    set pt_array to nothing
                    if _dtp_has(pt_parent, pt_key) then
                        set pt_array to _dtp_field(pt_parent, pt_key)
                        if is_list(pt_array) then
                            if not _dtp_set_has(pt_array_tables, pt_array_key) then
                                _dtp_fail("an array table cannot extend a statically defined array")
                            end
                            _dtp_fail("an array table reuses an existing non-array key")
                        end
                        if not _dtp_is_array_builder(pt_array) then
                            _dtp_fail("an array table reuses an existing non-array key")
                        end
                        if not _dtp_set_has(pt_array_tables, pt_array_key) then
                            _dtp_fail("an array table cannot extend a statically defined array")
                        end
                    else
                        set pt_array to _dtp_new_array_builder()
                    end
                    set pt_new_index to _dtp_array_builder_count(pt_array)
                    set pt_array to _dtp_array_builder_append(pt_array, _dtp_new_builder())
                    set pt_root to _dtp_set_path(pt_root, pt_path, pt_array)
                    set pt_array_tables to _dtp_add_unique(pt_array_tables, pt_array_key)
                    set pt_current_path to _dtp_join_paths(pt_path, [pt_new_index])
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                    set pt_no_lists to no
                else
                    set pt_path to _dtp_parse_table_header()
                    if length(pt_path) is 0 then
                        _dtp_fail("a table header needs a key")
                    end
                    set pt_table_key to _dtp_table_instance_key(pt_root, pt_path)
                    if _dtp_path_in_namespaces(pt_root, pt_path, pt_inline_tables) then
                        _dtp_fail("an array table header cannot redefine an inline table")
                    end
                    if _dtp_set_has(pt_seen_keys, pt_table_key) then
                        _dtp_fail("a table header cannot redefine an existing value")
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
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                end
            else
                set pt_fast_used to no
                if _dtp_ascii_source is yes and length(pt_current_path) is 0 then
                    set pt_fast_entry to _dtp_try_fast_top_level_assignment()
                    if pt_fast_entry is not nothing then
                        set pt_fast_key to pt_fast_entry[0]
                        set pt_fast_value to pt_fast_entry[1]
                        _dtp_parse_charge(1)
                        set pt_fast_key_id to _dtp_prefix_child("root", "r", "k" + _dtp_key_part_hash(pt_fast_key))
                        set pt_root to _dtp_builder_put_new(pt_root, pt_fast_key, pt_fast_value)
                        set pt_seen_keys to _dtp_add_unique(pt_seen_keys, pt_fast_key_id)
                        set pt_current_table to pt_root
                        set pt_last_prefix_start to 0
                        set pt_last_prefix_ids to nothing
                        set pt_last_prefix_parent_id to "root"
                        set pt_last_key_path to [pt_fast_key]
                        set pt_last_current_path to []
                        set pt_fast_used to yes
                    end
                end
                if pt_fast_used is no then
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
                set pt_simple_scalar to no
                if length(pt_key_path) is 1 and pt_no_lists is yes and not is_list(pt_value) and (not is_record(pt_value) or _dtp_is_wrapper(pt_value)) then
                    set pt_simple_scalar to yes
                end
                if pt_simple_scalar is yes then
                    if length(pt_current_path) is 0 then
                        set pt_scalar_key_id to _dtp_prefix_child("root", "r", "k" + _dtp_key_part_hash(pt_full_path[0]))
                        set pt_root to _dtp_builder_put_new(pt_root, pt_full_path[0], pt_value)
                        set pt_current_table to pt_root
                    else
                        set pt_scalar_key_id to _dtp_table_instance_key(pt_root, pt_full_path)
                        set pt_updated_table to _dtp_builder_put_new(pt_current_table, pt_key_path[0], pt_value)
                        set pt_root to _dtp_set_path(pt_root, pt_current_path, pt_updated_table)
                        set pt_current_table to pt_updated_table
                    end
                    set pt_seen_keys to _dtp_add_unique(pt_seen_keys, pt_scalar_key_id)
                    set pt_last_prefix_start to 0
                    set pt_last_prefix_ids to nothing
                    set pt_last_prefix_parent_id to "root"
                    set pt_last_key_path to pt_full_path
                    set pt_last_current_path to pt_current_path
                else
                if length(pt_current_path) is 0 and length(pt_key_path) is 1 then
                    if _dtp_map_lookup(_dtp_builder_map(pt_root), pt_key_path[0]) is not nothing then
                        _dtp_fail("duplicate TOML key")
                    end
                end
                set pt_same_table to _dtp_paths_equal(pt_last_current_path, pt_current_path)
                set pt_common to 0
                if pt_same_table then
                    set pt_common to _dtp_common_prefix_length(pt_full_path, pt_last_key_path)
                end
                set pt_prefix_start to 0
                set pt_prefix_parent_id to "root"
                set pt_prefix_before_suffix to nothing
                if pt_no_lists and pt_same_table and pt_last_prefix_ids is not nothing then
                    if pt_common is less than length(pt_full_path) and pt_common is greater than or equal to pt_last_prefix_start then
                        if pt_common is pt_last_prefix_start then
                            set pt_prefix_parent_id to pt_last_prefix_parent_id
                        else
                            set pt_prefix_parent_id to pt_last_prefix_ids[pt_common - 1 - pt_last_prefix_start]
                        end
                        set pt_prefix_start to pt_common
                        set pt_prefix_before_suffix to _dtp_prefix_ids_records(pt_full_path, pt_prefix_start, pt_prefix_parent_id)
                    end
                end
                if pt_prefix_before_suffix is nothing then
                    set pt_prefix_start to 0
                    set pt_prefix_parent_id to "root"
                    if pt_no_lists then
                        set pt_prefix_before_suffix to _dtp_prefix_ids_records(pt_full_path, 0, "root")
                    else
                        set pt_prefix_before_suffix to _dtp_prefix_keys(pt_root, pt_full_path)
                    end
                end
                if pt_prefix_start is greater than 0 and _dtp_set_has(pt_inline_tables, pt_prefix_parent_id) then
                    _dtp_fail("an inline table is immutable")
                end
                if _dtp_prefix_keys_in_namespace(pt_prefix_before_suffix, pt_inline_tables, 0) then
                    _dtp_fail("an inline table is immutable")
                end
                set pt_check_start to length(pt_current_path) + 1
                if pt_common is greater than pt_check_start then
                    set pt_check_start to pt_common
                end
                set pt_prefix_depth to pt_check_start
                while pt_prefix_depth is less than length(pt_full_path)
                    set pt_prefix_key to pt_prefix_before_suffix[pt_prefix_depth - 1 - pt_prefix_start]
                    if _dtp_set_has(pt_defined_tables, pt_prefix_key) then
                        _dtp_fail("dotted keys cannot redefine an explicit table")
                    end
                    if _dtp_set_has(pt_seen_keys, pt_prefix_key) then
                        _dtp_fail("dotted keys cannot extend a scalar value")
                    end
                    set pt_prefix_depth to pt_prefix_depth + 1
                end
                if _dtp_dotted_prefix_conflict(pt_current_table, pt_key_path) then
                    _dtp_fail("dotted keys cannot extend a scalar value")
                end
                set pt_full_key_id to pt_prefix_before_suffix[length(pt_prefix_before_suffix) - 1]
                if _dtp_set_has(pt_seen_keys, pt_full_key_id) or _dtp_set_has(pt_dotted_tables, pt_full_key_id) then
                    _dtp_fail("duplicate TOML key")
                end
                set pt_seen_keys to _dtp_add_unique(pt_seen_keys, pt_full_key_id)
                if pt_no_lists is no then
                    if _dtp_get_path(pt_root, pt_full_path) is not nothing then
                        _dtp_fail("duplicate TOML key")
                    end
                    if _dtp_path_hits_array_text(pt_current_table, pt_key_path) then
                        _dtp_fail("dotted keys cannot extend an array")
                    end
                end
                set pt_root to _dtp_set_path(pt_root, pt_full_path, pt_value)
                if length(pt_current_path) is 0 then
                    set pt_current_table to pt_root
                else
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                end
                if length(pt_key_path) is greater than 1 then
                    set pt_prefix_depth to pt_check_start
                    while pt_prefix_depth is less than length(pt_full_path)
                        set pt_prefix_key to pt_prefix_before_suffix[pt_prefix_depth - 1 - pt_prefix_start]
                        set pt_dotted_tables to _dtp_add_unique(pt_dotted_tables, pt_prefix_key)
                        set pt_prefix_depth to pt_prefix_depth + 1
                    end
                end
                if is_record(pt_value) and not _dtp_is_wrapper(pt_value) then
                    set pt_value_key to pt_prefix_before_suffix[length(pt_prefix_before_suffix) - 1]
                    set pt_inline_tables to _dtp_add_unique(pt_inline_tables, pt_value_key)
                    set pt_no_lists to no
                end
                if is_list(pt_value) then
                    set pt_no_lists to no
                end
                set pt_last_prefix_start to pt_prefix_start
                set pt_last_prefix_ids to pt_prefix_before_suffix
                set pt_last_prefix_parent_id to pt_prefix_parent_id
                set pt_last_key_path to pt_full_path
                set pt_last_current_path to pt_current_path
                end
                end
                _dtp_finish_line()
            end
        end
        set pt_final to _dtp_finalize(pt_root)
        _dtp_reset_state()
        give back pt_final
    end

    to parse_toml(source)
        _dtp_ensure_secret(_dtp_bootstrap_capability)
        set pt_frame to _dtp_begin_call(_dtp_internal_secret)
        set pt_result to nothing
        try
            set _dtp_auth_work to 0
            set _dtp_auth_budget_active to yes
            set _dtp_cycle_budget_active to yes
            set pt_snapshot to _dtp_snapshot_state(_dtp_internal_secret, pt_frame)
            try
                _dtp_reset_state()
                set pt_result to _dtp_parse_impl(source, pt_frame)
                _dtp_reset_state()
            finally
                _dtp_restore_state(pt_snapshot, _dtp_internal_secret, pt_frame)
            end
        finally
            set _dtp_auth_budget_active to no
            set _dtp_cycle_budget_active to no
            _dtp_end_call(_dtp_internal_secret, pt_frame)
        end
        give back pt_result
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

    to _dtp_format_wrapper_validated(wrapper)
        set fwv_kind to collections.field(wrapper, "kind")
        set fwv_raw to collections.field(wrapper, "raw")
        if fwv_kind is "integer" then
            if _dtp_fast_integer_raw_ok(fwv_raw) then
                give back fwv_raw
            end
            set fwv_exact_text to _dtp_integer_exact_text(fwv_raw)
            give back _dtp_format_integer(fwv_raw, fwv_exact_text)
        end
        if fwv_kind is "float" then
            set fwv_value to collections.field(wrapper, "value")
            if not is_number(fwv_value) or not _dtp_is_finite_number(fwv_value) then
                _dtp_fail("invalid internal float value")
            end
            give back fwv_raw
        end
        if fwv_kind is "datetime" or fwv_kind is "special_float" then
            give back fwv_raw
        end
        _dtp_fail("invalid internal TOML value kind")
        give back ""
    end

    to _dtp_format_scalar_leaf(value)
        if value is nothing then
            _dtp_fail("TOML has no null value")
        end
        if _dtp_is_wrapper(value) then
            give back _dtp_format_wrapper_validated(value)
        end
        if _dtp_is_public_typed_value(value) then
            give back _dtp_format_public_typed_value(value)
        end
        if type_of(value) is "yes/no" then
            if value is yes then
                give back "true"
            end
            give back "false"
        end
        if is_text(value) then
            give back _dtp_quote_string(value, DTP_MAX_SOURCE_LENGTH)
        end
        if is_number(value) then
            give back _dtp_format_number(value)
        end
        if type_of(value) is "decimal" then
            give back _dtp_format_decimal_text(value)
        end
        if is_list(value) or is_record(value) then
            give back nothing
        end
        _dtp_fail("cannot serialize a TOML value of type " + type_of(value))
        give back nothing
    end

    to _dtp_format_leaf_list(items)
        set fll_parts to ["["]
        set fll_size to 1
        set fll_index to 0
        set fll_count to length(items)
        while fll_index is less than fll_count
            if fll_index is greater than 0 then
                append("fll_parts", ", ")
                set fll_size to fll_size + 2
            end
            set fll_piece to _dtp_format_scalar_leaf(items[fll_index])
            if fll_piece is nothing then
                give back nothing
            end
            set fll_piece_bytes to _dtp_byte_len(fll_piece)
            set fll_size to fll_size + fll_piece_bytes
            if _dtp_build_size + fll_size is greater than DTP_MAX_SOURCE_LENGTH then
                _dtp_fail("TOML output exceeds maximum supported size")
            end
            append("fll_parts", fll_piece)
            set fll_index to fll_index + 1
        end
        append("fll_parts", "]")
        give back text.join(fll_parts, "")
    end

    to _dtp_format_value(value, start_depth)
        _dtp_cycle_budget_reset()
        set fvs_is_record to no
        if is_record(value) then
            set fvs_is_record to yes
        end
        set fvs_is_list to no
        if is_list(value) then
            set fvs_is_list to yes
        end
        set fvs_is_wrapper to no
        if _dtp_is_public_typed_value(value) then
            set fvs_is_wrapper to yes
        else if fvs_is_record is yes then
            if _dtp_is_wrapper(value) then
                set fvs_is_wrapper to yes
            end
        end
        if fvs_is_list is no and (fvs_is_record is no or fvs_is_wrapper is yes) then
            set _dtp_build_size to 0
            set fvs_piece to nothing
            if value is nothing then
                _dtp_fail("TOML has no null value")
            else if _dtp_is_public_typed_value(value) then
                set fvs_piece to _dtp_format_public_typed_value(value)
            else if _dtp_is_wrapper(value) then
                set fvs_piece to _dtp_format_wrapper_validated(value)
            else if type_of(value) is "yes/no" then
                if value is yes then
                    set fvs_piece to "true"
                else
                    set fvs_piece to "false"
                end
            else if is_text(value) then
                set fvs_piece to _dtp_quote_string(value, DTP_MAX_SOURCE_LENGTH)
            else if is_number(value) then
                set fvs_piece to _dtp_format_number(value)
            else if type_of(value) is "decimal" then
                set fvs_piece to _dtp_format_decimal_text(value)
            else
                _dtp_fail("cannot serialize a TOML value of type " + type_of(value))
            end
            set fvs_bytes to _dtp_byte_len(fvs_piece)
            if fvs_bytes is greater than DTP_MAX_SOURCE_LENGTH then
                _dtp_fail("TOML output exceeds maximum supported size")
            end
            set _dtp_build_size to fvs_bytes
            give back fvs_piece
        end
        set fv_root_mirror to _dtp_tree_weight_mirror(value)
        set fv_stack to collections.deque([{kind: "value", value: value, depth: start_depth, ancestors: nothing, mirror: fv_root_mirror}])
        set fv_parts to []
        set fv_work to 0
        set _dtp_build_size to 0
        while length(fv_stack) is greater than 0
            set fv_popped to collections.pop_right(fv_stack)
            set fv_task to fv_popped.value
            set fv_stack to fv_popped.deque
            if fv_task.kind is "text" then
                set fv_work to fv_work + 4
            else
                set fv_work to fv_work + 4 + (fv_task.depth + 1) * 2
            end
            if fv_work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set fv_piece to nothing
            if fv_task.kind is "text" then
                set fv_piece to fv_task.text
            else
                set fv_value to fv_task.value
                if fv_value is nothing then
                    _dtp_fail("TOML has no null value")
                else if _dtp_is_public_typed_value(fv_value) then
                    set fv_piece to _dtp_format_public_typed_value(fv_value)
                else if _dtp_is_wrapper(fv_value) then
                    set fv_piece to _dtp_format_wrapper_validated(fv_value)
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
                    if fv_task.depth is greater than or equal to DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    set fv_cycle_weight to _dtp_mirror_weight(fv_task.mirror)
                    set fv_cycle to _dtp_cycle_check_traversal_weighted(fv_task.ancestors, fv_value, fv_cycle_weight)
                    if fv_cycle[0] is yes then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set fv_child_ancestors to _dtp_extend_ancestors(fv_task.ancestors, fv_value, fv_cycle_weight)
                    set fv_child_depth to fv_task.depth + 1
                    set fv_keys to keys(fv_value)
                    if length(fv_keys) is 0 then
                        set fv_piece to "{}"
                    else
                        set fv_min_bytes to 4
                        set fv_check_index to 0
                        while fv_check_index is less than length(fv_keys)
                            set fv_check_key to _dtp_format_key(fv_keys[fv_check_index])
                            set fv_min_bytes to fv_min_bytes + _dtp_byte_len(fv_check_key) + 4
                            if fv_check_index is greater than 0 then
                                set fv_min_bytes to fv_min_bytes + 2
                            end
                            set fv_check_index to fv_check_index + 1
                        end
                        if fv_min_bytes is greater than _dtp_build_remaining() then
                            _dtp_fail("TOML output exceeds maximum supported size")
                        end
                        set fv_piece to "{ "
                        set fv_stack to collections.push_right(fv_stack, {kind: "text", text: " }"})
                        set fv_index to length(fv_keys) - 1
                        while fv_index is greater than or equal to 0
                            set fv_key to fv_keys[fv_index]
                            set fv_stack to collections.push_right(fv_stack, {kind: "value", value: _dtp_field(fv_value, fv_key), depth: fv_child_depth, ancestors: fv_child_ancestors, mirror: collections.field(fv_task.mirror[2], fv_key)})
                            set fv_stack to collections.push_right(fv_stack, {kind: "text", text: " = "})
                            set fv_stack to collections.push_right(fv_stack, {kind: "text", text: _dtp_format_key(fv_key)})
                            if fv_index is greater than 0 then
                                set fv_stack to collections.push_right(fv_stack, {kind: "text", text: ", "})
                            end
                            set fv_index to fv_index - 1
                        end
                    end
                else if is_list(fv_value) then
                    if fv_task.depth is greater than or equal to DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    set fv_cycle_weight to _dtp_mirror_weight(fv_task.mirror)
                    set fv_cycle to _dtp_cycle_check_traversal_weighted(fv_task.ancestors, fv_value, fv_cycle_weight)
                    if fv_cycle[0] is yes then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    if length(fv_value) is 0 then
                        set fv_piece to "[]"
                    else
                        set fv_fast_list to _dtp_format_leaf_list(fv_value)
                        if fv_fast_list is not nothing then
                            set fv_piece to fv_fast_list
                        else
                            set fv_child_ancestors to _dtp_extend_ancestors(fv_task.ancestors, fv_value, fv_cycle_weight)
                            set fv_child_depth to fv_task.depth + 1
                            set fv_min_bytes to 2 + length(fv_value) + 2 * (length(fv_value) - 1)
                            if fv_min_bytes is greater than _dtp_build_remaining() then
                                _dtp_fail("TOML output exceeds maximum supported size")
                            end
                            set fv_piece to "["
                            set fv_stack to collections.push_right(fv_stack, {kind: "text", text: "]"})
                            set fv_index to length(fv_value) - 1
                            while fv_index is greater than or equal to 0
                                set fv_stack to collections.push_right(fv_stack, {kind: "value", value: fv_value[fv_index], depth: fv_child_depth, ancestors: fv_child_ancestors, mirror: fv_task.mirror[2][fv_index]})
                                if fv_index is greater than 0 then
                                    set fv_stack to collections.push_right(fv_stack, {kind: "text", text: ", "})
                                end
                                set fv_index to fv_index - 1
                            end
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
        _dtp_cycle_budget_reset()
        set em_root_path_text to ""
        if length(path) is greater than 0 then
            set em_root_path_text to _dtp_format_path(path)
        end
        set em_root_mirror to _dtp_tree_weight_mirror(record)
        set em_root_weight to _dtp_mirror_weight(em_root_mirror)
        set em_root_cycle to _dtp_cycle_check_traversal_weighted(nothing, record, em_root_weight)
        set em_root_ancestors to _dtp_extend_ancestors(nothing, record, em_root_weight)
        set em_stack to collections.deque([{kind: "table", record: record, path_text: em_root_path_text, value: nothing, item: nothing, depth: 0, ancestors: em_root_ancestors, mirror: em_root_mirror}])
        set em_work to 0
        while length(em_stack) is greater than 0
            set em_popped to collections.pop_right(em_stack)
            set em_task to em_popped.value
            set em_stack to em_popped.deque
            set em_work to em_work + 4
            if em_work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            if em_task.kind is "table" then
                set em_keys to keys(em_task.record)
                set em_seen to _dtp_new_set()
                set em_scalars to []
                set em_scalar_texts to []
                set em_tables to []
                set em_table_texts to []
                set em_min_bytes to 0
                for each em_key in em_keys
                    set em_key_message to _dtp_reserved_key_message(em_key)
                    if em_key_message is not "" then
                        _dtp_fail(em_key_message)
                    end
                    set em_value to _dtp_field(em_task.record, em_key)
                    set em_formatted_key to _dtp_format_key(em_key)
                    if starts_with(em_formatted_key, "\"") then
                        set em_seen_result to _dtp_set_put_checked(em_seen, em_formatted_key)
                        if em_seen_result[0] is yes then
                            _dtp_fail("duplicate TOML serialized key")
                        end
                        set em_seen to em_seen_result[1]
                    end
                    set em_key_bytes to _dtp_byte_len(em_formatted_key)
                    if is_record(em_value) and not _dtp_is_wrapper(em_value) and not _dtp_is_public_typed_value(em_value) then
                        append("em_tables", em_key)
                        append("em_table_texts", em_formatted_key)
                        set em_min_bytes to em_min_bytes + em_key_bytes + 3
                    else if _dtp_is_table_array(em_value) then
                        append("em_tables", em_key)
                        append("em_table_texts", em_formatted_key)
                        set em_min_bytes to em_min_bytes + em_key_bytes + 3
                    else
                        append("em_scalars", em_key)
                        append("em_scalar_texts", em_formatted_key)
                        set em_min_bytes to em_min_bytes + em_key_bytes + 5
                    end
                end
                if em_min_bytes is greater than _dtp_out_remaining() then
                    _dtp_fail("TOML output exceeds maximum supported size")
                end
                set em_scalar_index to 0
                while em_scalar_index is less than length(em_scalars)
                    set em_key to em_scalars[em_scalar_index]
                    set em_line to em_scalar_texts[em_scalar_index] + " = " + _dtp_format_value(_dtp_field(em_task.record, em_key), em_task.depth + 1)
                    _dtp_out_append(em_line)
                    set em_scalar_index to em_scalar_index + 1
                end
                set em_index to length(em_tables) - 1
                while em_index is greater than or equal to 0
                    set em_key to em_tables[em_index]
                    set em_key_text to em_table_texts[em_index]
                    set em_child_path_text to em_key_text
                    if em_task.path_text is not "" then
                        set em_child_path_text to em_task.path_text + "." + em_key_text
                    end
                    set em_stack to collections.push_right(em_stack, {kind: "entry", record: nothing, path_text: em_child_path_text, value: _dtp_field(em_task.record, em_key), item: nothing, depth: em_task.depth + 1, ancestors: em_task.ancestors, mirror: collections.field(em_task.mirror[2], em_key)})
                    set em_index to em_index - 1
                end
            else if em_task.kind is "entry" then
                if is_record(em_task.value) and not _dtp_is_wrapper(em_task.value) and not _dtp_is_public_typed_value(em_task.value) then
                    if em_task.depth is greater than or equal to DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    set em_value_weight to _dtp_mirror_weight(em_task.mirror)
                    set em_value_cycle to _dtp_cycle_check_traversal_weighted(em_task.ancestors, em_task.value, em_value_weight)
                    if em_value_cycle[0] is yes then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set em_child_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.value, em_value_weight)
                    if length(_dtp_out_lines) is greater than 0 then
                        _dtp_out_append("")
                    end
                    _dtp_out_append("[" + em_task.path_text + "]")
                    set em_stack to collections.push_right(em_stack, {kind: "table", record: em_task.value, path_text: em_task.path_text, value: nothing, item: nothing, depth: em_task.depth, ancestors: em_child_ancestors, mirror: em_task.mirror})
                else
                    set em_item_count to length(em_task.value)
                    if em_item_count is greater than 0 then
                        set em_item_header_bytes to _dtp_byte_len(em_task.path_text) + 5
                        set em_item_min_bytes to em_item_count * em_item_header_bytes
                        if length(_dtp_out_lines) is greater than 0 then
                            set em_item_min_bytes to em_item_min_bytes + em_item_count
                        else
                            set em_item_min_bytes to em_item_min_bytes + em_item_count - 1
                        end
                        if em_item_min_bytes is greater than _dtp_out_remaining() then
                            _dtp_fail("TOML output exceeds maximum supported size")
                        end
                    end
                    set em_index to length(em_task.value) - 1
                    while em_index is greater than or equal to 0
                        set em_stack to collections.push_right(em_stack, {kind: "array_item", record: nothing, path_text: em_task.path_text, value: nothing, item: em_task.value[em_index], depth: em_task.depth, ancestors: em_task.ancestors, mirror: em_task.mirror[2][em_index]})
                        set em_index to em_index - 1
                    end
                end
            else if em_task.kind is "array_item" then
                if em_task.depth is greater than or equal to DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                set em_item_weight to _dtp_mirror_weight(em_task.mirror)
                set em_item_cycle to _dtp_cycle_check_traversal_weighted(em_task.ancestors, em_task.item, em_item_weight)
                if em_item_cycle[0] is yes then
                    _dtp_fail("TOML value contains a cycle")
                end
                set em_item_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.item, em_item_weight)
                if length(_dtp_out_lines) is greater than 0 then
                    _dtp_out_append("")
                end
                _dtp_out_append("[[" + em_task.path_text + "]]")
                set em_stack to collections.push_right(em_stack, {kind: "table", record: em_task.item, path_text: em_task.path_text, value: nothing, item: nothing, depth: em_task.depth, ancestors: em_item_ancestors, mirror: em_task.mirror})
            end
        end
    end

    to _dtp_fast_flat_wrapper_piece(wrapper)
        // Validate and format one typed leaf in a flat scalar table. Internal
        // authenticated wrappers never leave parse_toml; public typed value
        // records are validated structurally and by range consistency.
        if _dtp_is_public_typed_value(wrapper) then
            set ffw_pub_parts to _dtp_public_typed_parts(wrapper)
            set ffw_pub_raw to ffw_pub_parts.raw
            set ffw_pub_work to 0
            if is_text(ffw_pub_raw) then
                set ffw_pub_bytes to _dtp_utf8_len_bounded(ffw_pub_raw, DTP_MAX_SOURCE_LENGTH)
                if ffw_pub_bytes is less than 0 then
                    _dtp_fail("invalid internal TOML wrapper")
                end
                set ffw_pub_work to ffw_pub_bytes * 16
            end
            give back [_dtp_format_public_typed_value(wrapper), ffw_pub_work]
        end
        if not _dtp_is_wrapper(wrapper) then
            _dtp_fail("invalid internal TOML wrapper")
        end
        set ffw_keys to keys(wrapper)
        if length(ffw_keys) is not 4 or not contains(ffw_keys, _dtp_wrapper_field) or not contains(ffw_keys, "kind") or not contains(ffw_keys, "value") or not contains(ffw_keys, "raw") then
            _dtp_fail("invalid internal TOML wrapper")
        end
        set ffw_kind to nothing
        set ffw_value to nothing
        set ffw_raw to nothing
        try
            set ffw_kind to collections.field(wrapper, "kind")
            set ffw_value to collections.field(wrapper, "value")
            set ffw_raw to collections.field(wrapper, "raw")
        catch problem
            _dtp_fail("invalid internal TOML wrapper")
        end
        if is_text(ffw_raw) then
            set ffw_raw_bytes to _dtp_utf8_len_bounded(ffw_raw, DTP_MAX_SOURCE_LENGTH)
            if ffw_raw_bytes is less than 0 then
                _dtp_fail("invalid internal TOML wrapper")
            end
            set ffw_work_add to ffw_raw_bytes * 16
        else
            set ffw_work_add to 0
        end
        if ffw_kind is "integer" and is_text(ffw_raw) then
            if _dtp_fast_integer_raw_ok(ffw_raw) and _dtp_wrapper_integer_value_matches(ffw_raw, ffw_value) then
                give back [ffw_raw, ffw_work_add]
            end
        end
        set ffw_piece to _dtp_format_wrapper(wrapper)
        give back [ffw_piece, ffw_work_add]
    end

    to _dtp_try_stringify_flat_table(value)
        // Single-pass fast path for flat tables of scalar values or
        // authenticated wrappers. Any nested table/array signals fallback to
        // the general emitter; no global output state is mutated here.
        if _dtp_is_wrapper(value) or _dtp_is_builder(value) or _dtp_is_public_typed_value(value) then
            give back nothing
        end
        set ftf_keys to keys(value)
        set ftf_count to length(ftf_keys)
        // Mirror _dtp_validate_wrapper_tree's root node/work accounting before
        // scanning values so oversized tables reject in O(1) work.
        set ftf_nodes to 1 + ftf_count
        if ftf_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
            _dtp_fail("TOML value traversal exceeds maximum supported size")
        end
        set ftf_work to 9 + 8 * ftf_count
        if ftf_work is greater than DTP_MAX_VALIDATION_WORK then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        set ftf_lines to []
        set ftf_seen to _dtp_new_set()
        set ftf_out_size to 0
        set ftf_index to 0
        while ftf_index is less than ftf_count
            set ftf_key to ftf_keys[ftf_index]
            set ftf_key_message to _dtp_reserved_key_message(ftf_key)
            if ftf_key_message is not "" then
                _dtp_fail(ftf_key_message)
            end
            set ftf_value to _dtp_field(value, ftf_key)
            if is_list(ftf_value) then
                give back nothing
            end
            if is_record(ftf_value) then
                if not _dtp_is_wrapper(ftf_value) and not _dtp_is_public_typed_value(ftf_value) then
                    give back nothing
                end
            end
            set ftf_key_text to _dtp_format_key(ftf_key)
            if starts_with(ftf_key_text, "\"") then
                set ftf_seen_result to _dtp_set_put_checked(ftf_seen, ftf_key_text)
                if ftf_seen_result[0] is yes then
                    _dtp_fail("duplicate TOML serialized key")
                end
                set ftf_seen to ftf_seen_result[1]
            end
            set ftf_piece to nothing
            if is_record(ftf_value) then
                set ftf_fast_wrap to _dtp_fast_flat_wrapper_piece(ftf_value)
                set ftf_piece to ftf_fast_wrap[0]
                set ftf_work to ftf_work + ftf_fast_wrap[1]
                if ftf_work is greater than DTP_MAX_VALIDATION_WORK then
                    _dtp_fail("TOML validation exceeds maximum supported work")
                end
            else
                set ftf_piece to _dtp_format_scalar_leaf(ftf_value)
                if ftf_piece is nothing then
                    _dtp_fail("cannot serialize a TOML value of type " + type_of(ftf_value))
                end
            end
            set ftf_line to ftf_key_text + " = " + ftf_piece
            set ftf_out_size to ftf_out_size + _dtp_byte_len(ftf_line) + 1
            if ftf_out_size is greater than DTP_MAX_SOURCE_LENGTH then
                _dtp_fail("TOML output exceeds maximum supported size")
            end
            append("ftf_lines", ftf_line)
            set ftf_index to ftf_index + 1
        end
        set ftf_result to text.join(ftf_lines, "\n")
        if _dtp_byte_len(ftf_result) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        give back ftf_result
    end

    to _dtp_stringify_impl(value)
        _dtp_reset_state()
        if not is_record(value) then
            _dtp_fail("toml_stringify expects a table record")
        end
        // Reject root-level internal wrappers/builders: only ordinary tables
        // may be serialized, and private marker fields are never emitted.
        if _dtp_is_wrapper(value) or _dtp_is_builder(value) or _dtp_is_public_typed_value(value) then
            _dtp_fail("toml_stringify expects a table record")
        end
        _dtp_reject_public_internal(value)
        set ts_flat to _dtp_try_stringify_flat_table(value)
        if ts_flat is not nothing then
            _dtp_reset_state()
            give back ts_flat
        end
        _dtp_reset_state()
        _dtp_validate_wrapper_tree(value)
        _dtp_emit_table(value, [])
        set ts_result to text.join(_dtp_out_lines, "\n")
        if _dtp_byte_len(ts_result) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        _dtp_reset_state()
        give back ts_result
    end

    to toml_stringify(value)
        _dtp_ensure_secret(_dtp_bootstrap_capability)
        set ts_frame to _dtp_begin_call(_dtp_internal_secret)
        set ts_final to ""
        try
            set _dtp_auth_work to 0
            set _dtp_auth_budget_active to yes
            set _dtp_cycle_budget_active to yes
            set ts_snapshot to _dtp_snapshot_state(_dtp_internal_secret, ts_frame)
            try
                _dtp_reset_state()
                set ts_final to _dtp_stringify_impl(value)
                _dtp_reset_state()
            finally
                _dtp_restore_state(ts_snapshot, _dtp_internal_secret, ts_frame)
            end
        finally
            set _dtp_auth_budget_active to no
            set _dtp_cycle_budget_active to no
            _dtp_end_call(_dtp_internal_secret, ts_frame)
        end
        give back ts_final
    end

    export parse_toml, toml_get, toml_get_exact, toml_table_keys, toml_stringify
end
