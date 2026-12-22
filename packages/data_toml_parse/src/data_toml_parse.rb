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
    constant DTP_MAX_TRAVERSAL_NODES to 65536
    constant DTP_MAX_INTEGER_RAW_LENGTH to 65536
    constant DTP_MAX_VALIDATION_WORK to 2097152
    constant DTP_MAX_FINALIZE_WORK to 2097152
    constant DTP_MAX_PARSE_WORK to 8388608
    constant DTP_MAX_LOOKUP_WORK to 8388608
    constant DTP_MAX_PARSE_NODES to 32768
    constant DTP_MAX_PREFIX_ENTRIES to 4096
    constant DTP_MAX_PATH_TEXT_LENGTH to 1050625
    constant DTP_MAX_SAFE_INTEGER to 9007199254740991
    constant DTP_MAX_LIST_INDEX to 1048576
    constant DTP_MAX_INDEX_DIGITS to 16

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
    set _dtp_parse_nodes to 0
    set _dtp_parse_work to 0
    set _dtp_speculative to no
    set _dtp_bare_slots to []
    set _dtp_bare_slot_seed to -1
    set _dtp_ascii_chars to []
    set _dtp_bom_offset to 0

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
        set _dtp_parse_nodes to 0
        set _dtp_parse_work to 0
        set _dtp_speculative to no
        set _dtp_bom_offset to 0
    end

    to _dtp_snapshot_state()
        // Hash seed/serial are process-level hardening state and intentionally
        // excluded: parse calls advance them and that must survive restore.
        give back [_dtp_source, _dtp_chars, _dtp_pos, _dtp_total, _dtp_out_lines, _dtp_build_size, _dtp_out_size, _dtp_active, _dtp_char_sizes, _dtp_prefix_ids, _dtp_prefix_values, _dtp_prefix_serial, _dtp_source_bytes, _dtp_ascii_source, _dtp_parse_nodes, _dtp_parse_work, _dtp_bom_offset, _dtp_speculative]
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
        set _dtp_prefix_ids to snapshot[9]
        set _dtp_prefix_values to snapshot[10]
        set _dtp_prefix_serial to snapshot[11]
        set _dtp_source_bytes to snapshot[12]
        set _dtp_ascii_source to snapshot[13]
        set _dtp_parse_nodes to snapshot[14]
        set _dtp_parse_work to snapshot[15]
        set _dtp_bom_offset to snapshot[16]
        if length(snapshot) is greater than 17 then
            set _dtp_speculative to snapshot[17]
        end
        give back nothing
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
        if _dtp_speculative is not yes then
            _dtp_parse_budget_check()
        end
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
        if _dtp_speculative is not yes then
            _dtp_parse_budget_check()
        end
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

    set _dtp_hash_entropy to time.now()
    set _dtp_hash_seed to (floor(random_number() * 2147483000) + _dtp_hash_entropy.seconds + _dtp_hash_entropy.nanoseconds) % 2147483647
    if _dtp_hash_seed is 0 then
        set _dtp_hash_seed to 1
    end
    set _dtp_hash_base to 257 + floor(random_number() * 3920000)
    set _dtp_hash_mul to 257 + floor(random_number() * 3920000)
    set _dtp_hash_serial to 0
    // Private capability values. Wrapper tags are authenticated with a
    // process-private secret and private random marker field names so a user
    // record or arbitrary TOML key cannot be mistaken for trusted parser state,
    // even if a wrapper tag value is copied. Builder tags are never exposed to
    // callers at all.
    set _dtp_internal_seed to 7 + floor(random_number() * 2147480000)
    set _dtp_internal_secret to "s" + to_text(_dtp_internal_seed) + ":" + to_text(_dtp_hash_entropy.nanoseconds)
    set _dtp_builder_tag to "b1:" + _dtp_internal_secret
    // Internal record marker field names are process-private and random so
    // arbitrary TOML table keys can never collide with parser state.
    set _dtp_field_nonce to 13 + floor(random_number() * 2147470000)
    set _dtp_wrapper_field to "dtpw_" + to_text(_dtp_field_nonce) + "_" + to_text(_dtp_hash_entropy.nanoseconds % 1000000007)
    set _dtp_builder_field to "dtpb_" + to_text(_dtp_field_nonce + 1) + "_" + to_text((_dtp_hash_entropy.nanoseconds + 7919) % 1000000007)

    to _dtp_hash_text(key)
        set ht_text to key
        if not is_text(ht_text) then
            set ht_text to to_text(ht_text)
        end
        // No memoized hash cache: comparing candidate text entries was more
        // expensive than hashing for long keys.
        set ht_bytes to might fail bytes.from_text(ht_text)
        if ht_bytes is nothing then
            give back 0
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

    to _dtp_rebuild_bare_slots()
        set _dtp_bare_slots to []
        set rbs_index to 0
        while rbs_index < 64
            set rbs_code to 0
            if rbs_index < 26 then
                set rbs_code to 97 + rbs_index
            else if rbs_index < 52 then
                set rbs_code to 65 + rbs_index - 26
            else if rbs_index < 62 then
                set rbs_code to 48 + rbs_index - 52
            else if rbs_index is 62 then
                set rbs_code to 95
            else
                set rbs_code to 45
            end
            set rbs_hash to _dtp_hash_seed
            set rbs_hash to (rbs_hash * _dtp_hash_base + rbs_code + 1) % 2147483647
            set rbs_hash to (rbs_hash * _dtp_hash_mul + _dtp_hash_seed) % 2147483647
            append("_dtp_bare_slots", to_text(rbs_hash) + ":" + text.slice(DTP_BARE_KEY_CHARS, rbs_index, 1))
            set rbs_index to rbs_index + 1
        end
        set _dtp_bare_slot_seed to _dtp_hash_seed
    end

    to _dtp_map_slot(key)
        // Salt every host-map key with a per-parse randomized hash prefix so a
        // deterministic host map cannot be collision-attacked with chosen keys.
        if _dtp_bare_slot_seed is not _dtp_hash_seed then
            _dtp_rebuild_bare_slots()
        end
        if is_text(key) and length(key) is 1 then
            set ms_bare_index to text.index_of(DTP_BARE_KEY_CHARS, key)
            if ms_bare_index is not nothing then
                give back _dtp_bare_slots[ms_bare_index]
            end
        end
        set ms_key_text to key
        if not is_text(ms_key_text) then
            set ms_key_text to to_text(ms_key_text)
        end
        give back to_text(_dtp_hash_text(ms_key_text)) + ":" + ms_key_text
    end

    to _dtp_map_lookup(map_root, key)
        if map_root is nothing then
            give back nothing
        end
        set ml_entry to collections.get(map_root, _dtp_map_slot(key))
        if ml_entry is nothing then
            give back nothing
        end
        if ml_entry.value is nothing then
            give back nothing
        end
        give back ml_entry
    end

    to _dtp_map_put(map_root, key, value)
        set mp_base to map_root
        if mp_base is nothing then
            set mp_base to collections.defaultdict(nothing)
        end
        set mp_slot to _dtp_map_slot(key)
        if _dtp_active is yes then
            set mp_existing to collections.get(mp_base, mp_slot)
            if mp_existing is nothing or mp_existing.value is nothing then
                _dtp_parse_node_charge()
            end
        end
        give back collections.put(mp_base, mp_slot, value)
    end

    to _dtp_new_builder()
        _dtp_parse_node_charge()
        give back collections.namedtuple([_dtp_builder_field, "head", "map"], [_dtp_builder_tag, nothing, nothing])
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
        try
            if collections.field(value, _dtp_builder_field) is not _dtp_builder_tag then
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
        if contains(keys(value), _dtp_builder_field) then
            give back yes
        end
        give back no
    end

    to _dtp_is_builder(value)
        if not is_record(value) then
            give back no
        end
        if not contains(keys(value), _dtp_builder_field) then
            give back no
        end
        try
            set ib_tag to collections.field(value, _dtp_builder_field)
        catch problem
            give back no
        end
        if ib_tag is _dtp_builder_tag then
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

    to _dtp_builder_values(value)
        set bv_names to _dtp_builder_names(value)
        set bv_map to _dtp_builder_map(value)
        set bv_values to []
        for each bv_name in bv_names
            set bv_entry to _dtp_map_lookup(bv_map, bv_name)
            if bv_entry is nothing then
                _dtp_fail("invalid internal TOML builder")
            end
            append("bv_values", bv_entry.value)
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

    to _dtp_strip_leading_zeros(value)
        if value is "" or not starts_with(value, "0") then
            give back value
        end
        set slz_length to length(value)
        if slz_length is 1 then
            give back value
        end
        if slz_length is less than 64 then
            set slz_index to 0
            while slz_index is less than slz_length - 1 and text.slice(value, slz_index, 1) is "0"
                set slz_index to slz_index + 1
            end
            if slz_index is 0 then
                give back value
            end
            give back text.slice(value, slz_index, slz_length - slz_index)
        end
        set slz_bytes to might fail bytes.from_text(value)
        if slz_bytes is nothing then
            give back value
        end
        set slz_index to 0
        set slz_total to length(slz_bytes)
        while slz_index is less than slz_total - 1 and slz_bytes[slz_index] is 48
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

    to _dtp_reject_public_internal(value)
        if not is_record(value) then
            give back nothing
        end
        set rp_keys to keys(value)
        if contains(rp_keys, _dtp_builder_field) then
            _dtp_fail("invalid internal TOML builder")
        end
        if contains(rp_keys, _dtp_wrapper_field) then
            if not _dtp_is_wrapper(value) then
                _dtp_fail("invalid internal TOML wrapper")
            end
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

    to _dtp_wrapper_signature(kind, raw)
        // Authenticate the wrapper's semantic content (kind + canonical raw
        // text) with a process-private secret. A caller can copy a valid tag
        // from an existing wrapper, but cannot mint one for different content.
        set ws_text to to_text(kind) + "\u001f" + to_text(raw)
        set ws_bytes to might fail bytes.from_text(ws_text)
        if ws_bytes is nothing then
            give back "0:0"
        end
        set ws_first to _dtp_internal_seed + 17
        set ws_second to _dtp_internal_seed + 31
        set ws_index to 0
        while ws_index is less than length(ws_bytes)
            set ws_byte to ws_bytes[ws_index]
            set ws_first to (ws_first * _dtp_hash_base + ws_byte + 1) % 2147483647
            set ws_second to (ws_second * _dtp_hash_mul + ws_byte + 3) % 2147483647
            set ws_index to ws_index + 1
        end
        set ws_first to (ws_first * _dtp_hash_mul + _dtp_internal_seed) % 2147483647
        set ws_second to (ws_second * _dtp_hash_base + _dtp_internal_seed + 1) % 2147483647
        give back to_text(ws_first) + ":" + to_text(ws_second)
    end

    to _dtp_wrapper_tag_value(kind, raw)
        give back "w1:" + _dtp_wrapper_signature(kind, raw)
    end

    to _dtp_wrap(kind, value, raw)
        give back collections.namedtuple([_dtp_wrapper_field, "kind", "value", "raw"], [_dtp_wrapper_tag_value(kind, raw), kind, value, raw])
    end

    to _dtp_is_wrapper(value)
        if not is_record(value) then
            give back no
        end
        if not contains(keys(value), _dtp_wrapper_field) then
            give back no
        end
        try
            set iw_tag to collections.field(value, _dtp_wrapper_field)
        catch problem
            give back no
        end
        if not is_text(iw_tag) or not starts_with(iw_tag, "w1:") then
            give back no
        end
        try
            set iw_kind to collections.field(value, "kind")
            set iw_raw to collections.field(value, "raw")
        catch problem
            give back no
        end
        if not is_text(iw_kind) or not is_text(iw_raw) then
            give back no
        end
        give back iw_tag is _dtp_wrapper_tag_value(iw_kind, iw_raw)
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

    to _dtp_descend_ancestors(ancestors, value)
        set da_node to ancestors
        while da_node is not nothing
            if da_node.value is value then
                _dtp_fail("TOML value contains a cycle")
            end
            set da_node to da_node.next
        end
        give back {value: value, next: ancestors}
    end

    to _dtp_integer_exact_text(raw)
        set iet_exact to _dtp_exact_integer(raw)
        give back decimal.to_text(iet_exact)
    end

    to _dtp_integer_text_safe(text)
        set its_digits to text
        if starts_with(its_digits, "-") then
            set its_digits to text.slice(its_digits, 1, length(its_digits) - 1)
        end
        give back not _dtp_decimal_digits_exceed(its_digits, "9007199254740991")
    end

    to _dtp_safe_integer(raw, value)
        set si_exact to might fail _dtp_exact_integer(raw)
        if si_exact is nothing then
            give back value
        end
        set si_text to might fail decimal.to_text(si_exact)
        if si_text is nothing then
            give back value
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

    to _dtp_untag(value, exact)
        set ut_stack to collections.deque([{kind: "visit", value: value, depth: 0, ancestors: nothing}])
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
                    if collections.field(ut_value, "kind") is "integer" then
                        if exact is yes then
                            set ut_exact_value to _dtp_exact_integer(collections.field(ut_value, "raw"))
                            set ut_results to collections.push_right(ut_results, ut_exact_value)
                        else
                            set ut_safe_value to _dtp_safe_integer(collections.field(ut_value, "raw"), collections.field(ut_value, "value"))
                            set ut_results to collections.push_right(ut_results, ut_safe_value)
                        end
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

    to _dtp_record_set(record, key, value)
        if _dtp_is_builder(record) then
            // Values live in the builder map; the linked list only records
            // insertion order. Overwrites are O(1) and never rebuild the list.
            set rs_head to _dtp_builder_head(record)
            set rs_map to _dtp_builder_map(record)
            if _dtp_map_lookup(rs_map, key) is nothing then
                set rs_head to {key: key, value: value, next: rs_head}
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

    to _dtp_builder_put_new(builder, key, value)
        // Fast path for scalar assignments: one slot hash, duplicate check,
        // node charge and map put without re-hashing the key twice.
        set bpn_slot to _dtp_map_slot(key)
        set bpn_map to _dtp_builder_map(builder)
        if bpn_map is nothing then
            set bpn_map to collections.defaultdict(nothing)
        end
        set bpn_existing to collections.get(bpn_map, bpn_slot)
        if bpn_existing is not nothing and bpn_existing.value is not nothing then
            _dtp_fail("duplicate TOML key")
        end
        _dtp_parse_node_charge()
        set bpn_map to collections.put(bpn_map, bpn_slot, value)
        set bpn_head to {key: key, value: value, next: _dtp_builder_head(builder)}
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

    to _dtp_get_path_mode(container, path, text_index, reject_internal)
        if length(path) is greater than DTP_MAX_DEPTH + 1 then
            _dtp_fail("TOML path exceeds maximum depth")
        end
        _dtp_parse_charge(length(path) + 1)
        set gp_work to length(path) + 1
        _dtp_lookup_work_check(gp_work)
        set gp_current to container
        set gp_index to 0
        set gp_steps to 0
        set gp_list_fallback to no
        while gp_index is less than length(path)
            set gp_steps to gp_steps + 1
            if gp_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                give back nothing
            end
            set gp_part to path[gp_index]
            set gp_work to gp_work + 1
            if is_text(gp_part) then
                if length(gp_part) is greater than DTP_MAX_KEY_LENGTH then
                    _dtp_fail("TOML path segment exceeds maximum supported length")
                end
                set gp_work to gp_work + length(gp_part)
            end
            _dtp_lookup_work_check(gp_work)
            if is_list(gp_current) then
                if type_of(gp_part) is "number" or (text_index is yes and _dtp_is_digit_text(gp_part)) then
                    set gp_position to nothing
                    if type_of(gp_part) is "number" then
                        if not _dtp_is_index(gp_part) then
                            give back nothing
                        end
                        set gp_position to gp_part
                    else
                        set gp_position to _dtp_index_text_value(gp_part)
                        if gp_position is nothing then
                            give back nothing
                        end
                    end
                    if gp_position is greater than or equal to length(gp_current) then
                        give back nothing
                    end
                    set gp_current to gp_current[gp_position]
                    set gp_index to gp_index + 1
                    set gp_list_fallback to no
                else
                    if not is_text(gp_part) then
                        give back nothing
                    end
                    if length(gp_current) is 0 then
                        give back nothing
                    end
                    set gp_current to gp_current[length(gp_current) - 1]
                    set gp_list_fallback to yes
                end
            else if is_record(gp_current) then
                set gp_keys to keys(gp_current)
                set gp_work to gp_work + length(gp_keys)
                _dtp_lookup_work_check(gp_work)
                if reject_internal is yes then
                    if _dtp_has_builder_marker(gp_current) or _dtp_is_builder(gp_current) or _dtp_has_legacy_nil_marker(gp_current, gp_keys, "__dtp_builder__") then
                        _dtp_fail("invalid internal TOML builder")
                    end
                    if _dtp_has_legacy_nil_marker(gp_current, gp_keys, "__dtp_wrapper__") then
                        _dtp_fail("invalid internal TOML wrapper")
                    end
                    if _dtp_is_wrapper(gp_current) then
                        if not _dtp_wrapper_shape_valid(gp_current) then
                            _dtp_fail("invalid internal TOML wrapper")
                        end
                        if _dtp_has(gp_current, gp_part) then
                            _dtp_fail("invalid internal TOML wrapper")
                        end
                    end
                end
                if not _dtp_has(gp_current, gp_part) then
                    give back nothing
                end
                set gp_current to _dtp_field(gp_current, gp_part)
                set gp_index to gp_index + 1
                set gp_list_fallback to no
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
        _dtp_parse_charge(length(path) + 1)
        set ha_current to container
        set ha_index to 0
        while ha_index is less than length(path)
            set ha_part to path[ha_index]
            if is_list(ha_current) then
                if not _dtp_is_index(ha_part) then
                    give back yes
                end
                set ha_position to _dtp_to_index(ha_part)
                if ha_position is less than 0 or ha_position is greater than or equal to length(ha_current) then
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
                if pc_position is less than 0 or pc_position is greater than length(container) then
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
            if is_number(key) then
                _dtp_fail("array index is out of range")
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
                    if sp_position is greater than or equal to 0 and sp_position is less than length(sp_current) then
                        set sp_next to sp_current[sp_position]
                    end
                else if is_number(sp_key) then
                    _dtp_fail("array index is out of range")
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
        // Single incremental descent. The previous implementation re-walked
        // every prefix from the root at each depth, which was quadratic in
        // path depth times key length. Descend once, and when the first
        // missing level is reached attach the whole remaining chain with one
        // _dtp_set_path call.
        set et_root to container
        set et_current to container
        set et_depth to 0
        set et_steps to 0
        while et_depth is less than length(path)
            set et_steps to et_steps + 1
            if et_steps is greater than DTP_MAX_DEPTH * 4 + 16 then
                _dtp_fail("TOML path exceeds maximum depth")
            end
            set et_key to path[et_depth]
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
            else if is_record(et_current) then
                if _dtp_has(et_current, et_key) then
                    set et_next to _dtp_field(et_current, et_key)
                end
            end
            if et_consumed is no then
                set et_current to et_next
            else
                if et_next is nothing then
                    set et_root to _dtp_set_path(et_root, path, _dtp_new_builder())
                    give back et_root
                end
                if _dtp_is_wrapper(et_next) then
                    _dtp_fail("table header reuses an existing value key")
                else if is_list(et_next) then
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

    to _dtp_append_instance_part(current, part)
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
        // Keys are interned by a length plus two independently salted 31-bit
        // hashes instead of the raw key text. This bounds stored path-ID keys
        // to a constant size so lookups stay O(1) in key length and never
        // grow quadratic with depth, while ~62 bits of hash make collisions
        // negligible even at the 4096 prefix-entry ceiling. Both hashes run
        // in a single byte pass and still charge work by key length.
        set kph_text to to_text(key)
        set kph_bytes to might fail bytes.from_text(kph_text)
        if kph_bytes is nothing then
            give back "h0:0:0"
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
        give back "h" + to_text(length(kph_bytes)) + ":" + to_text(kph_first) + ":" + to_text(kph_second)
    end

    to _dtp_prefix_child(parent_id, marker, part)
        _dtp_parse_charge(1)
        set pc_child_key to parent_id + "|" + marker + "|" + part
        set pc_entry to _dtp_map_lookup(_dtp_prefix_ids, pc_child_key)
        if pc_entry is nothing then
            set pc_child_id to _dtp_prefix_reserve()
            set _dtp_prefix_ids to _dtp_map_put(_dtp_prefix_ids, pc_child_key, pc_child_id)
            give back pc_child_id
        end
        give back pc_entry.value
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
            end
            if pk_handled is no then
                set pk_part to "k" + _dtp_key_part_hash(pk_key)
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
        give back _dtp_map_put(items, value, yes)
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

    to _dtp_char_at(index)
        if index is less than 0 or index is greater than or equal to _dtp_total then
            give back ""
        end
        give back text.slice(_dtp_source, index, 1)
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
                    if vf_exponent_digits is greater than DTP_MAX_FLOAT_EXPONENT_DIGITS then
                        give back no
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
            give back _dtp_wrap("integer", asi_value, asi_token)
        end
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
        set fd_value to to_number(token)
        give back _dtp_wrap("integer", fd_value, token)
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

    to _dtp_try_flat_array(start_depth)
        _dtp_advance(1)
        set fa_items to []
        _dtp_skip_collection_space()
        if _dtp_peek() is "]" then
            _dtp_advance(1)
            give back {ok: yes, value: fa_items}
        end
        if start_depth is greater than DTP_MAX_DEPTH then
            _dtp_fail("maximum TOML nesting depth exceeded")
        end
        set fa_running to yes
        while fa_running is yes
            _dtp_parse_charge(1)
            set fa_character to _dtp_peek()
            if fa_character is "" or fa_character is "," or fa_character is "]" then
                _dtp_fail("expected a TOML value")
            end
            if fa_character is "[" or fa_character is "{" then
                give back {ok: no, value: nothing, items: fa_items}
            end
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
        give back {ok: yes, value: fa_items}
    end

    to _dtp_parse_value(start_depth)
        _dtp_skip_spaces()
        set vp_first to _dtp_peek()
        if vp_first is "[" then
            set _dtp_speculative to yes
            set fa_try to _dtp_try_flat_array(start_depth)
            set _dtp_speculative to no
            if fa_try.ok is yes then
                _dtp_parse_budget_check()
                give back fa_try.value
            end
            // Commit the already parsed scalar prefix and resume the general
            // parser at the nested container so the prefix is charged and
            // parsed exactly once.
            _dtp_parse_budget_check()
            set fa_resume_prefix to fa_try.items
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
            set vp_stack to collections.deque([{kind: "array", item_head: nothing, item_count: length(fa_resume_prefix), prefix: fa_resume_prefix, table: _dtp_new_builder(), path: [], depth: start_depth}])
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
            give back yes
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
                    set fr_index to fr_index + 1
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

    to _dtp_finalize(value)
        if _dtp_is_wrapper(value) then
            give back value
        end
        if _dtp_is_builder(value) then
            set fz_fast_names to _dtp_builder_names(value)
            set fz_fast_values to _dtp_builder_values(value)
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
                    set fz_results to collections.push_right(fz_results, fz_value)
                else if _dtp_is_builder(fz_value) then
                    set fz_names to _dtp_builder_names(fz_value)
                    set fz_values to _dtp_builder_values(fz_value)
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

    to _dtp_parse_impl(source)
        _dtp_reset_state()
        if not is_text(source) then
            _dtp_fail("parse_toml expects text")
        end
        set _dtp_hash_serial to _dtp_hash_serial + 1
        set _dtp_hash_seed to (_dtp_hash_seed + _dtp_hash_serial * 2654435761) % 2147483647
        if _dtp_hash_seed is 0 then
            set _dtp_hash_seed to 1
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
                set pi_source_bytes to bytes.from_text(source)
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
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
                    set pt_no_lists to no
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
                    set pt_current_table to _dtp_get_path(pt_root, pt_current_path)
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
                set pt_simple_scalar to no
                if length(pt_current_path) is 0 and length(pt_key_path) is 1 and not is_list(pt_value) and (not is_record(pt_value) or _dtp_is_wrapper(pt_value)) then
                    set pt_simple_scalar to yes
                end
                if pt_simple_scalar is yes then
                    set pt_root to _dtp_builder_put_new(pt_root, pt_full_path[0], pt_value)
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
                if pt_common + 1 is greater than pt_check_start then
                    set pt_check_start to pt_common + 1
                end
                set pt_prefix_depth to pt_check_start
                while pt_prefix_depth is less than length(pt_full_path)
                    set pt_prefix_key to pt_prefix_before_suffix[pt_prefix_depth - 1 - pt_prefix_start]
                    if _dtp_set_has(pt_defined_tables, pt_prefix_key) then
                        _dtp_fail("dotted keys cannot redefine an explicit table")
                    end
                    set pt_prefix_depth to pt_prefix_depth + 1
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
                _dtp_finish_line()
            end
        end
        set pt_final to _dtp_finalize(pt_root)
        _dtp_reset_state()
        give back pt_final
    end

    to parse_toml(source)
        set pt_snapshot to _dtp_snapshot_state()
        set pt_result to nothing
        try
            _dtp_reset_state()
            set pt_result to _dtp_parse_impl(source)
            _dtp_reset_state()
        finally
            _dtp_restore_state(pt_snapshot)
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
            if ei_digits is "" or length(ei_digits) is greater than 64 then
                _dtp_fail("invalid internal integer value")
            end
            give back decimal.from_text(ei_sign + ei_digits)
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

    to _dtp_wrapper_shape_valid(wrapper)
        if not is_record(wrapper) then
            give back no
        end
        set wv_keys to keys(wrapper)
        if length(wv_keys) is not 4 then
            give back no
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
        if fw_kind is "integer" then
            if _dtp_fast_integer_raw_ok(fw_raw) then
                if is_number(fw_value) and to_text(fw_value) is fw_raw then
                    give back fw_raw
                end
            end
        end
        if _dtp_byte_len(fw_raw) is greater than DTP_MAX_SOURCE_LENGTH then
            _dtp_fail("invalid internal TOML wrapper")
        end
        if fw_kind is "integer" and _dtp_byte_len(fw_raw) is greater than DTP_MAX_INTEGER_RAW_LENGTH then
            _dtp_fail("invalid internal integer value")
        end
        if fw_kind is "integer" then
            if not is_number(fw_value) or not _dtp_is_finite_number(fw_value) then
                _dtp_fail("invalid internal integer value")
            end
            if not _dtp_valid_integer_raw(fw_raw) or not _dtp_integer_raw_in_range(fw_raw) then
                _dtp_fail("invalid internal integer value")
            end
            set iw_exact_text to might fail _dtp_integer_exact_text(fw_raw)
            if iw_exact_text is nothing then
                _dtp_fail("invalid internal integer value")
            end
            set iw_cache_exact to might fail decimal.from_number(fw_value)
            if iw_cache_exact is nothing then
                _dtp_fail("invalid internal integer value")
            end
            set iw_cache_text to might fail decimal.to_text(iw_cache_exact)
            if iw_cache_text is nothing then
                _dtp_fail("invalid internal integer value")
            end
            if _dtp_integer_text_safe(iw_exact_text) or _dtp_integer_text_safe(iw_cache_text) then
                if iw_cache_text is not iw_exact_text then
                    _dtp_fail("invalid internal integer value")
                end
            end
            give back _dtp_format_integer(fw_raw, iw_exact_text)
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

    to _dtp_validate_wrapper_known(wrapper, record_keys, work, count)
        set vk_shape_ok to no
        set vk_kind to nothing
        set vk_val to nothing
        set vk_raw_text to nothing
        if length(record_keys) is 4 then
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
            set work to work + _dtp_byte_len(vk_raw_text) * 16 * count
            if work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
        end
        set vk_fast_valid to no
        if vk_shape_ok is yes and vk_kind is "integer" then
            if _dtp_fast_integer_raw_ok(vk_raw_text) then
                if is_number(vk_val) and to_text(vk_val) is vk_raw_text then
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

    to _dtp_validate_wrapper_tree(value)
        set vw_stack to {kind: "visit", value: value, record_keys: nothing, depth: 0, ancestors: nothing, mult: 1, next: nothing}
        set vw_nodes to 0
        set vw_work to 0
        while vw_stack is not nothing
            set vw_task to vw_stack
            set vw_stack to vw_task.next
            set vw_value to vw_task.value
            set vw_depth to vw_task.depth
            set vw_ancestors to vw_task.ancestors
            set vw_mult to vw_task.mult
            set vw_nodes to vw_nodes + vw_mult
            set vw_work to vw_work + 8 * vw_mult + (vw_depth + 1) * vw_mult
            if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                _dtp_fail("TOML value traversal exceeds maximum supported size")
            end
            if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                _dtp_fail("TOML validation exceeds maximum supported work")
            end
            if is_list(vw_value) then
                if vw_depth is greater than DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                set vw_child_ancestors to _dtp_descend_ancestors(vw_ancestors, vw_value)
                set vw_list_len to length(vw_value)
                if vw_nodes + vw_mult * vw_list_len is greater than DTP_MAX_TRAVERSAL_NODES then
                    _dtp_fail("TOML value traversal exceeds maximum supported size")
                end
                set vw_child_depth to vw_depth + 1
                set vw_list_single_done to no
                if vw_list_len is 2 then
                  if vw_value[0] is vw_value[1] then
                    set vw_list_single_done to yes
                    set vw_child to vw_value[0]
                    set vw_count to vw_mult * 2
                    if is_list(vw_child) then
                        set vw_stack to {kind: "visit", value: vw_child, record_keys: nothing, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_count, next: vw_stack}
                    else if is_record(vw_child) then
                        set vw_child_keys to keys(vw_child)
                        set vw_child_is_wrapper to _dtp_is_wrapper(vw_child)
                        if vw_child_is_wrapper is yes then
                            set vw_nodes to vw_nodes + vw_count
                            set vw_work to vw_work + 8 * vw_count
                            if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                                _dtp_fail("TOML value traversal exceeds maximum supported size")
                            end
                            if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                                _dtp_fail("TOML validation exceeds maximum supported work")
                            end
                            set vw_work to _dtp_validate_wrapper_known(vw_child, vw_child_keys, vw_work, vw_count)
                        else
                            set vw_stack to {kind: "visit", value: vw_child, record_keys: vw_child_keys, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_count, next: vw_stack}
                        end
                    else
                        set vw_nodes to vw_nodes + vw_count
                        set vw_work to vw_work + 8 * vw_count
                        if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                            _dtp_fail("TOML value traversal exceeds maximum supported size")
                        end
                        if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                            _dtp_fail("TOML validation exceeds maximum supported work")
                        end
                    end
                end
                end
                if vw_list_single_done is no then
                    set vw_index to 0
                    while vw_index is less than vw_list_len
                        set vw_child to vw_value[vw_index]
                        if is_list(vw_child) then
                            set vw_stack to {kind: "visit", value: vw_child, record_keys: nothing, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_mult, next: vw_stack}
                        else if is_record(vw_child) then
                            set vw_child_keys to keys(vw_child)
                            set vw_child_is_wrapper to _dtp_is_wrapper(vw_child)
                            if vw_child_is_wrapper is yes then
                                set vw_nodes to vw_nodes + vw_mult
                                set vw_work to vw_work + 8 * vw_mult
                                if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                                    _dtp_fail("TOML value traversal exceeds maximum supported size")
                                end
                                if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                                    _dtp_fail("TOML validation exceeds maximum supported work")
                                end
                                set vw_work to _dtp_validate_wrapper_known(vw_child, vw_child_keys, vw_work, vw_mult)
                            else
                                set vw_stack to {kind: "visit", value: vw_child, record_keys: vw_child_keys, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_mult, next: vw_stack}
                            end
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
                end
            else if is_record(vw_value) then
                set vw_record_keys to vw_task.record_keys
                if vw_record_keys is nothing then
                    set vw_record_keys to keys(vw_value)
                end
                set vw_is_wrapper to _dtp_is_wrapper(vw_value)
                if vw_is_wrapper is yes then
                    set vw_work to _dtp_validate_wrapper_known(vw_value, vw_record_keys, vw_work, vw_mult)
                else
                    if contains(vw_record_keys, _dtp_builder_field) then
                        _dtp_fail("invalid internal TOML builder")
                    end
                    if contains(vw_record_keys, _dtp_wrapper_field) then
                        _dtp_fail("invalid internal TOML wrapper")
                    end
                    if _dtp_has_legacy_nil_marker(vw_value, vw_record_keys, "__dtp_builder__") then
                        _dtp_fail("invalid internal TOML builder")
                    end
                    if _dtp_has_legacy_nil_marker(vw_value, vw_record_keys, "__dtp_wrapper__") then
                        _dtp_fail("invalid internal TOML wrapper")
                    end
                    if vw_depth is greater than DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    set vw_child_ancestors to _dtp_descend_ancestors(vw_ancestors, vw_value)
                    if vw_nodes + vw_mult * length(vw_record_keys) is greater than DTP_MAX_TRAVERSAL_NODES then
                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                    end
                    set vw_child_depth to vw_depth + 1
                    set vw_record_single_done to no
                    if length(vw_record_keys) is 2 then
                        set vw_rec_first to collections.field(vw_value, vw_record_keys[0])
                        set vw_rec_second to collections.field(vw_value, vw_record_keys[1])
                        if vw_rec_first is vw_rec_second then
                            set vw_record_single_done to yes
                            set vw_child to vw_rec_first
                            set vw_count to vw_mult * 2
                            if is_list(vw_child) then
                                set vw_stack to {kind: "visit", value: vw_child, record_keys: nothing, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_count, next: vw_stack}
                            else if is_record(vw_child) then
                                set vw_child_keys to keys(vw_child)
                                set vw_child_is_wrapper to _dtp_is_wrapper(vw_child)
                                if vw_child_is_wrapper is yes then
                                    set vw_nodes to vw_nodes + vw_count
                                    set vw_work to vw_work + 8 * vw_count
                                    if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                                    end
                                    if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                                        _dtp_fail("TOML validation exceeds maximum supported work")
                                    end
                                    set vw_work to _dtp_validate_wrapper_known(vw_child, vw_child_keys, vw_work, vw_count)
                                else
                                    set vw_stack to {kind: "visit", value: vw_child, record_keys: vw_child_keys, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_count, next: vw_stack}
                                end
                            else
                                set vw_nodes to vw_nodes + vw_count
                                set vw_work to vw_work + 8 * vw_count
                                if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                                    _dtp_fail("TOML value traversal exceeds maximum supported size")
                                end
                                if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                                    _dtp_fail("TOML validation exceeds maximum supported work")
                                end
                            end
                        end
                    end
                    if vw_record_single_done is no then
                        for each vw_name in vw_record_keys
                            set vw_child to collections.field(vw_value, vw_name)
                            if is_list(vw_child) then
                                set vw_stack to {kind: "visit", value: vw_child, record_keys: nothing, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_mult, next: vw_stack}
                            else if is_record(vw_child) then
                                set vw_child_keys to keys(vw_child)
                                set vw_child_is_wrapper to _dtp_is_wrapper(vw_child)
                                if vw_child_is_wrapper is yes then
                                    set vw_nodes to vw_nodes + vw_mult
                                    set vw_work to vw_work + 8 * vw_mult
                                    if vw_nodes is greater than DTP_MAX_TRAVERSAL_NODES then
                                        _dtp_fail("TOML value traversal exceeds maximum supported size")
                                    end
                                    if vw_work is greater than DTP_MAX_VALIDATION_WORK then
                                        _dtp_fail("TOML validation exceeds maximum supported work")
                                    end
                                    set vw_work to _dtp_validate_wrapper_known(vw_child, vw_child_keys, vw_work, vw_mult)
                                else
                                    set vw_stack to {kind: "visit", value: vw_child, record_keys: vw_child_keys, depth: vw_child_depth, ancestors: vw_child_ancestors, mult: vw_mult, next: vw_stack}
                                end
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
            end
        end
        give back nothing
    end

    to _dtp_split_path_text(path_text)
        if length(path_text) is greater than DTP_MAX_PATH_TEXT_LENGTH then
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

    to _dtp_lookup_impl(table, path, fallback, exact)
        set _dtp_active to no
        _dtp_reject_public_internal(table)
        if not is_record(table) then
            give back fallback
        end
        set tg_path to path
        if is_text(tg_path) then
            if tg_path is "" then
                set tg_path to []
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
        set tg_snapshot to _dtp_snapshot_state()
        set tg_result to fallback
        try
            set tg_result to _dtp_lookup_impl(table, path, fallback, exact)
        finally
            _dtp_restore_state(tg_snapshot)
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
        set tk_snapshot to _dtp_snapshot_state()
        set tk_result to []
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
                    if path is not "" then
                        set tk_table to toml_get(table, path, nothing)
                    end
                else if is_list(path) then
                    set tk_table to toml_get(table, path, nothing)
                else
                    set tk_skip to yes
                end
            end
            if tk_skip is no and is_record(tk_table) then
                set tk_result to keys(tk_table)
            end
        finally
            _dtp_restore_state(tk_snapshot)
        end
        give back tk_result
    end

    to _dtp_format_key(key)
        if not is_text(key) then
            set key to to_text(key)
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
        // decimal.to_text may emit exponent notation (e.g. 1.5E+3). Expand
        // it to a plain integer string so legitimate integral decimals are
        // serializable instead of being rejected as non-digits.
        set fd_exp_mark to text.index_of(fd_digits, "e")
        if fd_exp_mark is nothing then
            set fd_exp_mark to text.index_of(fd_digits, "E")
        end
        if fd_exp_mark is not nothing then
            set fd_mantissa to text.slice(fd_digits, 0, fd_exp_mark)
            set fd_exp_text to text.slice(fd_digits, fd_exp_mark + 1, length(fd_digits) - fd_exp_mark - 1)
            set fd_exp_negative to no
            if starts_with(fd_exp_text, "-") then
                set fd_exp_negative to yes
                set fd_exp_text to text.slice(fd_exp_text, 1, length(fd_exp_text) - 1)
            else if starts_with(fd_exp_text, "+") then
                set fd_exp_text to text.slice(fd_exp_text, 1, length(fd_exp_text) - 1)
            end
            if length(fd_exp_text) is 0 or length(fd_exp_text) is greater than DTP_MAX_FLOAT_EXPONENT_DIGITS or not _dtp_all_digits(fd_exp_text) then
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
        if not _dtp_all_digits(fd_digits) or _dtp_integer_out_of_range(fd_digits, 10, fd_negative) then
            _dtp_fail("cannot serialize an integer outside the TOML range")
        end
        if fd_negative is yes then
            give back "-" + fd_digits
        end
        give back fd_digits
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
        if fwv_kind is "float" or fwv_kind is "datetime" or fwv_kind is "special_float" then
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
        set fvs_is_record to no
        if is_record(value) then
            set fvs_is_record to yes
        end
        set fvs_is_list to no
        if is_list(value) then
            set fvs_is_list to yes
        end
        set fvs_is_wrapper to no
        if fvs_is_record is yes then
            if _dtp_is_wrapper(value) then
                set fvs_is_wrapper to yes
            end
        end
        if fvs_is_list is no and (fvs_is_record is no or fvs_is_wrapper is yes) then
            set _dtp_build_size to 0
            set fvs_piece to nothing
            if value is nothing then
                _dtp_fail("TOML has no null value")
            else if fvs_is_wrapper is yes then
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
        set fv_stack to collections.deque([{kind: "value", value: value, depth: start_depth, ancestors: []}])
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
                    if _dtp_value_in_ancestors(fv_task.ancestors, fv_value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set fv_child_ancestors to _dtp_extend_ancestors(fv_task.ancestors, fv_value)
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
                    if fv_task.depth is greater than or equal to DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    if _dtp_value_in_ancestors(fv_task.ancestors, fv_value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    if length(fv_value) is 0 then
                        set fv_piece to "[]"
                    else
                        set fv_fast_list to _dtp_format_leaf_list(fv_value)
                        if fv_fast_list is not nothing then
                            set fv_piece to fv_fast_list
                        else
                            set fv_child_ancestors to _dtp_extend_ancestors(fv_task.ancestors, fv_value)
                            set fv_child_depth to fv_task.depth + 1
                            set fv_min_bytes to 2 + length(fv_value) + 2 * (length(fv_value) - 1)
                            if fv_min_bytes is greater than _dtp_build_remaining() then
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
        set em_root_path_text to ""
        if length(path) is greater than 0 then
            set em_root_path_text to _dtp_format_path(path)
        end
        set em_stack to collections.deque([{kind: "table", record: record, path_text: em_root_path_text, value: nothing, item: nothing, depth: 0, ancestors: [record]}])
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
                set em_scalars to []
                set em_scalar_texts to []
                set em_tables to []
                set em_table_texts to []
                set em_min_bytes to 0
                for each em_key in em_keys
                    set em_value to _dtp_field(em_task.record, em_key)
                    set em_formatted_key to _dtp_format_key(em_key)
                    set em_key_bytes to _dtp_byte_len(em_formatted_key)
                    if is_record(em_value) and not _dtp_is_wrapper(em_value) then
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
                    set em_stack to collections.push_right(em_stack, {kind: "entry", record: nothing, path_text: em_child_path_text, value: _dtp_field(em_task.record, em_key), item: nothing, depth: em_task.depth + 1, ancestors: em_task.ancestors})
                    set em_index to em_index - 1
                end
            else if em_task.kind is "entry" then
                if is_record(em_task.value) and not _dtp_is_wrapper(em_task.value) then
                    if em_task.depth is greater than or equal to DTP_MAX_DEPTH then
                        _dtp_fail("TOML value exceeds maximum depth")
                    end
                    if _dtp_value_in_ancestors(em_task.ancestors, em_task.value) then
                        _dtp_fail("TOML value contains a cycle")
                    end
                    set em_child_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.value)
                    if length(_dtp_out_lines) is greater than 0 then
                        _dtp_out_append("")
                    end
                    _dtp_out_append("[" + em_task.path_text + "]")
                    set em_stack to collections.push_right(em_stack, {kind: "table", record: em_task.value, path_text: em_task.path_text, value: nothing, item: nothing, depth: em_task.depth, ancestors: em_child_ancestors})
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
                        set em_stack to collections.push_right(em_stack, {kind: "array_item", record: nothing, path_text: em_task.path_text, value: nothing, item: em_task.value[em_index], depth: em_task.depth, ancestors: em_task.ancestors})
                        set em_index to em_index - 1
                    end
                end
            else if em_task.kind is "array_item" then
                if em_task.depth is greater than or equal to DTP_MAX_DEPTH then
                    _dtp_fail("TOML value exceeds maximum depth")
                end
                if _dtp_value_in_ancestors(em_task.ancestors, em_task.item) then
                    _dtp_fail("TOML value contains a cycle")
                end
                set em_item_ancestors to _dtp_extend_ancestors(em_task.ancestors, em_task.item)
                if length(_dtp_out_lines) is greater than 0 then
                    _dtp_out_append("")
                end
                _dtp_out_append("[[" + em_task.path_text + "]]")
                set em_stack to collections.push_right(em_stack, {kind: "table", record: em_task.item, path_text: em_task.path_text, value: nothing, item: nothing, depth: em_task.depth, ancestors: em_item_ancestors})
            end
        end
    end

    to _dtp_stringify_impl(value)
        _dtp_reset_state()
        if not is_record(value) then
            _dtp_fail("toml_stringify expects a table record")
        end
        _dtp_reject_public_internal(value)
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
        set ts_snapshot to _dtp_snapshot_state()
        set ts_final to ""
        try
            _dtp_reset_state()
            set ts_final to _dtp_stringify_impl(value)
            _dtp_reset_state()
        finally
            _dtp_restore_state(ts_snapshot)
        end
        give back ts_final
    end

    export parse_toml, toml_get, toml_get_exact, toml_table_keys, toml_stringify
end
