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
    constant SW_MAX_ERROR_CHARS to 256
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
        while sw_s_index < length(sw_s_bytes)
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
    to _sw_require_text(value, label)
        if not is_text(value) then
            _sw_fail(label + " must be text")
        end
        if text.contains(value, SW_NUL) then
            _sw_fail(label + " must not contain a NUL character")
        end
        if length(value) > SW_MAX_PATH_LENGTH then
            _sw_fail(label + " must have at most " + to_text(SW_MAX_PATH_LENGTH) + " characters")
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
        if length(source) > SW_MAX_PATH_LENGTH then
            if strict then
                _sw_fail("path must have at most " + to_text(SW_MAX_PATH_LENGTH) + " characters")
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
    // ---------------------------------------------------------------------
    // PATH list handling
    // ---------------------------------------------------------------------
    to _sw_path_entries_budget(path_value, max_chars)
        if is_text(path_value) then
            _sw_require_text(path_value, "PATH")
            if length(path_value) > max_chars then
                _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
            end
            if path_value is "" then
                give back {entries: [""], chars: 0}
            end
            set sw_pe_split to text.split(path_value, SW_PATH_SEPARATOR)
            if length(sw_pe_split) > SW_MAX_PATH_ENTRIES then
                _sw_fail("PATH must have at most " + to_text(SW_MAX_PATH_ENTRIES) + " entries")
            end
            give back {entries: sw_pe_split, chars: length(path_value)}
        end
        if is_list(path_value) then
            if length(path_value) > SW_MAX_PATH_ENTRIES then
                _sw_fail("PATH must have at most " + to_text(SW_MAX_PATH_ENTRIES) + " entries")
            end
            set sw_pe_result to []
            set sw_pe_chars to 0
            for each sw_pe_entry in path_value
                _sw_require_text(sw_pe_entry, "PATH entry")
                set sw_pe_chars to sw_pe_chars + length(sw_pe_entry)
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
    to _sw_environment_path(environment)
        if environment is nothing then
            give back _sw_default_path()
        end
        if is_text(environment) or is_list(environment) then
            give back environment
        end
        if is_record(environment) then
            if "PATH" is in keys(environment) then
                give back collections.field(environment, "PATH")
            end
            if "Path" is in keys(environment) then
                give back collections.field(environment, "Path")
            end
            if "path" is in keys(environment) then
                give back collections.field(environment, "path")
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
    to _sw_mode_executable(mode, label, owner_uid, owner_gid, caller_uid, caller_gid, caller_groups)
        set sw_me_value to _sw_mode_value(mode, label)
        if caller_uid is owner_uid then
            give back math.floor(sw_me_value / 64) % 2 is 1
        end
        if caller_gid is owner_gid or _sw_group_match(caller_groups, owner_gid) is yes then
            give back math.floor(sw_me_value / 8) % 2 is 1
        end
        give back sw_me_value % 2 is 1
    end
    to _sw_record_has_any(record, candidates)
        for each sw_rh_candidate in candidates
            if sw_rh_candidate is in keys(record) then
                give back yes
            end
        end
        give back no
    end
    to _sw_record_first(record, candidates, label)
        for each sw_rf_candidate in candidates
            if sw_rf_candidate is in keys(record) then
                give back collections.field(record, sw_rf_candidate)
            end
        end
        _sw_fail(label)
        give back nothing
    end
    to _sw_record_with_path(record, path)
        set sw_rwp_names to []
        set sw_rwp_values to []
        for each sw_rwp_name in keys(record)
            if sw_rwp_name is not "path" and sw_rwp_name is not "name" and sw_rwp_name is not "filename" then
                set sw_rwp_names to push(sw_rwp_names, sw_rwp_name)
                set sw_rwp_values to push(sw_rwp_values, collections.field(record, sw_rwp_name))
            end
        end
        set sw_rwp_names to push(sw_rwp_names, "path")
        set sw_rwp_values to push(sw_rwp_values, path)
        give back collections.namedtuple(sw_rwp_names, sw_rwp_values)
    end
    to _sw_normalize_entry(raw, label, ctx)
        if is_text(raw) then
            set sw_ne_text_path to _sw_require_text(raw, label + " path")
            if sw_ne_text_path is "" then
                _sw_fail(label + " path must not be empty")
            end
            give back {path: _sw_normalize(sw_ne_text_path), kind: "file", exists: yes, executable: no, target: nothing}
        end
        if not is_record(raw) then
            _sw_fail(label + " must be a text path or a record")
        end
        if not _sw_record_has_any(raw, ["path", "name", "filename"]) then
            _sw_fail(label + " record must contain a path field")
        end
        set sw_ne_path_value to _sw_record_first(raw, ["path", "name", "filename"], label + " record must contain a path field")
        set sw_ne_path to _sw_require_text(sw_ne_path_value, label + " path")
        if sw_ne_path is "" then
            _sw_fail(label + " path must not be empty")
        end
        set sw_ne_normalized_path to _sw_normalize(sw_ne_path)
        set sw_ne_exists to yes
        if "exists" is in keys(raw) then
            set sw_ne_exists to _sw_boolean(collections.field(raw, "exists"), label + " exists")
        end
        set sw_ne_kind_value to nothing
        if _sw_record_has_any(raw, ["kind", "type"]) then
            set sw_ne_kind_value to _sw_record_first(raw, ["kind", "type"], label + " kind")
            if sw_ne_kind_value is nothing then
                _sw_fail(label + " kind must be text")
            end
        else if _sw_record_has_any(raw, ["directory", "is_directory", "dir"]) then
            if _sw_boolean(_sw_record_first(raw, ["directory", "is_directory", "dir"], label + " directory"), label + " directory") is yes then
                set sw_ne_kind_value to "directory"
            else
                set sw_ne_kind_value to "file"
            end
        end
        set sw_ne_kind to _sw_normalize_kind(sw_ne_kind_value, label)
        set sw_ne_owner_uid to 0
        set sw_ne_owner_gid to 0
        if "uid" is in keys(raw) then
            set sw_ne_owner_uid to _sw_id_value(collections.field(raw, "uid"), label + " uid")
        end
        if "gid" is in keys(raw) then
            set sw_ne_owner_gid to _sw_id_value(collections.field(raw, "gid"), label + " gid")
        end
        set sw_ne_executable to nothing
        if _sw_record_has_any(raw, ["executable", "is_executable", "x"]) then
            set sw_ne_executable to _sw_boolean(_sw_record_first(raw, ["executable", "is_executable", "x"], label + " executable"), label + " executable")
        end
        if _sw_record_has_any(raw, ["mode", "permissions"]) then
            set sw_ne_mode_value to _sw_record_first(raw, ["mode", "permissions"], label + " mode")
            set sw_ne_mode_executable to _sw_mode_executable(sw_ne_mode_value, label + " mode", sw_ne_owner_uid, sw_ne_owner_gid, ctx.uid, ctx.gid, ctx.groups)
            if sw_ne_executable is nothing then
                set sw_ne_executable to sw_ne_mode_executable
            end
        end
        set sw_ne_target to nothing
        if sw_ne_kind is "symlink" then
            if not _sw_record_has_any(raw, ["target", "destination", "points_to"]) then
                _sw_fail(label + " symlink must contain a target field")
            end
            set sw_ne_target to _sw_record_first(raw, ["target", "destination", "points_to"], label + " symlink target")
            set sw_ne_target to _sw_require_text(sw_ne_target, label + " symlink target")
            if sw_ne_target is "" then
                _sw_fail(label + " symlink target must not be empty")
            end
            // Validate target resource limits eagerly while preserving its
            // literal spelling for trailing-separator and dot-component rules.
            set sw_ne_target_checked to _sw_normalize(sw_ne_target)
        end
        if sw_ne_executable is nothing then
            set sw_ne_executable to no
        end
        if sw_ne_exists is no then
            give back {path: sw_ne_normalized_path, kind: sw_ne_kind, exists: no, executable: no, target: sw_ne_target}
        end
        give back {path: sw_ne_normalized_path, kind: sw_ne_kind, exists: yes, executable: sw_ne_executable, target: sw_ne_target}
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
        if is_record(value) then
            give back _sw_normalize_entry(_sw_record_with_path(value, sw_nm_path), label, ctx)
        end
        if value is yes or value is no then
            set sw_nm_exists to _sw_boolean(value, label + " exists")
            if sw_nm_exists is no then
                give back {path: _sw_normalize(sw_nm_path), kind: "file", exists: no, executable: no, target: nothing}
            end
            give back {path: _sw_normalize(sw_nm_path), kind: "file", exists: yes, executable: yes, target: nothing}
        end
        if is_text(value) then
            if _sw_is_octal_text(value) is yes then
                give back _sw_normalize_entry({path: sw_nm_path, mode: value}, label, ctx)
            end
            give back _sw_normalize_entry({path: sw_nm_path, kind: value}, label, ctx)
        end
        if is_number(value) then
            give back _sw_normalize_entry({path: sw_nm_path, mode: value}, label, ctx)
        end
        _sw_fail(label + " metadata must be a record, yes/no, text kind or octal mode, or numeric mode")
        give back {path: _sw_normalize(sw_nm_path), kind: "file", exists: no, executable: no, target: nothing}
    end
    to _sw_raw_text_cost(raw)
        set sw_rc_cost to 0
        if is_text(raw) then
            give back length(raw)
        end
        if is_record(raw) then
            for each sw_rc_name in keys(raw)
                set sw_rc_value to collections.field(raw, sw_rc_name)
                if is_text(sw_rc_value) then
                    set sw_rc_cost to sw_rc_cost + length(sw_rc_value)
                end
            end
        end
        give back sw_rc_cost
    end
    to _sw_ctx_from(filesystem, base)
        set sw_cx_uid to base.uid
        set sw_cx_gid to base.gid
        set sw_cx_groups to base.groups
        if is_record(filesystem) then
            if "uid" is in keys(filesystem) then
                set sw_cx_uid to _sw_id_value(collections.field(filesystem, "uid"), "filesystem uid")
            end
            if "gid" is in keys(filesystem) then
                set sw_cx_gid to _sw_id_value(collections.field(filesystem, "gid"), "filesystem gid")
            end
            if "groups" is in keys(filesystem) then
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
        give back {uid: sw_cx_uid, gid: sw_cx_gid, groups: sw_cx_groups}
    end
    to _sw_snapshot_build(raw_entries)
        set sw_sb_index to collections.defaultdict(nothing)
        for each sw_sb_entry in raw_entries
            if collections.get(sw_sb_index, sw_sb_entry.path).value is nothing then
                set sw_sb_index to collections.put(sw_sb_index, sw_sb_entry.path, sw_sb_entry)
            end
        end
        give back {entries: raw_entries, index: sw_sb_index}
    end
    to _sw_snapshot_entries_budget(filesystem, max_chars)
        set sw_se_default to {uid: 0, gid: 0, groups: []}
        return _sw_snapshot_entries_ctx(filesystem, sw_se_default, max_chars)
    end
    to _sw_snapshot_entries_ctx(filesystem, base_ctx, max_chars)
        set sw_se_ctx to _sw_ctx_from(filesystem, base_ctx)
        if is_list(filesystem) then
            if length(filesystem) > SW_MAX_SNAPSHOT_ENTRIES then
                _sw_fail("filesystem snapshot must have at most " + to_text(SW_MAX_SNAPSHOT_ENTRIES) + " entries")
            end
            set sw_se_result to []
            set sw_se_index to 0
            set sw_se_chars to 0
            for each sw_se_raw in filesystem
                set sw_se_chars to sw_se_chars + _sw_raw_text_cost(sw_se_raw)
                if sw_se_chars > max_chars then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                set sw_se_entry to _sw_normalize_entry(sw_se_raw, "filesystem entry " + to_text(sw_se_index), sw_se_ctx)
                if sw_se_entry.exists is yes then
                    set sw_se_result to push(sw_se_result, sw_se_entry)
                end
                set sw_se_index to sw_se_index + 1
            end
            give back {snapshot: _sw_snapshot_build(sw_se_result), chars: sw_se_chars}
        end
        if is_record(filesystem) then
            if "entries" is in keys(filesystem) then
                set sw_se_inner to collections.field(filesystem, "entries")
                if is_list(sw_se_inner) then
                    give back _sw_snapshot_entries_ctx(sw_se_inner, sw_se_ctx, max_chars)
                end
            end
            if _sw_record_has_any(filesystem, ["path", "name", "filename"]) then
                set sw_se_single_cost to _sw_raw_text_cost(filesystem)
                if sw_se_single_cost > max_chars then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                set sw_se_single to _sw_normalize_entry(filesystem, "filesystem entry", sw_se_ctx)
                if sw_se_single.exists is yes then
                    give back {snapshot: _sw_snapshot_build([sw_se_single]), chars: sw_se_single_cost}
                end
                give back {snapshot: _sw_snapshot_build([]), chars: sw_se_single_cost}
            end
            set sw_se_keys to keys(filesystem)
            if length(sw_se_keys) > SW_MAX_SNAPSHOT_ENTRIES then
                _sw_fail("filesystem snapshot must have at most " + to_text(SW_MAX_SNAPSHOT_ENTRIES) + " entries")
            end
            set sw_se_map_result to []
            set sw_se_map_chars to 0
            set sw_se_map_index to 0
            for each sw_se_key in sw_se_keys
                if is_text(sw_se_key) then
                    set sw_se_map_chars to sw_se_map_chars + length(sw_se_key)
                end
                set sw_se_map_value to collections.field(filesystem, sw_se_key)
                set sw_se_map_chars to sw_se_map_chars + _sw_raw_text_cost(sw_se_map_value)
                if sw_se_map_chars > max_chars then
                    _sw_fail("PATH and filesystem snapshot exceed aggregate input budget")
                end
                set sw_se_map_entry to _sw_normalize_map_entry(sw_se_key, sw_se_map_value, "filesystem entry " + to_text(sw_se_map_index), sw_se_ctx)
                if sw_se_map_entry.exists is yes then
                    set sw_se_map_result to push(sw_se_map_result, sw_se_map_entry)
                end
                set sw_se_map_index to sw_se_map_index + 1
            end
            give back {snapshot: _sw_snapshot_build(sw_se_map_result), chars: sw_se_map_chars}
        end
        _sw_fail("filesystem must be a list or a record")
        give back {snapshot: _sw_snapshot_build([]), chars: 0}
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
        // The current working directory is the implicit relative-path anchor;
        // every named ancestor still requires explicit directory metadata.
        if path is "." then
            give back yes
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
    to _sw_resolve_path(entries, path, depth)
        if depth > SW_MAX_SYMLINK_DEPTH then
            give back {path: nothing, depth: depth}
        end
        if length(path) > SW_MAX_PATH_LENGTH then
            give back {path: nothing, depth: depth}
        end
        set sw_rp_absolute to no
        if _sw_char_at(path, 0, length(path)) is SW_SLASH then
            set sw_rp_absolute to yes
        end
        set sw_rp_components to collections.deque([])
        set sw_rp_prefix to "."
        if sw_rp_absolute then
            set sw_rp_prefix to SW_SLASH
        end
        set sw_rp_index to 0
        set sw_rp_total to length(path)
        set sw_rp_segments to 0
        while sw_rp_index < sw_rp_total
            while sw_rp_index < sw_rp_total and _sw_char_at(path, sw_rp_index, sw_rp_total) is SW_SLASH
                set sw_rp_index to sw_rp_index + 1
            end
            if sw_rp_index >= sw_rp_total then
                break
            end
            set sw_rp_segments to sw_rp_segments + 1
            if sw_rp_segments > SW_MAX_PATH_COMPONENTS then
                give back {path: nothing, depth: depth}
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
                        if sw_rp_prefix is not SW_SLASH then
                            set sw_rp_slash to text.last_index_of(sw_rp_prefix, SW_SLASH)
                            if sw_rp_slash is nothing then
                                set sw_rp_prefix to "."
                            else if sw_rp_slash is 0 then
                                set sw_rp_prefix to SW_SLASH
                            else
                                set sw_rp_prefix to text.slice(sw_rp_prefix, 0, sw_rp_slash)
                            end
                        end
                    else
                        set sw_rp_components to collections.push_right(sw_rp_components, sw_rp_popped.value)
                        if sw_rp_absolute is no then
                            if length(sw_rp_components) >= SW_MAX_PATH_COMPONENTS then
                                give back {path: nothing, depth: depth}
                            end
                            set sw_rp_components to collections.push_right(sw_rp_components, "..")
                            if sw_rp_prefix is "." then
                                set sw_rp_prefix to ".."
                            else
                                set sw_rp_prefix to sw_rp_prefix + SW_SLASH + ".."
                            end
                        end
                    end
                else if sw_rp_absolute is no then
                    if length(sw_rp_components) >= SW_MAX_PATH_COMPONENTS then
                        give back {path: nothing, depth: depth}
                    end
                    set sw_rp_components to collections.push_right(sw_rp_components, "..")
                    if sw_rp_prefix is "." then
                        set sw_rp_prefix to ".."
                    else
                        set sw_rp_prefix to sw_rp_prefix + SW_SLASH + ".."
                    end
                end
                set sw_rp_segment to ""
            end
            if sw_rp_segment is not "" then
                if sw_rp_prefix is "." then
                    set sw_rp_candidate to sw_rp_segment
                else if sw_rp_prefix is SW_SLASH then
                    set sw_rp_candidate to SW_SLASH + sw_rp_segment
                else
                    set sw_rp_candidate to sw_rp_prefix + SW_SLASH + sw_rp_segment
                end
                set sw_rp_entry to _sw_lookup(entries, sw_rp_candidate)
                if sw_rp_entry is not nothing then
                    if sw_rp_entry.kind is "symlink" then
                        if sw_rp_entry.target is nothing then
                            give back {path: nothing, depth: depth}
                        end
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
                        if length(sw_rp_next) > SW_MAX_PATH_LENGTH then
                            give back {path: nothing, depth: depth}
                        end
                        give back _sw_resolve_path(entries, sw_rp_next, depth + 1)
                    end
                    if sw_rp_entry.kind is not "directory" then
                        if _sw_has_more_path(path, sw_rp_index, sw_rp_total) is yes then
                            give back {path: nothing, depth: depth}
                        end
                    else if sw_rp_entry.executable is not yes then
                        if _sw_has_more_path(path, sw_rp_index, sw_rp_total) is yes then
                            give back {path: nothing, depth: depth}
                        end
                    end
                else if _sw_has_more_path(path, sw_rp_index, sw_rp_total) is yes then
                    // Fail closed: every traversed intermediate ancestor must
                    // exist in the snapshot as a searchable directory.
                    give back {path: nothing, depth: depth}
                end
                if length(sw_rp_components) >= SW_MAX_PATH_COMPONENTS then
                    give back {path: nothing, depth: depth}
                end
                set sw_rp_components to collections.push_right(sw_rp_components, sw_rp_segment)
                set sw_rp_prefix to sw_rp_candidate
            end
        end
        give back {path: sw_rp_prefix, depth: depth}
    end
    to _sw_resolve_prefix(entries, path, depth)
        set sw_ry_raw to path
        if sw_ry_raw is "" then
            set sw_ry_raw to "."
        end
        if sw_ry_raw is SW_SLASH or sw_ry_raw is "." then
            give back _sw_resolve_path(entries, sw_ry_raw, depth)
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
            give back _sw_resolve_path(entries, sw_ry_raw, depth)
        end
        set sw_ry_resolved_directory to _sw_resolve_path(entries, sw_ry_directory, depth)
        if sw_ry_resolved_directory.path is nothing then
            give back {path: nothing, depth: sw_ry_resolved_directory.depth}
        end
        if _sw_directory_ok(entries, sw_ry_resolved_directory.path) is no then
            give back {path: nothing, depth: sw_ry_resolved_directory.depth}
        end
        set sw_ry_candidate to _sw_append(sw_ry_resolved_directory.path, sw_ry_name)
        if length(sw_ry_candidate) > SW_MAX_PATH_LENGTH then
            give back {path: nothing, depth: sw_ry_resolved_directory.depth}
        end
        give back {path: sw_ry_candidate, depth: sw_ry_resolved_directory.depth}
    end
    to _sw_display_path(entries, normalized_candidate, resolved_path)
        set sw_dp_result to _sw_resolve_prefix(entries, normalized_candidate, 0)
        if sw_dp_result.path is resolved_path then
            give back normalized_candidate
        end
        give back resolved_path
    end
    to _sw_lookup_canonical(entries, resolved_path, display_candidate)
        set sw_lc_entry to _sw_lookup(entries, resolved_path)
        if sw_lc_entry is not nothing then
            give back sw_lc_entry
        end
        if display_candidate is nothing or display_candidate is resolved_path then
            give back nothing
        end
        set sw_lc_alt to _sw_resolve_prefix(entries, display_candidate, 0)
        if sw_lc_alt.path is resolved_path then
            set sw_lc_entry to _sw_lookup(entries, display_candidate)
        end
        give back sw_lc_entry
    end
    to _sw_resolve_link(entries, link_path, target, depth)
        if _sw_char_at(target, 0, length(target)) is SW_SLASH then
            give back {path: target, depth: depth}
        end
        set sw_rl_directory to _sw_dirname(link_path)
        set sw_rl_resolved_directory to _sw_resolve_path(entries, sw_rl_directory, depth)
        if sw_rl_resolved_directory.path is nothing then
            give back {path: nothing, depth: sw_rl_resolved_directory.depth}
        end
        if _sw_directory_ok(entries, sw_rl_resolved_directory.path) is no then
            give back {path: nothing, depth: sw_rl_resolved_directory.depth}
        end
        if sw_rl_resolved_directory.path is "." then
            if length(target) > SW_MAX_PATH_LENGTH then
                give back {path: nothing, depth: sw_rl_resolved_directory.depth}
            end
            give back {path: target, depth: sw_rl_resolved_directory.depth}
        end
        if sw_rl_resolved_directory.path is SW_SLASH then
            set sw_rl_next to SW_SLASH + target
            if length(sw_rl_next) > SW_MAX_PATH_LENGTH then
                give back {path: nothing, depth: sw_rl_resolved_directory.depth}
            end
            give back {path: sw_rl_next, depth: sw_rl_resolved_directory.depth}
        end
        set sw_rl_next to sw_rl_resolved_directory.path + SW_SLASH + target
        if length(sw_rl_next) > SW_MAX_PATH_LENGTH then
            give back {path: nothing, depth: sw_rl_resolved_directory.depth}
        end
        give back {path: sw_rl_next, depth: sw_rl_resolved_directory.depth}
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
    to _sw_entry_is_executable(entry, entries, depth)
        if depth > SW_MAX_SYMLINK_DEPTH then
            give back no
        end
        if entry.kind is "symlink" then
            if entry.target is nothing then
                give back no
            end
            if _sw_has_trailing_separator(entry.target) is yes or _sw_has_dot_final_component(entry.target) is yes then
                give back no
            end
            set sw_ee_link to _sw_resolve_link(entries, entry.path, entry.target, depth)
            if sw_ee_link.path is nothing then
                give back no
            end
            set sw_ee_target to _sw_resolve_prefix(entries, sw_ee_link.path, sw_ee_link.depth + 1)
            if sw_ee_target.path is nothing then
                give back no
            end
            set sw_ee_target_entry to _sw_lookup_canonical(entries, sw_ee_target.path, _sw_target_spelling(entry.path, entry.target))
            if sw_ee_target_entry is nothing then
                give back no
            end
            if sw_ee_target_entry.path is entry.path then
                give back no
            end
            give back _sw_entry_is_executable(sw_ee_target_entry, entries, sw_ee_target.depth)
        end
        if entry.kind is not "file" then
            give back no
        end
        if entry.executable is yes then
            give back yes
        end
        give back no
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
        if _sw_has_trailing_separator(sw_fip_name) is yes or _sw_has_dot_final_component(sw_fip_name) is yes then
            give back nothing
        end
        if _sw_contains_slash(sw_fip_name) is yes then
            set sw_fip_direct to _sw_normalize(sw_fip_name)
            set sw_fip_direct_result to _sw_resolve_prefix(sw_fip_entries, sw_fip_name, 0)
            if sw_fip_direct_result.path is nothing then
                give back nothing
            end
            set sw_fip_direct_entry to _sw_lookup_canonical(sw_fip_entries, sw_fip_direct_result.path, sw_fip_direct)
            if sw_fip_direct_entry is nothing then
                give back nothing
            end
            if _sw_entry_is_executable(sw_fip_direct_entry, sw_fip_entries, sw_fip_direct_result.depth) is yes then
                give back _sw_display_path(sw_fip_entries, sw_fip_direct, sw_fip_direct_result.path)
            end
            give back nothing
        end
        set sw_fip_remaining to SW_MAX_AGGREGATE_CHARS - sw_fip_snapshot_result.chars
        set sw_fip_directories to _sw_path_entries_budget(path_value, sw_fip_remaining).entries
        for each sw_fip_directory in sw_fip_directories
            set sw_fip_candidate to _sw_append(sw_fip_directory, sw_fip_name)
            if length(sw_fip_candidate) <= SW_MAX_PATH_LENGTH then
                set sw_fip_norm_result to _sw_try_normalize(sw_fip_candidate)
                if sw_fip_norm_result.ok is yes then
                    set sw_fip_normalized to sw_fip_norm_result.path
                    set sw_fip_lookup_result to _sw_resolve_prefix(sw_fip_entries, sw_fip_candidate, 0)
                    if sw_fip_lookup_result.path is not nothing then
                        set sw_fip_entry to _sw_lookup_canonical(sw_fip_entries, sw_fip_lookup_result.path, sw_fip_normalized)
                        if sw_fip_entry is not nothing then
                            if _sw_entry_is_executable(sw_fip_entry, sw_fip_entries, sw_fip_lookup_result.depth) is yes then
                                give back _sw_display_path(sw_fip_entries, sw_fip_normalized, sw_fip_lookup_result.path)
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
        if is_text(sw_w_path_value) and sw_w_path_value is "" then
            give back find_in_path(sw_w_name, [], filesystem)
        end
        give back find_in_path(sw_w_name, sw_w_path_value, filesystem)
    end
    to is_executable(path, filesystem)
        set sw_ie_target to _sw_require_text(path, "path")
        if sw_ie_target is "" then
            give back no
        end
        set sw_ie_entries to _sw_snapshot_entries(filesystem)
        if _sw_has_trailing_separator(sw_ie_target) is yes or _sw_has_dot_final_component(sw_ie_target) is yes then
            give back no
        end
        set sw_ie_normalized to _sw_normalize(sw_ie_target)
        set sw_ie_lookup_result to _sw_resolve_prefix(sw_ie_entries, sw_ie_target, 0)
        if sw_ie_lookup_result.path is nothing then
            give back no
        end
        set sw_ie_entry to _sw_lookup_canonical(sw_ie_entries, sw_ie_lookup_result.path, sw_ie_normalized)
        if sw_ie_entry is nothing then
            give back no
        end
        give back _sw_entry_is_executable(sw_ie_entry, sw_ie_entries, sw_ie_lookup_result.depth)
    end
    export find_in_path, which, is_executable
end
