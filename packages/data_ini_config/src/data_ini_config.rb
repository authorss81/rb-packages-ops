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
    to _ini_fail(reason)
        assert(no, "data_ini_config: " + reason)
        give back nothing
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
    to _ini_bool_option(options, key, fallback)
        if not is_record(options) then
            give back fallback
        end
        if not (key is in keys(options)) then
            give back fallback
        end
        set value to collections.field(options, key)
        if type_of(value) is "yes/no" then
            give back value
        end
        if value is nothing then
            give back fallback
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            give back yes
        end
        if is_text(value) then
            set lowered to lowercase(text.trim(value))
            if lowered is "false" or lowered is "no" or lowered is "off" or lowered is "0" or lowered is "" then
                give back no
            end
            give back yes
        end
        give back yes
    end
    to _ini_truthy(value)
        if value is nothing then
            give back no
        end
        if type_of(value) is "yes/no" then
            give back value
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            give back yes
        end
        if is_text(value) then
            set lowered to lowercase(text.trim(value))
            if lowered is "" or lowered is "false" or lowered is "no" or lowered is "off" or lowered is "0" then
                give back no
            end
            give back yes
        end
        give back yes
    end
    to _ini_delimiter_list(value)
        set items to []
        if is_list(value) then
            set items to value
        else if is_text(value) then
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
            set out to push(out, item)
        end
        give back out
    end
    to _ini_validate_prefix_text(item)
        if item is "" then
            _ini_fail("comment prefixes must not be empty")
        end
        if text.index_of(item, bytes.text([0])) is not nothing then
            _ini_fail("comment prefixes must not contain NUL bytes")
        end
        if text.index_of(item, "\n") is not nothing then
            _ini_fail("comment prefixes must not contain a newline")
        end
        if text.index_of(item, "\r") is not nothing then
            _ini_fail("comment prefixes must not contain a carriage return")
        end
        give back item
    end
    to _ini_prefix_list(value)
        if is_list(value) then
            set out to []
            for each item in value
                if not is_text(item) then
                    _ini_fail("each comment prefix must be text")
                end
                set out to push(out, _ini_validate_prefix_text(item))
            end
            give back out
        end
        if is_text(value) then
            if value is "" then
                give back []
            end
            give back [_ini_validate_prefix_text(value)]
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
        set comment_prefixes to _ini_prefix_list(_ini_option(options, "comment_prefixes", INI_DEFAULT_COMMENTS))
        set inline_prefixes to _ini_prefix_list(_ini_option(options, "inline_comment_prefixes", []))
        give back {delimiters: delimiters, comment_prefixes: comment_prefixes, inline_comment_prefixes: inline_prefixes, allow_no_value: _ini_bool_option(options, "allow_no_value", no), strict: _ini_bool_option(options, "strict", yes), case_sensitive: _ini_bool_option(options, "case_sensitive", yes), strip_quotes: _ini_bool_option(options, "strip_quotes", no)}
    end
    to _ini_config_options(config)
        if is_record(config) then
            if "options" is in keys(config) then
                set options to collections.field(config, "options")
                if is_record(options) then
                    give back _ini_normalize_options(options)
                end
            end
        end
        give back _ini_normalize_options(nothing)
    end
    to _ini_is_config(config)
        if not is_record(config) then
            give back no
        end
        set names to keys(config)
        if not ("kind" is in names) then
            give back no
        end
        if collections.field(config, "kind") is not INI_KIND then
            give back no
        end
        if not ("order" is in names) then
            give back no
        end
        if not ("root" is in names) then
            give back no
        end
        if not ("sections" is in names) then
            give back no
        end
        if not is_list(collections.field(config, "order")) then
            give back no
        end
        if not is_record(collections.field(config, "root")) then
            give back no
        end
        if not is_record(collections.field(config, "sections")) then
            give back no
        end
        give back yes
    end
    to _ini_from_plain_record(_ini_fpr_config)
        set _ini_fpr_root to _ini_empty_record()
        set _ini_fpr_order to []
        set _ini_fpr_sections to _ini_empty_record()
        for each _ini_fpr_name in keys(_ini_fpr_config)
            set _ini_fpr_value to collections.field(_ini_fpr_config, _ini_fpr_name)
            if is_record(_ini_fpr_value) then
                set _ini_fpr_order to push(_ini_fpr_order, _ini_fpr_name)
                set _ini_fpr_sections to _ini_record_set(_ini_fpr_sections, _ini_fpr_name, _ini_fpr_value)
            else
                set _ini_fpr_root to _ini_record_set(_ini_fpr_root, _ini_fpr_name, _ini_fpr_value)
            end
        end
        give back {kind: INI_KIND, version: INI_VERSION, order: _ini_fpr_order, root: _ini_fpr_root, sections: _ini_fpr_sections, options: _ini_normalize_options(nothing)}
    end
    to _ini_as_config(config)
        if _ini_is_config(config) then
            give back config
        end
        if is_record(config) then
            give back _ini_from_plain_record(config)
        end
        give back config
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
    to _ini_copy_list(items)
        set out to []
        for each item in items
            set out to push(out, item)
        end
        give back out
    end
    to _ini_case_name(value, case_sensitive)
        if case_sensitive then
            give back value
        end
        give back lowercase(value)
    end
    to _ini_case_sensitive(config)
        set options to _ini_config_options(config)
        give back _ini_option(options, "case_sensitive", yes)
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
    to _ini_list_replace(items, position, value)
        set out to []
        set index to 0
        for each item in items
            if index is position then
                set out to push(out, value)
            else
                set out to push(out, item)
            end
            set index to index + 1
        end
        give back out
    end
    to _ini_record_set(record, key, value)
        set names to []
        set values to []
        set found to no
        if is_record(record) then
            for each name in keys(record)
                set names to push(names, name)
                if name is key then
                    set values to push(values, value)
                    set found to yes
                else
                    set values to push(values, collections.field(record, name))
                end
            end
        end
        if found is no then
            set names to push(names, key)
            set values to push(values, value)
        end
        give back collections.namedtuple(names, values)
    end
    to _ini_has_prefix(value, prefixes)
        for each prefix in prefixes
            if starts_with(value, prefix) then
                give back yes
            end
        end
        give back no
    end
    to _ini_reject_nul(value)
        if text.index_of(value, bytes.text([0])) is not nothing then
            _ini_fail("text must not contain NUL bytes")
        end
        give back value
    end
    to _ini_validate_section_name(name)
        if not is_text(name) then
            _ini_fail("section name must be text")
        end
        if name is "" then
            _ini_fail("section name must not be empty")
        end
        if text.trim(name) is not name then
            _ini_fail("section name must not have surrounding whitespace")
        end
        _ini_reject_nul(name)
        if text.index_of(name, "\n") is not nothing then
            _ini_fail("section name must not contain a newline")
        end
        if text.index_of(name, "\r") is not nothing then
            _ini_fail("section name must not contain a carriage return")
        end
        if text.index_of(name, "[") is not nothing then
            _ini_fail("section name must not contain '['")
        end
        if text.index_of(name, "]") is not nothing then
            _ini_fail("section name must not contain ']'")
        end
        give back name
    end
    to _ini_validate_key(key)
        if not is_text(key) then
            _ini_fail("key must be text")
        end
        if key is "" then
            _ini_fail("key must not be empty")
        end
        if text.trim(key) is not key then
            _ini_fail("key must not have surrounding whitespace")
        end
        _ini_reject_nul(key)
        if text.index_of(key, "\n") is not nothing then
            _ini_fail("key must not contain a newline")
        end
        if text.index_of(key, "\r") is not nothing then
            _ini_fail("key must not contain a carriage return")
        end
        give back key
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
    to _ini_strip_inline_comment(value, prefixes)
        if length(prefixes) is 0 then
            give back value
        end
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
                if character is "\"" or character is "'" then
                    if _ini_can_open_quote(value, index) then
                        if _ini_has_closing_quote(value, index, character) then
                            set quote to character
                        end
                    end
                else if index is 0 then
                    if _ini_has_prefix(text.slice(value, index, length(value) - index), prefixes) then
                        give back text.slice(value, 0, index)
                    end
                else
                    set previous to text.slice(value, index - 1, 1)
                    if previous is " " or previous is "\t" then
                        if _ini_has_prefix(text.slice(value, index, length(value) - index), prefixes) then
                            give back text.slice(value, 0, index)
                        end
                    end
                end
            end
            set index to index + 1
        end
        give back value
    end
    to _ini_make_config(order, root_keys, root_values, section_keys, section_values, options)
        set section_names to []
        set section_records to []
        set index to 0
        while index < length(order)
            set section_names to push(section_names, order[index])
            set section_records to push(section_records, collections.namedtuple(section_keys[index], section_values[index]))
            set index to index + 1
        end
        give back {kind: INI_KIND, version: INI_VERSION, order: order, root: collections.namedtuple(root_keys, root_values), sections: collections.namedtuple(section_names, section_records), options: options}
    end
    to parse_ini(source, options)
        if is_list(source) then
            for each line in source
                if not is_text(line) then
                    _ini_fail("parse_ini expects a list of text lines")
                end
            end
            set source to text.join(source, "\n")
        end
        if not is_text(source) then
            _ini_fail("parse_ini expects text or a list of lines")
        end
        set settings to _ini_normalize_options(options)
        set strict to _ini_option(settings, "strict", yes)
        set case_sensitive to _ini_option(settings, "case_sensitive", yes)
        set delimiters to _ini_option(settings, "delimiters", ["=", ":"])
        set comment_prefixes to _ini_option(settings, "comment_prefixes", INI_DEFAULT_COMMENTS)
        set inline_prefixes to _ini_option(settings, "inline_comment_prefixes", [])
        set allow_no_value to _ini_option(settings, "allow_no_value", no)
        set strip_quotes to _ini_option(settings, "strip_quotes", no)
        set text_source to source
        if starts_with(text_source, INI_BOM) then
            set text_source to text.slice(text_source, 1, length(text_source) - 1)
        end
        set text_source to text.replace(text_source, "\r\n", "\n")
        set text_source to text.replace(text_source, "\r", "\n")
        _ini_reject_nul(text_source)
        set lines to text.split(text_source, "\n")
        set order to []
        set root_keys to []
        set root_values to []
        set section_keys to []
        set section_values to []
        set current to ""
        for each line in lines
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
                set found_section to _ini_index_of(order, name)
                if found_section is -1 then
                    set order to push(order, name)
                    set section_keys to push(section_keys, [])
                    set section_values to push(section_values, [])
                else
                    if strict then
                        _ini_fail("duplicate section '" + name + "'")
                    end
                end
                set current to name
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
                    set value to text.slice(stripped, separator + 1, length(stripped) - separator - 1)
                    set value to _ini_strip_inline_comment(value, inline_prefixes)
                    set value to text.trim(value)
                    if strip_quotes then
                        set value to _ini_unquote(value)
                    end
                end
                _ini_validate_key(key)
                set key to _ini_case_name(key, case_sensitive)
                if current is "" then
                    set position to _ini_index_of(root_keys, key)
                    if position is -1 then
                        set root_keys to push(root_keys, key)
                        set root_values to push(root_values, value)
                    else
                        if strict then
                            _ini_fail("duplicate key '" + key + "' in the root section")
                        end
                        set root_values to _ini_list_replace(root_values, position, value)
                    end
                else
                    set section_index to _ini_index_of(order, current)
                    set keys_for_section to section_keys[section_index]
                    set values_for_section to section_values[section_index]
                    set position to _ini_index_of(keys_for_section, key)
                    if position is -1 then
                        set keys_for_section to push(keys_for_section, key)
                        set values_for_section to push(values_for_section, value)
                    else
                        if strict then
                            _ini_fail("duplicate key '" + key + "' in section '" + current + "'")
                        end
                        set values_for_section to _ini_list_replace(values_for_section, position, value)
                    end
                    set section_keys to _ini_list_replace(section_keys, section_index, keys_for_section)
                    set section_values to _ini_list_replace(section_values, section_index, values_for_section)
                end
            end
        end
        give back _ini_make_config(order, root_keys, root_values, section_keys, section_values, settings)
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
    to _ini_validate_order_sections(order, section_records)
        if not is_list(order) then
            _ini_fail("config order must be a list")
        end
        if not is_record(section_records) then
            _ini_fail("config sections must be a record")
        end
        set seen to []
        for each name in order
            if not is_text(name) then
                _ini_fail("section name must be text")
            end
            if _ini_index_of(seen, name) is not -1 then
                _ini_fail("duplicate section '" + name + "' in config order")
            end
            set seen to push(seen, name)
            if _ini_index_of(keys(section_records), name) is -1 then
                _ini_fail("section '" + name + "' is missing from config sections")
            end
            if not is_record(collections.field(section_records, name)) then
                _ini_fail("section '" + name + "' must be a record")
            end
        end
        for each name in keys(section_records)
            if _ini_index_of(seen, name) is -1 then
                _ini_fail("section '" + name + "' is not listed in config order")
            end
        end
        give back nothing
    end
    to _ini_set_config_value(config, section, key, value)
        if not is_record(config) then
            _ini_fail("set_key expects an ini config")
        end
        set config to _ini_as_config(config)
        set target_section to section
        set target_key to key
        set target_value to value
        if target_section is nothing then
            set target_section to ""
        end
        if not is_text(target_section) then
            _ini_fail("section must be text")
        end
        if not is_text(target_key) then
            _ini_fail("key must be text")
        end
        set case_sensitive to _ini_case_sensitive(config)
        set target_section to _ini_case_name(target_section, case_sensitive)
        set target_key to _ini_case_name(target_key, case_sensitive)
        if target_section is not "" then
            _ini_validate_section_name(target_section)
        end
        set settings to _ini_config_options(config)
        _ini_validate_output_key(target_key, _ini_option(settings, "delimiters", ["="]), _ini_option(settings, "comment_prefixes", INI_DEFAULT_COMMENTS))
        if target_value is nothing then
            if _ini_option(settings, "allow_no_value", no) is not yes then
                _ini_fail("set_key cannot write a key without a value unless allow_no_value is enabled")
            end
        else if is_text(target_value) then
            if _ini_option(settings, "strip_quotes", no) is yes then
                _ini_validate_line_safe_text(target_value)
            else
                _ini_validate_value_text(target_value)
            end
        end
        set root to _ini_root_record(config)
        set section_records to _ini_sections_record(config)
        set order to _ini_order_of(config)
        _ini_validate_order_sections(order, section_records)
        if target_section is "" then
            set root to _ini_record_set(root, target_key, target_value)
        else
            if _ini_section_exists(config, target_section) then
                set existing to collections.field(section_records, target_section)
                if not is_record(existing) then
                    set existing to _ini_empty_record()
                end
                set updated to _ini_record_set(existing, target_key, target_value)
                set section_records to _ini_record_set(section_records, target_section, updated)
            else
                set order to push(order, target_section)
                set section_records to _ini_record_set(section_records, target_section, collections.namedtuple([target_key], [target_value]))
            end
        end
        give back {kind: INI_KIND, version: INI_VERSION, order: order, root: root, sections: section_records, options: _ini_config_options(config)}
    end
    to set_root_key(config, key, value)
        give back _ini_set_config_value(config, "", key, value)
    end
    to set_no_value(config, section, key)
        give back _ini_set_config_value(config, section, key, nothing)
    end
    to set_key(config, section, key, value)
        if not is_record(config) then
            _ini_fail("set_key expects an ini config")
        end
        set config to _ini_as_config(config)
        if value is nothing and key is not nothing then
            if not is_text(key) then
                give back _ini_set_config_value(config, "", section, key)
            end
            if section is nothing then
                give back _ini_set_config_value(config, "", key, nothing)
            end
            if not is_text(section) then
                give back _ini_set_config_value(config, section, key, value)
            end
            if section is "" then
                give back _ini_set_config_value(config, "", key, nothing)
            end
            if _ini_section_exists(config, section) then
                give back _ini_set_config_value(config, "", section, key)
            end
            if _ini_option(_ini_config_options(config), "allow_no_value", no) is yes then
                give back _ini_set_config_value(config, "", section, key)
            end
            _ini_fail("set_key cannot write a key without a value unless allow_no_value is enabled")
        end
        give back _ini_set_config_value(config, section, key, value)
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
    to _ini_render_pair(key, value, delimiter, delimiters, comment_prefixes, settings)
        _ini_validate_output_key(key, delimiters, comment_prefixes)
        if value is nothing then
            if _ini_option(settings, "allow_no_value", no) is not yes then
                _ini_fail("cannot serialize a key without a value unless allow_no_value is enabled")
            end
            set inline_prefixes to _ini_option(settings, "inline_comment_prefixes", [])
            if _ini_strip_inline_comment(key, inline_prefixes) is not key then
                _ini_fail("no-value key cannot be safely encoded for the configured inline comment prefixes")
            end
            give back key
        end
        give back key + " " + delimiter + " " + _ini_value_text(value, settings)
    end
    to stringify(config)
        if not is_record(config) then
            _ini_fail("stringify expects an ini config")
        end
        set config to _ini_as_config(config)
        if "options" is in keys(config) then
            if not is_record(collections.field(config, "options")) then
                _ini_fail("config options must be a record")
            end
        end
        set settings to _ini_config_options(config)
        set delimiters to _ini_option(settings, "delimiters", ["="])
        set delimiter to delimiters[0]
        set comment_prefixes to _ini_option(settings, "comment_prefixes", INI_DEFAULT_COMMENTS)
        set lines to []
        set root to _ini_root_record(config)
        set order to _ini_order_of(config)
        set section_records to _ini_sections_record(config)
        _ini_validate_order_sections(order, section_records)
        for each key in keys(root)
            set lines to push(lines, _ini_render_pair(key, collections.field(root, key), delimiter, delimiters, comment_prefixes, settings))
        end
        for each name in order
            _ini_validate_section_name(name)
            if is_record(section_records) then
                if name is in keys(section_records) then
                    set record to collections.field(section_records, name)
                    if is_record(record) then
                        if length(lines) > 0 then
                            set lines to push(lines, "")
                        end
                        set lines to push(lines, "[" + name + "]")
                        for each key in keys(record)
                            set lines to push(lines, _ini_render_pair(key, collections.field(record, key), delimiter, delimiters, comment_prefixes, settings))
                        end
                    end
                end
            end
        end
        if length(lines) is 0 then
            give back ""
        end
        give back text.join(lines, "\n") + "\n"
    end
    export parse_ini, get_key, set_key, set_root_key, set_no_value, sections, stringify, has_key, section_keys
end
