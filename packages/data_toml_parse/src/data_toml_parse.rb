import decimal
import time
import files
import path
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
    constant DTP_MAX_DIRECT_HEX_LENGTH to 4096
    constant DTP_MAX_DIRECT_HMAC_BYTES to 4096
    constant DTP_MAX_DIRECT_BYTE_LIST to 4096

    // Mutable parser and capability state is initialized inside this
    // factory closure so every module function shares one persistent
    // Redblue closure scope rather than per-call module-level snapshots.
    set _dtp_make_state to to ()
        set _dtp_bootstrap_capability to nothing
        set _dtp_init_permit to nothing
        set _dtp_secret_work_busy to no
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
        set _dtp_line_starts to []
        set _dtp_bom_offset to 0
        set _dtp_call_busy to no
        set _dtp_call_serial to 0
        set _dtp_call_token to nothing
        set _dtp_guard_owner to 0
        set _dtp_guard_epoch to 0
        set _dtp_guard_races to 0
        set _dtp_guard_lock_path to ""
        set _dtp_guard_lock_token to ""
        set _dtp_guard_runtime_dir to ""
        set _dtp_guard_nonce to ""
        set _dtp_guard_capability to nothing
        try
            set _dtp_guard_nonce to to_text(uuid.generate())
        catch problem
            set _dtp_guard_nonce to ""
        end
        if not is_text(_dtp_guard_nonce) or length(_dtp_guard_nonce) < 32 then
            try
                set _dtp_guard_nonce to to_text(time.now().seconds) + "-" + to_text(time.now().nanoseconds) + "-" + to_text(uuid.generate())
            catch problem
                set _dtp_guard_nonce to ""
            end
        end
        // Prefer the per-user private runtime directory (mode 0700 on hosts
        // that provide it) for the atomic host lock file. If no private
        // runtime directory is available, fall back to the system temporary
        // directory while keeping the filename unguessable and cleanup
        // owner-token verified.
        set grd_uid to ""
        try
            set grd_status to files.read("/proc/self/status")
            if is_text(grd_status) then
                for each grd_line in text.split(grd_status, "\n")
                    if starts_with(grd_line, "Uid:") then
                        set grd_parts to text.split(grd_line, "\t")
                        if length(grd_parts) >= 2 then
                            set grd_candidate to grd_parts[1]
                            if is_text(grd_candidate) and length(grd_candidate) > 0 and length(grd_candidate) <= 10 then
                                set grd_valid to yes
                                set grd_index to 0
                                while grd_index < length(grd_candidate)
                                    set grd_ch to text.slice(grd_candidate, grd_index, 1)
                                    if text.index_of("0123456789", grd_ch) is nothing then
                                        set grd_valid to no
                                    end
                                    set grd_index to grd_index + 1
                                end
                                if grd_valid is yes and grd_uid is "" then
                                    set grd_uid to grd_candidate
                                end
                            end
                        end
                    end
                end
            end
        catch grd_status_error
            set grd_uid to ""
        end
        if grd_uid is not "" then
            set grd_private to "/run/user/" + grd_uid
            try
                set grd_private_stat to path.lstat(grd_private)
                if is_record(grd_private_stat) and grd_private_stat.kind is "directory" and grd_private_stat.is_symlink is no then
                    set _dtp_guard_runtime_dir to grd_private
                end
            catch grd_private_error
                set _dtp_guard_runtime_dir to ""
            end
        end
        if _dtp_guard_runtime_dir is "" then
            try
                set grd_fallback_stat to path.lstat("/tmp")
                if is_record(grd_fallback_stat) and grd_fallback_stat.kind is "directory" and grd_fallback_stat.is_symlink is no then
                    set _dtp_guard_runtime_dir to "/tmp"
                end
            catch grd_fallback_error
                set _dtp_guard_runtime_dir to ""
            end
        end
        if is_text(_dtp_guard_nonce) and length(_dtp_guard_nonce) > 0 then
            if _dtp_guard_runtime_dir is not "" then
                set _dtp_guard_lock_path to _dtp_guard_runtime_dir + "/data_toml_parse_guard_" + hash_sha256(_dtp_guard_nonce) + ".lock"
            end
            try
                set _dtp_guard_capability to "g2:" + hash_sha256("dtp-guard-capability-v2:" + _dtp_guard_nonce)
            catch problem
                set _dtp_guard_capability to nothing
            end
        end
        if not is_text(_dtp_guard_capability) or length(_dtp_guard_capability) < 32 then
            set _dtp_guard_capability to nothing
            try
                set _dtp_guard_capability to "g2:" + to_text(uuid.generate())
            catch problem
                set _dtp_guard_capability to nothing
            end
        end
        set _dtp_cycle_work_left to DTP_MAX_CYCLE_CHECK_WORK
        set _dtp_decimal_bounds_ready to no
        set _dtp_decimal_min to nothing
        set _dtp_decimal_max to nothing
        set _dtp_hash_seed to 1
        set _dtp_hash_base to 257
        set _dtp_hash_mul to 263
        set _dtp_hash_serial to 0
        set _dtp_field_nonce to 0
        set _dtp_wrapper_field to "dtpw_uninitialized"
        set _dtp_builder_field to "dtpb_uninitialized"
        set _dtp_array_field to "dtpa_uninitialized"
        set _dtp_array_tag to ""
        set _dtp_internal_secret to nothing
        set _dtp_internal_secret_bytes to nothing
        set _dtp_capability_secret to nothing
        set _dtp_marker_secret to nothing
        set _dtp_salt_secret to nothing
        set _dtp_secret_ready to no
        set _dtp_secret_initialized to no
        set _dtp_builder_tag to ""
        set _dtp_hmac_ipad_bytes to []
        set _dtp_hmac_opad_bytes to []
        set _dtp_builder_tag_bytes to []
        give back to ()
            give back nothing
        end
    end
    set _dtp_state_runtime to _dtp_make_state()



    to _dtp_char_at(index)
        if index is less than 0 or index is greater than or equal to _dtp_total then
            give back ""
        end
        give back text.slice(_dtp_source, index, 1)
    end

    to _dtp_location_stream(limit_pos)
        // Streaming, bounded location scan for large failures. Each chunk is
        // counted with built-in text.count and only split when it has trailing
        // content, so newline-heavy inputs cannot allocate a line table or
        // per-line strings. Work is charged incrementally without calling
        // _dtp_charge_active() to avoid recursion on the failure path.
        set ls_line to 1
        set ls_column to 1
        set ls_index to 0
        while ls_index is less than limit_pos
            set ls_end to ls_index + 8192
            if ls_end is greater than limit_pos then
                set ls_end to limit_pos
            end
            set ls_chunk_chars to ls_end - ls_index
            set ls_text to text.slice(_dtp_source, ls_index, ls_chunk_chars)
            set ls_newlines to text.count(ls_text, "\n")
            if ls_newlines is greater than 0 then
                set ls_line to ls_line + ls_newlines
                if text.slice(ls_text, ls_chunk_chars - 1, 1) is "\n" then
                    set ls_column to 1
                else
                    set ls_parts to text.split(ls_text, "\n")
                    set ls_column to length(ls_parts[length(ls_parts) - 1]) + 1
                end
            else
                set ls_column to ls_column + ls_chunk_chars
            end
            set ls_index to ls_end
            if _dtp_active is yes then
                set _dtp_parse_work to _dtp_parse_work + ls_chunk_chars
            end
        end
        give back [ls_line, ls_column]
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
        if loc_pos is less than or equal to 4096 then
            // Small failure positions are cheaper to scan directly than to
            // allocate line offset tables.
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
        else
            // For large failures, stream the source in bounded chunks without
            // allocating a line-offset table or splitting the whole source.
            set loc_stream to _dtp_location_stream(loc_pos)
            set loc_line to loc_stream[0]
            set loc_column to loc_stream[1]
        end
        if loc_line is 1 and _dtp_bom_offset is greater than 0 then
            // A stripped UTF-8 BOM is still one source character, so report
            // first-line columns against the original (unstripped) offsets.
            set loc_column to loc_column + _dtp_bom_offset
        end
        give back " at line " + to_text(loc_line) + ", column " + to_text(loc_column)
    end

    to _dtp_reset_state_active(dtp_capability_auth, dtp_frame_auth)
        // Internal reset helper: only an authenticated active capability call
        // may mutate parser-global containers.
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
        set _dtp_line_starts to []
        set _dtp_bom_offset to 0
        set _dtp_cycle_work_left to DTP_MAX_CYCLE_CHECK_WORK
    end

    to _dtp_reset_state()
        // Exported legacy reset name is permanently inert: direct module calls
        // have no capability/frame pair and may not wipe state owned by an
        // active public call. Internal code uses _dtp_reset_state_active().
        give back nothing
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
        if ulb_chars is less than or equal to 1024 then
            set ulb_fast_bytes to might fail bytes.from_text(value)
            if ulb_fast_bytes is nothing then
                give back -1
            end
            set ulb_fast_total to length(ulb_fast_bytes)
            if ulb_fast_total is greater than max_bytes then
                give back -2
            end
            give back ulb_fast_total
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
                // Stop immediately once the byte ceiling is crossed. Continuing
                // to scan/validate the remaining text is unnecessary work that
                // lets oversized hostile input bypass the bounded precheck.
                give back -2
            end
            set ulb_index to ulb_index + ulb_chunk_len
        end
        give back ulb_total
    end

    to _dtp_fail(reason)
        set fail_location to _dtp_location()
        if _dtp_call_busy is yes and _dtp_call_token is not nothing then
            _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
        end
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
        if _dtp_secret_ready is not yes or not is_text(_dtp_capability_secret) then
            _dtp_capability_fail()
        end
        give back nothing
    end

    to _dtp_copy_state_value(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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

    // Internal fast variants used only by authenticated parser/serializer
    // internals after the public capability boundary has validated the call.
    // The exported names below remain fully gated against direct hostile calls.
    to _dtp_budget_check_active()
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

    to _dtp_charge_active(amount)
        if _dtp_active is not yes then
            give back nothing
        end
        set _dtp_parse_work to _dtp_parse_work + amount
        // Enforce budgets incrementally during speculative flat-array attempts
        // too: a hostile array prefix must abort as soon as it crosses a limit
        // instead of parsing to completion before the post-attempt check.
        // Keep the hot path inline to avoid an extra interpreter call per
        // charged character.
        if _dtp_parse_work is greater than DTP_MAX_PARSE_WORK then
            _dtp_fail("TOML parse work exceeds maximum supported size")
        end
        if _dtp_parse_nodes is greater than DTP_MAX_PARSE_NODES then
            _dtp_fail("TOML document node count exceeds maximum supported size")
        end
        give back nothing
    end

    to _dtp_lookup_work_check_active(work)
        if work is greater than DTP_MAX_LOOKUP_WORK then
            _dtp_fail("TOML lookup exceeds maximum supported work")
        end
        give back nothing
    end

    to _dtp_node_charge_active()
        if _dtp_active is not yes then
            give back nothing
        end
        set _dtp_parse_nodes to _dtp_parse_nodes + 1
        _dtp_budget_check_active()
        give back nothing
    end

    to _dtp_parse_budget_check(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_budget_check_active()
        give back nothing
    end

    to _dtp_parse_charge(amount, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if not is_number(amount) or not _dtp_is_finite_number(amount) or amount is less than 0 then
            _dtp_fail("invalid internal TOML state")
        end
        _dtp_charge_active(amount)
        give back nothing
    end

    to _dtp_lookup_work_check(work, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if not is_number(work) or not _dtp_is_finite_number(work) or work is less than 0 then
            _dtp_fail("invalid internal TOML state")
        end
        _dtp_lookup_work_check_active(work)
        give back nothing
    end

    to _dtp_parse_node_charge(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_node_charge_active()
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
        if length(hex_text) is greater than DTP_MAX_DIRECT_HEX_LENGTH then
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
        // integral numbers in [0, 255] are accepted. Caller-supplied limits
        // are clamped so a direct module call cannot force an unbounded scan.
        if not is_list(value) then
            give back no
        end
        if not _dtp_state_number_ok(max_length, 0, 9007199254740991) then
            give back no
        end
        set vbl_limit to max_length
        if vbl_limit is greater than DTP_MAX_AUTH_MESSAGE_BYTES then
            set vbl_limit to DTP_MAX_AUTH_MESSAGE_BYTES
        end
        if _dtp_call_busy is not yes and vbl_limit is greater than DTP_MAX_DIRECT_BYTE_LIST then
            set vbl_limit to DTP_MAX_DIRECT_BYTE_LIST
        end
        if length(value) is greater than vbl_limit then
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
        if not _dtp_valid_byte_list(key_bytes, DTP_MAX_DIRECT_HMAC_BYTES) then
            give back nothing
        end
        if is_text(message) then
            if length(message) is greater than DTP_MAX_DIRECT_HMAC_BYTES then
                give back nothing
            end
            if _dtp_utf8_len_bounded(message, DTP_MAX_DIRECT_HMAC_BYTES) is less than 0 then
                give back nothing
            end
        else if is_list(message) then
            if not _dtp_valid_byte_list(message, DTP_MAX_DIRECT_HMAC_BYTES) then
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
            if length(hm_message_bytes) is greater than DTP_MAX_DIRECT_HMAC_BYTES then
                give back nothing
            end
        end
        if not is_list(hm_message_bytes) or not _dtp_valid_byte_list(hm_message_bytes, DTP_MAX_DIRECT_HMAC_BYTES) then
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

    to _dtp_derive_hash_salts(capability)
        // Derive per-parse hash salts from the CSPRNG capability secret and a
        // fresh CSPRNG nonce. No predictable time/random state or simple seed
        // displacement is ever used for bucket placement. Direct callers
        // cannot rotate global hash salts without the module-private capability.
        if _dtp_secret_ready is not yes or not is_text(_dtp_capability_secret) or not is_text(_dtp_salt_secret) then
            _dtp_capability_fail()
        end
        if not is_text(capability) then
            _dtp_capability_fail()
        end
        if not _dtp_const_eq_text(capability, _dtp_capability_secret) then
            _dtp_capability_fail()
        end
        set dhs_nonce to nothing
        try
            set dhs_nonce to uuid.generate()
        catch problem
            set dhs_nonce to nothing
        end
        if not is_text(dhs_nonce) then
            give back no
        end
        if dhs_nonce is "" then
            give back no
        end
        set dhs_digest to nothing
        try
            set dhs_digest to hash_sha256("dtp-hash-salt-v3:" + _dtp_salt_secret + ":" + to_text(_dtp_hash_serial) + ":" + dhs_nonce)
        catch problem
            set dhs_digest to nothing
        end
        set dhs_digest_ok to no
        if is_text(dhs_digest) then
            if length(dhs_digest) is 64 then
                set dhs_digest_ok to yes
            end
        end
        if dhs_digest_ok is no then
            give back no
        end
        set dhs_bytes to _dtp_hex_to_bytes(lowercase(dhs_digest))
        set dhs_bytes_ok to no
        if is_list(dhs_bytes) then
            if length(dhs_bytes) is 32 then
                set dhs_bytes_ok to yes
            end
        end
        if dhs_bytes_ok is no then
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
        if not is_text(_dtp_capability_secret) then
            give back no
        end
        give back _dtp_const_eq_text(capability, _dtp_capability_secret)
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
        give back [_dtp_source, _dtp_copy_state_value(_dtp_chars, _dtp_capability_secret, _dtp_call_token), _dtp_pos, _dtp_total, _dtp_copy_state_value(_dtp_out_lines, _dtp_capability_secret, _dtp_call_token), _dtp_build_size, _dtp_out_size, _dtp_active, _dtp_copy_state_value(_dtp_char_sizes, _dtp_capability_secret, _dtp_call_token), _dtp_copy_state_value(_dtp_prefix_ids, _dtp_capability_secret, _dtp_call_token), _dtp_copy_state_value(_dtp_prefix_values, _dtp_capability_secret, _dtp_call_token), _dtp_prefix_serial, _dtp_copy_state_value(_dtp_source_bytes, _dtp_capability_secret, _dtp_call_token), _dtp_ascii_source, _dtp_parse_nodes, _dtp_parse_work, _dtp_bom_offset, _dtp_speculative, _dtp_copy_state_value(_dtp_key_registry, _dtp_capability_secret, _dtp_call_token), _dtp_auth_work, _dtp_copy_state_value(_dtp_bare_slots, _dtp_capability_secret, _dtp_call_token), _dtp_bare_slot_seed, _dtp_copy_state_value(_dtp_ascii_chars, _dtp_capability_secret, _dtp_call_token), _dtp_cycle_work_left]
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

    to _dtp_guard_unlink()
        // Best-effort owner-verified cleanup of the host atomic guard file.
        // Read and compare our unique lease token before unlinking; never
        // inspect a shared path for existence and never delete a lock file
        // that belongs to a race-replaced holder.
        if _dtp_guard_lock_path is "" or not is_text(_dtp_guard_lock_token) or length(_dtp_guard_lock_token) < 32 then
            if is_record(_dtp_guard_lock_token) or is_text(_dtp_guard_lock_token) then
                set _dtp_guard_lock_token to ""
            end
            give back nothing
        end
        set gu_owned to no
        try
            set gu_content to files.read(_dtp_guard_lock_path)
            if is_text(gu_content) and _dtp_const_eq_text(gu_content, _dtp_guard_lock_token) then
                set gu_owned to yes
            end
        catch problem
            set gu_owned to no
        end
        if gu_owned is yes then
            try
                files.delete(_dtp_guard_lock_path)
            catch problem
                // Best-effort cleanup; ownership is cleared by the caller.
            end
        end
        set _dtp_guard_lock_token to ""
        give back nothing
    end

    to _dtp_require_guard_capability(capability)
        // Guard lifecycle calls happen outside the per-call frame, so they
        // authenticate with a separate process-private capability that is
        // generated at module initialization and never returned or exported.
        if not is_text(capability) then
            _dtp_capability_fail()
        end
        if not is_text(_dtp_guard_capability) or length(_dtp_guard_capability) < 32 then
            _dtp_capability_fail()
        end
        if not _dtp_const_eq_text(capability, _dtp_guard_capability) then
            _dtp_capability_fail()
        end
        give back nothing
    end

    to _dtp_guard_begin(capability, label)
        // Process-wide serialization uses the host's atomic O_CREAT|O_EXCL
        // create_exclusive primitive. Only one concurrent caller can create
        // the lock path, so check-then-set races cannot admit two writers
        // into the module-global parser state. Reentrant calls fail closed
        // without touching the holder's lock. Direct callers cannot guess
        // the private guard capability and fail before touching any state.
        _dtp_require_guard_capability(capability)
        if is_number(_dtp_guard_owner) and _dtp_guard_owner > 0 then
            _dtp_busy_fail()
        end
        if _dtp_guard_lock_path is "" then
            _dtp_capability_fail()
        end
        set gb_lock_token to "dtp-lock:" + _dtp_guard_nonce + ":" + to_text(_dtp_guard_epoch + 1) + ":" + label
        set gb_acquired to no
        try
            set gb_acquired to files.create_exclusive(_dtp_guard_lock_path, gb_lock_token)
        catch problem
            set gb_acquired to no
        end
        if gb_acquired is not yes then
            _dtp_busy_fail()
        end
        set _dtp_guard_lock_token to gb_lock_token
        set _dtp_guard_epoch to _dtp_guard_epoch + 1
        set gb_token to _dtp_guard_epoch
        set gb_epoch to _dtp_guard_epoch
        set _dtp_guard_owner to gb_token
        if _dtp_guard_owner is not gb_token or _dtp_guard_epoch is not gb_epoch then
            set _dtp_guard_races to _dtp_guard_races + 1
            set _dtp_guard_epoch to _dtp_guard_epoch + 1
            if _dtp_guard_owner is gb_token then
                set _dtp_guard_owner to 0
                _dtp_guard_unlink()
            end
            _dtp_busy_fail()
        end
        give back {token: gb_token, epoch: gb_epoch, label: label}
    end

    to _dtp_guard_end(capability, lease)
        // Authenticate before inspecting or mutating lease/epoch/race state:
        // an unauthenticated caller must not be able to desynchronize or
        // release another active call's guard.
        _dtp_require_guard_capability(capability)
        set ge_valid to no
        if is_record(lease) and is_number(lease.token) and lease.token > 0 and is_number(lease.epoch) then
            set ge_valid to yes
        end
        if ge_valid is yes then
            if _dtp_guard_owner is not lease.token or _dtp_guard_epoch is not lease.epoch then
                set ge_valid to no
            end
        end
        if ge_valid is not yes then
            set _dtp_guard_races to _dtp_guard_races + 1
            set _dtp_guard_epoch to _dtp_guard_epoch + 1
            if is_record(lease) and is_number(lease.token) and lease.token > 0 then
                if _dtp_guard_owner is lease.token then
                    set _dtp_guard_owner to 0
                    _dtp_guard_unlink()
                end
            end
            _dtp_busy_fail()
        end
        set _dtp_guard_owner to 0
        _dtp_guard_unlink()
        give back nothing
    end

    to _dtp_guard_probe()
        // Read-only diagnostic for regression tests and host integration:
        // exposes only non-actionable booleans/counters, never secrets or
        // the host lock path that could be pre-created to wedge the guard.
        set gp_exists to no
        if _dtp_guard_lock_path is not "" then
            try
                set gp_exists to files.exists(_dtp_guard_lock_path)
            catch problem
                set gp_exists to no
            end
        end
        give back {
            owner: _dtp_guard_owner,
            epoch: _dtp_guard_epoch,
            races: _dtp_guard_races,
            lock_exists: gp_exists,
            busy: _dtp_call_busy,
            init_busy: _dtp_init_permit is not nothing
        }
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
        set _dtp_call_token to _dtp_capability_secret + ":" + to_text(_dtp_call_serial)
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
        if _dtp_secret_ready is not yes or not is_text(_dtp_capability_secret) then
            give back nothing
        end
        if not _dtp_const_eq_text(capability, _dtp_capability_secret) then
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
        if is_text(hs_outer) then
            if length(hs_outer) is not 64 then
                give back nothing
            end
        else
            give back nothing
        end
        give back lowercase(hs_outer)
    end

    to _dtp_mint_bootstrap_capability(permit)
        // Lazily mint the process-private bootstrap capability inside a
        // guarded public entry path. Direct module calls lack the one-shot
        // private init permit and fail closed. The minted capability is never
        // returned across the export boundary.
        if not is_text(permit) or not is_text(_dtp_init_permit) then
            _dtp_capability_fail()
        end
        if not _dtp_const_eq_text(permit, _dtp_init_permit) then
            _dtp_capability_fail()
        end
        if is_text(_dtp_bootstrap_capability) then
            if length(_dtp_bootstrap_capability) >= 32 then
                give back nothing
            end
        end
        set _dtp_bootstrap_capability to nothing
        set mbc_attempt to 0
        while mbc_attempt < 8 and not is_text(_dtp_bootstrap_capability)
            set mbc_candidate to nothing
            try
                set mbc_candidate to uuid.generate()
            catch problem
                set mbc_candidate to nothing
            end
            if is_text(mbc_candidate) then
                if length(mbc_candidate) >= 32 then
                    set _dtp_bootstrap_capability to mbc_candidate
                end
            end
            set mbc_attempt to mbc_attempt + 1
        end
        if not is_text(_dtp_bootstrap_capability) then
            _dtp_capability_fail()
        end
        give back nothing
    end

    to _dtp_ensure_runtime_ready(permit)
        // Only public API entry points call this with a one-shot random
        // private init permit stored in module state; direct calls fail
        // closed and can never force secret initialization or rotation.
        if not is_text(permit) or not is_text(_dtp_init_permit) then
            _dtp_capability_fail()
        end
        if not _dtp_const_eq_text(permit, _dtp_init_permit) then
            _dtp_capability_fail()
        end
        _dtp_mint_bootstrap_capability(permit)
        _dtp_ensure_secret(permit)
        give back nothing
    end

    to _dtp_derive_secret_component(label, root_hex)
        // Internal derivation primitive: callable only while _dtp_ensure_secret
        // owns the authenticated initialization window. Never expose as an
        // external hash oracle.
        if _dtp_secret_work_busy is not yes then
            _dtp_capability_fail()
        end
        if not is_text(_dtp_init_permit) then
            _dtp_capability_fail()
        end
        if not is_text(label) or not is_text(root_hex) then
            _dtp_capability_fail()
        end
        if length(root_hex) is not 64 then
            _dtp_capability_fail()
        end
        set dsc_digest to nothing
        try
            set dsc_digest to hash_sha256(label + root_hex)
        catch problem
            set dsc_digest to nothing
        end
        if is_text(dsc_digest) then
            if length(dsc_digest) is not 64 then
                give back nothing
            end
        else
            give back nothing
        end
        give back lowercase(dsc_digest)
    end

    to _dtp_clear_secret_state(dtp_capability_auth, dtp_frame_auth)
        // Secret teardown is only valid inside an authenticated active call
        // or while the guarded initialization routine owns the crypto window.
        if _dtp_secret_work_busy is not yes then
            _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        end
        set _dtp_internal_secret to nothing
        set _dtp_internal_secret_bytes to nothing
        set _dtp_capability_secret to nothing
        set _dtp_marker_secret to nothing
        set _dtp_salt_secret to nothing
        set _dtp_secret_ready to no
        set _dtp_secret_initialized to no
        set _dtp_builder_tag to ""
        set _dtp_builder_tag_bytes to []
        set _dtp_hmac_ipad_bytes to []
        set _dtp_hmac_opad_bytes to []
    end

    to _dtp_ensure_secret(permit)
        // Lazily derive independent domain-separated subkeys from the OS
        // CSPRNG: one for capability tokens, one for HMAC-SHA-256 MACs, one
        // for private marker names, and one for dictionary/map hash salts.
        // Only the guarded runtime-ready path supplies the one-shot private
        // init permit; direct module calls fail closed instead of forcing
        // secret initialization or rotating global state. Missing entropy
        // leaves the module unready for a later bounded retry.
        if not is_text(permit) or not is_text(_dtp_init_permit) then
            _dtp_capability_fail()
        end
        if not _dtp_const_eq_text(permit, _dtp_init_permit) then
            _dtp_capability_fail()
        end
        if not is_text(_dtp_bootstrap_capability) then
            _dtp_capability_fail()
        end
        if _dtp_secret_initialized is yes and _dtp_secret_ready is yes then
            give back nothing
        end
        // Never mark initialization complete until every derivation stage has
        // succeeded. A transient CSPRNG/hash failure leaves this false so a
        // later call retries instead of permanently bricking the module.
        set _dtp_secret_work_busy to yes
        try
        set _dtp_secret_initialized to no
        _dtp_clear_secret_state(_dtp_capability_secret, _dtp_call_token)
        set es_samples to []
        set es_attempt to 0
        while es_attempt < 8 and length(es_samples) < 3
            set es_candidate to nothing
            try
                set es_candidate to uuid.generate()
            catch problem
                set es_candidate to nothing
            end
            if is_text(es_candidate) then
                if length(es_candidate) >= 32 then
                    if not contains(es_samples, es_candidate) then
                        append("es_samples", es_candidate)
                    end
                end
            end
            set es_attempt to es_attempt + 1
        end
        if length(es_samples) is 3 then
            set es_root_candidate to nothing
            try
                set es_root_candidate to hash_sha256("dtp-v3-csprng-key:" + text.join(es_samples, "|"))
            catch problem
                set es_root_candidate to nothing
            end
            set es_root_ok to no
            if is_text(es_root_candidate) then
                if length(es_root_candidate) is 64 then
                    set es_root_ok to yes
                end
            end
            if es_root_ok is yes then
                set es_root_hex to lowercase(es_root_candidate)
                set es_mac_key to _dtp_derive_secret_component("dtp-v3-mac-key:", es_root_hex)
                set es_cap_key to _dtp_derive_secret_component("dtp-v3-capability-key:", es_root_hex)
                set es_marker_key to _dtp_derive_secret_component("dtp-v3-marker-key:", es_root_hex)
                set es_salt_key to _dtp_derive_secret_component("dtp-v3-salt-key:", es_root_hex)
                if is_text(es_mac_key) and is_text(es_cap_key) and is_text(es_marker_key) and is_text(es_salt_key) then
                    if es_mac_key is not es_cap_key and es_mac_key is not es_marker_key and es_mac_key is not es_salt_key and es_cap_key is not es_marker_key and es_cap_key is not es_salt_key and es_marker_key is not es_salt_key then
                        set es_bytes to _dtp_hex_to_bytes(es_mac_key)
                        set es_bytes_ok to no
                        if is_list(es_bytes) then
                            if length(es_bytes) is 32 then
                                set es_bytes_ok to yes
                            end
                        end
                        if es_bytes_ok is yes then
                            set _dtp_internal_secret to es_mac_key
                            set _dtp_internal_secret_bytes to es_bytes
                            set _dtp_capability_secret to es_cap_key
                            set _dtp_marker_secret to es_marker_key
                            set _dtp_salt_secret to es_salt_key
                            set _dtp_secret_ready to yes
                        end
                    end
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
            // Derive private marker names from the dedicated marker subkey
            // and initial dictionary/map hash salts from the salt subkey.
            set es_marker_digest to nothing
            try
                set es_marker_digest to hash_sha256("dtp-markers-v2:" + _dtp_marker_secret)
            catch problem
                set es_marker_digest to nothing
            end
            set es_marker_ok to no
            if is_text(es_marker_digest) then
                if length(es_marker_digest) is 64 then
                    set es_marker_ok to yes
                end
            end
            set es_stage_failed to no
            if es_marker_ok is yes then
                set _dtp_wrapper_field to "dtpw_" + text.slice(es_marker_digest, 0, 16)
                set _dtp_builder_field to "dtpb_" + text.slice(es_marker_digest, 16, 16)
                set _dtp_array_field to "dtpa_" + text.slice(es_marker_digest, 32, 16)
                set _dtp_array_tag to "a2_" + text.slice(es_marker_digest, 48, 12)
            else
                _dtp_clear_secret_state(_dtp_capability_secret, _dtp_call_token)
                set es_stage_failed to yes
            end
            if es_stage_failed is no then
                if _dtp_derive_hash_salts(_dtp_capability_secret) is not yes then
                    _dtp_clear_secret_state(_dtp_capability_secret, _dtp_call_token)
                    set es_stage_failed to yes
                end
            end
            if es_stage_failed is yes then
                set _dtp_builder_tag to ""
                set _dtp_builder_tag_bytes to []
            else
            set es_builder_mac to _dtp_hmac_secret_hex("dtp-builder:" + _dtp_builder_field, _dtp_capability_secret)
            set es_builder_mac_ok to no
            if is_text(es_builder_mac) then
                if length(es_builder_mac) is 64 then
                    set es_builder_mac_ok to yes
                end
            end
            if es_builder_mac_ok is yes then
                set es_builder_bytes to _dtp_hex_to_bytes(es_builder_mac)
                set es_builder_bytes_ok to no
                if is_list(es_builder_bytes) then
                    if length(es_builder_bytes) is 32 then
                        set es_builder_bytes_ok to yes
                    end
                end
                if es_builder_bytes_ok is yes then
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
                _dtp_clear_secret_state(_dtp_capability_secret, _dtp_call_token)
            end
            end
        end
        set es_final_ok to no
        if _dtp_secret_ready is yes then
            if is_list(_dtp_builder_tag) then
                if length(_dtp_builder_tag) is 7 then
                    set es_final_ok to yes
                end
            end
        end
        if es_final_ok is yes then
            set _dtp_secret_initialized to yes
        else
            set _dtp_secret_initialized to no
        end
        finally
            set _dtp_secret_work_busy to no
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
        // Fixed seven-chunk unroll keeps the constant-time comparison shape
        // without interpreter loop overhead on hot parser paths.
        set cbt_chunk to tag[0]
        if not is_number(cbt_chunk) then
            give back no
        end
        if not (cbt_chunk >= 0) or not (cbt_chunk < 1099511627776) then
            give back no
        end
        if cbt_chunk is not floor(cbt_chunk) then
            give back no
        end
        set cbt_expected to _dtp_builder_tag[0]
        if not is_number(cbt_expected) then
            give back no
        end
        set cbt_delta to cbt_chunk - cbt_expected
        if cbt_delta - cbt_delta is not 0 then
            give back no
        end
        set cbt_diff to cbt_diff + cbt_delta * cbt_delta
        set cbt_chunk to tag[1]
        if not is_number(cbt_chunk) then
            give back no
        end
        if not (cbt_chunk >= 0) or not (cbt_chunk < 1099511627776) then
            give back no
        end
        if cbt_chunk is not floor(cbt_chunk) then
            give back no
        end
        set cbt_expected to _dtp_builder_tag[1]
        if not is_number(cbt_expected) then
            give back no
        end
        set cbt_delta to cbt_chunk - cbt_expected
        if cbt_delta - cbt_delta is not 0 then
            give back no
        end
        set cbt_diff to cbt_diff + cbt_delta * cbt_delta
        set cbt_chunk to tag[2]
        if not is_number(cbt_chunk) then
            give back no
        end
        if not (cbt_chunk >= 0) or not (cbt_chunk < 1099511627776) then
            give back no
        end
        if cbt_chunk is not floor(cbt_chunk) then
            give back no
        end
        set cbt_expected to _dtp_builder_tag[2]
        if not is_number(cbt_expected) then
            give back no
        end
        set cbt_delta to cbt_chunk - cbt_expected
        if cbt_delta - cbt_delta is not 0 then
            give back no
        end
        set cbt_diff to cbt_diff + cbt_delta * cbt_delta
        set cbt_chunk to tag[3]
        if not is_number(cbt_chunk) then
            give back no
        end
        if not (cbt_chunk >= 0) or not (cbt_chunk < 1099511627776) then
            give back no
        end
        if cbt_chunk is not floor(cbt_chunk) then
            give back no
        end
        set cbt_expected to _dtp_builder_tag[3]
        if not is_number(cbt_expected) then
            give back no
        end
        set cbt_delta to cbt_chunk - cbt_expected
        if cbt_delta - cbt_delta is not 0 then
            give back no
        end
        set cbt_diff to cbt_diff + cbt_delta * cbt_delta
        set cbt_chunk to tag[4]
        if not is_number(cbt_chunk) then
            give back no
        end
        if not (cbt_chunk >= 0) or not (cbt_chunk < 1099511627776) then
            give back no
        end
        if cbt_chunk is not floor(cbt_chunk) then
            give back no
        end
        set cbt_expected to _dtp_builder_tag[4]
        if not is_number(cbt_expected) then
            give back no
        end
        set cbt_delta to cbt_chunk - cbt_expected
        if cbt_delta - cbt_delta is not 0 then
            give back no
        end
        set cbt_diff to cbt_diff + cbt_delta * cbt_delta
        set cbt_chunk to tag[5]
        if not is_number(cbt_chunk) then
            give back no
        end
        if not (cbt_chunk >= 0) or not (cbt_chunk < 1099511627776) then
            give back no
        end
        if cbt_chunk is not floor(cbt_chunk) then
            give back no
        end
        set cbt_expected to _dtp_builder_tag[5]
        if not is_number(cbt_expected) then
            give back no
        end
        set cbt_delta to cbt_chunk - cbt_expected
        if cbt_delta - cbt_delta is not 0 then
            give back no
        end
        set cbt_diff to cbt_diff + cbt_delta * cbt_delta
        set cbt_chunk to tag[6]
        if not is_number(cbt_chunk) then
            give back no
        end
        if not (cbt_chunk >= 0) or not (cbt_chunk < 1099511627776) then
            give back no
        end
        if cbt_chunk is not floor(cbt_chunk) then
            give back no
        end
        set cbt_expected to _dtp_builder_tag[6]
        if not is_number(cbt_expected) then
            give back no
        end
        set cbt_delta to cbt_chunk - cbt_expected
        if cbt_delta - cbt_delta is not 0 then
            give back no
        end
        set cbt_diff to cbt_diff + cbt_delta * cbt_delta
        if cbt_diff is 0 then
            give back yes
        end
        give back no
    end

    to _dtp_hash_text(key, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        // Keys are text only. Never call generic to_text on arbitrary
        // composites (type aliasing/cycle/unbounded allocation hazard), and
        // bound UTF-8 bytes before conversion.
        if not is_text(key) then
            _dtp_fail("TOML keys must be text")
        end
        if length(key) is greater than DTP_MAX_SLOT_TEXT_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        // No memoized hash cache: comparing candidate text entries was more
        // expensive than hashing for long keys.
        set ht_bytes to might fail bytes.from_text(key)
        if ht_bytes is nothing then
            _dtp_fail("text is not valid UTF-8")
        end
        set ht_byte_len to length(ht_bytes)
        if ht_byte_len is greater than DTP_MAX_SLOT_TEXT_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        _dtp_charge_active(ht_byte_len + 1)
        // Strong full-width cryptographic digest for any caller that needs a
        // hash of key text. Parser key/path identity itself uses exact
        // interned key IDs in _dtp_key_part_hash_internal, never this helper.
        set ht_digest to nothing
        try
            set ht_digest to hash_sha256(key)
        catch problem
            set ht_digest to nothing
        end
        if not is_text(ht_digest) or length(ht_digest) is not 64 then
            _dtp_fail("TOML key hash is unavailable")
        end
        give back lowercase(ht_digest)
    end

    to _dtp_map_slot(key, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_map_slot_internal(key)
    end

    to _dtp_map_slot_internal(key)
        // Maps are exact-key Redblue records. Slots require text keys without
        // coercing arbitrary composites (which would alias number 1 and text
        // "1" and could reach unbounded to_text on cyclic/huge inputs).
        if not is_text(key) then
            _dtp_fail("TOML keys must be text")
        end
        if length(key) is greater than DTP_MAX_SLOT_TEXT_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        set ms_bytes to might fail bytes.from_text(key)
        if ms_bytes is nothing then
            _dtp_fail("text is not valid UTF-8")
        end
        set ms_byte_len to length(ms_bytes)
        if ms_byte_len is greater than DTP_MAX_SLOT_TEXT_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        _dtp_charge_active(ms_byte_len + 1)
        give back {key: key}
    end

    to _dtp_map_entry_missing(entry, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if entry is nothing then
            give back yes
        end
        if entry[0] is nothing then
            give back yes
        end
        give back no
    end

    to _dtp_map_lookup_slot(map_root, slot, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_map_lookup_slot_internal(map_root, slot)
    end

    to _dtp_map_lookup_slot_internal(map_root, slot)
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

    to _dtp_map_put_slot_status(map_root, slot, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_map_put_slot_status_internal(map_root, slot, value)
    end

    to _dtp_map_put_slot_status_internal(map_root, slot, value)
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
            _dtp_charge_active(length(mps_names) + 1)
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
        _dtp_charge_active(length(mps_names) + 1)
        append("mps_names", mps_key)
        set mps_vals to map_root.vals
        append("mps_vals", value)
        give back [mps_found, {names: mps_names, vals: mps_vals, core: collections.namedtuple(mps_names, mps_vals)}]
    end

    to _dtp_map_add_slot_status(map_root, slot, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_map_add_slot_status_internal(map_root, slot, value)
    end

    to _dtp_map_add_slot_status_internal(map_root, slot, value)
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
        _dtp_charge_active(length(mas_names) + 1)
        append("mas_names", mas_key)
        set mas_vals to map_root.vals
        append("mas_vals", value)
        give back [no, {names: mas_names, vals: mas_vals, core: collections.namedtuple(mas_names, mas_vals)}]
    end

    to _dtp_map_put_slot(map_root, slot, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set mps_result to _dtp_map_put_slot_status(map_root, slot, value, _dtp_capability_secret, _dtp_call_token)
        give back mps_result[1]
    end

    to _dtp_map_lookup(map_root, key, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_map_lookup_internal(map_root, key)
    end

    to _dtp_map_lookup_internal(map_root, key)
        if map_root is nothing then
            give back nothing
        end
        give back _dtp_map_lookup_slot_internal(map_root, _dtp_map_slot_internal(key))
    end

    to _dtp_map_put(map_root, key, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set mp_slot to _dtp_map_slot(key, _dtp_capability_secret, _dtp_call_token)
        set mp_result to _dtp_map_put_slot_status(map_root, mp_slot, value, _dtp_capability_secret, _dtp_call_token)
        if _dtp_active is yes and mp_result[0] is no then
            _dtp_node_charge_active()
        end
        give back mp_result[1]
    end

    // Builder membership cells are immutable records. Redblue closures whose
    // bodies mutate captured variables share that captured state across all
    // instances of the closure literal, so mutable per-key cells cannot be
    // represented as closures. Each map snapshot carries its own generation
    // counter and cell records, giving exact per-key logical scan-distance
    // charging with value semantics and no aliasing between map snapshots.
    to _dtp_builder_map_build_internal(names, vals, gen)
        give back {names: names, vals: vals, core: collections.namedtuple(names, vals), gen: gen}
    end

    to _dtp_builder_map_cell_internal(map_root, key)
        if map_root is nothing then
            give back nothing
        end
        set bmc_cell to nothing
        try
            set bmc_cell to collections.field(map_root.core, key)
        catch problem
            give back nothing
        end
        give back bmc_cell
    end

    to _dtp_builder_map_gen_internal(map_root)
        if map_root is nothing then
            give back 0
        end
        give back map_root.gen
    end

    to _dtp_builder_map_insert_internal(map_root, key, value, slot)
        // Insert a new builder key and return [new_map, cell]. Caller has
        // already verified the key is absent.
        set bmi_gen to 1
        set bmi_names to [key]
        set bmi_vals to []
        if map_root is not nothing then
            set bmi_gen to map_root.gen + 1
            set bmi_names to map_root.names
            set bmi_vals to map_root.vals
            _dtp_charge_active(length(bmi_names) + 1)
            append("bmi_names", key)
        end
        set bmi_cell to {value: value, slot: slot, gen: bmi_gen}
        append("bmi_vals", bmi_cell)
        give back [_dtp_builder_map_build_internal(bmi_names, bmi_vals, bmi_gen), bmi_cell]
    end

    to _dtp_builder_map_update_internal(map_root, key, value, slot)
        // Replace an existing cell with a fresh immutable cell and return
        // [new_map, cell]. Existing map snapshots are never mutated.
        set bmu_gen to map_root.gen + 1
        set bmu_cell to {value: value, slot: slot, gen: bmu_gen}
        set bmu_vals to []
        set bmu_index to 0
        _dtp_charge_active(length(map_root.names) + 1)
        while bmu_index is less than length(map_root.names)
            if map_root.names[bmu_index] is key then
                append("bmu_vals", bmu_cell)
            else
                append("bmu_vals", map_root.vals[bmu_index])
            end
            set bmu_index to bmu_index + 1
        end
        give back [_dtp_builder_map_build_internal(map_root.names, bmu_vals, bmu_gen), bmu_cell]
    end

    to _dtp_require_parse_phase()
        if _dtp_active is not yes then
            _dtp_fail("internal parser capability is unavailable")
        end
        give back nothing
    end

    to _dtp_new_builder(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        _dtp_node_charge_active()
        give back collections.namedtuple([_dtp_builder_field, "head", "map"], [_dtp_builder_tag, nothing, nothing])
    end

    to _dtp_array_node_valid(node)
        if not is_record(node) then
            give back no
        end
        set anv_keys to keys(node)
        if length(anv_keys) is not 2 then
            give back no
        end
        if not contains(anv_keys, "value") or not contains(anv_keys, "prev") then
            give back no
        end
        give back yes
    end

    to _dtp_array_builder_shape_valid(value)
        if not is_record(value) then
            give back no
        end
        if _dtp_array_tag is "" then
            give back no
        end
        set absv_keys to keys(value)
        if length(absv_keys) is not 3 then
            give back no
        end
        if not contains(absv_keys, _dtp_array_field) or not contains(absv_keys, "tail") or not contains(absv_keys, "count") then
            give back no
        end
        set absv_tag to nothing
        set absv_tail to nothing
        set absv_count to nothing
        try
            set absv_tag to collections.field(value, _dtp_array_field)
            set absv_tail to collections.field(value, "tail")
            set absv_count to collections.field(value, "count")
        catch problem
            give back no
        end
        if not is_text(absv_tag) or absv_tag is not _dtp_array_tag then
            give back no
        end
        if not _dtp_is_index(absv_count) or absv_count is greater than DTP_MAX_TRAVERSAL_NODES then
            give back no
        end
        if absv_count is 0 then
            if absv_tail is not nothing then
                give back no
            end
        else
            if not _dtp_array_node_valid(absv_tail) then
                give back no
            end
        end
        give back yes
    end

    to _dtp_is_array_builder(value)
        give back _dtp_array_builder_shape_valid(value)
    end

    to _dtp_new_array_builder(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        if _dtp_array_tag is "" then
            _dtp_fail("invalid internal TOML array")
        end
        give back collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, nothing, 0])
    end

    to _dtp_array_builder_count(array, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        if not _dtp_array_builder_shape_valid(array) then
            _dtp_capability_fail()
        end
        give back collections.field(array, "count")
    end

    to _dtp_array_builder_last(array, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        if not _dtp_array_builder_shape_valid(array) then
            _dtp_capability_fail()
        end
        set abl_count to collections.field(array, "count")
        if abl_count is less than 1 then
            _dtp_fail("an array table parent must be a table")
        end
        set abl_tail to collections.field(array, "tail")
        if not _dtp_array_node_valid(abl_tail) then
            _dtp_fail("invalid internal TOML array")
        end
        give back collections.field(abl_tail, "value")
    end

    to _dtp_array_builder_append(array, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        if not _dtp_array_builder_shape_valid(array) then
            _dtp_capability_fail()
        end
        set aba_count to collections.field(array, "count")
        if aba_count is greater than or equal to DTP_MAX_TRAVERSAL_NODES then
            _dtp_fail("TOML document node count exceeds maximum supported size")
        end
        _dtp_node_charge_active()
        set aba_old_tail to collections.field(array, "tail")
        if aba_count is 0 and aba_old_tail is not nothing then
            _dtp_fail("invalid internal TOML array")
        end
        if aba_count is greater than 0 and not _dtp_array_node_valid(aba_old_tail) then
            _dtp_fail("invalid internal TOML array")
        end
        set aba_tail to {value: value, prev: aba_old_tail}
        set aba_count to aba_count + 1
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
        if not contains(bv_keys, _dtp_builder_field) then
            give back no
        end
        if not contains(bv_keys, "head") then
            give back no
        end
        if not contains(bv_keys, "map") then
            give back no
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
    to _dtp_has_builder_marker_internal(value)
        if not is_record(value) then
            give back no
        end
        try
            collections.field(value, _dtp_builder_field)
            give back yes
        catch problem
            give back no
        end
    end

    to _dtp_has_array_marker_internal(value)
        if not is_record(value) then
            give back no
        end
        try
            collections.field(value, _dtp_array_field)
            give back yes
        catch problem
            give back no
        end
    end

    to _dtp_has_wrapper_marker_internal(value)
        if not is_record(value) then
            give back no
        end
        try
            collections.field(value, _dtp_wrapper_field)
            give back yes
        catch problem
            give back no
        end
    end

    to _dtp_builder_node_valid(node)
        if not is_record(node) then
            give back no
        end
        set bnvk_keys to keys(node)
        if length(bnvk_keys) is not 5 then
            give back no
        end
        for each bnvk_required in ["key", "value", "slot", "update", "next"]
            if not contains(bnvk_keys, bnvk_required) then
                give back no
            end
        end
        try
            if not is_text(collections.field(node, "key")) then
                give back no
            end
            if type_of(collections.field(node, "update")) is not "yes/no" then
                give back no
            end
        catch problem
            give back no
        end
        give back yes
    end

    to _dtp_builder_head(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_builder_head_internal(value)
    end

    to _dtp_builder_head_internal(value)
        give back collections.field(value, "head")
    end

    to _dtp_builder_map(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_builder_map_internal(value)
    end

    to _dtp_builder_map_internal(value)
        give back collections.field(value, "map")
    end

    to _dtp_builder_with(value, head, map_root, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        give back _dtp_builder_with_internal(value, head, map_root)
    end

    to _dtp_builder_with_internal(value, head, map_root)
        give back collections.namedtuple([_dtp_builder_field, "head", "map"], [_dtp_builder_tag, head, map_root])
    end

    to _dtp_builder_names(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if not _dtp_builder_shape_valid(value) then
            _dtp_capability_fail()
        end
        set bn_reversed to []
        set bn_node to collections.field(value, "head")
        set bn_steps to 0
        while bn_node is not nothing
            set bn_steps to bn_steps + 1
            if bn_steps is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            if not _dtp_builder_node_valid(bn_node) then
                _dtp_fail("invalid internal TOML builder")
            end
            append("bn_reversed", collections.field(bn_node, "key"))
            set bn_node to collections.field(bn_node, "next")
        end
        set bn_names to []
        set bn_index to length(bn_reversed) - 1
        while bn_index is greater than or equal to 0
            append("bn_names", bn_reversed[bn_index])
            set bn_index to bn_index - 1
        end
        give back bn_names
    end

    to _dtp_builder_names_values(value, dtp_capability_auth, dtp_frame_auth)
        // Traverse the linked-order head once. Overwrites append an update
        // marker at the head instead of rebuilding the list; the original
        // insertion position is preserved and the latest value wins.
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if not _dtp_builder_shape_valid(value) then
            _dtp_capability_fail()
        end
        set bnv_reversed to []
        set bnv_node to collections.field(value, "head")
        set bnv_has_update to no
        set bnv_steps to 0
        while bnv_node is not nothing
            set bnv_steps to bnv_steps + 1
            if bnv_steps is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            if not _dtp_builder_node_valid(bnv_node) then
                _dtp_fail("invalid internal TOML builder")
            end
            append("bnv_reversed", bnv_node)
            if collections.field(bnv_node, "update") is yes then
                set bnv_has_update to yes
            end
            set bnv_node to collections.field(bnv_node, "next")
        end
        set bnv_updates to nothing
        if bnv_has_update is yes then
            set bnv_updates to collections.defaultdict(nothing)
            set bnv_index to length(bnv_reversed) - 1
            while bnv_index is greater than or equal to 0
                set bnv_node to bnv_reversed[bnv_index]
                if collections.field(bnv_node, "update") is yes then
                    set bnv_updates to collections.put(bnv_updates, collections.field(bnv_node, "slot"), collections.field(bnv_node, "value"))
                end
                set bnv_index to bnv_index - 1
            end
        end
        set bnv_names to []
        set bnv_values to []
        set bnv_index to length(bnv_reversed) - 1
        while bnv_index is greater than or equal to 0
            set bnv_node to bnv_reversed[bnv_index]
            if collections.field(bnv_node, "update") is no then
                append("bnv_names", collections.field(bnv_node, "key"))
                if bnv_updates is nothing then
                    append("bnv_values", collections.field(bnv_node, "value"))
                else
                    set bnv_updated to collections.get(bnv_updates, collections.field(bnv_node, "slot"))
                    if bnv_updated is nothing or bnv_updated.value is nothing then
                        append("bnv_values", collections.field(bnv_node, "value"))
                    else
                        append("bnv_values", bnv_updated.value)
                    end
                end
            end
            set bnv_index to bnv_index - 1
        end
        give back [bnv_names, bnv_values]
    end

    to _dtp_builder_names_values_trusted(value)
        // Internal-only traversal for builders whose tag and shape were
        // already authenticated by _dtp_is_builder in the calling parser.
        set bnvt_reversed to []
        set bnvt_node to collections.field(value, "head")
        set bnvt_has_update to no
        set bnvt_steps to 0
        while bnvt_node is not nothing
            set bnvt_steps to bnvt_steps + 1
            if bnvt_steps is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            append("bnvt_reversed", bnvt_node)
            if collections.field(bnvt_node, "update") is yes then
                set bnvt_has_update to yes
            end
            set bnvt_node to collections.field(bnvt_node, "next")
        end
        set bnvt_updates to nothing
        if bnvt_has_update is yes then
            set bnvt_updates to collections.defaultdict(nothing)
            set bnvt_index to length(bnvt_reversed) - 1
            while bnvt_index is greater than or equal to 0
                set bnvt_node to bnvt_reversed[bnvt_index]
                if collections.field(bnvt_node, "update") is yes then
                    set bnvt_updates to collections.put(bnvt_updates, collections.field(bnvt_node, "slot"), collections.field(bnvt_node, "value"))
                end
                set bnvt_index to bnvt_index - 1
            end
        end
        set bnvt_names to []
        set bnvt_values to []
        set bnvt_index to length(bnvt_reversed) - 1
        while bnvt_index is greater than or equal to 0
            set bnvt_node to bnvt_reversed[bnvt_index]
            if collections.field(bnvt_node, "update") is no then
                append("bnvt_names", collections.field(bnvt_node, "key"))
                if bnvt_updates is nothing then
                    append("bnvt_values", collections.field(bnvt_node, "value"))
                else
                    set bnvt_updated to collections.get(bnvt_updates, collections.field(bnvt_node, "slot"))
                    if bnvt_updated is nothing or bnvt_updated.value is nothing then
                        append("bnvt_values", collections.field(bnvt_node, "value"))
                    else
                        append("bnvt_values", bnvt_updated.value)
                    end
                end
            end
            set bnvt_index to bnvt_index - 1
        end
        give back [bnvt_names, bnvt_values]
    end

    to _dtp_builder_values(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set bv_pair to _dtp_builder_names_values(value, _dtp_capability_secret, _dtp_call_token)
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
        // Leading zeros are single-byte ASCII, so scanning the UTF-8 bytes
        // and converting the first nonzero byte offset back to a character
        // index is exactly equivalent to scanning characters one slice at a
        // time, while avoiding O(n) per-character slice allocations on very
        // long zero-prefixed raw spellings.
        set slz_bytes to might fail bytes.from_text(value)
        if slz_bytes is nothing then
            give back value
        end
        set slz_limit to length(slz_bytes)
        if slz_limit is not slz_length then
            give back value
        end
        set slz_index to 0
        while slz_index is less than slz_limit - 1 and slz_bytes[slz_index] is 48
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
        if _dtp_secret_ready is not yes or not is_text(_dtp_capability_secret) then
            _dtp_fail("invalid internal wrapper capability")
        end
        if not _dtp_const_eq_text(capability, _dtp_capability_secret) then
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
        if is_text(wd_mac) then
            if length(wd_mac) is not 64 then
                give back nothing
            end
        else
            give back nothing
        end
        give back lowercase(wd_mac)
    end

    to _dtp_wrapper_register(kind, value, raw)
        _dtp_require_parse_phase()
        set wr_digest to _dtp_wrapper_digest(kind, value, raw, _dtp_capability_secret)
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
        set iw_digest to _dtp_wrapper_digest(iw_kind, iw_value, iw_raw, _dtp_capability_secret)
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
            if not is_text(rrk_key) then
                _dtp_fail("TOML keys must be text")
            end
            set rrk_len to length(rrk_key)
            if rrk_len is greater than DTP_MAX_KEY_LENGTH then
                _dtp_fail("TOML key exceeds maximum supported length")
            end
            // Every code point encodes to at most 4 UTF-8 bytes, so short
            // keys are already within the byte cap without allocating a full
            // byte view on every lookup. Longer keys take the exact check.
            if rrk_len is greater than 256 then
                set rrk_bytes to might fail bytes.from_text(rrk_key)
                if rrk_bytes is nothing then
                    _dtp_fail("TOML key is not valid UTF-8")
                end
                if length(rrk_bytes) is greater than DTP_MAX_KEY_LENGTH then
                    _dtp_fail("TOML key exceeds maximum supported length")
                end
            end
            if rrk_key is _dtp_builder_field then
                _dtp_fail("invalid internal TOML builder")
            else if rrk_key is _dtp_wrapper_field then
                _dtp_fail("invalid internal TOML wrapper")
            else if rrk_key is _dtp_array_field then
                _dtp_fail("invalid internal TOML array")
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
            give back _dtp_map_lookup(_dtp_builder_map(record, _dtp_capability_secret, _dtp_call_token), key, _dtp_capability_secret, _dtp_call_token) is not nothing
        end
        give back _dtp_has_direct_field(record, key)
    end

    to _dtp_field(record, key)
        if _dtp_is_builder(record) then
            set df_map to _dtp_builder_map(record, _dtp_capability_secret, _dtp_call_token)
            set df_cell to _dtp_builder_map_cell_internal(df_map, key)
            if df_cell is not nothing then
                // Charge the exact logical linked-head scan distance in one
                // step so wide lookups keep accounting without O(N) walks.
                _dtp_charge_active((_dtp_builder_map_gen_internal(df_map) - df_cell.gen) + 1)
                give back df_cell.value
            end
            _dtp_charge_active(_dtp_builder_map_gen_internal(df_map))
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

    to _dtp_composite_equal_bounded(left, right, limit, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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

    to _dtp_snapshot_nested_valid(value, node_limit, byte_limit, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
                        set snv_eq_result to _dtp_composite_equal_bounded(snv_core_value, snv_val_value, snv_eq_limit, _dtp_capability_secret, _dtp_call_token)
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

    to _dtp_snapshot_shape_valid(snapshot, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
                set ssv_nested_result to _dtp_snapshot_nested_valid(snapshot[ssv_nested_index], ssv_remaining_nodes, ssv_remaining_bytes, _dtp_capability_secret, _dtp_call_token)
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
        if not _dtp_snapshot_shape_valid(snapshot, _dtp_capability_secret, _dtp_call_token) then
            _dtp_capability_fail()
        end
        // Validate the complete shape before assigning any global field so a
        // malformed snapshot can never partially corrupt parser state.
        set rs_old_source to _dtp_source
        set _dtp_source to snapshot[0]
        set _dtp_chars to _dtp_copy_state_value(snapshot[1], _dtp_capability_secret, _dtp_call_token)
        set _dtp_pos to snapshot[2]
        set _dtp_total to snapshot[3]
        set _dtp_out_lines to _dtp_copy_state_value(snapshot[4], _dtp_capability_secret, _dtp_call_token)
        set _dtp_build_size to snapshot[5]
        set _dtp_out_size to snapshot[6]
        set _dtp_active to snapshot[7]
        set _dtp_char_sizes to _dtp_copy_state_value(snapshot[8], _dtp_capability_secret, _dtp_call_token)
        set _dtp_prefix_ids to _dtp_copy_state_value(snapshot[9], _dtp_capability_secret, _dtp_call_token)
        set _dtp_prefix_values to _dtp_copy_state_value(snapshot[10], _dtp_capability_secret, _dtp_call_token)
        set _dtp_prefix_serial to snapshot[11]
        set _dtp_source_bytes to _dtp_copy_state_value(snapshot[12], _dtp_capability_secret, _dtp_call_token)
        set _dtp_ascii_source to snapshot[13]
        set _dtp_parse_nodes to snapshot[14]
        set _dtp_parse_work to snapshot[15]
        set _dtp_bom_offset to snapshot[16]
        set _dtp_speculative to snapshot[17]
        set _dtp_key_registry to _dtp_copy_state_value(snapshot[18], _dtp_capability_secret, _dtp_call_token)
        set _dtp_auth_work to snapshot[19]
        set _dtp_bare_slots to _dtp_copy_state_value(snapshot[20], _dtp_capability_secret, _dtp_call_token)
        set _dtp_bare_slot_seed to snapshot[21]
        set _dtp_ascii_chars to _dtp_copy_state_value(snapshot[22], _dtp_capability_secret, _dtp_call_token)
        set _dtp_cycle_work_left to snapshot[23]
        if rs_old_source is not snapshot[0] then
            set _dtp_line_starts to []
        end
        give back nothing
    end

    to _dtp_composite_weight_bounded(value, limit, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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

    to _dtp_tree_weight_mirror(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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

    to _dtp_cycle_check_weighted(ancestors, value, value_weight, limit, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
                    set ccw_ancestor_weight to _dtp_composite_weight_bounded(ccw_ancestor, ccw_remaining, _dtp_capability_secret, _dtp_call_token)
                    if ccw_ancestor_weight is less than 0 then
                        give back [no, ccw_used, yes]
                    end
                    set ccw_remaining to ccw_remaining - ccw_ancestor_weight
                    set ccw_used to ccw_used + ccw_ancestor_weight
                    if ccw_ancestor_weight is value_weight then
                        if ccw_remaining is less than 1 then
                            give back [no, ccw_used, yes]
                        end
                        set ccw_result to _dtp_composite_equal_bounded(ccw_ancestor, value, ccw_remaining, _dtp_capability_secret, _dtp_call_token)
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
                    set ccw_ancestor_weight to _dtp_composite_weight_bounded(ccw_ancestor, ccw_remaining, _dtp_capability_secret, _dtp_call_token)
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
                    set ccw_result to _dtp_composite_equal_bounded(ccw_ancestor, value, ccw_remaining, _dtp_capability_secret, _dtp_call_token)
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

    to _dtp_cycle_check_and_weight(ancestors, value, limit, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        // Returns [found, used, weight, exhausted] when computing weight on
        // demand for direct helper callers.
        if limit is less than 1 then
            give back [no, 0, 0, yes]
        end
        set ccw_value_weight to 0
        set ccw_pre_used to 0
        if is_record(value) or is_list(value) then
            set ccw_value_weight to _dtp_composite_weight_bounded(value, limit, _dtp_capability_secret, _dtp_call_token)
            if ccw_value_weight is less than 0 then
                give back [no, limit, 0, yes]
            end
            set ccw_pre_used to ccw_value_weight
        end
        if ancestors is nothing then
            give back [no, ccw_pre_used, ccw_value_weight, no]
        end
        set ccw_remaining to limit - ccw_pre_used
        set ccw_weighted to _dtp_cycle_check_weighted(ancestors, value, ccw_value_weight, ccw_remaining, _dtp_capability_secret, _dtp_call_token)
        set ccw_total_used to ccw_pre_used + ccw_weighted[1]
        if ccw_weighted[0] is yes then
            give back [yes, ccw_total_used, ccw_value_weight, no]
        end
        if ccw_weighted[2] is yes then
            give back [no, ccw_total_used, ccw_value_weight, yes]
        end
        give back [no, ccw_total_used, ccw_value_weight, no]
    end

    to _dtp_value_in_ancestors_bounded(ancestors, value, limit, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        // Returns [found, used]. Kept for direct internal callers/tests.
        if ancestors is nothing then
            if is_record(value) or is_list(value) then
                set vab_weight to _dtp_composite_weight_bounded(value, limit, _dtp_capability_secret, _dtp_call_token)
                if vab_weight is less than 0 then
                    give back [no, limit]
                end
                give back [no, vab_weight]
            end
            give back [no, 0]
        end
        set vab_result to _dtp_cycle_check_and_weight(ancestors, value, limit, _dtp_capability_secret, _dtp_call_token)
        give back [vab_result[0], vab_result[1]]
    end

    to _dtp_value_in_ancestors(ancestors, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if ancestors is nothing then
            give back no
        end
        set va_result to _dtp_cycle_check_and_weight(ancestors, value, DTP_MAX_CYCLE_CHECK_WORK, _dtp_capability_secret, _dtp_call_token)
        if va_result[0] is yes then
            give back yes
        end
        if va_result[3] is yes then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        give back no
    end

    to _dtp_cycle_budget_reset(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if _dtp_cycle_budget_active is yes then
            set _dtp_cycle_work_left to DTP_MAX_CYCLE_CHECK_WORK
        end
        give back nothing
    end

    to _dtp_cycle_check_traversal_weighted(ancestors, value, weight, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        // Returns [found_cycle, weight] using an O(1) precomputed weight and
        // fails closed if the shared cycle-check budget cannot finish.
        if _dtp_cycle_budget_active is yes then
            if _dtp_cycle_work_left is less than 1 then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set cctw_result to _dtp_cycle_check_weighted(ancestors, value, weight, _dtp_cycle_work_left, _dtp_capability_secret, _dtp_call_token)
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
        set cctw_local to _dtp_cycle_check_weighted(ancestors, value, weight, DTP_MAX_CYCLE_CHECK_WORK, _dtp_capability_secret, _dtp_call_token)
        if cctw_local[0] is yes then
            give back [yes, weight]
        end
        if cctw_local[2] is yes then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        give back [no, weight]
    end

    to _dtp_cycle_check_traversal(ancestors, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        // Direct helper compatibility: computes weight and returns [found, weight].
        if _dtp_cycle_budget_active is yes then
            if _dtp_cycle_work_left is less than 1 then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            set cct_result to _dtp_cycle_check_and_weight(ancestors, value, _dtp_cycle_work_left, _dtp_capability_secret, _dtp_call_token)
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
        set cct_local to _dtp_cycle_check_and_weight(ancestors, value, DTP_MAX_CYCLE_CHECK_WORK, _dtp_capability_secret, _dtp_call_token)
        if cct_local[0] is yes then
            give back [yes, cct_local[2]]
        end
        if cct_local[3] is yes then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        give back [no, cct_local[2]]
    end

    to _dtp_value_in_ancestors_traversal(ancestors, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set vat_result to _dtp_cycle_check_traversal(ancestors, value, _dtp_capability_secret, _dtp_call_token)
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
        set ad_bytes to might fail bytes.from_text(value)
        if ad_bytes is nothing or length(ad_bytes) is not length(value) then
            give back no
        end
        set ad_index to 0
        set ad_len to length(ad_bytes)
        while ad_index is less than ad_len
            set ad_byte to ad_bytes[ad_index]
            if ad_byte is less than 48 or ad_byte is greater than 57 then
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

    to _dtp_valid_integer_raw(raw)
        if not is_text(raw) or raw is "" then
            give back no
        end
        if length(raw) is greater than DTP_MAX_INTEGER_RAW_LENGTH then
            give back no
        end
        if not _dtp_valid_underscores(raw) then
            give back no
        end
        set ir_text to text.replace(raw, "_", "")
        set ir_signed to no
        if starts_with(ir_text, "+") then
            set ir_signed to yes
            set ir_text to text.slice(ir_text, 1, length(ir_text) - 1)
        else if starts_with(ir_text, "-") then
            set ir_signed to yes
            set ir_text to text.slice(ir_text, 1, length(ir_text) - 1)
        end
        if ir_text is "" then
            give back no
        end
        if starts_with(ir_text, "0x") then
            if ir_signed then
                give back no
            end
            give back _dtp_digits_in_base(text.slice(ir_text, 2, length(ir_text) - 2), 16)
        end
        if starts_with(ir_text, "0o") then
            if ir_signed then
                give back no
            end
            give back _dtp_digits_in_base(text.slice(ir_text, 2, length(ir_text) - 2), 8)
        end
        if starts_with(ir_text, "0b") then
            if ir_signed then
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

    to _dtp_exact_integer(raw)
        if not is_text(raw) then
            _dtp_fail("invalid internal integer value")
        end
        if _dtp_byte_len(raw) is greater than DTP_MAX_INTEGER_RAW_LENGTH then
            _dtp_fail("invalid internal integer value")
        end
        // Enforce the same TOML spelling rules as parser and public typed
        // validation before normalizing anything. Direct callers must not be
        // able to smuggle uppercase base prefixes, invalid underscores, or
        // leading zeros past the public path.
        if not _dtp_valid_integer_raw(raw) then
            _dtp_fail("invalid internal integer value")
        end
        give back _dtp_exact_integer_validated(raw)
    end

    to _dtp_exact_integer_validated(raw)
        set ei_text to text.replace(raw, "_", "")
        set ei_negative to no
        if starts_with(ei_text, "+") then
            set ei_text to text.slice(ei_text, 1, length(ei_text) - 1)
        else if starts_with(ei_text, "-") then
            set ei_negative to yes
            set ei_text to text.slice(ei_text, 1, length(ei_text) - 1)
        end
        set ei_based to no
        set ei_base to 10
        set ei_digits to ei_text
        if starts_with(ei_text, "0x") then
            set ei_based to yes
            set ei_base to 16
            set ei_digits to text.slice(ei_text, 2, length(ei_text) - 2)
        else if starts_with(ei_text, "0o") then
            set ei_based to yes
            set ei_base to 8
            set ei_digits to text.slice(ei_text, 2, length(ei_text) - 2)
        else if starts_with(ei_text, "0b") then
            set ei_based to yes
            set ei_base to 2
            set ei_digits to text.slice(ei_text, 2, length(ei_text) - 2)
        end
        if ei_based is no then
            set ei_digits to _dtp_strip_leading_zeros(ei_text)
            // decimal is 128-bit (~39 decimal digits). Reject longer
            // spellings before conversion and wrap the constructor so an
            // unrepresentable value fails through _dtp_fail (with state
            // reset/cleanup) rather than leaking a raw host exception.
            if ei_digits is "" or length(ei_digits) is greater than 39 then
                _dtp_fail("invalid internal integer value")
            end
            set ei_sign to ""
            if ei_negative is yes then
                set ei_sign to "-"
            end
            set ei_dec to might fail decimal.from_text(ei_sign + ei_digits)
            if ei_dec is nothing then
                _dtp_fail("invalid internal integer value")
            end
            give back ei_dec
        end
        if ei_negative is yes then
            _dtp_fail("invalid internal integer value")
        end
        set ei_digits to lowercase(_dtp_strip_leading_zeros(ei_digits))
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

    to _dtp_record_set(record, key, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_reject_reserved_key(key)
        if _dtp_is_builder(record) then
            // The map backs O(1) presence and latest-value lookup via cells;
            // the linked list preserves insertion order for finalization.
            set rs_head to _dtp_builder_head(record, _dtp_capability_secret, _dtp_call_token)
            set rs_map to _dtp_builder_map(record, _dtp_capability_secret, _dtp_call_token)
            set rs_slot to _dtp_map_slot(key, _dtp_capability_secret, _dtp_call_token)
            set rs_cell to _dtp_builder_map_cell_internal(rs_map, key)
            if rs_cell is nothing then
                _dtp_node_charge_active()
                set rs_ins to _dtp_builder_map_insert_internal(rs_map, key, value, rs_slot)
                set rs_map to rs_ins[0]
                set rs_head to {key: key, value: value, slot: rs_slot, update: no, next: rs_head}
            else
                set rs_ins to _dtp_builder_map_update_internal(rs_map, key, value, rs_slot)
                set rs_map to rs_ins[0]
                set rs_head to {key: key, value: value, slot: rs_slot, update: yes, next: rs_head}
            end
            give back _dtp_builder_with(record, rs_head, rs_map, _dtp_capability_secret, _dtp_call_token)
        end
        if not is_record(record) then
            set record to _dtp_empty_record()
        end
        set rs_names to keys(record)
        set rs_values to []
        set rs_found to no
        _dtp_charge_active(length(rs_names) + 1)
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

    to _dtp_builder_put_new_fast_internal(builder, key, value)
        // Fast path for an ASCII key already validated by the parser's
        // scalar assignment fast scanner. Preserves duplicate detection,
        // node/work charging, and builder/map shapes.
        _dtp_reject_reserved_key(key)
        set bpf_map to _dtp_builder_map_internal(builder)
        set bpf_found to no
        if bpf_map is not nothing then
            try
                set bpf_old to collections.field(bpf_map.core, key)
                if bpf_old is not nothing then
                    set bpf_found to yes
                end
            catch problem
                set bpf_found to no
            end
        end
        if bpf_found is yes then
            _dtp_fail("duplicate TOML key")
        end
        _dtp_charge_active(length(key) + 1)
        _dtp_node_charge_active()
        set bpf_slot to {key: key}
        set bpf_ins to _dtp_builder_map_insert_internal(bpf_map, key, value, bpf_slot)
        set bpf_new_map to bpf_ins[0]
        set bpf_head to {key: key, value: value, slot: bpf_slot, update: no, next: _dtp_builder_head_internal(builder)}
        give back _dtp_builder_with_internal(builder, bpf_head, bpf_new_map)
    end

    to _dtp_add_unique_fast_internal(items, value)
        _dtp_charge_active(length(value) + 1)
        set auf_found to no
        if items is not nothing then
            try
                set auf_old to collections.field(items.core, value)
                if auf_old is not nothing then
                    set auf_found to yes
                end
            catch problem
                set auf_found to no
            end
        end
        if auf_found is yes then
            give back items
        end
        _dtp_node_charge_active()
        set auf_vals to [yes]
        if items is nothing then
            set auf_names to [value]
            give back {names: auf_names, vals: auf_vals, core: collections.namedtuple(auf_names, auf_vals)}
        end
        set auf_names to items.names
        _dtp_charge_active(length(auf_names) + 1)
        append("auf_names", value)
        set auf_vals to items.vals
        append("auf_vals", yes)
        give back {names: auf_names, vals: auf_vals, core: collections.namedtuple(auf_names, auf_vals)}
    end

    to _dtp_key_part_hash_fast_internal(key)
        // Fast exact key interning for an ASCII key already bounded by the
        // parser's bare-key scanner. Charges the same work as the validated
        // path so hostile documents still hit work budgets.
        _dtp_charge_active((length(key) + 1) * 3)
        set khf_entry to nothing
        if _dtp_key_registry is not nothing then
            try
                set khf_old to collections.field(_dtp_key_registry.core, key)
                if khf_old is not nothing then
                    set khf_entry to khf_old
                end
            catch problem
                set khf_entry to nothing
            end
        end
        if khf_entry is not nothing then
            give back "e" + to_text(khf_entry)
        end
        set khf_id to 0
        if _dtp_key_registry is not nothing then
            set khf_id to length(_dtp_key_registry.names)
        end
        if _dtp_key_registry is nothing then
            set khf_names to [key]
            set khf_vals to [khf_id]
            set _dtp_key_registry to {names: khf_names, vals: khf_vals, core: collections.namedtuple(khf_names, khf_vals)}
        else
            set khf_names to _dtp_key_registry.names
            _dtp_charge_active(length(khf_names) + 1)
            append("khf_names", key)
            set khf_vals to _dtp_key_registry.vals
            append("khf_vals", khf_id)
            set _dtp_key_registry to {names: khf_names, vals: khf_vals, core: collections.namedtuple(khf_names, khf_vals)}
        end
        give back "e" + to_text(khf_id)
    end

    to _dtp_prefix_child_fast_internal(parent_id, marker, part)
        // Fast prefix child intern for internally generated ASCII ids.
        _dtp_charge_active(1)
        set pcf_child_key to parent_id + "|" + marker + "|" + part
        _dtp_charge_active(length(pcf_child_key) + 1)
        set pcf_entry to nothing
        if _dtp_prefix_ids is not nothing then
            try
                set pcf_old to collections.field(_dtp_prefix_ids.core, pcf_child_key)
                if pcf_old is not nothing then
                    set pcf_entry to pcf_old
                end
            catch problem
                set pcf_entry to nothing
            end
        end
        if pcf_entry is not nothing then
            give back pcf_entry
        end
        set pcf_child_id to _dtp_prefix_reserve_internal()
        if _dtp_prefix_ids is nothing then
            set pcf_names to [pcf_child_key]
            set pcf_vals to [pcf_child_id]
            set _dtp_prefix_ids to {names: pcf_names, vals: pcf_vals, core: collections.namedtuple(pcf_names, pcf_vals)}
        else
            set pcf_names to _dtp_prefix_ids.names
            _dtp_charge_active(length(pcf_names) + 1)
            append("pcf_names", pcf_child_key)
            set pcf_vals to _dtp_prefix_ids.vals
            append("pcf_vals", pcf_child_id)
            set _dtp_prefix_ids to {names: pcf_names, vals: pcf_vals, core: collections.namedtuple(pcf_names, pcf_vals)}
        end
        give back pcf_child_id
    end

    to _dtp_builder_put_new(builder, key, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_builder_put_new_internal(builder, key, value)
    end

    to _dtp_builder_put_new_internal(builder, key, value)
        // Fast path for scalar assignments: one slot hash, duplicate check,
        // node charge and map put without re-hashing the key twice.
        _dtp_reject_reserved_key(key)
        set bpn_slot to _dtp_map_slot_internal(key)
        set bpn_map to _dtp_builder_map_internal(builder)
        if _dtp_builder_map_cell_internal(bpn_map, key) is not nothing then
            _dtp_fail("duplicate TOML key")
        end
        _dtp_node_charge_active()
        set bpn_ins to _dtp_builder_map_insert_internal(bpn_map, key, value, bpn_slot)
        set bpn_map to bpn_ins[0]
        set bpn_head to {key: key, value: value, slot: bpn_slot, update: no, next: _dtp_builder_head_internal(builder)}
        give back _dtp_builder_with_internal(builder, bpn_head, bpn_map)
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

    to _dtp_array_builder_get(array, index, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        if not _dtp_array_builder_shape_valid(array) then
            _dtp_capability_fail()
        end
        set abg_count to collections.field(array, "count")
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
            _dtp_charge_active(1)
            if not _dtp_array_node_valid(abg_node) then
                _dtp_fail("invalid internal TOML array")
            end
            set abg_node to collections.field(abg_node, "prev")
            set abg_walked to abg_walked + 1
        end
        if abg_node is nothing then
            give back {found: no, value: nothing}
        end
        if not _dtp_array_node_valid(abg_node) then
            _dtp_fail("invalid internal TOML array")
        end
        give back {found: yes, value: collections.field(abg_node, "value")}
    end

    to _dtp_array_builder_set(array, index, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        if not _dtp_array_builder_shape_valid(array) then
            _dtp_capability_fail()
        end
        set abs_count to collections.field(array, "count")
        if not _dtp_is_index(index) then
            _dtp_fail("array index is out of range")
        end
        set abs_index to _dtp_to_index(index)
        if abs_index is less than 0 or abs_index is greater than abs_count then
            _dtp_fail("array index is out of range")
        end
        if abs_index is abs_count then
            give back _dtp_array_builder_append(array, value, _dtp_capability_secret, _dtp_call_token)
        end
        set abs_dist to abs_count - 1 - abs_index
        if abs_dist is 0 then
            set abs_old_tail to collections.field(array, "tail")
            if not _dtp_array_node_valid(abs_old_tail) then
                _dtp_fail("invalid internal TOML array")
            end
            set abs_new_tail to {value: value, prev: collections.field(abs_old_tail, "prev")}
            give back collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, abs_new_tail, abs_count])
        end
        set abs_suffix to []
        set abs_node to collections.field(array, "tail")
        set abs_step to 0
        while abs_step < abs_dist
            _dtp_charge_active(1)
            if not _dtp_array_node_valid(abs_node) then
                _dtp_fail("invalid internal TOML array")
            end
            append("abs_suffix", collections.field(abs_node, "value"))
            set abs_node to collections.field(abs_node, "prev")
            set abs_step to abs_step + 1
        end
        if not _dtp_array_node_valid(abs_node) then
            _dtp_fail("array index is out of range")
        end
        set abs_rebuilt to {value: value, prev: collections.field(abs_node, "prev")}
        set abs_step to abs_dist - 1
        while abs_step is greater than or equal to 0
            _dtp_charge_active(1)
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
        give back _dtp_new_builder(_dtp_capability_secret, _dtp_call_token)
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
        _dtp_charge_active(length(path) + 1)
        set gp_work to length(path) + 1
        _dtp_lookup_work_check_active(gp_work)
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
            _dtp_lookup_work_check_active(gp_work)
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
                if gp_position is greater than or equal to _dtp_array_builder_count(gp_current, _dtp_capability_secret, _dtp_call_token) then
                    give back _dtp_path_state_missing()
                end
                set gp_get to _dtp_array_builder_get(gp_current, gp_position, _dtp_capability_secret, _dtp_call_token)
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
                    _dtp_charge_active(gp_key_charge)
                    _dtp_lookup_work_check_active(gp_work)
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

    to _dtp_path_parse_charge(amount)
        // Local budget hooks for the direct-callable path probe. When a
        // capability-guarded parse owns state they charge normally; direct
        // calls outside a parse stay inert instead of reaching the exported
        // capability-gated budget helpers.
        if _dtp_active is not yes then
            give back nothing
        end
        set _dtp_parse_work to _dtp_parse_work + amount
        if _dtp_parse_work is greater than DTP_MAX_PARSE_WORK then
            _dtp_fail("TOML parse work exceeds maximum supported size")
        end
        if _dtp_parse_nodes is greater than DTP_MAX_PARSE_NODES then
            _dtp_fail("TOML document node count exceeds maximum supported size")
        end
        give back nothing
    end

    to _dtp_path_work_check(work)
        if work is greater than DTP_MAX_LOOKUP_WORK then
            _dtp_fail("TOML lookup exceeds maximum supported work")
        end
        give back nothing
    end

    to _dtp_path_hits_array_text(container, path)
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        _dtp_path_parse_charge(length(path) + 1)
        set ha_work to length(path) + 1
        _dtp_path_work_check(ha_work)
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
            _dtp_path_work_check(ha_work)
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
                set ha_get to _dtp_array_builder_get(ha_current, ha_part, _dtp_capability_secret, _dtp_call_token)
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
                        _dtp_path_parse_charge(ha_key_charge)
                        _dtp_path_work_check(ha_work)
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

    to _dtp_put_child(container, key, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
                _dtp_lookup_work_check_active(pc_work)
                if _dtp_is_index(key) then
                    set pc_position to _dtp_to_index(key)
                    if pc_position is less than 0 or pc_position is greater than length(pc_current) then
                        _dtp_fail("array index is out of range")
                    end
                    set pc_result to []
                    set pc_index to 0
                    while pc_index is less than length(pc_current)
                        _dtp_charge_active(1)
                        if pc_index is pc_position then
                            append("pc_result", value)
                        else
                            append("pc_result", pc_current[pc_index])
                        end
                        set pc_index to pc_index + 1
                    end
                    if pc_position is length(pc_current) then
                        _dtp_charge_active(1)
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
                set pc_work to pc_work + _dtp_array_builder_count(pc_current, _dtp_capability_secret, _dtp_call_token) + 1
                _dtp_lookup_work_check_active(pc_work)
                if _dtp_is_index(key) then
                    set pc_current to _dtp_array_builder_set(pc_current, key, value, _dtp_capability_secret, _dtp_call_token)
                    set pc_done to yes
                else if is_number(key) then
                    _dtp_fail("array index is out of range")
                else if _dtp_array_builder_count(pc_current, _dtp_capability_secret, _dtp_call_token) is 0 then
                    _dtp_fail("cannot descend into an empty array")
                else
                    append("pc_levels", {kind: "array", value: pc_current})
                    set pc_current to _dtp_array_builder_last(pc_current, _dtp_capability_secret, _dtp_call_token)
                end
            else
                if not is_record(pc_current) or _dtp_is_wrapper(pc_current) then
                    _dtp_fail("cannot write a key into " + type_of(pc_current))
                end
                set pc_current to _dtp_record_set(pc_current, key, value, _dtp_capability_secret, _dtp_call_token)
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
                _dtp_charge_active(length(pc_level) + 1)
                _dtp_lookup_work_check_active(pc_total_work)
            else
                set pc_level to pc_level_rec.value
                set pc_old_tail to collections.field(pc_level, "tail")
                set pc_new_tail to {value: pc_current, prev: collections.field(pc_old_tail, "prev")}
                set pc_current to collections.namedtuple([_dtp_array_field, "tail", "count"], [_dtp_array_tag, pc_new_tail, _dtp_array_builder_count(pc_level, _dtp_capability_secret, _dtp_call_token)])
                set pc_total_work to pc_total_work + 1
                _dtp_charge_active(1)
                _dtp_lookup_work_check_active(pc_total_work)
            end
            set pc_level_index to pc_level_index - 1
        end
        give back pc_current
    end

    to _dtp_set_path(container, path, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if length(path) is 0 then
            give back value
        end
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        set sp_parents to [container]
        set sp_current to container
        set sp_current_flag to no
        if _dtp_is_builder(container) then
            set sp_current_flag to yes
        end
        set sp_parent_flags to [sp_current_flag]
        set sp_child_slots to []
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
            _dtp_charge_active(sp_step_charge)
            _dtp_lookup_work_check_active(sp_work)
            set sp_next to nothing
            set sp_found_slot to nothing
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
                    set sp_get to _dtp_array_builder_get(sp_current, sp_key, _dtp_capability_secret, _dtp_call_token)
                    if sp_get.found is yes then
                        set sp_next to sp_get.value
                    end
                else if is_number(sp_key) then
                    _dtp_fail("array index is out of range")
                else if _dtp_array_builder_count(sp_current, _dtp_capability_secret, _dtp_call_token) is greater than 0 then
                    set sp_current to _dtp_array_builder_last(sp_current, _dtp_capability_secret, _dtp_call_token)
                    set sp_descended_only to yes
                end
            else if is_record(sp_current) then
                if sp_current_flag is yes then
                    set sp_bmap to _dtp_builder_map(sp_current, _dtp_capability_secret, _dtp_call_token)
                    set sp_bcell to _dtp_builder_map_cell_internal(sp_bmap, sp_key)
                    if sp_bcell is not nothing then
                        _dtp_charge_active((_dtp_builder_map_gen_internal(sp_bmap) - sp_bcell.gen) + 1)
                        set sp_next to sp_bcell.value
                        set sp_found_slot to sp_bcell.slot
                        // Preserve the map-slot charge skipped by the direct
                        // head hit so parse work accounting stays identical.
                        _dtp_charge_active(sp_step_charge)
                    else
                        _dtp_charge_active(_dtp_builder_map_gen_internal(sp_bmap))
                    end
                else if not _dtp_is_wrapper(sp_current) then
                    if _dtp_has_direct_field(sp_current, sp_key) then
                        set sp_next to collections.field(sp_current, sp_key)
                    end
                end
            end
            if sp_descended_only is yes then
                set sp_existing_depth to sp_depth
                set sp_current_flag to no
                if _dtp_is_builder(sp_current) then
                    set sp_current_flag to yes
                end
            else
                append("sp_child_slots", sp_found_slot)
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
                set sp_next_flag to no
                if _dtp_is_builder(sp_next) then
                    set sp_next_flag to yes
                end
                append("sp_parent_flags", sp_next_flag)
                set sp_current to sp_next
                set sp_current_flag to sp_next_flag
                set sp_depth to sp_depth + 1
                set sp_existing_depth to sp_depth
            end
        end
        set sp_built to value
        set sp_depth to length(path) - 1
        while sp_depth is greater than or equal to 0
            set sp_parent to nothing
            set sp_parent_is_builder to no
            if sp_depth is less than or equal to sp_existing_depth then
                set sp_parent to sp_parents[sp_depth]
                set sp_parent_is_builder to sp_parent_flags[sp_depth]
            else
                set sp_parent to _dtp_empty_for([path[sp_depth]])
                if not is_number(path[sp_depth]) then
                    set sp_parent_is_builder to yes
                end
            end
            set sp_rebuild_key to path[sp_depth]
            if sp_parent_is_builder is yes then
                // Inline builder update reuses slots discovered during descent
                // so repeated deep prefix updates avoid per-level map hashing
                // and tag revalidation while preserving node-charge and
                // update-flag semantics exactly.
                set sp_use_slot to nothing
                if sp_depth is less than length(sp_child_slots) then
                    set sp_use_slot to sp_child_slots[sp_depth]
                end
                if sp_use_slot is not nothing then
                    _dtp_charge_active(_dtp_byte_len(sp_rebuild_key) + 1)
                    set sp_bslot to sp_use_slot
                    set sp_bupdate to yes
                    set sp_bmap to _dtp_builder_map(sp_parent, _dtp_capability_secret, _dtp_call_token)
                    set sp_bcell to _dtp_builder_map_cell_internal(sp_bmap, sp_rebuild_key)
                    if sp_bcell is not nothing then
                        set sp_bins to _dtp_builder_map_update_internal(sp_bmap, sp_rebuild_key, sp_built, sp_bslot)
                        set sp_bmap to sp_bins[0]
                    end
                else
                    _dtp_reject_reserved_key(sp_rebuild_key)
                    set sp_bslot to _dtp_map_slot(sp_rebuild_key, _dtp_capability_secret, _dtp_call_token)
                    set sp_bmap to _dtp_builder_map(sp_parent, _dtp_capability_secret, _dtp_call_token)
                    set sp_bcell to _dtp_builder_map_cell_internal(sp_bmap, sp_rebuild_key)
                    if sp_bcell is nothing then
                        _dtp_node_charge_active()
                        set sp_bins to _dtp_builder_map_insert_internal(sp_bmap, sp_rebuild_key, sp_built, sp_bslot)
                        set sp_bmap to sp_bins[0]
                        set sp_bupdate to no
                    else
                        set sp_bins to _dtp_builder_map_update_internal(sp_bmap, sp_rebuild_key, sp_built, sp_bslot)
                        set sp_bmap to sp_bins[0]
                        set sp_bupdate to yes
                    end
                end
                set sp_bhead to {key: sp_rebuild_key, value: sp_built, slot: sp_bslot, update: sp_bupdate, next: _dtp_builder_head(sp_parent, _dtp_capability_secret, _dtp_call_token)}
                set sp_built to _dtp_builder_with(sp_parent, sp_bhead, sp_bmap, _dtp_capability_secret, _dtp_call_token)
            else
                set sp_built to _dtp_put_child(sp_parent, sp_rebuild_key, sp_built, _dtp_capability_secret, _dtp_call_token)
            end
            set sp_depth to sp_depth - 1
        end
        give back sp_built
    end

    to _dtp_set_path_internal(container, path, value)
        // Parser-internal setter. Containers and path values have been
        // produced or validated by the active parse call; internal marker
        // presence replaces repeated constant-time tag authentication while
        // preserving all work, node, depth, and error semantics.
        if length(path) is 0 then
            give back value
        end
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        if length(path) is 1 and _dtp_has_builder_marker_internal(container) then
            set spi_key1 to path[0]
            set spi_head1 to _dtp_builder_head_internal(container)
            set spi_map1 to _dtp_builder_map_internal(container)
            set spi_cell1 to _dtp_builder_map_cell_internal(spi_map1, spi_key1)
            if spi_cell1 is nothing then
                _dtp_charge_active(_dtp_builder_map_gen_internal(spi_map1))
            else
                _dtp_charge_active((_dtp_builder_map_gen_internal(spi_map1) - spi_cell1.gen) + 1)
                set spi_step1 to 1
                if is_text(spi_key1) then
                    set spi_step1 to spi_step1 + _dtp_byte_len(spi_key1)
                end
                set spi_work1 to 1 + spi_step1
                _dtp_charge_active(spi_step1)
                _dtp_lookup_work_check_active(spi_work1)
                _dtp_charge_active(_dtp_byte_len(spi_key1) + 1)
                set spi_ins1 to _dtp_builder_map_update_internal(spi_map1, spi_key1, value, spi_cell1.slot)
                set spi_map1 to spi_ins1[0]
                set spi_head1 to {key: spi_key1, value: value, slot: spi_cell1.slot, update: yes, next: spi_head1}
                give back _dtp_builder_with_internal(container, spi_head1, spi_map1)
            end
        end
        set spi_parents to [container]
        set spi_current to container
        set spi_current_kind to 0
        if is_list(container) then
            set spi_current_kind to 3
        else if _dtp_has_builder_marker_internal(container) then
            set spi_current_kind to 1
        else if _dtp_has_array_marker_internal(container) then
            set spi_current_kind to 2
        else if is_record(container) then
            if _dtp_has_wrapper_marker_internal(container) then
                set spi_current_kind to 5
            else
                set spi_current_kind to 4
            end
        end
        set spi_parent_flags to [spi_current_kind is 1]
        set spi_child_slots to []
        set spi_depth to 0
        set spi_existing_depth to 0
        set spi_steps to 0
        set spi_work to 1
        while spi_depth is less than length(path) - 1
            set spi_steps to spi_steps + 1
            if spi_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                _dtp_fail("TOML path exceeds maximum depth")
            end
            set spi_key to path[spi_depth]
            set spi_step_charge to 1
            if is_text(spi_key) then
                set spi_step_charge to spi_step_charge + _dtp_byte_len(spi_key)
            end
            set spi_work to spi_work + spi_step_charge
            _dtp_charge_active(spi_step_charge)
            _dtp_lookup_work_check_active(spi_work)
            set spi_next to nothing
            set spi_found_slot to nothing
            set spi_descended_only to no
            if spi_current_kind is 3 then
                if _dtp_is_index(spi_key) then
                    set spi_position to _dtp_to_index(spi_key)
                    if spi_position is greater than or equal to 0 and spi_position is less than length(spi_current) then
                        set spi_next to spi_current[spi_position]
                    end
                else if is_number(spi_key) then
                    _dtp_fail("array index is out of range")
                else if length(spi_current) is greater than 0 then
                    set spi_current to spi_current[length(spi_current) - 1]
                    set spi_descended_only to yes
                end
            else if spi_current_kind is 2 then
                if _dtp_is_index(spi_key) then
                    set spi_get to _dtp_array_builder_get(spi_current, spi_key, _dtp_capability_secret, _dtp_call_token)
                    if spi_get.found is yes then
                        set spi_next to spi_get.value
                    end
                else if is_number(spi_key) then
                    _dtp_fail("array index is out of range")
                else if _dtp_array_builder_count(spi_current, _dtp_capability_secret, _dtp_call_token) is greater than 0 then
                    set spi_current to _dtp_array_builder_last(spi_current, _dtp_capability_secret, _dtp_call_token)
                    set spi_descended_only to yes
                end
            else if spi_current_kind is 1 then
                set spi_bmap to _dtp_builder_map_internal(spi_current)
                set spi_bcell to _dtp_builder_map_cell_internal(spi_bmap, spi_key)
                if spi_bcell is not nothing then
                    _dtp_charge_active((_dtp_builder_map_gen_internal(spi_bmap) - spi_bcell.gen) + 1)
                    set spi_next to spi_bcell.value
                    set spi_found_slot to spi_bcell.slot
                    _dtp_charge_active(spi_step_charge)
                else
                    _dtp_charge_active(_dtp_builder_map_gen_internal(spi_bmap))
                end
            else if spi_current_kind is 4 then
                if _dtp_has_direct_field(spi_current, spi_key) then
                    set spi_next to collections.field(spi_current, spi_key)
                end
            end
            if spi_descended_only is yes then
                set spi_existing_depth to spi_depth
                set spi_current_kind to 0
                if is_list(spi_current) then
                    set spi_current_kind to 3
                else if _dtp_has_builder_marker_internal(spi_current) then
                    set spi_current_kind to 1
                else if _dtp_has_array_marker_internal(spi_current) then
                    set spi_current_kind to 2
                else if is_record(spi_current) then
                    if _dtp_has_wrapper_marker_internal(spi_current) then
                        set spi_current_kind to 5
                    else
                        set spi_current_kind to 4
                    end
                end
            else
                append("spi_child_slots", spi_found_slot)
                if spi_next is nothing then
                    set spi_existing_depth to spi_depth
                    break
                end
                set spi_next_kind to 0
                if is_list(spi_next) then
                    set spi_next_kind to 3
                else if is_record(spi_next) then
                    if _dtp_has_builder_marker_internal(spi_next) then
                        set spi_next_kind to 1
                    else if _dtp_has_array_marker_internal(spi_next) then
                        set spi_next_kind to 2
                    else if _dtp_has_wrapper_marker_internal(spi_next) then
                        set spi_next_kind to 5
                    else
                        set spi_next_kind to 4
                    end
                end
                if spi_depth is less than length(path) - 1 then
                    if spi_next_kind is not 3 and spi_next_kind is not 2 then
                        if spi_next_kind is not 4 and spi_next_kind is not 1 then
                            _dtp_fail("dotted keys cannot extend a scalar value")
                        end
                    end
                end
                append("spi_parents", spi_next)
                append("spi_parent_flags", spi_next_kind is 1)
                set spi_current to spi_next
                set spi_current_kind to spi_next_kind
                set spi_depth to spi_depth + 1
                set spi_existing_depth to spi_depth
            end
        end
        set spi_built to value
        set spi_depth to length(path) - 1
        while spi_depth is greater than or equal to 0
            set spi_parent to nothing
            set spi_parent_is_builder to no
            if spi_depth is less than or equal to spi_existing_depth then
                set spi_parent to spi_parents[spi_depth]
                set spi_parent_is_builder to spi_parent_flags[spi_depth]
            else
                set spi_parent to _dtp_empty_for([path[spi_depth]])
                if not is_number(path[spi_depth]) then
                    set spi_parent_is_builder to yes
                end
            end
            set spi_rebuild_key to path[spi_depth]
            if spi_parent_is_builder is yes then
                set spi_use_slot to nothing
                if spi_depth is less than length(spi_child_slots) then
                    set spi_use_slot to spi_child_slots[spi_depth]
                end
                if spi_use_slot is not nothing then
                    _dtp_charge_active(_dtp_byte_len(spi_rebuild_key) + 1)
                    set spi_bmap to _dtp_builder_map_internal(spi_parent)
                    set spi_bcell to _dtp_builder_map_cell_internal(spi_bmap, spi_rebuild_key)
                    if spi_bcell is not nothing then
                        set spi_bins to _dtp_builder_map_update_internal(spi_bmap, spi_rebuild_key, spi_built, spi_use_slot)
                        set spi_bmap to spi_bins[0]
                    end
                    set spi_bhead to {key: spi_rebuild_key, value: spi_built, slot: spi_use_slot, update: yes, next: _dtp_builder_head_internal(spi_parent)}
                    set spi_built to _dtp_builder_with_internal(spi_parent, spi_bhead, spi_bmap)
                else
                    _dtp_reject_reserved_key(spi_rebuild_key)
                    set spi_bslot to _dtp_map_slot_internal(spi_rebuild_key)
                    set spi_bmap to _dtp_builder_map_internal(spi_parent)
                    set spi_bcell to _dtp_builder_map_cell_internal(spi_bmap, spi_rebuild_key)
                    if spi_bcell is nothing then
                        _dtp_node_charge_active()
                        set spi_bins to _dtp_builder_map_insert_internal(spi_bmap, spi_rebuild_key, spi_built, spi_bslot)
                        set spi_bmap to spi_bins[0]
                        set spi_bupdate to no
                    else
                        set spi_bins to _dtp_builder_map_update_internal(spi_bmap, spi_rebuild_key, spi_built, spi_bslot)
                        set spi_bmap to spi_bins[0]
                        set spi_bupdate to yes
                    end
                    set spi_bhead to {key: spi_rebuild_key, value: spi_built, slot: spi_bslot, update: spi_bupdate, next: _dtp_builder_head_internal(spi_parent)}
                    set spi_built to _dtp_builder_with_internal(spi_parent, spi_bhead, spi_bmap)
                end
            else
                set spi_built to _dtp_put_child(spi_parent, spi_rebuild_key, spi_built, _dtp_capability_secret, _dtp_call_token)
            end
            set spi_depth to spi_depth - 1
        end
        give back spi_built
    end

    to _dtp_set_has(items, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_set_has_internal(items, value)
    end

    to _dtp_set_has_internal(items, value)
        if items is nothing then
            give back no
        end
        give back _dtp_map_lookup_internal(items, value) is not nothing
    end

    to _dtp_get_header_parent(container, path)
        // Resolve a table-header parent path that may traverse one or more
        // active array-of-tables instances. Each list segment descends into
        // its most recent element, matching TOML's implicit latest-instance
        // semantics for nested headers such as [[a]] then [[a.b.c]].
        set hp_current to container
        set hp_index to 0
        while hp_index is less than length(path)
            _dtp_charge_active(1)
            if is_list(hp_current) then
                if length(hp_current) is 0 then
                    _dtp_fail("an array table parent must be a table")
                end
                set hp_current to hp_current[length(hp_current) - 1]
            else if _dtp_is_array_builder(hp_current) then
                set hp_current to _dtp_array_builder_last(hp_current, _dtp_capability_secret, _dtp_call_token)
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
            set hp_current to _dtp_array_builder_last(hp_current, _dtp_capability_secret, _dtp_call_token)
        end
        if not is_record(hp_current) or _dtp_is_wrapper(hp_current) then
            _dtp_fail("an array table parent must be a table")
        end
        give back hp_current
    end

    to _dtp_resolve_instance_path(container, path, dtp_capability_auth, dtp_frame_auth)
        // Resolve a TOML header path to the canonical path of the concrete
        // table instance, inserting the latest array index at every
        // array-of-tables boundary (including a trailing array table).
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set ri_current to container
        set ri_resolved to []
        set ri_index to 0
        while ri_index is less than length(path)
            _dtp_charge_active(1)
            if is_list(ri_current) then
                if length(ri_current) is 0 then
                    _dtp_fail("an array table parent must be a table")
                end
                set ri_last_index to length(ri_current) - 1
                append("ri_resolved", ri_last_index)
                set ri_current to ri_current[ri_last_index]
            else if _dtp_is_array_builder(ri_current) then
                set ri_count to _dtp_array_builder_count(ri_current, _dtp_capability_secret, _dtp_call_token)
                if ri_count is 0 then
                    _dtp_fail("an array table parent must be a table")
                end
                set ri_last_index to ri_count - 1
                set ri_get to _dtp_array_builder_get(ri_current, ri_last_index, _dtp_capability_secret, _dtp_call_token)
                if ri_get.found is no then
                    _dtp_fail("an array table parent must be a table")
                end
                append("ri_resolved", ri_last_index)
                set ri_current to ri_get.value
            end
            if not is_record(ri_current) or _dtp_is_wrapper(ri_current) then
                _dtp_fail("an array table parent must be a table")
            end
            set ri_key to path[ri_index]
            if not _dtp_has(ri_current, ri_key) then
                _dtp_fail("an array table parent must be a table")
            end
            set ri_current to _dtp_field(ri_current, ri_key)
            append("ri_resolved", ri_key)
            set ri_index to ri_index + 1
        end
        while is_list(ri_current) or _dtp_is_array_builder(ri_current)
            _dtp_charge_active(1)
            if is_list(ri_current) then
                if length(ri_current) is 0 then
                    _dtp_fail("an array table parent must be a table")
                end
                set ri_last_index to length(ri_current) - 1
                set ri_current to ri_current[ri_last_index]
            else
                set ri_count to _dtp_array_builder_count(ri_current, _dtp_capability_secret, _dtp_call_token)
                if ri_count is 0 then
                    _dtp_fail("an array table parent must be a table")
                end
                set ri_last_index to ri_count - 1
                set ri_get to _dtp_array_builder_get(ri_current, ri_last_index, _dtp_capability_secret, _dtp_call_token)
                if ri_get.found is no then
                    _dtp_fail("an array table parent must be a table")
                end
                set ri_current to ri_get.value
            end
            append("ri_resolved", ri_last_index)
        end
        give back ri_resolved
    end

    to _dtp_append_instance_part(current, part)
        _dtp_charge_active(1)
        if current is "" then
            give back part
        end
        give back current + "|" + part
    end

    to _dtp_prefix_reserve(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_prefix_reserve_internal()
    end

    to _dtp_prefix_reserve_internal()
        if _dtp_prefix_serial is greater than or equal to DTP_MAX_PREFIX_ENTRIES then
            _dtp_fail("TOML prefix table exceeds maximum supported size")
        end
        set _dtp_prefix_serial to _dtp_prefix_serial + 1
        give back to_text(_dtp_prefix_serial - 1)
    end

    to _dtp_key_part_hash(key, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_key_part_hash_internal(key)
    end

    to _dtp_key_part_hash_internal(key)
        // Exact collision-free key identity: intern the complete key text in
        // an exact-text registry that maps each distinct key to a dense
        // numeric ID. No rolling hash participates in path or table identity,
        // so distinct keys can never alias regardless of document size. The
        // returned ID has constant width even for very long keys, keeping
        // prefix-child lookup keys bounded while preserving exact equality.
        if not is_text(key) then
            _dtp_fail("TOML keys must be text")
        end
        set kph_text to key
        if length(kph_text) is greater than DTP_MAX_SLOT_TEXT_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        set kph_bytes to might fail bytes.from_text(kph_text)
        if kph_bytes is nothing then
            _dtp_fail("text is not valid UTF-8")
        end
        set kph_byte_len to length(kph_bytes)
        if kph_byte_len is greater than DTP_MAX_SLOT_TEXT_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        _dtp_charge_active((kph_byte_len + 1) * 2)
        set kph_slot to _dtp_map_slot_internal(kph_text)
        set kph_entry to _dtp_map_lookup_slot_internal(_dtp_key_registry, kph_slot)
        if kph_entry is not nothing then
            give back "e" + to_text(kph_entry[0])
        end
        set kph_id to 0
        if _dtp_key_registry is not nothing then
            set kph_id to length(_dtp_key_registry.names)
        end
        set kph_reg_result to _dtp_map_put_slot_status_internal(_dtp_key_registry, kph_slot, kph_id)
        set _dtp_key_registry to kph_reg_result[1]
        give back "e" + to_text(kph_id)
    end

    to _dtp_prefix_child(parent_id, marker, part, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_prefix_child_internal(parent_id, marker, part)
    end

    to _dtp_prefix_child_internal(parent_id, marker, part)
        _dtp_charge_active(1)
        set pc_child_key to parent_id + "|" + marker + "|" + part
        set pc_slot to _dtp_map_slot_internal(pc_child_key)
        set pc_entry to _dtp_map_lookup_slot_internal(_dtp_prefix_ids, pc_slot)
        if pc_entry is nothing then
            set pc_child_id to _dtp_prefix_reserve_internal()
            set pc_add_result to _dtp_map_add_slot_status_internal(_dtp_prefix_ids, pc_slot, pc_child_id)
            set _dtp_prefix_ids to pc_add_result[1]
            give back pc_child_id
        end
        give back pc_entry[0]
    end

    to _dtp_prefix_keys(root, path, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_prefix_keys_internal(root, path)
    end

    to _dtp_prefix_keys_internal(root, path)
        set pk_keys to []
        set pk_current to root
        set pk_parent_id to "root"
        set pk_index to 0
        while pk_index is less than length(path)
            _dtp_charge_active(1)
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
                    set pk_parent_id to _dtp_prefix_child_internal(pk_parent_id, "l", pk_part)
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
                        set pk_parent_id to _dtp_prefix_child_internal(pk_parent_id, "l", "i" + to_text(pk_last))
                    else
                        set pk_current to nothing
                        set pk_parent_id to _dtp_prefix_child_internal(pk_parent_id, "l", "i-1")
                    end
                end
            else if _dtp_is_array_builder(pk_current) then
                if is_number(pk_key) and not _dtp_is_index(pk_key) then
                    _dtp_fail("array index is out of range")
                end
                if _dtp_is_index(pk_key) then
                    set pk_number to _dtp_to_index(pk_key)
                    set pk_part to "i" + to_text(pk_number)
                    if pk_number is less than _dtp_array_builder_count(pk_current, _dtp_capability_secret, _dtp_call_token) then
                        set pk_get to _dtp_array_builder_get(pk_current, pk_number, _dtp_capability_secret, _dtp_call_token)
                        if pk_get.found is yes then
                            set pk_current to pk_get.value
                        else
                            set pk_current to nothing
                        end
                    else
                        set pk_current to nothing
                    end
                    set pk_parent_id to _dtp_prefix_child_internal(pk_parent_id, "l", pk_part)
                    set pk_handled to yes
                else
                    set pk_last to _dtp_array_builder_count(pk_current, _dtp_capability_secret, _dtp_call_token) - 1
                    if pk_last is greater than or equal to 0 then
                        set pk_current to _dtp_array_builder_last(pk_current, _dtp_capability_secret, _dtp_call_token)
                        set pk_parent_id to _dtp_prefix_child_internal(pk_parent_id, "l", "i" + to_text(pk_last))
                    else
                        set pk_current to nothing
                        set pk_parent_id to _dtp_prefix_child_internal(pk_parent_id, "l", "i-1")
                    end
                end
            end
            if pk_handled is no then
                set pk_part to "k" + _dtp_key_part_hash_internal(pk_key)
                if pk_current is nothing then
                else if _dtp_is_array_builder(pk_current) then
                    if _dtp_is_index(pk_key) then
                        set pk_get to _dtp_array_builder_get(pk_current, pk_key, _dtp_capability_secret, _dtp_call_token)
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
                set pk_parent_id to _dtp_prefix_child_internal(pk_parent_id, "r", pk_part)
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
        set tik_keys to _dtp_prefix_keys(root, path, _dtp_capability_secret, _dtp_call_token)
        give back tik_keys[length(tik_keys) - 1]
    end

    to _dtp_ensure_table(container, path, allow_array, array_tables, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
            _dtp_charge_active(et_step_charge)
            _dtp_lookup_work_check_active(et_work)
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
                    set et_get to _dtp_array_builder_get(et_current, et_key, _dtp_capability_secret, _dtp_call_token)
                    if et_get.found is yes then
                        set et_next to et_get.value
                    end
                else if _dtp_array_builder_count(et_current, _dtp_capability_secret, _dtp_call_token) is greater than 0 then
                    set et_next to _dtp_array_builder_last(et_current, _dtp_capability_secret, _dtp_call_token)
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
                    set et_root to _dtp_set_path_internal(et_root, path, _dtp_new_builder(_dtp_capability_secret, _dtp_call_token))
                    give back et_root
                end
                if _dtp_is_wrapper(et_next) then
                    _dtp_fail("table header reuses an existing value key")
                else if is_list(et_next) or _dtp_is_array_builder(et_next) then
                    set et_prefix to _dtp_prefix(path, et_depth + 1)
                    set et_list_key to _dtp_table_instance_key(container, et_prefix)
                    if not _dtp_set_has(array_tables, et_list_key, _dtp_capability_secret, _dtp_call_token) then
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

    to _dtp_prefix_ids_records(path, start_depth, parent_id, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_prefix_ids_records_internal(path, start_depth, parent_id)
    end

    to _dtp_prefix_ids_records_internal(path, start_depth, parent_id)
        set pr_ids to []
        set pr_parent to parent_id
        set pr_index to start_depth
        while pr_index is less than length(path)
            _dtp_charge_active(1)
            set pr_key to path[pr_index]
            set pr_part to "k" + _dtp_key_part_hash_internal(pr_key)
            set pr_child_id to _dtp_prefix_child_internal(pr_parent, "r", pr_part)
            set pr_parent to pr_child_id
            append("pr_ids", pr_child_id)
            set pr_index to pr_index + 1
        end
        give back pr_ids
    end

    to _dtp_new_set()
        give back nothing
    end

    to _dtp_add_unique(items, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_add_unique_internal(items, value)
    end

    to _dtp_add_unique_internal(items, value)
        set au_slot to _dtp_map_slot_internal(value)
        set au_result to _dtp_map_add_slot_status_internal(items, au_slot, yes)
        if _dtp_active is yes and au_result[0] is no then
            _dtp_node_charge_active()
        end
        give back au_result[1]
    end

    to _dtp_set_put_checked(items, value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        // Return [already_present, updated_set] with an insertion-only put.
        set spc_slot to _dtp_map_slot(value, _dtp_capability_secret, _dtp_call_token)
        set spc_result to _dtp_map_add_slot_status(items, spc_slot, yes, _dtp_capability_secret, _dtp_call_token)
        if _dtp_active is yes and spc_result[0] is no then
            _dtp_node_charge_active()
        end
        give back spc_result
    end

    to _dtp_path_in_namespaces(root, path, namespace_keys, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_path_in_namespaces_internal(root, path, namespace_keys)
    end

    to _dtp_path_in_namespaces_internal(root, path, namespace_keys)
        set pn_keys to _dtp_prefix_keys_internal(root, path)
        for each pn_key in pn_keys
            if _dtp_set_has_internal(namespace_keys, pn_key) then
                give back yes
            end
        end
        give back no
    end

    to _dtp_prefix_keys_in_namespace(prefix_keys, namespace_keys, start_index, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_prefix_keys_in_namespace_internal(prefix_keys, namespace_keys, start_index)
    end

    to _dtp_prefix_keys_in_namespace_internal(prefix_keys, namespace_keys, start_index)
        set pn_index to start_index
        while pn_index is less than length(prefix_keys)
            if _dtp_set_has_internal(namespace_keys, prefix_keys[pn_index]) then
                give back yes
            end
            set pn_index to pn_index + 1
        end
        give back no
    end

    to _dtp_dotted_prefix_conflict(container, path, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_dotted_prefix_conflict_internal(container, path)
    end

    to _dtp_dotted_prefix_conflict_internal(container, path)
        // Walk a dotted path once and fail when an existing non-table value
        // (scalar, wrapper or list) would be overwritten by an implicit table.
        if length(path) is less than 2 then
            give back no
        end
        set dpc_current to container
        set dpc_index to 0
        while dpc_index is less than length(path) - 1
            if not is_record(dpc_current) then
                give back no
            end
            set dpc_key to path[dpc_index]
            if _dtp_has_builder_marker_internal(dpc_current) then
                if _dtp_map_lookup_internal(_dtp_builder_map_internal(dpc_current), dpc_key) is nothing then
                    give back no
                end
                set dpc_bnode to _dtp_builder_head_internal(dpc_current)
                set dpc_bfound to no
                while dpc_bnode is not nothing
                    _dtp_charge_active(1)
                    if dpc_bnode.key is dpc_key then
                        set dpc_next to dpc_bnode.value
                        set dpc_bfound to yes
                        break
                    end
                    set dpc_bnode to dpc_bnode.next
                end
                if dpc_bfound is no then
                    _dtp_fail("missing field '" + _dtp_excerpt(dpc_key) + "'")
                end
            else
                if _dtp_is_wrapper(dpc_current) or _dtp_has_array_marker_internal(dpc_current) then
                    give back no
                end
                if not _dtp_has_direct_field(dpc_current, dpc_key) then
                    give back no
                end
                set dpc_next to collections.field(dpc_current, dpc_key)
            end
            if is_record(dpc_next) and not _dtp_is_wrapper(dpc_next) and not _dtp_has_array_marker_internal(dpc_next) then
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
        // Process in bounded chunks so max-size non-ASCII sources do not hit
        // the host per-loop iteration ceiling.
        while cs_index is less than cs_total
            set cs_chunk_end to cs_index + 32768
            if cs_chunk_end is greater than cs_total then
                set cs_chunk_end to cs_total
            end
            while cs_index is less than cs_chunk_end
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

    to _dtp_advance(count, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
            _dtp_advance(2, _dtp_capability_secret, _dtp_call_token)
        else if cn_character is "\n" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
        end
    end

    to _dtp_fast_skip_text_whitespace(source, total, pos, allow_newline)
        if _dtp_ascii_source is yes then
            if pos is greater than or equal to total then
                give back ["ok", pos]
            end
            set fta_first to _dtp_source_bytes[pos]
            if fta_first is not 32 and fta_first is not 9 and not (fta_first is 10 and allow_newline is yes) and not (fta_first is 13 and allow_newline is yes) then
                give back ["ok", pos]
            end
            set fta_pos to pos
            set fta_bytes to _dtp_source_bytes
            set fta_pending to 0
            set fta_stop to no
            while fta_pos is less than total
                set fta_chunk_end to fta_pos + 32768
                if fta_chunk_end is greater than total then
                    set fta_chunk_end to total
                end
                while fta_pos is less than fta_chunk_end
                    set fta_byte to fta_bytes[fta_pos]
                    if fta_byte is 32 or fta_byte is 9 then
                        set fta_pos to fta_pos + 1
                        set fta_pending to fta_pending + 1
                    else if fta_byte is 10 and allow_newline is yes then
                        set fta_pos to fta_pos + 1
                        set fta_pending to fta_pending + 1
                    else if fta_byte is 13 and allow_newline is yes then
                        if fta_pos + 1 is greater than or equal to total or fta_bytes[fta_pos + 1] is not 10 then
                            if fta_pending is greater than 0 then
                                _dtp_charge_active(fta_pending)
                            end
                            give back ["bad", fta_pos]
                        end
                        set fta_pos to fta_pos + 2
                        set fta_pending to fta_pending + 2
                    else
                        set fta_stop to yes
                        break
                    end
                    if fta_pending is greater than or equal to 512 then
                        _dtp_charge_active(fta_pending)
                        set fta_pending to 0
                    end
                end
                if fta_stop is yes then
                    break
                end
            end
            if fta_pending is greater than 0 then
                _dtp_charge_active(fta_pending)
            end
            give back ["ok", fta_pos]
        end
        set ftw_pos to pos
        set ftw_running to yes
        while ftw_running is yes and ftw_pos is less than total
            set ftw_len to total - ftw_pos
            if ftw_len is greater than 65536 then
                set ftw_len to 65536
            end
            set ftw_chunk to text.slice(source, ftw_pos, ftw_len)
            set ftw_had_cr to no
            if text.index_of(ftw_chunk, "\r") is not nothing then
                set ftw_had_cr to yes
            end
            if ftw_had_cr is no then
                set ftw_clean to text.replace(ftw_chunk, "\t", "")
                set ftw_clean to text.replace(ftw_clean, " ", "")
                if allow_newline is yes then
                    set ftw_clean to text.replace(ftw_clean, "\n", "")
                end
                if length(ftw_clean) is 0 then
                    _dtp_charge_active(ftw_len)
                    set ftw_pos to ftw_pos + ftw_len
                else
                    set ftw_lo to 0
                    set ftw_hi to ftw_len
                    while ftw_lo is less than ftw_hi
                        set ftw_mid to floor((ftw_lo + ftw_hi + 1) / 2)
                        set ftw_seg to text.slice(source, ftw_pos, ftw_mid)
                        set ftw_segc to text.replace(ftw_seg, "\t", "")
                        set ftw_segc to text.replace(ftw_segc, " ", "")
                        if allow_newline is yes then
                            set ftw_segc to text.replace(ftw_segc, "\n", "")
                        end
                        if length(ftw_segc) is 0 then
                            set ftw_lo to ftw_mid
                        else
                            set ftw_hi to ftw_mid - 1
                        end
                    end
                    if ftw_lo is greater than 0 then
                        _dtp_charge_active(ftw_lo)
                        set ftw_pos to ftw_pos + ftw_lo
                    end
                    set ftw_running to no
                end
            else if allow_newline is yes then
                set ftw_tmp to text.replace(ftw_chunk, "\r\n", "")
                if text.index_of(ftw_tmp, "\r") is nothing then
                    set ftw_clean to text.replace(ftw_tmp, "\t", "")
                    set ftw_clean to text.replace(ftw_clean, " ", "")
                    set ftw_clean to text.replace(ftw_clean, "\n", "")
                    if length(ftw_clean) is 0 then
                        _dtp_charge_active(ftw_len)
                        set ftw_pos to ftw_pos + ftw_len
                    else
                        set ftw_steps to 0
                        set ftw_pending to 0
                        set ftw_stop to no
                        while ftw_pos is less than total and ftw_steps is less than 2048
                            set ftw_char to text.slice(source, ftw_pos, 1)
                            if ftw_char is " " or ftw_char is "\t" or ftw_char is "\n" then
                                set ftw_pos to ftw_pos + 1
                                set ftw_pending to ftw_pending + 1
                                set ftw_steps to ftw_steps + 1
                            else if ftw_char is "\r" then
                                if ftw_pos + 1 is greater than or equal to total or text.slice(source, ftw_pos + 1, 1) is not "\n" then
                                    if ftw_pending is greater than 0 then
                                        _dtp_charge_active(ftw_pending)
                                    end
                                    give back ["bad", ftw_pos]
                                end
                                set ftw_pos to ftw_pos + 2
                                set ftw_pending to ftw_pending + 2
                                set ftw_steps to ftw_steps + 1
                            else
                                set ftw_stop to yes
                                break
                            end
                            if ftw_pending is greater than or equal to 1024 then
                                _dtp_charge_active(ftw_pending)
                                set ftw_pending to 0
                            end
                        end
                        if ftw_pending is greater than 0 then
                            _dtp_charge_active(ftw_pending)
                        end
                        if ftw_stop is yes then
                            set ftw_running to no
                        end
                    end
                else
                    set ftw_steps to 0
                    set ftw_pending to 0
                    set ftw_stop to no
                    while ftw_pos is less than total and ftw_steps is less than 2048
                        set ftw_char to text.slice(source, ftw_pos, 1)
                        if ftw_char is " " or ftw_char is "\t" or ftw_char is "\n" then
                            set ftw_pos to ftw_pos + 1
                            set ftw_pending to ftw_pending + 1
                            set ftw_steps to ftw_steps + 1
                        else if ftw_char is "\r" then
                            if ftw_pos + 1 is greater than or equal to total or text.slice(source, ftw_pos + 1, 1) is not "\n" then
                                if ftw_pending is greater than 0 then
                                    _dtp_charge_active(ftw_pending)
                                end
                                give back ["bad", ftw_pos]
                            end
                            set ftw_pos to ftw_pos + 2
                            set ftw_pending to ftw_pending + 2
                            set ftw_steps to ftw_steps + 1
                        else
                            set ftw_stop to yes
                            break
                        end
                        if ftw_pending is greater than or equal to 1024 then
                            _dtp_charge_active(ftw_pending)
                            set ftw_pending to 0
                        end
                    end
                    if ftw_pending is greater than 0 then
                        _dtp_charge_active(ftw_pending)
                    end
                    if ftw_stop is yes then
                        set ftw_running to no
                    end
                end
            else
                set ftw_steps to 0
                set ftw_pending to 0
                set ftw_stop to no
                while ftw_pos is less than total and ftw_steps is less than 2048
                    set ftw_char to text.slice(source, ftw_pos, 1)
                    if ftw_char is " " or ftw_char is "\t" then
                        set ftw_pos to ftw_pos + 1
                        set ftw_pending to ftw_pending + 1
                        set ftw_steps to ftw_steps + 1
                    else
                        set ftw_stop to yes
                        break
                    end
                    if ftw_pending is greater than or equal to 1024 then
                        _dtp_charge_active(ftw_pending)
                        set ftw_pending to 0
                    end
                end
                if ftw_pending is greater than 0 then
                    _dtp_charge_active(ftw_pending)
                end
                if ftw_stop is yes then
                    set ftw_running to no
                end
            end
        end
        give back ["ok", ftw_pos]
    end

    to _dtp_fast_skip_ascii_whitespace(bytes, total, pos)
        if pos is greater than or equal to total then
            give back ["ok", pos]
        end
        set fsw_first to bytes[pos]
        if fsw_first is not 32 and fsw_first is not 9 and fsw_first is not 10 and fsw_first is not 13 then
            give back ["ok", pos]
        end
        set fsw_pos to pos
        set fsw_pending to 0
        set fsw_stop to no
        while fsw_pos is less than total
            set fsw_chunk_end to fsw_pos + 32768
            if fsw_chunk_end is greater than total then
                set fsw_chunk_end to total
            end
            while fsw_pos is less than fsw_chunk_end
                set fsw_byte to bytes[fsw_pos]
                if fsw_byte is 32 or fsw_byte is 9 or fsw_byte is 10 then
                    set fsw_pos to fsw_pos + 1
                    set fsw_pending to fsw_pending + 1
                else if fsw_byte is 13 then
                    if fsw_pos + 1 is greater than or equal to total or bytes[fsw_pos + 1] is not 10 then
                        if fsw_pending is greater than 0 then
                            _dtp_charge_active(fsw_pending)
                        end
                        give back ["bad", fsw_pos]
                    end
                    set fsw_pos to fsw_pos + 2
                    set fsw_pending to fsw_pending + 2
                else
                    set fsw_stop to yes
                    break
                end
                if fsw_pending is greater than or equal to 512 then
                    _dtp_charge_active(fsw_pending)
                    set fsw_pending to 0
                end
            end
            if fsw_stop is yes then
                break
            end
        end
        if fsw_pending is greater than 0 then
            _dtp_charge_active(fsw_pending)
        end
        give back ["ok", fsw_pos]
    end

    to _dtp_skip_spaces(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_skip_spaces_internal()
    end

    to _dtp_skip_spaces_internal()
        set ss_res to _dtp_fast_skip_text_whitespace(_dtp_source, _dtp_total, _dtp_pos, no)
        set _dtp_pos to ss_res[1]
    end

    to _dtp_skip_comment(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set sc_source to _dtp_source
        set sc_bytes to _dtp_source_bytes
        set sc_total to _dtp_total
        set sc_pos to _dtp_pos
        set sc_has_hash to no
        set sc_work to 0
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
                            set sc_work to sc_work + 1
                            set sc_pos to sc_pos + 1
                        end
                    end
                end
            end
            set _dtp_pos to sc_pos
            _dtp_charge_active(sc_work)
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
                        set sc_work to sc_work + 1
                        set sc_pos to sc_pos + 1
                    end
                end
            end
        end
        set _dtp_pos to sc_pos
        _dtp_charge_active(sc_work)
    end

    to _dtp_skip_document_space(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_skip_document_space_internal()
    end

    to _dtp_skip_document_space_internal()
        if _dtp_ascii_source is yes then
            if _dtp_pos is less than 0 or _dtp_pos is greater than or equal to _dtp_total then
                give back nothing
            end
            set sd_first to _dtp_source_bytes[_dtp_pos]
            if sd_first is not 32 and sd_first is not 9 and sd_first is not 10 and sd_first is not 13 and sd_first is not 35 then
                give back nothing
            end
            set sd_bytes to _dtp_source_bytes
            set sd_total to _dtp_total
            set sd_pos to _dtp_pos
            set sd_running to yes
            while sd_running is yes
                if sd_pos is less than 0 or sd_pos is greater than or equal to sd_total then
                    set sd_running to no
                else if sd_bytes[sd_pos] is 35 then
                    set _dtp_pos to sd_pos
                    _dtp_skip_comment(_dtp_capability_secret, _dtp_call_token)
                    set sd_pos to _dtp_pos
                else
                    set sd_res to _dtp_fast_skip_ascii_whitespace(sd_bytes, sd_total, sd_pos)
                    if sd_res[0] is "bad" then
                        set _dtp_pos to sd_res[1]
                        _dtp_fail("a carriage return must be followed by a line feed")
                    end
                    if sd_res[1] is sd_pos then
                        set sd_running to no
                    else
                        set sd_pos to sd_res[1]
                    end
                end
            end
            set _dtp_pos to sd_pos
            give back nothing
        end
        set sd_source to _dtp_source
        set sd_total to _dtp_total
        set sd_pos to _dtp_pos
        set sd_running to yes
        while sd_running is yes
            if sd_pos is less than 0 or sd_pos is greater than or equal to sd_total then
                set sd_running to no
            else if text.slice(sd_source, sd_pos, 1) is "#" then
                set _dtp_pos to sd_pos
                _dtp_skip_comment(_dtp_capability_secret, _dtp_call_token)
                set sd_pos to _dtp_pos
            else
                set sd_res to _dtp_fast_skip_text_whitespace(sd_source, sd_total, sd_pos, yes)
                if sd_res[0] is "bad" then
                    set _dtp_pos to sd_res[1]
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                if sd_res[1] is sd_pos then
                    set sd_running to no
                else
                    set sd_pos to sd_res[1]
                end
            end
        end
        set _dtp_pos to sd_pos
        give back nothing
    end

    to _dtp_finish_line(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_finish_line_internal()
    end

    to _dtp_finish_line_internal()
        if _dtp_ascii_source is yes and _dtp_pos is greater than or equal to 0 and _dtp_pos is less than _dtp_total then
            if _dtp_source_bytes[_dtp_pos] is 10 then
                set _dtp_pos to _dtp_pos + 1
                give back nothing
            end
        end
        set fl_source to _dtp_source
        set fl_bytes to _dtp_source_bytes
        set fl_total to _dtp_total
        set fl_pos to _dtp_pos
        set fl_work to 0
        if _dtp_ascii_source is yes then
            while fl_pos is greater than or equal to 0 and fl_pos is less than fl_total
                set fl_byte to fl_bytes[fl_pos]
                if fl_byte is not 32 and fl_byte is not 9 then
                    break
                end
                set fl_work to fl_work + 1
                set fl_pos to fl_pos + 1
            end
            _dtp_charge_active(fl_work)
            set fl_is_comment to no
            if fl_pos is greater than or equal to 0 and fl_pos is less than fl_total then
                if fl_bytes[fl_pos] is 35 then
                    set fl_is_comment to yes
                end
            end
            if fl_is_comment is yes then
                set _dtp_pos to fl_pos
                _dtp_skip_comment(_dtp_capability_secret, _dtp_call_token)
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
                set fl_work to fl_work + 1
                set fl_pos to fl_pos + 1
            else
                break
            end
        end
        _dtp_charge_active(fl_work)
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
            _dtp_skip_comment(_dtp_capability_secret, _dtp_call_token)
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
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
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
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back bytes.text([8])
        end
        if pe_character is "t" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back bytes.text([9])
        end
        if pe_character is "n" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back bytes.text([10])
        end
        if pe_character is "f" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back bytes.text([12])
        end
        if pe_character is "r" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back bytes.text([13])
        end
        if pe_character is "\"" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back "\""
        end
        if pe_character is "\\" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back "\\"
        end
        if pe_character is "u" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back _dtp_unicode_text(_dtp_read_hex(4))
        end
        if pe_character is "U" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            give back _dtp_unicode_text(_dtp_read_hex(8))
        end
        _dtp_fail("invalid escape sequence")
        give back ""
    end

    to _dtp_parse_basic_string(limit, limit_reason, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if _dtp_ascii_source is yes then
            set bsa_bytes to _dtp_source_bytes
            set bsa_total to _dtp_total
            set bsa_start to _dtp_pos + 1
            set bsa_pos to bsa_start
            set bsa_escape to no
            set bsa_work to 0
            while bsa_pos is less than bsa_total
                set bsa_work to bsa_work + 1
                if bsa_work is greater than or equal to 4096 then
                    _dtp_charge_active(bsa_work)
                    set bsa_work to 0
                end
                set bsa_byte to bsa_bytes[bsa_pos]
                if bsa_byte is 34 then
                    if bsa_pos - bsa_start is greater than limit then
                        set _dtp_pos to bsa_start + limit
                        _dtp_charge_active(bsa_work)
                        _dtp_fail(limit_reason)
                    end
                    set bsa_text to text.slice(_dtp_source, bsa_start, bsa_pos - bsa_start)
                    set _dtp_pos to bsa_pos + 1
                    _dtp_charge_active(bsa_work)
                    give back bsa_text
                end
                if bsa_byte is 92 then
                    set bsa_escape to yes
                    set bsa_pos to bsa_total
                else if bsa_byte is 10 or bsa_byte is 13 then
                    set _dtp_pos to bsa_pos
                    _dtp_charge_active(bsa_work)
                    _dtp_fail("a basic string cannot contain a newline")
                else if (bsa_byte is less than 32 and bsa_byte is not 9) or bsa_byte is 127 then
                    set _dtp_pos to bsa_pos
                    _dtp_charge_active(bsa_work)
                    _dtp_fail("a basic string cannot contain a raw control character")
                else
                    if bsa_pos - bsa_start is greater than or equal to limit then
                        set _dtp_pos to bsa_pos
                        _dtp_charge_active(bsa_work)
                        _dtp_fail(limit_reason)
                    end
                    set bsa_pos to bsa_pos + 1
                end
            end
            _dtp_charge_active(bsa_work)
            if bsa_escape is no then
                set _dtp_pos to bsa_pos
                _dtp_fail("unterminated basic string")
            end
        end
        set bs_source to _dtp_source
        set bs_total to _dtp_total
        set bs_pos to _dtp_pos + 1
        set bs_parts to []
        set bs_run_start to bs_pos
        set bs_size to 0
        set bs_work to 0
        set bs_running to yes
        while bs_running is yes
            if bs_pos is less than 0 or bs_pos is greater than or equal to bs_total then
                set _dtp_pos to bs_pos
                _dtp_charge_active(bs_work)
                _dtp_fail("unterminated basic string")
            end
            set bs_work to bs_work + 1
            if bs_work is greater than or equal to 4096 then
                _dtp_charge_active(bs_work)
                set bs_work to 0
            end
            set bs_character to text.slice(bs_source, bs_pos, 1)
            if bs_character is "\"" then
                if bs_pos is greater than bs_run_start then
                    append("bs_parts", text.slice(bs_source, bs_run_start, bs_pos - bs_run_start))
                end
                set bs_pos to bs_pos + 1
                set bs_running to no
            else if bs_character is "\\" then
                if bs_pos is greater than bs_run_start then
                    append("bs_parts", text.slice(bs_source, bs_run_start, bs_pos - bs_run_start))
                end
                _dtp_charge_active(bs_work)
                set bs_work to 0
                set bs_pos to bs_pos + 1
                set _dtp_pos to bs_pos
                set bs_escaped to _dtp_parse_escape()
                set bs_size to bs_size + _dtp_byte_len(bs_escaped)
                if bs_size is greater than limit then
                    set _dtp_pos to bs_pos
                    _dtp_fail(limit_reason)
                end
                append("bs_parts", bs_escaped)
                set bs_pos to _dtp_pos
                set bs_run_start to bs_pos
            else if bs_character is "\n" or bs_character is "\r" then
                set _dtp_pos to bs_pos
                _dtp_charge_active(bs_work)
                _dtp_fail("a basic string cannot contain a newline")
            else if text.index_of(_dtp_forbidden_controls, bs_character) is not nothing then
                set _dtp_pos to bs_pos
                _dtp_charge_active(bs_work)
                _dtp_fail("a basic string cannot contain a raw control character")
            else
                set bs_size to bs_size + _dtp_char_size_at(bs_pos)
                if bs_size is greater than limit then
                    set _dtp_pos to bs_pos
                    _dtp_charge_active(bs_work)
                    _dtp_fail(limit_reason)
                end
                set bs_pos to bs_pos + 1
            end
        end
        set _dtp_pos to bs_pos
        _dtp_charge_active(bs_work)
        give back text.join(bs_parts, "")
    end

    to _dtp_parse_literal_string(limit, limit_reason, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set ls_source to _dtp_source
        set ls_total to _dtp_total
        set ls_start to _dtp_pos + 1
        set ls_pos to ls_start
        set ls_size to 0
        set ls_work to 0
        set ls_running to yes
        while ls_running is yes
            if ls_pos is less than 0 or ls_pos is greater than or equal to ls_total then
                set _dtp_pos to ls_pos
                _dtp_charge_active(ls_work)
                _dtp_fail("unterminated literal string")
            end
            set ls_chunk_chars to ls_total - ls_pos
            if ls_chunk_chars is greater than 4096 then
                set ls_chunk_chars to 4096
            end
            set ls_chunk_text to text.slice(ls_source, ls_pos, ls_chunk_chars)
            set ls_chunk_bytes to might fail bytes.from_text(ls_chunk_text)
            if ls_chunk_bytes is nothing then
                _dtp_fail("source is not valid UTF-8")
            end
            set ls_chunk_bytes_len to length(ls_chunk_bytes)
            if ls_size + ls_chunk_bytes_len is greater than limit then
                // Bounded per-character fallback only for the final chunk
                // crossing the byte cap, keeping exact failure position.
                set ls_fb to 0
                while ls_fb is less than ls_chunk_chars
                    set ls_fb_char to text.slice(ls_chunk_text, ls_fb, 1)
                    if ls_fb_char is "'" then
                        set _dtp_pos to ls_pos + ls_fb + 1
                        _dtp_charge_active(ls_work + ls_fb + 1)
                        give back text.slice(ls_source, ls_start, ls_pos + ls_fb - ls_start)
                    else if ls_fb_char is "\n" or ls_fb_char is "\r" then
                        set _dtp_pos to ls_pos + ls_fb
                        _dtp_charge_active(ls_work + ls_fb + 1)
                        _dtp_fail("a literal string cannot contain a newline")
                    else if text.index_of(_dtp_forbidden_controls, ls_fb_char) is not nothing then
                        set _dtp_pos to ls_pos + ls_fb
                        _dtp_charge_active(ls_work + ls_fb + 1)
                        _dtp_fail("a literal string cannot contain a raw control character")
                    end
                    set ls_size to ls_size + _dtp_byte_len(ls_fb_char)
                    if ls_size is greater than limit then
                        set _dtp_pos to ls_pos + ls_fb
                        _dtp_charge_active(ls_work + ls_fb + 1)
                        _dtp_fail(limit_reason)
                    end
                    set ls_fb to ls_fb + 1
                end
            end
            set ls_bi to 0
            set ls_ci to 0
            while ls_bi is less than ls_chunk_bytes_len
                set ls_byte to ls_chunk_bytes[ls_bi]
                if ls_byte is less than 128 or ls_byte is greater than 191 then
                    if ls_byte is 39 then
                        set ls_abs to ls_pos + ls_ci
                        set _dtp_pos to ls_abs + 1
                        _dtp_charge_active(ls_work + ls_ci + 1)
                        if ls_abs is greater than ls_start then
                            give back text.slice(ls_source, ls_start, ls_abs - ls_start)
                        end
                        give back ""
                    else if ls_byte is 10 or ls_byte is 13 then
                        set _dtp_pos to ls_pos + ls_ci
                        _dtp_charge_active(ls_work + ls_ci + 1)
                        _dtp_fail("a literal string cannot contain a newline")
                    else if (ls_byte is less than 32 and ls_byte is not 9) or ls_byte is 127 then
                        set _dtp_pos to ls_pos + ls_ci
                        _dtp_charge_active(ls_work + ls_ci + 1)
                        _dtp_fail("a literal string cannot contain a raw control character")
                    end
                    set ls_ci to ls_ci + 1
                end
                set ls_bi to ls_bi + 1
            end
            set ls_pos to ls_pos + ls_chunk_chars
            set ls_size to ls_size + ls_chunk_bytes_len
            set ls_work to ls_work + ls_chunk_chars
            _dtp_charge_active(ls_work)
            set ls_work to 0
        end
        give back ""
    end

    to _dtp_try_line_continuation(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if _dtp_ascii_source is yes then
            // Fast byte-index path for the common ASCII case: continuation
            // whitespace runs can span hundreds of kilobytes and must be
            // charged without per-character text slicing.
            set lc_bytes to _dtp_source_bytes
            set lc_total to _dtp_total
            set lc_look to _dtp_pos
            set lc_work to 0
            while lc_look is less than lc_total
                set lc_byte to lc_bytes[lc_look]
                if lc_byte is 32 or lc_byte is 9 then
                    set lc_look to lc_look + 1
                    set lc_work to lc_work + 1
                else
                    break
                end
            end
            if lc_look is greater than or equal to lc_total then
                _dtp_charge_active(lc_work)
                give back no
            end
            set lc_byte to lc_bytes[lc_look]
            if lc_byte is not 10 and lc_byte is not 13 then
                _dtp_charge_active(lc_work)
                give back no
            end
            if lc_byte is 13 then
                if lc_look + 1 is greater than or equal to lc_total or lc_bytes[lc_look + 1] is not 10 then
                    set _dtp_pos to lc_look + 1
                    _dtp_charge_active(lc_work)
                    _dtp_fail("a carriage return must be followed by a line feed")
                end
                set lc_look to lc_look + 2
                set lc_work to lc_work + 2
            else
                set lc_look to lc_look + 1
                set lc_work to lc_work + 1
            end
            set lc_running to yes
            while lc_running is yes and lc_look is less than lc_total
                set lc_byte to lc_bytes[lc_look]
                if lc_byte is 32 or lc_byte is 9 or lc_byte is 10 then
                    set lc_look to lc_look + 1
                    set lc_work to lc_work + 1
                else if lc_byte is 13 then
                    if lc_look + 1 is greater than or equal to lc_total or lc_bytes[lc_look + 1] is not 10 then
                        set _dtp_pos to lc_look + 1
                        _dtp_charge_active(lc_work)
                        _dtp_fail("a carriage return must be followed by a line feed")
                    end
                    set lc_look to lc_look + 2
                    set lc_work to lc_work + 2
                else
                    set lc_running to no
                end
            end
            set _dtp_pos to lc_look
            _dtp_charge_active(lc_work)
            give back yes
        end
        // Non-ASCII source path: work directly against character indexes
        // instead of paying _dtp_peek/_dtp_advance calls per skipped byte.
        set lc_source to _dtp_source
        set lc_total to _dtp_total
        set lc_look to _dtp_pos
        set lc_work to 0
        while lc_look is less than lc_total
            set lc_character to text.slice(lc_source, lc_look, 1)
            if lc_character is " " or lc_character is "\t" then
                set lc_look to lc_look + 1
                set lc_work to lc_work + 1
            else
                break
            end
        end
        if lc_look is greater than or equal to lc_total then
            _dtp_charge_active(lc_work)
            give back no
        end
        set lc_character to text.slice(lc_source, lc_look, 1)
        if lc_character is not "\n" and lc_character is not "\r" then
            _dtp_charge_active(lc_work)
            give back no
        end
        set _dtp_pos to lc_look
        set lc_before_newline to _dtp_pos
        _dtp_consume_newline()
        set lc_work to lc_work + (_dtp_pos - lc_before_newline)
        set lc_look to _dtp_pos
        set lc_running to yes
        while lc_running is yes
            if lc_look is greater than or equal to lc_total then
                set lc_running to no
            else
                set lc_character to text.slice(lc_source, lc_look, 1)
                if lc_character is " " or lc_character is "\t" or lc_character is "\n" then
                    set lc_look to lc_look + 1
                    set lc_work to lc_work + 1
                else if lc_character is "\r" then
                    if lc_look + 1 is greater than or equal to lc_total or text.slice(lc_source, lc_look + 1, 1) is not "\n" then
                        set _dtp_pos to lc_look
                        _dtp_charge_active(lc_work)
                        _dtp_fail("a carriage return must be followed by a line feed")
                    end
                    set lc_look to lc_look + 2
                    set lc_work to lc_work + 2
                else
                    set lc_running to no
                end
            end
        end
        set _dtp_pos to lc_look
        _dtp_charge_active(lc_work)
        give back yes
    end

    to _dtp_parse_multiline_basic()
        _dtp_advance(3, _dtp_capability_secret, _dtp_call_token)
        if _dtp_peek() is "\r" then
            _dtp_consume_newline()
        else if _dtp_peek() is "\n" then
            _dtp_consume_newline()
        end
        set mb_source to _dtp_source
        set mb_total to _dtp_total
        set mb_pos to _dtp_pos
        set mb_parts to []
        set mb_run_start to mb_pos
        set mb_size to 0
        set mb_work to 0
        set mb_running to yes
        while mb_running is yes
            if mb_pos is less than 0 or mb_pos is greater than or equal to mb_total then
                set _dtp_pos to mb_total
                _dtp_charge_active(mb_work)
                _dtp_fail("unterminated multiline basic string")
            end
            set mb_chunk_chars to mb_total - mb_pos
            if mb_chunk_chars is greater than 4096 then
                set mb_chunk_chars to 4096
            end
            set mb_chunk_text to text.slice(mb_source, mb_pos, mb_chunk_chars)
            set mb_chunk_bytes to might fail bytes.from_text(mb_chunk_text)
            if mb_chunk_bytes is nothing then
                _dtp_fail("source is not valid UTF-8")
            end
            set mb_chunk_bytes_len to length(mb_chunk_bytes)
            set mb_bi to 0
            set mb_ci to 0
            set mb_found to no
            while mb_bi is less than mb_chunk_bytes_len
                set mb_byte to mb_chunk_bytes[mb_bi]
                if mb_byte is less than 128 or mb_byte is greater than 191 then
                    if mb_byte is 34 or mb_byte is 92 or mb_byte is 13 or (mb_byte is less than 32 and mb_byte is not 9 and mb_byte is not 10) or mb_byte is 127 then
                        set mb_found to yes
                        break
                    end
                    set mb_ci to mb_ci + 1
                end
                set mb_bi to mb_bi + 1
            end
            if mb_found is no then
                set mb_size to mb_size + mb_chunk_bytes_len
                if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                    set _dtp_pos to mb_pos + mb_chunk_chars
                    _dtp_charge_active(mb_work)
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                set mb_pos to mb_pos + mb_chunk_chars
                _dtp_charge_active(mb_chunk_chars)
            else
                set mb_abs to mb_pos + mb_ci
                if mb_abs is greater than mb_run_start then
                    append("mb_parts", text.slice(mb_source, mb_run_start, mb_abs - mb_run_start))
                end
                set mb_size to mb_size + mb_bi
                if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                    set _dtp_pos to mb_abs
                    _dtp_charge_active(mb_work)
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                _dtp_charge_active(mb_work + mb_ci + 1)
                set mb_work to 0
                set _dtp_pos to mb_abs
                if mb_byte is 34 then
                    set mb_count to 0
                    set mb_quote_running to yes
                    while mb_quote_running is yes
                        if mb_count is greater than or equal to 6 then
                            set mb_quote_running to no
                        else if _dtp_peek_at(mb_count) is "\"" then
                            set mb_count to mb_count + 1
                        else
                            set mb_quote_running to no
                        end
                    end
                    if mb_count is greater than 5 then
                        _dtp_charge_active(mb_count)
                        _dtp_fail("a multiline basic string cannot contain more than two quotes before its closing delimiter")
                    end
                    if mb_count is greater than or equal to 3 then
                        set mb_extra to mb_count - 3
                        if mb_extra is greater than 0 then
                            set mb_size to mb_size + mb_extra
                            if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                                _dtp_fail("TOML string exceeds maximum supported length")
                            end
                            append("mb_parts", text.slice(mb_source, _dtp_pos, mb_extra))
                        end
                        _dtp_advance(mb_count, _dtp_capability_secret, _dtp_call_token)
                        set mb_running to no
                    else
                        set mb_size to mb_size + mb_count
                        if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                            _dtp_fail("TOML string exceeds maximum supported length")
                        end
                        append("mb_parts", text.slice(mb_source, _dtp_pos, mb_count))
                        _dtp_advance(mb_count, _dtp_capability_secret, _dtp_call_token)
                    end
                    _dtp_charge_active(mb_count)
                else if mb_byte is 92 then
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                    if _dtp_try_line_continuation(_dtp_capability_secret, _dtp_call_token) is no then
                        set mb_escaped to _dtp_parse_escape()
                        set mb_size to mb_size + _dtp_byte_len(mb_escaped)
                        if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                            _dtp_fail("TOML string exceeds maximum supported length")
                        end
                        append("mb_parts", mb_escaped)
                    end
                else if mb_byte is 13 then
                    if _dtp_peek_at(1) is not "\n" then
                        _dtp_fail("a carriage return must be followed by a line feed")
                    end
                    set mb_size to mb_size + 1
                    if mb_size is greater than DTP_MAX_SOURCE_LENGTH then
                        _dtp_fail("TOML string exceeds maximum supported length")
                    end
                    append("mb_parts", "\n")
                    _dtp_advance(2, _dtp_capability_secret, _dtp_call_token)
                else
                    _dtp_fail("a multiline basic string cannot contain a raw control character")
                end
                set mb_pos to _dtp_pos
                if mb_running is yes then
                    set mb_run_start to mb_pos
                end
            end
        end
        _dtp_charge_active(mb_work)
        give back text.join(mb_parts, "")
    end

    to _dtp_parse_multiline_literal()
        _dtp_advance(3, _dtp_capability_secret, _dtp_call_token)
        if _dtp_peek() is "\r" then
            _dtp_consume_newline()
        else if _dtp_peek() is "\n" then
            _dtp_consume_newline()
        end
        set ml_source to _dtp_source
        set ml_total to _dtp_total
        set ml_pos to _dtp_pos
        set ml_parts to []
        set ml_run_start to ml_pos
        set ml_size to 0
        set ml_work to 0
        set ml_running to yes
        while ml_running is yes
            if ml_pos is less than 0 or ml_pos is greater than or equal to ml_total then
                set _dtp_pos to ml_total
                _dtp_charge_active(ml_work)
                _dtp_fail("unterminated multiline literal string")
            end
            set ml_chunk_chars to ml_total - ml_pos
            if ml_chunk_chars is greater than 4096 then
                set ml_chunk_chars to 4096
            end
            set ml_chunk_text to text.slice(ml_source, ml_pos, ml_chunk_chars)
            set ml_chunk_bytes to might fail bytes.from_text(ml_chunk_text)
            if ml_chunk_bytes is nothing then
                _dtp_fail("source is not valid UTF-8")
            end
            set ml_chunk_bytes_len to length(ml_chunk_bytes)
            set ml_bi to 0
            set ml_ci to 0
            set ml_found to no
            while ml_bi is less than ml_chunk_bytes_len
                set ml_byte to ml_chunk_bytes[ml_bi]
                if ml_byte is less than 128 or ml_byte is greater than 191 then
                    if ml_byte is 39 or ml_byte is 13 or (ml_byte is less than 32 and ml_byte is not 9 and ml_byte is not 10) or ml_byte is 127 then
                        set ml_found to yes
                        break
                    end
                    set ml_ci to ml_ci + 1
                end
                set ml_bi to ml_bi + 1
            end
            if ml_found is no then
                set ml_size to ml_size + ml_chunk_bytes_len
                if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                    set _dtp_pos to ml_pos + ml_chunk_chars
                    _dtp_charge_active(ml_work)
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                set ml_pos to ml_pos + ml_chunk_chars
                _dtp_charge_active(ml_chunk_chars)
            else
                set ml_abs to ml_pos + ml_ci
                if ml_abs is greater than ml_run_start then
                    append("ml_parts", text.slice(ml_source, ml_run_start, ml_abs - ml_run_start))
                end
                set ml_size to ml_size + ml_bi
                if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                    set _dtp_pos to ml_abs
                    _dtp_charge_active(ml_work)
                    _dtp_fail("TOML string exceeds maximum supported length")
                end
                _dtp_charge_active(ml_work + ml_ci + 1)
                set ml_work to 0
                set _dtp_pos to ml_abs
                if ml_byte is 39 then
                    set ml_count to 0
                    set ml_quote_running to yes
                    while ml_quote_running is yes
                        if ml_count is greater than or equal to 6 then
                            set ml_quote_running to no
                        else if _dtp_peek_at(ml_count) is "'" then
                            set ml_count to ml_count + 1
                        else
                            set ml_quote_running to no
                        end
                    end
                    if ml_count is greater than 5 then
                        _dtp_charge_active(ml_count)
                        _dtp_fail("a multiline literal string cannot contain more than two quotes before its closing delimiter")
                    end
                    if ml_count is greater than or equal to 3 then
                        set ml_extra to ml_count - 3
                        if ml_extra is greater than 0 then
                            set ml_size to ml_size + ml_extra
                            if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                                _dtp_fail("TOML string exceeds maximum supported length")
                            end
                            append("ml_parts", text.slice(ml_source, _dtp_pos, ml_extra))
                        end
                        _dtp_advance(ml_count, _dtp_capability_secret, _dtp_call_token)
                        set ml_running to no
                    else
                        set ml_size to ml_size + ml_count
                        if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                            _dtp_fail("TOML string exceeds maximum supported length")
                        end
                        append("ml_parts", text.slice(ml_source, _dtp_pos, ml_count))
                        _dtp_advance(ml_count, _dtp_capability_secret, _dtp_call_token)
                    end
                    _dtp_charge_active(ml_count)
                else if ml_byte is 13 then
                    if _dtp_peek_at(1) is not "\n" then
                        _dtp_fail("a carriage return must be followed by a line feed")
                    end
                    set ml_size to ml_size + 1
                    if ml_size is greater than DTP_MAX_SOURCE_LENGTH then
                        _dtp_fail("TOML string exceeds maximum supported length")
                    end
                    append("ml_parts", "\n")
                    _dtp_advance(2, _dtp_capability_secret, _dtp_call_token)
                else
                    _dtp_fail("a multiline literal string cannot contain a raw control character")
                end
                set ml_pos to _dtp_pos
                if ml_running is yes then
                    set ml_run_start to ml_pos
                end
            end
        end
        _dtp_charge_active(ml_work)
        give back text.join(ml_parts, "")
    end

    to _dtp_check_key_size(key)
        if _dtp_byte_len(key) is greater than DTP_MAX_KEY_LENGTH then
            _dtp_fail("TOML key exceeds maximum supported length")
        end
        give back key
    end

    to _dtp_parse_key(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set pk_character to _dtp_peek()
        if pk_character is "\"" then
            if _dtp_starts_with_text("\"\"\"") then
                _dtp_fail("a key cannot be a multiline string")
            end
            give back _dtp_check_key_size(_dtp_parse_basic_string(DTP_MAX_KEY_LENGTH, "TOML key exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token))
        end
        if pk_character is "'" then
            if _dtp_starts_with_text("'''") then
                _dtp_fail("a key cannot be a multiline string")
            end
            give back _dtp_check_key_size(_dtp_parse_literal_string(DTP_MAX_KEY_LENGTH, "TOML key exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token))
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

    to _dtp_parse_key_path_ascii_fast()
        // Inline scanner for the common ASCII bare-key dotted path. Returns
        // nothing without retaining mutations when any quoted/spaced/edge
        // form is encountered so the general parser owns exact diagnostics.
        set kpf_start_pos to _dtp_pos
        set kpf_start_work to _dtp_parse_work
        set kpf_bytes to _dtp_source_bytes
        set kpf_total to _dtp_total
        set kpf_pos to _dtp_pos
        if kpf_pos is less than 0 or kpf_pos is greater than or equal to kpf_total then
            give back nothing
        end
        set kpf_path to []
        set kpf_running to yes
        while kpf_running is yes
            set kpf_spaces to 0
            while kpf_pos is less than kpf_total
                set kpf_byte to kpf_bytes[kpf_pos]
                if kpf_byte is 32 or kpf_byte is 9 then
                    set kpf_spaces to kpf_spaces + 1
                    set kpf_pos to kpf_pos + 1
                else
                    break
                end
            end
            if kpf_spaces is greater than 0 then
                _dtp_charge_active(kpf_spaces)
            end
            if kpf_pos is greater than or equal to kpf_total then
                set _dtp_pos to kpf_start_pos
                set _dtp_parse_work to kpf_start_work
                give back nothing
            end
            set kpf_byte to kpf_bytes[kpf_pos]
            if not ((kpf_byte is greater than or equal to 48 and kpf_byte is less than or equal to 57) or (kpf_byte is greater than or equal to 65 and kpf_byte is less than or equal to 90) or (kpf_byte is greater than or equal to 97 and kpf_byte is less than or equal to 122) or kpf_byte is 95 or kpf_byte is 45) then
                set _dtp_pos to kpf_start_pos
                set _dtp_parse_work to kpf_start_work
                give back nothing
            end
            _dtp_charge_active(1)
            set kpf_key_start to kpf_pos
            while kpf_pos is less than kpf_total
                set kpf_byte to kpf_bytes[kpf_pos]
                if (kpf_byte is greater than or equal to 48 and kpf_byte is less than or equal to 57) or (kpf_byte is greater than or equal to 65 and kpf_byte is less than or equal to 90) or (kpf_byte is greater than or equal to 97 and kpf_byte is less than or equal to 122) or kpf_byte is 95 or kpf_byte is 45 then
                    set kpf_pos to kpf_pos + 1
                else
                    break
                end
            end
            set kpf_key_len to kpf_pos - kpf_key_start
            if kpf_key_len is greater than DTP_MAX_KEY_LENGTH then
                set _dtp_pos to kpf_start_pos
                set _dtp_parse_work to kpf_start_work
                give back nothing
            end
            append("kpf_path", text.slice(_dtp_source, kpf_key_start, kpf_key_len))
            if length(kpf_path) is greater than DTP_MAX_DEPTH then
                set _dtp_pos to kpf_pos
                _dtp_fail("maximum TOML nesting depth exceeded")
            end
            set kpf_spaces to 0
            while kpf_pos is less than kpf_total
                set kpf_byte to kpf_bytes[kpf_pos]
                if kpf_byte is 32 or kpf_byte is 9 then
                    set kpf_spaces to kpf_spaces + 1
                    set kpf_pos to kpf_pos + 1
                else
                    break
                end
            end
            if kpf_spaces is greater than 0 then
                _dtp_charge_active(kpf_spaces)
            end
            if kpf_pos is less than kpf_total and kpf_bytes[kpf_pos] is 46 then
                set kpf_pos to kpf_pos + 1
            else
                set kpf_running to no
            end
        end
        set _dtp_pos to kpf_pos
        give back kpf_path
    end

    to _dtp_parse_key_path(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_parse_key_path_internal()
    end

    to _dtp_parse_key_path_internal()
        if _dtp_ascii_source is yes then
            set kp_fast_path to _dtp_parse_key_path_ascii_fast()
            if kp_fast_path is not nothing then
                give back kp_fast_path
            end
        end
        set kp_path to []
        set kp_running to yes
        while kp_running is yes
            _dtp_charge_active(1)
            _dtp_skip_spaces_internal()
            set kp_key to _dtp_parse_key(_dtp_capability_secret, _dtp_call_token)
            append("kp_path", kp_key)
            _dtp_skip_spaces_internal()
            if _dtp_peek() is "." then
                _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
            else
                set kp_running to no
            end
            if length(kp_path) is greater than DTP_MAX_DEPTH then
                _dtp_fail("maximum TOML nesting depth exceeded")
            end
        end
        give back kp_path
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
        set pbi_parts to _dtp_parse_based_integer_parts(digits, base)
        give back pbi_parts[0]
    end

    to _dtp_parse_based_integer_parts(digits, base)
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
        // integer through binary floating point. Also return the canonical
        // digit run without leading zeros so callers can bound raw metadata
        // for extremely long zero-prefixed spellings.
        give back [bi_exact, bi_clean]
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

    to _dtp_valid_time_with_date(value, offset, date)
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
            if date is nothing then
                // A standalone local time has no date to anchor a leap second.
                if offset is not nothing then
                    give back no
                end
                if vt_hour is not 23 or vt_minute is not 59 then
                    give back no
                end
            else
                // RFC3339 leap seconds occur at 23:59:60 UTC on the last day
                // of June or December. Convert offset date-times to UTC and
                // shift the calendar date before validating both bounds.
                set vt_offset_minutes to 0
                if offset is not nothing and offset is not "Z" and offset is not "z" then
                    if length(offset) is less than 6 then
                        give back no
                    end
                    set vt_offset_hour to to_number(text.slice(offset, 1, 2))
                    set vt_offset_minute to to_number(text.slice(offset, 4, 2))
                    set vt_offset_minutes to vt_offset_hour * 60 + vt_offset_minute
                    if text.slice(offset, 0, 1) is "-" then
                        set vt_offset_minutes to 0 - vt_offset_minutes
                    end
                end
                set vt_utc_minutes to vt_hour * 60 + vt_minute - vt_offset_minutes
                set vt_day_shift to 0
                while vt_utc_minutes is less than 0
                    set vt_utc_minutes to vt_utc_minutes + 1440
                    set vt_day_shift to vt_day_shift - 1
                end
                while vt_utc_minutes is greater than or equal to 1440
                    set vt_utc_minutes to vt_utc_minutes - 1440
                    set vt_day_shift to vt_day_shift + 1
                end
                if vt_utc_minutes is not 23 * 60 + 59 then
                    give back no
                end
                set vt_year to to_number(text.slice(date, 0, 4))
                set vt_month to to_number(text.slice(date, 5, 2))
                set vt_day to to_number(text.slice(date, 8, 2))
                if vt_day_shift is -1 then
                    set vt_day to vt_day - 1
                    if vt_day is less than 1 then
                        set vt_month to vt_month - 1
                        if vt_month is less than 1 then
                            set vt_month to 12
                            set vt_year to vt_year - 1
                        end
                        if vt_year is less than 1 then
                            give back no
                        end
                        set vt_day to _dtp_days_in_month(vt_year, vt_month)
                    end
                else if vt_day_shift is 1 then
                    set vt_day to vt_day + 1
                    if vt_day is greater than _dtp_days_in_month(vt_year, vt_month) then
                        set vt_day to 1
                        set vt_month to vt_month + 1
                        if vt_month is greater than 12 then
                            set vt_month to 1
                            set vt_year to vt_year + 1
                        end
                        if vt_year is greater than 9999 then
                            give back no
                        end
                    end
                else if vt_day_shift is not 0 then
                    give back no
                end
                // RFC3339 grammar permits :60 seconds; preserve historical
                // parser behaviour accepting any valid date at 23:59:60 UTC
                // while still rejecting invalid calendar rollover years above.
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

    to _dtp_valid_time_with_offset(value, offset)
        give back _dtp_valid_time_with_date(value, offset, nothing)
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
        if not _dtp_valid_time_with_date(vdt_local, vdt_offset, vdt_date) then
            give back no
        end
        give back yes
    end

    to _dtp_validate_number_token_cap(token)
        if not is_text(token) then
            _dtp_fail("TOML value token exceeds maximum supported length")
        end
        set ntc_len to length(token)
        if ntc_len is greater than DTP_MAX_TOKEN_LENGTH then
            _dtp_fail("TOML value token exceeds maximum supported length")
        end
        if ntc_len is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
            set ntc_prefix_start to 0
            if starts_with(token, "+") or starts_with(token, "-") then
                set ntc_prefix_start to 1
            end
            set ntc_prefix to lowercase(text.slice(token, ntc_prefix_start, 2))
            if ntc_prefix is not "0x" and ntc_prefix is not "0o" and ntc_prefix is not "0b" then
                // Preserve the established invalid-number diagnostic and
                // bounded excerpt while still rejecting before type-specific
                // parsing or full-token scans can run.
                _dtp_fail("invalid TOML number or date '" + _dtp_excerpt(token) + "': token exceeds maximum supported length")
            end
        end
        give back nothing
    end

    to _dtp_parse_number(token, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_validate_number_token_cap(token)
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
            set pn_based_parts to _dtp_parse_based_integer_parts(text.slice(pn_text, 2, length(pn_text) - 2), 16)
            give back _dtp_wrap("integer", pn_based_parts[0], "0x" + pn_based_parts[1])
        end
        if starts_with(pn_text, "0o") then
            set pn_based_parts to _dtp_parse_based_integer_parts(text.slice(pn_text, 2, length(pn_text) - 2), 8)
            give back _dtp_wrap("integer", pn_based_parts[0], "0o" + pn_based_parts[1])
        end
        if starts_with(pn_text, "0b") then
            set pn_based_parts to _dtp_parse_based_integer_parts(text.slice(pn_text, 2, length(pn_text) - 2), 2)
            give back _dtp_wrap("integer", pn_based_parts[0], "0b" + pn_based_parts[1])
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

    to _dtp_try_ascii_small_integer(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_try_ascii_small_integer_internal()
    end

    to _dtp_try_ascii_small_integer_internal()
        if _dtp_ascii_source is no then
            give back nothing
        end
        set asi_bytes to _dtp_source_bytes
        set asi_total to _dtp_total
        set asi_pos to _dtp_pos
        if asi_pos is less than 0 or asi_pos is greater than or equal to asi_total then
            give back nothing
        end
        set asi_negative to no
        set asi_byte to asi_bytes[asi_pos]
        if asi_byte is 45 then
            set asi_negative to yes
            if asi_pos + 1 is greater than or equal to asi_total then
                give back nothing
            end
            set asi_pos to asi_pos + 1
            set asi_byte to asi_bytes[asi_pos]
        end
        if asi_byte is 48 then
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
        set asi_value to 0
        while asi_pos is less than asi_total
            set asi_byte to asi_bytes[asi_pos]
            if asi_byte is less than 48 or asi_byte is greater than 57 then
                break
            end
            set asi_digits to asi_digits + 1
            if asi_digits is greater than 15 then
                give back nothing
            end
            set asi_value to asi_value * 10 + (asi_byte - 48)
            set asi_pos to asi_pos + 1
        end
        if asi_pos is less than asi_total then
            set asi_byte to asi_bytes[asi_pos]
            if asi_byte is not 32 and asi_byte is not 9 and asi_byte is not 10 and asi_byte is not 13 and asi_byte is not 44 and asi_byte is not 93 and asi_byte is not 125 and asi_byte is not 35 then
                give back nothing
            end
        end
        set _dtp_pos to asi_pos
        if asi_negative is yes then
            if asi_digits is 1 and asi_value is 0 then
                give back _dtp_wrap("integer", _dtp_exact_integer("-0"), "-0")
            end
            give back 0 - asi_value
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

    to _dtp_parse_scalar_token(token, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
        _dtp_validate_number_token_cap(token)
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
        give back _dtp_parse_number(token, _dtp_capability_secret, _dtp_call_token)
    end

    to _dtp_skip_collection_space(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if _dtp_ascii_source is yes then
            set cs_bytes to _dtp_source_bytes
            set cs_total to _dtp_total
            set cs_pos to _dtp_pos
            set cs_running to yes
            while cs_running is yes
                if cs_pos is less than 0 or cs_pos is greater than or equal to cs_total then
                    set cs_running to no
                else if cs_bytes[cs_pos] is 35 then
                    set _dtp_pos to cs_pos
                    _dtp_skip_comment(_dtp_capability_secret, _dtp_call_token)
                    set cs_pos to _dtp_pos
                else
                    set cs_res to _dtp_fast_skip_ascii_whitespace(cs_bytes, cs_total, cs_pos)
                    if cs_res[0] is "bad" then
                        set _dtp_pos to cs_res[1]
                        _dtp_fail("a carriage return must be followed by a line feed")
                    end
                    if cs_res[1] is cs_pos then
                        set cs_running to no
                    else
                        set cs_pos to cs_res[1]
                    end
                end
            end
            set _dtp_pos to cs_pos
            give back nothing
        end
        set cs_running to yes
        while cs_running is yes
            set cs_res to _dtp_fast_skip_text_whitespace(_dtp_source, _dtp_total, _dtp_pos, yes)
            if cs_res[0] is "bad" then
                set _dtp_pos to cs_res[1]
                _dtp_fail("a carriage return must be followed by a line feed")
            end
            set _dtp_pos to cs_res[1]
            if _dtp_pos is less than _dtp_total then
                if text.slice(_dtp_source, _dtp_pos, 1) is "#" then
                    _dtp_skip_comment(_dtp_capability_secret, _dtp_call_token)
                else
                    set cs_running to no
                end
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

    to _dtp_scan_bare_token(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set sb_start to _dtp_pos
        set sb_pos to _dtp_pos
        set sb_total to _dtp_total
        set sb_source to _dtp_source
        set sb_size to 0
        set sb_pending to 0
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
                        set sb_pending to sb_pending + 1
                        if sb_pending is greater than or equal to 1024 then
                            _dtp_charge_active(sb_pending)
                            set sb_pending to 0
                        end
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
                            set sb_pending to sb_pending + 1
                            if sb_pending is greater than or equal to 1024 then
                                _dtp_charge_active(sb_pending)
                                set sb_pending to 0
                            end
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
            if sb_pending is greater than 0 then
                _dtp_charge_active(sb_pending)
                set sb_pending to 0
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
                        set sb_date_space_size to _dtp_char_size_at(sb_pos)
                        set sb_size to sb_size + sb_date_space_size
                        set sb_pending to sb_pending + sb_date_space_size
                        if sb_pending is greater than or equal to 1024 then
                            _dtp_charge_active(sb_pending)
                            set sb_pending to 0
                        end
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
                    set sb_char_size to _dtp_char_size_at(sb_pos)
                    set sb_size to sb_size + sb_char_size
                    set sb_pending to sb_pending + sb_char_size
                    if sb_pending is greater than or equal to 1024 then
                        _dtp_charge_active(sb_pending)
                        set sb_pending to 0
                    end
                    if sb_size is greater than DTP_MAX_TOKEN_LENGTH then
                        set _dtp_pos to sb_pos
                        _dtp_fail("TOML value token exceeds maximum supported length")
                    end
                    set sb_pos to sb_pos + 1
                end
            end
        end
        if sb_pending is greater than 0 then
            _dtp_charge_active(sb_pending)
            set sb_pending to 0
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

    to _dtp_materialize_items(prefix, item_head, item_count, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_parse_phase()
        if not is_number(item_count) or not _dtp_is_index(item_count) or item_count is greater than DTP_MAX_TRAVERSAL_NODES then
            _dtp_fail("invalid internal TOML state")
        end
        if prefix is not nothing and not is_list(prefix) then
            _dtp_fail("invalid internal TOML state")
        end
        set mi_prefix_len to 0
        if prefix is not nothing then
            set mi_prefix_len to length(prefix)
        end
        if mi_prefix_len is greater than item_count then
            _dtp_fail("invalid internal TOML state")
        end
        set mi_linked_count to item_count - mi_prefix_len
        set mi_reversed to []
        set mi_node to item_head
        set mi_steps to 0
        while mi_steps < mi_linked_count
            if not is_record(mi_node) then
                _dtp_fail("invalid internal TOML state")
            end
            set mi_keys to keys(mi_node)
            if length(mi_keys) is not 2 or not contains(mi_keys, "value") or not contains(mi_keys, "next") then
                _dtp_fail("invalid internal TOML state")
            end
            append("mi_reversed", collections.field(mi_node, "value"))
            set mi_node to collections.field(mi_node, "next")
            set mi_steps to mi_steps + 1
        end
        if mi_node is not nothing then
            _dtp_fail("invalid internal TOML state")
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

    to _dtp_try_flat_int_array(start_depth, fa_start_nodes, fa_start_work)
        // Specialized all-integer flat-array scanner. It performs only local
        // mutations and returns nothing for any pattern outside the simple
        // ASCII unsigned-decimal case so the general parser keeps exact error
        // and fallback behavior for every other value form.
        if _dtp_ascii_source is not yes then
            give back nothing
        end
        set fia_bytes to _dtp_source_bytes
        set fia_total to _dtp_total
        set fia_pos to _dtp_pos
        if fia_pos is less than 0 or fia_pos is greater than or equal to fia_total then
            give back nothing
        end
        if fia_bytes[fia_pos] is not 91 then
            give back nothing
        end
        set fia_pos to fia_pos + 1
        if fia_pos is less than fia_total then
            set fia_byte to fia_bytes[fia_pos]
            if fia_byte is 32 or fia_byte is 9 or fia_byte is 10 or fia_byte is 13 then
                set fia_wres to _dtp_fast_skip_ascii_whitespace(fia_bytes, fia_total, fia_pos)
                if fia_wres[0] is "bad" then
                    give back nothing
                end
                set fia_pos to fia_wres[1]
            end
        end
        if fia_pos is greater than or equal to fia_total then
            give back nothing
        end
        if fia_bytes[fia_pos] is 93 then
            set _dtp_pos to fia_pos + 1
            give back _dtp_flat_result(yes, [], [], fa_start_nodes, fa_start_work)
        end
        if start_depth is greater than DTP_MAX_DEPTH then
            give back nothing
        end
        set fia_work_limit to DTP_MAX_PARSE_WORK - fa_start_work
        set fia_node_limit to DTP_MAX_PARSE_NODES - fa_start_nodes
        set fia_items to []
        set fia_count to 0
        set fia_running to yes
        while fia_running is yes
            if fia_pos is greater than or equal to fia_total then
                give back nothing
            end
            set fia_byte to fia_bytes[fia_pos]
            if fia_byte is less than 48 or fia_byte is greater than 57 then
                give back nothing
            end
            if fia_byte is 48 and fia_pos + 1 is less than fia_total then
                set fia_next to fia_bytes[fia_pos + 1]
                if fia_next is greater than or equal to 48 and fia_next is less than or equal to 57 then
                    give back nothing
                end
            end
            set fia_value to 0
            set fia_digits to 0
            while fia_pos is less than fia_total
                set fia_byte to fia_bytes[fia_pos]
                if fia_byte is less than 48 or fia_byte is greater than 57 then
                    break
                end
                set fia_digits to fia_digits + 1
                if fia_digits is greater than 15 then
                    give back nothing
                end
                set fia_value to fia_value * 10 + (fia_byte - 48)
                set fia_pos to fia_pos + 1
            end
            if fia_pos is greater than or equal to fia_total then
                give back nothing
            end
            set fia_byte to fia_bytes[fia_pos]
            if fia_byte is not 32 and fia_byte is not 9 and fia_byte is not 10 and fia_byte is not 13 and fia_byte is not 44 and fia_byte is not 93 and fia_byte is not 125 and fia_byte is not 35 then
                give back nothing
            end
            set fia_count to fia_count + 1
            if fia_count is greater than fia_work_limit then
                give back nothing
            end
            if fia_count is greater than fia_node_limit then
                give back nothing
            end
            append("fia_items", fia_value)
            if fia_pos is less than fia_total then
                set fia_byte to fia_bytes[fia_pos]
                if fia_byte is 32 or fia_byte is 9 or fia_byte is 10 or fia_byte is 13 then
                    set fia_wres to _dtp_fast_skip_ascii_whitespace(fia_bytes, fia_total, fia_pos)
                    if fia_wres[0] is "bad" then
                        give back nothing
                    end
                    set fia_pos to fia_wres[1]
                end
            end
            if fia_pos is greater than or equal to fia_total then
                give back nothing
            end
            set fia_byte to fia_bytes[fia_pos]
            if fia_byte is 44 then
                set fia_pos to fia_pos + 1
                if fia_pos is less than fia_total then
                    set fia_byte to fia_bytes[fia_pos]
                    if fia_byte is 32 or fia_byte is 9 or fia_byte is 10 or fia_byte is 13 then
                        set fia_wres to _dtp_fast_skip_ascii_whitespace(fia_bytes, fia_total, fia_pos)
                        if fia_wres[0] is "bad" then
                            give back nothing
                        end
                        set fia_pos to fia_wres[1]
                    end
                end
                if fia_pos is greater than or equal to fia_total then
                    give back nothing
                end
                if fia_bytes[fia_pos] is 93 then
                    set fia_pos to fia_pos + 1
                    set fia_running to no
                end
            else if fia_byte is 93 then
                set fia_pos to fia_pos + 1
                set fia_running to no
            else
                give back nothing
            end
        end
        set _dtp_pos to fia_pos
        set _dtp_parse_work to _dtp_parse_work + fia_count
        set _dtp_parse_nodes to _dtp_parse_nodes + fia_count
        give back _dtp_flat_result(yes, fia_items, [], fa_start_nodes, fa_start_work)
    end

    to _dtp_try_flat_array(start_depth)
        // Account for all scalar work/nodes consumed by this speculative
        // attempt and return exact deltas. The caller commits them once
        // through a single ownership boundary; on fallback the returned
        // items are the already-parsed scalar prefix the general parser owns.
        set fa_start_nodes to _dtp_parse_nodes
        set fa_start_work to _dtp_parse_work
        if _dtp_ascii_source is yes then
            set fa_fast to _dtp_try_flat_int_array(start_depth, fa_start_nodes, fa_start_work)
            if fa_fast is not nothing then
                give back fa_fast
            end
        end
        _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
        set fa_items to []
        _dtp_skip_collection_space(_dtp_capability_secret, _dtp_call_token)
        if _dtp_peek() is "]" then
            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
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
            _dtp_charge_active(1)
            set fa_value to nothing
            if fa_character is "\"" then
                if _dtp_starts_with_text("\"\"\"") then
                    set fa_value to _dtp_parse_multiline_basic()
                else
                    set fa_value to _dtp_parse_basic_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token)
                end
            else if fa_character is "'" then
                if _dtp_starts_with_text("'''") then
                    set fa_value to _dtp_parse_multiline_literal()
                else
                    set fa_value to _dtp_parse_literal_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token)
                end
            else
                if _dtp_ascii_source is yes and ((fa_character is "-") or (_dtp_is_digit(fa_character))) then
                    set fa_fast_int to _dtp_try_ascii_small_integer_internal()
                    if fa_fast_int is not nothing then
                        set fa_value to fa_fast_int
                    end
                end
                if fa_value is nothing then
                    set fa_token to _dtp_scan_bare_token(_dtp_capability_secret, _dtp_call_token)
                    if fa_token is "" then
                        _dtp_fail("expected a TOML value")
                    end
                    set fa_value to _dtp_parse_scalar_token(fa_token, _dtp_capability_secret, _dtp_call_token)
                end
            end
            _dtp_node_charge_active()
            append("fa_items", fa_value)
            _dtp_skip_collection_space(_dtp_capability_secret, _dtp_call_token)
            if _dtp_at_end() then
                _dtp_fail("unterminated array")
            end
            if _dtp_peek() is "," then
                _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                _dtp_skip_collection_space(_dtp_capability_secret, _dtp_call_token)
                if _dtp_peek() is "]" then
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                    set fa_running to no
                end
            else if _dtp_peek() is "]" then
                _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                set fa_running to no
            else
                _dtp_fail("expected ',' or ']' in an array")
            end
        end
        give back _dtp_flat_result(yes, fa_items, [], fa_start_nodes, fa_start_work)
    end

    to _dtp_parse_value(start_depth, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_parse_value_internal(start_depth)
    end

    to _dtp_parse_value_internal(start_depth)
        _dtp_skip_spaces_internal()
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
            _dtp_budget_check_active()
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
                give back _dtp_parse_basic_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token)
            end
            if vp_first is "'" then
                if _dtp_starts_with_text("'''") then
                    give back _dtp_parse_multiline_literal()
                end
                give back _dtp_parse_literal_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token)
            end
            if _dtp_ascii_source is yes and ((vp_first is "-") or (_dtp_is_digit(vp_first))) then
                set vp_fast_int to _dtp_try_ascii_small_integer_internal()
                if vp_fast_int is not nothing then
                    give back vp_fast_int
                end
            end
            set vp_fast_token to _dtp_scan_bare_token(_dtp_capability_secret, _dtp_call_token)
            if vp_fast_token is "" then
                _dtp_fail("expected a TOML value")
            end
            give back _dtp_parse_scalar_token(vp_fast_token, _dtp_capability_secret, _dtp_call_token)
        end
        if vp_first is "[" then
            // Adopt the owned scalar prefix into the general array frame;
            // materialization emits it first and linked-tail items after it.
            set vp_stack to collections.deque([{kind: "array", item_head: nothing, item_count: length(fa_prefix_owned), prefix: fa_prefix_owned, table: _dtp_new_builder(_dtp_capability_secret, _dtp_call_token), path: [], depth: start_depth}])
        else
            set vp_stack to collections.deque()
        end

        set vp_result to nothing
        set vp_done to no
        set vp_mode to "value"
        while vp_done is no
            _dtp_charge_active(1)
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
                        _dtp_skip_collection_space(_dtp_capability_secret, _dtp_call_token)
                        if _dtp_peek() is "]" then
                            _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                            set vp_popped to collections.pop_right(vp_stack)
                            set vp_stack to vp_popped.deque
                            set vp_has_value to yes
                            set vp_value to _dtp_materialize_items(vp_top.prefix, vp_top.item_head, vp_top.item_count, _dtp_capability_secret, _dtp_call_token)
                        end
                    else
                        _dtp_skip_spaces_internal()
                    end
                else
                    _dtp_skip_spaces_internal()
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
                        _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                        set vp_stack to collections.push_right(vp_stack, {kind: "array", item_head: nothing, item_count: 0, prefix: [], table: _dtp_new_builder(_dtp_capability_secret, _dtp_call_token), path: [], depth: vp_container_depth})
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
                        _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                        set vp_stack to collections.push_right(vp_stack, {kind: "inline", items: [], table: _dtp_new_builder(_dtp_capability_secret, _dtp_call_token), path: [], depth: vp_container_depth, immutable: _dtp_new_set()})
                        set vp_mode to "inline_key"
                    else if vp_character is "\"" then
                        if _dtp_starts_with_text("\"\"\"") then
                            set vp_value to _dtp_parse_multiline_basic()
                        else
                            set vp_value to _dtp_parse_basic_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token)
                        end
                        set vp_has_value to yes
                    else if vp_character is "'" then
                        if _dtp_starts_with_text("'''") then
                            set vp_value to _dtp_parse_multiline_literal()
                        else
                            set vp_value to _dtp_parse_literal_string(DTP_MAX_SOURCE_LENGTH, "TOML string exceeds maximum supported length", _dtp_capability_secret, _dtp_call_token)
                        end
                        set vp_has_value to yes
                    else
                        set vp_fast_int to nothing
                        if _dtp_ascii_source is yes and ((vp_character is "-") or _dtp_is_digit(vp_character)) then
                            set vp_fast_int to _dtp_try_ascii_small_integer_internal()
                        end
                        if vp_fast_int is not nothing then
                            set vp_value to vp_fast_int
                        else
                            set vp_token to _dtp_scan_bare_token(_dtp_capability_secret, _dtp_call_token)
                            if vp_token is "" then
                                _dtp_fail("expected a TOML value")
                            end
                            set vp_value to _dtp_parse_scalar_token(vp_token, _dtp_capability_secret, _dtp_call_token)
                        end
                        set vp_has_value to yes
                    end
                end
            else if vp_mode is "inline_key" or vp_mode is "inline_key_after_comma" then
                _dtp_skip_spaces_internal()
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
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                    set vp_popped to collections.pop_right(vp_stack)
                    set vp_stack to vp_popped.deque
                    set vp_has_value to yes
                    set vp_value to vp_top.table
                else
                    set vp_key_path to _dtp_parse_key_path_internal()
                    if vp_top.depth + length(vp_key_path) is greater than DTP_MAX_DEPTH then
                        _dtp_fail("maximum TOML nesting depth exceeded")
                    end
                    _dtp_skip_spaces_internal()
                    if _dtp_peek() is not "=" then
                        _dtp_fail("expected '=' in an inline table")
                    end
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                    _dtp_skip_spaces_internal()
                    set vp_top.path to vp_key_path
                    set vp_stack to _dtp_stack_replace_top(vp_stack, vp_top)
                    set vp_mode to "value"
                end
            else if vp_mode is "after_array_value" then
                _dtp_skip_collection_space(_dtp_capability_secret, _dtp_call_token)
                if _dtp_at_end() then
                    _dtp_fail("unterminated array")
                end
                if _dtp_peek() is "," then
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                    set vp_mode to "value"
                else if _dtp_peek() is "]" then
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                    set vp_popped to collections.pop_right(vp_stack)
                    set vp_top to vp_popped.value
                    set vp_stack to vp_popped.deque
                    set vp_has_value to yes
                    set vp_value to _dtp_materialize_items(vp_top.prefix, vp_top.item_head, vp_top.item_count, _dtp_capability_secret, _dtp_call_token)
                else
                    _dtp_fail("expected ',' or ']' in an array")
                end
            else if vp_mode is "after_inline_value" then
                _dtp_skip_spaces_internal()
                if _dtp_at_end() then
                    _dtp_fail("unterminated inline table")
                end
                if _dtp_peek() is "," then
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                    set vp_mode to "inline_key_after_comma"
                else if _dtp_peek() is "}" then
                    _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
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
                        _dtp_node_charge_active()
                        set vp_top.item_head to {value: vp_value, next: vp_top.item_head}
                        set vp_top.item_count to vp_top.item_count + 1
                        set vp_stack to _dtp_stack_replace_top(vp_stack, vp_top)
                        set vp_mode to "after_array_value"
                    else
                        if _dtp_path_in_namespaces(vp_top.table, vp_top.path, vp_top.immutable, _dtp_capability_secret, _dtp_call_token) then
                            _dtp_fail("an inline table is immutable")
                        end
                        if _dtp_dotted_prefix_conflict(vp_top.table, vp_top.path, _dtp_capability_secret, _dtp_call_token) then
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
                        set vp_top.table to _dtp_set_path_internal(vp_top.table, vp_top.path, vp_value)
                        if is_record(vp_value) and not _dtp_is_wrapper(vp_value) then
                            set vp_value_key to _dtp_table_instance_key(vp_top.table, vp_top.path)
                            set vp_top.immutable to _dtp_add_unique(vp_top.immutable, vp_value_key, _dtp_capability_secret, _dtp_call_token)
                        end
                        set vp_stack to _dtp_stack_replace_top(vp_stack, vp_top)
                        set vp_mode to "after_inline_value"
                    end
                end
            end
        end
        give back vp_result
    end

    to _dtp_parse_array_table_header(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_advance(2, _dtp_capability_secret, _dtp_call_token)
        set ath_path to _dtp_parse_key_path_internal()
        _dtp_skip_spaces_internal()
        if _dtp_peek() is not "]" then
            _dtp_fail("expected ']]' to close an array table header")
        end
        _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
        if _dtp_peek() is not "]" then
            _dtp_fail("expected ']]' to close an array table header")
        end
        _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
        _dtp_finish_line_internal()
        give back ath_path
    end

    to _dtp_parse_table_header(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
        set th_path to _dtp_parse_key_path_internal()
        _dtp_skip_spaces_internal()
        if _dtp_peek() is not "]" then
            _dtp_fail("expected ']' to close a table header")
        end
        _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
        _dtp_finish_line_internal()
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

    to _dtp_try_fast_top_level_assignment(dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_try_fast_top_level_assignment_internal()
    end

    to _dtp_try_fast_top_level_assignment_internal()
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
        set fta_value to _dtp_try_ascii_small_integer_internal()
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
        set sf_in_table to no
        set sf_table_name to ""
        set sf_table_names to []
        set sf_table_vals to []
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
            if sf_byte is 91 then
                // Simple non-nested [table] header for the bulk path. Anything
                // more elaborate (array tables, dotted/quoted headers) falls
                // back to the full parser for exact diagnostics.
                set sf_pos to sf_pos + 1
                if sf_pos is greater than or equal to sf_total or sf_bytes[sf_pos] is 91 then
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
                set sf_new_table_name to text.slice(_dtp_source, sf_key_start, sf_key_len)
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
                if sf_bytes[sf_pos] is not 93 then
                    give back nothing
                end
                set sf_pos to sf_pos + 1
                if sf_in_table is yes then
                    try
                        set sf_table_record to collections.namedtuple(sf_table_names, sf_table_vals)
                    catch problem
                        give back nothing
                    end
                    if contains(sf_names, sf_table_name) then
                        give back nothing
                    end
                    append("sf_names", sf_table_name)
                    append("sf_vals", sf_table_record)
                end
                if contains(sf_names, sf_new_table_name) then
                    give back nothing
                end
                _dtp_reject_reserved_key(sf_new_table_name)
                set sf_in_table to yes
                set sf_table_name to sf_new_table_name
                set sf_table_names to []
                set sf_table_vals to []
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
            else if sf_byte is 10 then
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
                if sf_byte is 34 then
                    // Simple double-quoted ASCII keys without escapes can be
                    // materialized directly; escapes/control bytes fall back
                    // to the full parser so validation and diagnostics stay
                    // identical.
                    set sf_pos to sf_pos + 1
                    set sf_key_start to sf_pos
                    set sf_scanning to yes
                    while sf_scanning is yes
                        if sf_pos is greater than or equal to sf_total then
                            set sf_scanning to no
                        else
                            set sf_byte to sf_bytes[sf_pos]
                            if sf_byte is 34 then
                                set sf_scanning to no
                            else if sf_byte is 92 or sf_byte is 127 or sf_byte is less than 32 then
                                give back nothing
                            else
                                set sf_pos to sf_pos + 1
                            end
                        end
                    end
                    if sf_pos is greater than or equal to sf_total then
                        give back nothing
                    end
                    if sf_bytes[sf_pos] is not 34 then
                        give back nothing
                    end
                    set sf_key_len to sf_pos - sf_key_start
                    if sf_key_len is greater than DTP_MAX_KEY_LENGTH then
                        give back nothing
                    end
                    set sf_pos to sf_pos + 1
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
                if sf_in_table is yes then
                    if contains(sf_table_names, sf_key) then
                        give back nothing
                    end
                    append("sf_table_names", sf_key)
                    append("sf_table_vals", sf_value)
                else
                    if contains(sf_names, sf_key) then
                        give back nothing
                    end
                    append("sf_names", sf_key)
                    append("sf_vals", sf_value)
                end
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
        if sf_in_table is yes then
            try
                set sf_table_record to collections.namedtuple(sf_table_names, sf_table_vals)
            catch problem
                give back nothing
            end
            if contains(sf_names, sf_table_name) then
                give back nothing
            end
            append("sf_names", sf_table_name)
            append("sf_vals", sf_table_record)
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

    to _dtp_hex8(code)
        set h8_result to ""
        set h8_remaining to code
        set h8_index to 0
        while h8_index is less than 8
            set h8_digit to h8_remaining % 16
            set h8_result to text.slice(DTP_HEX_CHARS, h8_digit, 1) + h8_result
            set h8_remaining to floor(h8_remaining / 16)
            set h8_index to h8_index + 1
        end
        give back h8_result
    end

    to _dtp_display_control_code(code)
        if (code is greater than or equal to 128 and code is less than or equal to 159) or code is 173 or code is 1564 or code is 3840 or (code is greater than or equal to 1536 and code is less than or equal to 1541) or code is 1757 or code is 1807 or (code is greater than or equal to 2192 and code is less than or equal to 2193) or code is 2274 or code is 6158 or (code is greater than or equal to 8192 and code is less than or equal to 8207) or (code is greater than or equal to 8232 and code is less than or equal to 8238) or (code is greater than or equal to 8288 and code is less than or equal to 8303) or (code is greater than or equal to 65024 and code is less than or equal to 65039) or (code is greater than or equal to 65216 and code is less than or equal to 65219) or code is 65279 or (code is greater than or equal to 65529 and code is less than or equal to 65531) or (code is greater than or equal to 55296 and code is less than or equal to 57343) or code is 69821 or code is 69837 or (code is greater than or equal to 78896 and code is less than or equal to 78911) or (code is greater than or equal to 113824 and code is less than or equal to 113827) or (code is greater than or equal to 119155 and code is less than or equal to 119162) or (code is greater than or equal to 917504 and code is less than or equal to 917631) or (code is greater than or equal to 917760 and code is less than or equal to 917999) then
            give back yes
        end
        give back no
    end

    to _dtp_quote_string(value, budget)
        if not is_text(value) then
            _dtp_fail("TOML text is not valid UTF-8")
        end
        if not is_number(budget) or not _dtp_is_finite_number(budget) or budget is less than 0 then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        // Never trust a caller-supplied budget above the documented source
        // limit, even for direct helper calls outside an active parser frame.
        set qs_budget to budget
        if qs_budget is greater than DTP_MAX_SOURCE_LENGTH then
            set qs_budget to DTP_MAX_SOURCE_LENGTH
        end
        // Pre-check character length before allocating the UTF-8 byte view.
        set qs_len to length(value)
        if qs_len is greater than qs_budget then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        if _dtp_byte_len(value) is greater than qs_budget then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        set qs_parts to ["\""]
        set qs_size to 1
        set qs_index to 0
        // Fast ASCII path: one byte view and run slicing avoids allocating a
        // fresh byte list for every single character. This keeps hostile wide
        // tables of escaped keys within the validation work budget.
        if qs_len is greater than 0 then
            set qs_value_bytes to might fail bytes.from_text(value)
            if qs_value_bytes is nothing then
                _dtp_fail("TOML text is not valid UTF-8")
            end
            if length(qs_value_bytes) is qs_len then
                // Printable ASCII without raw controls only ever needs quote
                // and backslash escaping. Use built-in replacements instead of
                // thousands of per-character list operations on wide tables.
                set qs_ascii_simple to yes
                set qs_scan to 0
                while qs_scan is less than qs_len and qs_ascii_simple is yes
                    set qs_scan_code to qs_value_bytes[qs_scan]
                    if qs_scan_code is less than 32 or qs_scan_code is 127 then
                        set qs_ascii_simple to no
                    end
                    set qs_scan to qs_scan + 1
                end
                if qs_ascii_simple is yes then
                    set qs_escaped to text.replace(value, "\\", "\\\\")
                    set qs_escaped to text.replace(qs_escaped, "\"", "\\\"")
                    set qs_simple_size to 2 + length(qs_escaped)
                    if qs_simple_size is greater than qs_budget then
                        _dtp_fail("TOML output exceeds maximum supported size")
                    end
                    give back "\"" + qs_escaped + "\""
                end
                set qs_run_start to 0
                while qs_index is less than qs_len
                    set qs_code to qs_value_bytes[qs_index]
                    set qs_replacement to ""
                    if qs_code is 8 then
                        set qs_replacement to "\\b"
                    else if qs_code is 9 then
                        set qs_replacement to "\\t"
                    else if qs_code is 10 then
                        set qs_replacement to "\\n"
                    else if qs_code is 12 then
                        set qs_replacement to "\\f"
                    else if qs_code is 13 then
                        set qs_replacement to "\\r"
                    else if qs_code is 34 then
                        set qs_replacement to "\\\""
                    else if qs_code is 92 then
                        set qs_replacement to "\\\\"
                    else if qs_code is less than 32 or qs_code is 127 then
                        set qs_replacement to "\\u" + _dtp_hex4(qs_code)
                    end
                    if qs_replacement is not "" then
                        if qs_index is greater than qs_run_start then
                            append("qs_parts", text.slice(value, qs_run_start, qs_index - qs_run_start))
                            set qs_size to qs_size + (qs_index - qs_run_start)
                            if qs_size is greater than qs_budget then
                                _dtp_fail("TOML output exceeds maximum supported size")
                            end
                        end
                        set qs_size to qs_size + length(qs_replacement)
                        if qs_size is greater than qs_budget then
                            _dtp_fail("TOML output exceeds maximum supported size")
                        end
                        append("qs_parts", qs_replacement)
                        set qs_run_start to qs_index + 1
                    end
                    set qs_index to qs_index + 1
                end
                if qs_index is greater than qs_run_start then
                    append("qs_parts", text.slice(value, qs_run_start, qs_index - qs_run_start))
                    set qs_size to qs_size + (qs_index - qs_run_start)
                    if qs_size is greater than qs_budget then
                        _dtp_fail("TOML output exceeds maximum supported size")
                    end
                end
                set qs_size to qs_size + 1
                if qs_size is greater than qs_budget then
                    _dtp_fail("TOML output exceeds maximum supported size")
                end
                append("qs_parts", "\"")
                give back text.join(qs_parts, "")
            end
        end
        // Bounded chunks avoid the host's per-while-loop iteration cap on
        // legal maximum-size strings while preserving exact budget errors.
        while qs_index is less than qs_len
            set qs_chunk_end to qs_index + 32768
            if qs_chunk_end is greater than qs_len then
                set qs_chunk_end to qs_len
            end
            while qs_index is less than qs_chunk_end
                set qs_character to text.slice(value, qs_index, 1)
                set qs_bytes to might fail bytes.from_text(qs_character)
                if qs_bytes is nothing then
                    _dtp_fail("TOML text is not valid UTF-8")
                    give back ""
                end
                set qs_byte_len to length(qs_bytes)
                set qs_code to 0
                if qs_byte_len is 2 then
                    set qs_code to (qs_bytes[0] - 192) * 64 + (qs_bytes[1] - 128)
                else if qs_byte_len is 3 then
                    set qs_code to (qs_bytes[0] - 224) * 4096 + (qs_bytes[1] - 128) * 64 + (qs_bytes[2] - 128)
                else if qs_byte_len is 4 then
                    set qs_code to (qs_bytes[0] - 240) * 262144 + (qs_bytes[1] - 128) * 4096 + (qs_bytes[2] - 128) * 64 + (qs_bytes[3] - 128)
                end
                set qs_piece to qs_character
                if qs_byte_len is 1 then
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
                else if _dtp_display_control_code(qs_code) is yes then
                    if qs_code is less than or equal to 65535 then
                        set qs_piece to "\\u" + _dtp_hex4(qs_code)
                    else
                        set qs_piece to "\\U" + _dtp_hex8(qs_code)
                    end
                end
                set qs_piece_size to qs_byte_len
                if qs_piece is not qs_character then
                    set qs_piece_size to length(qs_piece)
                end
                set qs_size to qs_size + qs_piece_size
                if qs_size is greater than qs_budget then
                    _dtp_fail("TOML output exceeds maximum supported size")
                end
                append("qs_parts", qs_piece)
                set qs_index to qs_index + 1
            end
        end
        set qs_size to qs_size + 1
        if qs_size is greater than qs_budget then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        append("qs_parts", "\"")
        give back text.join(qs_parts, "")
    end

    to _dtp_integer_raw_in_range(raw)
        set irr_text to text.replace(raw, "_", "")
        set irr_negative to no
        if starts_with(irr_text, "+") then
            set irr_text to text.slice(irr_text, 1, length(irr_text) - 1)
        else if starts_with(irr_text, "-") then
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
        if not _dtp_valid_underscores(raw) then
            give back no
        end
        set fr_text to text.replace(raw, "_", "")
        if starts_with(fr_text, "+") then
            set fr_text to text.slice(fr_text, 1, length(fr_text) - 1)
        else if starts_with(fr_text, "-") then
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
        if starts_with(fo_text, "+") then
            set fo_text to text.slice(fo_text, 1, length(fo_text) - 1)
        end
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

    to _dtp_format_integer(raw, exact_text, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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

    to _dtp_format_float(value, raw, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
            set iw_exact to _dtp_exact_integer_validated(raw)
            set iw_exact_text to _dtp_decimal_to_text_bounded(iw_exact)
            if iw_exact_text is nothing then
                _dtp_fail("invalid internal integer value")
            end
            set iw_cache_text to _dtp_decimal_to_text_bounded(value)
            if iw_cache_text is nothing then
                _dtp_fail("invalid internal integer value")
            end
            if iw_cache_text is not iw_exact_text then
                _dtp_fail("invalid internal integer value")
            end
            give back _dtp_format_integer(raw, iw_exact_text, _dtp_capability_secret, _dtp_call_token)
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
            give back _dtp_format_float(value, raw, _dtp_capability_secret, _dtp_call_token)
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

    to _dtp_format_wrapper(wrapper, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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

    to _dtp_untag(value, exact, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_cycle_budget_reset(_dtp_capability_secret, _dtp_call_token)
        set ut_root_mirror to _dtp_tree_weight_mirror(value, _dtp_capability_secret, _dtp_call_token)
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
                    set ut_cycle to _dtp_cycle_check_traversal_weighted(ut_task.ancestors, ut_value, ut_cycle_weight, _dtp_capability_secret, _dtp_call_token)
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
                    set ut_cycle to _dtp_cycle_check_traversal_weighted(ut_task.ancestors, ut_value, ut_cycle_weight, _dtp_capability_secret, _dtp_call_token)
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
            set vk_checked to _dtp_format_wrapper(wrapper, _dtp_capability_secret, _dtp_call_token)
            if collections.field(wrapper, "kind") is "float_overflow" then
                _dtp_fail("invalid internal overflowing float value")
            end
        end
        give back work
    end

    to _dtp_public_typed_work_known(typed_value, work, count)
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
        give back [work, pvt_parts]
    end

    to _dtp_validate_public_typed_known(typed_value, work, count)
        set pvt_result to _dtp_public_typed_work_known(typed_value, work, count)
        set work to pvt_result[0]
        _dtp_format_public_typed_value(typed_value)
        give back work
    end

    to _dtp_validate_wrapper_tree(value)
        set vw_root_mirror to _dtp_tree_weight_mirror(value, _dtp_capability_secret, _dtp_call_token)
        set vw_stack to collections.push_right(collections.deque([]), [value, nothing, 0, nothing, 1, vw_root_mirror])
        set vw_nodes to 0
        set vw_work to 0
        set vw_typed_seen to []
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
                set vw_cycle_result to _dtp_cycle_check_weighted(vw_ancestors, vw_value, vw_cycle_weight, vw_cycle_budget, _dtp_capability_secret, _dtp_call_token)
                if vw_cycle_result[0] is yes then
                    _dtp_fail("TOML value contains a cycle")
                end
                if vw_cycle_result[2] is yes then
                    _dtp_fail("TOML validation exceeds maximum supported work")
                end
                set vw_cycle_budget to vw_cycle_budget - vw_cycle_result[1]
            end
            if vw_is_typed is yes then
                set vw_typed_result to _dtp_public_typed_work_known(vw_value, vw_work, vw_mult)
                set vw_work to vw_typed_result[0]
                set vw_typed_parts to vw_typed_result[1]
                // Shared public typed objects in a DAG still charge validation
                // work per occurrence, but an identical already-validated
                // scalar spelling does not need repeated full raw rescanning.
                set vw_typed_known to no
                if is_text(vw_typed_parts.kind) and is_text(vw_typed_parts.raw) then
                    set vw_typed_value_type to type_of(vw_typed_parts.value)
                    for each vw_seen in vw_typed_seen
                        if type_of(vw_seen.value) is vw_typed_value_type then
                            if vw_seen.kind is vw_typed_parts.kind then
                                if vw_seen.raw is vw_typed_parts.raw then
                                    if vw_seen.value is vw_typed_parts.value then
                                        set vw_typed_known to yes
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
                if vw_typed_known is no then
                    _dtp_format_public_typed_value(vw_value)
                    append("vw_typed_seen", {kind: vw_typed_parts.kind, value: vw_typed_parts.value, raw: vw_typed_parts.raw})
                end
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
        set spt_chars to length(path_text)
        if spt_chars is greater than DTP_MAX_PATH_TEXT_LENGTH then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        set spt_bytes_len to _dtp_byte_len(path_text)
        if spt_bytes_len is greater than DTP_MAX_PATH_TEXT_LENGTH then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        // Account for path parsing inside the advertised lookup work budget
        // before scanning, then charge each bounded chunk incrementally.
        set spt_work to spt_chars + 1
        _dtp_lookup_work_check_active(spt_work)
        if _dtp_active is yes then
            _dtp_charge_active(spt_chars + 1)
        else if _dtp_auth_budget_active is yes then
            set _dtp_auth_work to _dtp_auth_work + spt_chars + 1
            if _dtp_auth_work is greater than DTP_MAX_LOOKUP_WORK then
                _dtp_fail("TOML lookup exceeds maximum supported work")
            end
        end
        set spt_ascii to no
        set spt_bytes to []
        if spt_bytes_len is spt_chars then
            set spt_ascii to yes
            set spt_bytes to might fail bytes.from_text(path_text)
            if spt_bytes is nothing then
                _dtp_fail("text is not valid UTF-8")
            end
        end
        set spt_dots to 0
        set spt_segment_len to 0
        set spt_index to 0
        while spt_index is less than spt_chars
            set spt_chunk_start to spt_index
            set spt_end to spt_index + 4096
            if spt_end is greater than spt_chars then
                set spt_end to spt_chars
            end
            if spt_ascii is yes then
                while spt_index is less than spt_end
                    if spt_bytes[spt_index] is 46 then
                        set spt_dots to spt_dots + 1
                        if spt_dots is greater than DTP_MAX_DEPTH then
                            _dtp_fail("TOML path exceeds maximum depth")
                        end
                        set spt_segment_len to 0
                    else
                        set spt_segment_len to spt_segment_len + 1
                        if spt_segment_len is greater than DTP_MAX_KEY_LENGTH then
                            _dtp_fail("TOML path segment exceeds maximum supported length")
                        end
                    end
                    set spt_index to spt_index + 1
                end
            else
                while spt_index is less than spt_end
                    if text.slice(path_text, spt_index, 1) is "." then
                        set spt_dots to spt_dots + 1
                        if spt_dots is greater than DTP_MAX_DEPTH then
                            _dtp_fail("TOML path exceeds maximum depth")
                        end
                        set spt_segment_len to 0
                    else
                        set spt_segment_len to spt_segment_len + 1
                        if spt_segment_len is greater than DTP_MAX_KEY_LENGTH then
                            _dtp_fail("TOML path segment exceeds maximum supported length")
                        end
                    end
                    set spt_index to spt_index + 1
                end
            end
            set spt_chunk_len to spt_index - spt_chunk_start
            set spt_work to spt_work + spt_chunk_len
            _dtp_lookup_work_check_active(spt_work)
            if _dtp_active is yes then
                _dtp_charge_active(spt_chunk_len)
            else if _dtp_auth_budget_active is yes then
                set _dtp_auth_work to _dtp_auth_work + spt_chunk_len
                if _dtp_auth_work is greater than DTP_MAX_LOOKUP_WORK then
                    _dtp_fail("TOML lookup exceeds maximum supported work")
                end
            end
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
                    set tg_nested_result to _dtp_untag(tg_nested, exact, _dtp_capability_secret, _dtp_call_token)
                    if tg_nested_result is not nothing then
                        give back tg_nested_result
                    end
                end
                if _dtp_has(table, tg_path) then
                    set tg_exact_raw to collections.field(table, tg_path)
                    _dtp_validate_wrapper_tree(tg_exact_raw)
                    set tg_exact to _dtp_untag(tg_exact_raw, exact, _dtp_capability_secret, _dtp_call_token)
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
        if length(tg_path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        set tg_list_charge to length(tg_path) + 1
        _dtp_lookup_work_check_active(tg_list_charge)
        if _dtp_active is yes then
            _dtp_charge_active(tg_list_charge)
        else if _dtp_auth_budget_active is yes then
            set _dtp_auth_work to _dtp_auth_work + tg_list_charge
            if _dtp_auth_work is greater than DTP_MAX_LOOKUP_WORK then
                _dtp_fail("TOML lookup exceeds maximum supported work")
            end
        end
        set tg_value to _dtp_get_path_any(table, tg_path)
        if tg_value is nothing then
            give back fallback
        end
        _dtp_validate_wrapper_tree(tg_value)
        set tg_result to _dtp_untag(tg_value, exact, _dtp_capability_secret, _dtp_call_token)
        give back tg_result
    end

    to _dtp_lookup(table, path, fallback, exact)
        set tg_permit to nothing
        try
            set tg_permit to uuid.generate()
        catch problem
            set tg_permit to nothing
        end
        if not is_text(tg_permit) then
            _dtp_capability_fail()
        end
        set tg_guard to _dtp_guard_begin(_dtp_guard_capability, "lookup")
        set tg_result to fallback
        try
            if _dtp_init_permit is not nothing then
                _dtp_busy_fail()
            end
            set _dtp_init_permit to tg_permit
            try
                _dtp_ensure_runtime_ready(tg_permit)
            finally
                if _dtp_init_permit is tg_permit then
                    set _dtp_init_permit to nothing
                end
            end
            set tg_frame to _dtp_begin_call(_dtp_capability_secret)
            try
                set _dtp_auth_work to 0
                set _dtp_auth_budget_active to yes
                set _dtp_cycle_budget_active to yes
                set tg_snapshot to _dtp_snapshot_state(_dtp_capability_secret, tg_frame)
                try
                    set tg_result to _dtp_lookup_impl(table, path, fallback, exact, tg_frame)
                finally
                    _dtp_restore_state(tg_snapshot, _dtp_capability_secret, tg_frame)
                end
            finally
                set _dtp_auth_budget_active to no
                set _dtp_cycle_budget_active to no
                _dtp_end_call(_dtp_capability_secret, tg_frame)
            end
        finally
            _dtp_guard_end(_dtp_guard_capability, tg_guard)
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
            set fd_exp_len to length(fd_exp_text)
            if fd_exp_len is greater than 4 then
                // Avoid converting arbitrary-width exponent text to a host
                // number. Positive huge exponents can never fit an int64;
                // negative huge exponents push every mantissa digit past the
                // decimal point and are handled by the fractional check.
                if fd_exp_negative is yes then
                    set fd_exponent to 0 - (DTP_MAX_NUMBER_TOKEN_LENGTH + 1)
                else
                    _dtp_fail("cannot serialize an integer outside the TOML range")
                end
            else
                set fd_exponent to to_number(fd_exp_text)
                if fd_exp_negative is yes then
                    set fd_exponent to 0 - fd_exponent
                else if fd_exponent is greater than DTP_MAX_NUMBER_TOKEN_LENGTH then
                    _dtp_fail("cannot serialize an integer outside the TOML range")
                end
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
        set tk_permit to nothing
        try
            set tk_permit to uuid.generate()
        catch problem
            set tk_permit to nothing
        end
        if not is_text(tk_permit) then
            _dtp_capability_fail()
        end
        set tk_guard to _dtp_guard_begin(_dtp_guard_capability, "table_keys")
        set tk_result to []
        try
            if _dtp_init_permit is not nothing then
                _dtp_busy_fail()
            end
            set _dtp_init_permit to tk_permit
            try
                _dtp_ensure_runtime_ready(tk_permit)
            finally
                if _dtp_init_permit is tk_permit then
                    set _dtp_init_permit to nothing
                end
            end
            set tk_frame to _dtp_begin_call(_dtp_capability_secret)
            try
                set _dtp_auth_work to 0
                set _dtp_auth_budget_active to yes
                set _dtp_cycle_budget_active to yes
                set tk_snapshot to _dtp_snapshot_state(_dtp_capability_secret, tk_frame)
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
                    _dtp_restore_state(tk_snapshot, _dtp_capability_secret, tk_frame)
                end
            finally
                set _dtp_auth_budget_active to no
                set _dtp_cycle_budget_active to no
                _dtp_end_call(_dtp_capability_secret, tk_frame)
            end
        finally
            _dtp_guard_end(_dtp_guard_capability, tk_guard)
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

    to _dtp_format_number(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
            if length(fn_digits) is less than 19 then
                give back fn_text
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
                set pw_formatted to might fail _dtp_format_number(pw_value, _dtp_capability_secret, _dtp_call_token)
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

    to _dtp_finalize(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set fz_fast_cached to no
        if _dtp_is_builder(value) then
            set fz_fast_pair to _dtp_builder_names_values_trusted(value)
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
            set fz_fast_cached to yes
        else if _dtp_is_wrapper(value) then
            give back _dtp_public_from_wrapper(value)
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
        if fz_fast_cached is yes then
            // Reuse the authenticated root builder extraction instead of
            // traversing the same linked head a second time. Work accounting
            // matches the generic visit path exactly.
            set fz_work to 1
            set fz_name_count to length(fz_fast_names)
            if fz_name_count is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            set fz_work to fz_work + fz_name_count * 2
            if fz_work is greater than DTP_MAX_FINALIZE_WORK then
                _dtp_fail("TOML finalization exceeds maximum supported work")
            end
            set fz_stack to collections.deque()
            set fz_stack to collections.push_right(fz_stack, {kind: "record", names: fz_fast_names, count: fz_name_count})
            set fz_index to fz_name_count - 1
            while fz_index is greater than or equal to 0
                set fz_stack to collections.push_right(fz_stack, {kind: "visit", value: fz_fast_values[fz_index]})
                set fz_index to fz_index - 1
            end
        end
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
                if _dtp_is_builder(fz_value) then
                    set fz_pair to _dtp_builder_names_values_trusted(fz_value)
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
                else if _dtp_is_wrapper(fz_value) then
                    set fz_results to collections.push_right(fz_results, _dtp_public_from_wrapper(fz_value))
                else if _dtp_is_array_builder(fz_value) then
                    set fz_array_count to _dtp_array_builder_count(fz_value, _dtp_capability_secret, _dtp_call_token)
                    if fz_array_count is greater than DTP_MAX_TRAVERSAL_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set fz_array_values to []
                    set fz_array_node to collections.field(fz_value, "tail")
                    set fz_array_index to 0
                    while fz_array_index < fz_array_count
                        _dtp_charge_active(1)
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
        _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
        if not is_text(source) then
            _dtp_fail("parse_toml expects text")
        end
        set _dtp_hash_serial to _dtp_hash_serial + 1
        if _dtp_derive_hash_salts(_dtp_capability_secret) is not yes then
            _dtp_fail("TOML hash salt derivation failed")
        end
        // Validate UTF-8 and byte length incrementally in bounded chunks
        // before allocating the full source byte view. Distinguish invalid
        // UTF-8 from valid oversized text before reporting the size verdict.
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
                set pi_bom_bytes to _dtp_utf8_len_bounded(source, DTP_MAX_SOURCE_LENGTH)
                if pi_bom_bytes is -2 then
                    _dtp_fail("TOML source exceeds maximum supported size")
                end
                if pi_bom_bytes is less than 0 then
                    _dtp_fail("source is not valid UTF-8")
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
        set pt_flat_fast to nothing
        if _dtp_ascii_source is yes then
            set pt_flat_fast to _dtp_try_parse_simple_flat()
        end
        if pt_flat_fast is not nothing then
            _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
            give back pt_flat_fast[0]
        end
        set pt_root to _dtp_new_builder(_dtp_capability_secret, _dtp_call_token)
        set pt_current_path to []
        set pt_current_table to pt_root
        set pt_current_prefix_id to "root"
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
            _dtp_charge_active(1)
            _dtp_skip_document_space_internal()
            if _dtp_at_end() then
                set pt_running to no
            else if _dtp_peek() is "[" then
                if _dtp_peek_at(1) is "[" then
                    set pt_path to _dtp_parse_array_table_header(_dtp_capability_secret, _dtp_call_token)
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
                    if _dtp_path_in_namespaces_internal(pt_root, pt_path, pt_inline_tables) then
                        _dtp_fail("an array table header cannot redefine an inline table")
                    end
                    if _dtp_set_has_internal(pt_seen_keys, pt_array_key) then
                        _dtp_fail("an array table header cannot redefine an existing value")
                    end
                    set pt_parent_path to []
                    set pt_path_index to 0
                    while pt_path_index is less than length(pt_path) - 1
                        append("pt_parent_path", pt_path[pt_path_index])
                        set pt_path_index to pt_path_index + 1
                    end
                    set pt_root to _dtp_ensure_table(pt_root, pt_parent_path, yes, pt_array_tables, _dtp_capability_secret, _dtp_call_token)
                    set pt_parent to _dtp_get_header_parent(pt_root, pt_parent_path)
                    set pt_key to pt_path[length(pt_path) - 1]
                    set pt_array to nothing
                    if _dtp_has(pt_parent, pt_key) then
                        set pt_array to _dtp_field(pt_parent, pt_key)
                        if is_list(pt_array) then
                            if not _dtp_set_has_internal(pt_array_tables, pt_array_key) then
                                _dtp_fail("an array table cannot extend a statically defined array")
                            end
                            _dtp_fail("an array table reuses an existing non-array key")
                        end
                        if not _dtp_is_array_builder(pt_array) then
                            _dtp_fail("an array table reuses an existing non-array key")
                        end
                        if not _dtp_set_has_internal(pt_array_tables, pt_array_key) then
                            _dtp_fail("an array table cannot extend a statically defined array")
                        end
                    else
                        set pt_array to _dtp_new_array_builder(_dtp_capability_secret, _dtp_call_token)
                    end
                    set pt_new_index to _dtp_array_builder_count(pt_array, _dtp_capability_secret, _dtp_call_token)
                    set pt_array to _dtp_array_builder_append(pt_array, _dtp_new_builder(_dtp_capability_secret, _dtp_call_token), _dtp_capability_secret, _dtp_call_token)
                    set pt_root to _dtp_set_path_internal(pt_root, pt_path, pt_array)
                    set pt_array_tables to _dtp_add_unique_internal(pt_array_tables, pt_array_key)
                    set pt_current_path to _dtp_resolve_instance_path(pt_root, pt_path, _dtp_capability_secret, _dtp_call_token)
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                    set pt_current_prefix_id to nothing
                    set pt_no_lists to no
                else
                    set pt_path to _dtp_parse_table_header(_dtp_capability_secret, _dtp_call_token)
                    if length(pt_path) is 0 then
                        _dtp_fail("a table header needs a key")
                    end
                    set pt_table_key to _dtp_table_instance_key(pt_root, pt_path)
                    if _dtp_path_in_namespaces_internal(pt_root, pt_path, pt_inline_tables) then
                        _dtp_fail("an array table header cannot redefine an inline table")
                    end
                    if _dtp_set_has_internal(pt_seen_keys, pt_table_key) then
                        _dtp_fail("a table header cannot redefine an existing value")
                    end
                    if _dtp_set_has_internal(pt_dotted_tables, pt_table_key) then
                        _dtp_fail("a table header cannot redefine a table created by dotted keys")
                    end
                    if _dtp_set_has_internal(pt_defined_tables, pt_table_key) then
                        _dtp_fail("table is defined more than once")
                    end
                    set pt_defined_tables to _dtp_add_unique_internal(pt_defined_tables, pt_table_key)
                    set pt_root to _dtp_ensure_table(pt_root, pt_path, no, pt_array_tables, _dtp_capability_secret, _dtp_call_token)
                    set pt_current_path to _dtp_resolve_instance_path(pt_root, pt_path, _dtp_capability_secret, _dtp_call_token)
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                    set pt_current_prefix_id to nothing
                    if pt_no_lists is yes then
                        set pt_current_prefix_id to pt_table_key
                    end
                end
            else
                set pt_fast_used to no
                set pt_fast_eligible to no
                if _dtp_ascii_source is yes then
                    if length(pt_current_path) is 0 then
                        set pt_fast_eligible to yes
                    else if pt_no_lists is yes and pt_current_prefix_id is not nothing then
                        set pt_fast_eligible to yes
                    end
                end
                if pt_fast_eligible is yes then
                    set pt_fast_entry to _dtp_try_fast_top_level_assignment_internal()
                    if pt_fast_entry is not nothing then
                        set pt_fast_key to pt_fast_entry[0]
                        set pt_fast_value to pt_fast_entry[1]
                        _dtp_charge_active(1)
                        if length(pt_current_path) is 0 then
                            set pt_fast_key_id to _dtp_prefix_child_fast_internal("root", "r", "k" + _dtp_key_part_hash_fast_internal(pt_fast_key))
                            set pt_root to _dtp_builder_put_new_fast_internal(pt_root, pt_fast_key, pt_fast_value)
                            set pt_seen_keys to _dtp_add_unique_fast_internal(pt_seen_keys, pt_fast_key_id)
                            set pt_current_table to pt_root
                            set pt_last_prefix_start to 0
                            set pt_last_prefix_ids to nothing
                            set pt_last_prefix_parent_id to "root"
                            set pt_last_key_path to [pt_fast_key]
                            set pt_last_current_path to []
                            set pt_current_prefix_id to "root"
                        else
                            set pt_fast_key_id to _dtp_prefix_child_fast_internal(pt_current_prefix_id, "r", "k" + _dtp_key_part_hash_fast_internal(pt_fast_key))
                            set pt_updated_table to _dtp_builder_put_new_fast_internal(pt_current_table, pt_fast_key, pt_fast_value)
                            set pt_root to _dtp_set_path_internal(pt_root, pt_current_path, pt_updated_table)
                            set pt_current_table to pt_updated_table
                            set pt_seen_keys to _dtp_add_unique_fast_internal(pt_seen_keys, pt_fast_key_id)
                            set pt_last_prefix_start to 0
                            set pt_last_prefix_ids to nothing
                            set pt_last_prefix_parent_id to "root"
                            set pt_last_key_path to [pt_fast_key]
                            set pt_last_current_path to pt_current_path
                        end
                        set pt_fast_used to yes
                    end
                end
                if pt_fast_used is no then
                set pt_key_path to _dtp_parse_key_path_internal()
                _dtp_skip_spaces_internal()
                if _dtp_peek() is not "=" then
                    _dtp_fail("expected '=' after a TOML key")
                end
                _dtp_advance(1, _dtp_capability_secret, _dtp_call_token)
                _dtp_skip_spaces_internal()
                if _dtp_at_end() or _dtp_peek() is "\n" or _dtp_peek() is "\r" or _dtp_peek() is "#" then
                    _dtp_fail("a TOML key needs a value")
                end
                set pt_value to _dtp_parse_value_internal(length(pt_current_path) + length(pt_key_path))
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
                        set pt_scalar_key_id to _dtp_prefix_child_internal("root", "r", "k" + _dtp_key_part_hash_internal(pt_full_path[0]))
                        set pt_root to _dtp_builder_put_new_internal(pt_root, pt_full_path[0], pt_value)
                        set pt_current_table to pt_root
                    else if pt_current_prefix_id is not nothing and pt_no_lists is yes then
                        set pt_scalar_key_id to _dtp_prefix_child_internal(pt_current_prefix_id, "r", "k" + _dtp_key_part_hash_internal(pt_full_path[length(pt_full_path) - 1]))
                        set pt_updated_table to _dtp_builder_put_new_internal(pt_current_table, pt_key_path[0], pt_value)
                        set pt_root to _dtp_set_path_internal(pt_root, pt_current_path, pt_updated_table)
                        set pt_current_table to pt_updated_table
                    else
                        set pt_scalar_key_id to _dtp_table_instance_key(pt_root, pt_full_path)
                        set pt_updated_table to _dtp_builder_put_new_internal(pt_current_table, pt_key_path[0], pt_value)
                        set pt_root to _dtp_set_path_internal(pt_root, pt_current_path, pt_updated_table)
                        set pt_current_table to pt_updated_table
                    end
                    set pt_seen_keys to _dtp_add_unique(pt_seen_keys, pt_scalar_key_id, _dtp_capability_secret, _dtp_call_token)
                    set pt_last_prefix_start to 0
                    set pt_last_prefix_ids to nothing
                    set pt_last_prefix_parent_id to "root"
                    set pt_last_key_path to pt_full_path
                    set pt_last_current_path to pt_current_path
                    if length(pt_current_path) is 0 then
                        set pt_current_prefix_id to "root"
                    end
                else
                if length(pt_current_path) is 0 and length(pt_key_path) is 1 then
                    if _dtp_map_lookup(_dtp_builder_map(pt_root, _dtp_capability_secret, _dtp_call_token), pt_key_path[0], _dtp_capability_secret, _dtp_call_token) is not nothing then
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
                        set pt_prefix_before_suffix to _dtp_prefix_ids_records(pt_full_path, pt_prefix_start, pt_prefix_parent_id, _dtp_capability_secret, _dtp_call_token)
                    end
                end
                if pt_prefix_before_suffix is nothing then
                    set pt_prefix_start to 0
                    set pt_prefix_parent_id to "root"
                    if pt_no_lists then
                        set pt_prefix_before_suffix to _dtp_prefix_ids_records(pt_full_path, 0, "root", _dtp_capability_secret, _dtp_call_token)
                    else
                        set pt_prefix_before_suffix to _dtp_prefix_keys(pt_root, pt_full_path, _dtp_capability_secret, _dtp_call_token)
                    end
                end
                if pt_prefix_start is greater than 0 and _dtp_set_has(pt_inline_tables, pt_prefix_parent_id, _dtp_capability_secret, _dtp_call_token) then
                    _dtp_fail("an inline table is immutable")
                end
                if _dtp_prefix_keys_in_namespace(pt_prefix_before_suffix, pt_inline_tables, 0, _dtp_capability_secret, _dtp_call_token) then
                    _dtp_fail("an inline table is immutable")
                end
                set pt_check_start to length(pt_current_path) + 1
                if pt_common is greater than pt_check_start then
                    set pt_check_start to pt_common
                end
                set pt_prefix_depth to pt_check_start
                while pt_prefix_depth is less than length(pt_full_path)
                    set pt_prefix_key to pt_prefix_before_suffix[pt_prefix_depth - 1 - pt_prefix_start]
                    if _dtp_set_has(pt_defined_tables, pt_prefix_key, _dtp_capability_secret, _dtp_call_token) then
                        _dtp_fail("dotted keys cannot redefine an explicit table")
                    end
                    if _dtp_set_has(pt_seen_keys, pt_prefix_key, _dtp_capability_secret, _dtp_call_token) then
                        _dtp_fail("dotted keys cannot extend a scalar value")
                    end
                    set pt_prefix_depth to pt_prefix_depth + 1
                end
                if _dtp_dotted_prefix_conflict(pt_current_table, pt_key_path, _dtp_capability_secret, _dtp_call_token) then
                    _dtp_fail("dotted keys cannot extend a scalar value")
                end
                set pt_full_key_id to pt_prefix_before_suffix[length(pt_prefix_before_suffix) - 1]
                if _dtp_set_has(pt_seen_keys, pt_full_key_id, _dtp_capability_secret, _dtp_call_token) or _dtp_set_has(pt_dotted_tables, pt_full_key_id, _dtp_capability_secret, _dtp_call_token) then
                    _dtp_fail("duplicate TOML key")
                end
                set pt_seen_keys to _dtp_add_unique(pt_seen_keys, pt_full_key_id, _dtp_capability_secret, _dtp_call_token)
                if pt_no_lists is no then
                    if _dtp_get_path(pt_root, pt_full_path) is not nothing then
                        _dtp_fail("duplicate TOML key")
                    end
                    if _dtp_path_hits_array_text(pt_current_table, pt_key_path) then
                        _dtp_fail("dotted keys cannot extend an array")
                    end
                end
                set pt_root to _dtp_set_path(pt_root, pt_full_path, pt_value, _dtp_capability_secret, _dtp_call_token)
                if length(pt_current_path) is 0 then
                    set pt_current_table to pt_root
                else
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                end
                if length(pt_key_path) is greater than 1 then
                    set pt_prefix_depth to pt_check_start
                    while pt_prefix_depth is less than length(pt_full_path)
                        set pt_prefix_key to pt_prefix_before_suffix[pt_prefix_depth - 1 - pt_prefix_start]
                        set pt_dotted_tables to _dtp_add_unique(pt_dotted_tables, pt_prefix_key, _dtp_capability_secret, _dtp_call_token)
                        set pt_prefix_depth to pt_prefix_depth + 1
                    end
                end
                if is_record(pt_value) and not _dtp_is_wrapper(pt_value) then
                    set pt_value_key to pt_prefix_before_suffix[length(pt_prefix_before_suffix) - 1]
                    set pt_inline_tables to _dtp_add_unique(pt_inline_tables, pt_value_key, _dtp_capability_secret, _dtp_call_token)
                    set pt_no_lists to no
                    set pt_current_prefix_id to nothing
                end
                if is_list(pt_value) then
                    set pt_no_lists to no
                    set pt_current_prefix_id to nothing
                end
                set pt_last_prefix_start to pt_prefix_start
                set pt_last_prefix_ids to pt_prefix_before_suffix
                set pt_last_prefix_parent_id to pt_prefix_parent_id
                set pt_last_key_path to pt_full_path
                set pt_last_current_path to pt_current_path
                end
                end
                _dtp_finish_line_internal()
            end
        end
        set pt_final to _dtp_finalize(pt_root, _dtp_capability_secret, _dtp_call_token)
        _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
        give back pt_final
    end

    to parse_toml(source)
        set pt_permit to nothing
        try
            set pt_permit to uuid.generate()
        catch problem
            set pt_permit to nothing
        end
        if not is_text(pt_permit) then
            _dtp_capability_fail()
        end
        set pt_guard to _dtp_guard_begin(_dtp_guard_capability, "parse_toml")
        set pt_result to nothing
        try
            if _dtp_init_permit is not nothing then
                _dtp_busy_fail()
            end
            set _dtp_init_permit to pt_permit
            try
                _dtp_ensure_runtime_ready(pt_permit)
            finally
                if _dtp_init_permit is pt_permit then
                    set _dtp_init_permit to nothing
                end
            end
            set pt_frame to _dtp_begin_call(_dtp_capability_secret)
            try
                set _dtp_auth_work to 0
                set _dtp_auth_budget_active to yes
                set _dtp_cycle_budget_active to yes
                set pt_snapshot to _dtp_snapshot_state(_dtp_capability_secret, pt_frame)
                try
                    _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
                    set pt_result to _dtp_parse_impl(source, pt_frame)
                    _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
                finally
                    _dtp_restore_state(pt_snapshot, _dtp_capability_secret, pt_frame)
                end
            finally
                set _dtp_auth_budget_active to no
                set _dtp_cycle_budget_active to no
                _dtp_end_call(_dtp_capability_secret, pt_frame)
            end
        finally
            _dtp_guard_end(_dtp_guard_capability, pt_guard)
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

    to _dtp_add_fragment(parts, piece, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if not is_list(parts) or not is_text(piece) then
            _dtp_fail("TOML output fragment must be text")
        end
        set af_bytes to _dtp_byte_len(piece)
        if _dtp_build_size + af_bytes is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        set _dtp_build_size to _dtp_build_size + af_bytes
        append("parts", piece)
        give back parts
    end

    to _dtp_out_append(line, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if not is_text(line) then
            _dtp_fail("TOML output line must be text")
        end
        set _dtp_out_size to _dtp_out_size + _dtp_byte_len(line) + 1
        if _dtp_out_size is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        append("_dtp_out_lines", line)
    end

    to _dtp_format_wrapper_validated(wrapper, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        give back _dtp_format_wrapper(wrapper, _dtp_capability_secret, _dtp_call_token)
    end

    to _dtp_format_scalar_leaf(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        if value is nothing then
            _dtp_fail("TOML has no null value")
        end
        if _dtp_is_wrapper(value) then
            give back _dtp_format_wrapper_validated(value, _dtp_capability_secret, _dtp_call_token)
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
            give back _dtp_format_number(value, _dtp_capability_secret, _dtp_call_token)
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

    to _dtp_format_leaf_list(items, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        set fll_parts to ["["]
        set fll_size to 1
        set fll_index to 0
        set fll_count to length(items)
        while fll_index is less than fll_count
            if fll_index is greater than 0 then
                append("fll_parts", ", ")
                set fll_size to fll_size + 2
            end
            set fll_item to items[fll_index]
            set fll_piece to _dtp_format_scalar_leaf(fll_item, _dtp_capability_secret, _dtp_call_token)
            if fll_piece is nothing then
                give back nothing
            end
            if is_text(fll_item) then
                set fll_piece_bytes to _dtp_byte_len(fll_piece)
            else
                set fll_piece_bytes to length(fll_piece)
            end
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

    to _dtp_format_value(value, start_depth, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_cycle_budget_reset(_dtp_capability_secret, _dtp_call_token)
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
                set fvs_piece to _dtp_format_wrapper_validated(value, _dtp_capability_secret, _dtp_call_token)
            else if type_of(value) is "yes/no" then
                if value is yes then
                    set fvs_piece to "true"
                else
                    set fvs_piece to "false"
                end
            else if is_text(value) then
                set fvs_piece to _dtp_quote_string(value, DTP_MAX_SOURCE_LENGTH)
            else if is_number(value) then
                set fvs_piece to _dtp_format_number(value, _dtp_capability_secret, _dtp_call_token)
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
        set fv_root_mirror to _dtp_tree_weight_mirror(value, _dtp_capability_secret, _dtp_call_token)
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
                    set fv_piece to _dtp_format_wrapper_validated(fv_value, _dtp_capability_secret, _dtp_call_token)
                else if type_of(fv_value) is "yes/no" then
                    if fv_value is yes then
                        set fv_piece to "true"
                    else
                        set fv_piece to "false"
                    end
                else if is_text(fv_value) then
                    set fv_piece to _dtp_quote_string(fv_value, _dtp_build_remaining())
                else if is_number(fv_value) then
                    set fv_piece to _dtp_format_number(fv_value, _dtp_capability_secret, _dtp_call_token)
                else if type_of(fv_value) is "decimal" then
                    set fv_piece to _dtp_format_decimal_text(fv_value)
                else if is_record(fv_value) then
                    if fv_task.depth is greater than or equal to DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    set fv_cycle_weight to _dtp_mirror_weight(fv_task.mirror)
                    set fv_cycle to _dtp_cycle_check_traversal_weighted(fv_task.ancestors, fv_value, fv_cycle_weight, _dtp_capability_secret, _dtp_call_token)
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
                        set fv_formatted_keys to []
                        while fv_check_index is less than length(fv_keys)
                            set fv_check_key_raw to fv_keys[fv_check_index]
                            set fv_check_charge to 16
                            if is_text(fv_check_key_raw) then
                                set fv_check_key_len to length(fv_check_key_raw)
                                if fv_check_key_len is greater than DTP_MAX_KEY_LENGTH then
                                    set fv_check_key_len to DTP_MAX_KEY_LENGTH + 1
                                end
                                set fv_check_charge to fv_check_charge + fv_check_key_len * 16
                            end
                            set fv_work to fv_work + fv_check_charge
                            if fv_work is greater than DTP_MAX_VALIDATION_WORK then
                                _dtp_fail("TOML validation exceeds maximum supported work")
                            end
                            if fv_check_key_raw is nothing or not is_text(fv_check_key_raw) then
                                _dtp_fail("TOML keys must be text")
                            end
                            if fv_min_bytes + length(fv_check_key_raw) > _dtp_build_remaining() then
                                _dtp_fail("TOML output exceeds maximum supported size")
                            end
                            set fv_check_key to _dtp_format_key(fv_check_key_raw)
                            append("fv_formatted_keys", fv_check_key)
                            set fv_min_bytes to fv_min_bytes + _dtp_byte_len(fv_check_key) + 4
                            if fv_check_index is greater than 0 then
                                set fv_min_bytes to fv_min_bytes + 2
                            end
                            if fv_min_bytes is greater than _dtp_build_remaining() then
                                _dtp_fail("TOML output exceeds maximum supported size")
                            end
                            set fv_check_index to fv_check_index + 1
                        end
                        set fv_piece to "{ "
                        set fv_stack to collections.push_right(fv_stack, {kind: "text", text: " }"})
                        set fv_index to length(fv_keys) - 1
                        while fv_index is greater than or equal to 0
                            set fv_key to fv_keys[fv_index]
                            set fv_stack to collections.push_right(fv_stack, {kind: "value", value: _dtp_field(fv_value, fv_key), depth: fv_child_depth, ancestors: fv_child_ancestors, mirror: collections.field(fv_task.mirror[2], fv_key)})
                            set fv_stack to collections.push_right(fv_stack, {kind: "text", text: " = "})
                            set fv_stack to collections.push_right(fv_stack, {kind: "text", text: fv_formatted_keys[fv_index]})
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
                    set fv_cycle to _dtp_cycle_check_traversal_weighted(fv_task.ancestors, fv_value, fv_cycle_weight, _dtp_capability_secret, _dtp_call_token)
                    if fv_cycle[0] is yes then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    if length(fv_value) is 0 then
                        set fv_piece to "[]"
                    else
                        set fv_fast_list to _dtp_format_leaf_list(fv_value, _dtp_capability_secret, _dtp_call_token)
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

    to _dtp_emit_table(record, path, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_cycle_budget_reset(_dtp_capability_secret, _dtp_call_token)
        set em_root_path_text to ""
        if length(path) is greater than 0 then
            set em_root_path_text to _dtp_format_path(path)
        end
        set em_root_mirror to _dtp_tree_weight_mirror(record, _dtp_capability_secret, _dtp_call_token)
        set em_root_weight to _dtp_mirror_weight(em_root_mirror)
        set em_root_cycle to _dtp_cycle_check_traversal_weighted(nothing, record, em_root_weight, _dtp_capability_secret, _dtp_call_token)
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
                    set em_key_charge to 16
                    if is_text(em_key) then
                        set em_key_len to length(em_key)
                        if em_key_len is greater than DTP_MAX_KEY_LENGTH then
                            set em_key_len to DTP_MAX_KEY_LENGTH + 1
                        end
                        set em_key_charge to em_key_charge + em_key_len * 16
                    end
                    set em_work to em_work + em_key_charge
                    if em_work is greater than DTP_MAX_VALIDATION_WORK then
                        _dtp_fail("TOML validation exceeds maximum supported work")
                    end
                    set em_value to _dtp_field(em_task.record, em_key)
                    if em_key is nothing or not is_text(em_key) then
                        _dtp_fail("TOML keys must be text")
                    end
                    if em_min_bytes + length(em_key) > _dtp_out_remaining() then
                        _dtp_fail("TOML output exceeds maximum supported size")
                    end
                    set em_formatted_key to _dtp_format_key(em_key)
                    if starts_with(em_formatted_key, "\"") then
                        set em_seen_result to _dtp_set_put_checked(em_seen, em_formatted_key, _dtp_capability_secret, _dtp_call_token)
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
                    if em_min_bytes is greater than _dtp_out_remaining() then
                        _dtp_fail("TOML output exceeds maximum supported size")
                    end
                end
                if em_min_bytes is greater than _dtp_out_remaining() then
                    _dtp_fail("TOML output exceeds maximum supported size")
                end
                set em_scalar_index to 0
                while em_scalar_index is less than length(em_scalars)
                    set em_key to em_scalars[em_scalar_index]
                    set em_line to em_scalar_texts[em_scalar_index] + " = " + _dtp_format_value(_dtp_field(em_task.record, em_key), em_task.depth + 1, _dtp_capability_secret, _dtp_call_token)
                    _dtp_out_append(em_line, _dtp_capability_secret, _dtp_call_token)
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
                    set em_value_cycle to _dtp_cycle_check_traversal_weighted(em_task.ancestors, em_task.value, em_value_weight, _dtp_capability_secret, _dtp_call_token)
                    if em_value_cycle[0] is yes then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set em_child_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.value, em_value_weight)
                    if length(_dtp_out_lines) is greater than 0 then
                        _dtp_out_append("", _dtp_capability_secret, _dtp_call_token)
                    end
                    _dtp_out_append("[" + em_task.path_text + "]", _dtp_capability_secret, _dtp_call_token)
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
                set em_item_cycle to _dtp_cycle_check_traversal_weighted(em_task.ancestors, em_task.item, em_item_weight, _dtp_capability_secret, _dtp_call_token)
                if em_item_cycle[0] is yes then
                    _dtp_fail("TOML value contains a cycle")
                end
                set em_item_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.item, em_item_weight)
                if length(_dtp_out_lines) is greater than 0 then
                    _dtp_out_append("", _dtp_capability_secret, _dtp_call_token)
                end
                _dtp_out_append("[[" + em_task.path_text + "]]", _dtp_capability_secret, _dtp_call_token)
                set em_stack to collections.push_right(em_stack, {kind: "table", record: em_task.item, path_text: em_task.path_text, value: nothing, item: nothing, depth: em_task.depth, ancestors: em_item_ancestors, mirror: em_task.mirror})
            end
        end
    end

    to _dtp_fast_flat_wrapper_piece(wrapper, work_so_far, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        // Validate and format one typed leaf in a flat scalar table. Internal
        // authenticated wrappers never leave parse_toml; public typed value
        // records are validated structurally and by range consistency.
        // Charge the raw-work budget before performing validation/formatting
        // so hostile wide tables reject without paying repeated expensive
        // per-entry work first.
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
            if work_so_far + ffw_pub_work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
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
        if work_so_far + ffw_work_add is greater than DTP_MAX_VALIDATION_WORK then
            _dtp_fail("TOML validation exceeds maximum supported work")
        end
        if ffw_kind is "integer" and is_text(ffw_raw) then
            if _dtp_fast_integer_raw_ok(ffw_raw) and _dtp_wrapper_integer_value_matches(ffw_raw, ffw_value) then
                give back [ffw_raw, ffw_work_add]
            end
        end
        set ffw_piece to _dtp_format_wrapper(wrapper, _dtp_capability_secret, _dtp_call_token)
        give back [ffw_piece, ffw_work_add]
    end

    to _dtp_try_stringify_flat_table(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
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
            set ftf_is_accounted_wrapper to no
            if is_record(ftf_value) then
                if _dtp_is_wrapper(ftf_value) or _dtp_is_public_typed_value(ftf_value) then
                    set ftf_is_accounted_wrapper to yes
                else
                    give back nothing
                end
            else if type_of(ftf_value) is "object" and _dtp_is_public_typed_value(ftf_value) then
                set ftf_is_accounted_wrapper to yes
            end
            set ftf_key_charge to 16
            if is_text(ftf_key) then
                set ftf_key_len to length(ftf_key)
                if ftf_key_len is greater than DTP_MAX_KEY_LENGTH then
                    set ftf_key_len to DTP_MAX_KEY_LENGTH + 1
                end
                set ftf_key_charge to ftf_key_charge + ftf_key_len * 16
            end
            set ftf_work to ftf_work + ftf_key_charge
            if ftf_work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            if ftf_key is nothing or not is_text(ftf_key) then
                _dtp_fail("TOML keys must be text")
            end
            if ftf_out_size + length(ftf_key) + 4 > DTP_MAX_SOURCE_LENGTH then
                _dtp_fail("TOML output exceeds maximum supported size")
            end
            set ftf_key_text to _dtp_format_key(ftf_key)
            if starts_with(ftf_key_text, "\"") then
                set ftf_seen_result to _dtp_set_put_checked(ftf_seen, ftf_key_text, _dtp_capability_secret, _dtp_call_token)
                if ftf_seen_result[0] is yes then
                    _dtp_fail("duplicate TOML serialized key")
                end
                set ftf_seen to ftf_seen_result[1]
            end
            set ftf_piece to nothing
            if ftf_is_accounted_wrapper is yes then
                set ftf_fast_wrap to _dtp_fast_flat_wrapper_piece(ftf_value, ftf_work, _dtp_capability_secret, _dtp_call_token)
                set ftf_piece to ftf_fast_wrap[0]
                set ftf_work to ftf_work + ftf_fast_wrap[1]
                if ftf_work is greater than DTP_MAX_VALIDATION_WORK then
                    _dtp_fail("TOML validation exceeds maximum supported work")
                end
            else
                set ftf_piece to _dtp_format_scalar_leaf(ftf_value, _dtp_capability_secret, _dtp_call_token)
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

    to _dtp_stringify_impl(value, dtp_capability_auth, dtp_frame_auth)
        _dtp_require_active_call(dtp_capability_auth, dtp_frame_auth)
        _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
        if not is_record(value) then
            _dtp_fail("toml_stringify expects a table record")
        end
        // Reject root-level internal wrappers/builders: only ordinary tables
        // may be serialized, and private marker fields are never emitted.
        if _dtp_is_wrapper(value) or _dtp_is_builder(value) or _dtp_is_public_typed_value(value) then
            _dtp_fail("toml_stringify expects a table record")
        end
        _dtp_reject_public_internal(value)
        set ts_flat to _dtp_try_stringify_flat_table(value, _dtp_capability_secret, _dtp_call_token)
        if ts_flat is not nothing then
            _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
            give back ts_flat
        end
        _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
        _dtp_validate_wrapper_tree(value)
        _dtp_emit_table(value, [], _dtp_capability_secret, _dtp_call_token)
        set ts_result to text.join(_dtp_out_lines, "\n")
        if _dtp_byte_len(ts_result) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("TOML output exceeds maximum supported size")
        end
        _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
        give back ts_result
    end

    to toml_stringify(value)
        set ts_permit to nothing
        try
            set ts_permit to uuid.generate()
        catch problem
            set ts_permit to nothing
        end
        if not is_text(ts_permit) then
            _dtp_capability_fail()
        end
        set ts_guard to _dtp_guard_begin(_dtp_guard_capability, "stringify")
        set ts_final to ""
        try
            if _dtp_init_permit is not nothing then
                _dtp_busy_fail()
            end
            set _dtp_init_permit to ts_permit
            try
                _dtp_ensure_runtime_ready(ts_permit)
            finally
                if _dtp_init_permit is ts_permit then
                    set _dtp_init_permit to nothing
                end
            end
            set ts_frame to _dtp_begin_call(_dtp_capability_secret)
            try
                set _dtp_auth_work to 0
                set _dtp_auth_budget_active to yes
                set _dtp_cycle_budget_active to yes
                set ts_snapshot to _dtp_snapshot_state(_dtp_capability_secret, ts_frame)
                try
                    _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
                    set ts_final to _dtp_stringify_impl(value, _dtp_capability_secret, _dtp_call_token)
                    _dtp_reset_state_active(_dtp_capability_secret, _dtp_call_token)
                finally
                    _dtp_restore_state(ts_snapshot, _dtp_capability_secret, ts_frame)
                end
            finally
                set _dtp_auth_budget_active to no
                set _dtp_cycle_budget_active to no
                _dtp_end_call(_dtp_capability_secret, ts_frame)
            end
        finally
            _dtp_guard_end(_dtp_guard_capability, ts_guard)
        end
        give back ts_final
    end

    export _dtp_char_at, _dtp_location, _dtp_reset_state, _dtp_decimal_to_text_bounded, _dtp_is_finite_number, _dtp_state_number_ok, _dtp_state_bool_ok, _dtp_utf8_len_bounded, _dtp_fail, _dtp_capability_fail, _dtp_require_active_call_context, _dtp_copy_state_value, _dtp_parse_budget_check, _dtp_parse_charge, _dtp_lookup_work_check, _dtp_parse_node_charge, _dtp_empty_record, _dtp_byte_len, _dtp_utf8_len, _dtp_excerpt, _dtp_hex_to_bytes, _dtp_byte_xor, _dtp_valid_byte_list, _dtp_hmac_sha256_hex, _dtp_const_eq_text, _dtp_derive_hash_salts, _dtp_capability_valid, _dtp_frame_valid, _dtp_require_active_call, _dtp_snapshot_state, _dtp_end_call, _dtp_busy_fail, _dtp_begin_call, _dtp_guard_probe, _dtp_hmac_secret_hex, _dtp_mint_bootstrap_capability, _dtp_clear_secret_state, _dtp_derive_secret_component, _dtp_ensure_runtime_ready, _dtp_ensure_secret, _dtp_const_eq_builder_tag, _dtp_hash_text, _dtp_map_slot, _dtp_map_entry_missing, _dtp_map_lookup_slot, _dtp_map_put_slot_status, _dtp_map_add_slot_status, _dtp_map_put_slot, _dtp_map_lookup, _dtp_map_put, _dtp_require_parse_phase, _dtp_new_builder, _dtp_is_array_builder, _dtp_new_array_builder, _dtp_array_builder_count, _dtp_array_builder_last, _dtp_array_builder_append, _dtp_builder_shape_valid, _dtp_is_builder, _dtp_builder_head, _dtp_builder_map, _dtp_builder_with, _dtp_builder_names, _dtp_builder_names_values, _dtp_builder_values, _dtp_is_digit, _dtp_is_hex_char, _dtp_is_bare_char, _dtp_is_forbidden_control, _dtp_strip_leading_zeros, _dtp_has_legacy_nil_marker, _dtp_public_typed_record, _dtp_public_typed_parts, _dtp_public_special_float, _dtp_is_public_typed_value, _dtp_is_public_special_float, _dtp_wrapper_value_text, _dtp_wrapper_digest, _dtp_wrapper_register, _dtp_wrapper_tag_value, _dtp_wrap, _dtp_is_wrapper, _dtp_wrapper_shape_valid, _dtp_reserved_key_message, _dtp_reject_reserved_record_keys, _dtp_reject_public_internal, _dtp_has_direct_field, _dtp_has_builder_marker, _dtp_has, _dtp_field, _dtp_list_set, _dtp_composite_equal_bounded, _dtp_snapshot_nested_valid, _dtp_snapshot_shape_valid, _dtp_restore_state, _dtp_composite_weight_bounded, _dtp_mirror_weight, _dtp_tree_weight_mirror, _dtp_cycle_check_weighted, _dtp_cycle_check_and_weight, _dtp_value_in_ancestors_bounded, _dtp_value_in_ancestors, _dtp_cycle_budget_reset, _dtp_cycle_check_traversal_weighted, _dtp_cycle_check_traversal, _dtp_value_in_ancestors_traversal, _dtp_extend_ancestors, _dtp_descend_ancestors, _dtp_all_digits, _dtp_integer_canonical, _dtp_exact_integer, _dtp_decimal_digits_exceed, _dtp_integer_exact_text, _dtp_integer_text_safe, _dtp_safe_integer, _dtp_reject_reserved_key, _dtp_record_set, _dtp_builder_put_new, _dtp_tail, _dtp_join_paths, _dtp_is_index, _dtp_is_digit_text, _dtp_to_index, _dtp_array_builder_get, _dtp_array_builder_set, _dtp_index_text_value, _dtp_empty_for, _dtp_path_state_found, _dtp_path_state_missing, _dtp_path_state_invalid, _dtp_get_path_state, _dtp_get_path_mode, _dtp_get_path, _dtp_get_path_any, _dtp_prefix, _dtp_path_hits_array_text, _dtp_put_child, _dtp_set_path, _dtp_set_has, _dtp_get_header_parent, _dtp_append_instance_part, _dtp_prefix_reserve, _dtp_key_part_hash, _dtp_prefix_child, _dtp_prefix_keys, _dtp_table_instance_key, _dtp_ensure_table, _dtp_prefix_ids_records, _dtp_new_set, _dtp_add_unique, _dtp_set_put_checked, _dtp_path_in_namespaces, _dtp_prefix_keys_in_namespace, _dtp_dotted_prefix_conflict, _dtp_paths_equal, _dtp_common_prefix_length, _dtp_char_sizes_from_text, _dtp_char_size_at, _dtp_peek, _dtp_peek_at, _dtp_advance, _dtp_at_end, _dtp_starts_with_text, _dtp_consume_newline, _dtp_skip_spaces, _dtp_skip_comment, _dtp_skip_document_space, _dtp_finish_line, _dtp_read_hex, _dtp_unicode_text, _dtp_parse_escape, _dtp_parse_basic_string, _dtp_parse_literal_string, _dtp_try_line_continuation, _dtp_parse_multiline_basic, _dtp_parse_multiline_literal, _dtp_check_key_size, _dtp_parse_key, _dtp_parse_key_path, _dtp_valid_underscores, _dtp_based_bits, _dtp_integer_out_of_range, _dtp_parse_based_integer, _dtp_valid_float, _dtp_is_leap_year, _dtp_days_in_month, _dtp_valid_date, _dtp_valid_time_with_offset, _dtp_valid_time, _dtp_valid_offset, _dtp_valid_datetime, _dtp_parse_number, _dtp_try_ascii_small_integer, _dtp_try_fast_decimal_integer, _dtp_parse_scalar_token, _dtp_skip_collection_space, _dtp_is_date_prefix, _dtp_scan_bare_token, _dtp_drop_last, _dtp_set_last, _dtp_stack_top, _dtp_stack_replace_top, _dtp_materialize_items, _dtp_flat_result, _dtp_try_flat_array, _dtp_parse_value, _dtp_parse_array_table_header, _dtp_parse_table_header, _dtp_finalize_ready, _dtp_try_fast_top_level_assignment, _dtp_try_parse_simple_flat, _dtp_is_table_array, _dtp_hex4, _dtp_quote_string, _dtp_digits_in_base, _dtp_valid_integer_raw, _dtp_integer_raw_in_range, _dtp_valid_float_raw, _dtp_valid_special_float_raw, _dtp_float_raw_overflows, _dtp_exact_integer_number, _dtp_format_integer, _dtp_format_float, _dtp_expected_special_float, _dtp_fast_integer_raw_ok, _dtp_wrapper_integer_value_matches, _dtp_format_typed_fields, _dtp_format_wrapper, _dtp_format_public_typed_value, _dtp_untag, _dtp_validate_wrapper_known, _dtp_validate_public_typed_known, _dtp_validate_wrapper_tree, _dtp_split_path_text, _dtp_lookup_impl, _dtp_lookup, _dtp_format_key, _dtp_format_path, _dtp_format_decimal_expanded, toml_get, toml_get_exact, toml_table_keys, _dtp_format_decimal_text, _dtp_format_number, _dtp_public_from_wrapper, _dtp_finalize, _dtp_parse_impl, parse_toml, _dtp_build_remaining, _dtp_out_remaining, _dtp_add_fragment, _dtp_out_append, _dtp_format_wrapper_validated, _dtp_format_scalar_leaf, _dtp_format_leaf_list, _dtp_format_value, _dtp_emit_table, _dtp_fast_flat_wrapper_piece, _dtp_try_stringify_flat_table, _dtp_stringify_impl, toml_stringify
end
