// sys_which - pure Redblue executable path resolver.
//
// Redblue does not expose host environment variables or file metadata such as
// permission bits. The resolver therefore works on a caller-supplied snapshot
// of the file system: a list (or record map) of paths with optional kind,
// permission mode, execute flag and symlink target information. The package
// performs the same PATH search, empty-entry, direct-path, executable-bit and
// symlink-following rules as the well-tested implementations listed in
// rb.toml, but it never touches the host file system itself.
module sys_which
    constant SW_NUL to bytes.text([0])
    constant SW_PATH_SEPARATOR to ":"
    constant SW_SLASH to "/"
    constant SW_MAX_SYMLINK_DEPTH to 40
    constant SW_MAX_PATH_LENGTH to 65536
    constant SW_MAX_PATH_COMPONENTS to 4096
    constant SW_MAX_PATH_ENTRIES to 4096
    constant SW_MAX_SNAPSHOT_ENTRIES to 4096
    constant SW_MAX_AGGREGATE_CHARS to 1048576
    constant SW_MAX_RECORD_FIELDS to 64
    constant SW_SYMLINK_HOP_COST to 64
    constant SW_MAX_RAW_VALUE_DEPTH to 16
    constant SW_MAX_RAW_VALUE_NODES to 16384
    constant SW_MAX_ERROR_CHARS to 256
    constant SW_MAX_ERROR_OUTPUT_CHARS to 512
    constant SW_SAFE_ERROR_ASCII to "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz _-./:'\"" 
    to _sw_sanitize(value)
        if not is_text(value) then
            give back "non_text"
        end
        set sw_s_text to value
        if length(sw_s_text) > SW_MAX_ERROR_CHARS then
            set sw_s_text to text.slice(sw_s_text, 0, SW_MAX_ERROR_CHARS)
        end
        set sw_s_bytes to nothing
        try
            set sw_s_bytes to bytes.from_text(sw_s_text)
        catch sw_s_problem
            give back "unencodable"
        end
        set sw_s_out to []
        set sw_s_index to 0
        while sw_s_index < length(sw_s_bytes) and length(sw_s_out) < SW_MAX_ERROR_OUTPUT_CHARS
            set sw_s_byte to sw_s_bytes[sw_s_index]
            set sw_s_safe to no
            if sw_s_byte >= 32 and sw_s_byte <= 126 then
                if text.contains(SW_SAFE_ERROR_ASCII, bytes.text([sw_s_byte])) then
                    set sw_s_safe to yes
                end
            end
            if sw_s_safe is yes then
                set sw_s_out to push(sw_s_out, sw_s_byte)
            else
                if length(sw_s_out) + 4 > SW_MAX_ERROR_OUTPUT_CHARS then
                    break
                end
                set sw_s_high to math.floor(sw_s_byte / 16)
                set sw_s_low to sw_s_byte % 16
                set sw_s_out to push(sw_s_out, 92)
                set sw_s_out to push(sw_s_out, 120)
                if sw_s_high < 10 then
                    set sw_s_out to push(sw_s_out, 48 + sw_s_high)
                else
                    set sw_s_out to push(sw_s_out, 87 + sw_s_high)
                end
                if sw_s_low < 10 then
                    set sw_s_out to push(sw_s_out, 48 + sw_s_low)
                else
                    set sw_s_out to push(sw_s_out, 87 + sw_s_low)
                end
            end
            set sw_s_index to sw_s_index + 1
        end
        give back bytes.text(sw_s_out)
    end
    to _sw_fail(reason)
        assert(no, "sys_which: " + _sw_sanitize(reason))
        give back nothing
    end
    to _sw_byte_length(value)
        set sw_bl_length to 0
        try
            set sw_bl_length to length(bytes.from_text(value))
        catch sw_bl_problem
            _sw_fail("text must be valid UTF-8")
        end
        give back sw_bl_length
    end
    to _sw_require_text(value, label)
        if not is_text(value) then
            _sw_fail(label + " must be text")
        end
        if text.contains(value, SW_NUL) then
            _sw_fail(label + " must not contain a NUL character")
        end
        if _sw_byte_length(value) > SW_MAX_PATH_LENGTH then
            _sw_fail(label + " must have at most " + to_text(SW_MAX_PATH_LENGTH) + " bytes")
        end
        give back value
    end
    to _sw_char_at(source, index, total)
        if index >= 0 and index < total then
            give back text.slice(source, index, 1)
        end
        give back ""
    end
    to _sw_has_more_path(path, index, total)
        set sw_hm_index to index
        while sw_hm_index < total
            if _sw_char_at(path, sw_hm_index, total) is not SW_SLASH then
                give back yes
            end
            set sw_hm_index to sw_hm_index + 1
        end
        give back no
    end
    to _sw_default_path()
        give back ["/usr/local/bin", "/usr/bin", "/bin", "/usr/local/sbin", "/usr/sbin", "/sbin"]
    end
    // ---------------------------------------------------------------------
    // Lexical POSIX path normalization
    // ---------------------------------------------------------------------
    to _sw_normalize_impl(source, strict)
        if _sw_byte_length(source) > SW_MAX_PATH_LENGTH then
            if strict then
                _sw_fail("path must have at most " + to_text(SW_MAX_PATH_LENGTH) + " bytes")
            end
            give back {ok: no, path: ""}
        end
        if source is "" then
            give back {ok: yes, path: "."}
        end
        set sw_n_absolute to no
        if _sw_char_at(source, 0, length(source)) is SW_SLASH then
            set sw_n_absolute to yes
        end
        set sw_n_components to collections.deque([])
        set sw_n_index to 0
        set sw_n_total to length(source)
        set sw_n_segments to 0
        while sw_n_index < sw_n_total
            while sw_n_index < sw_n_total and _sw_char_at(source, sw_n_index, sw_n_total) is SW_SLASH
                set sw_n_index to sw_n_index + 1
            end
            if sw_n_index >= sw_n_total then
                break
            end
            set sw_n_segments to sw_n_segments + 1
            if sw_n_segments > SW_MAX_PATH_COMPONENTS then
                if strict then
                    _sw_fail("path must have at most " + to_text(SW_MAX_PATH_COMPONENTS) + " components")
                end
                give back {ok: no, path: ""}
            end
            set sw_n_start to sw_n_index
            while sw_n_index < sw_n_total and _sw_char_at(source, sw_n_index, sw_n_total) is not SW_SLASH
                set sw_n_index to sw_n_index + 1
            end
            set sw_n_segment to text.slice(source, sw_n_start, sw_n_index - sw_n_start)
            if sw_n_segment is "." then
                set sw_n_segment to ""
            else if sw_n_segment is ".." then
                if length(sw_n_components) > 0 then
                    set sw_n_popped to collections.pop_right(sw_n_components)
                    set sw_n_components to sw_n_popped.deque
                    if sw_n_popped.value is not ".." then
                        set sw_n_segment to ""
                    else
                        set sw_n_components to collections.push_right(sw_n_components, sw_n_popped.value)
                        if sw_n_absolute then
                            set sw_n_segment to ""
                        end
                    end
                else if sw_n_absolute then
                    set sw_n_segment to ""
                end
            end
            if sw_n_segment is not "" then
                if length(sw_n_components) >= SW_MAX_PATH_COMPONENTS then
                    if strict then
                        _sw_fail("path must have at most " + to_text(SW_MAX_PATH_COMPONENTS) + " components")
                    end
                    give back {ok: no, path: ""}
                end
                set sw_n_components to collections.push_right(sw_n_components, sw_n_segment)
            end
        end
        if length(sw_n_components) is 0 then
            if sw_n_absolute then
                give back {ok: yes, path: SW_SLASH}
            end
            give back {ok: yes, path: "."}
        end
        set sw_n_result_parts to []
        while length(sw_n_components) > 0
            set sw_n_popped to collections.pop_left(sw_n_components)
            set sw_n_components to sw_n_popped.deque
            set sw_n_result_parts to push(sw_n_result_parts, sw_n_popped.value)
        end
        set sw_n_result to text.join(sw_n_result_parts, SW_SLASH)
        if sw_n_absolute then
            give back {ok: yes, path: SW_SLASH + sw_n_result}
        end
        give back {ok: yes, path: sw_n_result}
    end
    to _sw_normalize(source)
        give back _sw_normalize_impl(source, yes).path
    end
    to _sw_try_normalize(source)
        give back _sw_normalize_impl(source, no)
    end
    to _sw_dirname(path)
        set sw_d_normalized to _sw_normalize(path)
        if sw_d_normalized is SW_SLASH then
            give back SW_SLASH
        end
        set sw_d_slash to text.last_index_of(sw_d_normalized, SW_SLASH)
        if sw_d_slash is nothing then
            give back "."
        end
        if sw_d_slash is 0 then
            give back SW_SLASH
        end
        give back text.slice(sw_d_normalized, 0, sw_d_slash)
    end
    to _sw_join(directory, name)
        set sw_j_directory to directory
        if sw_j_directory is "" then
            set sw_j_directory to "."
        end
        if sw_j_directory is "." then
            give back _sw_try_normalize("./" + name)
        end
        if _sw_char_at(sw_j_directory, length(sw_j_directory) - 1, length(sw_j_directory)) is SW_SLASH then
            give back _sw_try_normalize(sw_j_directory + name)
        end
        give back _sw_try_normalize(sw_j_directory + SW_SLASH + name)
    end
    to _sw_append(directory, name)
        if directory is "" or directory is "." then
            give back name
        end
        if _sw_char_at(directory, length(directory) - 1, length(directory)) is SW_SLASH then
            give back directory + name
        end
        give back directory + SW_SLASH + name
    end
    to _sw_contains_slash(value)
        if text.index_of(value, SW_SLASH) is not nothing then
            give back yes
        end
        give back no
    end
    to _sw_has_trailing_separator(value)
        if length(value) > 0 and _sw_char_at(value, length(value) - 1, length(value)) is SW_SLASH then
            give back yes
        end
        give back no
    end
    to _sw_has_dot_final_component(value)
        set sw_hd_total to length(value)
        set sw_hd_index to sw_hd_total - 1
        while sw_hd_index >= 0 and _sw_char_at(value, sw_hd_index, sw_hd_total) is SW_SLASH
            set sw_hd_index to sw_hd_index - 1
        end
        if sw_hd_index < 0 then
            give back no
        end
        set sw_hd_end to sw_hd_index
        while sw_hd_index >= 0 and _sw_char_at(value, sw_hd_index, sw_hd_total) is not SW_SLASH
            set sw_hd_index to sw_hd_index - 1
        end
        set sw_hd_component to text.slice(value, sw_hd_index + 1, sw_hd_end - sw_hd_index)
        if sw_hd_component is "." or sw_hd_component is ".." then
            give back yes
        end
        give back no
    end
    to _sw_has_parent_component(value)
        for each sw_hp_segment in text.split(value, SW_SLASH)
            if sw_hp_segment is ".." then
                give back yes
            end
        end
        give back no
    end
    // ---------------------------------------------------------------------
    // PATH list handling
    // ---------------------------------------------------------------------
    to _sw_path_entries_budget(path_value, max_chars)
        if is_text(path_value) then
            _sw_require_text(path_value, "PATH")
            if _sw_byte_length(path_value) > max_chars then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            if path_value is "" then
                give back {entries: [""], chars: 0}
            end
            set sw_pe_split to text.split(path_value, SW_PATH_SEPARATOR)
            if length(sw_pe_split) > SW_MAX_PATH_ENTRIES then
                _sw_fail("PATH must have at most " + to_text(SW_MAX_PATH_ENTRIES) + " entries")
            end
            give back {entries: sw_pe_split, chars: _sw_byte_length(path_value)}
        end
        if is_list(path_value) then
            if length(path_value) > SW_MAX_PATH_ENTRIES then
                _sw_fail("PATH must have at most " + to_text(SW_MAX_PATH_ENTRIES) + " entries")
            end
            set sw_pe_result to []
            set sw_pe_chars to 0
            for each sw_pe_entry in path_value
                _sw_require_text(sw_pe_entry, "PATH entry")
                set sw_pe_chars to sw_pe_chars + _sw_byte_length(sw_pe_entry)
                if sw_pe_chars > max_chars then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                set sw_pe_result to push(sw_pe_result, sw_pe_entry)
            end
            give back {entries: sw_pe_result, chars: sw_pe_chars}
        end
        _sw_fail("PATH must be text or a list of text entries")
        give back {entries: [], chars: 0}
    end
    to _sw_path_entries(path_value)
        give back _sw_path_entries_budget(path_value, SW_MAX_AGGREGATE_CHARS).entries
    end
    to _sw_env_path_alias_canonical(value, alias)
        if not is_text(value) and not is_list(value) then
            _sw_fail("environment " + alias + " must be text or a list of text entries")
        end
        set sw_ecp_entries to _sw_path_entries_budget(value, SW_MAX_AGGREGATE_CHARS).entries
        set sw_ecp_sig to to_text(length(sw_ecp_entries))
        for each sw_ecp_entry in sw_ecp_entries
            set sw_ecp_norm to _sw_try_normalize(sw_ecp_entry)
            if sw_ecp_norm.ok then
                set sw_ecp_sig to sw_ecp_sig + SW_NUL + sw_ecp_norm.path
            else
                set sw_ecp_sig to sw_ecp_sig + SW_NUL + sw_ecp_entry
            end
        end
        give back sw_ecp_sig
    end
    to _sw_environment_path(environment)
        if environment is nothing then
            give back _sw_default_path()
        end
        if is_text(environment) or is_list(environment) then
            give back environment
        end
        if is_record(environment) then
            set sw_ep_keys to keys(environment)
            if length(sw_ep_keys) > SW_MAX_RECORD_FIELDS then
                _sw_fail("environment record must have at most " + to_text(SW_MAX_RECORD_FIELDS) + " fields")
            end
            set sw_ep_chars to 0
            for each sw_ep_key in sw_ep_keys
                if is_text(sw_ep_key) then
                    set sw_ep_chars to sw_ep_chars + _sw_byte_length(sw_ep_key)
                    if sw_ep_chars > SW_MAX_AGGREGATE_CHARS then
                        _sw_fail("environment and filesystem snapshot exceed aggregate input budget")
                    end
                end
                set sw_ep_value to collections.field(environment, sw_ep_key)
                set sw_ep_cost to _sw_raw_value_cost(sw_ep_value, SW_MAX_AGGREGATE_CHARS - sw_ep_chars, 0, SW_MAX_RAW_VALUE_NODES)
                if sw_ep_cost.cost > SW_MAX_AGGREGATE_CHARS - sw_ep_chars then
                    _sw_fail("environment and filesystem snapshot exceed aggregate input budget")
                end
                set sw_ep_chars to sw_ep_chars + sw_ep_cost.cost
            end
            set sw_ep_chosen to nothing
            set sw_ep_canonical to nothing
            for each sw_ep_alias in ["PATH", "Path", "path"]
                if sw_ep_alias is in sw_ep_keys then
                    set sw_ep_alias_value to collections.field(environment, sw_ep_alias)
                    set sw_ep_alias_canonical to _sw_env_path_alias_canonical(sw_ep_alias_value, sw_ep_alias)
                    if sw_ep_chosen is nothing then
                        set sw_ep_chosen to sw_ep_alias_value
                        set sw_ep_canonical to sw_ep_alias_canonical
                    else if sw_ep_alias_canonical is not sw_ep_canonical then
                        _sw_fail("environment PATH aliases disagree")
                    end
                end
            end
            if sw_ep_chosen is not nothing then
                give back sw_ep_chosen
            end
            give back _sw_default_path()
        end
        _sw_fail("environment must be a record, text, list of text entries, or nothing")
        give back _sw_default_path()
    end
    // ---------------------------------------------------------------------
    // Snapshot normalization
    // ---------------------------------------------------------------------
    to _sw_boolean(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_number(value) then
            if value is 1 then
                give back yes
            end
            if value is 0 then
                give back no
            end
        end
        if is_text(value) then
            set sw_b_word to lowercase(text.trim(value))
            if sw_b_word is "yes" or sw_b_word is "true" or sw_b_word is "1" or sw_b_word is "on" then
                give back yes
            end
            if sw_b_word is "no" or sw_b_word is "false" or sw_b_word is "0" or sw_b_word is "off" then
                give back no
            end
        end
        _sw_fail(label + " must be yes or no")
        give back no
    end
    to _sw_normalize_kind(value, label)
        if value is nothing then
            give back "file"
        end
        if not is_text(value) then
            _sw_fail(label + " kind must be text")
        end
        set sw_k_word to lowercase(text.trim(value))
        if sw_k_word is "file" or sw_k_word is "regular" or sw_k_word is "regular_file" or sw_k_word is "f" then
            give back "file"
        end
        if sw_k_word is "dir" or sw_k_word is "directory" or sw_k_word is "d" then
            give back "directory"
        end
        if sw_k_word is "link" or sw_k_word is "symlink" or sw_k_word is "l" then
            give back "symlink"
        end
        if sw_k_word is "fifo" or sw_k_word is "socket" or sw_k_word is "device" or sw_k_word is "block" or sw_k_word is "char" or sw_k_word is "character" then
            give back sw_k_word
        end
        _sw_fail("unknown file kind '" + value + "'")
        give back "file"
    end
    to _sw_parse_octal(source, label)
        set sw_po_digits to text.trim(source)
        if text.starts_with(lowercase(sw_po_digits), "0o") then
            set sw_po_digits to text.slice(sw_po_digits, 2, length(sw_po_digits) - 2)
        end
        if length(sw_po_digits) is 0 then
            _sw_fail(label + " must not be empty")
        end
        if length(sw_po_digits) > 4 then
            _sw_fail(label + " must have at most four octal digits")
        end
        set sw_po_value to 0
        for each sw_po_index from 0 to length(sw_po_digits) - 1
            set sw_po_character to text.slice(sw_po_digits, sw_po_index, 1)
            set sw_po_digit to text.index_of("01234567", sw_po_character)
            if sw_po_digit is nothing then
                _sw_fail(label + " may only contain octal digits 0 to 7")
            end
            set sw_po_value to sw_po_value * 8 + sw_po_digit
        end
        give back sw_po_value
    end
    to _sw_mode_value(mode, label)
        if is_text(mode) then
            give back _sw_parse_octal(mode, label)
        end
        if is_number(mode) then
            // Reject non-finite and non-integral numbers before any floor or
            // bit extraction so NaN/Infinity can never bypass validation.
            if not (mode >= 0) or not (mode <= 4095) then
                _sw_fail(label + " must be between 0 and 4095")
            end
            if mode is not mode then
                _sw_fail(label + " must be a finite whole number")
            end
            set sw_mv_floor to math.floor(mode)
            if sw_mv_floor is not mode then
                _sw_fail(label + " must be a whole number")
            end
            give back sw_mv_floor
        end
        _sw_fail(label + " must be a number of permission bits or octal text")
        give back 0
    end
    to _sw_id_value(value, label)
        if not is_number(value) then
            _sw_fail(label + " must be a whole number")
        end
        if not (value >= 0) or not (value <= 4294967295) then
            _sw_fail(label + " must be between 0 and 4294967295")
        end
        if value is not value then
            _sw_fail(label + " must be a finite whole number")
        end
        set sw_iv_floor to math.floor(value)
        if sw_iv_floor is not value then
            _sw_fail(label + " must be a whole number")
        end
        give back sw_iv_floor
    end
    to _sw_group_match(groups, gid)
        for each sw_gm_group in groups
            if sw_gm_group is gid then
                give back yes
            end
        end
        give back no
    end
    to _sw_mode_executable(sw_me_value, owner_uid, owner_gid, caller_uid, caller_gid, caller_groups)
        if owner_uid is not nothing and caller_uid is not nothing and caller_uid is owner_uid then
            give back math.floor(sw_me_value / 64) % 2 is 1
        end
        if owner_gid is not nothing then
            if caller_gid is not nothing and caller_gid is owner_gid then
                give back math.floor(sw_me_value / 8) % 2 is 1
            end
            if _sw_group_match(caller_groups, owner_gid) is yes then
                give back math.floor(sw_me_value / 8) % 2 is 1
            end
        end
        give back sw_me_value % 2 is 1
    end
    to _sw_keys_has_any(record_keys, candidates)
        for each sw_rh_candidate in candidates
            if sw_rh_candidate is in record_keys then
                give back yes
            end
        end
        give back no
    end
    to _sw_record_has_any(record, candidates)
        give back _sw_keys_has_any(keys(record), candidates)
    end
    to _sw_keys_first(record, record_keys, candidates, label)
        for each sw_rf_candidate in candidates
            if sw_rf_candidate is in record_keys then
                give back collections.field(record, sw_rf_candidate)
            end
        end
        _sw_fail(label)
        give back nothing
    end
    to _sw_record_first(record, candidates, label)
        give back _sw_keys_first(record, keys(record), candidates, label)
    end
    to _sw_require_record_fields(record, label)
        set sw_rff_keys to keys(record)
        if length(sw_rff_keys) > SW_MAX_RECORD_FIELDS then
            _sw_fail(label + " record must have at most " + to_text(SW_MAX_RECORD_FIELDS) + " fields")
        end
        give back sw_rff_keys
    end
    to _sw_record_with_path(record, path, label)
        set sw_rwp_keys to _sw_require_record_fields(record, label)
        set sw_rwp_names to []
        set sw_rwp_values to []
        for each sw_rwp_name in sw_rwp_keys
            if sw_rwp_name is not "path" and sw_rwp_name is not "name" and sw_rwp_name is not "filename" then
                set sw_rwp_names to push(sw_rwp_names, sw_rwp_name)
                set sw_rwp_values to push(sw_rwp_values, collections.field(record, sw_rwp_name))
            end
        end
        set sw_rwp_names to push(sw_rwp_names, "path")
        set sw_rwp_values to push(sw_rwp_values, path)
        give back collections.namedtuple(sw_rwp_names, sw_rwp_values)
    end
    to _sw_record_with_parent_paths(entry, extra_paths)
        if length(extra_paths) is 0 then
            give back entry
        end
        set sw_rpp_names to keys(entry)
        set sw_rpp_values to []
        for each sw_rpp_name in sw_rpp_names
            if sw_rpp_name is "parent_paths" then
                set sw_rpp_combined to []
                for each sw_rpp_existing in collections.field(entry, sw_rpp_name)
                    set sw_rpp_combined to push(sw_rpp_combined, sw_rpp_existing)
                end
                for each sw_rpp_extra in extra_paths
                    set sw_rpp_combined to push(sw_rpp_combined, sw_rpp_extra)
                end
                set sw_rpp_values to push(sw_rpp_values, sw_rpp_combined)
            else
                set sw_rpp_values to push(sw_rpp_values, collections.field(entry, sw_rpp_name))
            end
        end
        give back collections.namedtuple(sw_rpp_names, sw_rpp_values)
    end
    to _sw_parent_paths_for(path)
        if _sw_has_parent_component(path) is yes then
            give back [path]
        end
        give back []
    end
    to _sw_normalize_entry(raw, label, ctx)
        if is_text(raw) then
            set sw_ne_text_path to _sw_require_text(raw, label + " path")
            if sw_ne_text_path is "" then
                _sw_fail(label + " path must not be empty")
            end
            set sw_ne_text_parents to []
            if _sw_has_parent_component(sw_ne_text_path) is yes then
                set sw_ne_text_parents to [sw_ne_text_path]
            end
            give back {path: _sw_normalize(sw_ne_text_path), kind: "file", exists: yes, executable: no, target: nothing, parent_paths: sw_ne_text_parents}
        end
        if not is_record(raw) then
            _sw_fail(label + " must be a text path or a record")
        end
        set sw_ne_keys to _sw_require_record_fields(raw, label)
        if _sw_keys_has_any(sw_ne_keys, ["path", "name", "filename"]) is no then
            _sw_fail(label + " record must contain a path field")
        end
        set sw_ne_path to nothing
        set sw_ne_parent_paths to []
        for each sw_ne_path_alias in ["path", "name", "filename"]
            if sw_ne_path_alias is in sw_ne_keys then
                set sw_ne_alias_text to _sw_require_text(collections.field(raw, sw_ne_path_alias), label + " path")
                if sw_ne_alias_text is "" then
                    _sw_fail(label + " path must not be empty")
                end
                if _sw_has_parent_component(sw_ne_alias_text) is yes then
                    set sw_ne_parent_paths to push(sw_ne_parent_paths, sw_ne_alias_text)
                end
                set sw_ne_alias_path to _sw_normalize(sw_ne_alias_text)
                if sw_ne_path is nothing then
                    set sw_ne_path to sw_ne_alias_path
                else if sw_ne_alias_path is not sw_ne_path then
                    _sw_fail(label + " path aliases disagree")
                end
            end
        end
        set sw_ne_normalized_path to sw_ne_path
        set sw_ne_exists to yes
        if "exists" is in sw_ne_keys then
            set sw_ne_exists to _sw_boolean(collections.field(raw, "exists"), label + " exists")
        end
        set sw_ne_kind to nothing
        for each sw_ne_kind_alias in ["kind", "type"]
            if sw_ne_kind_alias is in sw_ne_keys then
                set sw_ne_kind_alias_value to collections.field(raw, sw_ne_kind_alias)
                if sw_ne_kind_alias_value is nothing then
                    _sw_fail(label + " kind must be text")
                end
                set sw_ne_alias_kind to _sw_normalize_kind(sw_ne_kind_alias_value, label)
                if sw_ne_kind is nothing then
                    set sw_ne_kind to sw_ne_alias_kind
                else if sw_ne_alias_kind is not sw_ne_kind then
                    _sw_fail(label + " kind aliases disagree")
                end
            end
        end
        for each sw_ne_dir_alias in ["directory", "is_directory", "dir"]
            if sw_ne_dir_alias is in sw_ne_keys then
                set sw_ne_alias_kind to "file"
                if _sw_boolean(collections.field(raw, sw_ne_dir_alias), label + " directory") is yes then
                    set sw_ne_alias_kind to "directory"
                end
                if sw_ne_kind is nothing then
                    set sw_ne_kind to sw_ne_alias_kind
                else if sw_ne_alias_kind is not sw_ne_kind then
                    _sw_fail(label + " kind aliases disagree")
                end
            end
        end
        if sw_ne_kind is nothing then
            set sw_ne_kind to "file"
        end
        set sw_ne_owner_uid to nothing
        set sw_ne_owner_gid to nothing
        if "uid" is in sw_ne_keys then
            set sw_ne_owner_uid to _sw_id_value(collections.field(raw, "uid"), label + " uid")
        end
        if "gid" is in sw_ne_keys then
            set sw_ne_owner_gid to _sw_id_value(collections.field(raw, "gid"), label + " gid")
        end
        set sw_ne_executable to nothing
        for each sw_ne_exec_alias in ["executable", "is_executable", "x"]
            if sw_ne_exec_alias is in sw_ne_keys then
                set sw_ne_alias_exec to _sw_boolean(collections.field(raw, sw_ne_exec_alias), label + " executable")
                if sw_ne_executable is nothing then
                    set sw_ne_executable to sw_ne_alias_exec
                else if sw_ne_alias_exec is not sw_ne_executable then
                    _sw_fail(label + " executable aliases disagree")
                end
            end
        end
        set sw_ne_mode_canonical to nothing
        for each sw_ne_mode_alias in ["mode", "permissions"]
            if sw_ne_mode_alias is in sw_ne_keys then
                set sw_ne_mode_value to collections.field(raw, sw_ne_mode_alias)
                set sw_ne_mode_parsed to _sw_mode_value(sw_ne_mode_value, label + " mode")
                if sw_ne_mode_canonical is nothing then
                    set sw_ne_mode_canonical to sw_ne_mode_parsed
                else if sw_ne_mode_parsed is not sw_ne_mode_canonical then
                    _sw_fail(label + " mode aliases disagree (executable metadata)")
                end
                set sw_ne_mode_executable to _sw_mode_executable(sw_ne_mode_parsed, sw_ne_owner_uid, sw_ne_owner_gid, ctx.uid, ctx.gid, ctx.groups)
                if sw_ne_executable is nothing then
                    set sw_ne_executable to sw_ne_mode_executable
                else if sw_ne_mode_executable is not sw_ne_executable then
                    _sw_fail(label + " executable aliases disagree")
                end
            end
        end
        set sw_ne_target to nothing
        set sw_ne_target_sig to nothing
        if sw_ne_kind is "symlink" then
            if _sw_keys_has_any(sw_ne_keys, ["target", "destination", "points_to"]) is no then
                _sw_fail(label + " symlink must contain a target field")
            end
            for each sw_ne_target_alias in ["target", "destination", "points_to"]
                if sw_ne_target_alias is in sw_ne_keys then
                    set sw_ne_target_text to _sw_require_text(collections.field(raw, sw_ne_target_alias), label + " symlink target")
                    if sw_ne_target_text is "" then
                        _sw_fail(label + " symlink target must not be empty")
                    end
                    // Validate target resource limits eagerly while preserving its
                    // literal spelling for trailing-separator and dot-component rules.
                    set sw_ne_target_normalized to _sw_normalize(sw_ne_target_text)
                    set sw_ne_target_trailing to "0"
                    if _sw_has_trailing_separator(sw_ne_target_text) is yes then
                        set sw_ne_target_trailing to "1"
                    end
                    set sw_ne_target_dot to "0"
                    if _sw_has_dot_final_component(sw_ne_target_text) is yes then
                        set sw_ne_target_dot to "1"
                    end
                    set sw_ne_target_shape to sw_ne_target_normalized + SW_NUL + sw_ne_target_trailing + SW_NUL + sw_ne_target_dot
                    if sw_ne_target is nothing then
                        set sw_ne_target to sw_ne_target_text
                        set sw_ne_target_sig to sw_ne_target_shape
                    else if sw_ne_target_shape is not sw_ne_target_sig then
                        _sw_fail(label + " symlink target aliases disagree")
                    end
                end
            end
        end
        if sw_ne_executable is nothing then
            set sw_ne_executable to no
        end
        if sw_ne_exists is no then
            give back {path: sw_ne_normalized_path, kind: sw_ne_kind, exists: no, executable: no, target: sw_ne_target, parent_paths: sw_ne_parent_paths}
        end
        give back {path: sw_ne_normalized_path, kind: sw_ne_kind, exists: yes, executable: sw_ne_executable, target: sw_ne_target, parent_paths: sw_ne_parent_paths}
    end
    to _sw_is_octal_text(value)
        set sw_io_digits to text.trim(value)
        if text.starts_with(lowercase(sw_io_digits), "0o") then
            set sw_io_digits to text.slice(sw_io_digits, 2, length(sw_io_digits) - 2)
        end
        if length(sw_io_digits) is 0 or length(sw_io_digits) > 4 then
            give back no
        end
        for each sw_io_index from 0 to length(sw_io_digits) - 1
            set sw_io_character to text.slice(sw_io_digits, sw_io_index, 1)
            if text.index_of("01234567", sw_io_character) is nothing then
                give back no
            end
        end
        give back yes
    end
    to _sw_normalize_map_entry(key, value, label, ctx)
        set sw_nm_path to _sw_require_text(key, label + " path")
        if sw_nm_path is "" then
            _sw_fail(label + " path must not be empty")
        end
        set sw_nm_parent_paths to _sw_parent_paths_for(sw_nm_path)
        if is_record(value) then
            set sw_nm_keys to _sw_require_record_fields(value, label)
            set sw_nm_normalized_key to _sw_normalize(sw_nm_path)
            for each sw_nm_field in ["path", "name", "filename"]
                if sw_nm_field is in sw_nm_keys then
                    set sw_nm_alias to _sw_require_text(collections.field(value, sw_nm_field), label + " " + sw_nm_field)
                    if sw_nm_alias is "" then
                        _sw_fail(label + " " + sw_nm_field + " must not be empty")
                    end
                    if _sw_has_parent_component(sw_nm_alias) is yes then
                        set sw_nm_parent_paths to push(sw_nm_parent_paths, sw_nm_alias)
                    end
                    if _sw_normalize(sw_nm_alias) is not sw_nm_normalized_key then
                        _sw_fail(label + " path field conflicts with map key")
                    end
                end
            end
            set sw_nm_normalized to _sw_normalize_entry(_sw_record_with_path(value, sw_nm_normalized_key, label), label, ctx)
            give back _sw_record_with_parent_paths(sw_nm_normalized, sw_nm_parent_paths)
        end
        if value is yes or value is no then
            set sw_nm_exists to _sw_boolean(value, label + " exists")
            if sw_nm_exists is no then
                give back _sw_record_with_parent_paths({path: _sw_normalize(sw_nm_path), kind: "file", exists: no, executable: no, target: nothing, parent_paths: []}, sw_nm_parent_paths)
            end
            give back _sw_record_with_parent_paths({path: _sw_normalize(sw_nm_path), kind: "file", exists: yes, executable: yes, target: nothing, parent_paths: []}, sw_nm_parent_paths)
        end
        if is_text(value) then
            if _sw_is_octal_text(value) is yes then
                set sw_nm_text_entry to _sw_normalize_entry({path: sw_nm_path, mode: value}, label, ctx)
                give back _sw_record_with_parent_paths(sw_nm_text_entry, sw_nm_parent_paths)
            end
            set sw_nm_text_entry to _sw_normalize_entry({path: sw_nm_path, kind: value}, label, ctx)
            give back _sw_record_with_parent_paths(sw_nm_text_entry, sw_nm_parent_paths)
        end
        if is_number(value) then
            set sw_nm_num_entry to _sw_normalize_entry({path: sw_nm_path, mode: value}, label, ctx)
            give back _sw_record_with_parent_paths(sw_nm_num_entry, sw_nm_parent_paths)
        end
        _sw_fail(label + " metadata must be a record, yes/no, text kind or octal mode, or numeric mode")
        give back {path: _sw_normalize(sw_nm_path), kind: "file", exists: no, executable: no, target: nothing, parent_paths: sw_nm_parent_paths}
    end
    to _sw_raw_text_cost(raw)
        set sw_rt_result to _sw_raw_value_cost(raw, SW_MAX_AGGREGATE_CHARS, 0, SW_MAX_RAW_VALUE_NODES)
        give back sw_rt_result.cost
    end
    to _sw_raw_value_cost(raw, remaining, depth, steps)
        if remaining < 0 or steps <= 0 then
            give back {cost: SW_MAX_AGGREGATE_CHARS + 1, nodes: 0}
        end
        set sw_rcv_steps to steps
        set sw_rcv_cost to 0
        // Iterative traversal avoids recursive local-variable clobbering and
        // keeps the raw-value accounting exact for arbitrarily nested values.
        set sw_rcv_work to collections.deque([])
        set sw_rcv_work to collections.push_right(sw_rcv_work, {value: raw, level: depth})
        while length(sw_rcv_work) > 0
            set sw_rcv_popped to collections.pop_right(sw_rcv_work)
            set sw_rcv_work to sw_rcv_popped.deque
            if sw_rcv_steps <= 0 then
                give back {cost: SW_MAX_AGGREGATE_CHARS + 1, nodes: 0}
            end
            set sw_rcv_steps to sw_rcv_steps - 1
            set sw_rcv_node to sw_rcv_popped.value
            set sw_rcv_level to sw_rcv_node.level
            set sw_rcv_value to sw_rcv_node.value
            if is_text(sw_rcv_value) then
                set sw_rcv_cost to sw_rcv_cost + _sw_byte_length(sw_rcv_value)
            else if sw_rcv_level > SW_MAX_RAW_VALUE_DEPTH then
                // Fail closed rather than silently undercounting arbitrarily deep values.
                give back {cost: remaining + 1, nodes: 0}
            else if is_list(sw_rcv_value) then
                set sw_rcv_cost to sw_rcv_cost + 1
                if length(sw_rcv_value) > sw_rcv_steps - length(sw_rcv_work) then
                    give back {cost: SW_MAX_AGGREGATE_CHARS + 1, nodes: 0}
                end
                for each sw_rcv_item in sw_rcv_value
                    set sw_rcv_work to collections.push_right(sw_rcv_work, {value: sw_rcv_item, level: sw_rcv_level + 1})
                end
            else if is_record(sw_rcv_value) then
                set sw_rcv_keys to keys(sw_rcv_value)
                if length(sw_rcv_keys) > SW_MAX_RECORD_FIELDS * SW_MAX_RECORD_FIELDS then
                    // Fail closed well beyond every aggregate budget instead of
                    // iterating/copying an oversized record.
                    give back {cost: SW_MAX_AGGREGATE_CHARS + 1, nodes: 0}
                end
                if length(sw_rcv_keys) > sw_rcv_steps - length(sw_rcv_work) then
                    give back {cost: SW_MAX_AGGREGATE_CHARS + 1, nodes: 0}
                end
                set sw_rcv_cost to sw_rcv_cost + 1 + length(sw_rcv_keys)
                for each sw_rcv_name in sw_rcv_keys
                    if is_text(sw_rcv_name) then
                        set sw_rcv_cost to sw_rcv_cost + _sw_byte_length(sw_rcv_name)
                    end
                    set sw_rcv_work to collections.push_right(sw_rcv_work, {value: collections.field(sw_rcv_value, sw_rcv_name), level: sw_rcv_level + 1})
                end
            else
                set sw_rcv_cost to sw_rcv_cost + 1
            end
            if sw_rcv_cost > remaining then
                give back {cost: remaining + 1, nodes: 0}
            end
        end
        give back {cost: sw_rcv_cost, nodes: sw_rcv_steps}
    end
    to _sw_ctx_from(filesystem, base, record_keys)
        set sw_cx_uid to base.uid
        set sw_cx_gid to base.gid
        set sw_cx_groups to base.groups
        if is_record(filesystem) then
            set sw_cx_keys to record_keys
            if sw_cx_keys is nothing then
                set sw_cx_keys to keys(filesystem)
            end
            set sw_cx_is_wrapper to no
            if "entries" is in sw_cx_keys then
                if is_list(collections.field(filesystem, "entries")) then
                    set sw_cx_is_wrapper to yes
                end
            end
            if sw_cx_is_wrapper is yes then
                if "uid" is in sw_cx_keys then
                    set sw_cx_uid to _sw_id_value(collections.field(filesystem, "uid"), "filesystem uid")
                end
                if "gid" is in sw_cx_keys then
                    set sw_cx_gid to _sw_id_value(collections.field(filesystem, "gid"), "filesystem gid")
                end
                if "groups" is in sw_cx_keys then
                    set sw_cx_groups_raw to collections.field(filesystem, "groups")
                    if not is_list(sw_cx_groups_raw) then
                        _sw_fail("filesystem groups must be a list of whole numbers")
                    end
                    if length(sw_cx_groups_raw) > SW_MAX_SNAPSHOT_ENTRIES then
                        _sw_fail("filesystem groups has too many entries")
                    end
                    set sw_cx_groups to []
                    for each sw_cx_group in sw_cx_groups_raw
                        set sw_cx_groups to push(sw_cx_groups, _sw_id_value(sw_cx_group, "filesystem group"))
                    end
                end
            end
        end
        give back {uid: sw_cx_uid, gid: sw_cx_gid, groups: sw_cx_groups}
    end
    to _sw_snapshot_build(raw_entries, budget)
        set sw_sb_index to collections.defaultdict(nothing)
        set sw_sb_negative to collections.defaultdict(no)
        set sw_sb_children to collections.defaultdict(nothing)
        set sw_sb_entries to collections.defaultdict(nothing)
        set sw_sb_validation to []
        set sw_sb_next to 2
        for each sw_sb_entry in raw_entries
            if length(sw_sb_entry.parent_paths) > 0 then
                set sw_sb_validation to push(sw_sb_validation, {path: sw_sb_entry.path, parent_paths: sw_sb_entry.parent_paths})
            end
            if sw_sb_entry.exists is no then
                if collections.get(sw_sb_index, sw_sb_entry.path).value is not nothing then
                    _sw_fail("duplicate normalized snapshot path '" + sw_sb_entry.path + "'")
                end
                if collections.get(sw_sb_negative, sw_sb_entry.path).value is yes then
                    _sw_fail("duplicate normalized snapshot path '" + sw_sb_entry.path + "'")
                end
                set sw_sb_negative to collections.put(sw_sb_negative, sw_sb_entry.path, yes)
            else
                if collections.get(sw_sb_index, sw_sb_entry.path).value is not nothing or collections.get(sw_sb_negative, sw_sb_entry.path).value is yes then
                    _sw_fail("duplicate normalized snapshot path '" + sw_sb_entry.path + "'")
                end
                set sw_sb_index to collections.put(sw_sb_index, sw_sb_entry.path, sw_sb_entry)
                set sw_sb_absolute to no
                if _sw_char_at(sw_sb_entry.path, 0, length(sw_sb_entry.path)) is SW_SLASH then
                    set sw_sb_absolute to yes
                end
                set sw_sb_node to 1
                if sw_sb_absolute then
                    set sw_sb_node to 0
                end
                for each sw_sb_segment in text.split(sw_sb_entry.path, SW_SLASH)
                    if sw_sb_segment is not "" and sw_sb_segment is not "." then
                        set sw_sb_key to to_text(sw_sb_node) + SW_NUL + sw_sb_segment
                        set sw_sb_child to collections.get(sw_sb_children, sw_sb_key).value
                        if sw_sb_child is nothing then
                            set sw_sb_child to sw_sb_next
                            set sw_sb_next to sw_sb_next + 1
                            set sw_sb_children to collections.put(sw_sb_children, sw_sb_key, sw_sb_child)
                        end
                        set sw_sb_node to sw_sb_child
                    end
                end
                set sw_sb_entries to collections.put(sw_sb_entries, to_text(sw_sb_node), sw_sb_entry)
            end
        end
        set sw_sb_snapshot to {entries: raw_entries, index: sw_sb_index, tree_children: sw_sb_children, tree_entries: sw_sb_entries, negative: sw_sb_negative}
        for each sw_sb_check in sw_sb_validation
            for each sw_sb_raw_path in sw_sb_check.parent_paths
                if _sw_path_crosses_symlink_parent(sw_sb_snapshot, sw_sb_raw_path) is yes then
                    _sw_fail("snapshot path must not traverse a symbolic link with a parent component")
                end
            end
        end
        give back {snapshot: sw_sb_snapshot, work: 0}
    end
    to _sw_path_crosses_symlink_parent(snapshot, raw_path)
        set sw_pc_absolute to no
        if _sw_char_at(raw_path, 0, length(raw_path)) is SW_SLASH then
            set sw_pc_absolute to yes
        end
        set sw_pc_path to "."
        set sw_pc_saw_symlink to no
        if sw_pc_absolute then
            set sw_pc_path to SW_SLASH
            set sw_pc_root_entry to collections.get(snapshot.index, SW_SLASH).value
            if sw_pc_root_entry is not nothing then
                if sw_pc_root_entry.kind is "symlink" then
                    // A symlinked root is already canonicalized by lookups;
                    // parent traversal beneath it is still symlink-crossing.
                    set sw_pc_saw_symlink to yes
                end
            end
        else
            set sw_pc_root_entry to collections.get(snapshot.index, ".").value
            if sw_pc_root_entry is not nothing then
                if sw_pc_root_entry.kind is "symlink" then
                    set sw_pc_saw_symlink to yes
                end
            end
        end
        for each sw_pc_segment in text.split(raw_path, SW_SLASH)
            if sw_pc_segment is "" or sw_pc_segment is "." then
                // Ignore empty and current-directory components.
            else if sw_pc_segment is ".." then
                if sw_pc_saw_symlink then
                    give back yes
                end
                if sw_pc_absolute then
                    if sw_pc_path is not SW_SLASH then
                        set sw_pc_last_slash to text.last_index_of(sw_pc_path, SW_SLASH)
                        if sw_pc_last_slash is 0 then
                            set sw_pc_path to SW_SLASH
                        else
                            set sw_pc_path to text.slice(sw_pc_path, 0, sw_pc_last_slash)
                        end
                    end
                else if sw_pc_path is "." or sw_pc_path is "" then
                    set sw_pc_path to ".."
                else if sw_pc_path is ".." then
                    set sw_pc_path to "../.."
                else
                    set sw_pc_last_slash to text.last_index_of(sw_pc_path, SW_SLASH)
                    if sw_pc_last_slash is nothing then
                        set sw_pc_path to "."
                    else
                        set sw_pc_path to text.slice(sw_pc_path, 0, sw_pc_last_slash)
                    end
                end
            else
                if sw_pc_saw_symlink is no then
                    if sw_pc_path is SW_SLASH then
                        set sw_pc_path to SW_SLASH + sw_pc_segment
                    else if sw_pc_path is "." then
                        set sw_pc_path to sw_pc_segment
                    else
                        set sw_pc_path to sw_pc_path + SW_SLASH + sw_pc_segment
                    end
                    set sw_pc_entry to collections.get(snapshot.index, sw_pc_path).value
                    if sw_pc_entry is not nothing then
                        if sw_pc_entry.kind is "symlink" then
                            set sw_pc_saw_symlink to yes
                        end
                    end
                end
            end
        end
        give back no
    end
    to _sw_snapshot_entries_budget(filesystem, max_chars)
        set sw_se_default to {uid: nothing, gid: nothing, groups: []}
        return _sw_snapshot_entries_ctx(filesystem, sw_se_default, max_chars)
    end
    to _sw_snapshot_entries_ctx(filesystem, base_ctx, max_chars)
        set sw_se_keys to nothing
        if is_record(filesystem) then
            set sw_se_keys to keys(filesystem)
            if "entries" is in sw_se_keys then
                if is_list(collections.field(filesystem, "entries")) then
                    if length(sw_se_keys) > SW_MAX_RECORD_FIELDS then
                        _sw_fail("filesystem wrapper record must have at most " + to_text(SW_MAX_RECORD_FIELDS) + " fields")
                    end
                end
            end
        end
        set sw_se_ctx to _sw_ctx_from(filesystem, base_ctx, sw_se_keys)
        if is_list(filesystem) then
            if length(filesystem) > SW_MAX_SNAPSHOT_ENTRIES then
                _sw_fail("filesystem snapshot must have at most " + to_text(SW_MAX_SNAPSHOT_ENTRIES) + " entries")
            end
            set sw_se_result to []
            set sw_se_index to 0
            set sw_se_chars to 0
            for each sw_se_raw in filesystem
                set sw_se_raw_cost to _sw_raw_value_cost(sw_se_raw, max_chars - sw_se_chars, 0, SW_MAX_RAW_VALUE_NODES)
                if sw_se_raw_cost.cost > max_chars - sw_se_chars then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                set sw_se_chars to sw_se_chars + sw_se_raw_cost.cost
                set sw_se_entry to _sw_normalize_entry(sw_se_raw, "filesystem entry " + to_text(sw_se_index), sw_se_ctx)
                set sw_se_result to push(sw_se_result, sw_se_entry)
                set sw_se_index to sw_se_index + 1
            end
            set sw_se_built to _sw_snapshot_build(sw_se_result, max_chars - sw_se_chars)
            give back {snapshot: sw_se_built.snapshot, chars: sw_se_chars + sw_se_built.work}
        end
        if is_record(filesystem) then
            if "entries" is in sw_se_keys then
                set sw_se_inner to collections.field(filesystem, "entries")
                if is_list(sw_se_inner) then
                    set sw_se_wrapper_chars to 0
                    for each sw_se_wkey in sw_se_keys
                        if is_text(sw_se_wkey) then
                            set sw_se_wrapper_chars to sw_se_wrapper_chars + _sw_byte_length(sw_se_wkey)
                            if sw_se_wrapper_chars > max_chars then
                                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                            end
                        end
                        if sw_se_wkey is not "entries" then
                            set sw_se_wvalue to collections.field(filesystem, sw_se_wkey)
                            set sw_se_wcost to _sw_raw_value_cost(sw_se_wvalue, max_chars - sw_se_wrapper_chars, 0, SW_MAX_RAW_VALUE_NODES)
                            if sw_se_wcost.cost > max_chars - sw_se_wrapper_chars then
                                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                            end
                            set sw_se_wrapper_chars to sw_se_wrapper_chars + sw_se_wcost.cost
                        end
                    end
                    set sw_se_inner_result to _sw_snapshot_entries_ctx(sw_se_inner, sw_se_ctx, max_chars - sw_se_wrapper_chars)
                    give back {snapshot: sw_se_inner_result.snapshot, chars: sw_se_wrapper_chars + sw_se_inner_result.chars}
                end
            end
            if _sw_keys_has_any(sw_se_keys, ["path", "name", "filename"]) then
                set sw_se_single_result to _sw_raw_value_cost(filesystem, max_chars, 0, SW_MAX_RAW_VALUE_NODES)
                set sw_se_single_cost to sw_se_single_result.cost
                if sw_se_single_cost > max_chars then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                set sw_se_single to _sw_normalize_entry(filesystem, "filesystem entry", sw_se_ctx)
                set sw_se_built to _sw_snapshot_build([sw_se_single], max_chars - sw_se_single_cost)
                give back {snapshot: sw_se_built.snapshot, chars: sw_se_single_cost + sw_se_built.work}
            end
            if length(sw_se_keys) > SW_MAX_SNAPSHOT_ENTRIES then
                _sw_fail("filesystem snapshot must have at most " + to_text(SW_MAX_SNAPSHOT_ENTRIES) + " entries")
            end
            set sw_se_map_result to []
            set sw_se_map_chars to 0
            set sw_se_map_index to 0
            for each sw_se_key in sw_se_keys
                if is_text(sw_se_key) then
                    set sw_se_map_chars to sw_se_map_chars + _sw_byte_length(sw_se_key)
                    if sw_se_map_chars > max_chars then
                        _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                    end
                end
                set sw_se_map_value to collections.field(filesystem, sw_se_key)
                set sw_se_map_cost to _sw_raw_value_cost(sw_se_map_value, max_chars - sw_se_map_chars, 0, SW_MAX_RAW_VALUE_NODES)
                if sw_se_map_cost.cost > max_chars - sw_se_map_chars then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                set sw_se_map_chars to sw_se_map_chars + sw_se_map_cost.cost
                set sw_se_map_entry to _sw_normalize_map_entry(sw_se_key, sw_se_map_value, "filesystem entry " + to_text(sw_se_map_index), sw_se_ctx)
                set sw_se_map_result to push(sw_se_map_result, sw_se_map_entry)
                set sw_se_map_index to sw_se_map_index + 1
            end
            set sw_se_built to _sw_snapshot_build(sw_se_map_result, max_chars - sw_se_map_chars)
            give back {snapshot: sw_se_built.snapshot, chars: sw_se_map_chars + sw_se_built.work}
        end
        _sw_fail("filesystem must be a list or a record")
        set sw_se_empty_built to _sw_snapshot_build([], 0)
        give back {snapshot: sw_se_empty_built.snapshot, chars: 0}
    end
    to _sw_snapshot_entries(filesystem)
        give back _sw_snapshot_entries_budget(filesystem, SW_MAX_AGGREGATE_CHARS).snapshot
    end
    // ---------------------------------------------------------------------
    // Snapshot lookup and executable checks
    // ---------------------------------------------------------------------
    to _sw_lookup(snapshot, path)
        // Snapshot paths and internal candidate paths are already normalized.
        set sw_l_entry to collections.get(snapshot.index, path).value
        if sw_l_entry is nothing then
            give back nothing
        end
        if sw_l_entry.exists is yes then
            give back sw_l_entry
        end
        give back nothing
    end
    to _sw_lookup_with_fallback(entries, primary, fallback)
        set sw_lf_entry to _sw_lookup(entries, primary)
        if sw_lf_entry is nothing then
            set sw_lf_entry to _sw_lookup(entries, fallback)
        end
        give back sw_lf_entry
    end
    to _sw_directory_ok(entries, path)
        // The current working directory is the implicit relative-path anchor
        // unless the snapshot explicitly records it; explicit metadata wins.
        if path is "." then
            set sw_do_dot to _sw_lookup(entries, ".")
            if sw_do_dot is nothing then
                if collections.get(entries.negative, ".").value is yes then
                    give back no
                end
                give back yes
            end
            if sw_do_dot.kind is not "directory" then
                give back no
            end
            if sw_do_dot.executable is yes then
                give back yes
            end
            give back no
        end
        set sw_do_entry to _sw_lookup(entries, path)
        if sw_do_entry is nothing then
            give back no
        end
        if sw_do_entry.kind is not "directory" then
            give back no
        end
        if sw_do_entry.executable is yes then
            give back yes
        end
        give back no
    end
    to _sw_parts_path(parts, absolute)
        set sw_pp_work to parts
        set sw_pp_ordered to []
        while length(sw_pp_work) > 0
            set sw_pp_popped to collections.pop_left(sw_pp_work)
            set sw_pp_work to sw_pp_popped.deque
            set sw_pp_ordered to push(sw_pp_ordered, sw_pp_popped.value)
        end
        if length(sw_pp_ordered) is 0 then
            if absolute then
                give back SW_SLASH
            end
            give back "."
        end
        set sw_pp_joined to text.join(sw_pp_ordered, SW_SLASH)
        if absolute then
            give back SW_SLASH + sw_pp_joined
        end
        give back sw_pp_joined
    end
    to _sw_tree_child(entries, node, segment)
        if node < 0 then
            give back -1
        end
        set sw_tc_child to collections.get(entries.tree_children, to_text(node) + SW_NUL + segment).value
        if sw_tc_child is nothing then
            give back -1
        end
        give back sw_tc_child
    end
    to _sw_tree_lookup(entries, node)
        if node < 0 then
            give back nothing
        end
        set sw_tl_entry to collections.get(entries.tree_entries, to_text(node)).value
        if sw_tl_entry is nothing then
            give back nothing
        end
        if sw_tl_entry.exists is yes then
            give back sw_tl_entry
        end
        give back nothing
    end
    to _sw_resolve_path(entries, path, depth, budget)
        if depth > SW_MAX_SYMLINK_DEPTH then
            give back {path: nothing, depth: depth, work: 0}
        end
        if _sw_byte_length(path) > SW_MAX_PATH_LENGTH then
            give back {path: nothing, depth: depth, work: 0}
        end
        set sw_rp_work to _sw_byte_length(path) + 1
        if sw_rp_work > budget then
            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
        end
        set sw_rp_absolute to no
        if _sw_char_at(path, 0, length(path)) is SW_SLASH then
            set sw_rp_absolute to yes
        end
        set sw_rp_components to collections.deque([])
        set sw_rp_nodes to collections.deque([])
        set sw_rp_current_node to 1
        if sw_rp_absolute then
            set sw_rp_current_node to 0
        else
            // Fail closed: every relative traversal is anchored at the
            // current directory, so explicit non-searchable "." metadata
            // (or exists: no) must deny nested paths and relative PATH entries.
            if _sw_directory_ok(entries, ".") is no then
                give back {path: nothing, depth: depth, work: sw_rp_work}
            end
        end
        set sw_rp_index to 0
        set sw_rp_total to length(path)
        set sw_rp_segments to 0
        set sw_rp_root_checked to no
        while sw_rp_index < sw_rp_total
            while sw_rp_index < sw_rp_total and _sw_char_at(path, sw_rp_index, sw_rp_total) is SW_SLASH
                set sw_rp_index to sw_rp_index + 1
            end
            if sw_rp_index >= sw_rp_total then
                break
            end
            if sw_rp_absolute is yes and sw_rp_root_checked is no then
                // Fail closed: absolute paths require an explicit searchable
                // root directory entry, not merely absence of a locked one.
                if _sw_directory_ok(entries, SW_SLASH) is no then
                    give back {path: nothing, depth: depth, work: sw_rp_work}
                end
                set sw_rp_root_checked to yes
            end
            set sw_rp_segments to sw_rp_segments + 1
            if sw_rp_segments > SW_MAX_PATH_COMPONENTS then
                give back {path: nothing, depth: depth, work: sw_rp_work}
            end
            set sw_rp_start to sw_rp_index
            while sw_rp_index < sw_rp_total and _sw_char_at(path, sw_rp_index, sw_rp_total) is not SW_SLASH
                set sw_rp_index to sw_rp_index + 1
            end
            set sw_rp_segment to text.slice(path, sw_rp_start, sw_rp_index - sw_rp_start)
            if sw_rp_segment is "." then
                set sw_rp_segment to ""
            else if sw_rp_segment is ".." then
                if length(sw_rp_components) > 0 then
                    set sw_rp_popped to collections.pop_right(sw_rp_components)
                    set sw_rp_components to sw_rp_popped.deque
                    if sw_rp_popped.value is not ".." then
                        set sw_rp_nodepop to collections.pop_right(sw_rp_nodes)
                        set sw_rp_nodes to sw_rp_nodepop.deque
                        set sw_rp_current_node to sw_rp_nodepop.value
                    else
                        set sw_rp_components to collections.push_right(sw_rp_components, sw_rp_popped.value)
                        if sw_rp_absolute is no then
                            if length(sw_rp_components) >= SW_MAX_PATH_COMPONENTS then
                                give back {path: nothing, depth: depth, work: sw_rp_work}
                            end
                            set sw_rp_components to collections.push_right(sw_rp_components, "..")
                            set sw_rp_nodes to collections.push_right(sw_rp_nodes, sw_rp_current_node)
                            set sw_rp_current_node to _sw_tree_child(entries, sw_rp_current_node, "..")
                        end
                    end
                else if sw_rp_absolute is no then
                    if length(sw_rp_components) >= SW_MAX_PATH_COMPONENTS then
                        give back {path: nothing, depth: depth, work: sw_rp_work}
                    end
                    set sw_rp_components to collections.push_right(sw_rp_components, "..")
                    set sw_rp_nodes to collections.push_right(sw_rp_nodes, sw_rp_current_node)
                    set sw_rp_current_node to _sw_tree_child(entries, sw_rp_current_node, "..")
                end
                set sw_rp_segment to ""
            end
            if sw_rp_segment is not "" then
                set sw_rp_child_node to _sw_tree_child(entries, sw_rp_current_node, sw_rp_segment)
                set sw_rp_entry to _sw_tree_lookup(entries, sw_rp_child_node)
                if sw_rp_entry is not nothing then
                    if sw_rp_entry.kind is "symlink" then
                        if sw_rp_entry.target is nothing then
                            give back {path: nothing, depth: depth, work: sw_rp_work}
                        end
                        set sw_rp_prefix to _sw_parts_path(sw_rp_components, sw_rp_absolute)
                        set sw_rp_target to sw_rp_entry.target
                        set sw_rp_next to sw_rp_target
                        if _sw_char_at(sw_rp_target, 0, length(sw_rp_target)) is not SW_SLASH then
                            if sw_rp_prefix is "." then
                                set sw_rp_next to sw_rp_target
                            else if sw_rp_prefix is SW_SLASH then
                                set sw_rp_next to SW_SLASH + sw_rp_target
                            else
                                set sw_rp_next to sw_rp_prefix + SW_SLASH + sw_rp_target
                            end
                        end
                        set sw_rp_remaining to text.slice(path, sw_rp_index, sw_rp_total - sw_rp_index)
                        if sw_rp_remaining is not "" then
                            set sw_rp_next to sw_rp_next + sw_rp_remaining
                        end
                        set sw_rp_hop_work to sw_rp_work + _sw_byte_length(sw_rp_target) + SW_SYMLINK_HOP_COST
                        if sw_rp_hop_work > budget then
                            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                        end
                        if _sw_byte_length(sw_rp_next) > SW_MAX_PATH_LENGTH then
                            give back {path: nothing, depth: depth, work: sw_rp_hop_work}
                        end
                        set sw_rp_recursive to _sw_resolve_path(entries, sw_rp_next, depth + 1, budget - sw_rp_hop_work)
                        give back {path: sw_rp_recursive.path, depth: sw_rp_recursive.depth, work: sw_rp_hop_work + sw_rp_recursive.work}
                    end
                    if sw_rp_entry.kind is not "directory" then
                        if _sw_has_more_path(path, sw_rp_index, sw_rp_total) is yes then
                            give back {path: nothing, depth: depth, work: sw_rp_work}
                        end
                    else if sw_rp_entry.executable is not yes then
                        if _sw_has_more_path(path, sw_rp_index, sw_rp_total) is yes then
                            give back {path: nothing, depth: depth, work: sw_rp_work}
                        end
                    end
                else if _sw_has_more_path(path, sw_rp_index, sw_rp_total) is yes then
                    // Fail closed: every traversed intermediate ancestor must
                    // exist in the snapshot as a searchable directory.
                    give back {path: nothing, depth: depth, work: sw_rp_work}
                end
                if length(sw_rp_components) >= SW_MAX_PATH_COMPONENTS then
                    give back {path: nothing, depth: depth, work: sw_rp_work}
                end
                set sw_rp_components to collections.push_right(sw_rp_components, sw_rp_segment)
                set sw_rp_nodes to collections.push_right(sw_rp_nodes, sw_rp_current_node)
                set sw_rp_current_node to sw_rp_child_node
            end
        end
        give back {path: _sw_parts_path(sw_rp_components, sw_rp_absolute), depth: depth, work: sw_rp_work}
    end
    to _sw_resolve_prefix(entries, path, depth, budget)
        set sw_ry_raw to path
        if sw_ry_raw is "" then
            set sw_ry_raw to "."
        end
        if sw_ry_raw is SW_SLASH or sw_ry_raw is "." then
            give back _sw_resolve_path(entries, sw_ry_raw, depth, budget)
        end
        set sw_ry_slash to text.last_index_of(sw_ry_raw, SW_SLASH)
        if sw_ry_slash is nothing then
            set sw_ry_directory to "."
            set sw_ry_name to sw_ry_raw
        else if sw_ry_slash is 0 then
            set sw_ry_directory to SW_SLASH
            set sw_ry_name to text.slice(sw_ry_raw, 1, length(sw_ry_raw) - 1)
        else
            set sw_ry_directory to text.slice(sw_ry_raw, 0, sw_ry_slash)
            set sw_ry_name to text.slice(sw_ry_raw, sw_ry_slash + 1, length(sw_ry_raw) - sw_ry_slash - 1)
        end
        if sw_ry_name is "" or sw_ry_name is "." or sw_ry_name is ".." then
            give back _sw_resolve_path(entries, sw_ry_raw, depth, budget)
        end
        set sw_ry_resolved_directory to _sw_resolve_path(entries, sw_ry_directory, depth, budget)
        if sw_ry_resolved_directory.path is nothing then
            give back {path: nothing, depth: sw_ry_resolved_directory.depth, work: sw_ry_resolved_directory.work}
        end
        if _sw_directory_ok(entries, sw_ry_resolved_directory.path) is no then
            give back {path: nothing, depth: sw_ry_resolved_directory.depth, work: sw_ry_resolved_directory.work}
        end
        set sw_ry_candidate to _sw_append(sw_ry_resolved_directory.path, sw_ry_name)
        set sw_ry_work to sw_ry_resolved_directory.work + _sw_byte_length(sw_ry_candidate) + SW_SYMLINK_HOP_COST
        if sw_ry_work > budget then
            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
        end
        if _sw_byte_length(sw_ry_candidate) > SW_MAX_PATH_LENGTH then
            give back {path: nothing, depth: sw_ry_resolved_directory.depth, work: sw_ry_work}
        end
        give back {path: sw_ry_candidate, depth: sw_ry_resolved_directory.depth, work: sw_ry_work}
    end
    to _sw_display_path(entries, normalized_candidate, resolved_path, budget)
        set sw_dp_result to _sw_resolve_prefix(entries, normalized_candidate, 0, budget)
        if sw_dp_result.path is resolved_path then
            give back {path: normalized_candidate, work: sw_dp_result.work}
        end
        give back {path: resolved_path, work: sw_dp_result.work}
    end
    to _sw_lookup_canonical(entries, resolved_path, display_candidate, budget)
        set sw_lc_entry to _sw_lookup(entries, resolved_path)
        if sw_lc_entry is not nothing then
            give back {entry: sw_lc_entry, work: 0}
        end
        if display_candidate is nothing or display_candidate is resolved_path then
            give back {entry: nothing, work: 0}
        end
        set sw_lc_alt to _sw_resolve_prefix(entries, display_candidate, 0, budget)
        // Canonical entries win. An entry stored only under a pre-symlink
        // alias is contradictory and must never grant execution; fail closed.
        give back {entry: nothing, work: sw_lc_alt.work}
    end
    to _sw_resolve_link(entries, link_path, target, depth, budget)
        if _sw_char_at(target, 0, length(target)) is SW_SLASH then
            if _sw_byte_length(target) + 1 > budget then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            give back {path: target, depth: depth, work: _sw_byte_length(target) + 1}
        end
        set sw_rl_directory to _sw_dirname(link_path)
        set sw_rl_resolved_directory to _sw_resolve_path(entries, sw_rl_directory, depth, budget)
        if sw_rl_resolved_directory.path is nothing then
            give back {path: nothing, depth: sw_rl_resolved_directory.depth, work: sw_rl_resolved_directory.work}
        end
        if _sw_directory_ok(entries, sw_rl_resolved_directory.path) is no then
            give back {path: nothing, depth: sw_rl_resolved_directory.depth, work: sw_rl_resolved_directory.work}
        end
        set sw_rl_work to sw_rl_resolved_directory.work + _sw_byte_length(target) + SW_SYMLINK_HOP_COST
        if sw_rl_work > budget then
            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
        end
        if sw_rl_resolved_directory.path is "." then
            if _sw_byte_length(target) > SW_MAX_PATH_LENGTH then
                give back {path: nothing, depth: sw_rl_resolved_directory.depth, work: sw_rl_work}
            end
            give back {path: target, depth: sw_rl_resolved_directory.depth, work: sw_rl_work}
        end
        if sw_rl_resolved_directory.path is SW_SLASH then
            set sw_rl_next to SW_SLASH + target
            if _sw_byte_length(sw_rl_next) > SW_MAX_PATH_LENGTH then
                give back {path: nothing, depth: sw_rl_resolved_directory.depth, work: sw_rl_work}
            end
            give back {path: sw_rl_next, depth: sw_rl_resolved_directory.depth, work: sw_rl_work}
        end
        set sw_rl_next to sw_rl_resolved_directory.path + SW_SLASH + target
        if _sw_byte_length(sw_rl_next) > SW_MAX_PATH_LENGTH then
            give back {path: nothing, depth: sw_rl_resolved_directory.depth, work: sw_rl_work}
        end
        give back {path: sw_rl_next, depth: sw_rl_resolved_directory.depth, work: sw_rl_work}
    end
    to _sw_target_spelling(link_path, target)
        if _sw_char_at(target, 0, length(target)) is SW_SLASH then
            return _sw_try_normalize(target).path
        end
        set sw_ts_joined to _sw_join(_sw_dirname(link_path), target)
        if sw_ts_joined.ok is no then
            give back nothing
        end
        give back sw_ts_joined.path
    end
    to _sw_entry_is_executable(entry, entries, depth, budget)
        if budget < 1 then
            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
        end
        if depth > SW_MAX_SYMLINK_DEPTH then
            give back {executable: no, work: 0}
        end
        if entry.kind is "symlink" then
            if entry.target is nothing then
                give back {executable: no, work: 0}
            end
            if _sw_has_trailing_separator(entry.target) is yes or _sw_has_dot_final_component(entry.target) is yes then
                give back {executable: no, work: 0}
            end
            if budget < SW_SYMLINK_HOP_COST then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            set sw_ee_link to _sw_resolve_link(entries, entry.path, entry.target, depth, budget - SW_SYMLINK_HOP_COST)
            set sw_ee_work to sw_ee_link.work + SW_SYMLINK_HOP_COST
            if sw_ee_work > budget then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            if sw_ee_link.path is nothing then
                give back {executable: no, work: sw_ee_work}
            end
            set sw_ee_target to _sw_resolve_prefix(entries, sw_ee_link.path, sw_ee_link.depth + 1, budget - sw_ee_work)
            set sw_ee_work to sw_ee_work + sw_ee_target.work
            if sw_ee_work > budget then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            if sw_ee_target.path is nothing then
                give back {executable: no, work: sw_ee_work}
            end
            set sw_ee_lookup to _sw_lookup_canonical(entries, sw_ee_target.path, _sw_target_spelling(entry.path, entry.target), budget - sw_ee_work)
            set sw_ee_work to sw_ee_work + sw_ee_lookup.work
            if sw_ee_work > budget then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            set sw_ee_target_entry to sw_ee_lookup.entry
            if sw_ee_target_entry is nothing then
                give back {executable: no, work: sw_ee_work}
            end
            if sw_ee_target_entry.path is entry.path then
                give back {executable: no, work: sw_ee_work}
            end
            set sw_ee_next to _sw_entry_is_executable(sw_ee_target_entry, entries, sw_ee_target.depth, budget - sw_ee_work)
            if sw_ee_next.executable is yes then
                give back {executable: yes, work: sw_ee_work + sw_ee_next.work}
            end
            give back {executable: no, work: sw_ee_work + sw_ee_next.work}
        end
        if entry.kind is not "file" then
            give back {executable: no, work: 1}
        end
        if entry.executable is yes then
            give back {executable: yes, work: 1}
        end
        give back {executable: no, work: 1}
    end
    // ---------------------------------------------------------------------
    // Public API
    // ---------------------------------------------------------------------
    to find_in_path(command, path_value, filesystem)
        set sw_fip_name to _sw_require_text(command, "command")
        if sw_fip_name is "" then
            give back nothing
        end
        set sw_fip_snapshot_result to _sw_snapshot_entries_budget(filesystem, SW_MAX_AGGREGATE_CHARS)
        set sw_fip_entries to sw_fip_snapshot_result.snapshot
        set sw_fip_remaining to SW_MAX_AGGREGATE_CHARS - sw_fip_snapshot_result.chars
        if _sw_has_trailing_separator(sw_fip_name) is yes or _sw_has_dot_final_component(sw_fip_name) is yes then
            give back nothing
        end
        if _sw_contains_slash(sw_fip_name) is yes then
            set sw_fip_direct to _sw_normalize(sw_fip_name)
            set sw_fip_direct_result to _sw_resolve_prefix(sw_fip_entries, sw_fip_name, 0, sw_fip_remaining)
            if sw_fip_direct_result.work > sw_fip_remaining then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            set sw_fip_remaining to sw_fip_remaining - sw_fip_direct_result.work
            if sw_fip_direct_result.path is nothing then
                give back nothing
            end
            set sw_fip_direct_lookup to _sw_lookup_canonical(sw_fip_entries, sw_fip_direct_result.path, sw_fip_direct, sw_fip_remaining)
            if sw_fip_direct_lookup.work > sw_fip_remaining then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            set sw_fip_remaining to sw_fip_remaining - sw_fip_direct_lookup.work
            set sw_fip_direct_entry to sw_fip_direct_lookup.entry
            if sw_fip_direct_entry is nothing then
                give back nothing
            end
            set sw_fip_direct_exec to _sw_entry_is_executable(sw_fip_direct_entry, sw_fip_entries, sw_fip_direct_result.depth, sw_fip_remaining)
            if sw_fip_direct_exec.work > sw_fip_remaining then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            set sw_fip_remaining to sw_fip_remaining - sw_fip_direct_exec.work
            if sw_fip_direct_exec.executable is yes then
                set sw_fip_direct_display to _sw_display_path(sw_fip_entries, sw_fip_direct, sw_fip_direct_result.path, sw_fip_remaining)
                if sw_fip_direct_display.work > sw_fip_remaining then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                give back sw_fip_direct_display.path
            end
            give back nothing
        end
        set sw_fip_path_result to _sw_path_entries_budget(path_value, sw_fip_remaining)
        set sw_fip_remaining to sw_fip_remaining - sw_fip_path_result.chars
        set sw_fip_directories to sw_fip_path_result.entries
        set sw_fip_seen to collections.defaultdict(no)
        set sw_fip_raw_seen to collections.defaultdict(no)
        set sw_fip_command_cost to _sw_byte_length(sw_fip_name)
        for each sw_fip_directory in sw_fip_directories
            if collections.get(sw_fip_raw_seen, sw_fip_directory).value is no then
                set sw_fip_raw_seen to collections.put(sw_fip_raw_seen, sw_fip_directory, yes)
                set sw_fip_dir_norm_result to _sw_try_normalize(sw_fip_directory)
                if sw_fip_dir_norm_result.ok is yes then
                    set sw_fip_dir_key to sw_fip_dir_norm_result.path
                    set sw_fip_dir_resolve to _sw_resolve_path(sw_fip_entries, sw_fip_directory, 0, sw_fip_remaining)
                    if sw_fip_dir_resolve.work > sw_fip_remaining then
                        _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                    end
                    set sw_fip_remaining to sw_fip_remaining - sw_fip_dir_resolve.work
                    if sw_fip_dir_resolve.path is not nothing then
                        set sw_fip_dir_key to sw_fip_dir_resolve.path
                    else
                        // An unresolved spelling may share its lexical form with a
                        // later valid directory (e.g. /missing/../bin vs /bin).
                        // Keep failed-traversal deduplication separate so it can
                        // never suppress a valid later PATH entry.
                        set sw_fip_dir_key to SW_NUL + "unresolved" + SW_NUL + sw_fip_dir_key
                    end
                    if collections.get(sw_fip_seen, sw_fip_dir_key).value is no then
                        set sw_fip_seen to collections.put(sw_fip_seen, sw_fip_dir_key, yes)
                        if sw_fip_command_cost > sw_fip_remaining then
                            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                        end
                        set sw_fip_remaining to sw_fip_remaining - sw_fip_command_cost
                        set sw_fip_candidate to _sw_append(sw_fip_directory, sw_fip_name)
                        if _sw_byte_length(sw_fip_candidate) <= SW_MAX_PATH_LENGTH then
                            set sw_fip_norm_result to _sw_try_normalize(sw_fip_candidate)
                            if sw_fip_norm_result.ok is yes then
                                set sw_fip_normalized to sw_fip_norm_result.path
                                if _sw_byte_length(sw_fip_normalized) > sw_fip_remaining then
                                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                                end
                                set sw_fip_remaining to sw_fip_remaining - _sw_byte_length(sw_fip_normalized)
                                set sw_fip_lookup_result to _sw_resolve_prefix(sw_fip_entries, sw_fip_candidate, 0, sw_fip_remaining)
                                if sw_fip_lookup_result.work > sw_fip_remaining then
                                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                                end
                                set sw_fip_remaining to sw_fip_remaining - sw_fip_lookup_result.work
                                if sw_fip_lookup_result.path is not nothing then
                                    set sw_fip_lookup_canonical to _sw_lookup_canonical(sw_fip_entries, sw_fip_lookup_result.path, sw_fip_normalized, sw_fip_remaining)
                                    if sw_fip_lookup_canonical.work > sw_fip_remaining then
                                        _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                                    end
                                    set sw_fip_remaining to sw_fip_remaining - sw_fip_lookup_canonical.work
                                    set sw_fip_entry to sw_fip_lookup_canonical.entry
                                    if sw_fip_entry is not nothing then
                                        set sw_fip_exec to _sw_entry_is_executable(sw_fip_entry, sw_fip_entries, sw_fip_lookup_result.depth, sw_fip_remaining)
                                        if sw_fip_exec.work > sw_fip_remaining then
                                            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                                        end
                                        set sw_fip_remaining to sw_fip_remaining - sw_fip_exec.work
                                        if sw_fip_exec.executable is yes then
                                            set sw_fip_display to _sw_display_path(sw_fip_entries, sw_fip_normalized, sw_fip_lookup_result.path, sw_fip_remaining)
                                            if sw_fip_display.work > sw_fip_remaining then
                                                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                                            end
                                            give back sw_fip_display.path
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        give back nothing
    end
    to which(command, environment, filesystem)
        set sw_w_name to _sw_require_text(command, "command")
        if sw_w_name is "" then
            give back nothing
        end
        if _sw_contains_slash(sw_w_name) is yes then
            give back find_in_path(sw_w_name, [], filesystem)
        end
        set sw_w_path_value to _sw_environment_path(environment)
        give back find_in_path(sw_w_name, sw_w_path_value, filesystem)
    end
    to is_executable(path, filesystem)
        set sw_ie_target to _sw_require_text(path, "path")
        if sw_ie_target is "" then
            give back no
        end
        set sw_ie_snapshot_result to _sw_snapshot_entries_budget(filesystem, SW_MAX_AGGREGATE_CHARS)
        set sw_ie_entries to sw_ie_snapshot_result.snapshot
        set sw_ie_remaining to SW_MAX_AGGREGATE_CHARS - sw_ie_snapshot_result.chars
        if _sw_has_trailing_separator(sw_ie_target) is yes or _sw_has_dot_final_component(sw_ie_target) is yes then
            give back no
        end
        set sw_ie_normalized to _sw_normalize(sw_ie_target)
        set sw_ie_lookup_result to _sw_resolve_prefix(sw_ie_entries, sw_ie_target, 0, sw_ie_remaining)
        if sw_ie_lookup_result.work > sw_ie_remaining then
            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
        end
        set sw_ie_remaining to sw_ie_remaining - sw_ie_lookup_result.work
        if sw_ie_lookup_result.path is nothing then
            give back no
        end
        set sw_ie_lookup_canonical to _sw_lookup_canonical(sw_ie_entries, sw_ie_lookup_result.path, sw_ie_normalized, sw_ie_remaining)
        if sw_ie_lookup_canonical.work > sw_ie_remaining then
            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
        end
        set sw_ie_remaining to sw_ie_remaining - sw_ie_lookup_canonical.work
        set sw_ie_entry to sw_ie_lookup_canonical.entry
        if sw_ie_entry is nothing then
            give back no
        end
        set sw_ie_exec to _sw_entry_is_executable(sw_ie_entry, sw_ie_entries, sw_ie_lookup_result.depth, sw_ie_remaining)
        if sw_ie_exec.work > sw_ie_remaining then
            _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
        end
        give back sw_ie_exec.executable
    end
    export find_in_path, which, is_executable
end
