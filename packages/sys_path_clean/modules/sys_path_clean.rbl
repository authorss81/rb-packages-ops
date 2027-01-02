module sys_path_clean
    constant SPC_MAX_TEXT_LENGTH to 8388608
    constant SPC_MAX_COMPONENTS to 1000000
    constant SPC_MAX_STRICT_COMPONENTS to 65536
    constant SPC_MAX_DOTDOT to 100000
    constant SPC_MAX_ERROR_LENGTH to 512
    constant SPC_MAX_WINDOWS_COMPONENT_UNITS to 255
    // Filesystem-aware canonicalization cap: small enough that root-to-leaf
    // lstat/realpath walking stays linear in both memory and syscalls.
    constant SPC_MAX_CANONICAL_COMPONENTS to 256
    constant SPC_MAX_CANONICAL_TEXT_LENGTH to 32768
    constant SPC_LETTERS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

    to _spc_fail(code, reason)
        set spc_f_reason to reason
        if length(spc_f_reason) > SPC_MAX_ERROR_LENGTH then
            set spc_f_reason to text.slice(spc_f_reason, 0, SPC_MAX_ERROR_LENGTH)
        end
        set spc_f_message to "sys_path_clean: [" + code + "] " + spc_f_reason
        if length(spc_f_message) > SPC_MAX_ERROR_LENGTH then
            set spc_f_message to text.slice(spc_f_message, 0, SPC_MAX_ERROR_LENGTH)
        end
        // Force a deterministic, catchable Runtime failure whose message always
        // retains the structured [code] marker. to_number rejects this prefixed
        // text and names it in the error, independent of any assertion support.
        give back to_number(spc_f_message)
    end

    to _spc_error_message(error)
        set spc_em_message to to_text(error.message)
        if length(spc_em_message) > SPC_MAX_ERROR_LENGTH then
            set spc_em_message to text.slice(spc_em_message, 0, SPC_MAX_ERROR_LENGTH)
        end
        give back spc_em_message
    end

    to _spc_text(value, label)
        if not is_text(value) then
            _spc_fail("invalid_type", label + " must be text")
        end
        if length(value) > SPC_MAX_TEXT_LENGTH then
            _spc_fail("text_limit", label + " must be at most " + to_text(SPC_MAX_TEXT_LENGTH) + " characters")
        end
        if text.index_of(value, "\u0000") is not nothing then
            _spc_fail("nul_byte", label + " must not contain NUL bytes")
        end
        give back value
    end

    to _spc_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _spc_fail("invalid_option", label + " must be yes or no")
        give back no
    end

    to _spc_option_allowed(key)
        for each spc_oa_name in ["windows", "win32", "windows_separators", "allow_windows", "separator", "sep", "path_separator", "strict_windows", "allow_device", "allow_devices", "allow_device_namespace"]
            if key is spc_oa_name then
                give back yes
            end
        end
        give back no
    end

    to _spc_options(value)
        if value is nothing then
            give back {windows: no, separator: "", strict_windows: no, allow_device: no}
        end
        if value is yes then
            give back {windows: yes, separator: "", strict_windows: no, allow_device: no}
        end
        if value is no then
            give back {windows: no, separator: "", strict_windows: no, allow_device: no}
        end
        if is_text(value) then
            if value is "windows" or value is "win32" then
                give back {windows: yes, separator: "", strict_windows: no, allow_device: no}
            end
            if value is "posix" or value is "unix" then
                give back {windows: no, separator: "", strict_windows: no, allow_device: no}
            end
            _spc_fail("invalid_option", "options text must be windows, win32, posix, or unix")
        end
        if not is_record(value) then
            _spc_fail("invalid_option", "options must be a record, yes/no, or nothing")
        end
        set spc_o_keys to keys(value)
        if length(spc_o_keys) > 16 then
            _spc_fail("invalid_option", "options must have at most 16 keys")
        end
        for each spc_o_key in spc_o_keys
            if not is_text(spc_o_key) then
                _spc_fail("invalid_option", "option keys must be text")
            end
            if length(spc_o_key) > 64 then
                _spc_fail("invalid_option", "unknown option key")
            end
            if not _spc_option_allowed(spc_o_key) then
                _spc_fail("invalid_option", "unknown option key")
            end
        end
        set spc_o_windows to no
        set spc_o_windows_seen to no
        for each spc_o_name in ["windows", "win32", "windows_separators", "allow_windows"]
            if contains(spc_o_keys, spc_o_name) then
                set spc_o_bool to _spc_yes_no(collections.field(value, spc_o_name), spc_o_name)
                if spc_o_windows_seen then
                    if spc_o_bool is not spc_o_windows then
                        _spc_fail("invalid_option", "conflicting windows option values")
                    end
                end
                set spc_o_windows_seen to yes
                set spc_o_windows to spc_o_bool
            end
        end
        set spc_o_separator to ""
        set spc_o_separator_seen to no
        for each spc_o_sep_name in ["separator", "sep", "path_separator"]
            if contains(spc_o_keys, spc_o_sep_name) then
                set spc_o_sep_value to collections.field(value, spc_o_sep_name)
                if not is_text(spc_o_sep_value) then
                    _spc_fail("invalid_option", spc_o_sep_name + " must be text")
                end
                if spc_o_sep_value is not "" then
                    if spc_o_sep_value is not "/" and spc_o_sep_value is not "\\" then
                        _spc_fail("invalid_option", spc_o_sep_name + " must be / or \\")
                    end
                end
                if spc_o_separator_seen then
                    if spc_o_sep_value is not spc_o_separator then
                        _spc_fail("invalid_option", "conflicting separator option values")
                    end
                end
                set spc_o_separator_seen to yes
                set spc_o_separator to spc_o_sep_value
            end
        end
        if spc_o_separator is "\\" then
            if spc_o_windows_seen and not spc_o_windows then
                _spc_fail("invalid_option", "windows: no conflicts with a backslash separator")
            end
            set spc_o_windows to yes
        end
        set spc_o_strict to no
        if contains(spc_o_keys, "strict_windows") then
            set spc_o_strict to _spc_yes_no(collections.field(value, "strict_windows"), "strict_windows")
        end
        if spc_o_strict then
            if spc_o_windows_seen and not spc_o_windows then
                _spc_fail("invalid_option", "windows: no conflicts with strict_windows: yes")
            end
            set spc_o_windows to yes
        end
        set spc_o_allow_device to no
        set spc_o_allow_device_seen to no
        for each spc_o_ad_name in ["allow_device", "allow_devices", "allow_device_namespace"]
            if contains(spc_o_keys, spc_o_ad_name) then
                set spc_o_ad_bool to _spc_yes_no(collections.field(value, spc_o_ad_name), spc_o_ad_name)
                if spc_o_allow_device_seen then
                    if spc_o_ad_bool is not spc_o_allow_device then
                        _spc_fail("invalid_option", "conflicting allow_device option values")
                    end
                end
                set spc_o_allow_device_seen to yes
                set spc_o_allow_device to spc_o_ad_bool
            end
        end
        if spc_o_allow_device then
            if spc_o_windows_seen and not spc_o_windows then
                _spc_fail("invalid_option", "windows: no conflicts with allow_device: yes")
            end
            set spc_o_windows to yes
        end
        give back {windows: spc_o_windows, separator: spc_o_separator, strict_windows: spc_o_strict, allow_device: spc_o_allow_device}
    end

    to _spc_options_safe(options)
        set spc_os_ok to yes
        set spc_os_value to nothing
        try
            set spc_os_value to _spc_options(options)
        catch spc_os_error
            set spc_os_ok to no
        end
        if not spc_os_ok then
            give back {ok: no, value: nothing, error: {code: "invalid_option", message: "options are invalid"}}
        end
        give back {ok: yes, value: spc_os_value, error: nothing}
    end

    to _spc_is_letter(value)
        if length(value) is not 1 then
            give back no
        end
        if text.index_of(SPC_LETTERS, value) is nothing then
            give back no
        end
        give back yes
    end

    to _spc_drive_length(value)
        if length(value) >= 2 then
            if text.slice(value, 1, 1) is ":" then
                if _spc_is_letter(text.slice(value, 0, 1)) then
                    give back 2
                end
            end
        end
        give back 0
    end

    // Bounded-memory ASCII-only fold. ASCII-only input takes the native
    // lowercase path. Mixed input rewrites each of the 26 ASCII uppercase
    // letters with native literal replacement, which preserves every non-ASCII
    // code point byte-for-byte and uses O(n) memory with no piece arrays or
    // per-character interpreter loops.
    to _spc_ascii_fold(value)
        if length(value) is 0 then
            give back ""
        end
        if not regex_is_match(value, "[^\\x00-\\x7F]") then
            give back text.lowercase(value)
        end
        if not regex_is_match(value, "[A-Z]") then
            give back value
        end
        set spc_af_out to value
        set spc_af_index to 0
        while spc_af_index < 26
            set spc_af_lower to text.slice(SPC_LETTERS, spc_af_index, 1)
            set spc_af_upper to text.slice(SPC_LETTERS, 26 + spc_af_index, 1)
            // Only allocate a replacement pass for uppercase letters that are
            // actually present in the mixed ASCII/non-ASCII input.
            if text.index_of(spc_af_out, spc_af_upper) is not nothing then
                set spc_af_out to text.replace(spc_af_out, spc_af_upper, spc_af_lower)
            end
            set spc_af_index to spc_af_index + 1
        end
        give back spc_af_out
    end

    to _spc_windows_reserved(base)
        for each spc_wr_name in ["con", "prn", "aux", "nul", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8", "com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9", "com¹", "com²", "com³", "lpt¹", "lpt²", "lpt³", "conin$", "conout$", "clock$"]
            if base is spc_wr_name then
                give back yes
            end
        end
        give back no
    end

    // Returns yes when a component exceeds the NTFS 255 UTF-16 code-unit
    // limit. ASCII components up to 127 units are trivially safe; longer
    // components only pay for a scalar scan when non-ASCII text is present.
    to _spc_windows_component_too_long(component)
        set spc_wctl_length to length(component)
        if spc_wctl_length > SPC_MAX_WINDOWS_COMPONENT_UNITS then
            give back yes
        end
        if spc_wctl_length <= 127 then
            give back no
        end
        if length(bytes_from_text(component)) is spc_wctl_length then
            give back no
        end
        set spc_wctl_units to 0
        set spc_wctl_index to 0
        while spc_wctl_index < spc_wctl_length
            set spc_wctl_char to text.slice(component, spc_wctl_index, 1)
            if length(bytes_from_text(spc_wctl_char)) is 4 then
                set spc_wctl_units to spc_wctl_units + 2
            else
                set spc_wctl_units to spc_wctl_units + 1
            end
            if spc_wctl_units > SPC_MAX_WINDOWS_COMPONENT_UNITS then
                give back yes
            end
            set spc_wctl_index to spc_wctl_index + 1
        end
        give back no
    end

    // Returns "" for a safe NTFS component, otherwise a stable problem code.
    to _spc_windows_component_problem(component)
        if _spc_windows_component_too_long(component) then
            give back "component_too_long"
        end
        if text.index_of(component, ":") is not nothing then
            give back "alternate_data_stream"
        end
        if regex_is_match(component, "[\\x00-\\x1f\\x7f*?<>|\"]") then
            give back "illegal_character"
        end
        if text.ends_with(component, ".") or text.ends_with(component, " ") then
            give back "trailing_dot_or_space"
        end
        if component is "." or component is ".." then
            give back "degenerate_component"
        end
        set spc_wcp_base to component
        set spc_wcp_dot to text.index_of(component, ".")
        if spc_wcp_dot is not nothing then
            set spc_wcp_base to text.slice(component, 0, spc_wcp_dot)
        end
        // No reserved device name is longer than 7 characters; skip folding
        // arbitrarily large ordinary components.
        if length(spc_wcp_base) <= 7 then
            if _spc_windows_reserved(_spc_ascii_fold(spc_wcp_base)) then
                give back "reserved_device_name"
            end
        end
        give back ""
    end

    to _spc_windows_problem(parsed, resolved, options)
        if parsed.device is not "" then
            set spc_wp_device_problem to _spc_windows_component_problem(parsed.device)
            if spc_wp_device_problem is not "" then
                give back spc_wp_device_problem
            end
        end
        set spc_wp_is_device to parsed.namespace is "device" or parsed.device is not ""
        if parsed.namespace is "extended" and not parsed.drive and not parsed.unc then
            set spc_wp_is_device to yes
        end
        if spc_wp_is_device and not options.allow_device then
            give back "device_namespace"
        end
        set spc_wp_index to 0
        for each spc_wp_segment in resolved.segments
            if spc_wp_index < parsed.locked or (spc_wp_segment is not "" and spc_wp_segment is not "." and spc_wp_segment is not "..") then
                set spc_wp_segment_problem to _spc_windows_component_problem(spc_wp_segment)
                if spc_wp_segment_problem is not "" then
                    give back spc_wp_segment_problem
                end
            end
            set spc_wp_index to spc_wp_index + 1
        end
        give back ""
    end

    to _spc_strict_validate(parsed, components, segments, options)
        if options.strict_windows and parsed.windows then
            if length(segments) > SPC_MAX_STRICT_COMPONENTS then
                _spc_fail("component_limit", "strict Windows validation allows at most " + to_text(SPC_MAX_STRICT_COMPONENTS) + " components")
            end
            set spc_sv_problem to _spc_windows_problem(parsed, {components: components, segments: segments}, options)
            if spc_sv_problem is not "" then
                _spc_fail("unsafe_component", "Windows path contains an unsafe component (" + spc_sv_problem + ")")
            end
        end
    end

    to _spc_filter_validation_components(segments)
        set spc_fvc_result to []
        for each spc_fvc_segment in segments
            if spc_fvc_segment is not "" and spc_fvc_segment is not "." and spc_fvc_segment is not ".." then
                append("spc_fvc_result", spc_fvc_segment)
            end
        end
        give back spc_fvc_result
    end

    to _spc_first_component_problem(components)
        for each spc_fcp_component in components
            // Leading relative parent components are legitimate unresolved
            // components; locked UNC/root slots are validated separately.
            if spc_fcp_component is not ".." then
                set spc_fcp_problem to _spc_windows_component_problem(spc_fcp_component)
                if spc_fcp_problem is not "" then
                    give back spc_fcp_problem
                end
            end
        end
        give back ""
    end

    // Counts leading "/" characters in linear native work so a multi-megabyte
    // separator flood cannot trigger quadratic slicing or repeated prefix scans.
    to _spc_leading_slashes(value)
        if not text.starts_with(value, "/") then
            give back 0
        end
        if not text.starts_with(value, "//") then
            give back 1
        end
        set spc_ls_remainder to regex_replace(value, "^/+", "")
        give back length(value) - length(spc_ls_remainder)
    end

    to _spc_head_nonempty(value)
        set spc_hn_length to length(value)
        set spc_hn_index to _spc_leading_slashes(value)
        if spc_hn_index >= spc_hn_length then
            give back {found: no, head: "", rest: ""}
        end
        set spc_hn_work to text.slice(value, spc_hn_index, spc_hn_length - spc_hn_index)
        set spc_hn_slash to text.index_of(spc_hn_work, "/")
        if spc_hn_slash is nothing then
            give back {found: yes, head: spc_hn_work, rest: ""}
        end
        give back {found: yes, head: text.slice(spc_hn_work, 0, spc_hn_slash), rest: text.slice(spc_hn_work, spc_hn_slash + 1, length(spc_hn_work) - spc_hn_slash - 1)}
    end

    // Strict head scanner for namespace and UNC grammar. Unlike
    // _spc_head_nonempty this never skips separators, so an empty segment
    // right after //?/, //./, UNC/, or between UNC server and share is
    // rejected instead of being repaired into a valid device/UNC path.
    to _spc_head_strict(value)
        set spc_hs_length to length(value)
        if spc_hs_length is 0 then
            give back {found: no, head: "", rest: ""}
        end
        if text.starts_with(value, "/") then
            give back {found: no, head: "", rest: ""}
        end
        set spc_hs_slash to text.index_of(value, "/")
        if spc_hs_slash is nothing then
            give back {found: yes, head: value, rest: ""}
        end
        if spc_hs_slash is 0 then
            give back {found: no, head: "", rest: ""}
        end
        give back {found: yes, head: text.slice(value, 0, spc_hs_slash), rest: text.slice(value, spc_hs_slash + 1, spc_hs_length - spc_hs_slash - 1)}
    end

    to _spc_parse(source, options)
        set spc_p_windows to options.windows
        set spc_p_separator to options.separator
        if spc_p_separator is "" then
            if spc_p_windows then
                set spc_p_separator to "\\"
            else
                set spc_p_separator to "/"
            end
        end
        if not spc_p_windows then
            set spc_p_absolute to text.starts_with(source, "/")
            set spc_p_prefix to ""
            if spc_p_absolute then
                set spc_p_prefix to "/"
            end
            give back {windows: no, absolute: spc_p_absolute, drive: no, unc: no, device: "", rooted: spc_p_absolute, prefix: spc_p_prefix, body: source, separator: "/", locked: 0, root: [], malformed: no, prefix_ends_separator: spc_p_absolute, namespace: "posix"}
        end
        set spc_p_work to text.replace(source, "\\", "/")
        set spc_p_lead to _spc_leading_slashes(spc_p_work)
        if spc_p_lead > 2 and spc_p_lead < length(spc_p_work) then
            set spc_p_next to text.slice(spc_p_work, spc_p_lead, 1)
            if spc_p_next is "?" or spc_p_next is "." then
                give back {windows: yes, absolute: yes, drive: no, unc: no, device: "", rooted: no, prefix: "", body: "", separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: no, namespace: "malformed"}
            end
        end
        if length(spc_p_work) >= 2 then
            if text.slice(spc_p_work, 0, 2) is "//" then
                // A lone "//?" without the namespace separator is a malformed
                // root, not a UNC server named "?".
                if length(spc_p_work) >= 3 then
                    if text.slice(spc_p_work, 2, 1) is "?" then
                        if length(spc_p_work) < 4 then
                            give back {windows: yes, absolute: yes, drive: no, unc: no, device: "", rooted: no, prefix: "", body: "", separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: no, namespace: "malformed"}
                        end
                        if text.slice(spc_p_work, 3, 1) is not "/" then
                            give back {windows: yes, absolute: yes, drive: no, unc: no, device: "", rooted: no, prefix: "", body: "", separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: no, namespace: "malformed"}
                        end
                    end
                end
                set spc_p_rest to text.slice(spc_p_work, 2, length(spc_p_work) - 2)
                if length(spc_p_rest) >= 2 then
                    if text.slice(spc_p_rest, 0, 2) is "?/" or text.slice(spc_p_rest, 0, 2) is "./" then
                        set spc_p_ns_char to text.slice(spc_p_rest, 0, 1)
                        set spc_p_ns_prefix to spc_p_separator + spc_p_separator + spc_p_ns_char
                        set spc_p_ns_kind to "device"
                        if spc_p_ns_char is "?" then
                            set spc_p_ns_kind to "extended"
                        end
                        set spc_p_rest to text.slice(spc_p_rest, 2, length(spc_p_rest) - 2)
                        // Empty namespace roots and separator floods like
                        // //?//C:/x or //.//pipe/name are malformed, never
                        // normalized into valid device/extended paths.
                        if spc_p_rest is "" or text.starts_with(spc_p_rest, "/") then
                            give back {windows: yes, absolute: yes, drive: no, unc: no, device: "", rooted: no, prefix: "", body: "", separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: no, namespace: "malformed"}
                        end
                        if length(spc_p_rest) is 3 then
                            if _spc_ascii_fold(spc_p_rest) is "unc" then
                                give back {windows: yes, absolute: yes, drive: no, unc: yes, device: "", rooted: no, prefix: spc_p_ns_prefix + spc_p_separator + "UNC" + spc_p_separator, body: "", separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: yes, namespace: spc_p_ns_kind}
                            end
                        end
                        if length(spc_p_rest) >= 4 then
                            if _spc_ascii_fold(text.slice(spc_p_rest, 0, 4)) is "unc/" then
                                set spc_p_ns_prefix to spc_p_ns_prefix + spc_p_separator + "UNC"
                                set spc_p_rest to text.slice(spc_p_rest, 4, length(spc_p_rest) - 4)
                                if spc_p_rest is "" or text.starts_with(spc_p_rest, "/") then
                                    give back {windows: yes, absolute: yes, drive: no, unc: yes, device: "", rooted: no, prefix: spc_p_ns_prefix + spc_p_separator, body: spc_p_rest, separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: yes, namespace: spc_p_ns_kind}
                                end
                                set spc_p_server to _spc_head_strict(spc_p_rest)
                                if spc_p_server.found then
                                    set spc_p_share to _spc_head_strict(spc_p_server.rest)
                                else
                                    set spc_p_share to {found: no, head: "", rest: ""}
                                end
                                if not spc_p_server.found or not spc_p_share.found then
                                    give back {windows: yes, absolute: yes, drive: no, unc: yes, device: "", rooted: no, prefix: spc_p_ns_prefix + spc_p_separator, body: spc_p_rest, separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: yes, namespace: spc_p_ns_kind}
                                end
                                give back {windows: yes, absolute: yes, drive: no, unc: yes, device: "", rooted: no, prefix: spc_p_ns_prefix + spc_p_separator, body: spc_p_share.rest, separator: spc_p_separator, locked: 2, root: [spc_p_server.head, spc_p_share.head], malformed: no, prefix_ends_separator: yes, namespace: spc_p_ns_kind}
                            end
                        end
                        if _spc_drive_length(spc_p_rest) is 2 then
                            set spc_p_drive_prefix to spc_p_ns_prefix + spc_p_separator + text.slice(spc_p_rest, 0, 2)
                            set spc_p_drive_body to text.slice(spc_p_rest, 2, length(spc_p_rest) - 2)
                            set spc_p_drive_abs to no
                            if length(spc_p_drive_body) > 0 then
                                if text.slice(spc_p_drive_body, 0, 1) is "/" then
                                    set spc_p_drive_abs to yes
                                    set spc_p_drive_body to text.slice(spc_p_drive_body, 1, length(spc_p_drive_body) - 1)
                                end
                            end
                            give back {windows: yes, absolute: spc_p_drive_abs, drive: yes, unc: no, device: "", rooted: no, prefix: spc_p_drive_prefix, body: spc_p_drive_body, separator: spc_p_separator, locked: 0, root: [], malformed: no, prefix_ends_separator: no, namespace: spc_p_ns_kind}
                        end
                        set spc_p_device to _spc_head_strict(spc_p_rest)
                        if not spc_p_device.found then
                            give back {windows: yes, absolute: yes, drive: no, unc: no, device: "", rooted: yes, prefix: spc_p_ns_prefix, body: spc_p_rest, separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: no, namespace: "device"}
                        end
                        give back {windows: yes, absolute: yes, drive: no, unc: no, rooted: yes, device: spc_p_device.head, prefix: spc_p_ns_prefix + spc_p_separator + spc_p_device.head, body: spc_p_device.rest, separator: spc_p_separator, locked: 0, root: [], malformed: no, prefix_ends_separator: no, namespace: "device"}
                    end
                end
                set spc_p_server to _spc_head_nonempty(spc_p_rest)
                if spc_p_server.found then
                    set spc_p_share to _spc_head_nonempty(spc_p_server.rest)
                else
                    set spc_p_share to {found: no, head: "", rest: ""}
                end
                if not spc_p_server.found or not spc_p_share.found then
                    give back {windows: yes, absolute: yes, drive: no, unc: yes, device: "", rooted: no, prefix: spc_p_separator + spc_p_separator, body: spc_p_rest, separator: spc_p_separator, locked: 0, root: [], malformed: yes, prefix_ends_separator: yes, namespace: "unc"}
                end
                give back {windows: yes, absolute: yes, drive: no, unc: yes, device: "", rooted: no, prefix: spc_p_separator + spc_p_separator, body: spc_p_share.rest, separator: spc_p_separator, locked: 2, root: [spc_p_server.head, spc_p_share.head], malformed: no, prefix_ends_separator: yes, namespace: "unc"}
            end
        end
        if _spc_drive_length(spc_p_work) is 2 then
            set spc_p_drive_prefix to text.slice(spc_p_work, 0, 2)
            set spc_p_drive_body to text.slice(spc_p_work, 2, length(spc_p_work) - 2)
            set spc_p_drive_abs to no
            if length(spc_p_drive_body) > 0 then
                if text.slice(spc_p_drive_body, 0, 1) is "/" then
                    set spc_p_drive_abs to yes
                    set spc_p_drive_body to text.slice(spc_p_drive_body, 1, length(spc_p_drive_body) - 1)
                end
            end
            give back {windows: yes, absolute: spc_p_drive_abs, drive: yes, unc: no, device: "", rooted: no, prefix: spc_p_drive_prefix, body: spc_p_drive_body, separator: spc_p_separator, locked: 0, root: [], malformed: no, prefix_ends_separator: no, namespace: "drive"}
        end
        if length(spc_p_work) > 0 then
            if text.slice(spc_p_work, 0, 1) is "/" then
                give back {windows: yes, absolute: yes, drive: no, unc: no, device: "", rooted: yes, prefix: spc_p_separator, body: text.slice(spc_p_work, 1, length(spc_p_work) - 1), separator: spc_p_separator, locked: 0, root: [], malformed: no, prefix_ends_separator: yes, namespace: "rooted"}
            end
        end
        give back {windows: yes, absolute: no, drive: no, unc: no, device: "", rooted: no, prefix: "", body: spc_p_work, separator: spc_p_separator, locked: 0, root: [], malformed: no, prefix_ends_separator: no, namespace: "relative"}
    end

    to _spc_segments(parsed)
        // Pre-scan separator counts before text.split so a multi-megabyte
        // separator flood is rejected without allocating a huge list.
        set spc_s_body to parsed.body
        set spc_s_extra to 0
        if length(spc_s_body) > 0 then
            set spc_s_sep_count to length(spc_s_body) - length(text.replace(spc_s_body, "/", ""))
            set spc_s_extra to spc_s_sep_count + 1
        end
        if length(parsed.root) + spc_s_extra > SPC_MAX_COMPONENTS then
            _spc_fail("component_limit", "path must have at most " + to_text(SPC_MAX_COMPONENTS) + " components")
        end
        set spc_s_segments to []
        for each spc_s_root in parsed.root
            append("spc_s_segments", spc_s_root)
        end
        if length(spc_s_body) > 0 then
            for each spc_s_part in text.split(spc_s_body, "/")
                append("spc_s_segments", spc_s_part)
            end
        end
        give back spc_s_segments
    end

    to _spc_resolve(parsed)
        if parsed.malformed then
            _spc_fail("invalid_path", "malformed root path")
        end
        set spc_r_segments to _spc_segments(parsed)
        set spc_r_fast to yes
        if text.index_of(parsed.body, ".") is not nothing then
            set spc_r_fast to no
        end
        if length(parsed.body) > 0 then
            if text.starts_with(parsed.body, "/") or text.ends_with(parsed.body, "/") or text.index_of(parsed.body, "//") is not nothing then
                set spc_r_fast to no
            end
        end
        if spc_r_fast then
            give back {components: spc_r_segments, dotdot: 0, segments: spc_r_segments}
        end
        set spc_r_stack to collections.deque([])
        set spc_r_dotdot to 0
        set spc_r_index to 0
        for each spc_r_segment in spc_r_segments
            if spc_r_index < parsed.locked then
                set spc_r_stack to collections.push_right(spc_r_stack, spc_r_segment)
            else
                if spc_r_segment is "" or spc_r_segment is "." then
                    set spc_r_segment to ""
                else if spc_r_segment is ".." then
                    if length(spc_r_stack) > parsed.locked then
                        set spc_r_dotdot to spc_r_dotdot + 1
                        if spc_r_dotdot > SPC_MAX_DOTDOT then
                            _spc_fail("dotdot_limit", "path must have at most " + to_text(SPC_MAX_DOTDOT) + " parent components")
                        end
                        set spc_r_popped to collections.pop_right(spc_r_stack)
                        set spc_r_stack to spc_r_popped.deque
                        if spc_r_popped.value is not ".." then
                            set spc_r_segment to ""
                        else
                            set spc_r_stack to collections.push_right(spc_r_stack, spc_r_popped.value)
                            if parsed.absolute then
                                set spc_r_segment to ""
                            end
                        end
                    else if parsed.absolute then
                        set spc_r_segment to ""
                    else
                        set spc_r_dotdot to spc_r_dotdot + 1
                        if spc_r_dotdot > SPC_MAX_DOTDOT then
                            _spc_fail("dotdot_limit", "path must have at most " + to_text(SPC_MAX_DOTDOT) + " parent components")
                        end
                    end
                end
                if spc_r_segment is not "" then
                    if length(spc_r_stack) >= SPC_MAX_COMPONENTS then
                        _spc_fail("component_limit", "path must have at most " + to_text(SPC_MAX_COMPONENTS) + " components")
                    end
                    set spc_r_stack to collections.push_right(spc_r_stack, spc_r_segment)
                end
            end
            set spc_r_index to spc_r_index + 1
        end
        set spc_r_components to []
        while length(spc_r_stack) > 0
            set spc_r_popped to collections.pop_left(spc_r_stack)
            set spc_r_stack to spc_r_popped.deque
            append("spc_r_components", spc_r_popped.value)
        end
        give back {components: spc_r_components, dotdot: spc_r_dotdot, segments: spc_r_segments}
    end

    to _spc_build(parsed, components)
        set spc_b_joined to text.join(components, parsed.separator)
        if parsed.drive then
            if parsed.absolute then
                if spc_b_joined is "" then
                    give back parsed.prefix + parsed.separator
                end
                give back parsed.prefix + parsed.separator + spc_b_joined
            end
            if spc_b_joined is "" then
                give back parsed.prefix
            end
            give back parsed.prefix + spc_b_joined
        end
        if parsed.absolute then
            if spc_b_joined is "" then
                give back parsed.prefix
            end
            if parsed.prefix_ends_separator then
                give back parsed.prefix + spc_b_joined
            end
            give back parsed.prefix + parsed.separator + spc_b_joined
        end
        if spc_b_joined is "" then
            give back "."
        end
        give back spc_b_joined
    end

    to clean_path(path, options)
        set spc_c_options to _spc_options(options)
        set spc_c_source to _spc_text(path, "path")
        set spc_c_parsed to _spc_parse(spc_c_source, spc_c_options)
        set spc_c_resolved to _spc_resolve(spc_c_parsed)
        _spc_strict_validate(spc_c_parsed, spc_c_resolved.components, spc_c_resolved.segments, spc_c_options)
        set spc_c_result to _spc_build(spc_c_parsed, spc_c_resolved.components)
        if length(spc_c_result) > SPC_MAX_TEXT_LENGTH then
            _spc_fail("text_limit", "cleaned path must be at most " + to_text(SPC_MAX_TEXT_LENGTH) + " characters")
        end
        give back spc_c_result
    end

    to _spc_known_code(message)
        set spc_kc_message to to_text(message)
        set spc_kc_marker to "sys_path_clean: ["
        set spc_kc_index to text.index_of(spc_kc_message, spc_kc_marker)
        if spc_kc_index is nothing then
            give back "clean_failed"
        end
        set spc_kc_tail to text.slice(spc_kc_message, spc_kc_index, length(spc_kc_message) - spc_kc_index)
        for each spc_kc_known in ["invalid_type", "invalid_option", "nul_byte", "text_limit", "component_limit", "dotdot_limit", "invalid_path", "unsafe_component"]
            if text.starts_with(spc_kc_tail, spc_kc_marker + spc_kc_known + "]") then
                give back spc_kc_known
            end
        end
        give back "clean_failed"
    end

    to clean_path_safe(path, options)
        if not is_text(path) then
            give back {ok: no, value: nothing, error: {code: "invalid_type", message: "path must be text"}}
        end
        if length(path) > SPC_MAX_TEXT_LENGTH then
            give back {ok: no, value: nothing, error: {code: "text_limit", message: "path is too long"}}
        end
        if text.index_of(path, "\u0000") is not nothing then
            give back {ok: no, value: nothing, error: {code: "nul_byte", message: "path must not contain NUL bytes"}}
        end
        set spc_cs_options_ok to yes
        try
            set spc_cs_options_checked to _spc_options(options)
        catch spc_cs_option_problem
            set spc_cs_options_ok to no
        end
        if not spc_cs_options_ok then
            give back {ok: no, value: nothing, error: {code: "invalid_option", message: "options are invalid"}}
        end
        set spc_cs_ok to yes
        set spc_cs_value to nothing
        set spc_cs_code to "clean_failed"
        set spc_cs_message to "path could not be cleaned"
        try
            try
                set spc_cs_value to clean_path(path, spc_cs_options_checked)
            catch error of Runtime
                set spc_cs_ok to no
                set spc_cs_message to _spc_error_message(error)
                set spc_cs_code to _spc_known_code(error.message)
            end
        catch spc_cs_outer
            set spc_cs_ok to no
            set spc_cs_value to nothing
            set spc_cs_code to "clean_failed"
            set spc_cs_message to "path could not be cleaned"
        end
        if spc_cs_ok then
            give back {ok: yes, value: spc_cs_value, error: nothing}
        end
        give back {ok: no, value: nothing, error: {code: spc_cs_code, message: spc_cs_message}}
    end

    to clean_path_result(path, options)
        give back clean_path_safe(path, options)
    end

    to is_absolute(path, options)
        set spc_a_options to _spc_options(options)
        set spc_a_source to _spc_text(path, "path")
        set spc_a_parsed to _spc_parse(spc_a_source, spc_a_options)
        if spc_a_parsed.malformed then
            _spc_fail("invalid_path", "malformed root path")
        end
        set spc_a_resolved to _spc_resolve(spc_a_parsed)
        if spc_a_options.strict_windows and spc_a_parsed.windows then
            _spc_strict_validate(spc_a_parsed, spc_a_resolved.components, spc_a_resolved.segments, spc_a_options)
        end
        give back spc_a_parsed.absolute
    end

    to split_path(path, options)
        set spc_sp_options to _spc_options(options)
        set spc_sp_source to _spc_text(path, "path")
        set spc_sp_parsed to _spc_parse(spc_sp_source, spc_sp_options)
        if spc_sp_parsed.malformed then
            _spc_fail("invalid_path", "malformed root path")
        end
        set spc_sp_segments to _spc_segments(spc_sp_parsed)
        set spc_sp_result to []
        set spc_sp_dotdot to 0
        set spc_sp_index to 0
        for each spc_sp_segment in spc_sp_segments
            if spc_sp_index < spc_sp_parsed.locked then
                append("spc_sp_result", spc_sp_segment)
            else
                if spc_sp_segment is not "" then
                    if spc_sp_segment is ".." then
                        set spc_sp_dotdot to spc_sp_dotdot + 1
                        if spc_sp_dotdot > SPC_MAX_DOTDOT then
                            _spc_fail("dotdot_limit", "path must have at most " + to_text(SPC_MAX_DOTDOT) + " parent components")
                        end
                    end
                    append("spc_sp_result", spc_sp_segment)
                end
            end
            set spc_sp_index to spc_sp_index + 1
        end
        if spc_sp_options.strict_windows and spc_sp_parsed.windows then
            set spc_sp_val_components to _spc_filter_validation_components(spc_sp_result)
            _spc_strict_validate(spc_sp_parsed, spc_sp_val_components, spc_sp_segments, spc_sp_options)
        end
        give back spc_sp_result
    end

    to path_components(path, options)
        set spc_pc_options to _spc_options(options)
        set spc_pc_source to _spc_text(path, "path")
        set spc_pc_parsed to _spc_parse(spc_pc_source, spc_pc_options)
        set spc_pc_resolved to _spc_resolve(spc_pc_parsed)
        _spc_strict_validate(spc_pc_parsed, spc_pc_resolved.components, spc_pc_resolved.segments, spc_pc_options)
        give back spc_pc_resolved.components
    end

    to join_paths(parts, options)
        if not is_list(parts) then
            _spc_fail("invalid_type", "parts must be a list of text values")
        end
        if length(parts) > SPC_MAX_COMPONENTS then
            _spc_fail("component_limit", "parts must have at most " + to_text(SPC_MAX_COMPONENTS) + " entries")
        end
        set spc_j_options to _spc_options(options)
        set spc_j_separator to spc_j_options.separator
        if spc_j_separator is "" then
            if spc_j_options.windows then
                set spc_j_separator to "\\"
            else
                set spc_j_separator to "/"
            end
        end
        set spc_j_checked to []
        set spc_j_total to 0
        for each spc_j_part in parts
            set spc_j_part_text to _spc_text(spc_j_part, "path part")
            if spc_j_part_text is not "" then
                set spc_j_total to spc_j_total + length(spc_j_part_text)
                if length(spc_j_checked) > 0 then
                    set spc_j_total to spc_j_total + length(spc_j_separator)
                end
                if spc_j_total > SPC_MAX_TEXT_LENGTH then
                    _spc_fail("text_limit", "joined path must be at most " + to_text(SPC_MAX_TEXT_LENGTH) + " characters")
                end
                append("spc_j_checked", spc_j_part_text)
            end
        end
        if length(spc_j_checked) is 0 then
            give back ""
        end
        set spc_j_joined to text.join(spc_j_checked, spc_j_separator)
        if spc_j_joined is "" then
            give back ""
        end
        give back clean_path(spc_j_joined, spc_j_options)
    end

    to _spc_result_error(code, message)
        give back {ok: no, value: nothing, error: {code: code, message: message}}
    end

    to _spc_windows_identity(parsed)
        if parsed.drive then
            give back "drive:" + parsed.prefix
        end
        if parsed.unc then
            set spc_wi_roots to ""
            if length(parsed.root) >= 2 then
                set spc_wi_roots to parsed.root[0] + "/" + parsed.root[1]
            end
            give back "unc:" + parsed.prefix + ":" + spc_wi_roots
        end
        if parsed.namespace is "device" or parsed.namespace is "extended" then
            give back "namespace:" + parsed.prefix
        end
        if parsed.rooted then
            give back "rooted:" + parsed.separator
        end
        give back "relative:" + parsed.separator
    end

    // Lexically confines a path to an absolute root without consulting the
    // filesystem. Prefer canonical_path_within / clean_path_within for security
    // containment; these explicit lexical helpers are for pure path algebra.
    to _spc_lexical_within_impl(path, root, options)
        set spc_wr_option_result to _spc_options_safe(options)
        if not spc_wr_option_result.ok then
            give back _spc_result_error("invalid_option", "options are invalid")
        end
        set spc_wr_options to spc_wr_option_result.value
        if spc_wr_options.windows then
            set spc_wr_options to {windows: yes, separator: spc_wr_options.separator, strict_windows: yes, allow_device: spc_wr_options.allow_device}
        end
        set spc_wr_root_result to clean_path_safe(root, spc_wr_options)
        if not spc_wr_root_result.ok then
            give back _spc_result_error("invalid_root", "root must be a valid path")
        end
        set spc_wr_root to spc_wr_root_result.value
        if not is_absolute(spc_wr_root, spc_wr_options) then
            give back _spc_result_error("invalid_root", "root must be absolute")
        end
        set spc_wr_path_result to clean_path_safe(path, spc_wr_options)
        if not spc_wr_path_result.ok then
            give back spc_wr_path_result
        end
        set spc_wr_path to spc_wr_path_result.value
        set spc_wr_parsed_root to _spc_parse(spc_wr_root, spc_wr_options)
        set spc_wr_separator to spc_wr_parsed_root.separator
        set spc_wr_candidate to spc_wr_path
        if not is_absolute(spc_wr_path, spc_wr_options) then
            set spc_wr_joined to spc_wr_root
            if not text.ends_with(spc_wr_root, spc_wr_separator) then
                set spc_wr_joined to spc_wr_joined + spc_wr_separator
            end
            set spc_wr_joined to spc_wr_joined + spc_wr_path
            if length(spc_wr_joined) > SPC_MAX_TEXT_LENGTH then
                give back _spc_result_error("text_limit", "joined path is too long")
            end
            try
                try
                    set spc_wr_candidate to clean_path(spc_wr_joined, spc_wr_options)
                catch error of Runtime
                    give back _spc_result_error(_spc_known_code(error.message), _spc_error_message(error))
                end
            catch spc_wr_outer
                give back _spc_result_error("clean_failed", "path could not be cleaned")
            end
        end
        set spc_wr_parsed_candidate to _spc_parse(spc_wr_candidate, spc_wr_options)
        set spc_wr_root_cmp to spc_wr_root
        set spc_wr_candidate_cmp to spc_wr_candidate
        if spc_wr_parsed_root.windows then
            if _spc_windows_identity(spc_wr_parsed_root) is not _spc_windows_identity(spc_wr_parsed_candidate) then
                give back _spc_result_error("outside_root", "path escapes root")
            end
            // Containment comparison is case-sensitive by default: no
            // filesystem case-sensitivity knowledge is available here.
        end
        if spc_wr_candidate_cmp is spc_wr_root_cmp then
            give back {ok: yes, value: spc_wr_candidate, error: nothing}
        end
        set spc_wr_prefix to spc_wr_root_cmp
        if not text.ends_with(spc_wr_prefix, spc_wr_separator) then
            set spc_wr_prefix to spc_wr_prefix + spc_wr_separator
        end
        if text.starts_with(spc_wr_candidate_cmp, spc_wr_prefix) then
            give back {ok: yes, value: spc_wr_candidate, error: nothing}
        end
        give back _spc_result_error("outside_root", "path escapes root")
    end

    to lexical_path_within(path, root, options)
        set spc_cw_ok to yes
        set spc_cw_value to nothing
        set spc_cw_code to "clean_failed"
        set spc_cw_message to "path could not be contained"
        try
            try
                set spc_cw_value to _spc_lexical_within_impl(path, root, options)
            catch error of Runtime
                set spc_cw_ok to no
                set spc_cw_message to _spc_error_message(error)
                set spc_cw_code to _spc_known_code(error.message)
            end
        catch spc_cw_outer
            set spc_cw_ok to no
            set spc_cw_value to nothing
            set spc_cw_code to "clean_failed"
            set spc_cw_message to "path could not be contained"
        end
        if spc_cw_ok then
            give back spc_cw_value
        end
        give back _spc_result_error(spc_cw_code, spc_cw_message)
    end

    to lexical_within_root(path, root, options)
        set spc_lwr_result to lexical_path_within(path, root, options)
        give back spc_lwr_result.ok
    end

    to lexical_contained(path, root, options)
        give back lexical_within_root(path, root, options)
    end

    to _spc_realpath_safe(value)
        set spc_rp_result to nothing
        try
            set spc_rp_result to to_text(path.realpath(value))
        catch spc_rp_error
            set spc_rp_result to nothing
        end
        if not is_text(spc_rp_result) or spc_rp_result is "" then
            give back nothing
        end
        give back spc_rp_result
    end

    // Classifies only missing-path / non-directory Io failures as "missing".
    // Redblue surfaces Io failures as a typed Io record whose message embeds
    // the numeric raw OS code as a trailing "(os error N)" on every platform.
    // Only the trailing suffix is trusted: attacker-influenced path text can
    // contain a fake "(os error 2)" or English phrase earlier in the message.
    // Any other/unparseable error fails closed as "error".
    to _spc_io_missing_message(message)
        set spc_imm_message to to_text(message)
        set spc_imm_code_text to regex.capture(spc_imm_message, "\\(os error ([0-9]+)\\)$", 1)
        if spc_imm_code_text is not nothing then
            if length(spc_imm_code_text) > 9 then
                give back no
            end
            set spc_imm_code to to_number(spc_imm_code_text)
            // POSIX: ENOENT=2, ENOTDIR=20.
            // Windows: ERROR_FILE_NOT_FOUND=2, ERROR_PATH_NOT_FOUND=3,
            // ERROR_DIRECTORY=267 (plus ENOTDIR-compatible 20).
            if spc_imm_code is 2 or spc_imm_code is 3 or spc_imm_code is 20 or spc_imm_code is 267 then
                give back yes
            end
            give back no
        end
        // Tight fallback only for hosts whose Io message omits the numeric
        // suffix: the entire message (with an optional "path: " prefix) must
        // be exactly one of the known missing-path phrases. Substring matches
        // are rejected so attacker-controlled path prefixes cannot spoof an
        // EACCES/ELOOP/EIO failure into a missing tail.
        set spc_imm_folded to _spc_ascii_fold(spc_imm_message)
        for each spc_imm_phrase in ["no such file or directory", "not a directory", "cannot find the path specified", "cannot find the file specified", "the directory name is invalid"]
            if spc_imm_folded is spc_imm_phrase or spc_imm_folded is "path: " + spc_imm_phrase then
                give back yes
            end
        end
        give back no
    end

    // Three-way lstat result. Only ENOENT/ENOTDIR (and Windows missing /
    // non-directory codes) mean "does not exist"; any other error (EACCES,
    // ELOOP, ENAMETOOLONG, EIO, ...) fails closed.
    to _spc_lstat_status(value)
        set spc_ls_result to nothing
        try
            set spc_ls_result to path.lstat(value)
        catch error of Io
            if _spc_io_missing_message(error.message) then
                give back {status: "missing", value: nothing}
            end
            give back {status: "error", value: nothing}
        end
        if not is_record(spc_ls_result) then
            give back {status: "error", value: nothing}
        end
        give back {status: "exists", value: spc_ls_result}
    end

    to _spc_canonical_fail(reason)
        give back {ok: no, value: nothing, reason: reason}
    end

    to _spc_canonical_separator(value, fallback)
        set spc_cs_has_slash to text.index_of(value, "/") is not nothing
        set spc_cs_has_backslash to text.index_of(value, "\\") is not nothing
        if spc_cs_has_slash and not spc_cs_has_backslash then
            give back "/"
        end
        if spc_cs_has_backslash and not spc_cs_has_slash then
            give back "\\"
        end
        if spc_cs_has_slash then
            give back "/"
        end
        if spc_cs_has_backslash then
            give back "\\"
        end
        give back fallback
    end

    // Resolves existing prefixes through the host filesystem. The root prefix
    // is always attempted (never the drive-relative "C:" spelling), and any
    // non-existing tail is appended lexically. Symlinks, junctions, and
    // reparse points are resolved by realpath; unresolvable/broken links fail
    // closed.
    to _spc_canonicalize(value, options)
        if length(value) > SPC_MAX_CANONICAL_TEXT_LENGTH then
            give back _spc_canonical_fail("text_limit")
        end
        set spc_cn_parsed to _spc_parse(value, options)
        if spc_cn_parsed.malformed or not spc_cn_parsed.absolute then
            give back _spc_canonical_fail("not_absolute")
        end
        set spc_cn_sep to spc_cn_parsed.separator
        set spc_cn_base to spc_cn_parsed.prefix
        if length(spc_cn_parsed.root) > 0 then
            if not text.ends_with(spc_cn_base, spc_cn_sep) then
                set spc_cn_base to spc_cn_base + spc_cn_sep
            end
            set spc_cn_base to spc_cn_base + text.join(spc_cn_parsed.root, spc_cn_sep)
        end
        if not text.ends_with(spc_cn_base, spc_cn_sep) then
            set spc_cn_base to spc_cn_base + spc_cn_sep
        end
        if length(spc_cn_base) > SPC_MAX_CANONICAL_TEXT_LENGTH then
            give back _spc_canonical_fail("text_limit")
        end
        set spc_cn_parts to []
        if length(spc_cn_parsed.body) > 0 then
            for each spc_cn_part in text.split(spc_cn_parsed.body, "/")
                if spc_cn_part is not "" then
                    append("spc_cn_parts", spc_cn_part)
                end
            end
        end
        if length(spc_cn_parsed.root) + length(spc_cn_parts) > SPC_MAX_CANONICAL_COMPONENTS then
            give back _spc_canonical_fail("component_limit")
        end
        // Resolve the base root once, then walk each component incrementally
        // from root to leaf. No cumulative prefix list is materialized.
        set spc_cn_base_status to _spc_lstat_status(spc_cn_base)
        if spc_cn_base_status.status is not "exists" then
            give back _spc_canonical_fail("io_error")
        end
        set spc_cn_result to _spc_realpath_safe(spc_cn_base)
        if spc_cn_result is nothing then
            give back _spc_canonical_fail("unresolvable")
        end
        set spc_cn_out_sep to _spc_canonical_separator(spc_cn_result, spc_cn_sep)
        set spc_cn_missing to no
        set spc_cn_tail to collections.deque([])
        for each spc_cn_rem in spc_cn_parts
            if spc_cn_rem is not "." then
                if spc_cn_rem is ".." then
                    if length(spc_cn_tail) > 0 then
                        set spc_cn_popped to collections.pop_right(spc_cn_tail)
                        set spc_cn_tail to spc_cn_popped.deque
                    else
                        set spc_cn_parent to spc_cn_result
                        if not text.ends_with(spc_cn_parent, spc_cn_out_sep) then
                            set spc_cn_parent to spc_cn_parent + spc_cn_out_sep
                        end
                        set spc_cn_parent to spc_cn_parent + ".."
                        set spc_cn_parent_real to _spc_realpath_safe(spc_cn_parent)
                        if spc_cn_parent_real is nothing then
                            give back _spc_canonical_fail("unresolvable")
                        end
                        set spc_cn_result to spc_cn_parent_real
                        set spc_cn_out_sep to _spc_canonical_separator(spc_cn_result, spc_cn_sep)
                    end
                else if spc_cn_missing then
                    set spc_cn_tail to collections.push_right(spc_cn_tail, spc_cn_rem)
                else
                    set spc_cn_candidate to spc_cn_result
                    if not text.ends_with(spc_cn_candidate, spc_cn_out_sep) then
                        set spc_cn_candidate to spc_cn_candidate + spc_cn_out_sep
                    end
                    set spc_cn_candidate to spc_cn_candidate + spc_cn_rem
                    if length(spc_cn_candidate) > SPC_MAX_CANONICAL_TEXT_LENGTH then
                        give back _spc_canonical_fail("text_limit")
                    end
                    set spc_cn_candidate_status to _spc_lstat_status(spc_cn_candidate)
                    if spc_cn_candidate_status.status is "exists" then
                        set spc_cn_candidate_real to _spc_realpath_safe(spc_cn_candidate)
                        if spc_cn_candidate_real is nothing then
                            give back _spc_canonical_fail("unresolvable")
                        end
                        set spc_cn_result to spc_cn_candidate_real
                        set spc_cn_out_sep to _spc_canonical_separator(spc_cn_result, spc_cn_sep)
                    else if spc_cn_candidate_status.status is "missing" then
                        set spc_cn_missing to yes
                        set spc_cn_tail to collections.push_right(spc_cn_tail, spc_cn_rem)
                    else
                        give back _spc_canonical_fail("io_error")
                    end
                end
            end
        end
        set spc_cn_final to spc_cn_result
        while length(spc_cn_tail) > 0
            set spc_cn_popped to collections.pop_left(spc_cn_tail)
            set spc_cn_tail to spc_cn_popped.deque
            if not text.ends_with(spc_cn_final, spc_cn_out_sep) then
                set spc_cn_final to spc_cn_final + spc_cn_out_sep
            end
            set spc_cn_final to spc_cn_final + spc_cn_popped.value
            if length(spc_cn_final) > SPC_MAX_CANONICAL_TEXT_LENGTH then
                give back _spc_canonical_fail("text_limit")
            end
        end
        give back {ok: yes, value: spc_cn_final, reason: ""}
    end

    // Advisory filesystem-aware containment check. Returns canonical path
    // strings by resolving existing ancestors through realpath before applying
    // lexical .. semantics, so symlink/.. escapes are evaluated on the real
    // target. This remains check-then-use (TOCTOU): an ancestor can be replaced
    // after the check and before a caller opens the path. It is NOT an
    // authorization primitive or OS sandbox; callers that need atomic
    // containment must open the target and verify the opened descriptor/inode
    // (or use OS fd-relative/openat-style confinement).
    to _spc_canonical_within_impl(path_value, root_value, options)
        set spc_cwi_option_result to _spc_options_safe(options)
        if not spc_cwi_option_result.ok then
            give back _spc_result_error("invalid_option", "options are invalid")
        end
        set spc_cwi_options to spc_cwi_option_result.value
        if spc_cwi_options.windows then
            set spc_cwi_options to {windows: yes, separator: spc_cwi_options.separator, strict_windows: yes, allow_device: spc_cwi_options.allow_device}
        end
        set spc_cwi_root_result to clean_path_safe(root_value, spc_cwi_options)
        if not spc_cwi_root_result.ok then
            give back _spc_result_error("invalid_root", "root must be a valid path")
        end
        if not is_absolute(root_value, spc_cwi_options) then
            give back _spc_result_error("invalid_root", "root must be absolute")
        end
        set spc_cwi_root_parsed to _spc_parse(root_value, spc_cwi_options)
        set spc_cwi_normalized_sep to spc_cwi_root_parsed.separator
        set spc_cwi_path_result to clean_path_safe(path_value, spc_cwi_options)
        if not spc_cwi_path_result.ok then
            give back _spc_result_error(spc_cwi_path_result.error.code, spc_cwi_path_result.error.message)
        end
        set spc_cwi_raw_target to path_value
        if not is_absolute(path_value, spc_cwi_options) then
            set spc_cwi_joined to root_value
            if not text.ends_with(spc_cwi_joined, spc_cwi_normalized_sep) then
                set spc_cwi_joined to spc_cwi_joined + spc_cwi_normalized_sep
            end
            set spc_cwi_joined to spc_cwi_joined + path_value
            if length(spc_cwi_joined) > SPC_MAX_TEXT_LENGTH then
                give back _spc_result_error("text_limit", "joined path is too long")
            end
            set spc_cwi_joined_result to clean_path_safe(spc_cwi_joined, spc_cwi_options)
            if not spc_cwi_joined_result.ok then
                give back _spc_result_error(spc_cwi_joined_result.error.code, spc_cwi_joined_result.error.message)
            end
            set spc_cwi_raw_target to spc_cwi_joined
        end
        set spc_cwi_root_canonical to _spc_canonicalize(root_value, spc_cwi_options)
        if not spc_cwi_root_canonical.ok then
            if spc_cwi_root_canonical.reason is "component_limit" or spc_cwi_root_canonical.reason is "text_limit" then
                give back _spc_result_error(spc_cwi_root_canonical.reason, "root exceeds canonical path limits")
            end
            give back _spc_result_error("invalid_root", "root could not be resolved")
        end
        set spc_cwi_candidate_canonical to _spc_canonicalize(spc_cwi_raw_target, spc_cwi_options)
        if not spc_cwi_candidate_canonical.ok then
            if spc_cwi_candidate_canonical.reason is "component_limit" or spc_cwi_candidate_canonical.reason is "text_limit" then
                give back _spc_result_error(spc_cwi_candidate_canonical.reason, "path exceeds canonical limits")
            end
            give back _spc_result_error("outside_root", "path contains an unresolvable symlink or junction")
        end
        set spc_cwi_root_text to spc_cwi_root_canonical.value
        set spc_cwi_candidate_text to spc_cwi_candidate_canonical.value
        set spc_cwi_sep to _spc_canonical_separator(spc_cwi_root_text, spc_cwi_normalized_sep)
        if spc_cwi_candidate_text is spc_cwi_root_text then
            give back {ok: yes, value: spc_cwi_candidate_text, error: nothing}
        end
        set spc_cwi_prefix to spc_cwi_root_text
        if not text.ends_with(spc_cwi_prefix, spc_cwi_sep) then
            set spc_cwi_prefix to spc_cwi_prefix + spc_cwi_sep
        end
        if text.starts_with(spc_cwi_candidate_text, spc_cwi_prefix) then
            give back {ok: yes, value: spc_cwi_candidate_text, error: nothing}
        end
        give back _spc_result_error("outside_root", "path escapes root through the filesystem")
    end

    to canonical_path_within(path_value, root_value, options)
        set spc_cpw_ok to yes
        set spc_cpw_value to nothing
        set spc_cpw_code to "clean_failed"
        set spc_cpw_message to "path could not be contained"
        try
            try
                set spc_cpw_value to _spc_canonical_within_impl(path_value, root_value, options)
            catch error of Runtime
                set spc_cpw_ok to no
                set spc_cpw_message to _spc_error_message(error)
                set spc_cpw_code to _spc_known_code(error.message)
            end
        catch spc_cpw_outer
            set spc_cpw_ok to no
            set spc_cpw_value to nothing
            set spc_cpw_code to "clean_failed"
            set spc_cpw_message to "path could not be contained"
        end
        if spc_cpw_ok then
            give back spc_cpw_value
        end
        give back _spc_result_error(spc_cpw_code, spc_cpw_message)
    end

    to canonical_within_root(path_value, root_value, options)
        set spc_cwr_result to canonical_path_within(path_value, root_value, options)
        give back spc_cwr_result.ok
    end

    // Default containment names are filesystem-aware and fail closed on
    // symlink escapes or resolution errors. Use explicit lexical_* helpers for
    // pure lexical algebra.
    to clean_path_within(path, root, options)
        give back canonical_path_within(path, root, options)
    end

    to within_root(path, root, options)
        give back canonical_within_root(path, root, options)
    end

    // Explicit NTFS-hostile component validation for Windows paths. Returns a
    // structured result; rejects ADS colons, trailing dots/spaces, and reserved
    // device names (including names with extensions).
    to windows_path_check(path, options)
        set spc_wpc_option_result to _spc_options_safe(options)
        if not spc_wpc_option_result.ok then
            give back _spc_result_error("invalid_option", "options are invalid")
        end
        set spc_wpc_options to spc_wpc_option_result.value
        if not spc_wpc_options.windows then
            give back _spc_result_error("invalid_option", "windows_path_check requires Windows mode")
        end
        set spc_wpc_strict_options to {windows: spc_wpc_options.windows, separator: spc_wpc_options.separator, strict_windows: yes, allow_device: spc_wpc_options.allow_device}
        give back clean_path_safe(path, spc_wpc_strict_options)
    end

    export clean_path, clean_path_safe, clean_path_result, is_absolute, split_path, path_components, join_paths, lexical_path_within, lexical_within_root, lexical_contained, clean_path_within, within_root, canonical_path_within, canonical_within_root, windows_path_check
end
