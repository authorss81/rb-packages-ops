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
    constant INI_VERSION to "1"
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
    to _ini_fail(reason)
        // Fail closed through an unconditional catchable runtime failure.
        set fail_detail to reason
        if not is_text(fail_detail) then
            set fail_detail to "invalid INI input"
        end
        set fail_text to "data_ini_config: " + fail_detail
        assert(no, fail_text)
        set fail_ignored to to_number(fail_text)
        set fail_divisor to 0
        give back 1 / fail_divisor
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
            set cb_lowered to lowercase(text.trim(cb_value))
            if cb_lowered is "false" or cb_lowered is "no" or cb_lowered is "off" or cb_lowered is "0" or cb_lowered is "" then
                give back no
            end
            if cb_lowered is "true" or cb_lowered is "yes" or cb_lowered is "on" or cb_lowered is "1" then
                give back yes
            end
            _ini_fail(cb_label + " must be a boolean value")
        end
        _ini_fail(cb_label + " must be a boolean value")
        give back no
    end
    to _ini_bool_option(bo_options, bo_key, bo_fallback)
        if not is_record(bo_options) then
            give back bo_fallback
        end
        if not (bo_key is in keys(bo_options)) then
            give back bo_fallback
        end
        set bo_value to collections.field(bo_options, bo_key)
        if bo_value is nothing then
            give back bo_fallback
        end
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
    to _ini_normalize_options(options)
        if options is nothing then
            set options to {}
        end
        if not is_record(options) then
            _ini_fail("options must be a record")
        end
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
        give back {delimiters: delimiters, comment_prefixes: comment_prefixes, inline_comment_prefixes: inline_prefixes, allow_no_value: _ini_bool_option(options, "allow_no_value", no), strict: _ini_bool_option(options, "strict", yes), case_sensitive: _ini_bool_option(options, "case_sensitive", yes), strip_quotes: _ini_bool_option(options, "strip_quotes", no)}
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
    to _ini_index_of(items, target)
        set index to 0
        for each item in items
            if item is target then
                give back index
            end
            set index to index + 1
        end
        give back -1
    end
    to _ini_list_replace(lr_items, lr_position, lr_value)
        set lr_counter_x9 to 0
        give back map(lr_items, to (lr_item)
            set lr_seen_x9 to lr_counter_x9
            set lr_counter_x9 to lr_counter_x9 + 1
            if lr_seen_x9 is lr_position then
                give back lr_value
            end
            give back lr_item
        end)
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
    to _ini_reject_unsafe_controls(ruc_value, ruc_allow_tab)
        set ruc_bytes to bytes.from_text(ruc_value)
        set ruc_index to 0
        while ruc_index < length(ruc_bytes)
            set ruc_byte to ruc_bytes[ruc_index]
            if ruc_byte < 32 then
                if ruc_allow_tab is no or ruc_byte is not 9 then
                    if ruc_byte is not 10 and ruc_byte is not 13 then
                        _ini_fail("text must not contain control characters")
                    end
                end
            else if ruc_byte is 127 then
                _ini_fail("text must not contain control characters")
            else if ruc_byte is 194 then
                if ruc_index + 1 < length(ruc_bytes) then
                    set ruc_next to ruc_bytes[ruc_index + 1]
                    if ruc_next >= 128 and ruc_next <= 159 then
                        _ini_fail("text must not contain control characters")
                    end
                end
            else if ruc_byte is 226 then
                if ruc_index + 2 < length(ruc_bytes) then
                    if ruc_bytes[ruc_index + 1] is 128 and (ruc_bytes[ruc_index + 2] is 168 or ruc_bytes[ruc_index + 2] is 169) then
                        _ini_fail("text must not contain Unicode line separators")
                    end
                end
            end
            set ruc_index to ruc_index + 1
        end
        give back ruc_value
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
    to _ini_validate_section_name(vsn_name)
        if not is_text(vsn_name) then
            _ini_fail("section name must be text")
        end
        if vsn_name is "" then
            _ini_fail("section name must not be empty")
        end
        if length(vsn_name) > INI_MAX_SECTION_NAME_CHARS then
            _ini_fail("section name exceeds maximum length")
        end
        if text.trim(vsn_name) is not vsn_name then
            _ini_fail("section name must not have surrounding whitespace")
        end
        _ini_reject_nul(vsn_name)
        _ini_reject_unsafe_controls(vsn_name, yes)
        if text.index_of(vsn_name, INI_BOM) is not nothing then
            _ini_fail("section name must not contain a byte order mark")
        end
        if text.index_of(vsn_name, "\n") is not nothing then
            _ini_fail("section name must not contain a newline")
        end
        if text.index_of(vsn_name, "\r") is not nothing then
            _ini_fail("section name must not contain a carriage return")
        end
        if text.index_of(vsn_name, "[") is not nothing then
            _ini_fail("section name must not contain '['")
        end
        if text.index_of(vsn_name, "]") is not nothing then
            _ini_fail("section name must not contain ']'")
        end
        give back vsn_name
    end
    to _ini_validate_key(vk_key)
        if not is_text(vk_key) then
            _ini_fail("key must be text")
        end
        if vk_key is "" then
            _ini_fail("key must not be empty")
        end
        if length(vk_key) > INI_MAX_KEY_CHARS then
            _ini_fail("key exceeds maximum length")
        end
        if text.trim(vk_key) is not vk_key then
            _ini_fail("key must not have surrounding whitespace")
        end
        _ini_reject_nul(vk_key)
        _ini_reject_unsafe_controls(vk_key, yes)
        if text.index_of(vk_key, INI_BOM) is not nothing then
            _ini_fail("key must not contain a byte order mark")
        end
        if text.index_of(vk_key, "\n") is not nothing then
            _ini_fail("key must not contain a newline")
        end
        if text.index_of(vk_key, "\r") is not nothing then
            _ini_fail("key must not contain a carriage return")
        end
        give back vk_key
    end
    to _ini_validate_record_limits(vrl_record, vrl_label, vrl_is_root)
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
        for each vrl_key in vrl_names
            if not is_text(vrl_key) then
                _ini_fail("key must be text")
            end
            if length(vrl_key) > INI_MAX_KEY_CHARS then
                _ini_fail("key exceeds maximum length")
            end
            _ini_validate_key(vrl_key)
        end
        give back length(vrl_names)
    end
    to _ini_validate_order_sections(vos_order, vos_sections)
        if not is_list(vos_order) then
            _ini_fail("config order must be a list")
        end
        if not is_record(vos_sections) then
            _ini_fail("config sections must be a record")
        end
        for each vos_name in vos_order
            if not is_text(vos_name) then
                _ini_fail("section name must be text")
            end
        end
        try
            set vos_order_check to collections.namedtuple(vos_order, map(vos_order, to (vos_cb_name) give back nothing end))
        catch vos_duplicate_order
            _ini_fail("duplicate section in config order")
        end
        set vos_record_names to keys(vos_sections)
        if length(vos_record_names) is not length(vos_order) then
            _ini_fail("config sections do not match config order")
        end
        for each vos_name2 in vos_order
            if not _ini_record_has(vos_sections, vos_name2) then
                _ini_fail("section '" + vos_name2 + "' is missing from config sections")
            end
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
        if length(vcs_order) > INI_MAX_SECTIONS then
            _ini_fail("config exceeds maximum section count")
        end
        set vcs_total to _ini_validate_record_limits(vcs_root, "root", yes)
        for each vcs_name in vcs_order
            if length(vcs_name) > INI_MAX_SECTION_NAME_CHARS then
                _ini_fail("section name exceeds maximum length")
            end
            _ini_validate_section_name(vcs_name)
            set vcs_record to collections.field(vcs_sections, vcs_name)
            set vcs_total to vcs_total + _ini_validate_record_limits(vcs_record, vcs_name, no)
        end
        if vcs_total > INI_MAX_TOTAL_KEYS then
            _ini_fail("config exceeds maximum total key count")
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
        if not ("kind" is in ic_names) then
            give back no
        end
        if collections.field(ic_config, "kind") is not INI_KIND then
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
        set _ini_fpr_converted to {kind: INI_KIND, version: INI_VERSION, order: _ini_fpr_order, root: _ini_fpr_root, sections: _ini_fpr_sections, options: _ini_normalize_options(nothing)}
        _ini_validate_canonical_structure(_ini_fpr_converted)
        give back _ini_fpr_converted
    end
    to _ini_as_config(ac_config)
        if not is_record(ac_config) then
            give back ac_config
        end
        set ac_names to keys(ac_config)
        set ac_has_ini_kind to no
        if "kind" is in ac_names then
            if collections.field(ac_config, "kind") is INI_KIND then
                set ac_has_ini_kind to yes
            end
        end
        if ac_has_ini_kind is yes then
            if not _ini_is_config(ac_config) then
                _ini_fail("malformed ini config record")
            end
            if "version" is in ac_names then
                if not is_text(collections.field(ac_config, "version")) then
                    _ini_fail("config version must be text")
                end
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
            set ac_folded_config to {kind: INI_KIND, version: _ini_option(ac_config, "version", INI_VERSION), order: ac_folded_order, root: ac_folded_root, sections: ac_folded_sections, options: ac_options}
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
    to _ini_validate_line_safe_text(value)
        _ini_reject_nul(value)
        _ini_reject_unsafe_controls(value, yes)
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
    to _ini_validate_value_text(value)
        _ini_validate_line_safe_text(value)
        if value is not "" then
            if text.trim(value) is not value then
                _ini_fail("value must not have surrounding whitespace")
            end
        end
        give back value
    end
    to _ini_unquote(value)
        if length(value) >= 2 then
            set first to text.slice(value, 0, 1)
            set last to text.slice(value, length(value) - 1, 1)
            if first is "\"" and last is "\"" then
                give back text.slice(value, 1, length(value) - 2)
            end
            if first is "'" and last is "'" then
                give back text.slice(value, 1, length(value) - 2)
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
    to _ini_has_closing_quote(_ini_hcq_text, _ini_hcq_start, _ini_hcq_mark)
        set _ini_hcq_index to _ini_hcq_start + 1
        set _ini_hcq_escaped to no
        while _ini_hcq_index < length(_ini_hcq_text)
            set _ini_hcq_char to text.slice(_ini_hcq_text, _ini_hcq_index, 1)
            if _ini_hcq_escaped then
                set _ini_hcq_escaped to no
            else if _ini_hcq_char is "\\" then
                set _ini_hcq_escaped to yes
            else if _ini_hcq_char is _ini_hcq_mark then
                give back yes
            end
            set _ini_hcq_index to _ini_hcq_index + 1
        end
        give back no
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
    to _ini_has_prefix_at(value, position, prefixes)
        set remaining to length(value) - position
        for each prefix in prefixes
            set prefix_len to length(prefix)
            if prefix_len <= remaining then
                if text.slice(value, position, prefix_len) is prefix then
                    give back yes
                end
            end
        end
        give back no
    end
    to _ini_strip_inline_comment(value, prefixes)
        if length(prefixes) is 0 then
            give back value
        end
        set last_double to _ini_last_unescaped_quote(value, "\"")
        set last_single to _ini_last_unescaped_quote(value, "'")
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
                    if _ini_has_prefix_at(value, index, prefixes) then
                        give back text.slice(value, 0, index)
                    end
                else
                    set previous to text.slice(value, index - 1, 1)
                    if previous is " " or previous is "\t" then
                        if _ini_has_prefix_at(value, index, prefixes) then
                            give back text.slice(value, 0, index)
                        end
                    end
                end
            end
            set index to index + 1
        end
        give back value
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
        _ini_reject_unsafe_controls(text_source, yes)
        set lines to text.split(text_source, "\n")
        if length(lines) > INI_MAX_LINES then
            _ini_fail("INI source exceeds maximum line count")
        end
        set order to []
        set section_acc to collections.defaultdict(nothing)
        set root_keys to []
        set root_values to []
        set total_keys to 0
        set current to ""
        set current_keys to []
        set current_values to []
        set current_active to no
        for each line in lines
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
                        set key to text.trim(_ini_strip_inline_comment(stripped, inline_prefixes))
                    else
                        _ini_fail("expected a delimiter after key '" + text.trim(stripped) + "'")
                    end
                else
                    set key to text.trim(text.slice(stripped, 0, separator))
                    set raw_value to text.slice(stripped, separator + 1, length(stripped) - separator - 1)
                    if length(raw_value) > INI_MAX_VALUE_CHARS then
                        _ini_fail("value exceeds maximum length")
                    end
                    set value to _ini_strip_inline_comment(raw_value, inline_prefixes)
                    set value to text.trim(value)
                    if strip_quotes then
                        set value to _ini_unquote(value)
                    end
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
        give back {kind: INI_KIND, version: INI_VERSION, order: order, root: root_record, sections: section_record, options: settings}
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
    to _ini_lookup_value(config, section, key)
        if not is_record(config) then
            give back {found: no, value: nothing}
        end
        if not is_text(key) then
            give back {found: no, value: nothing}
        end
        set lookup_section to section
        if lookup_section is nothing then
            set lookup_section to ""
        end
        if not is_text(lookup_section) then
            give back {found: no, value: nothing}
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
        if lookup_key is nothing then
            set lookup_key to lookup_section
            set lookup_section to ""
            if is_text(lookup_key) then
                if _ini_is_config(config) then
                    set dotted_source to lookup_key
                    set direct to _ini_lookup_value(config, "", dotted_source)
                    if direct.found is yes then
                        give back direct.value
                    end
                    set dotted_cursor to 0
                    set dotted_remaining to dotted_source
                    while text.index_of(dotted_remaining, ".") is not nothing
                        set dotted_offset to text.index_of(dotted_remaining, ".")
                        set dotted_index to dotted_cursor + dotted_offset
                        set dotted_section to text.slice(dotted_source, 0, dotted_index)
                        set dotted_key to text.slice(dotted_source, dotted_index + 1, length(dotted_source) - dotted_index - 1)
                        set dotted to _ini_lookup_value(config, dotted_section, dotted_key)
                        if dotted.found is yes then
                            give back dotted.value
                        end
                        set dotted_cursor to dotted_index + 1
                        set dotted_remaining to text.slice(dotted_source, dotted_cursor, length(dotted_source) - dotted_cursor)
                    end
                    give back answer
                end
            end
        else if answer is nothing then
            if not is_text(lookup_key) then
                set answer to lookup_key
                set lookup_key to lookup_section
                set lookup_section to ""
            end
        end
        set result to _ini_lookup_value(config, lookup_section, lookup_key)
        if result.found is yes then
            give back result.value
        end
        give back answer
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
        set direct to _ini_lookup_value(config, lookup_section, lookup_key)
        if direct.found is yes then
            give back yes
        end
        if dotted_form is yes then
            if is_text(dotted_source) then
                set dotted_cursor to 0
                set dotted_remaining to dotted_source
                while text.index_of(dotted_remaining, ".") is not nothing
                    set dotted_offset to text.index_of(dotted_remaining, ".")
                    set dotted_index to dotted_cursor + dotted_offset
                    set dotted_section to text.slice(dotted_source, 0, dotted_index)
                    set dotted_key to text.slice(dotted_source, dotted_index + 1, length(dotted_source) - dotted_index - 1)
                    if _ini_lookup_value(config, dotted_section, dotted_key).found is yes then
                        give back yes
                    end
                    set dotted_cursor to dotted_index + 1
                    set dotted_remaining to text.slice(dotted_source, dotted_cursor, length(dotted_source) - dotted_cursor)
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
    to _ini_decode_value(value, inline_prefixes, strip_quotes)
        set decoded to _ini_strip_inline_comment(value, inline_prefixes)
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
        set strip_quotes to _ini_option(settings, "strip_quotes", no)
        set candidates to [value, "\"" + value + "\"", "'" + value + "'"]
        for each candidate in candidates
            if _ini_decode_value(candidate, inline_prefixes, strip_quotes) is value then
                give back candidate
            end
        end
        _ini_fail("value cannot be safely encoded for the configured INI options")
        give back value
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
            give back _ini_encode_text(to_text(value), settings)
        end
        if is_list(value) or is_record(value) then
            set rendered to ""
            try
                set rendered to json.stringify(value)
            catch problem
                set rendered to to_text(value)
            end
            give back _ini_encode_text(rendered, settings)
        end
        give back _ini_encode_text(to_text(value), settings)
    end
    to _ini_candidate_lines(key, value, encoded, delimiters)
        if value is nothing then
            give back [key]
        end
        set candidates to []
        for each delimiter in delimiters
            set candidates to push(candidates, key + " " + delimiter + " " + encoded)
        end
        if encoded is "" then
            for each delimiter in delimiters
                set candidates to push(candidates, key + delimiter + encoded)
            end
        end
        give back candidates
    end
    to _ini_line_encodes(line, key, value, delimiters, comment_prefixes, inline_prefixes, strip_quotes, allow_no_value)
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
            give back text.trim(_ini_strip_inline_comment(stripped, inline_prefixes)) is key
        end
        if value is nothing then
            give back no
        end
        set parsed_key to text.trim(text.slice(stripped, 0, separator))
        if parsed_key is not key then
            give back no
        end
        set parsed_value to text.slice(stripped, separator + 1, length(stripped) - separator - 1)
        set parsed_value to text.trim(_ini_strip_inline_comment(parsed_value, inline_prefixes))
        if strip_quotes then
            set parsed_value to _ini_unquote(parsed_value)
        end
        give back parsed_value is value
    end
    to _ini_render_pair(key, value, delimiters, comment_prefixes, settings)
        _ini_validate_output_key(key, delimiters, comment_prefixes)
        set inline_prefixes to _ini_option(settings, "inline_comment_prefixes", [])
        set strip_quotes to _ini_option(settings, "strip_quotes", no)
        set allow_no_value to _ini_option(settings, "allow_no_value", no)
        if value is nothing then
            if allow_no_value is not yes then
                _ini_fail("cannot serialize a key without a value unless allow_no_value is enabled")
            end
            if _ini_strip_inline_comment(key, inline_prefixes) is not key then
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
        set candidates to _ini_candidate_lines(key, value, encoded, delimiters)
        for each candidate in candidates
            if _ini_line_encodes(candidate, key, expected, delimiters, comment_prefixes, inline_prefixes, strip_quotes, allow_no_value) then
                if length(candidate) > INI_MAX_LINE_CHARS then
                    _ini_fail("serialized line exceeds maximum length")
                end
                give back candidate
            end
        end
        _ini_fail("value cannot be safely encoded for the configured INI options")
        give back key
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
        else if is_text(sc_target_value) then
            if _ini_option(sc_settings, "strip_quotes", no) is yes then
                _ini_validate_line_safe_text(sc_target_value)
            else
                _ini_validate_value_text(sc_target_value)
            end
        end
        set sc_root to _ini_root_record(sc_config)
        set sc_section_records to _ini_sections_record(sc_config)
        set sc_order to _ini_order_of(sc_config)
        _ini_validate_order_sections(sc_order, sc_section_records)
        if sc_target_section is "" then
            set sc_root to _ini_record_set(sc_root, sc_target_key, sc_target_value)
        else
            if _ini_section_exists(sc_config, sc_target_section) then
                set sc_existing to collections.field(sc_section_records, sc_target_section)
                if not is_record(sc_existing) then
                    set sc_existing to _ini_empty_record()
                end
                set sc_updated to _ini_record_set(sc_existing, sc_target_key, sc_target_value)
                set sc_section_records to _ini_record_set(sc_section_records, sc_target_section, sc_updated)
            else
                set sc_order to push(sc_order, sc_target_section)
                set sc_section_records to _ini_record_set(sc_section_records, sc_target_section, collections.namedtuple([sc_target_key], [sc_target_value]))
            end
        end
        set sc_result to {kind: INI_KIND, version: INI_VERSION, order: sc_order, root: sc_root, sections: sc_section_records, options: _ini_config_options(sc_config)}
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
    to stringify(config)
        if not is_record(config) then
            _ini_fail("stringify expects an ini config")
        end
        set config to _ini_as_config(config)
        set settings to _ini_config_options(config)
        set delimiters to _ini_option(settings, "delimiters", ["="])
        set comment_prefixes to _ini_option(settings, "comment_prefixes", INI_DEFAULT_COMMENTS)
        set lines to []
        set root to _ini_root_record(config)
        set order to _ini_order_of(config)
        set section_records to _ini_sections_record(config)
        for each key in keys(root)
            append("lines", _ini_render_pair(key, collections.field(root, key), delimiters, comment_prefixes, settings))
        end
        for each name in order
            _ini_validate_section_name(name)
            if is_record(section_records) then
                if name is in keys(section_records) then
                    set record to collections.field(section_records, name)
                    if is_record(record) then
                        if length(lines) > 0 then
                            append("lines", "")
                        end
                        append("lines", "[" + name + "]")
                        for each key in keys(record)
                            append("lines", _ini_render_pair(key, collections.field(record, key), delimiters, comment_prefixes, settings))
                        end
                    end
                end
            end
        end
        if length(lines) is 0 then
            give back ""
        end
        if length(lines) + 1 > INI_MAX_LINES then
            _ini_fail("serialized output exceeds maximum line count")
        end
        set total_chars to 0
        for each rendered_line in lines
            if length(rendered_line) > INI_MAX_LINE_CHARS then
                _ini_fail("serialized line exceeds maximum length")
            end
            set total_chars to total_chars + length(rendered_line) + 1
        end
        if total_chars > INI_MAX_SOURCE_CHARS then
            _ini_fail("serialized output exceeds maximum size")
        end
        give back text.join(lines, "\n") + "\n"
    end
    export parse_ini, get_key, set_key, set_root_key, set_no_value, sections, stringify, has_key, section_keys
end
