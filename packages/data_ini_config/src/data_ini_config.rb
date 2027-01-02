// data_ini_config - sectioned INI configuration parser and serializer.
//
// The public surface is parse_ini, get_key, set_key, set_root_key, set_no_value,
// sections, and stringify.
// A parsed configuration is a record with root entries plus ordered section
// records, so lookups never depend on hash iteration order.
//
// Format semantics are modelled on Python configparser (PSF-2.0), the Rust
// ini crate (MIT/Apache-2.0), and Go gopkg.in/ini.v1 (Apache-2.0). The code is
// an original pure Redblue implementation with no FFI or copied source.
module data_ini_config
    constant INI_KIND to "ini_config"
    constant INI_MARKER to "data_ini_config/canonical/v1"
    constant INI_VERSION to "1"
    constant INI_SEAL to "data_ini_config/validated/v1"
    constant INI_MAX_SAFE_NUMBER to 9007199254740992
    constant INI_BOM to bytes.text([239, 187, 191])
    constant INI_DEFAULT_DELIMITERS to "=:"
    constant INI_DEFAULT_COMMENTS to [";", "#"]
    constant INI_MAX_SOURCE_CHARS to 262144
    constant INI_MAX_LINES to 16384
    constant INI_MAX_LINE_CHARS to 65536
    constant INI_MAX_SECTIONS to 1024
    constant INI_MAX_ROOT_KEYS to 2048
    constant INI_MAX_SECTION_KEYS to 2048
    constant INI_MAX_TOTAL_KEYS to 8192
    constant INI_MAX_KEY_CHARS to 2048
    constant INI_MAX_SECTION_NAME_CHARS to 1024
    constant INI_MAX_VALUE_CHARS to 65536
    constant INI_MAX_DELIMITERS to 16
    constant INI_MAX_PREFIXES to 16
    constant INI_MAX_PREFIX_CHARS to 64
    constant INI_MAX_LOOKUP_SEGMENTS to 64
    constant INI_MAX_DOTTED_LOOKUP_CHARS to INI_MAX_KEY_CHARS + INI_MAX_SECTION_NAME_CHARS + 1
    constant INI_MAX_NON_TEXT_DEPTH to 32
    constant INI_MAX_NON_TEXT_NODES to 4096
    constant INI_MAX_ERROR_CHARS to 4096
    constant INI_MAX_OPTIONS to 16
    constant INI_MAX_OPTION_NAME_CHARS to 64
    to _ini_sanitize_error_text(raw)
        if not is_text(raw) then
            give back "invalid INI input"
        end
        set safe_parts to []
        set safe_count to 0
        set safe_index to 0
        set safe_truncated to no
        while safe_index < length(raw)
            if safe_count >= INI_MAX_ERROR_CHARS then
                set safe_truncated to yes
            else
                set safe_char to text.slice(raw, safe_index, 1)
                set safe_bytes to bytes.from_text(safe_char)
                set safe_bad to no
                if length(safe_bytes) is 1 then
                    set safe_b0 to safe_bytes[0]
                    if safe_b0 < 32 or safe_b0 is 127 then
                        set safe_bad to yes
                    end
                else if length(safe_bytes) is 2 then
                    if safe_bytes[0] is 194 and safe_bytes[1] >= 128 and safe_bytes[1] <= 159 then
                        set safe_bad to yes
                    end
                end
                if safe_bad is no then
                    if safe_char is bytes.text([226, 128, 168]) or safe_char is bytes.text([226, 128, 169]) then
                        set safe_bad to yes
                    else if _ini_is_format_control(safe_bytes, 0) then
                        set safe_bad to yes
                    end
                end
                if safe_bad then
                    set safe_parts to push(safe_parts, "?")
                else
                    set safe_parts to push(safe_parts, safe_char)
                end
                set safe_count to safe_count + 1
            end
            set safe_index to safe_index + 1
        end
        set safe_text to text.join(safe_parts, "")
        if safe_truncated then
            give back safe_text + "..."
        end
        give back safe_text
    end
    to _ini_fail(reason)
        // Fail closed through an unconditional catchable runtime failure. The
        // prefixed message is never numeric, so to_number aborts with the
        // package-tagged reason in every runtime configuration without relying
        // on assertions (which may be disabled). The discarded index and
        // division add independent unconditional aborts for lenient hosts.
        set fail_detail to _ini_sanitize_error_text(reason)
        set fail_text to "data_ini_config: " + fail_detail
        set fail_ignored to to_number(fail_text)
        set fail_guard to [][0]
        set fail_divisor to 0
        give back fail_guard + (1 / fail_divisor) + fail_ignored
    end
    to _ini_empty_record()
        give back collections.namedtuple([], [])
    end
    to _ini_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end
    to _ini_coerce_bool(cb_value, cb_label)
        if type_of(cb_value) is "yes/no" then
            give back cb_value
        end
        if is_number(cb_value) then
            if cb_value - cb_value is not 0 then
                _ini_fail(cb_label + " must be a finite boolean value")
            end
            if cb_value is 0 then
                give back no
            end
            if cb_value is 1 then
                give back yes
            end
            _ini_fail(cb_label + " numeric boolean must be 0 or 1")
        end
        if is_text(cb_value) then
            if length(cb_value) > INI_MAX_PREFIX_CHARS then
                _ini_fail(cb_label + " exceeds maximum length")
            end
            set cb_lowered to lowercase(text.trim(cb_value))
            if cb_lowered is "false" or cb_lowered is "no" or cb_lowered is "off" or cb_lowered is "0" or cb_lowered is "" then
                give back no
            end
            if cb_lowered is "true" or cb_lowered is "yes" or cb_lowered is "on" or cb_lowered is "1" then
                give back yes
            end
            _ini_fail(cb_label + " must be a boolean value")
        end
        give back _ini_fail(cb_label + " must be a boolean value")
    end
    to _ini_bool_option(bo_options, bo_key, bo_fallback)
        if not is_record(bo_options) then
            give back bo_fallback
        end
        if not (bo_key is in keys(bo_options)) then
            give back bo_fallback
        end
        set bo_value to collections.field(bo_options, bo_key)
        give back _ini_coerce_bool(bo_value, "option '" + bo_key + "'")
    end
    to _ini_truthy(tr_value)
        if tr_value is nothing then
            give back no
        end
        give back _ini_coerce_bool(tr_value, "include_root")
    end
    to _ini_unique_items(ui_items, ui_item)
        for each ui_existing in ui_items
            if ui_existing is ui_item then
                give back ui_items
            end
        end
        give back push(ui_items, ui_item)
    end
    to _ini_delimiter_list(value)
        set items to []
        if is_list(value) then
            if length(value) > INI_MAX_DELIMITERS then
                _ini_fail("too many delimiters")
            end
            set items to value
        else if is_text(value) then
            if length(value) > INI_MAX_DELIMITERS then
                _ini_fail("too many delimiters")
            end
            set index to 0
            while index < length(value)
                set items to push(items, text.slice(value, index, 1))
                set index to index + 1
            end
        else
            _ini_fail("delimiters must be text or a list")
        end
        set out to []
        for each item in items
            if not is_text(item) then
                _ini_fail("each delimiter must be text")
            end
            if length(item) is not 1 then
                _ini_fail("each delimiter must be a single character")
            end
            if item is bytes.text([0]) then
                _ini_fail("delimiters must not contain NUL bytes")
            end
            if item is "\n" or item is "\r" then
                _ini_fail("delimiters must not be line breaks")
            end
            _ini_reject_unsafe_controls(item, no)
            _ini_reject_unicode_format(item)
            set out to _ini_unique_items(out, item)
        end
        give back out
    end
    to _ini_validate_prefix_text(vpt_item, vpt_inline)
        if vpt_item is "" then
            _ini_fail("comment prefixes must not be empty")
        end
        if length(vpt_item) > INI_MAX_PREFIX_CHARS then
            _ini_fail("comment prefix exceeds maximum length")
        end
        if text.trim(vpt_item) is not vpt_item or text.trim(vpt_item) is "" then
            _ini_fail("comment prefixes must not contain leading or trailing whitespace")
        end
        if text.index_of(vpt_item, bytes.text([0])) is not nothing then
            _ini_fail("comment prefixes must not contain NUL bytes")
        end
        _ini_reject_unsafe_controls(vpt_item, no)
        _ini_reject_unicode_format(vpt_item)
        if text.index_of(vpt_item, "\n") is not nothing then
            _ini_fail("comment prefixes must not contain a newline")
        end
        if text.index_of(vpt_item, "\r") is not nothing then
            _ini_fail("comment prefixes must not contain a carriage return")
        end
        if vpt_inline is yes then
            if text.index_of(vpt_item, "\"") is not nothing then
                _ini_fail("inline comment prefixes must not contain quote characters")
            end
            if text.index_of(vpt_item, "'") is not nothing then
                _ini_fail("inline comment prefixes must not contain quote characters")
            end
        end
        give back vpt_item
    end
    to _ini_prefix_list(value, is_inline)
        if is_list(value) then
            if length(value) > INI_MAX_PREFIXES then
                _ini_fail("too many comment prefixes")
            end
            set out to []
            for each item in value
                if not is_text(item) then
                    _ini_fail("each comment prefix must be text")
                end
                set validated to _ini_validate_prefix_text(item, is_inline)
                set out to _ini_unique_items(out, validated)
            end
            give back out
        end
        if is_text(value) then
            if value is "" then
                give back []
            end
            give back [_ini_validate_prefix_text(value, is_inline)]
        end
        _ini_fail("comment prefixes must be text or a list")
        give back []
    end
    to _ini_validate_option_names(options)
        set vo_names to keys(options)
        if length(vo_names) > INI_MAX_OPTIONS + 1 then
            _ini_fail("too many options")
        end
        for each vo_name in vo_names
            if not is_text(vo_name) then
                _ini_fail("option names must be text")
            end
            if length(vo_name) > INI_MAX_OPTION_NAME_CHARS then
                _ini_fail("option name exceeds maximum length")
            end
            if vo_name is not "delimiters" and vo_name is not "comment_prefixes" and vo_name is not "inline_comment_prefixes" and vo_name is not "allow_no_value" and vo_name is not "strict" and vo_name is not "case_sensitive" and vo_name is not "strip_quotes" and vo_name is not "_ini_inline_comment_trie" then
                _ini_fail("unknown option '" + vo_name + "'")
            end
        end
        give back nothing
    end
    to _ini_normalize_options(options)
        if options is nothing then
            set options to {}
        end
        if not is_record(options) then
            _ini_fail("options must be a record")
        end
        _ini_validate_option_names(options)
        set delimiters to _ini_delimiter_list(_ini_option(options, "delimiters", INI_DEFAULT_DELIMITERS))
        if length(delimiters) is 0 then
            _ini_fail("at least one delimiter is required")
        end
        set comment_prefixes to _ini_prefix_list(_ini_option(options, "comment_prefixes", INI_DEFAULT_COMMENTS), no)
        for each prefix in comment_prefixes
            if starts_with(prefix, "[") then
                _ini_fail("comment prefixes must not shadow section headers")
            end
        end
        set inline_prefixes to _ini_prefix_list(_ini_option(options, "inline_comment_prefixes", []), yes)
        give back {delimiters: delimiters, comment_prefixes: comment_prefixes, inline_comment_prefixes: inline_prefixes, allow_no_value: _ini_bool_option(options, "allow_no_value", no), strict: _ini_bool_option(options, "strict", yes), case_sensitive: _ini_bool_option(options, "case_sensitive", yes), strip_quotes: _ini_bool_option(options, "strip_quotes", no), _ini_inline_comment_trie: _ini_prefix_trie(inline_prefixes)}
    end
    to _ini_copy_list(cl_items)
        give back map(cl_items, to (cl_item) give back cl_item end)
    end
    to _ini_case_name(value, case_sensitive)
        if case_sensitive then
            give back value
        end
        give back lowercase(value)
    end
    to _ini_fold_name(fn_name)
        if not is_text(fn_name) then
            _ini_fail("key must be text")
        end
        give back lowercase(fn_name)
    end
    to _ini_has_prefix(value, prefixes)
        for each prefix in prefixes
            if starts_with(value, prefix) then
                give back yes
            end
        end
        give back no
    end
    to _ini_reject_nul(rn_value)
        if text.index_of(rn_value, bytes.text([0])) is not nothing then
            _ini_fail("text must not contain NUL bytes")
        end
        give back rn_value
    end
    to _ini_reject_controls_policy(rcp_value, rcp_allow_tab, rcp_allow_linebreaks)
        // Explicit single-pass control policy. C0 controls other than TAB are
        // always rejected. TAB requires allow_tab=yes. LF/CR require
        // allow_linebreaks=yes and are never accepted in single-line fields.
        // DEL, C1 controls, and Unicode line separators are always rejected.
        set rcp_bytes to bytes.from_text(rcp_value)
        set rcp_index to 0
        while rcp_index < length(rcp_bytes)
            set rcp_byte to rcp_bytes[rcp_index]
            if rcp_byte is 9 then
                if rcp_allow_tab is no then
                    _ini_fail("text must not contain control characters")
                end
            else if rcp_byte is 10 or rcp_byte is 13 then
                if rcp_allow_linebreaks is no then
                    _ini_fail("text must not contain control characters")
                end
            else if rcp_byte < 32 then
                _ini_fail("text must not contain control characters")
            else if rcp_byte is 127 then
                _ini_fail("text must not contain control characters")
            else if rcp_byte is 194 then
                if rcp_index + 1 < length(rcp_bytes) then
                    set rcp_next to rcp_bytes[rcp_index + 1]
                    if rcp_next >= 128 and rcp_next <= 159 then
                        _ini_fail("text must not contain control characters")
                    end
                end
            else if rcp_byte is 226 then
                if rcp_index + 2 < length(rcp_bytes) then
                    if rcp_bytes[rcp_index + 1] is 128 and (rcp_bytes[rcp_index + 2] is 168 or rcp_bytes[rcp_index + 2] is 169) then
                        _ini_fail("text must not contain Unicode line separators")
                    end
                end
            end
            set rcp_index to rcp_index + 1
        end
        give back rcp_value
    end
    to _ini_reject_unsafe_controls(ruc_value, ruc_allow_tab)
        // Single-line field policy: line breaks are always rejected here.
        give back _ini_reject_controls_policy(ruc_value, ruc_allow_tab, no)
    end
    to _ini_reject_unsafe_controls_source(ruc_value)
        // Whole-source policy: source newlines are allowed (already
        // normalized) and TAB is allowed inside keys, sections, and values.
        give back _ini_reject_controls_policy(ruc_value, yes, yes)
    end
    to _ini_decode_codepoint(data, index)
        // Decode the UTF-8 sequence starting at index into a codepoint.
        // Inputs originate from bytes.from_text, so sequences are valid.
        set dc_n to length(data)
        if index >= dc_n then
            give back -1
        end
        set dc_b0 to data[index]
        if dc_b0 < 128 then
            give back dc_b0
        end
        if dc_b0 >= 194 and dc_b0 <= 223 then
            if index + 1 >= dc_n then
                give back -1
            end
            give back (dc_b0 - 192) * 64 + (data[index + 1] - 128)
        end
        if dc_b0 >= 224 and dc_b0 <= 239 then
            if index + 2 >= dc_n then
                give back -1
            end
            give back (dc_b0 - 224) * 4096 + (data[index + 1] - 128) * 64 + (data[index + 2] - 128)
        end
        if dc_b0 >= 240 and dc_b0 <= 244 then
            if index + 3 >= dc_n then
                give back -1
            end
            give back (dc_b0 - 240) * 262144 + (data[index + 1] - 128) * 4096 + (data[index + 2] - 128) * 64 + (data[index + 3] - 128)
        end
        give back -1
    end
    to _ini_is_format_control(data, index)
        // Report whether the UTF-8 sequence starting at index is a complete
        // Unicode Cf (format control) codepoint: bidi/zero-width controls,
        // Arabic/Syriac format marks, tag characters, and related ranges.
        set fc_cp to _ini_decode_codepoint(data, index)
        if fc_cp < 0 then
            give back no
        end
        if fc_cp is 173 then
            give back yes
        end
        if fc_cp >= 1536 and fc_cp <= 1541 then
            give back yes
        end
        if fc_cp is 1564 or fc_cp is 1757 or fc_cp is 1807 then
            give back yes
        end
        if fc_cp >= 2192 and fc_cp <= 2193 then
            give back yes
        end
        if fc_cp is 2274 or fc_cp is 6158 then
            give back yes
        end
        if fc_cp >= 8203 and fc_cp <= 8207 then
            give back yes
        end
        if fc_cp >= 8234 and fc_cp <= 8238 then
            give back yes
        end
        if fc_cp >= 8288 and fc_cp <= 8292 then
            give back yes
        end
        if fc_cp >= 8294 and fc_cp <= 8303 then
            give back yes
        end
        if fc_cp is 65279 then
            give back yes
        end
        if fc_cp >= 65529 and fc_cp <= 65531 then
            give back yes
        end
        if fc_cp is 69821 or fc_cp is 69837 then
            give back yes
        end
        if fc_cp >= 78896 and fc_cp <= 78911 then
            give back yes
        end
        if fc_cp >= 113824 and fc_cp <= 113827 then
            give back yes
        end
        if fc_cp >= 119155 and fc_cp <= 119162 then
            give back yes
        end
        if fc_cp is 917505 then
            give back yes
        end
        if fc_cp >= 917536 and fc_cp <= 917631 then
            give back yes
        end
        give back no
    end
    to _ini_reject_unicode_format(ruf_value)
        set ruf_data to bytes.from_text(ruf_value)
        set ruf_index to 0
        while ruf_index < length(ruf_data)
            if ruf_data[ruf_index] >= 194 then
                if _ini_is_format_control(ruf_data, ruf_index) then
                    _ini_fail("text must not contain Unicode format or bidi controls")
                end
            end
            set ruf_index to ruf_index + 1
        end
        give back ruf_value
    end
    to _ini_record_has(rh_record, rh_key)
        if not is_record(rh_record) then
            give back no
        end
        try
            set rh_ignored_x to collections.field(rh_record, rh_key)
            give back yes
        catch rh_missing_x
            give back no
        end
    end
    to _ini_record_set(rs_record, rs_key, rs_value)
        if not is_record(rs_record) then
            give back collections.namedtuple([rs_key], [rs_value])
        end
        set rs_names to keys(rs_record)
        set rs_existing to _ini_record_has(rs_record, rs_key)
        if rs_existing is yes then
            set rs_values to map(rs_names, to (rs_name)
                if rs_name is rs_key then
                    give back rs_value
                end
                give back collections.field(rs_record, rs_name)
            end)
            give back collections.namedtuple(rs_names, rs_values)
        end
        set rs_values to map(rs_names, to (rs_name)
            give back collections.field(rs_record, rs_name)
        end)
        give back collections.namedtuple(push(rs_names, rs_key), push(rs_values, rs_value))
    end
    to _ini_validate_structural_name(value, label, max_len, is_section)
        if not is_text(value) then
            _ini_fail(label + " must be text")
        end
        if value is "" then
            _ini_fail(label + " must not be empty")
        end
        if length(value) > max_len then
            _ini_fail(label + " exceeds maximum length")
        end
        if text.trim(value) is not value then
            _ini_fail(label + " must not have surrounding whitespace")
        end
        set vdata to bytes.from_text(value)
        set vlen to length(vdata)
        set vi to 0
        while vi < vlen
            set vb to vdata[vi]
            if vb is 0 then
                _ini_fail("text must not contain NUL bytes")
            else if vb is 9 then
                set vkeep to yes
            else if vb is 10 then
                _ini_fail(label + " must not contain a newline")
            else if vb is 13 then
                _ini_fail(label + " must not contain a carriage return")
            else if vb < 32 or vb is 127 then
                _ini_fail("text must not contain control characters")
            else if vb is 194 then
                if vi + 1 < vlen and vdata[vi + 1] >= 128 and vdata[vi + 1] <= 159 then
                    _ini_fail("text must not contain control characters")
                else if _ini_is_format_control(vdata, vi) then
                    _ini_fail("text must not contain Unicode format or bidi controls")
                end
            else if vb is 226 then
                if vi + 2 < vlen then
                    set vb1 to vdata[vi + 1]
                    set vb2 to vdata[vi + 2]
                    if vb1 is 128 and (vb2 is 168 or vb2 is 169) then
                        _ini_fail("text must not contain Unicode line separators")
                    else if _ini_is_format_control(vdata, vi) then
                        _ini_fail("text must not contain Unicode format or bidi controls")
                    end
                end
            else if vb is 239 then
                if vi + 2 < vlen then
                    set vb1 to vdata[vi + 1]
                    set vb2 to vdata[vi + 2]
                    if vb1 is 187 and vb2 is 191 then
                        _ini_fail(label + " must not contain a byte order mark")
                    else if _ini_is_format_control(vdata, vi) then
                        _ini_fail("text must not contain Unicode format or bidi controls")
                    end
                end
            else if vb >= 194 then
                if _ini_is_format_control(vdata, vi) then
                    _ini_fail("text must not contain Unicode format or bidi controls")
                end
            end
            if is_section is yes then
                if vb is 91 then
                    _ini_fail("section name must not contain '['")
                else if vb is 93 then
                    _ini_fail("section name must not contain ']'")
                end
            end
            set vi to vi + 1
        end
        give back value
    end
    to _ini_validate_section_name(vsn_name)
        give back _ini_validate_structural_name(vsn_name, "section name", INI_MAX_SECTION_NAME_CHARS, yes)
    end
    to _ini_validate_key(vk_key)
        give back _ini_validate_structural_name(vk_key, "key", INI_MAX_KEY_CHARS, no)
    end
    to _ini_validate_line_safe_text(value)
        _ini_reject_nul(value)
        _ini_reject_unsafe_controls(value, yes)
        _ini_reject_unicode_format(value)
        if length(value) > INI_MAX_VALUE_CHARS then
            _ini_fail("value exceeds maximum length")
        end
        if text.index_of(value, "\n") is not nothing then
            _ini_fail("value must not contain a newline")
        end
        if text.index_of(value, "\r") is not nothing then
            _ini_fail("value must not contain a carriage return")
        end
        give back value
    end
    to _ini_bound_non_text(value, depth)
        if depth > INI_MAX_NON_TEXT_DEPTH then
            _ini_fail("structured value exceeds maximum nesting depth")
        end
        if is_text(value) then
            if length(value) > INI_MAX_VALUE_CHARS then
                _ini_fail("value exceeds maximum length")
            end
            give back length(value) + 2
        end
        if is_list(value) then
            if length(value) > INI_MAX_NON_TEXT_NODES then
                _ini_fail("structured value exceeds maximum item count")
            end
            set bound_total to 2
            for each item in value
                set bound_total to bound_total + _ini_bound_non_text(item, depth + 1) + 2
                if bound_total > INI_MAX_VALUE_CHARS * 6 then
                    _ini_fail("value exceeds maximum length")
                end
            end
            give back bound_total
        end
        if is_record(value) then
            set bound_names to keys(value)
            if length(bound_names) > INI_MAX_NON_TEXT_NODES then
                _ini_fail("structured value exceeds maximum item count")
            end
            set bound_total to 2
            for each bound_name in bound_names
                if not is_text(bound_name) then
                    _ini_fail("structured value keys must be text")
                end
                if length(bound_name) > INI_MAX_VALUE_CHARS then
                    _ini_fail("value exceeds maximum length")
                end
                set bound_total to bound_total + length(bound_name) + 4
                set bound_total to bound_total + _ini_bound_non_text(collections.field(value, bound_name), depth + 1) + 2
                if bound_total > INI_MAX_VALUE_CHARS * 6 then
                    _ini_fail("value exceeds maximum length")
                end
            end
            give back bound_total
        end
        if is_number(value) then
            // Reject non-finite values and numbers outside the exact integer
            // range instead of letting them round-trip to text or lose
            // precision through to_text.
            if value - value is not 0 then
                _ini_fail("number must be finite")
            end
            if math.abs(value) > INI_MAX_SAFE_NUMBER then
                _ini_fail("number exceeds exact representable range")
            end
            give back 24
        end
        if type_of(value) is "yes/no" then
            give back 8
        end
        if value is nothing then
            give back 4
        end
        _ini_fail("unsupported value type for INI serialization")
        give back 0
    end
    to _ini_validate_record_limits(vrl_record, vrl_label, vrl_is_root, vrl_total)
        set vrl_names to keys(vrl_record)
        if vrl_is_root is yes then
            if length(vrl_names) > INI_MAX_ROOT_KEYS then
                _ini_fail("root section exceeds maximum key count")
            end
        else
            if length(vrl_names) > INI_MAX_SECTION_KEYS then
                _ini_fail("section '" + vrl_label + "' exceeds maximum key count")
            end
        end
        if vrl_total + length(vrl_names) > INI_MAX_TOTAL_KEYS then
            _ini_fail("config exceeds maximum total key count")
        end
        for each vrl_key in vrl_names
            if not is_text(vrl_key) then
                _ini_fail("key must be text")
            end
            if length(vrl_key) > INI_MAX_KEY_CHARS then
                _ini_fail("key exceeds maximum length")
            end
            _ini_validate_key(vrl_key)
            set vrl_value to collections.field(vrl_record, vrl_key)
            if is_text(vrl_value) then
                if length(vrl_value) > INI_MAX_VALUE_CHARS then
                    _ini_fail("value exceeds maximum length")
                end
            else
                set vrl_bound_ignored to _ini_bound_non_text(vrl_value, 0)
            end
        end
        give back vrl_total + length(vrl_names)
    end
    to _ini_validate_order_sections(vos_order, vos_sections)
        if not is_list(vos_order) then
            _ini_fail("config order must be a list")
        end
        if length(vos_order) > INI_MAX_SECTIONS then
            _ini_fail("config exceeds maximum section count")
        end
        if not is_record(vos_sections) then
            _ini_fail("config sections must be a record")
        end
        set vos_record_names to keys(vos_sections)
        if length(vos_record_names) > INI_MAX_SECTIONS then
            _ini_fail("config exceeds maximum section count")
        end
        for each vos_name in vos_order
            if not is_text(vos_name) then
                _ini_fail("section name must be text")
            end
        end
        set vos_sorted_order to sort(vos_order)
        set vos_order_index to 1
        while vos_order_index < length(vos_sorted_order)
            if vos_sorted_order[vos_order_index] is vos_sorted_order[vos_order_index - 1] then
                _ini_fail("duplicate section in config order")
            end
            set vos_order_index to vos_order_index + 1
        end
        for each vos_record_name in vos_record_names
            if not is_text(vos_record_name) then
                _ini_fail("section name must be text")
            end
        end
        if length(vos_record_names) is not length(vos_order) then
            _ini_fail("config sections do not match config order")
        end
        set vos_sorted_sections to sort(vos_record_names)
        set vos_check_index to 0
        while vos_check_index < length(vos_order)
            if vos_sorted_order[vos_check_index] is not vos_sorted_sections[vos_check_index] then
                _ini_fail("config sections do not match config order")
            end
            set vos_check_index to vos_check_index + 1
        end
        for each vos_name2 in vos_order
            set vos_section_record to collections.field(vos_sections, vos_name2)
            if not is_record(vos_section_record) then
                _ini_fail("section '" + vos_name2 + "' must be a record")
            end
        end
        give back nothing
    end
    to _ini_validate_canonical_structure(vcs_config)
        set vcs_order to collections.field(vcs_config, "order")
        set vcs_root to collections.field(vcs_config, "root")
        set vcs_sections to collections.field(vcs_config, "sections")
        _ini_validate_order_sections(vcs_order, vcs_sections)
        set vcs_total to _ini_validate_record_limits(vcs_root, "root", yes, 0)
        for each vcs_name in vcs_order
            if length(vcs_name) > INI_MAX_SECTION_NAME_CHARS then
                _ini_fail("section name exceeds maximum length")
            end
            _ini_validate_section_name(vcs_name)
            set vcs_record to collections.field(vcs_sections, vcs_name)
            set vcs_total to _ini_validate_record_limits(vcs_record, vcs_name, no, vcs_total)
        end
        give back nothing
    end
    to _ini_fold_record(fr_record, fr_label)
        if not is_record(fr_record) then
            _ini_fail(fr_label + " must be a record")
        end
        set fr_original_names to keys(fr_record)
        set fr_folded_names to map(fr_original_names, to (fr_cb_name)
            set fr_folded_x7 to _ini_fold_name(fr_cb_name)
            if length(fr_folded_x7) > INI_MAX_KEY_CHARS then
                _ini_fail("key exceeds maximum length")
            end
            give back fr_folded_x7
        end)
        try
            set fr_check to collections.namedtuple(fr_folded_names, map(fr_folded_names, to (fr_unused_name) give back nothing end))
        catch fr_dup_error
            _ini_fail("duplicate " + fr_label + " after case folding")
        end
        set fr_folded_values to map(fr_original_names, to (fr_cb_name2)
            give back collections.field(fr_record, fr_cb_name2)
        end)
        give back collections.namedtuple(fr_folded_names, fr_folded_values)
    end
    to _ini_config_options(co_config)
        if is_record(co_config) then
            if "options" is in keys(co_config) then
                set co_raw_options to collections.field(co_config, "options")
                if not is_record(co_raw_options) then
                    _ini_fail("config options must be a record")
                end
                give back _ini_normalize_options(co_raw_options)
            end
        end
        give back _ini_normalize_options(nothing)
    end
    to _ini_is_config(ic_config)
        if not is_record(ic_config) then
            give back no
        end
        set ic_names to keys(ic_config)
        if not ("marker" is in ic_names) then
            give back no
        end
        if collections.field(ic_config, "marker") is not INI_MARKER then
            give back no
        end
        if not ("kind" is in ic_names) then
            give back no
        end
        if collections.field(ic_config, "kind") is not INI_KIND then
            give back no
        end
        if not ("version" is in ic_names) then
            give back no
        end
        if collections.field(ic_config, "version") is not INI_VERSION then
            give back no
        end
        if not ("order" is in ic_names) then
            give back no
        end
        if not ("root" is in ic_names) then
            give back no
        end
        if not ("sections" is in ic_names) then
            give back no
        end
        if not is_list(collections.field(ic_config, "order")) then
            give back no
        end
        if not is_record(collections.field(ic_config, "root")) then
            give back no
        end
        if not is_record(collections.field(ic_config, "sections")) then
            give back no
        end
        if "options" is in ic_names then
            if not is_record(collections.field(ic_config, "options")) then
                give back no
            end
        end
        give back yes
    end
    to _ini_looks_canonical(lc_config)
        // Fail closed only for unambiguous canonical metadata or a full
        // canonical-shaped core. Ordinary plain records may legitimately have
        // a root key named "marker" with arbitrary text data.
        set lc_names to keys(lc_config)
        if "marker" is in lc_names then
            set lc_marker_value to collections.field(lc_config, "marker")
            if is_text(lc_marker_value) and lc_marker_value is INI_MARKER then
                give back yes
            end
        end
        if "kind" is in lc_names then
            if collections.field(lc_config, "kind") is INI_KIND then
                give back yes
            end
        end
        if "order" is in lc_names and "root" is in lc_names and "sections" is in lc_names then
            if is_list(collections.field(lc_config, "order")) and is_record(collections.field(lc_config, "root")) and is_record(collections.field(lc_config, "sections")) then
                give back yes
            end
        end
        give back no
    end
    to _ini_from_plain_record(_ini_fpr_config)
        set _ini_fpr_root_keys to []
        set _ini_fpr_root_values to []
        set _ini_fpr_order to []
        set _ini_fpr_section_values to []
        if length(keys(_ini_fpr_config)) > INI_MAX_TOTAL_KEYS then
            _ini_fail("config exceeds maximum total key count")
        end
        for each _ini_fpr_name in keys(_ini_fpr_config)
            set _ini_fpr_value to collections.field(_ini_fpr_config, _ini_fpr_name)
            if is_record(_ini_fpr_value) then
                if length(_ini_fpr_order) >= INI_MAX_SECTIONS then
                    _ini_fail("config exceeds maximum section count")
                end
                append("_ini_fpr_order", _ini_fpr_name)
                append("_ini_fpr_section_values", _ini_fpr_value)
            else
                append("_ini_fpr_root_keys", _ini_fpr_name)
                append("_ini_fpr_root_values", _ini_fpr_value)
            end
        end
        set _ini_fpr_root to collections.namedtuple(_ini_fpr_root_keys, _ini_fpr_root_values)
        set _ini_fpr_sections to collections.namedtuple(_ini_fpr_order, _ini_fpr_section_values)
        set _ini_fpr_converted to {kind: INI_KIND, marker: INI_MARKER, version: INI_VERSION, order: _ini_fpr_order, root: _ini_fpr_root, sections: _ini_fpr_sections, options: _ini_normalize_options(nothing), duplicates: [], validation_token: INI_SEAL}
        _ini_validate_canonical_structure(_ini_fpr_converted)
        give back _ini_fpr_converted
    end
    to _ini_deep_copy_value(deep_value)
        // Nested list/record values are copied so mutation results never
        // alias nested containers with the input config.
        if is_list(deep_value) then
            give back map(deep_value, to (deep_item)
                give back _ini_deep_copy_value(deep_item)
            end)
        end
        if is_record(deep_value) then
            set deep_names to keys(deep_value)
            set deep_values to map(deep_names, to (deep_name)
                give back _ini_deep_copy_value(collections.field(deep_value, deep_name))
            end)
            give back collections.namedtuple(deep_names, deep_values)
        end
        give back deep_value
    end
    to _ini_is_sealed(seal_config)
        if not is_record(seal_config) then
            give back no
        end
        set seal_names to keys(seal_config)
        if not ("validation_token" is in seal_names) then
            give back no
        end
        if collections.field(seal_config, "validation_token") is not INI_SEAL then
            give back no
        end
        give back _ini_is_config(seal_config)
    end
    to _ini_config_duplicates(dup_config)
        if is_record(dup_config) then
            set dup_names to keys(dup_config)
            if "duplicates" is in dup_names then
                set dup_raw to collections.field(dup_config, "duplicates")
                if is_list(dup_raw) then
                    give back dup_raw
                end
            end
        end
        give back []
    end
    to _ini_as_config(ac_config)
        if not is_record(ac_config) then
            _ini_fail("config must be a record")
        end
        if _ini_is_sealed(ac_config) then
            give back ac_config
        end
        set ac_names to keys(ac_config)
        if _ini_looks_canonical(ac_config) is yes then
            if not ("kind" is in ac_names) then
                _ini_fail("malformed ini config record")
            end
            set ac_kind to collections.field(ac_config, "kind")
            if not is_text(ac_kind) then
                _ini_fail("config kind must be text")
            end
            if ac_kind is not INI_KIND then
                _ini_fail("malformed ini config record")
            end
            if not ("marker" is in ac_names) then
                _ini_fail("config marker is required")
            end
            set ac_marker to collections.field(ac_config, "marker")
            if not is_text(ac_marker) then
                _ini_fail("config marker must be text")
            end
            if ac_marker is not INI_MARKER then
                _ini_fail("malformed ini config record")
            end
            if not ("version" is in ac_names) then
                _ini_fail("config version is required")
            end
            if not is_text(collections.field(ac_config, "version")) then
                _ini_fail("config version must be text")
            end
            set ac_version to collections.field(ac_config, "version")
            if ac_version is not INI_VERSION then
                _ini_fail("unsupported config version")
            end
            if not _ini_is_config(ac_config) then
                _ini_fail("malformed ini config record")
            end
            _ini_validate_canonical_structure(ac_config)
            set ac_options to _ini_config_options(ac_config)
            if collections.field(ac_options, "case_sensitive") is yes then
                give back ac_config
            end
            set ac_order to collections.field(ac_config, "order")
            set ac_folded_order to map(ac_order, to (ac_cb_name)
                give back _ini_fold_name(ac_cb_name)
            end)
            try
                set ac_folded_check to collections.namedtuple(ac_folded_order, map(ac_folded_order, to (ac_unused_name) give back nothing end))
            catch ac_duplicate_error
                _ini_fail("duplicate section after case folding")
            end
            set ac_sections to collections.field(ac_config, "sections")
            set ac_sec_names to map(ac_order, to (ac_cb_name2)
                give back _ini_fold_name(ac_cb_name2)
            end)
            set ac_sec_values to map(ac_order, to (ac_cb_name3)
                set ac_section_record_x7 to collections.field(ac_sections, ac_cb_name3)
                give back _ini_fold_record(ac_section_record_x7, "key")
            end)
            set ac_folded_sections to collections.namedtuple(ac_sec_names, ac_sec_values)
            set ac_folded_root to _ini_fold_record(collections.field(ac_config, "root"), "key")
            set ac_folded_config to {kind: INI_KIND, marker: INI_MARKER, version: ac_version, order: ac_folded_order, root: ac_folded_root, sections: ac_folded_sections, options: ac_options, duplicates: _ini_config_duplicates(ac_config), validation_token: INI_SEAL}
            _ini_validate_canonical_structure(ac_folded_config)
            give back ac_folded_config
        end
        give back _ini_from_plain_record(ac_config)
    end
    to _ini_root_record(config)
        if _ini_is_config(config) then
            if "root" is in keys(config) then
                set root to collections.field(config, "root")
                if is_record(root) then
                    give back root
                end
            end
        end
        give back _ini_empty_record()
    end
    to _ini_sections_record(config)
        if _ini_is_config(config) then
            if "sections" is in keys(config) then
                set sections to collections.field(config, "sections")
                if is_record(sections) then
                    give back sections
                end
            end
            give back _ini_empty_record()
        end
        if is_record(config) then
            give back config
        end
        give back _ini_empty_record()
    end
    to _ini_order_of(config)
        if _ini_is_config(config) then
            if "order" is in keys(config) then
                set order to collections.field(config, "order")
                if is_list(order) then
                    give back _ini_copy_list(order)
                end
            end
            give back []
        end
        if is_record(config) then
            give back keys(config)
        end
        give back []
    end
    to _ini_case_sensitive(config)
        set options to _ini_config_options(config)
        give back _ini_option(options, "case_sensitive", yes)
    end
    to _ini_validate_output_key(key, delimiters, comment_prefixes)
        _ini_validate_key(key)
        if starts_with(key, "[") then
            _ini_fail("key must not start with '['")
        end
        for each delimiter in delimiters
            if text.index_of(key, delimiter) is not nothing then
                _ini_fail("key must not contain delimiter '" + delimiter + "'")
            end
        end
        for each prefix in comment_prefixes
            if starts_with(key, prefix) then
                _ini_fail("key must not start with comment prefix '" + prefix + "'")
            end
        end
        give back key
    end
    to _ini_unquote(value)
        if length(value) >= 2 then
            set first to text.slice(value, 0, 1)
            set last to text.slice(value, length(value) - 1, 1)
            if first is last and (first is "\"" or first is "'") then
                // Only strip the outer pair when the closing quote is not
                // escaped by an odd run of backslashes and no interior
                // unescaped quote of the same kind would be exposed.
                set uq_interior_unescaped to no
                set uq_interior_slashes to 0
                set uq_interior_i to 1
                while uq_interior_i < length(value) - 1
                    set uq_interior_ch to text.slice(value, uq_interior_i, 1)
                    if uq_interior_ch is "\\" then
                        set uq_interior_slashes to uq_interior_slashes + 1
                    else
                        if uq_interior_ch is first and (uq_interior_slashes % 2) is 0 then
                            set uq_interior_unescaped to yes
                        end
                        set uq_interior_slashes to 0
                    end
                    set uq_interior_i to uq_interior_i + 1
                end
                if uq_interior_unescaped is yes and length(value) >= 4 then
                    // Permit an outer wrapper around an interior value that is
                    // itself delimited by the opposite quote style; this keeps
                    // literal quoted strings containing both quote characters
                    // round-trippable without rewriting interior quotes.
                    set uq_opposite to "'"
                    if first is "'" then
                        set uq_opposite to "\""
                    end
                    if text.slice(value, 1, 1) is uq_opposite and text.slice(value, length(value) - 2, 1) is uq_opposite then
                        set uq_interior_unescaped to no
                    end
                end
                set uq_slashes to 0
                set uq_index to length(value) - 2
                set uq_scanning to yes
                while uq_index >= 1 and uq_scanning
                    if text.slice(value, uq_index, 1) is "\\" then
                        set uq_slashes to uq_slashes + 1
                        set uq_index to uq_index - 1
                    else
                        set uq_scanning to no
                    end
                end
                if uq_interior_unescaped is no and (uq_slashes % 2) is 0 then
                    give back text.slice(value, 1, length(value) - 2)
                end
            end
        end
        give back value
    end
    to _ini_find_delimiter(line, delimiters)
        set index to 0
        while index < length(line)
            set character to text.slice(line, index, 1)
            for each delimiter in delimiters
                if character is delimiter then
                    give back index
                end
            end
            set index to index + 1
        end
        give back nothing
    end
    to _ini_can_open_quote(_ini_coq_text, _ini_coq_index)
        if _ini_coq_index is 0 then
            give back yes
        end
        set _ini_coq_previous to text.slice(_ini_coq_text, _ini_coq_index - 1, 1)
        if _ini_coq_previous is " " or _ini_coq_previous is "\t" then
            give back yes
        end
        give back no
    end
    to _ini_last_unescaped_quote(luq_value, luq_mark)
        set luq_last to -1
        set luq_slashes to 0
        set luq_index to 0
        while luq_index < length(luq_value)
            set luq_character to text.slice(luq_value, luq_index, 1)
            if luq_character is luq_mark then
                if (luq_slashes % 2) is 0 then
                    set luq_last to luq_index
                end
                set luq_slashes to 0
            else if luq_character is "\\" then
                set luq_slashes to luq_slashes + 1
            else
                set luq_slashes to 0
            end
            set luq_index to luq_index + 1
        end
        give back luq_last
    end
    to _ini_last_unescaped_quotes(luqs_value)
        // Single linear scan recording the last unescaped index of each quote
        // style so inline-comment stripping stays strictly linear.
        set luqs_last_double to -1
        set luqs_last_single to -1
        set luqs_slashes to 0
        set luqs_index to 0
        while luqs_index < length(luqs_value)
            set luqs_character to text.slice(luqs_value, luqs_index, 1)
            if luqs_character is "\"" then
                if (luqs_slashes % 2) is 0 then
                    set luqs_last_double to luqs_index
                end
                set luqs_slashes to 0
            else if luqs_character is "'" then
                if (luqs_slashes % 2) is 0 then
                    set luqs_last_single to luqs_index
                end
                set luqs_slashes to 0
            else if luqs_character is "\\" then
                set luqs_slashes to luqs_slashes + 1
            else
                set luqs_slashes to 0
            end
            set luqs_index to luqs_index + 1
        end
        give back {double: luqs_last_double, single: luqs_last_single}
    end
    to _ini_has_prefix_at(value, position, prefixes)
        set remaining to length(value) - position
        set at_character to text.slice(value, position, 1)
        for each prefix in prefixes
            set prefix_len to length(prefix)
            if prefix_len <= remaining then
                if starts_with(prefix, at_character) then
                    if text.slice(value, position, prefix_len) is prefix then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to _ini_trie_insert(node, prefix, offset)
        if offset >= length(prefix) then
            give back _ini_record_set(node, "", yes)
        end
        set trie_character to text.slice(prefix, offset, 1)
        set trie_next to collections.namedtuple([], [])
        if trie_character is in keys(node) then
            set trie_next to collections.field(node, trie_character)
        end
        set trie_updated to _ini_trie_insert(trie_next, prefix, offset + 1)
        give back _ini_record_set(node, trie_character, trie_updated)
    end
    to _ini_prefix_trie(prefixes)
        set trie_root to collections.namedtuple([], [])
        for each trie_prefix in prefixes
            set trie_root to _ini_trie_insert(trie_root, trie_prefix, 0)
        end
        give back trie_root
    end
    to _ini_trie_match(value, position, trie)
        // Single-pass prefix-trie walk: O(max prefix length) per candidate
        // position, independent of the number of configured prefixes.
        set tm_node to trie
        set tm_index to position
        while tm_index < length(value)
            set tm_char to text.slice(value, tm_index, 1)
            if not (tm_char is in keys(tm_node)) then
                give back no
            end
            set tm_node to collections.field(tm_node, tm_char)
            if "" is in keys(tm_node) then
                give back yes
            end
            set tm_index to tm_index + 1
        end
        give back no
    end
    to _ini_inline_trie(settings)
        if is_record(settings) then
            set it_names to keys(settings)
            if "_ini_inline_comment_trie" is in it_names then
                set it_candidate to collections.field(settings, "_ini_inline_comment_trie")
                if is_record(it_candidate) then
                    give back it_candidate
                end
            end
        end
        give back _ini_prefix_trie(_ini_option(settings, "inline_comment_prefixes", []))
    end
    to _ini_strip_inline_comment(value, prefixes, trie)
        if length(prefixes) is 0 then
            give back value
        end
        if length(keys(trie)) is 0 then
            give back value
        end
        set quote_indices to _ini_last_unescaped_quotes(value)
        set last_double to quote_indices.double
        set last_single to quote_indices.single
        set quote to ""
        set escaped to no
        set index to 0
        while index < length(value)
            set character to text.slice(value, index, 1)
            if quote is not "" then
                if escaped then
                    set escaped to no
                else if character is "\\" then
                    set escaped to yes
                else if character is quote then
                    set quote to ""
                end
            else
                if character is "\"" then
                    if index < last_double and _ini_can_open_quote(value, index) then
                        set quote to character
                    end
                else if character is "'" then
                    if index < last_single and _ini_can_open_quote(value, index) then
                        set quote to character
                    end
                else if index is 0 then
                    if _ini_trie_match(value, index, trie) then
                        give back text.slice(value, 0, index)
                    end
                else
                    set previous to text.slice(value, index - 1, 1)
                    if previous is " " or previous is "\t" then
                        if _ini_trie_match(value, index, trie) then
                            give back text.slice(value, 0, index)
                        end
                    end
                end
            end
            set index to index + 1
        end
        give back value
    end
    to _ini_duplicate_names(dn_keys)
        set dn_seen to collections.defaultdict(no)
        set dn_dups to []
        for each dn_key in dn_keys
            if collections.get(dn_seen, dn_key).value is yes then
                set dn_dups to _ini_unique_items(dn_dups, dn_key)
            else
                set dn_seen to collections.put(dn_seen, dn_key, yes)
            end
        end
        give back dn_dups
    end
    to _ini_finalize_entries(fe_keys, fe_values, fe_strict, fe_label)
        if not fe_strict then
            set fe_last to collections.defaultdict(nothing)
            set fe_index to 0
            while fe_index < length(fe_keys)
                set fe_last to collections.put(fe_last, fe_keys[fe_index], fe_values[fe_index])
                set fe_index to fe_index + 1
            end
            set fe_unique_keys to map(fe_last.entries, to (fe_entry) give back fe_entry[0] end)
            set fe_unique_values to map(fe_last.entries, to (fe_entry) give back fe_entry[1] end)
            give back collections.namedtuple(fe_unique_keys, fe_unique_values)
        end
        try
            set fe_strict_record to collections.namedtuple(fe_keys, fe_values)
            give back fe_strict_record
        catch fe_duplicate_error
            _ini_fail("duplicate key in " + fe_label)
        end
        give back _ini_empty_record()
    end
    to parse_ini(source, options)
        set settings to _ini_normalize_options(options)
        if is_list(source) then
            if length(source) > INI_MAX_LINES then
                _ini_fail("INI source exceeds maximum line count")
            end
            set total_chars to 0
            for each line in source
                if not is_text(line) then
                    _ini_fail("parse_ini expects a list of text lines")
                end
                if length(line) > INI_MAX_LINE_CHARS then
                    _ini_fail("INI line exceeds maximum length")
                end
                set total_chars to total_chars + length(line) + 1
                if total_chars > INI_MAX_SOURCE_CHARS + 1 then
                    _ini_fail("INI source exceeds maximum size")
                end
            end
            set source to text.join(source, "\n")
        end
        if not is_text(source) then
            _ini_fail("parse_ini expects text or a list of lines")
        end
        if length(source) > INI_MAX_SOURCE_CHARS then
            _ini_fail("INI source exceeds maximum size")
        end
        set strict to _ini_option(settings, "strict", yes)
        set case_sensitive to _ini_option(settings, "case_sensitive", yes)
        set delimiters to _ini_option(settings, "delimiters", ["=", ":"])
        set comment_prefixes to _ini_option(settings, "comment_prefixes", INI_DEFAULT_COMMENTS)
        set inline_prefixes to _ini_option(settings, "inline_comment_prefixes", [])
        set inline_trie to _ini_inline_trie(settings)
        set allow_no_value to _ini_option(settings, "allow_no_value", no)
        set strip_quotes to _ini_option(settings, "strip_quotes", no)
        set text_source to source
        if starts_with(text_source, INI_BOM) then
            set bom_width to length(INI_BOM)
            set text_source to text.slice(text_source, bom_width, length(text_source) - bom_width)
        end
        set text_source to text.replace(text_source, "\r\n", "\n")
        set text_source to text.replace(text_source, "\r", "\n")
        _ini_reject_nul(text_source)
        _ini_reject_unsafe_controls_source(text_source)
        set lines to text.split(text_source, "\n")
        if length(lines) > INI_MAX_LINES then
            _ini_fail("INI source exceeds maximum line count")
        end
        set order to []
        set duplicate_diagnostics to []
        set section_acc to collections.defaultdict(nothing)
        set root_keys to []
        set root_values to []
        set total_keys to 0
        set current to ""
        set current_keys to []
        set current_values to []
        set current_active to no
        set bom_line_pending to yes
        for each line in lines
            if bom_line_pending and text.trim(line) is not "" then
                set bom_line_pending to no
                set bom_line_trimmed to text.trim(line)
                if starts_with(bom_line_trimmed, INI_BOM) then
                    // Accept a single BOM at the start of the first non-blank
                    // line so leading blank lines do not turn it into data.
                    set line to text.slice(bom_line_trimmed, length(INI_BOM), length(bom_line_trimmed) - length(INI_BOM))
                end
            end
            if length(line) > INI_MAX_LINE_CHARS then
                _ini_fail("INI line exceeds maximum length")
            end
            set stripped to text.trim(line)
            if stripped is "" then
                skip
            else if _ini_has_prefix(stripped, comment_prefixes) then
                skip
            else if starts_with(stripped, "[") then
                set closing to text.index_of(stripped, "]")
                if closing is nothing then
                    _ini_fail("unterminated section header")
                end
                set name to text.trim(text.slice(stripped, 1, closing - 1))
                set rest to text.trim(text.slice(stripped, closing + 1, length(stripped) - closing - 1))
                if rest is not "" then
                    if not _ini_has_prefix(rest, comment_prefixes) then
                        _ini_fail("unexpected text after section header")
                    end
                end
                _ini_validate_section_name(name)
                set name to _ini_case_name(name, case_sensitive)
                if length(name) > INI_MAX_SECTION_NAME_CHARS then
                    _ini_fail("section name exceeds maximum length after case folding")
                end
                set sec_lookup to collections.get(section_acc, name)
                set sec_is_new to sec_lookup.value is nothing
                if sec_is_new is no then
                    if strict then
                        _ini_fail("duplicate section '" + name + "'")
                    end
                    set duplicate_diagnostics to _ini_unique_items(duplicate_diagnostics, {kind: "section", section: name, key: ""})
                end
                if current_active then
                    set section_acc to collections.put(section_acc, current, {keys: current_keys, values: current_values})
                end
                if sec_is_new then
                    if length(order) >= INI_MAX_SECTIONS then
                        _ini_fail("INI source exceeds maximum section count")
                    end
                    append("order", name)
                    set section_acc to collections.put(section_acc, name, {keys: [], values: []})
                    set current_keys to []
                    set current_values to []
                else
                    set sec_record to collections.get(section_acc, name).value
                    set current_keys to sec_record.keys
                    set current_values to sec_record.values
                end
                set current to name
                set current_active to yes
            else
                set separator to _ini_find_delimiter(stripped, delimiters)
                set key to ""
                set value to nothing
                if separator is nothing then
                    if allow_no_value then
                        set key to text.trim(_ini_strip_inline_comment(stripped, inline_prefixes, inline_trie))
                    else
                        _ini_fail("expected a delimiter after key '" + text.trim(stripped) + "'")
                    end
                else
                    set key to text.trim(text.slice(stripped, 0, separator))
                    set raw_value to text.slice(stripped, separator + 1, length(stripped) - separator - 1)
                    if length(raw_value) > INI_MAX_VALUE_CHARS then
                        _ini_fail("value exceeds maximum length")
                    end
                    set value to _ini_strip_inline_comment(raw_value, inline_prefixes, inline_trie)
                    set value to text.trim(value)
                    if strip_quotes then
                        set value to _ini_unquote(value)
                    end
                    _ini_validate_line_safe_text(value)
                end
                _ini_validate_key(key)
                set key to _ini_case_name(key, case_sensitive)
                if length(key) > INI_MAX_KEY_CHARS then
                    _ini_fail("key exceeds maximum length after case folding")
                end
                set total_keys to total_keys + 1
                if total_keys > INI_MAX_TOTAL_KEYS then
                    _ini_fail("INI source exceeds maximum total key count")
                end
                if current_active is no then
                    if length(root_keys) >= INI_MAX_ROOT_KEYS then
                        _ini_fail("root section exceeds maximum key count")
                    end
                    append("root_keys", key)
                    append("root_values", value)
                else
                    if length(current_keys) >= INI_MAX_SECTION_KEYS then
                        _ini_fail("section '" + current + "' exceeds maximum key count")
                    end
                    append("current_keys", key)
                    append("current_values", value)
                end
            end
        end
        if current_active then
            set section_acc to collections.put(section_acc, current, {keys: current_keys, values: current_values})
        end
        set root_record to _ini_finalize_entries(root_keys, root_values, strict, "root section")
        set section_records_list to map(order, to (sec_name)
            set sec_record_x7 to collections.get(section_acc, sec_name).value
            give back _ini_finalize_entries(sec_record_x7.keys, sec_record_x7.values, strict, "section '" + sec_name + "'")
        end)
        set section_record to collections.namedtuple(order, section_records_list)
        for each root_dup in _ini_duplicate_names(root_keys)
            set duplicate_diagnostics to _ini_unique_items(duplicate_diagnostics, {kind: "key", section: "", key: root_dup})
        end
        for each dup_section in order
            set dup_section_record to collections.get(section_acc, dup_section).value
            for each section_dup in _ini_duplicate_names(dup_section_record.keys)
                set duplicate_diagnostics to _ini_unique_items(duplicate_diagnostics, {kind: "key", section: dup_section, key: section_dup})
            end
        end
        set parsed_config to {kind: INI_KIND, marker: INI_MARKER, version: INI_VERSION, order: order, root: root_record, sections: section_record, options: settings, duplicates: duplicate_diagnostics, validation_token: INI_SEAL}
        _ini_validate_canonical_structure(parsed_config)
        give back parsed_config
    end
    to _ini_section_exists(config, name)
        if not is_text(name) then
            give back no
        end
        if name is "" then
            give back yes
        end
        set case_sensitive to _ini_case_sensitive(config)
        set lookup to _ini_case_name(name, case_sensitive)
        set sections to _ini_sections_record(config)
        if is_record(sections) then
            if lookup is in keys(sections) then
                set record to collections.field(sections, lookup)
                if is_record(record) then
                    give back yes
                end
            end
        end
        give back no
    end
    to _ini_check_lookup_args(la_section, la_key, la_dotted)
        if la_dotted is yes then
            if is_text(la_section) then
                if length(la_section) > INI_MAX_DOTTED_LOOKUP_CHARS then
                    _ini_fail("lookup key exceeds maximum length")
                end
            end
            if is_text(la_key) then
                if length(la_key) > INI_MAX_DOTTED_LOOKUP_CHARS then
                    _ini_fail("lookup key exceeds maximum length")
                end
            end
            give back nothing
        end
        if is_text(la_section) then
            if length(la_section) > INI_MAX_SECTION_NAME_CHARS then
                _ini_fail("lookup section exceeds maximum length")
            end
        end
        if is_text(la_key) then
            if length(la_key) > INI_MAX_KEY_CHARS then
                _ini_fail("lookup key exceeds maximum length")
            end
        end
        give back nothing
    end
    to _ini_dotted_splits(ds_source)
        // Linear scan collecting dot positions for dotted lookups. The number
        // of lookup splits is explicitly capped to keep lookups bounded.
        set ds_splits to []
        set ds_index to 0
        while ds_index < length(ds_source)
            if text.slice(ds_source, ds_index, 1) is "." then
                if length(ds_splits) >= INI_MAX_LOOKUP_SEGMENTS then
                    _ini_fail("dotted lookup exceeds maximum segment count")
                end
                set ds_splits to push(ds_splits, ds_index)
            end
            set ds_index to ds_index + 1
        end
        give back ds_splits
    end
    to _ini_lookup_value(config, section, key)
        if not is_record(config) then
            _ini_fail("config must be a record")
        end
        if not is_text(key) then
            give back {found: no, value: nothing}
        end
        if length(key) > INI_MAX_KEY_CHARS then
            _ini_fail("lookup key exceeds maximum length")
        end
        set lookup_section to section
        if lookup_section is nothing then
            set lookup_section to ""
        end
        if not is_text(lookup_section) then
            give back {found: no, value: nothing}
        end
        if length(lookup_section) > INI_MAX_SECTION_NAME_CHARS then
            _ini_fail("lookup section exceeds maximum length")
        end
        set case_sensitive to _ini_case_sensitive(config)
        set lookup_key to _ini_case_name(key, case_sensitive)
        if lookup_section is "" then
            set root to _ini_root_record(config)
            if lookup_key is in keys(root) then
                give back {found: yes, value: collections.field(root, lookup_key)}
            end
            give back {found: no, value: nothing}
        end
        set lookup_section to _ini_case_name(lookup_section, case_sensitive)
        set sections to _ini_sections_record(config)
        if is_record(sections) then
            if lookup_section is in keys(sections) then
                set record to collections.field(sections, lookup_section)
                if is_record(record) then
                    if lookup_key is in keys(record) then
                        give back {found: yes, value: collections.field(record, lookup_key)}
                    end
                end
            end
        end
        give back {found: no, value: nothing}
    end
    to get_key(config, section, key, fallback)
        set config to _ini_as_config(config)
        set lookup_section to section
        set lookup_key to key
        set answer to fallback
        // Explicit overload dispatch:
        //   get_key(config, key)                 -> lookup_key omitted (dotted root/key lookup)
        //   get_key(config, section, key)        -> fallback omitted/nothing
        //   get_key(config, section, key, fb)    -> explicit four-argument form
        // There is no runtime-type-based reinterpretation of the third
        // argument; three-argument calls are always section/key lookups.
        if lookup_key is nothing then
            if answer is not nothing then
                // Explicit four-argument form with a nothing key: stored keys
                // are always text, so validate the explicit section bound and
                // return the supplied fallback instead of reinterpreting the
                // section argument as a root/dotted key.
                _ini_check_lookup_args(lookup_section, lookup_key, no)
                give back answer
            end
            _ini_check_lookup_args(lookup_section, nothing, yes)
            set lookup_key to lookup_section
            set lookup_section to ""
            if is_text(lookup_key) then
                if _ini_is_config(config) then
                    set dotted_source to lookup_key
                    if length(dotted_source) <= INI_MAX_KEY_CHARS then
                        set direct to _ini_lookup_value(config, "", dotted_source)
                        if direct.found is yes then
                            give back direct.value
                        end
                    end
                    for each dotted_index in _ini_dotted_splits(dotted_source)
                        set dotted_section to text.slice(dotted_source, 0, dotted_index)
                        set dotted_key to text.slice(dotted_source, dotted_index + 1, length(dotted_source) - dotted_index - 1)
                        if length(dotted_section) <= INI_MAX_SECTION_NAME_CHARS and length(dotted_key) <= INI_MAX_KEY_CHARS then
                            set dotted to _ini_lookup_value(config, dotted_section, dotted_key)
                            if dotted.found is yes then
                                give back dotted.value
                            end
                        end
                    end
                    give back answer
                end
            end
        end
        _ini_check_lookup_args(lookup_section, lookup_key, no)
        set result to _ini_lookup_value(config, lookup_section, lookup_key)
        if result.found is yes then
            give back result.value
        end
        give back answer
    end
    to get_root_key(config, key, fallback)
        // Explicit non-overloaded root lookup. Unlike the historical
        // get_key(config, key, fallback) form this works for text fallbacks.
        give back get_key(config, "", key, fallback)
    end
    to get_section_key(config, section, key, fallback)
        // Explicit non-overloaded section lookup.
        give back get_key(config, section, key, fallback)
    end
    to has_key(config, section, key)
        set config to _ini_as_config(config)
        set lookup_section to section
        set lookup_key to key
        set dotted_form to no
        set dotted_source to ""
        if lookup_key is nothing then
            set lookup_key to lookup_section
            set lookup_section to ""
            set dotted_form to yes
            set dotted_source to lookup_key
        end
        _ini_check_lookup_args(lookup_section, lookup_key, dotted_form)
        if dotted_form is no then
            set direct to _ini_lookup_value(config, lookup_section, lookup_key)
            if direct.found is yes then
                give back yes
            end
        else if is_text(lookup_key) and length(lookup_key) <= INI_MAX_KEY_CHARS then
            set direct to _ini_lookup_value(config, "", lookup_key)
            if direct.found is yes then
                give back yes
            end
        end
        if dotted_form is yes then
            if is_text(dotted_source) then
                for each dotted_index in _ini_dotted_splits(dotted_source)
                    set dotted_section to text.slice(dotted_source, 0, dotted_index)
                    set dotted_key to text.slice(dotted_source, dotted_index + 1, length(dotted_source) - dotted_index - 1)
                    if length(dotted_section) <= INI_MAX_SECTION_NAME_CHARS and length(dotted_key) <= INI_MAX_KEY_CHARS then
                        if _ini_lookup_value(config, dotted_section, dotted_key).found is yes then
                            give back yes
                        end
                    end
                end
            end
        end
        give back no
    end
    to section_keys(config, section)
        set config to _ini_as_config(config)
        set lookup_section to section
        if lookup_section is nothing then
            set lookup_section to ""
        end
        if not is_text(lookup_section) then
            give back []
        end
        if length(lookup_section) > INI_MAX_SECTION_NAME_CHARS then
            _ini_fail("lookup section exceeds maximum length")
        end
        if lookup_section is "" then
            give back keys(_ini_root_record(config))
        end
        set case_sensitive to _ini_case_sensitive(config)
        set lookup_section to _ini_case_name(lookup_section, case_sensitive)
        set sections to _ini_sections_record(config)
        if is_record(sections) then
            if lookup_section is in keys(sections) then
                set record to collections.field(sections, lookup_section)
                if is_record(record) then
                    give back keys(record)
                end
            end
        end
        give back []
    end
    to sections(config, include_root)
        set config to _ini_as_config(config)
        set names to _ini_order_of(config)
        if _ini_truthy(include_root) then
            set out to [""]
            for each name in names
                set out to push(out, name)
            end
            give back out
        end
        give back names
    end
    to _ini_decode_value(value, inline_prefixes, strip_quotes, inline_trie)
        set decoded to _ini_strip_inline_comment(value, inline_prefixes, inline_trie)
        set decoded to text.trim(decoded)
        if strip_quotes then
            set decoded to _ini_unquote(decoded)
        end
        give back decoded
    end
    to _ini_encode_text(value, settings)
        _ini_validate_line_safe_text(value)
        if length(value) > INI_MAX_VALUE_CHARS then
            _ini_fail("value exceeds maximum length")
        end
        set inline_prefixes to _ini_option(settings, "inline_comment_prefixes", [])
        set inline_trie to _ini_inline_trie(settings)
        set strip_quotes to _ini_option(settings, "strip_quotes", no)
        if _ini_decode_value(value, inline_prefixes, strip_quotes, inline_trie) is value then
            give back value
        end
        set quoted_candidate to "\"" + value + "\""
        if _ini_decode_value(quoted_candidate, inline_prefixes, strip_quotes, inline_trie) is value then
            give back quoted_candidate
        end
        set quoted_candidate to "'" + value + "'"
        if _ini_decode_value(quoted_candidate, inline_prefixes, strip_quotes, inline_trie) is value then
            give back quoted_candidate
        end
        give back _ini_fail("value cannot be safely encoded for the configured INI options")
    end
    to _ini_value_text(value, settings)
        if is_text(value) then
            give back _ini_encode_text(value, settings)
        end
        if type_of(value) is "yes/no" then
            if value is yes then
                give back _ini_encode_text("true", settings)
            end
            give back _ini_encode_text("false", settings)
        end
        if is_number(value) then
            // Reject non-finite values and numbers outside the exact integer
            // range before to_text can emit "nan"/"inf" or rounded digits.
            if value - value is not 0 then
                _ini_fail("number must be finite")
            end
            if math.abs(value) > INI_MAX_SAFE_NUMBER then
                _ini_fail("number exceeds exact representable range")
            end
            give back _ini_encode_text(to_text(value), settings)
        end
        if is_list(value) or is_record(value) then
            set bound_check to _ini_bound_non_text(value, 0)
            set rendered to ""
            try
                set rendered to json.stringify(value)
            catch problem
                set rendered to to_text(value)
            end
            if length(rendered) > INI_MAX_VALUE_CHARS * 6 then
                _ini_fail("value exceeds maximum length")
            end
            give back _ini_encode_text(rendered, settings)
        end
        give back _ini_fail("unsupported value type for INI serialization")
    end
    to _ini_line_encodes(line, key, value, delimiters, comment_prefixes, inline_prefixes, inline_trie, strip_quotes, allow_no_value)
        set stripped to text.trim(line)
        if stripped is "" then
            give back no
        end
        if _ini_has_prefix(stripped, comment_prefixes) then
            give back no
        end
        if starts_with(stripped, "[") then
            give back no
        end
        set separator to _ini_find_delimiter(stripped, delimiters)
        if separator is nothing then
            if value is not nothing then
                give back no
            end
            if allow_no_value is not yes then
                give back no
            end
            give back text.trim(_ini_strip_inline_comment(stripped, inline_prefixes, inline_trie)) is key
        end
        if value is nothing then
            give back no
        end
        set parsed_key to text.trim(text.slice(stripped, 0, separator))
        if parsed_key is not key then
            give back no
        end
        set parsed_value to text.slice(stripped, separator + 1, length(stripped) - separator - 1)
        set parsed_value to text.trim(_ini_strip_inline_comment(parsed_value, inline_prefixes, inline_trie))
        if strip_quotes then
            set parsed_value to _ini_unquote(parsed_value)
        end
        give back parsed_value is value
    end
    to _ini_render_pair(key, value, delimiters, comment_prefixes, settings)
        _ini_validate_output_key(key, delimiters, comment_prefixes)
        set inline_prefixes to _ini_option(settings, "inline_comment_prefixes", [])
        set inline_trie to _ini_inline_trie(settings)
        set strip_quotes to _ini_option(settings, "strip_quotes", no)
        set allow_no_value to _ini_option(settings, "allow_no_value", no)
        if value is nothing then
            if allow_no_value is not yes then
                _ini_fail("cannot serialize a key without a value unless allow_no_value is enabled")
            end
            if _ini_strip_inline_comment(key, inline_prefixes, inline_trie) is not key then
                _ini_fail("no-value key cannot be safely encoded for the configured inline comment prefixes")
            end
        end
        set encoded to nothing
        if value is not nothing then
            set encoded to _ini_value_text(value, settings)
        end
        set expected to value
        if value is not nothing and not is_text(value) then
            set expected to encoded
        end
        if value is nothing then
            if _ini_line_encodes(key, key, expected, delimiters, comment_prefixes, inline_prefixes, inline_trie, strip_quotes, allow_no_value) then
                if length(key) > INI_MAX_LINE_CHARS then
                    _ini_fail("serialized line exceeds maximum length")
                end
                give back key
            end
        else
            for each delimiter in delimiters
                set candidate to key + " " + delimiter + " " + encoded
                if _ini_line_encodes(candidate, key, expected, delimiters, comment_prefixes, inline_prefixes, inline_trie, strip_quotes, allow_no_value) then
                    if length(candidate) > INI_MAX_LINE_CHARS then
                        _ini_fail("serialized line exceeds maximum length")
                    end
                    give back candidate
                end
            end
            if encoded is "" then
                for each delimiter in delimiters
                    set candidate to key + delimiter + encoded
                    if _ini_line_encodes(candidate, key, expected, delimiters, comment_prefixes, inline_prefixes, inline_trie, strip_quotes, allow_no_value) then
                        if length(candidate) > INI_MAX_LINE_CHARS then
                            _ini_fail("serialized line exceeds maximum length")
                        end
                        give back candidate
                    end
                end
            end
        end
        give back _ini_fail("value cannot be safely encoded for the configured INI options")
    end
    to _ini_set_config_value(sc_config, sc_section, sc_key, sc_value)
        if not is_record(sc_config) then
            _ini_fail("set_key expects an ini config")
        end
        set sc_config to _ini_as_config(sc_config)
        set sc_target_section to sc_section
        set sc_target_key to sc_key
        set sc_target_value to sc_value
        if sc_target_section is nothing then
            set sc_target_section to ""
        end
        if not is_text(sc_target_section) then
            _ini_fail("section must be text")
        end
        if not is_text(sc_target_key) then
            _ini_fail("key must be text")
        end
        set sc_case_sensitive to _ini_case_sensitive(sc_config)
        set sc_target_section to _ini_case_name(sc_target_section, sc_case_sensitive)
        set sc_target_key to _ini_case_name(sc_target_key, sc_case_sensitive)
        if sc_target_section is not "" then
            _ini_validate_section_name(sc_target_section)
        end
        set sc_settings to _ini_config_options(sc_config)
        _ini_validate_output_key(sc_target_key, _ini_option(sc_settings, "delimiters", ["="]), _ini_option(sc_settings, "comment_prefixes", INI_DEFAULT_COMMENTS))
        if sc_target_value is nothing then
            if _ini_option(sc_settings, "allow_no_value", no) is not yes then
                _ini_fail("set_key cannot write a key without a value unless allow_no_value is enabled")
            end
            set sc_inline_prefixes to _ini_option(sc_settings, "inline_comment_prefixes", [])
            if _ini_strip_inline_comment(sc_target_key, sc_inline_prefixes, _ini_inline_trie(sc_settings)) is not sc_target_key then
                _ini_fail("no-value key cannot be safely encoded for the configured inline comment prefixes")
            end
        else
            // Every mutation value is validated through the exact encoder that
            // stringify uses, so a stored mutation can never fail later during
            // serialization.
            set sc_encoded_check to _ini_value_text(sc_target_value, sc_settings)
        end
        set sc_stored_value to _ini_deep_copy_value(sc_target_value)
        set sc_root to _ini_root_record(sc_config)
        set sc_section_records to _ini_sections_record(sc_config)
        set sc_order to _ini_order_of(sc_config)
        _ini_validate_order_sections(sc_order, sc_section_records)
        if sc_target_section is "" then
            set sc_root to _ini_record_set(sc_root, sc_target_key, sc_stored_value)
        else
            if _ini_section_exists(sc_config, sc_target_section) then
                set sc_existing to collections.field(sc_section_records, sc_target_section)
                if not is_record(sc_existing) then
                    set sc_existing to _ini_empty_record()
                end
                set sc_updated to _ini_record_set(sc_existing, sc_target_key, sc_stored_value)
                set sc_section_records to _ini_record_set(sc_section_records, sc_target_section, sc_updated)
            else
                set sc_order to push(sc_order, sc_target_section)
                set sc_section_records to _ini_record_set(sc_section_records, sc_target_section, collections.namedtuple([sc_target_key], [sc_stored_value]))
            end
        end
        set sc_result to {kind: INI_KIND, marker: INI_MARKER, version: INI_VERSION, order: sc_order, root: sc_root, sections: sc_section_records, options: _ini_config_options(sc_config), duplicates: _ini_config_duplicates(sc_config), validation_token: INI_SEAL}
        _ini_validate_canonical_structure(sc_result)
        give back sc_result
    end
    to set_root_key(srk_config, srk_key, srk_value)
        give back _ini_set_config_value(srk_config, "", srk_key, srk_value)
    end
    to set_no_value(snv_config, snv_section, snv_key)
        give back _ini_set_config_value(snv_config, snv_section, snv_key, nothing)
    end
    to set_key(sk_config, sk_section, sk_key, sk_value)
        if not is_record(sk_config) then
            _ini_fail("set_key expects an ini config")
        end
        set sk_config to _ini_as_config(sk_config)
        if sk_value is nothing then
            _ini_fail("set_key requires a value; use set_no_value for no-value writes")
        end
        give back _ini_set_config_value(sk_config, sk_section, sk_key, sk_value)
    end
    to _ini_next_rendered_count(current)
        // A trailing newline means the parser observes one final empty line
        // after the emitted content lines, so content is capped at MAX-1.
        set next to current + 1
        if next >= INI_MAX_LINES then
            _ini_fail("serialized output exceeds maximum line count")
        end
        give back next
    end
    to stringify(config)
        if not is_record(config) then
            _ini_fail("stringify expects an ini config")
        end
        set config to _ini_as_config(config)
        set settings to _ini_config_options(config)
        set delimiters to _ini_option(settings, "delimiters", ["="])
        set comment_prefixes to _ini_option(settings, "comment_prefixes", INI_DEFAULT_COMMENTS)
        set lines to []
        set rendered_count to 0
        set total_chars to 0
        set root to _ini_root_record(config)
        set order to _ini_order_of(config)
        set section_records to _ini_sections_record(config)
        for each key in keys(root)
            set rendered_line to _ini_render_pair(key, collections.field(root, key), delimiters, comment_prefixes, settings)
            if length(rendered_line) > INI_MAX_LINE_CHARS then
                _ini_fail("serialized line exceeds maximum length")
            end
            set next_count to _ini_next_rendered_count(rendered_count)
            set next_chars to total_chars + length(rendered_line) + 1
            if next_chars > INI_MAX_SOURCE_CHARS then
                _ini_fail("serialized output exceeds maximum size")
            end
            append("lines", rendered_line)
            set rendered_count to next_count
            set total_chars to next_chars
        end
        for each name in order
            _ini_validate_section_name(name)
            if is_record(section_records) then
                if name is in keys(section_records) then
                    set record to collections.field(section_records, name)
                    if is_record(record) then
                        if rendered_count > 0 then
                            set next_count to _ini_next_rendered_count(rendered_count)
                            set next_chars to total_chars + 1
                            if next_chars > INI_MAX_SOURCE_CHARS then
                                _ini_fail("serialized output exceeds maximum size")
                            end
                            append("lines", "")
                            set rendered_count to next_count
                            set total_chars to next_chars
                        end
                        set rendered_line to "[" + name + "]"
                        if length(rendered_line) > INI_MAX_LINE_CHARS then
                            _ini_fail("serialized line exceeds maximum length")
                        end
                        set next_count to _ini_next_rendered_count(rendered_count)
                        set next_chars to total_chars + length(rendered_line) + 1
                        if next_chars > INI_MAX_SOURCE_CHARS then
                            _ini_fail("serialized output exceeds maximum size")
                        end
                        append("lines", rendered_line)
                        set rendered_count to next_count
                        set total_chars to next_chars
                        for each key in keys(record)
                            set rendered_line to _ini_render_pair(key, collections.field(record, key), delimiters, comment_prefixes, settings)
                            if length(rendered_line) > INI_MAX_LINE_CHARS then
                                _ini_fail("serialized line exceeds maximum length")
                            end
                            set next_count to _ini_next_rendered_count(rendered_count)
                            set next_chars to total_chars + length(rendered_line) + 1
                            if next_chars > INI_MAX_SOURCE_CHARS then
                                _ini_fail("serialized output exceeds maximum size")
                            end
                            append("lines", rendered_line)
                            set rendered_count to next_count
                            set total_chars to next_chars
                        end
                    end
                end
            end
        end
        if rendered_count is 0 then
            give back ""
        end
        give back text.join(lines, "\n") + "\n"
    end
    to duplicates(config)
        set config to _ini_as_config(config)
        set dup_list to _ini_config_duplicates(config)
        give back _ini_copy_list(dup_list)
    end
    export parse_ini, get_key, get_root_key, get_section_key, set_key, set_root_key, set_no_value, sections, stringify, has_key, section_keys, duplicates
end
