// data_csv_table - pure Redblue RFC 4180 header-indexed CSV tables.
//
// A table is a record with an ordered header, ordered data rows, a header
// index, and the normalized parser/writer options. The public surface covers
// parsing, construction from rows, column selection, equality filtering,
// grouped counts, canonical serialization, and small immutable mutations.
module data_csv_table
    constant DCT_KIND to "data_csv_table.table"
    constant DCT_VERSION to 2
    constant DCT_BOM to "﻿"
    constant DCT_DEFAULT_MAX_INPUT_CHARS to 10000000
    constant DCT_DEFAULT_MAX_ROWS to 1000000
    constant DCT_DEFAULT_MAX_COLUMNS to 100000
    constant DCT_DEFAULT_MAX_FIELD_CHARS to 1000000
    constant DCT_DEFAULT_MAX_OUTPUT_CHARS to 20000000
    constant DCT_DEFAULT_MAX_GROUPS to 10000
    constant DCT_DEFAULT_MAX_TOTAL_CELLS to 10000000
    constant DCT_DEFAULT_MAX_TOTAL_CHARS to 20000000
    constant DCT_INDEX_FALLBACK_KEY to "dct_index_fallback"
    constant DCT_MAX_OPTION_KEYS to 128
    constant DCT_MAX_CUSTOM_OPTION_KEYS to 64
    constant DCT_MAX_OPTION_KEY_CHARS to 128
    constant DCT_MAX_OPTION_WORD_CHARS to 64
    constant DCT_MAX_COMMENT_CHARS to 64
    constant DCT_MAX_FORMULA_PREFIX_CHARS to 16
    constant DCT_MAX_SAFE_INTEGER to 9007199254740991
    constant DCT_VALIDATED_KEY to "dct_validated"
    constant DCT_VALIDATED_TOKEN to "data_csv_table:validated:v2:6b1f4d8a9c2e7f30"
    constant DCT_MAX_INPUT_CHARS_LIMIT to 100000000
    constant DCT_MAX_ROWS_LIMIT to 100000000
    constant DCT_MAX_COLUMNS_LIMIT to 10000000
    constant DCT_MAX_FIELD_CHARS_LIMIT to 100000000
    constant DCT_MAX_OUTPUT_CHARS_LIMIT to 200000000
    constant DCT_MAX_GROUPS_LIMIT to 1000000
    constant DCT_MAX_TOTAL_CELLS_LIMIT to 100000000
    constant DCT_MAX_TOTAL_CHARS_LIMIT to 200000000
    to _dct_fail(reason)
        assert(no, "data_csv_table: " + reason)
        // Defense in depth: if a host disables assertion checks, still raise an
        // unconditional host runtime failure instead of returning a usable value.
        // Indexing an empty list aborts in every runtime configuration and
        // cannot be stubbed through math or text coercion.
        set dct_fail_impossible to [][0]
        give back dct_fail_impossible
    end
    to _dct_limit_option(options, key_name, fallback, max_value)
        set dct_limit_value to _dct_option(options, key_name, fallback)
        if not _dct_is_whole_number(dct_limit_value) then
            _dct_fail(key_name + " must be a whole number")
        end
        if dct_limit_value < 0 then
            _dct_fail(key_name + " must not be negative")
        end
        if dct_limit_value > max_value then
            _dct_fail(key_name + " must be at most " + to_text(max_value))
        end
        give back dct_limit_value
    end
    to _dct_option(options, key_name, fallback)
        if is_record(options) then
            if key_name is in keys(options) then
                give back collections.field(options, key_name)
            end
        end
        give back fallback
    end
    to _dct_is_alias_key(key_name)
        if key_name is "separator" or key_name is "quote_char" or key_name is "escape_char" or key_name is "comment_prefix" or key_name is "trim" or key_name is "newline" or key_name is "max_cells" or key_name is "max_total_field_chars" or key_name is "max_total_cell_chars" then
            give back yes
        end
        give back no
    end
    to _dct_alias_key(key_name)
        if key_name is "separator" then
            give back "delimiter"
        end
        if key_name is "quote_char" then
            give back "quote"
        end
        if key_name is "escape_char" then
            give back "escape"
        end
        if key_name is "comment_prefix" then
            give back "comment"
        end
        if key_name is "trim" then
            give back "trim_fields"
        end
        if key_name is "newline" then
            give back "line_ending"
        end
        if key_name is "max_cells" then
            give back "max_total_cells"
        end
        if key_name is "max_total_field_chars" or key_name is "max_total_cell_chars" then
            give back "max_total_chars"
        end
        give back key_name
    end
    to _dct_known_option_keys()
        give back ["kind", "version", "delimiter", "separator", "quote", "quote_char", "escape", "escape_char", "comment", "comment_prefix", "strict", "trim_fields", "trim", "skip_empty_lines", "has_header", "header", "include_header", "strict_width", "allow_duplicate_headers", "allow_space_after_quote", "quote_all", "trailing_newline", "line_ending", "newline", "neutralize_formulas", "formula_prefix", "zero_width_rows", "max_input_chars", "max_rows", "max_columns", "max_field_chars", "max_output_chars", "max_groups", "max_total_cells", "max_cells", "max_total_chars", "max_total_field_chars", "max_total_cell_chars", "allow_lossy_projection", "lossy_projection_explicit", "case_sensitive"]
    end
    to _dct_is_near_option_key(unknown_key, known_key)
        if unknown_key is known_key then
            give back no
        end
        set dct_near_unknown_length to length(unknown_key)
        if dct_near_unknown_length is 0 then
            give back no
        end
        // Cap attacker-controlled option names before any character scanning.
        if dct_near_unknown_length > 64 then
            give back no
        end
        if text.slice(unknown_key, 0, 1) is not text.slice(known_key, 0, 1) then
            give back no
        end
        set dct_near_known_length to length(known_key)
        if dct_near_unknown_length > dct_near_known_length + 1 then
            give back no
        end
        if dct_near_known_length > dct_near_unknown_length + 1 then
            give back no
        end
        if dct_near_unknown_length is dct_near_known_length then
            set dct_near_diff to 0
            set dct_near_bad_one to nothing
            set dct_near_bad_two to nothing
            set dct_near_pos to 0
            while dct_near_pos < dct_near_unknown_length
                if text.slice(unknown_key, dct_near_pos, 1) is not text.slice(known_key, dct_near_pos, 1) then
                    set dct_near_diff to dct_near_diff + 1
                    if dct_near_bad_one is nothing then
                        set dct_near_bad_one to dct_near_pos
                    else
                        if dct_near_bad_two is nothing then
                            set dct_near_bad_two to dct_near_pos
                        else
                            give back no
                        end
                    end
                end
                set dct_near_pos to dct_near_pos + 1
            end
            if dct_near_diff is 1 then
                give back yes
            end
            if dct_near_diff is 2 then
                if dct_near_bad_two is dct_near_bad_one + 1 then
                    if text.slice(unknown_key, dct_near_bad_one, 1) is text.slice(known_key, dct_near_bad_two, 1) then
                        if text.slice(unknown_key, dct_near_bad_two, 1) is text.slice(known_key, dct_near_bad_one, 1) then
                            give back yes
                        end
                    end
                end
            end
            give back no
        end
        set dct_near_short to unknown_key
        set dct_near_long to known_key
        if dct_near_unknown_length > dct_near_known_length then
            set dct_near_short to known_key
            set dct_near_long to unknown_key
        end
        set dct_near_short_pos to 0
        set dct_near_long_pos to 0
        set dct_near_skips to 0
        while dct_near_short_pos < length(dct_near_short)
            if dct_near_long_pos >= length(dct_near_long) then
                give back no
            end
            if text.slice(dct_near_short, dct_near_short_pos, 1) is text.slice(dct_near_long, dct_near_long_pos, 1) then
                set dct_near_short_pos to dct_near_short_pos + 1
            else
                set dct_near_skips to dct_near_skips + 1
            end
            set dct_near_long_pos to dct_near_long_pos + 1
        end
        if dct_near_long_pos < length(dct_near_long) then
            set dct_near_skips to dct_near_skips + 1
        end
        give back dct_near_skips <= 1
    end
    to _dct_validate_option_keys(options)
        if not is_record(options) then
            give back nothing
        end
        set dct_validate_option_keys to keys(options)
        if length(dct_validate_option_keys) > DCT_MAX_OPTION_KEYS then
            _dct_fail("option key count " + to_text(length(dct_validate_option_keys)) + " exceeds max_option_keys " + to_text(DCT_MAX_OPTION_KEYS))
        end
        set dct_validate_known_keys to _dct_known_option_keys()
        set dct_validate_known_map to collections.defaultdict(no)
        for each dct_validate_known in dct_validate_known_keys
            set dct_validate_known_map to collections.put(dct_validate_known_map, dct_validate_known, yes)
        end
        set dct_validate_custom_count to 0
        for each dct_validate_key in dct_validate_option_keys
            if not is_text(dct_validate_key) then
                _dct_fail("option names must be text")
            end
            if length(dct_validate_key) > DCT_MAX_OPTION_KEY_CHARS then
                _dct_fail("option name length " + to_text(length(dct_validate_key)) + " exceeds max_option_key_chars " + to_text(DCT_MAX_OPTION_KEY_CHARS))
            end
            if starts_with(dct_validate_key, "dct_") then
                _dct_fail("option '" + _dct_error_token(dct_validate_key) + "' is reserved")
            end
            if collections.get(dct_validate_known_map, dct_validate_key).value is no then
                set dct_validate_custom_count to dct_validate_custom_count + 1
                if dct_validate_custom_count > DCT_MAX_CUSTOM_OPTION_KEYS then
                    _dct_fail("custom option key count " + to_text(dct_validate_custom_count) + " exceeds max_custom_option_keys " + to_text(DCT_MAX_CUSTOM_OPTION_KEYS))
                end
                for each dct_validate_known in dct_validate_known_keys
                    if _dct_is_near_option_key(dct_validate_key, dct_validate_known) then
                        _dct_fail("unknown option '" + _dct_error_token(dct_validate_key) + "' (did you mean '" + dct_validate_known + "'?)")
                    end
                end
            end
        end
        set dct_validate_canonical_seen to collections.defaultdict(no)
        set dct_validate_canonical_values to collections.defaultdict(nothing)
        set dct_validate_canonical_names to collections.defaultdict("")
        for each dct_validate_key in dct_validate_option_keys
            set dct_validate_canonical to dct_validate_key
            if _dct_is_alias_key(dct_validate_key) then
                set dct_validate_canonical to _dct_alias_key(dct_validate_key)
            end
            set dct_validate_key_value to collections.field(options, dct_validate_key)
            if collections.get(dct_validate_canonical_seen, dct_validate_canonical).value is yes then
                if _dct_alias_values_conflict(dct_validate_canonical, collections.get(dct_validate_canonical_values, dct_validate_canonical).value, dct_validate_key_value) then
                    _dct_fail("conflicting options '" + collections.get(dct_validate_canonical_names, dct_validate_canonical).value + "' and '" + dct_validate_key + "'")
                end
            else
                set dct_validate_canonical_seen to collections.put(dct_validate_canonical_seen, dct_validate_canonical, yes)
                set dct_validate_canonical_values to collections.put(dct_validate_canonical_values, dct_validate_canonical, dct_validate_key_value)
                set dct_validate_canonical_names to collections.put(dct_validate_canonical_names, dct_validate_canonical, dct_validate_key)
            end
        end
        give back nothing
    end
    to _dct_alias_normalize(canonical, value)
        if canonical is "line_ending" then
            give back _dct_line_ending(value)
        end
        if canonical is "trim_fields" then
            give back _dct_truthy(value, canonical)
        end
        if canonical is "quote" or canonical is "escape" or canonical is "comment" then
            if value is nothing then
                give back nothing
            end
            if is_text(value) and length(value) is 0 then
                give back nothing
            end
        end
        give back value
    end
    to _dct_alias_values_conflict(canonical, left_value, right_value)
        give back _dct_alias_normalize(canonical, left_value) is not _dct_alias_normalize(canonical, right_value)
    end
    to _dct_option_alias(options, canonical, alias, fallback)
        set dct_oa_has_canonical to no
        set dct_oa_has_alias to no
        if is_record(options) then
            set dct_oa_has_canonical to canonical is in keys(options)
            set dct_oa_has_alias to alias is in keys(options)
        end
        if dct_oa_has_canonical and dct_oa_has_alias then
            set dct_oa_canonical_value to collections.field(options, canonical)
            set dct_oa_alias_value to collections.field(options, alias)
            if _dct_alias_values_conflict(canonical, dct_oa_canonical_value, dct_oa_alias_value) then
                _dct_fail("conflicting options '" + canonical + "' and '" + alias + "'")
            end
            give back dct_oa_canonical_value
        end
        if dct_oa_has_canonical then
            give back collections.field(options, canonical)
        end
        if dct_oa_has_alias then
            give back collections.field(options, alias)
        end
        give back fallback
    end
    to _dct_alias_view(options, canonical, alias)
        if not is_record(options) then
            give back options
        end
        if canonical is in keys(options) then
            if alias is in keys(options) then
                _dct_option_alias(options, canonical, alias, nothing)
            end
            give back options
        end
        if alias is in keys(options) then
            set dct_av_value to collections.field(options, alias)
            set dct_av_names to []
            set dct_av_values to []
            for each dct_av_key in keys(options)
                if dct_av_key is not alias then
                    set dct_av_names to push(dct_av_names, dct_av_key)
                    set dct_av_values to push(dct_av_values, collections.field(options, dct_av_key))
                end
            end
            set dct_av_names to push(dct_av_names, canonical)
            set dct_av_values to push(dct_av_values, dct_av_value)
            give back _dct_safe_record(dct_av_names, dct_av_values, "options")
        end
        give back options
    end
    to _dct_normalize_aliases(override)
        if not is_record(override) then
            give back override
        end
        set dct_norm_keys to keys(override)
        set dct_norm_key_map to collections.defaultdict(no)
        set dct_norm_conflict_seen to collections.defaultdict(no)
        set dct_norm_conflict_values to collections.defaultdict(nothing)
        set dct_norm_conflict_names to collections.defaultdict("")
        for each dct_norm_check_key in dct_norm_keys
            set dct_norm_key_map to collections.put(dct_norm_key_map, dct_norm_check_key, yes)
        end
        for each dct_norm_check_key in dct_norm_keys
            set dct_norm_check_canonical to dct_norm_check_key
            if _dct_is_alias_key(dct_norm_check_key) then
                set dct_norm_check_canonical to _dct_alias_key(dct_norm_check_key)
            end
            set dct_norm_check_value to collections.field(override, dct_norm_check_key)
            if collections.get(dct_norm_conflict_seen, dct_norm_check_canonical).value is yes then
                if _dct_alias_values_conflict(dct_norm_check_canonical, collections.get(dct_norm_conflict_values, dct_norm_check_canonical).value, dct_norm_check_value) then
                    _dct_fail("conflicting options '" + collections.get(dct_norm_conflict_names, dct_norm_check_canonical).value + "' and '" + dct_norm_check_key + "'")
                end
            else
                set dct_norm_conflict_seen to collections.put(dct_norm_conflict_seen, dct_norm_check_canonical, yes)
                set dct_norm_conflict_values to collections.put(dct_norm_conflict_values, dct_norm_check_canonical, dct_norm_check_value)
                set dct_norm_conflict_names to collections.put(dct_norm_conflict_names, dct_norm_check_canonical, dct_norm_check_key)
            end
        end
        set dct_norm_names to []
        set dct_norm_values_map to collections.defaultdict(nothing)
        set dct_norm_seen to collections.defaultdict(no)
        for each dct_norm_key in dct_norm_keys
            if _dct_is_alias_key(dct_norm_key) is no then
                if collections.get(dct_norm_seen, dct_norm_key).value is no then
                    set dct_norm_names to push(dct_norm_names, dct_norm_key)
                    set dct_norm_seen to collections.put(dct_norm_seen, dct_norm_key, yes)
                end
                set dct_norm_values_map to collections.put(dct_norm_values_map, dct_norm_key, collections.field(override, dct_norm_key))
            end
        end
        for each dct_norm_key in dct_norm_keys
            if _dct_is_alias_key(dct_norm_key) then
                set dct_norm_canonical to _dct_alias_key(dct_norm_key)
                if collections.get(dct_norm_key_map, dct_norm_canonical).value is no then
                    if collections.get(dct_norm_seen, dct_norm_canonical).value is no then
                        set dct_norm_names to push(dct_norm_names, dct_norm_canonical)
                        set dct_norm_seen to collections.put(dct_norm_seen, dct_norm_canonical, yes)
                    end
                    set dct_norm_values_map to collections.put(dct_norm_values_map, dct_norm_canonical, collections.field(override, dct_norm_key))
                end
            end
        end
        set dct_norm_values to []
        for each dct_norm_name in dct_norm_names
            set dct_norm_values to push(dct_norm_values, collections.get(dct_norm_values_map, dct_norm_name).value)
        end
        give back _dct_safe_record(dct_norm_names, dct_norm_values, "options")
    end
    to _dct_truthy(value, key_name)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if value is nothing then
            _dct_fail(key_name + " must be a boolean (yes/no or true/false)")
        end
        if is_text(value) then
            if length(value) > DCT_MAX_OPTION_WORD_CHARS then
                _dct_fail(key_name + " value length " + to_text(length(value)) + " exceeds max_option_value_chars " + to_text(DCT_MAX_OPTION_WORD_CHARS))
            end
            set dct_truth_word to lowercase(text.trim(value))
            if dct_truth_word is "yes" or dct_truth_word is "true" or dct_truth_word is "on" or dct_truth_word is "1" then
                give back yes
            end
            if dct_truth_word is "no" or dct_truth_word is "false" or dct_truth_word is "off" or dct_truth_word is "0" then
                give back no
            end
            _dct_fail(key_name + " must be a boolean (yes/no or true/false)")
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            if value is 1 then
                give back yes
            end
            _dct_fail(key_name + " must be a boolean (yes/no or true/false)")
        end
        _dct_fail(key_name + " must be a boolean (yes/no or true/false)")
    end
    to _dct_is_whole_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value > DCT_MAX_SAFE_INTEGER then
            give back no
        end
        if value < 0 - DCT_MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end
    to _dct_reject_syntax_text(value, label)
        set dct_rst_pos to 0
        while dct_rst_pos < length(value)
            set dct_rst_char to text.slice(value, dct_rst_pos, 1)
            set dct_rst_code to _dct_char_code(dct_rst_char)
            if dct_rst_code is not 9 then
                if _dct_is_control_code(dct_rst_code) then
                    _dct_fail(label + " must not contain control or line-separator characters")
                end
                if dct_rst_code is 8232 or dct_rst_code is 8233 then
                    _dct_fail(label + " must not contain control or line-separator characters")
                end
            end
            set dct_rst_pos to dct_rst_pos + 1
        end
        give back nothing
    end
    to _dct_whole_text(value)
        if value is 0 then
            give back "0"
        end
        set dct_wt_digits to "0123456789"
        set dct_wt_out to ""
        set dct_wt_remaining to value
        while dct_wt_remaining > 0
            set dct_wt_digit to math.floor(dct_wt_remaining - math.floor(dct_wt_remaining / 10) * 10)
            if dct_wt_digit < 0 then
                set dct_wt_digit to 0
            end
            if dct_wt_digit > 9 then
                set dct_wt_digit to 9
            end
            set dct_wt_out to text.slice(dct_wt_digits, dct_wt_digit, 1) + dct_wt_out
            set dct_wt_remaining to math.floor(dct_wt_remaining / 10)
        end
        give back dct_wt_out
    end
    to _dct_number_text(value)
        if not is_number(value) then
            _dct_fail("value must be a number")
        end
        if value is not value or value - value is not 0 then
            _dct_fail("value must be a finite number")
        end
        if value > DCT_MAX_SAFE_INTEGER or value < 0 - DCT_MAX_SAFE_INTEGER then
            _dct_fail("numeric value " + to_text(value) + " exceeds safe integer range")
        end
        // The host's number-to-text conversion emits the shortest decimal that
        // round-trips back to the exact same IEEE-754 double. Re-implementing a
        // fixed-precision scaling routine here would collapse distinct doubles
        // (for example 1.0000000000000002 and 1) into the same CSV text.
        give back to_text(value)
    end
    to _dct_optional_char(value, label)
        if value is nothing then
            give back nothing
        end
        if not is_text(value) then
            _dct_fail(label + " must be a single character or nothing")
        end
        if length(value) is 0 then
            give back nothing
        end
        if length(value) is not 1 then
            _dct_fail(label + " must be a single character")
        end
        _dct_reject_syntax_text(value, label)
        give back value
    end
    to _dct_is_formula_ignorable_char(character)
        if character is " " or character is "\t" or character is "\r" or character is "\n" then
            give back yes
        end
        set dct_fi_code to _dct_char_code(character)
        if dct_fi_code < 32 then
            give back yes
        end
        if dct_fi_code >= 127 and dct_fi_code <= 159 then
            give back yes
        end
        if _dct_is_control_code(dct_fi_code) then
            give back yes
        end
        if dct_fi_code is 160 or dct_fi_code is 5760 or dct_fi_code is 6158 then
            give back yes
        end
        if dct_fi_code >= 8192 and dct_fi_code <= 8202 then
            give back yes
        end
        if dct_fi_code is 8239 or dct_fi_code is 8287 or dct_fi_code is 12288 then
            give back yes
        end
        give back no
    end
    to _dct_is_safe_formula_prefix(prefix)
        if length(prefix) is 0 then
            give back no
        end
        set dct_sfp_pos to 0
        while dct_sfp_pos < length(prefix)
            set dct_sfp_char to text.slice(prefix, dct_sfp_pos, 1)
            if _dct_is_formula_ignorable_char(dct_sfp_char) then
                give back no
            end
            set dct_sfp_code to _dct_char_code(dct_sfp_char)
            if _dct_is_control_code(dct_sfp_code) then
                give back no
            end
            if dct_sfp_char is "=" or dct_sfp_char is "+" or dct_sfp_char is "-" or dct_sfp_char is "@" then
                give back no
            end
            set dct_sfp_pos to dct_sfp_pos + 1
        end
        give back yes
    end
    to _dct_cell_text(value)
        if is_text(value) then
            give back value
        end
        if value is nothing then
            give back ""
        end
        if value is yes then
            give back "true"
        end
        if value is no then
            give back "false"
        end
        if is_number(value) then
            give back _dct_number_text(value)
        end
        _dct_fail("value must be a scalar value")
        give back ""
    end
    to _dct_cell_identity(value)
        if is_text(value) then
            give back "t:" + value
        end
        if value is nothing then
            give back "z:"
        end
        if value is yes then
            give back "b:true"
        end
        if value is no then
            give back "b:false"
        end
        if is_number(value) then
            give back "n:" + _dct_number_text(value)
        end
        give back "o:" + to_text(value)
    end
    to _dct_is_utf8_continuation(byte_value)
        if byte_value >= 128 and byte_value <= 191 then
            give back yes
        end
        give back no
    end
    to _dct_char_code(character)
        set dct_cc_bytes to bytes.from_text(character)
        set dct_cc_count to length(dct_cc_bytes)
        if dct_cc_count is 1 then
            set dct_cc_b0 to dct_cc_bytes[0]
            if dct_cc_b0 >= 0 and dct_cc_b0 <= 127 then
                give back dct_cc_b0
            end
            give back -1
        end
        if dct_cc_count is 2 then
            set dct_cc_b0 to dct_cc_bytes[0]
            set dct_cc_b1 to dct_cc_bytes[1]
            if dct_cc_b0 < 194 or dct_cc_b0 > 223 then
                give back -1
            end
            if _dct_is_utf8_continuation(dct_cc_b1) is no then
                give back -1
            end
            give back (dct_cc_b0 - 192) * 64 + (dct_cc_b1 - 128)
        end
        if dct_cc_count is 3 then
            set dct_cc_b0 to dct_cc_bytes[0]
            set dct_cc_b1 to dct_cc_bytes[1]
            set dct_cc_b2 to dct_cc_bytes[2]
            if dct_cc_b0 < 224 or dct_cc_b0 > 239 then
                give back -1
            end
            if _dct_is_utf8_continuation(dct_cc_b1) is no or _dct_is_utf8_continuation(dct_cc_b2) is no then
                give back -1
            end
            if dct_cc_b0 is 224 and dct_cc_b1 < 160 then
                give back -1
            end
            if dct_cc_b0 is 237 and dct_cc_b1 > 159 then
                give back -1
            end
            give back (dct_cc_b0 - 224) * 4096 + (dct_cc_b1 - 128) * 64 + (dct_cc_b2 - 128)
        end
        if dct_cc_count is 4 then
            set dct_cc_b0 to dct_cc_bytes[0]
            set dct_cc_b1 to dct_cc_bytes[1]
            set dct_cc_b2 to dct_cc_bytes[2]
            set dct_cc_b3 to dct_cc_bytes[3]
            if dct_cc_b0 < 240 or dct_cc_b0 > 244 then
                give back -1
            end
            if _dct_is_utf8_continuation(dct_cc_b1) is no or _dct_is_utf8_continuation(dct_cc_b2) is no or _dct_is_utf8_continuation(dct_cc_b3) is no then
                give back -1
            end
            if dct_cc_b0 is 240 and dct_cc_b1 < 144 then
                give back -1
            end
            if dct_cc_b0 is 244 and dct_cc_b1 > 143 then
                give back -1
            end
            set dct_cc_code to (dct_cc_b0 - 240) * 262144 + (dct_cc_b1 - 128) * 4096 + (dct_cc_b2 - 128) * 64 + (dct_cc_b3 - 128)
            if dct_cc_code > 1114111 then
                give back -1
            end
            give back dct_cc_code
        end
        give back -1
    end
    to _dct_is_control_code(code)
        if code < 0 then
            give back yes
        end
        if code < 32 then
            give back yes
        end
        if code >= 127 and code <= 159 then
            give back yes
        end
        if code is 173 or code is 847 then
            give back yes
        end
        if code >= 1536 and code <= 1541 then
            give back yes
        end
        if code is 1564 or code is 1757 or code is 1807 then
            give back yes
        end
        if code >= 6155 and code <= 6159 then
            give back yes
        end
        if code >= 2192 and code <= 2193 then
            give back yes
        end
        if code is 2274 or code is 6158 then
            give back yes
        end
        if code >= 8203 and code <= 8207 then
            give back yes
        end
        if code >= 8232 and code <= 8238 then
            give back yes
        end
        if code >= 8288 and code <= 8303 then
            give back yes
        end
        if code is 65279 then
            give back yes
        end
        if code >= 65529 and code <= 65531 then
            give back yes
        end
        if code >= 65024 and code <= 65039 then
            give back yes
        end
        if code is 69821 or code is 69837 then
            give back yes
        end
        if code >= 78896 and code <= 78911 then
            give back yes
        end
        if code >= 113824 and code <= 113827 then
            give back yes
        end
        if code >= 119155 and code <= 119162 then
            give back yes
        end
        if code is 917505 then
            give back yes
        end
        if code >= 917536 and code <= 917631 then
            give back yes
        end
        if code >= 917760 and code <= 917919 then
            give back yes
        end
        give back no
    end
    to _dct_is_cell_scalar(cell)
        if is_text(cell) then
            give back yes
        end
        if is_number(cell) then
            if cell is not cell then
                give back no
            end
            if cell - cell is not 0 then
                give back no
            end
            give back yes
        end
        if cell is nothing or cell is yes or cell is no then
            give back yes
        end
        give back no
    end
    to _dct_settings(options)
        if options is nothing then
            set dct_settings_source to collections.namedtuple([], [])
        else if is_record(options) then
            set dct_settings_source to options
        else
            _dct_fail("options must be a record")
        end
        _dct_validate_option_keys(dct_settings_source)
        set dct_settings_delimiter to _dct_option_alias(dct_settings_source, "delimiter", "separator", ",")
        if not is_text(dct_settings_delimiter) then
            _dct_fail("delimiter must be text")
        end
        if length(dct_settings_delimiter) is not 1 then
            _dct_fail("delimiter must be a single character")
        end
        _dct_reject_syntax_text(dct_settings_delimiter, "delimiter")
        set dct_settings_quote to _dct_optional_char(_dct_option_alias(dct_settings_source, "quote", "quote_char", "\""), "quote")
        if dct_settings_quote is dct_settings_delimiter then
            _dct_fail("quote and delimiter must differ")
        end
        set dct_settings_escape to _dct_optional_char(_dct_option_alias(dct_settings_source, "escape", "escape_char", nothing), "escape")
        if dct_settings_escape is dct_settings_delimiter then
            _dct_fail("escape and delimiter must differ")
        end
        if dct_settings_escape is not nothing and dct_settings_quote is not nothing then
            if dct_settings_escape is dct_settings_quote then
                _dct_fail("escape and quote must differ")
            end
        end
        set dct_settings_comment to _dct_option_alias(dct_settings_source, "comment", "comment_prefix", nothing)
        if dct_settings_comment is not nothing then
            if not is_text(dct_settings_comment) then
                _dct_fail("comment must be text")
            end
            if length(dct_settings_comment) > DCT_MAX_COMMENT_CHARS then
                _dct_fail("comment length " + to_text(length(dct_settings_comment)) + " exceeds max_comment_chars " + to_text(DCT_MAX_COMMENT_CHARS))
            end
            if length(dct_settings_comment) is 0 then
                set dct_settings_comment to nothing
            end
        end
        if dct_settings_comment is not nothing then
            _dct_reject_syntax_text(dct_settings_comment, "comment")
            if starts_with(dct_settings_comment, DCT_BOM) then
                _dct_fail("comment must not begin with the UTF-8 BOM")
            end
            if dct_settings_comment is dct_settings_delimiter then
                _dct_fail("comment and delimiter must differ")
            end
            set dct_settings_comment_first to text.slice(dct_settings_comment, 0, 1)
            if dct_settings_comment_first is dct_settings_delimiter then
                _dct_fail("comment must not begin with the delimiter")
            end
            if dct_settings_quote is not nothing and dct_settings_comment is dct_settings_quote then
                _dct_fail("comment and quote must differ")
            end
            if dct_settings_quote is not nothing and dct_settings_comment_first is dct_settings_quote then
                _dct_fail("comment must not begin with the quote")
            end
            if dct_settings_escape is not nothing and dct_settings_comment is dct_settings_escape then
                _dct_fail("comment and escape must differ")
            end
            if contains(dct_settings_comment, "\r") or contains(dct_settings_comment, "\n") then
                _dct_fail("comment must not contain a line break")
            end
        end
        set dct_settings_strict to _dct_truthy(_dct_option(dct_settings_source, "strict", yes), "strict")
        set dct_settings_trim to _dct_truthy(_dct_option_alias(dct_settings_source, "trim_fields", "trim", no), "trim_fields")
        set dct_settings_skip_empty to _dct_truthy(_dct_option(dct_settings_source, "skip_empty_lines", no), "skip_empty_lines")
        set dct_settings_has_header to _dct_truthy(_dct_option(dct_settings_source, "has_header", yes), "has_header")
        set dct_settings_header to _dct_option(dct_settings_source, "header", nothing)
        if dct_settings_header is not nothing then
            if not is_list(dct_settings_header) then
                _dct_fail("header option must be a list of names")
            end
        end
        set dct_settings_include_header to _dct_truthy(_dct_option(dct_settings_source, "include_header", dct_settings_has_header), "include_header")
        set dct_settings_strict_width to _dct_truthy(_dct_option(dct_settings_source, "strict_width", no), "strict_width")
        set dct_settings_case_sensitive to _dct_truthy(_dct_option(dct_settings_source, "case_sensitive", yes), "case_sensitive")
        set dct_settings_allow_duplicates to _dct_truthy(_dct_option(dct_settings_source, "allow_duplicate_headers", no), "allow_duplicate_headers")
        set dct_settings_space_after_quote to _dct_truthy(_dct_option(dct_settings_source, "allow_space_after_quote", no), "allow_space_after_quote")
        set dct_settings_quote_all to _dct_truthy(_dct_option(dct_settings_source, "quote_all", no), "quote_all")
        set dct_settings_trailing to _dct_truthy(_dct_option(dct_settings_source, "trailing_newline", yes), "trailing_newline")
        set dct_settings_line_ending to _dct_option_alias(dct_settings_source, "line_ending", "newline", "\r\n")
        set dct_settings_line_ending to _dct_line_ending(dct_settings_line_ending)
        set dct_settings_neutralize to _dct_truthy(_dct_option(dct_settings_source, "neutralize_formulas", yes), "neutralize_formulas")
        set dct_settings_allow_lossy_projection to _dct_truthy(_dct_option(dct_settings_source, "allow_lossy_projection", no), "allow_lossy_projection")
        set dct_settings_formula_prefix to _dct_option(dct_settings_source, "formula_prefix", "'")
        set dct_settings_zero_width to _dct_truthy(_dct_option(dct_settings_source, "zero_width_rows", no), "zero_width_rows")
        if not is_text(dct_settings_formula_prefix) then
            _dct_fail("formula_prefix must be text")
        end
        if length(dct_settings_formula_prefix) is 0 then
            _dct_fail("formula_prefix must not be empty")
        end
        if length(dct_settings_formula_prefix) > DCT_MAX_FORMULA_PREFIX_CHARS then
            _dct_fail("formula_prefix length " + to_text(length(dct_settings_formula_prefix)) + " exceeds max_formula_prefix_chars " + to_text(DCT_MAX_FORMULA_PREFIX_CHARS))
        end
        if not _dct_is_safe_formula_prefix(dct_settings_formula_prefix) then
            _dct_fail("formula_prefix must not contain control, ignorable, or formula trigger characters")
        end
        set dct_settings_max_input to _dct_limit_option(dct_settings_source, "max_input_chars", DCT_DEFAULT_MAX_INPUT_CHARS, DCT_MAX_INPUT_CHARS_LIMIT)
        set dct_settings_max_rows to _dct_limit_option(dct_settings_source, "max_rows", DCT_DEFAULT_MAX_ROWS, DCT_MAX_ROWS_LIMIT)
        set dct_settings_max_columns to _dct_limit_option(dct_settings_source, "max_columns", DCT_DEFAULT_MAX_COLUMNS, DCT_MAX_COLUMNS_LIMIT)
        set dct_settings_max_field to _dct_limit_option(dct_settings_source, "max_field_chars", DCT_DEFAULT_MAX_FIELD_CHARS, DCT_MAX_FIELD_CHARS_LIMIT)
        set dct_settings_max_output to _dct_limit_option(dct_settings_source, "max_output_chars", DCT_DEFAULT_MAX_OUTPUT_CHARS, DCT_MAX_OUTPUT_CHARS_LIMIT)
        set dct_settings_max_groups to _dct_limit_option(dct_settings_source, "max_groups", DCT_DEFAULT_MAX_GROUPS, DCT_MAX_GROUPS_LIMIT)
        set dct_settings_max_total_cells to _dct_limit_option(_dct_alias_view(dct_settings_source, "max_total_cells", "max_cells"), "max_total_cells", DCT_DEFAULT_MAX_TOTAL_CELLS, DCT_MAX_TOTAL_CELLS_LIMIT)
        set dct_settings_max_total_chars to _dct_limit_option(_dct_alias_view(_dct_alias_view(dct_settings_source, "max_total_chars", "max_total_field_chars"), "max_total_chars", "max_total_cell_chars"), "max_total_chars", DCT_DEFAULT_MAX_TOTAL_CHARS, DCT_MAX_TOTAL_CHARS_LIMIT)
        if dct_settings_header is not nothing then
            if length(dct_settings_header) > dct_settings_max_columns then
                _dct_fail("column count " + to_text(length(dct_settings_header)) + " exceeds max_columns " + to_text(dct_settings_max_columns))
            end
            if length(dct_settings_header) > dct_settings_max_total_cells then
                _dct_fail("total cell count " + to_text(length(dct_settings_header)) + " exceeds max_total_cells " + to_text(dct_settings_max_total_cells))
            end
            set dct_settings_header_chars to 0
            for each dct_settings_header_cell in dct_settings_header
                if not _dct_is_cell_scalar(dct_settings_header_cell) then
                    _dct_fail("header option cells must be scalar values")
                end
                set dct_settings_header_text to _dct_cell_text(dct_settings_header_cell)
                if length(dct_settings_header_text) > dct_settings_max_field then
                    _dct_fail("field length " + to_text(length(dct_settings_header_text)) + " exceeds max_field_chars " + to_text(dct_settings_max_field))
                end
                set dct_settings_header_chars to dct_settings_header_chars + length(dct_settings_header_text)
                if dct_settings_header_chars > dct_settings_max_total_chars then
                    _dct_fail("total field length " + to_text(dct_settings_header_chars) + " exceeds max_total_chars " + to_text(dct_settings_max_total_chars))
                end
            end
        end
        set dct_settings_lossy_explicit to no
        if is_record(dct_settings_source) then
            if "lossy_projection_explicit" is in keys(dct_settings_source) then
                if collections.field(dct_settings_source, "lossy_projection_explicit") is yes then
                    set dct_settings_lossy_explicit to yes
                end
            else if "allow_lossy_projection" is in keys(dct_settings_source) then
                set dct_settings_lossy_explicit to yes
            end
        end
        set dct_settings_normalized to {kind: "data_csv_table.options", version: DCT_VERSION, delimiter: dct_settings_delimiter, quote: dct_settings_quote, escape: dct_settings_escape, comment: dct_settings_comment, strict: dct_settings_strict, trim_fields: dct_settings_trim, skip_empty_lines: dct_settings_skip_empty, has_header: dct_settings_has_header, header: dct_settings_header, include_header: dct_settings_include_header, strict_width: dct_settings_strict_width, allow_duplicate_headers: dct_settings_allow_duplicates, allow_space_after_quote: dct_settings_space_after_quote, quote_all: dct_settings_quote_all, trailing_newline: dct_settings_trailing, line_ending: dct_settings_line_ending, neutralize_formulas: dct_settings_neutralize, formula_prefix: dct_settings_formula_prefix, zero_width_rows: dct_settings_zero_width, case_sensitive: dct_settings_case_sensitive, max_input_chars: dct_settings_max_input, max_rows: dct_settings_max_rows, max_columns: dct_settings_max_columns, max_field_chars: dct_settings_max_field, max_output_chars: dct_settings_max_output, max_groups: dct_settings_max_groups, max_total_cells: dct_settings_max_total_cells, max_total_chars: dct_settings_max_total_chars, allow_lossy_projection: dct_settings_allow_lossy_projection, lossy_projection_explicit: dct_settings_lossy_explicit}
        // Store only canonical option keys (plus caller custom keys) so derived
        // option records never carry stale alias values that conflict later.
        set dct_settings_source_clean_names to []
        set dct_settings_source_clean_values to []
        for each dct_settings_source_key in keys(dct_settings_source)
            if _dct_is_alias_key(dct_settings_source_key) is no then
                set dct_settings_source_clean_names to push(dct_settings_source_clean_names, dct_settings_source_key)
                set dct_settings_source_clean_values to push(dct_settings_source_clean_values, collections.field(dct_settings_source, dct_settings_source_key))
            end
        end
        set dct_settings_source_clean to _dct_safe_record(dct_settings_source_clean_names, dct_settings_source_clean_values, "options")
        give back _dct_merge_records(dct_settings_source_clean, dct_settings_normalized)
    end
    to _dct_line_ending(value)
        if value is nothing then
            give back "\r\n"
        end
        if not is_text(value) then
            _dct_fail("line_ending must be text")
        end
        if length(value) > DCT_MAX_OPTION_WORD_CHARS then
            _dct_fail("line_ending value length " + to_text(length(value)) + " exceeds max_option_value_chars " + to_text(DCT_MAX_OPTION_WORD_CHARS))
        end
        set dct_line_word to lowercase(value)
        if value is "\r\n" or dct_line_word is "crlf" or dct_line_word is "windows" then
            give back "\r\n"
        end
        if value is "\n" or dct_line_word is "lf" or dct_line_word is "unix" then
            give back "\n"
        end
        if value is "\r" or dct_line_word is "cr" or dct_line_word is "oldmac" then
            give back "\r"
        end
        _dct_fail("line_ending must be CRLF, LF, or CR")
        give back "\r\n"
    end
    to _dct_starts_at(source, index, needle)
        if length(needle) is 0 then
            give back no
        end
        if index + length(needle) > length(source) then
            give back no
        end
        if text.slice(source, index, length(needle)) is needle then
            give back yes
        end
        give back no
    end
    to _dct_is_horizontal_space(character)
        if character is " " then
            give back yes
        end
        if character is "\t" then
            give back yes
        end
        give back no
    end
    to _dct_next_of(source, index, needles)
        set dct_no_total to length(source)
        if index >= dct_no_total then
            give back dct_no_total
        end
        set dct_no_char to text.slice(source, index, 1)
        set dct_no_maxlen to 0
        for each dct_no_needle in needles
            if dct_no_needle is not nothing then
                if length(dct_no_needle) > dct_no_maxlen then
                    set dct_no_maxlen to length(dct_no_needle)
                end
                if dct_no_needle is dct_no_char then
                    give back index
                end
            end
        end
        set dct_no_pos to index
        set dct_no_window to 4096
        while dct_no_pos < dct_no_total
            set dct_no_span to dct_no_window + dct_no_maxlen - 1
            if dct_no_pos + dct_no_span > dct_no_total then
                set dct_no_span to dct_no_total - dct_no_pos
            end
            set dct_no_rest to text.slice(source, dct_no_pos, dct_no_span)
            set dct_no_best to nothing
            for each dct_no_needle in needles
                if dct_no_needle is not nothing then
                    if length(dct_no_needle) > 0 then
                        set dct_no_found to text.index_of(dct_no_rest, dct_no_needle)
                        if dct_no_found is not nothing then
                            set dct_no_candidate to dct_no_pos + dct_no_found
                            if dct_no_best is nothing then
                                set dct_no_best to dct_no_candidate
                            else if dct_no_candidate < dct_no_best then
                                set dct_no_best to dct_no_candidate
                            end
                        end
                    end
                end
            end
            if dct_no_best is not nothing then
                give back dct_no_best
            end
            set dct_no_pos to dct_no_pos + dct_no_window
        end
        give back dct_no_total
    end
    to _dct_parse_field_text(chunks)
        give back text.join(chunks, "")
    end
    to _dct_parse_field_value(chunks, field_quoted, settings)
        // Bound joined chunk memory before allocating the final string. The
        // parser already enforces this incrementally; this guard protects the
        // invariant if chunks are supplied directly with a smaller budget.
        set dct_pfv_chars to 0
        for each dct_pfv_chunk in chunks
            set dct_pfv_chars to dct_pfv_chars + length(dct_pfv_chunk)
            if dct_pfv_chars > settings.max_field_chars + settings.max_input_chars then
                _dct_fail("field length " + to_text(dct_pfv_chars) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
            end
        end
        if not (settings.trim_fields and not field_quoted) then
            if dct_pfv_chars > settings.max_field_chars then
                _dct_fail("field length " + to_text(dct_pfv_chars) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
            end
        end
        set dct_field_value to _dct_parse_field_text(chunks)
        if settings.trim_fields and not field_quoted then
            give back text.trim(dct_field_value)
        end
        give back dct_field_value
    end
    to _dct_append_parse_row(state, row, quoted_only, settings)
        set dct_append_header_rows to _dct_option(settings, "dct_parse_header_rows", 0)
        set dct_append_blank to no
        if length(row) is 1 then
            if _dct_cell_text(row[0]) is "" and quoted_only is no then
                set dct_append_blank to yes
            end
        end
        if settings.skip_empty_lines and dct_append_blank then
            give back state
        end
        if length(state.rows) >= settings.max_rows + dct_append_header_rows then
            _dct_fail("row count " + to_text(length(state.rows) + 1 - dct_append_header_rows) + " exceeds max_rows " + to_text(settings.max_rows))
        end
        if settings.zero_width_rows and quoted_only and length(row) is 1 then
            if _dct_cell_text(row[0]) is "" then
                set row to []
            end
        end
        if length(row) > settings.max_columns then
            _dct_fail("column count " + to_text(length(row)) + " exceeds max_columns " + to_text(settings.max_columns))
        end
        set dct_append_cells to state.cells + length(row)
        if dct_append_cells > settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_append_cells) + " exceeds max_total_cells " + to_text(settings.max_total_cells))
        end
        set dct_append_chars to state.chars
        for each dct_append_cell in row
            set dct_append_chars to dct_append_chars + length(_dct_cell_text(dct_append_cell))
        end
        if dct_append_chars > settings.max_total_chars then
            _dct_fail("total field length " + to_text(dct_append_chars) + " exceeds max_total_chars " + to_text(settings.max_total_chars))
        end
        give back {rows: push(state.rows, row), blank_flags: push(state.blank_flags, dct_append_blank), cells: dct_append_cells, chars: dct_append_chars}
    end
    to _dct_parse_trim_step(measure, chunk)
        set dct_ts_chars to measure.chars
        set dct_ts_pending to measure.pending
        set dct_ts_started to measure.started
        set dct_ts_total to length(chunk)
        if dct_ts_total is 0 then
            give back measure
        end
        set dct_ts_trimmed to text.trim(chunk)
        if dct_ts_trimmed is "" then
            if dct_ts_started then
                set dct_ts_pending to dct_ts_pending + dct_ts_total
            end
            give back {chars: dct_ts_chars, pending: dct_ts_pending, started: dct_ts_started}
        end
        if dct_ts_trimmed is chunk then
            give back {chars: dct_ts_chars + dct_ts_pending + dct_ts_total, pending: 0, started: yes}
        end
        set dct_ts_index to 0
        while dct_ts_index < dct_ts_total
            set dct_ts_char to text.slice(chunk, dct_ts_index, 1)
            if text.trim(dct_ts_char) is "" then
                if dct_ts_started then
                    set dct_ts_pending to dct_ts_pending + 1
                end
            else
                set dct_ts_chars to dct_ts_chars + dct_ts_pending + 1
                set dct_ts_pending to 0
                set dct_ts_started to yes
            end
            set dct_ts_index to dct_ts_index + 1
        end
        give back {chars: dct_ts_chars, pending: dct_ts_pending, started: dct_ts_started}
    end
    to _dct_parse_check_chunk_budget(state, row_cells, row_chars, field_size, field_trimmed_size, field_quoted, settings)
        set dct_pcc_field_chars to field_size
        if settings.trim_fields and not field_quoted then
            set dct_pcc_field_chars to field_trimmed_size
        end
        set dct_pcc_skip_cells to no
        if settings.trim_fields and not field_quoted and settings.skip_empty_lines and row_cells is 0 and field_trimmed_size is 0 then
            set dct_pcc_skip_cells to yes
        end
        if dct_pcc_skip_cells is no then
            set dct_pcc_cells to state.cells + row_cells + 1
            if dct_pcc_cells > settings.max_total_cells then
                _dct_fail("total cell count " + to_text(dct_pcc_cells) + " exceeds max_total_cells " + to_text(settings.max_total_cells))
            end
        end
        set dct_pcc_chars to state.chars + row_chars + dct_pcc_field_chars
        if dct_pcc_chars > settings.max_total_chars then
            _dct_fail("total field length " + to_text(dct_pcc_chars) + " exceeds max_total_chars " + to_text(settings.max_total_chars))
        end
        give back nothing
    end
    to _dct_parse_check_field_budget(state, row, row_chars, field_value, settings, row_end, quoted_only)
        set dct_pcf_cells to length(row) + 1
        set dct_pcf_chars to row_chars + length(field_value)
        set dct_pcf_skip to no
        if row_end then
            if dct_pcf_cells is 1 then
                if settings.skip_empty_lines and field_value is "" and quoted_only is no then
                    set dct_pcf_skip to yes
                end
                if settings.zero_width_rows and quoted_only and field_value is "" then
                    set dct_pcf_cells to 0
                    set dct_pcf_chars to 0
                end
            end
        end
        if dct_pcf_skip is no then
            if dct_pcf_cells > settings.max_columns then
                _dct_fail("column count " + to_text(dct_pcf_cells) + " exceeds max_columns " + to_text(settings.max_columns))
            end
            set dct_pcf_total_cells to state.cells + dct_pcf_cells
            if dct_pcf_total_cells > settings.max_total_cells then
                _dct_fail("total cell count " + to_text(dct_pcf_total_cells) + " exceeds max_total_cells " + to_text(settings.max_total_cells))
            end
            set dct_pcf_total_chars to state.chars + dct_pcf_chars
            if dct_pcf_total_chars > settings.max_total_chars then
                _dct_fail("total field length " + to_text(dct_pcf_total_chars) + " exceeds max_total_chars " + to_text(settings.max_total_chars))
            end
        end
        give back {cells: dct_pcf_cells, chars: dct_pcf_chars}
    end
    to _dct_parse_records(source, settings)
        if not is_text(source) then
            _dct_fail("parse_csv expects text")
        end
        if length(source) > settings.max_input_chars then
            _dct_fail("input length " + to_text(length(source)) + " exceeds max_input_chars " + to_text(settings.max_input_chars))
        end
        set dct_p_source to source
        if starts_with(dct_p_source, DCT_BOM) then
            if length(dct_p_source) is 1 then
                give back {rows: [], blank_flags: []}
            end
            set dct_p_source to text.slice(dct_p_source, 1, length(dct_p_source) - 1)
        end
        if dct_p_source is "" then
            give back {rows: [], blank_flags: []}
        end
        set dct_p_delimiter to settings.delimiter
        set dct_p_quote to settings.quote
        set dct_p_escape to settings.escape
        set dct_p_comment to settings.comment
        set dct_p_strict to settings.strict
        set dct_p_allow_space to settings.allow_space_after_quote
        set dct_p_state to {rows: [], blank_flags: [], cells: 0, chars: 0}
        set dct_p_row to []
        set dct_p_row_chars to 0
        set dct_p_chunks to []
        set dct_p_size to 0
        set dct_p_trim_measure to {chars: 0, pending: 0, started: no}
        set dct_p_in_quotes to no
        set dct_p_after_quote to no
        set dct_p_field_started to no
        set dct_p_field_quoted to no
        set dct_p_quoted_only to no
        set dct_p_index to 0
        set dct_p_total to length(dct_p_source)
        set dct_p_quote_needles to [dct_p_quote, dct_p_escape]
        set dct_p_plain_needles to [dct_p_delimiter, dct_p_quote, "\r", "\n"]
        while dct_p_index < dct_p_total
            if dct_p_size > settings.max_field_chars then
                _dct_fail("field length " + to_text(dct_p_size) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
            end
            if length(dct_p_row) > settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_p_row)) + " exceeds max_columns " + to_text(settings.max_columns))
            end
            set dct_p_character to text.slice(dct_p_source, dct_p_index, 1)
            if dct_p_in_quotes then
                set dct_p_next to _dct_next_of(dct_p_source, dct_p_index, dct_p_quote_needles)
                if dct_p_next > dct_p_index then
                    set dct_p_run_length to dct_p_next - dct_p_index
                    if dct_p_size + dct_p_run_length > settings.max_field_chars then
                        _dct_fail("field length " + to_text(dct_p_size + dct_p_run_length) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                    end
                    set dct_p_run to text.slice(dct_p_source, dct_p_index, dct_p_run_length)
                    if settings.trim_fields and not dct_p_field_quoted then
                        set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_run)
                    end
                    _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + dct_p_run_length, dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_run)
                    set dct_p_size to dct_p_size + dct_p_run_length
                    set dct_p_quoted_only to no
                    set dct_p_index to dct_p_next
                    skip
                end
                if dct_p_escape is not nothing and dct_p_character is dct_p_escape then
                    if dct_p_index + 1 >= dct_p_total then
                        _dct_fail("escape character at end of input")
                    end
                    if dct_p_size + 1 > settings.max_field_chars then
                        _dct_fail("field length " + to_text(dct_p_size + 1) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                    end
                    set dct_p_append to text.slice(dct_p_source, dct_p_index + 1, 1)
                    if settings.trim_fields and not dct_p_field_quoted then
                        set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_append)
                    end
                    _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + length(dct_p_append), dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_append)
                    set dct_p_size to dct_p_size + length(dct_p_append)
                    set dct_p_quoted_only to no
                    set dct_p_index to dct_p_index + 2
                else if dct_p_quote is not nothing and dct_p_character is dct_p_quote then
                    if dct_p_index + 1 < dct_p_total then
                        if text.slice(dct_p_source, dct_p_index + 1, 1) is dct_p_quote then
                            if dct_p_size + length(dct_p_quote) > settings.max_field_chars then
                                _dct_fail("field length " + to_text(dct_p_size + length(dct_p_quote)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                            end
                            if settings.trim_fields and not dct_p_field_quoted then
                                set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_quote)
                            end
                            _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + length(dct_p_quote), dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                            set dct_p_chunks to push(dct_p_chunks, dct_p_quote)
                            set dct_p_size to dct_p_size + length(dct_p_quote)
                            set dct_p_quoted_only to no
                            set dct_p_index to dct_p_index + 2
                        else
                            set dct_p_in_quotes to no
                            set dct_p_after_quote to yes
                            set dct_p_index to dct_p_index + 1
                        end
                    else
                        set dct_p_in_quotes to no
                        set dct_p_after_quote to yes
                        set dct_p_index to dct_p_index + 1
                    end
                else
                    if dct_p_size + 1 > settings.max_field_chars then
                        _dct_fail("field length " + to_text(dct_p_size + 1) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                    end
                    if settings.trim_fields and not dct_p_field_quoted then
                        set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_character)
                    end
                    _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + 1, dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_character)
                    set dct_p_size to dct_p_size + 1
                    set dct_p_quoted_only to no
                    set dct_p_index to dct_p_index + 1
                end
            else if dct_p_after_quote then
                if dct_p_character is dct_p_delimiter then
                    set dct_p_field_value to _dct_parse_field_value(dct_p_chunks, dct_p_field_quoted, settings)
                    set dct_p_field_budget to _dct_parse_check_field_budget(dct_p_state, dct_p_row, dct_p_row_chars, dct_p_field_value, settings, no, dct_p_quoted_only)
                    set dct_p_row_chars to dct_p_field_budget.chars
                    set dct_p_row to push(dct_p_row, dct_p_field_value)
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_trim_measure to {chars: 0, pending: 0, started: no}
                    set dct_p_quoted_only to no
                    set dct_p_after_quote to no
                    set dct_p_field_started to no
                    set dct_p_field_quoted to no
                    set dct_p_index to dct_p_index + 1
                else if dct_p_character is "\r" then
                    set dct_p_field_value to _dct_parse_field_value(dct_p_chunks, dct_p_field_quoted, settings)
                    set dct_p_field_budget to _dct_parse_check_field_budget(dct_p_state, dct_p_row, dct_p_row_chars, dct_p_field_value, settings, yes, dct_p_quoted_only)
                    set dct_p_row_chars to dct_p_field_budget.chars
                    set dct_p_row to push(dct_p_row, dct_p_field_value)
                    set dct_p_state to _dct_append_parse_row(dct_p_state, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_row_chars to 0
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_trim_measure to {chars: 0, pending: 0, started: no}
                    set dct_p_quoted_only to no
                    set dct_p_after_quote to no
                    set dct_p_field_started to no
                    set dct_p_field_quoted to no
                    if dct_p_index + 1 < dct_p_total then
                        if text.slice(dct_p_source, dct_p_index + 1, 1) is "\n" then
                            set dct_p_index to dct_p_index + 2
                        else
                            set dct_p_index to dct_p_index + 1
                        end
                    else
                        set dct_p_index to dct_p_index + 1
                    end
                else if dct_p_character is "\n" then
                    set dct_p_field_value to _dct_parse_field_value(dct_p_chunks, dct_p_field_quoted, settings)
                    set dct_p_field_budget to _dct_parse_check_field_budget(dct_p_state, dct_p_row, dct_p_row_chars, dct_p_field_value, settings, yes, dct_p_quoted_only)
                    set dct_p_row_chars to dct_p_field_budget.chars
                    set dct_p_row to push(dct_p_row, dct_p_field_value)
                    set dct_p_state to _dct_append_parse_row(dct_p_state, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_row_chars to 0
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_trim_measure to {chars: 0, pending: 0, started: no}
                    set dct_p_quoted_only to no
                    set dct_p_after_quote to no
                    set dct_p_field_started to no
                    set dct_p_field_quoted to no
                    set dct_p_index to dct_p_index + 1
                else if _dct_is_horizontal_space(dct_p_character) and dct_p_allow_space then
                    set dct_p_index to dct_p_index + 1
                else if dct_p_strict then
                    _dct_fail("unexpected character after closing quote at offset " + to_text(dct_p_index))
                else
                    if dct_p_size + 1 > settings.max_field_chars then
                        _dct_fail("field length " + to_text(dct_p_size + 1) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                    end
                    if settings.trim_fields and not dct_p_field_quoted then
                        set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_character)
                    end
                    _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + 1, dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_character)
                    set dct_p_size to dct_p_size + 1
                    set dct_p_quoted_only to no
                    set dct_p_after_quote to no
                    set dct_p_field_started to yes
                    set dct_p_index to dct_p_index + 1
                end
            else
                if dct_p_field_started is no and length(dct_p_row) is 0 and dct_p_comment is not nothing then
                    if _dct_starts_at(dct_p_source, dct_p_index, dct_p_comment) then
                        while dct_p_index < dct_p_total
                            set dct_p_character to text.slice(dct_p_source, dct_p_index, 1)
                            if dct_p_character is "\r" or dct_p_character is "\n" then
                                break
                            end
                            set dct_p_index to dct_p_index + 1
                        end
                        if dct_p_index < dct_p_total then
                            if text.slice(dct_p_source, dct_p_index, 1) is "\r" then
                                if dct_p_index + 1 < dct_p_total then
                                    if text.slice(dct_p_source, dct_p_index + 1, 1) is "\n" then
                                        set dct_p_index to dct_p_index + 2
                                    else
                                        set dct_p_index to dct_p_index + 1
                                    end
                                else
                                    set dct_p_index to dct_p_index + 1
                                end
                            else
                                set dct_p_index to dct_p_index + 1
                            end
                        end
                        skip
                    end
                end
                set dct_p_next to _dct_next_of(dct_p_source, dct_p_index, dct_p_plain_needles)
                if dct_p_next > dct_p_index then
                    set dct_p_run_length to dct_p_next - dct_p_index
                    if dct_p_size + dct_p_run_length > settings.max_field_chars then
                        _dct_fail("field length " + to_text(dct_p_size + dct_p_run_length) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                    end
                    set dct_p_run to text.slice(dct_p_source, dct_p_index, dct_p_run_length)
                    if settings.trim_fields and not dct_p_field_quoted then
                        set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_run)
                    end
                    _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + dct_p_run_length, dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_run)
                    set dct_p_size to dct_p_size + dct_p_run_length
                    set dct_p_quoted_only to no
                    set dct_p_field_started to yes
                    set dct_p_index to dct_p_next
                    skip
                end
                if dct_p_character is dct_p_delimiter then
                    set dct_p_field_value to _dct_parse_field_value(dct_p_chunks, dct_p_field_quoted, settings)
                    set dct_p_field_budget to _dct_parse_check_field_budget(dct_p_state, dct_p_row, dct_p_row_chars, dct_p_field_value, settings, no, dct_p_quoted_only)
                    set dct_p_row_chars to dct_p_field_budget.chars
                    set dct_p_row to push(dct_p_row, dct_p_field_value)
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_trim_measure to {chars: 0, pending: 0, started: no}
                    set dct_p_quoted_only to no
                    set dct_p_field_started to no
                    set dct_p_field_quoted to no
                    set dct_p_index to dct_p_index + 1
                else if dct_p_character is "\r" then
                    set dct_p_field_value to _dct_parse_field_value(dct_p_chunks, dct_p_field_quoted, settings)
                    set dct_p_field_budget to _dct_parse_check_field_budget(dct_p_state, dct_p_row, dct_p_row_chars, dct_p_field_value, settings, yes, dct_p_quoted_only)
                    set dct_p_row_chars to dct_p_field_budget.chars
                    set dct_p_row to push(dct_p_row, dct_p_field_value)
                    set dct_p_state to _dct_append_parse_row(dct_p_state, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_row_chars to 0
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_trim_measure to {chars: 0, pending: 0, started: no}
                    set dct_p_quoted_only to no
                    set dct_p_field_started to no
                    set dct_p_field_quoted to no
                    if dct_p_index + 1 < dct_p_total then
                        if text.slice(dct_p_source, dct_p_index + 1, 1) is "\n" then
                            set dct_p_index to dct_p_index + 2
                        else
                            set dct_p_index to dct_p_index + 1
                        end
                    else
                        set dct_p_index to dct_p_index + 1
                    end
                else if dct_p_character is "\n" then
                    set dct_p_field_value to _dct_parse_field_value(dct_p_chunks, dct_p_field_quoted, settings)
                    set dct_p_field_budget to _dct_parse_check_field_budget(dct_p_state, dct_p_row, dct_p_row_chars, dct_p_field_value, settings, yes, dct_p_quoted_only)
                    set dct_p_row_chars to dct_p_field_budget.chars
                    set dct_p_row to push(dct_p_row, dct_p_field_value)
                    set dct_p_state to _dct_append_parse_row(dct_p_state, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_row_chars to 0
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_trim_measure to {chars: 0, pending: 0, started: no}
                    set dct_p_quoted_only to no
                    set dct_p_field_started to no
                    set dct_p_field_quoted to no
                    set dct_p_index to dct_p_index + 1
                else if dct_p_quote is not nothing and dct_p_character is dct_p_quote then
                    if dct_p_field_started then
                        if dct_p_strict then
                            _dct_fail("quote inside an unquoted field at offset " + to_text(dct_p_index))
                        else
                            if dct_p_size + 1 > settings.max_field_chars then
                                _dct_fail("field length " + to_text(dct_p_size + 1) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                            end
                            if settings.trim_fields and not dct_p_field_quoted then
                                set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_character)
                            end
                            _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + 1, dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                            set dct_p_chunks to push(dct_p_chunks, dct_p_character)
                            set dct_p_size to dct_p_size + 1
                            set dct_p_quoted_only to no
                            set dct_p_index to dct_p_index + 1
                        end
                    else
                        set dct_p_in_quotes to yes
                        set dct_p_field_started to yes
                        set dct_p_quoted_only to yes
                        set dct_p_field_quoted to yes
                        set dct_p_index to dct_p_index + 1
                    end
                else
                    if dct_p_size + 1 > settings.max_field_chars then
                        _dct_fail("field length " + to_text(dct_p_size + 1) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                    end
                    if settings.trim_fields and not dct_p_field_quoted then
                        set dct_p_trim_measure to _dct_parse_trim_step(dct_p_trim_measure, dct_p_character)
                    end
                    _dct_parse_check_chunk_budget(dct_p_state, length(dct_p_row), dct_p_row_chars, dct_p_size + 1, dct_p_trim_measure.chars, dct_p_field_quoted, settings)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_character)
                    set dct_p_size to dct_p_size + 1
                    set dct_p_quoted_only to no
                    set dct_p_field_started to yes
                    set dct_p_index to dct_p_index + 1
                end
            end
        end
        if dct_p_in_quotes then
            _dct_fail("unterminated quoted field")
        end
        if dct_p_size > settings.max_field_chars then
            _dct_fail("field length " + to_text(dct_p_size) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
        end
        if dct_p_field_started or dct_p_after_quote or length(dct_p_row) > 0 then
            if length(dct_p_row) + 1 > settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_p_row) + 1) + " exceeds max_columns " + to_text(settings.max_columns))
            end
            set dct_p_field_value to _dct_parse_field_value(dct_p_chunks, dct_p_field_quoted, settings)
            set dct_p_field_budget to _dct_parse_check_field_budget(dct_p_state, dct_p_row, dct_p_row_chars, dct_p_field_value, settings, yes, dct_p_quoted_only)
            set dct_p_row_chars to dct_p_field_budget.chars
            set dct_p_row to push(dct_p_row, dct_p_field_value)
            set dct_p_state to _dct_append_parse_row(dct_p_state, dct_p_row, dct_p_quoted_only, settings)
        end
        if length(dct_p_row) > settings.max_columns then
            _dct_fail("column count " + to_text(length(dct_p_row)) + " exceeds max_columns " + to_text(settings.max_columns))
        end
        give back dct_p_state
    end
    to _dct_hex_code(value, width)
        set dct_hc_hex to "0123456789abcdef"
        set dct_hc_result to ""
        set dct_hc_remaining to value
        set dct_hc_index to 0
        while dct_hc_index < width
            set dct_hc_digit to dct_hc_remaining % 16
            set dct_hc_result to text.slice(dct_hc_hex, dct_hc_digit, 1) + dct_hc_result
            set dct_hc_remaining to math.floor(dct_hc_remaining / 16)
            set dct_hc_index to dct_hc_index + 1
        end
        give back dct_hc_result
    end
    to _dct_error_token(value)
        if not _dct_is_cell_scalar(value) then
            _dct_fail("error value must be a scalar value")
        end
        set dct_token_text to _dct_cell_text(value)
        set dct_token_out to ""
        set dct_token_pos to 0
        while dct_token_pos < length(dct_token_text)
            if dct_token_pos >= 80 then
                break
            end
            set dct_token_char to text.slice(dct_token_text, dct_token_pos, 1)
            set dct_token_code to _dct_char_code(dct_token_char)
            if dct_token_char is "\r" then
                set dct_token_out to dct_token_out + "\\r"
            else if dct_token_char is "\n" then
                set dct_token_out to dct_token_out + "\\n"
            else if dct_token_char is "\t" then
                set dct_token_out to dct_token_out + "\\t"
            else if dct_token_char is "\\" then
                set dct_token_out to dct_token_out + "\\\\"
            else if dct_token_char is "'" then
                set dct_token_out to dct_token_out + "\\'"
            else if _dct_is_control_code(dct_token_code) then
                if dct_token_code < 0 then
                    set dct_token_out to dct_token_out + "\\ufffd"
                else if dct_token_code < 256 then
                    set dct_token_out to dct_token_out + "\\x" + _dct_hex_code(dct_token_code, 2)
                else if dct_token_code <= 65535 then
                    set dct_token_out to dct_token_out + "\\u" + _dct_hex_code(dct_token_code, 4)
                else
                    set dct_token_out to dct_token_out + "\\U" + _dct_hex_code(dct_token_code, 8)
                end
            else
                set dct_token_out to dct_token_out + dct_token_char
            end
            set dct_token_pos to dct_token_pos + 1
        end
        if length(dct_token_text) > 80 then
            set dct_token_out to dct_token_out + "..."
        end
        give back dct_token_out
    end
    to _dct_text_row(row)
        if not is_list(row) then
            _dct_fail("each row must be a list of cells")
        end
        set dct_text_row_out to []
        for each dct_text_row_cell in row
            if not _dct_is_cell_scalar(dct_text_row_cell) then
                _dct_fail("each cell must be a scalar value")
            end
            set dct_text_row_out to push(dct_text_row_out, _dct_cell_text(dct_text_row_cell))
        end
        give back dct_text_row_out
    end
    to _dct_text_row_bounded(row, settings)
        if not is_list(row) then
            _dct_fail("each row must be a list of cells")
        end
        if length(row) > settings.max_columns then
            _dct_fail("column count " + to_text(length(row)) + " exceeds max_columns " + to_text(settings.max_columns))
        end
        set dct_tb_out to []
        for each dct_tb_cell in row
            if not _dct_is_cell_scalar(dct_tb_cell) then
                _dct_fail("each cell must be a scalar value")
            end
            set dct_tb_text to _dct_cell_text(dct_tb_cell)
            if length(dct_tb_text) > settings.max_field_chars then
                _dct_fail("field length " + to_text(length(dct_tb_text)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
            end
            set dct_tb_out to push(dct_tb_out, dct_tb_text)
        end
        give back dct_tb_out
    end
    to _dct_text_row_budgeted(row, settings, cells_used, chars_used)
        if not is_list(row) then
            _dct_fail("each row must be a list of cells")
        end
        if length(row) > settings.max_columns then
            _dct_fail("column count " + to_text(length(row)) + " exceeds max_columns " + to_text(settings.max_columns))
        end
        set dct_tbb_cells to cells_used + length(row)
        if dct_tbb_cells > settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_tbb_cells) + " exceeds max_total_cells " + to_text(settings.max_total_cells))
        end
        set dct_tbb_out to []
        set dct_tbb_chars to chars_used
        for each dct_tbb_cell in row
            if not _dct_is_cell_scalar(dct_tbb_cell) then
                _dct_fail("each cell must be a scalar value")
            end
            set dct_tbb_text to _dct_cell_text(dct_tbb_cell)
            if length(dct_tbb_text) > settings.max_field_chars then
                _dct_fail("field length " + to_text(length(dct_tbb_text)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
            end
            set dct_tbb_chars to dct_tbb_chars + length(dct_tbb_text)
            if dct_tbb_chars > settings.max_total_chars then
                _dct_fail("total field length " + to_text(dct_tbb_chars) + " exceeds max_total_chars " + to_text(settings.max_total_chars))
            end
            set dct_tbb_out to push(dct_tbb_out, dct_tbb_text)
        end
        give back {row: dct_tbb_out, cells: dct_tbb_cells, chars: dct_tbb_chars}
    end
    to _dct_index_of(items, needle)
        set dct_index_pos to 0
        while dct_index_pos < length(items)
            if items[dct_index_pos] is needle then
                give back dct_index_pos
            end
            set dct_index_pos to dct_index_pos + 1
        end
        give back nothing
    end
    to _dct_list_replace(items, index, value)
        set dct_replace_out to []
        set dct_replace_pos to 0
        while dct_replace_pos < length(items)
            if dct_replace_pos is index then
                set dct_replace_out to push(dct_replace_out, value)
            else
                set dct_replace_out to push(dct_replace_out, items[dct_replace_pos])
            end
            set dct_replace_pos to dct_replace_pos + 1
        end
        give back dct_replace_out
    end
    to _dct_has_duplicate_header(header)
        if length(header) < 2 then
            give back no
        end
        set dct_hdh_sorted to sort(header)
        set dct_hdh_pos to 1
        while dct_hdh_pos < length(dct_hdh_sorted)
            if dct_hdh_sorted[dct_hdh_pos] is dct_hdh_sorted[dct_hdh_pos - 1] then
                give back yes
            end
            set dct_hdh_pos to dct_hdh_pos + 1
        end
        give back no
    end
    to _dct_header_info(header)
        set dct_info_names to []
        set dct_info_values to []
        if _dct_has_duplicate_header(header) is no then
            set dct_info_pos to 0
            while dct_info_pos < length(header)
                set dct_info_names to push(dct_info_names, header[dct_info_pos])
                set dct_info_values to push(dct_info_values, dct_info_pos)
                set dct_info_pos to dct_info_pos + 1
            end
            give back collections.namedtuple(["names", "values", "has_duplicates"], [dct_info_names, dct_info_values, no])
        end
        set dct_info_indices to collections.defaultdict(-1)
        set dct_info_pos to 0
        while dct_info_pos < length(header)
            set dct_info_name to header[dct_info_pos]
            set dct_info_found to collections.get(dct_info_indices, dct_info_name)
            if dct_info_found.value is -1 then
                set dct_info_names to push(dct_info_names, dct_info_name)
                set dct_info_values to push(dct_info_values, dct_info_pos)
                set dct_info_indices to collections.put(dct_info_indices, dct_info_name, dct_info_pos)
            end
            set dct_info_pos to dct_info_pos + 1
        end
        give back collections.namedtuple(["names", "values", "has_duplicates"], [dct_info_names, dct_info_values, yes])
    end
    to _dct_unique_names(header)
        give back _dct_header_info(header).names
    end
    to _dct_safe_record(names, values, label)
        if not is_list(names) or not is_list(values) then
            _dct_fail(label + " field names and values must be lists")
        end
        if length(names) is not length(values) then
            _dct_fail(label + " field names and values must have equal length")
        end
        for each dct_sr_name in names
            if not is_text(dct_sr_name) then
                _dct_fail(label + " field names must be text")
            end
        end
        try
            give back collections.namedtuple(names, values)
        catch error of Runtime failure
            _dct_fail(label + " field names contain an unsupported record key")
        end
        give back collections.namedtuple([], [])
    end
    to _dct_safe_namedtuple(names, values, label)
        if not is_list(names) or not is_list(values) then
            _dct_fail(label + " field names and values must be lists")
        end
        if length(names) is not length(values) then
            _dct_fail(label + " field names and values must have equal length")
        end
        for each dct_snt_name in names
            if not is_text(dct_snt_name) then
                _dct_fail(label + " field names must be text")
            end
        end
        try
            give back collections.namedtuple(names, values)
        catch error of Runtime failure
            _dct_fail(label + " field names contain an unsupported record key")
        end
        give back collections.namedtuple([], [])
    end
    to _dct_make_index(header)
        set dct_make_info to _dct_header_info(header)
        try
            give back collections.namedtuple(dct_make_info.names, dct_make_info.values)
        catch error of Runtime failure
            set dct_make_lookup to collections.defaultdict(-1)
            set dct_make_lookup_pos to 0
            while dct_make_lookup_pos < length(dct_make_info.names)
                set dct_make_lookup to collections.put(dct_make_lookup, dct_make_info.names[dct_make_lookup_pos], dct_make_info.values[dct_make_lookup_pos])
                set dct_make_lookup_pos to dct_make_lookup_pos + 1
            end
            give back {dct_index_fallback: yes, names: dct_make_info.names, positions: dct_make_info.values, lookup: dct_make_lookup}
        end
        give back collections.namedtuple([], [])
    end
    to _dct_inherited_settings(table, settings)
        give back _dct_inherited_settings_for_header(_dct_header_of(table), settings)
    end
    to _dct_inherited_settings_for_header(header, settings)
        if _dct_has_duplicate_header(header) then
            give back _dct_settings(_dct_merge_records(settings, {allow_duplicate_headers: yes}))
        end
        give back settings
    end
    to _dct_make_table(header, rows, settings)
        set dct_make_header_budget to _dct_text_row_budgeted(header, settings, 0, 0)
        set dct_make_header to dct_make_header_budget.row
        if _dct_has_duplicate_header(dct_make_header) and settings.allow_duplicate_headers is no then
            _dct_fail("duplicate header names are not allowed without allow_duplicate_headers")
        end
        if length(dct_make_header) > settings.max_columns then
            _dct_fail("column count " + to_text(length(dct_make_header)) + " exceeds max_columns " + to_text(settings.max_columns))
        end
        set dct_make_settings to _dct_merge_records(settings, {header: dct_make_header})
        set dct_make_rows to []
        set dct_make_cells_used to dct_make_header_budget.cells
        set dct_make_chars_used to dct_make_header_budget.chars
        for each dct_make_row in rows
            if length(dct_make_rows) >= settings.max_rows then
                _dct_fail("row count " + to_text(length(dct_make_rows) + 1) + " exceeds max_rows " + to_text(settings.max_rows))
            end
            set dct_make_row_budget to _dct_text_row_budgeted(dct_make_row, settings, dct_make_cells_used, dct_make_chars_used)
            set dct_make_cells_used to dct_make_row_budget.cells
            set dct_make_chars_used to dct_make_row_budget.chars
            set dct_make_rows to push(dct_make_rows, dct_make_row_budget.row)
        end
        if settings.strict_width then
            for each dct_make_check in dct_make_rows
                if length(dct_make_check) is not length(dct_make_header) then
                    _dct_fail("row width " + to_text(length(dct_make_check)) + " does not match header width " + to_text(length(dct_make_header)))
                end
            end
        end
        give back {kind: DCT_KIND, version: DCT_VERSION, header: dct_make_header, headers: dct_make_header, columns: dct_make_header, names: dct_make_header, rows: dct_make_rows, data: dct_make_rows, index: _dct_make_index(dct_make_header), options: dct_make_settings, dct_validated: DCT_VALIDATED_TOKEN}
    end
    to _dct_generated_header(width)
        set dct_gen_header to []
        set dct_gen_pos to 0
        while dct_gen_pos < width
            set dct_gen_header to push(dct_gen_header, "column_" + to_text(dct_gen_pos + 1))
            set dct_gen_pos to dct_gen_pos + 1
        end
        give back dct_gen_header
    end
    to _dct_max_width(rows)
        set dct_max_value to 0
        for each dct_max_row in rows
            if length(dct_max_row) > dct_max_value then
                set dct_max_value to length(dct_max_row)
            end
        end
        give back dct_max_value
    end
    to _dct_table_from_rows(rows, settings)
        if not is_list(rows) then
            _dct_fail("from_rows expects a list of rows")
        end
        set dct_build_input_count to length(rows)
        if settings.has_header and settings.header is nothing and dct_build_input_count > 0 then
            set dct_build_input_count to dct_build_input_count - 1
        end
        if dct_build_input_count > settings.max_rows then
            _dct_fail("row count " + to_text(dct_build_input_count) + " exceeds max_rows " + to_text(settings.max_rows))
        end
        set dct_build_rows to []
        set dct_build_cells_used to 0
        set dct_build_chars_used to 0
        for each dct_build_row in rows
            set dct_build_row_budget to _dct_text_row_budgeted(dct_build_row, settings, dct_build_cells_used, dct_build_chars_used)
            set dct_build_cells_used to dct_build_row_budget.cells
            set dct_build_chars_used to dct_build_row_budget.chars
            set dct_build_rows to push(dct_build_rows, dct_build_row_budget.row)
        end
        set dct_build_header to []
        set dct_build_data to []
        if settings.has_header then
            if settings.header is not nothing then
                set dct_build_header to _dct_text_row_bounded(settings.header, settings)
                set dct_build_data to dct_build_rows
            else if length(dct_build_rows) > 0 then
                set dct_build_header to dct_build_rows[0]
                set dct_build_data to []
                set dct_build_pos to 1
                while dct_build_pos < length(dct_build_rows)
                    set dct_build_data to push(dct_build_data, dct_build_rows[dct_build_pos])
                    set dct_build_pos to dct_build_pos + 1
                end
            end
        else
            if settings.header is not nothing then
                set dct_build_header to _dct_text_row_bounded(settings.header, settings)
            else
                set dct_build_header to _dct_generated_header(_dct_max_width(dct_build_rows))
            end
            set dct_build_data to dct_build_rows
        end
        if _dct_has_duplicate_header(dct_build_header) and settings.allow_duplicate_headers is no then
            _dct_fail("duplicate header names are not allowed without allow_duplicate_headers")
        end
        if settings.strict_width then
            for each dct_build_check in dct_build_data
                if length(dct_build_check) is not length(dct_build_header) then
                    _dct_fail("row width " + to_text(length(dct_build_check)) + " does not match header width " + to_text(length(dct_build_header)))
                end
            end
        end
        give back _dct_make_table(dct_build_header, dct_build_data, settings)
    end
    to _dct_table_alias_header_matches(value, alias_name, header, max_field)
        if not (alias_name is in keys(value)) then
            give back yes
        end
        set dct_ahm_alias to collections.field(value, alias_name)
        if not is_list(dct_ahm_alias) then
            give back no
        end
        if length(dct_ahm_alias) is not length(header) then
            give back no
        end
        set dct_ahm_pos to 0
        while dct_ahm_pos < length(header)
            if not _dct_is_cell_scalar(dct_ahm_alias[dct_ahm_pos]) then
                give back no
            end
            set dct_ahm_text to _dct_cell_text(dct_ahm_alias[dct_ahm_pos])
            if length(dct_ahm_text) > max_field then
                give back no
            end
            if dct_ahm_text is not _dct_cell_text(header[dct_ahm_pos]) then
                give back no
            end
            set dct_ahm_pos to dct_ahm_pos + 1
        end
        give back yes
    end
    to _dct_table_alias_rows_match(value, alias_name, rows, max_field)
        if not (alias_name is in keys(value)) then
            give back yes
        end
        set dct_arm_alias to collections.field(value, alias_name)
        if not is_list(dct_arm_alias) then
            give back no
        end
        if length(dct_arm_alias) is not length(rows) then
            give back no
        end
        set dct_arm_pos to 0
        while dct_arm_pos < length(rows)
            set dct_arm_row to dct_arm_alias[dct_arm_pos]
            set dct_arm_source to rows[dct_arm_pos]
            if not is_list(dct_arm_row) then
                give back no
            end
            if length(dct_arm_row) is not length(dct_arm_source) then
                give back no
            end
            set dct_arm_cell_pos to 0
            while dct_arm_cell_pos < length(dct_arm_source)
                if not _dct_is_cell_scalar(dct_arm_row[dct_arm_cell_pos]) then
                    give back no
                end
                set dct_arm_text to _dct_cell_text(dct_arm_row[dct_arm_cell_pos])
                if length(dct_arm_text) > max_field then
                    give back no
                end
                if dct_arm_text is not _dct_cell_text(dct_arm_source[dct_arm_cell_pos]) then
                    give back no
                end
                set dct_arm_cell_pos to dct_arm_cell_pos + 1
            end
            set dct_arm_pos to dct_arm_pos + 1
        end
        give back yes
    end
    to _dct_table_record_allowed_keys()
        give back ["kind", "version", "header", "headers", "columns", "names", "rows", "data", "index", "options", DCT_VALIDATED_KEY]
    end
    to _dct_table_index_matches(actual_index, header)
        if not is_record(actual_index) then
            give back no
        end
        set dct_tim_info to _dct_header_info(header)
        set dct_tim_keys to keys(actual_index)
        if length(dct_tim_keys) is 3 or length(dct_tim_keys) is 4 then
            if DCT_INDEX_FALLBACK_KEY is in dct_tim_keys and "names" is in dct_tim_keys and "positions" is in dct_tim_keys then
                set dct_tim_marker to collections.field(actual_index, DCT_INDEX_FALLBACK_KEY)
                if dct_tim_marker is yes then
                    if length(dct_tim_keys) is 4 and not ("lookup" is in dct_tim_keys) then
                        give back no
                    end
                    if length(dct_tim_keys) is 3 and ("lookup" is in dct_tim_keys) then
                        give back no
                    end
                    set dct_tim_names to collections.field(actual_index, "names")
                    set dct_tim_positions to collections.field(actual_index, "positions")
                    if not is_list(dct_tim_names) or not is_list(dct_tim_positions) then
                        give back no
                    end
                    if length(dct_tim_names) is not length(dct_tim_info.names) or length(dct_tim_positions) is not length(dct_tim_info.values) then
                        give back no
                    end
                    set dct_tim_lookup to nothing
                    if length(dct_tim_keys) is 4 then
                        set dct_tim_lookup to collections.field(actual_index, "lookup")
                        if not is_record(dct_tim_lookup) then
                            give back no
                        end
                    end
                    set dct_tim_fb_pos to 0
                    while dct_tim_fb_pos < length(dct_tim_names)
                        if dct_tim_names[dct_tim_fb_pos] is not dct_tim_info.names[dct_tim_fb_pos] then
                            give back no
                        end
                        if dct_tim_positions[dct_tim_fb_pos] is not dct_tim_info.values[dct_tim_fb_pos] then
                            give back no
                        end
                        if dct_tim_lookup is not nothing then
                            set dct_tim_lookup_entry to collections.get(dct_tim_lookup, dct_tim_names[dct_tim_fb_pos])
                            if not _dct_is_whole_number(dct_tim_lookup_entry.value) then
                                give back no
                            end
                            if dct_tim_lookup_entry.value is not dct_tim_positions[dct_tim_fb_pos] then
                                give back no
                            end
                        end
                        set dct_tim_fb_pos to dct_tim_fb_pos + 1
                    end
                    give back yes
                end
            end
        end
        if length(dct_tim_keys) is not length(dct_tim_info.names) then
            give back no
        end
        set dct_tim_values to values(actual_index)
        if not is_list(dct_tim_values) then
            give back no
        end
        if length(dct_tim_values) is not length(dct_tim_info.values) then
            give back no
        end
        set dct_tim_pos to 0
        while dct_tim_pos < length(dct_tim_info.names)
            if dct_tim_keys[dct_tim_pos] is not dct_tim_info.names[dct_tim_pos] then
                give back no
            end
            if not _dct_is_whole_number(dct_tim_values[dct_tim_pos]) then
                give back no
            end
            if dct_tim_values[dct_tim_pos] is not dct_tim_info.values[dct_tim_pos] then
                give back no
            end
            set dct_tim_pos to dct_tim_pos + 1
        end
        give back yes
    end
    to _dct_is_table_record(value)
        if not is_record(value) then
            give back no
        end
        set dct_itr_keys to keys(value)
        set dct_itr_allowed to _dct_table_record_allowed_keys()
        for each dct_itr_key in dct_itr_keys
            if not (dct_itr_key is in dct_itr_allowed) then
                give back no
            end
        end
        if not ("kind" is in dct_itr_keys) then
            give back no
        end
        if collections.field(value, "kind") is not DCT_KIND then
            give back no
        end
        if not ("version" is in dct_itr_keys) then
            give back no
        end
        set dct_itr_version to collections.field(value, "version")
        if not _dct_is_whole_number(dct_itr_version) then
            give back no
        end
        if dct_itr_version is not DCT_VERSION then
            give back no
        end
        if not ("header" is in dct_itr_keys) then
            give back no
        end
        if not is_list(collections.field(value, "header")) then
            give back no
        end
        if not ("rows" is in dct_itr_keys) then
            give back no
        end
        if not is_list(collections.field(value, "rows")) then
            give back no
        end
        if not ("headers" is in dct_itr_keys) then
            give back no
        end
        if not is_list(collections.field(value, "headers")) then
            give back no
        end
        if not ("columns" is in dct_itr_keys) then
            give back no
        end
        if not is_list(collections.field(value, "columns")) then
            give back no
        end
        if not ("names" is in dct_itr_keys) then
            give back no
        end
        if not is_list(collections.field(value, "names")) then
            give back no
        end
        if not ("data" is in dct_itr_keys) then
            give back no
        end
        if not is_list(collections.field(value, "data")) then
            give back no
        end
        if not ("index" is in dct_itr_keys) then
            give back no
        end
        if not is_record(collections.field(value, "index")) then
            give back no
        end
        if not ("options" is in dct_itr_keys) then
            give back no
        end
        if not is_record(collections.field(value, "options")) then
            give back no
        end
        give back yes
    end
    to _dct_table_matches_settings(value, dct_it_settings)
        set dct_it_header to collections.field(value, "header")
        set dct_it_rows to collections.field(value, "rows")
        if length(dct_it_header) > dct_it_settings.max_columns then
            give back no
        end
        if length(dct_it_rows) > dct_it_settings.max_rows then
            give back no
        end
        set dct_it_header_pos to 0
        set dct_it_header_text to []
        set dct_it_total_cells to length(dct_it_header)
        if dct_it_total_cells > dct_it_settings.max_total_cells then
            give back no
        end
        set dct_it_total_chars to 0
        while dct_it_header_pos < length(dct_it_header)
            set dct_it_header_cell to dct_it_header[dct_it_header_pos]
            if is_text(dct_it_header_cell) then
                set dct_it_header_cell_text to dct_it_header_cell
            else
                if not _dct_is_cell_scalar(dct_it_header_cell) then
                    give back no
                end
                set dct_it_header_cell_text to _dct_cell_text(dct_it_header_cell)
            end
            if length(dct_it_header_cell_text) > dct_it_settings.max_field_chars then
                give back no
            end
            set dct_it_total_chars to dct_it_total_chars + length(dct_it_header_cell_text)
            if dct_it_total_chars > dct_it_settings.max_total_chars then
                give back no
            end
            set dct_it_header_text to push(dct_it_header_text, dct_it_header_cell_text)
            set dct_it_header_pos to dct_it_header_pos + 1
        end
        if not _dct_table_index_matches(collections.field(value, "index"), dct_it_header_text) then
            give back no
        end
        set dct_it_options to collections.field(value, "options")
        set dct_it_opt_header to _dct_option(dct_it_options, "header", nothing)
        if dct_it_opt_header is not nothing then
            if not is_list(dct_it_opt_header) then
                give back no
            end
            if length(dct_it_opt_header) is not length(dct_it_header_text) then
                give back no
            end
            set dct_it_opt_header_pos to 0
            while dct_it_opt_header_pos < length(dct_it_opt_header)
                set dct_it_opt_header_cell to dct_it_opt_header[dct_it_opt_header_pos]
                if not _dct_is_cell_scalar(dct_it_opt_header_cell) then
                    give back no
                end
                set dct_it_opt_header_text to _dct_cell_text(dct_it_opt_header_cell)
                if length(dct_it_opt_header_text) > dct_it_settings.max_field_chars then
                    give back no
                end
                if dct_it_opt_header_text is not dct_it_header_text[dct_it_opt_header_pos] then
                    give back no
                end
                set dct_it_opt_header_pos to dct_it_opt_header_pos + 1
            end
        end
        if dct_it_settings.allow_duplicate_headers is no then
            if _dct_has_duplicate_header(dct_it_header_text) then
                give back no
            end
        end
        set dct_it_row_pos to 0
        while dct_it_row_pos < length(dct_it_rows)
            set dct_it_row to dct_it_rows[dct_it_row_pos]
            if not is_list(dct_it_row) then
                give back no
            end
            if length(dct_it_row) > dct_it_settings.max_columns then
                give back no
            end
            set dct_it_total_cells to dct_it_total_cells + length(dct_it_row)
            if dct_it_total_cells > dct_it_settings.max_total_cells then
                give back no
            end
            if dct_it_settings.strict_width and length(dct_it_row) is not length(dct_it_header) then
                give back no
            end
            set dct_it_cell_pos to 0
            while dct_it_cell_pos < length(dct_it_row)
                set dct_it_cell to dct_it_row[dct_it_cell_pos]
                if is_text(dct_it_cell) then
                    if length(dct_it_cell) > dct_it_settings.max_field_chars then
                        give back no
                    end
                    set dct_it_total_chars to dct_it_total_chars + length(dct_it_cell)
                else
                    if not _dct_is_cell_scalar(dct_it_cell) then
                        give back no
                    end
                    set dct_it_cell_text_value to _dct_cell_text(dct_it_cell)
                    if length(dct_it_cell_text_value) > dct_it_settings.max_field_chars then
                        give back no
                    end
                    set dct_it_total_chars to dct_it_total_chars + length(dct_it_cell_text_value)
                end
                if dct_it_total_chars > dct_it_settings.max_total_chars then
                    give back no
                end
                set dct_it_cell_pos to dct_it_cell_pos + 1
            end
            set dct_it_row_pos to dct_it_row_pos + 1
        end
        if not _dct_table_alias_header_matches(value, "headers", dct_it_header, dct_it_settings.max_field_chars) then
            give back no
        end
        if not _dct_table_alias_header_matches(value, "columns", dct_it_header, dct_it_settings.max_field_chars) then
            give back no
        end
        if not _dct_table_alias_header_matches(value, "names", dct_it_header, dct_it_settings.max_field_chars) then
            give back no
        end
        if not _dct_table_alias_rows_match(value, "data", dct_it_rows, dct_it_settings.max_field_chars) then
            give back no
        end
        give back yes
    end
    to _dct_is_table(value)
        if not _dct_is_table_record(value) then
            give back no
        end
        // The dct_validated marker is only a serialization compatibility field.
        // It is plain data, so it can be forged by any record or deserialized
        // payload; never trust it to skip the settings/limit/index checks below.
        set dct_it_settings to _dct_settings(collections.field(value, "options"))
        give back _dct_table_matches_settings(value, dct_it_settings)
    end
    to _dct_validate_raw_rows(rows, settings)
        set dct_raw_data_count to length(rows)
        if dct_raw_data_count > 0 then
            set dct_raw_data_count to dct_raw_data_count - 1
        end
        if dct_raw_data_count > settings.max_rows then
            _dct_fail("row count " + to_text(dct_raw_data_count) + " exceeds max_rows " + to_text(settings.max_rows))
        end
        set dct_raw_total_cells to 0
        set dct_raw_total_chars to 0
        for each dct_raw_row in rows
            if not is_list(dct_raw_row) then
                _dct_fail("each row must be a list of cells")
            end
            if length(dct_raw_row) > settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_raw_row)) + " exceeds max_columns " + to_text(settings.max_columns))
            end
            set dct_raw_total_cells to dct_raw_total_cells + length(dct_raw_row)
            if dct_raw_total_cells > settings.max_total_cells then
                _dct_fail("total cell count " + to_text(dct_raw_total_cells) + " exceeds max_total_cells " + to_text(settings.max_total_cells))
            end
            for each dct_raw_cell in dct_raw_row
                if not _dct_is_cell_scalar(dct_raw_cell) then
                    _dct_fail("each cell must be a scalar value")
                end
                set dct_raw_cell_text to _dct_cell_text(dct_raw_cell)
                if length(dct_raw_cell_text) > settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_raw_cell_text)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                end
                set dct_raw_total_chars to dct_raw_total_chars + length(dct_raw_cell_text)
                if dct_raw_total_chars > settings.max_total_chars then
                    _dct_fail("total field length " + to_text(dct_raw_total_chars) + " exceeds max_total_chars " + to_text(settings.max_total_chars))
                end
            end
        end
        give back nothing
    end
    to _dct_header_of_with(table, settings)
        if _dct_is_table(table) then
            give back _dct_text_row(table.header)
        end
        if is_list(table) then
            _dct_validate_raw_rows(table, settings)
            if length(table) > 0 then
                give back _dct_text_row(table[0])
            end
            give back []
        end
        _dct_fail("expected a csv table")
        give back []
    end
    to _dct_header_of(table)
        give back _dct_header_of_with(table, _dct_settings(nothing))
    end
    to _dct_rows_of_with(table, settings)
        if _dct_is_table(table) then
            give back table.rows
        end
        if is_list(table) then
            _dct_validate_raw_rows(table, settings)
            set dct_rows_out to []
            set dct_rows_pos to 1
            while dct_rows_pos < length(table)
                set dct_rows_out to push(dct_rows_out, _dct_text_row(table[dct_rows_pos]))
                set dct_rows_pos to dct_rows_pos + 1
            end
            give back dct_rows_out
        end
        _dct_fail("expected a csv table")
        give back []
    end
    to _dct_rows_of(table)
        give back _dct_rows_of_with(table, _dct_settings(nothing))
    end
    to _dct_source_parts_with(table, settings)
        if _dct_is_table(table) then
            give back {header: _dct_text_row(collections.field(table, "header")), rows: collections.field(table, "rows")}
        end
        if is_list(table) then
            _dct_validate_raw_rows(table, settings)
            set dct_sp_header to []
            if length(table) > 0 then
                set dct_sp_header to _dct_text_row(table[0])
            end
            set dct_sp_rows to []
            set dct_sp_pos to 1
            while dct_sp_pos < length(table)
                set dct_sp_rows to push(dct_sp_rows, _dct_text_row(table[dct_sp_pos]))
                set dct_sp_pos to dct_sp_pos + 1
            end
            give back {header: dct_sp_header, rows: dct_sp_rows}
        end
        _dct_fail("expected a csv table")
        give back {header: [], rows: []}
    end
    to _dct_source_parts(table)
        give back _dct_source_parts_with(table, _dct_settings(nothing))
    end
    to _dct_header_index_map(header)
        give back _dct_make_index(header)
    end
    to _dct_header_index_lookup(header_map, column)
        set dct_hil_found to -1
        if is_record(header_map) then
            set dct_hil_fallback to no
            try
                set dct_hil_marker to collections.field(header_map, DCT_INDEX_FALLBACK_KEY)
                if dct_hil_marker is yes then
                    set dct_hil_fallback to yes
                end
            catch error of Runtime failure
                set dct_hil_fallback to no
            end
            if dct_hil_fallback then
                try
                    set dct_hil_lookup to collections.field(header_map, "lookup")
                    set dct_hil_entry to collections.get(dct_hil_lookup, column)
                    if _dct_is_whole_number(dct_hil_entry.value) and dct_hil_entry.value >= 0 then
                        give back dct_hil_entry.value
                    end
                catch error of Runtime failure
                    set dct_hil_found to -1
                end
                try
                    set dct_hil_names to collections.field(header_map, "names")
                    if is_list(dct_hil_names) then
                        set dct_hil_pos to 0
                        while dct_hil_pos < length(dct_hil_names)
                            if dct_hil_names[dct_hil_pos] is column then
                                give back dct_hil_pos
                            end
                            set dct_hil_pos to dct_hil_pos + 1
                        end
                    end
                catch error of Runtime failure
                    set dct_hil_found to -1
                end
                give back -1
            end
            try
                set dct_hil_value to collections.field(header_map, column)
                if _dct_is_whole_number(dct_hil_value) then
                    set dct_hil_found to dct_hil_value
                end
            catch error of Runtime failure
                set dct_hil_found to -1
            end
        end
        give back dct_hil_found
    end
    to _dct_options_of(table, extra)
        if extra is not nothing and not is_record(extra) then
            _dct_fail("options must be a record")
        end
        _dct_validate_option_keys(extra)
        set dct_opts_extra to _dct_normalize_aliases(extra)
        if is_record(dct_opts_extra) then
            if "allow_lossy_projection" is in keys(dct_opts_extra) then
                set dct_opts_extra to _dct_merge_records(dct_opts_extra, {lossy_projection_explicit: yes})
            end
        end
        if _dct_is_table_record(table) then
            if is_record(dct_opts_extra) then
                give back _dct_merge_records(table.options, dct_opts_extra)
            end
            give back table.options
        end
        if is_record(dct_opts_extra) then
            give back dct_opts_extra
        end
        give back collections.namedtuple([], [])
    end
    to _dct_merge_records(base, extra)
        set dct_merge_names to []
        set dct_merge_values_map to collections.defaultdict(nothing)
        set dct_merge_seen to collections.defaultdict(no)
        if is_record(base) then
            for each dct_merge_name in keys(base)
                if collections.get(dct_merge_seen, dct_merge_name).value is no then
                    set dct_merge_names to push(dct_merge_names, dct_merge_name)
                    set dct_merge_seen to collections.put(dct_merge_seen, dct_merge_name, yes)
                end
                set dct_merge_values_map to collections.put(dct_merge_values_map, dct_merge_name, collections.field(base, dct_merge_name))
            end
        end
        if is_record(extra) then
            for each dct_merge_name in keys(extra)
                if collections.get(dct_merge_seen, dct_merge_name).value is no then
                    set dct_merge_names to push(dct_merge_names, dct_merge_name)
                    set dct_merge_seen to collections.put(dct_merge_seen, dct_merge_name, yes)
                end
                set dct_merge_values_map to collections.put(dct_merge_values_map, dct_merge_name, collections.field(extra, dct_merge_name))
            end
        end
        set dct_merge_values to []
        for each dct_merge_name in dct_merge_names
            set dct_merge_values to push(dct_merge_values, collections.get(dct_merge_values_map, dct_merge_name).value)
        end
        give back _dct_safe_record(dct_merge_names, dct_merge_values, "options")
    end
    to _dct_column_index(table, column)
        set dct_ci_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_ci_parts to _dct_source_parts_with(table, dct_ci_settings)
        set dct_ci_map to _dct_header_index_map(dct_ci_parts.header)
        give back _dct_column_index_with_settings(column, dct_ci_parts.header, dct_ci_map, dct_ci_settings)
    end
    to _dct_column_index_in_header(table, column, dct_col_header, settings)
        set dct_cih_map to _dct_header_index_map(dct_col_header)
        give back _dct_column_index_with_settings(column, dct_col_header, dct_cih_map, settings)
    end
    to _dct_column_index_with_settings(column, dct_col_header, dct_col_map, settings)
        if is_text(column) and settings.case_sensitive is no then
            give back _dct_column_index_with_settings_and_ci(column, dct_col_header, dct_col_map, settings, _dct_ci_index(dct_col_header, settings.max_field_chars))
        end
        give back _dct_column_index_with_map(column, dct_col_header, dct_col_map)
    end
    to _dct_column_index_with_settings_and_ci(column, dct_col_header, dct_col_map, settings, dct_ci_map)
        if is_text(column) and settings.case_sensitive is no then
            set dct_cis_pos to _dct_ci_lookup(dct_ci_map, column, settings.max_field_chars)
            if dct_cis_pos >= 0 then
                give back dct_cis_pos
            end
            _dct_fail("unknown column '" + _dct_error_token(column) + "'")
        end
        give back _dct_column_index_with_map(column, dct_col_header, dct_col_map)
    end
    to _dct_column_index_with_map(column, dct_col_header, dct_col_map)
        if is_number(column) then
            if not _dct_is_whole_number(column) then
                _dct_fail("column index must be a whole number")
            end
            if column < 0 then
                _dct_fail("column index must not be negative")
            end
            if column >= length(dct_col_header) then
                _dct_fail("column index " + to_text(column) + " is out of range")
            end
            give back column
        end
        if is_text(column) then
            set dct_col_pos to _dct_header_index_lookup(dct_col_map, column)
            if dct_col_pos < 0 then
                set dct_col_scan to _dct_index_of(dct_col_header, column)
                if dct_col_scan is not nothing then
                    set dct_col_pos to dct_col_scan
                end
            end
            if dct_col_pos < 0 then
                _dct_fail("unknown column '" + _dct_error_token(column) + "'")
            end
            give back dct_col_pos
        end
        _dct_fail("column must be a name or index")
        give back 0
    end
    to _dct_row_cell(row, index)
        if index < length(row) then
            give back _dct_cell_text(row[index])
        end
        give back ""
    end
    to _dct_ci_index(header, max_field_chars)
        set dct_cix_map to collections.defaultdict(-1)
        set dct_cix_pos to 0
        while dct_cix_pos < length(header)
            set dct_cix_key to lowercase(_dct_cell_text(header[dct_cix_pos]))
            if length(dct_cix_key) > max_field_chars then
                _dct_fail("field length " + to_text(length(dct_cix_key)) + " exceeds max_field_chars " + to_text(max_field_chars))
            end
            if collections.get(dct_cix_map, dct_cix_key).value is -1 then
                set dct_cix_map to collections.put(dct_cix_map, dct_cix_key, dct_cix_pos)
            end
            set dct_cix_pos to dct_cix_pos + 1
        end
        give back dct_cix_map
    end
    to _dct_ci_lookup(dct_cil_map, column, max_field_chars)
        set dct_cil_key to lowercase(column)
        if length(dct_cil_key) > max_field_chars then
            _dct_fail("field length " + to_text(length(dct_cil_key)) + " exceeds max_field_chars " + to_text(max_field_chars))
        end
        give back collections.get(dct_cil_map, dct_cil_key).value
    end
    to _dct_same_text(left, right, case_sensitive, max_field_chars)
        if case_sensitive then
            if left is right then
                give back yes
            end
            give back no
        end
        set dct_st_left to lowercase(left)
        if length(dct_st_left) > max_field_chars then
            _dct_fail("field length " + to_text(length(dct_st_left)) + " exceeds max_field_chars " + to_text(max_field_chars))
        end
        set dct_st_right to lowercase(right)
        if length(dct_st_right) > max_field_chars then
            _dct_fail("field length " + to_text(length(dct_st_right)) + " exceeds max_field_chars " + to_text(max_field_chars))
        end
        if dct_st_left is dct_st_right then
            give back yes
        end
        give back no
    end
    to _dct_check_output_budget(chars, cells, settings)
        if cells > settings.max_total_cells then
            _dct_fail("total cell count " + to_text(cells) + " exceeds max_total_cells " + to_text(settings.max_total_cells))
        end
        if chars > settings.max_total_chars then
            _dct_fail("total field length " + to_text(chars) + " exceeds max_total_chars " + to_text(settings.max_total_chars))
        end
        if chars > settings.max_output_chars then
            _dct_fail("output length " + to_text(chars) + " exceeds max_output_chars " + to_text(settings.max_output_chars))
        end
        give back nothing
    end
    to _dct_trim_rows(rows)
        set dct_trim_out to []
        for each dct_trim_row in rows
            set dct_trim_cells to []
            for each dct_trim_cell in dct_trim_row
                set dct_trim_cells to push(dct_trim_cells, text.trim(dct_trim_cell))
            end
            set dct_trim_out to push(dct_trim_out, dct_trim_cells)
        end
        give back dct_trim_out
    end
    to _dct_filter_empty_rows(rows, blank_flags, settings)
        set dct_empty_out to []
        set dct_empty_pos to 0
        while dct_empty_pos < length(rows)
            set dct_empty_row to rows[dct_empty_pos]
            set dct_empty_keep to yes
            set dct_empty_flag to no
            if dct_empty_pos < length(blank_flags) then
                set dct_empty_flag to blank_flags[dct_empty_pos]
            end
            if length(dct_empty_row) is 0 then
                if not settings.zero_width_rows then
                    set dct_empty_keep to no
                end
            else if length(dct_empty_row) is 1 then
                if _dct_cell_text(dct_empty_row[0]) is "" and dct_empty_flag then
                    set dct_empty_keep to no
                end
            end
            if dct_empty_keep then
                set dct_empty_out to push(dct_empty_out, dct_empty_row)
            end
            set dct_empty_pos to dct_empty_pos + 1
        end
        give back dct_empty_out
    end
    to _dct_postprocess_rows(rows, blank_flags, settings)
        set dct_post_rows to rows
        if settings.skip_empty_lines then
            set dct_post_rows to _dct_filter_empty_rows(dct_post_rows, blank_flags, settings)
        end
        give back dct_post_rows
    end
    to parse_rows(source, options)
        set dct_pr_settings to _dct_settings(options)
        set dct_pr_parsed to _dct_parse_records(source, dct_pr_settings)
        give back _dct_postprocess_rows(dct_pr_parsed.rows, dct_pr_parsed.blank_flags, dct_pr_settings)
    end
    to from_rows(rows, options)
        set dct_fr_settings to _dct_settings(options)
        give back _dct_table_from_rows(rows, dct_fr_settings)
    end
    to parse_csv(source, options)
        set dct_pc_settings to _dct_settings(options)
        set dct_pc_parse_settings to dct_pc_settings
        if dct_pc_settings.has_header and dct_pc_settings.header is nothing then
            set dct_pc_parse_settings to _dct_merge_records(dct_pc_settings, {dct_parse_header_rows: 1})
        end
        set dct_pc_parsed to _dct_parse_records(source, dct_pc_parse_settings)
        set dct_pc_rows to _dct_postprocess_rows(dct_pc_parsed.rows, dct_pc_parsed.blank_flags, dct_pc_settings)
        give back _dct_table_from_rows(dct_pc_rows, dct_pc_settings)
    end
    to parse(source, options)
        give back parse_csv(source, options)
    end
    to parse_table(source, options)
        give back parse_csv(source, options)
    end
    to from_csv(source, options)
        give back parse_csv(source, options)
    end
    to headers(table)
        set dct_headers_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_headers_header to _dct_header_of_with(table, dct_headers_settings)
        set dct_headers_chars to 0
        for each dct_headers_name in dct_headers_header
            set dct_headers_chars to dct_headers_chars + length(_dct_cell_text(dct_headers_name))
        end
        _dct_check_output_budget(dct_headers_chars, length(dct_headers_header), dct_headers_settings)
        set dct_headers_out to []
        for each dct_headers_name in dct_headers_header
            set dct_headers_out to push(dct_headers_out, dct_headers_name)
        end
        give back dct_headers_out
    end
    to columns(table)
        give back headers(table)
    end
    to column_names(table)
        give back headers(table)
    end
    to rows(table)
        set dct_rows_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_rows_source to _dct_rows_of_with(table, dct_rows_settings)
        set dct_rows_chars to 0
        set dct_rows_cells_count to 0
        for each dct_rows_item in dct_rows_source
            for each dct_rows_cell in dct_rows_item
                set dct_rows_chars to dct_rows_chars + length(_dct_cell_text(dct_rows_cell))
                set dct_rows_cells_count to dct_rows_cells_count + 1
            end
        end
        _dct_check_output_budget(dct_rows_chars, dct_rows_cells_count, dct_rows_settings)
        set dct_rows_copy to []
        for each dct_rows_item in dct_rows_source
            set dct_rows_cells to []
            for each dct_rows_cell in dct_rows_item
                set dct_rows_cells to push(dct_rows_cells, _dct_cell_text(dct_rows_cell))
            end
            set dct_rows_copy to push(dct_rows_copy, dct_rows_cells)
        end
        give back dct_rows_copy
    end
    to row_count(table)
        set dct_rc_settings to _dct_settings(_dct_options_of(table, nothing))
        give back length(_dct_rows_of_with(table, dct_rc_settings))
    end
    to column_count(table)
        set dct_cc_settings to _dct_settings(_dct_options_of(table, nothing))
        give back length(_dct_header_of_with(table, dct_cc_settings))
    end
    to has_column(table, column)
        if is_record(column) or is_list(column) then
            give back no
        end
        set dct_hascol_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_hascol_header to _dct_header_of_with(table, dct_hascol_settings)
        if not is_text(column) then
            if is_number(column) then
                if not _dct_is_whole_number(column) then
                    give back no
                end
                if column < 0 then
                    give back no
                end
                if column >= length(dct_hascol_header) then
                    give back no
                end
                give back yes
            end
            give back no
        end
        if dct_hascol_settings.case_sensitive then
            if _dct_index_of(dct_hascol_header, column) is nothing then
                give back no
            end
            give back yes
        end
        set dct_hascol_map to _dct_ci_index(dct_hascol_header, dct_hascol_settings.max_field_chars)
        if _dct_ci_lookup(dct_hascol_map, column, dct_hascol_settings.max_field_chars) >= 0 then
            give back yes
        end
        give back no
    end
    to select_col(table, column)
        set dct_select_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_select_parts to _dct_source_parts_with(table, dct_select_settings)
        set dct_select_map to _dct_header_index_map(dct_select_parts.header)
        set dct_select_index to _dct_column_index_with_settings(column, dct_select_parts.header, dct_select_map, dct_select_settings)
        set dct_select_out to []
        set dct_select_chars to 0
        set dct_select_cells to 0
        for each dct_select_row in dct_select_parts.rows
            set dct_select_cell to _dct_row_cell(dct_select_row, dct_select_index)
            set dct_select_chars to dct_select_chars + length(dct_select_cell)
            set dct_select_cells to dct_select_cells + 1
            _dct_check_output_budget(dct_select_chars, dct_select_cells, dct_select_settings)
            set dct_select_out to push(dct_select_out, dct_select_cell)
        end
        give back dct_select_out
    end
    to column_values(table, column)
        give back select_col(table, column)
    end
    to select_columns(table, names)
        if not is_list(names) then
            _dct_fail("select_columns expects a list of column names")
        end
        set dct_selcol_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_selcol_parts to _dct_source_parts_with(table, dct_selcol_settings)
        set dct_selcol_source_header to dct_selcol_parts.header
        set dct_selcol_source_rows to dct_selcol_parts.rows
        set dct_selcol_header_map to _dct_header_index_map(dct_selcol_source_header)
        if length(names) > dct_selcol_settings.max_columns then
            _dct_fail("column count " + to_text(length(names)) + " exceeds max_columns " + to_text(dct_selcol_settings.max_columns))
        end
        if length(dct_selcol_source_rows) > dct_selcol_settings.max_rows then
            _dct_fail("row count " + to_text(length(dct_selcol_source_rows)) + " exceeds max_rows " + to_text(dct_selcol_settings.max_rows))
        end
        set dct_selcol_indexes to []
        set dct_selcol_ci_map to nothing
        if dct_selcol_settings.case_sensitive is no then
            // Build the lowercased header index once so a long list of requested
            // names costs O(columns + names) instead of O(columns * names).
            set dct_selcol_ci_map to _dct_ci_index(dct_selcol_source_header, dct_selcol_settings.max_field_chars)
        end
        for each dct_selcol_name in names
            if dct_selcol_ci_map is nothing then
                set dct_selcol_indexes to push(dct_selcol_indexes, _dct_column_index_with_settings(dct_selcol_name, dct_selcol_source_header, dct_selcol_header_map, dct_selcol_settings))
            else
                set dct_selcol_indexes to push(dct_selcol_indexes, _dct_column_index_with_settings_and_ci(dct_selcol_name, dct_selcol_source_header, dct_selcol_header_map, dct_selcol_settings, dct_selcol_ci_map))
            end
        end
        set dct_selcol_projected_cells to (length(dct_selcol_source_rows) + 1) * length(dct_selcol_indexes)
        if dct_selcol_projected_cells > dct_selcol_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_selcol_projected_cells) + " exceeds max_total_cells " + to_text(dct_selcol_settings.max_total_cells))
        end
        set dct_selcol_header to []
        for each dct_selcol_index_item in dct_selcol_indexes
            set dct_selcol_header to push(dct_selcol_header, _dct_cell_text(dct_selcol_source_header[dct_selcol_index_item]))
        end
        set dct_selcol_projected_chars to 0
        for each dct_selcol_header_cell in dct_selcol_header
            set dct_selcol_projected_chars to dct_selcol_projected_chars + length(dct_selcol_header_cell)
            if dct_selcol_projected_chars > dct_selcol_settings.max_total_chars then
                _dct_fail("total field length " + to_text(dct_selcol_projected_chars) + " exceeds max_total_chars " + to_text(dct_selcol_settings.max_total_chars))
            end
        end
        for each dct_selcol_budget_row in dct_selcol_source_rows
            for each dct_selcol_budget_index in dct_selcol_indexes
                set dct_selcol_projected_chars to dct_selcol_projected_chars + length(_dct_row_cell(dct_selcol_budget_row, dct_selcol_budget_index))
                if dct_selcol_projected_chars > dct_selcol_settings.max_total_chars then
                    _dct_fail("total field length " + to_text(dct_selcol_projected_chars) + " exceeds max_total_chars " + to_text(dct_selcol_settings.max_total_chars))
                end
            end
        end
        if dct_selcol_projected_chars > dct_selcol_settings.max_output_chars then
            _dct_fail("output length " + to_text(dct_selcol_projected_chars) + " exceeds max_output_chars " + to_text(dct_selcol_settings.max_output_chars))
        end
        set dct_selcol_rows to []
        for each dct_selcol_row in dct_selcol_source_rows
            set dct_selcol_cells to []
            for each dct_selcol_index in dct_selcol_indexes
                set dct_selcol_cells to push(dct_selcol_cells, _dct_row_cell(dct_selcol_row, dct_selcol_index))
            end
            set dct_selcol_rows to push(dct_selcol_rows, dct_selcol_cells)
        end
        if _dct_has_duplicate_header(dct_selcol_header) then
            set dct_selcol_settings to _dct_settings(_dct_merge_records(dct_selcol_settings, {allow_duplicate_headers: yes}))
        end
        give back _dct_make_table(dct_selcol_header, dct_selcol_rows, dct_selcol_settings)
    end
    to filter_eq(table, column, value, options)
        if options is not nothing and not is_record(options) then
            _dct_fail("options must be a record")
        end
        set dct_filter_settings to _dct_settings(_dct_options_of(table, options))
        set dct_filter_parts to _dct_source_parts_with(table, dct_filter_settings)
        set dct_filter_header_map to _dct_header_index_map(dct_filter_parts.header)
        set dct_filter_index to _dct_column_index_with_settings(column, dct_filter_parts.header, dct_filter_header_map, dct_filter_settings)
        if not _dct_is_cell_scalar(value) then
            _dct_fail("filter value must be a scalar value")
        end
        set dct_filter_target to _dct_cell_text(value)
        if length(dct_filter_target) > dct_filter_settings.max_field_chars then
            _dct_fail("field length " + to_text(length(dct_filter_target)) + " exceeds max_field_chars " + to_text(dct_filter_settings.max_field_chars))
        end
        set dct_filter_case to dct_filter_settings.case_sensitive
        set dct_filter_search to dct_filter_target
        if dct_filter_case is no then
            set dct_filter_search to lowercase(dct_filter_search)
            if length(dct_filter_search) > dct_filter_settings.max_field_chars then
                _dct_fail("field length " + to_text(length(dct_filter_search)) + " exceeds max_field_chars " + to_text(dct_filter_settings.max_field_chars))
            end
        end
        set dct_filter_output_settings to _dct_inherited_settings_for_header(dct_filter_parts.header, dct_filter_settings)
        set dct_filter_total_cells to length(dct_filter_parts.header)
        if dct_filter_total_cells > dct_filter_output_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_filter_total_cells) + " exceeds max_total_cells " + to_text(dct_filter_output_settings.max_total_cells))
        end
        set dct_filter_total_chars to 0
        for each dct_filter_header_cell in dct_filter_parts.header
            set dct_filter_total_chars to dct_filter_total_chars + length(_dct_cell_text(dct_filter_header_cell))
            if dct_filter_total_chars > dct_filter_output_settings.max_total_chars then
                _dct_fail("total field length " + to_text(dct_filter_total_chars) + " exceeds max_total_chars " + to_text(dct_filter_output_settings.max_total_chars))
            end
        end
        for each dct_filter_budget_row in dct_filter_parts.rows
            set dct_filter_budget_cell to _dct_row_cell(dct_filter_budget_row, dct_filter_index)
            set dct_filter_budget_haystack to dct_filter_budget_cell
            if dct_filter_case is no then
                set dct_filter_budget_haystack to lowercase(dct_filter_budget_haystack)
                if length(dct_filter_budget_haystack) > dct_filter_settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_filter_budget_haystack)) + " exceeds max_field_chars " + to_text(dct_filter_settings.max_field_chars))
                end
            end
            if _dct_same_text(dct_filter_budget_haystack, dct_filter_search, yes, dct_filter_settings.max_field_chars) then
                set dct_filter_total_cells to dct_filter_total_cells + length(dct_filter_budget_row)
                if dct_filter_total_cells > dct_filter_output_settings.max_total_cells then
                    _dct_fail("total cell count " + to_text(dct_filter_total_cells) + " exceeds max_total_cells " + to_text(dct_filter_output_settings.max_total_cells))
                end
                for each dct_filter_budget_value in dct_filter_budget_row
                    set dct_filter_total_chars to dct_filter_total_chars + length(_dct_cell_text(dct_filter_budget_value))
                    if dct_filter_total_chars > dct_filter_output_settings.max_total_chars then
                        _dct_fail("total field length " + to_text(dct_filter_total_chars) + " exceeds max_total_chars " + to_text(dct_filter_output_settings.max_total_chars))
                    end
                end
            end
        end
        set dct_filter_rows to []
        for each dct_filter_row in dct_filter_parts.rows
            set dct_filter_cell to _dct_row_cell(dct_filter_row, dct_filter_index)
            set dct_filter_haystack to dct_filter_cell
            if dct_filter_case is no then
                set dct_filter_haystack to lowercase(dct_filter_haystack)
                if length(dct_filter_haystack) > dct_filter_settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_filter_haystack)) + " exceeds max_field_chars " + to_text(dct_filter_settings.max_field_chars))
                end
            end
            if _dct_same_text(dct_filter_haystack, dct_filter_search, yes, dct_filter_settings.max_field_chars) then
                set dct_filter_rows to push(dct_filter_rows, dct_filter_row)
            end
        end
        give back _dct_make_table(dct_filter_parts.header, dct_filter_rows, dct_filter_output_settings)
    end
    to filter_contains(table, column, needle, options)
        if options is not nothing and not is_record(options) then
            _dct_fail("options must be a record")
        end
        set dct_fc_settings to _dct_settings(_dct_options_of(table, options))
        set dct_fc_parts to _dct_source_parts_with(table, dct_fc_settings)
        set dct_fc_header_map to _dct_header_index_map(dct_fc_parts.header)
        set dct_fc_index to _dct_column_index_with_settings(column, dct_fc_parts.header, dct_fc_header_map, dct_fc_settings)
        if not _dct_is_cell_scalar(needle) then
            _dct_fail("filter needle must be a scalar value")
        end
        set dct_fc_target to _dct_cell_text(needle)
        if length(dct_fc_target) > dct_fc_settings.max_field_chars then
            _dct_fail("field length " + to_text(length(dct_fc_target)) + " exceeds max_field_chars " + to_text(dct_fc_settings.max_field_chars))
        end
        set dct_fc_case to dct_fc_settings.case_sensitive
        set dct_fc_output_settings to _dct_inherited_settings_for_header(dct_fc_parts.header, dct_fc_settings)
        if dct_fc_case is no then
            set dct_fc_target to lowercase(dct_fc_target)
            if length(dct_fc_target) > dct_fc_settings.max_field_chars then
                _dct_fail("field length " + to_text(length(dct_fc_target)) + " exceeds max_field_chars " + to_text(dct_fc_settings.max_field_chars))
            end
        end
        set dct_fc_total_cells to length(dct_fc_parts.header)
        if dct_fc_total_cells > dct_fc_output_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_fc_total_cells) + " exceeds max_total_cells " + to_text(dct_fc_output_settings.max_total_cells))
        end
        set dct_fc_total_chars to 0
        for each dct_fc_header_cell in dct_fc_parts.header
            set dct_fc_total_chars to dct_fc_total_chars + length(_dct_cell_text(dct_fc_header_cell))
            if dct_fc_total_chars > dct_fc_output_settings.max_total_chars then
                _dct_fail("total field length " + to_text(dct_fc_total_chars) + " exceeds max_total_chars " + to_text(dct_fc_output_settings.max_total_chars))
            end
        end
        for each dct_fc_budget_row in dct_fc_parts.rows
            set dct_fc_budget_cell to _dct_row_cell(dct_fc_budget_row, dct_fc_index)
            set dct_fc_budget_haystack to dct_fc_budget_cell
            if dct_fc_case is no then
                set dct_fc_budget_haystack to lowercase(dct_fc_budget_haystack)
                if length(dct_fc_budget_haystack) > dct_fc_settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_fc_budget_haystack)) + " exceeds max_field_chars " + to_text(dct_fc_settings.max_field_chars))
                end
            end
            if contains(dct_fc_budget_haystack, dct_fc_target) then
                set dct_fc_total_cells to dct_fc_total_cells + length(dct_fc_budget_row)
                if dct_fc_total_cells > dct_fc_output_settings.max_total_cells then
                    _dct_fail("total cell count " + to_text(dct_fc_total_cells) + " exceeds max_total_cells " + to_text(dct_fc_output_settings.max_total_cells))
                end
                for each dct_fc_budget_value in dct_fc_budget_row
                    set dct_fc_total_chars to dct_fc_total_chars + length(_dct_cell_text(dct_fc_budget_value))
                    if dct_fc_total_chars > dct_fc_output_settings.max_total_chars then
                        _dct_fail("total field length " + to_text(dct_fc_total_chars) + " exceeds max_total_chars " + to_text(dct_fc_output_settings.max_total_chars))
                    end
                end
            end
        end
        set dct_fc_rows to []
        for each dct_fc_row in dct_fc_parts.rows
            set dct_fc_cell to _dct_row_cell(dct_fc_row, dct_fc_index)
            set dct_fc_haystack to dct_fc_cell
            set dct_fc_search to dct_fc_target
            if dct_fc_case is no then
                set dct_fc_haystack to lowercase(dct_fc_haystack)
                if length(dct_fc_haystack) > dct_fc_settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_fc_haystack)) + " exceeds max_field_chars " + to_text(dct_fc_settings.max_field_chars))
                end
            end
            if contains(dct_fc_haystack, dct_fc_search) then
                set dct_fc_rows to push(dct_fc_rows, dct_fc_row)
            end
        end
        give back _dct_make_table(dct_fc_parts.header, dct_fc_rows, dct_fc_output_settings)
    end
    to group_count(table, column, options)
        set dct_group_settings to _dct_settings(_dct_options_of(table, options))
        set dct_group_parts to _dct_source_parts_with(table, dct_group_settings)
        set dct_group_header_map to _dct_header_index_map(dct_group_parts.header)
        set dct_group_index to _dct_column_index_with_settings(column, dct_group_parts.header, dct_group_header_map, dct_group_settings)
        set dct_group_counts to collections.defaultdict(0)
        set dct_group_order to []
        set dct_group_distinct to 0
        for each dct_group_row in dct_group_parts.rows
            set dct_group_key to _dct_row_cell(dct_group_row, dct_group_index)
            set dct_group_found to collections.get(dct_group_counts, dct_group_key)
            if dct_group_found.value is 0 then
                if dct_group_distinct >= dct_group_settings.max_groups then
                    _dct_fail("group count " + to_text(dct_group_distinct + 1) + " exceeds max_groups " + to_text(dct_group_settings.max_groups))
                end
                set dct_group_order to push(dct_group_order, dct_group_key)
                set dct_group_distinct to dct_group_distinct + 1
            end
            set dct_group_counts to collections.put(dct_group_counts, dct_group_key, dct_group_found.value + 1)
        end
        if length(dct_group_order) > dct_group_settings.max_groups then
            _dct_fail("group count " + to_text(length(dct_group_order)) + " exceeds max_groups " + to_text(dct_group_settings.max_groups))
        end
        set dct_group_names to []
        set dct_group_values to []
        set dct_group_out_chars to 0
        for each dct_group_name in dct_group_order
            if not is_text(dct_group_name) then
                _dct_fail("group key must be text")
            end
            set dct_group_count_value to collections.get(dct_group_counts, dct_group_name).value
            set dct_group_out_chars to dct_group_out_chars + length(dct_group_name) + length(to_text(dct_group_count_value))
            _dct_check_output_budget(dct_group_out_chars, length(dct_group_names) + 1, dct_group_settings)
            set dct_group_names to push(dct_group_names, dct_group_name)
            set dct_group_values to push(dct_group_values, dct_group_count_value)
        end
        give back _dct_safe_namedtuple(dct_group_names, dct_group_values, "group_count")
    end
    to group_counts(table, column, options)
        set dct_gcs_counts to group_count(table, column, options)
        set dct_gcs_names to keys(dct_gcs_counts)
        set dct_gcs_values to values(dct_gcs_counts)
        set dct_gcs_out to []
        set dct_gcs_pos to 0
        while dct_gcs_pos < length(dct_gcs_names)
            set dct_gcs_out to push(dct_gcs_out, {value: dct_gcs_names[dct_gcs_pos], count: dct_gcs_values[dct_gcs_pos]})
            set dct_gcs_pos to dct_gcs_pos + 1
        end
        give back dct_gcs_out
    end
    to value_counts(table, column, options)
        give back group_counts(table, column, options)
    end
    to get_cell(table, row_index, column)
        if not is_number(row_index) then
            _dct_fail("row index must be a number")
        end
        if not _dct_is_whole_number(row_index) then
            _dct_fail("row index must be a whole number")
        end
        if row_index < 0 then
            _dct_fail("row index must not be negative")
        end
        set dct_get_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_get_parts to _dct_source_parts_with(table, dct_get_settings)
        set dct_get_rows to dct_get_parts.rows
        if row_index >= length(dct_get_rows) then
            _dct_fail("row index " + to_text(row_index) + " is out of range")
        end
        set dct_get_header_map to _dct_header_index_map(dct_get_parts.header)
        set dct_get_index to _dct_column_index_with_settings(column, dct_get_parts.header, dct_get_header_map, dct_get_settings)
        set dct_get_value to _dct_row_cell(dct_get_rows[row_index], dct_get_index)
        _dct_check_output_budget(length(dct_get_value), 1, dct_get_settings)
        give back dct_get_value
    end
    to set_cell(table, row_index, column, value)
        if not _dct_is_table_record(table) then
            _dct_fail("set_cell expects a csv table")
        end
        set dct_set_settings_check to _dct_settings(collections.field(table, "options"))
        if not _dct_table_matches_settings(table, dct_set_settings_check) then
            _dct_fail("set_cell expects a csv table")
        end
        if not is_number(row_index) then
            _dct_fail("row index must be a number")
        end
        if not _dct_is_whole_number(row_index) then
            _dct_fail("row index must be a whole number")
        end
        if row_index < 0 then
            _dct_fail("row index must not be negative")
        end
        set dct_set_header to _dct_text_row(collections.field(table, "header"))
        set dct_set_rows to collections.field(table, "rows")
        if row_index >= length(dct_set_rows) then
            _dct_fail("row index " + to_text(row_index) + " is out of range")
        end
        set dct_set_index to _dct_column_index_in_header(table, column, dct_set_header, dct_set_settings_check)
        if not _dct_is_cell_scalar(value) then
            _dct_fail("each cell must be a scalar value")
        end
        set dct_set_value_text to _dct_cell_text(value)
        if length(dct_set_value_text) > dct_set_settings_check.max_field_chars then
            _dct_fail("field length " + to_text(length(dct_set_value_text)) + " exceeds max_field_chars " + to_text(dct_set_settings_check.max_field_chars))
        end
        set dct_set_target to dct_set_rows[row_index]
        set dct_set_settings to _dct_settings(collections.field(table, "options"))
        if _dct_has_duplicate_header(dct_set_header) then
            set dct_set_settings to _dct_settings(_dct_merge_records(dct_set_settings, {allow_duplicate_headers: yes}))
        end
        set dct_set_target_chars to 0
        for each dct_set_target_cell in dct_set_target
            set dct_set_target_chars to dct_set_target_chars + length(_dct_cell_text(dct_set_target_cell))
        end
        set dct_set_new_cells to length(dct_set_target)
        if dct_set_index + 1 > dct_set_new_cells then
            set dct_set_new_cells to dct_set_index + 1
        end
        set dct_set_new_chars to dct_set_target_chars + length(dct_set_value_text)
        if dct_set_index < length(dct_set_target) then
            set dct_set_new_chars to dct_set_new_chars - length(_dct_cell_text(dct_set_target[dct_set_index]))
        end
        set dct_set_total_cells to length(dct_set_header)
        set dct_set_total_chars to 0
        for each dct_set_header_cell in dct_set_header
            set dct_set_total_chars to dct_set_total_chars + length(dct_set_header_cell)
        end
        for each dct_set_existing_row in dct_set_rows
            set dct_set_total_cells to dct_set_total_cells + length(dct_set_existing_row)
            for each dct_set_existing_cell in dct_set_existing_row
                set dct_set_total_chars to dct_set_total_chars + length(_dct_cell_text(dct_set_existing_cell))
            end
        end
        set dct_set_total_cells to dct_set_total_cells - length(dct_set_target) + dct_set_new_cells
        set dct_set_total_chars to dct_set_total_chars - dct_set_target_chars + dct_set_new_chars
        if dct_set_total_cells > dct_set_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_set_total_cells) + " exceeds max_total_cells " + to_text(dct_set_settings.max_total_cells))
        end
        if dct_set_total_chars > dct_set_settings.max_total_chars then
            _dct_fail("total field length " + to_text(dct_set_total_chars) + " exceeds max_total_chars " + to_text(dct_set_settings.max_total_chars))
        end
        set dct_set_cells to []
        set dct_set_pos to 0
        while dct_set_pos < dct_set_index
            if dct_set_pos < length(dct_set_target) then
                set dct_set_cells to push(dct_set_cells, dct_set_target[dct_set_pos])
            else
                set dct_set_cells to push(dct_set_cells, "")
            end
            set dct_set_pos to dct_set_pos + 1
        end
        set dct_set_cells to push(dct_set_cells, dct_set_value_text)
        set dct_set_pos to dct_set_index + 1
        while dct_set_pos < length(dct_set_target)
            set dct_set_cells to push(dct_set_cells, dct_set_target[dct_set_pos])
            set dct_set_pos to dct_set_pos + 1
        end
        set dct_set_updated to _dct_list_replace(dct_set_rows, row_index, dct_set_cells)
        give back _dct_make_table(dct_set_header, dct_set_updated, dct_set_settings)
    end
    to add_row(table, row)
        if not _dct_is_table(table) then
            _dct_fail("add_row expects a csv table")
        end
        set dct_add_settings to _dct_settings(table.options)
        set dct_add_header to _dct_text_row(table.header)
        set dct_add_rows_existing to table.rows
        if not is_list(row) then
            _dct_fail("each row must be a list of cells")
        end
        if dct_add_settings.strict_width then
            if length(row) is not length(dct_add_header) then
                _dct_fail("row width " + to_text(length(row)) + " does not match header width " + to_text(length(dct_add_header)))
            end
        end
        if length(row) > dct_add_settings.max_columns then
            _dct_fail("column count " + to_text(length(row)) + " exceeds max_columns " + to_text(dct_add_settings.max_columns))
        end
        if length(dct_add_rows_existing) >= dct_add_settings.max_rows then
            _dct_fail("row count " + to_text(length(dct_add_rows_existing) + 1) + " exceeds max_rows " + to_text(dct_add_settings.max_rows))
        end
        set dct_add_total_cells to length(dct_add_header)
        set dct_add_total_chars to 0
        for each dct_add_header_cell in dct_add_header
            set dct_add_total_chars to dct_add_total_chars + length(_dct_cell_text(dct_add_header_cell))
        end
        for each dct_add_count_row in dct_add_rows_existing
            set dct_add_total_cells to dct_add_total_cells + length(dct_add_count_row)
            for each dct_add_count_cell in dct_add_count_row
                set dct_add_total_chars to dct_add_total_chars + length(_dct_cell_text(dct_add_count_cell))
            end
        end
        set dct_add_budget to _dct_text_row_budgeted(row, dct_add_settings, dct_add_total_cells, dct_add_total_chars)
        set dct_add_cells to dct_add_budget.row
        set dct_add_rows to []
        for each dct_add_existing in dct_add_rows_existing
            set dct_add_rows to push(dct_add_rows, dct_add_existing)
        end
        set dct_add_rows to push(dct_add_rows, dct_add_cells)
        give back _dct_make_table(dct_add_header, dct_add_rows, _dct_inherited_settings_for_header(dct_add_header, dct_add_settings))
    end
    to add_column(table, name, values, fill)
        if not _dct_is_table(table) then
            _dct_fail("add_column expects a csv table")
        end
        set dct_addcol_settings to _dct_settings(table.options)
        set dct_addcol_source_header to _dct_text_row(table.header)
        set dct_addcol_source_rows to table.rows
        if not is_text(name) then
            _dct_fail("column name must be text")
        end
        if length(name) > dct_addcol_settings.max_field_chars then
            _dct_fail("field length " + to_text(length(name)) + " exceeds max_field_chars " + to_text(dct_addcol_settings.max_field_chars))
        end
        if dct_addcol_settings.allow_duplicate_headers is no then
            set dct_addcol_duplicate to no
            set dct_addcol_dup_pos to 0
            while dct_addcol_dup_pos < length(dct_addcol_source_header)
                if _dct_same_text(dct_addcol_source_header[dct_addcol_dup_pos], name, dct_addcol_settings.case_sensitive, dct_addcol_settings.max_field_chars) then
                    set dct_addcol_duplicate to yes
                    break
                end
                set dct_addcol_dup_pos to dct_addcol_dup_pos + 1
            end
            if dct_addcol_duplicate then
                _dct_fail("column '" + _dct_error_token(name) + "' already exists")
            end
        end
        if not is_list(values) then
            _dct_fail("column values must be a list")
        end
        if length(values) > length(dct_addcol_source_rows) then
            _dct_fail("column values must not exceed the row count")
        end
        if length(dct_addcol_source_header) + 1 > dct_addcol_settings.max_columns then
            _dct_fail("column count " + to_text(length(dct_addcol_source_header) + 1) + " exceeds max_columns " + to_text(dct_addcol_settings.max_columns))
        end
        set dct_addcol_scan_pos to 0
        while dct_addcol_scan_pos < length(dct_addcol_source_rows)
            set dct_addcol_scan_row to dct_addcol_source_rows[dct_addcol_scan_pos]
            if dct_addcol_settings.strict_width then
                if length(dct_addcol_scan_row) > length(dct_addcol_source_header) then
                    _dct_fail("row width " + to_text(length(dct_addcol_scan_row) + 1) + " does not match header width " + to_text(length(dct_addcol_source_header) + 1))
                end
            end
            if length(dct_addcol_scan_row) + 1 > dct_addcol_settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_addcol_scan_row) + 1) + " exceeds max_columns " + to_text(dct_addcol_settings.max_columns))
            end
            set dct_addcol_scan_pos to dct_addcol_scan_pos + 1
        end
        if not _dct_is_cell_scalar(fill) then
            _dct_fail("each cell must be a scalar value")
        end
        set dct_addcol_fill to _dct_cell_text(fill)
        if length(dct_addcol_fill) > dct_addcol_settings.max_field_chars then
            _dct_fail("field length " + to_text(length(dct_addcol_fill)) + " exceeds max_field_chars " + to_text(dct_addcol_settings.max_field_chars))
        end
        set dct_addcol_values to []
        for each dct_addcol_value in values
            if not _dct_is_cell_scalar(dct_addcol_value) then
                _dct_fail("each cell must be a scalar value")
            end
            set dct_addcol_value_text to _dct_cell_text(dct_addcol_value)
            if length(dct_addcol_value_text) > dct_addcol_settings.max_field_chars then
                _dct_fail("field length " + to_text(length(dct_addcol_value_text)) + " exceeds max_field_chars " + to_text(dct_addcol_settings.max_field_chars))
            end
            set dct_addcol_values to push(dct_addcol_values, dct_addcol_value_text)
        end
        set dct_addcol_total_cells to length(dct_addcol_source_header) + 1
        set dct_addcol_total_chars to length(name)
        for each dct_addcol_header_cell in dct_addcol_source_header
            set dct_addcol_total_chars to dct_addcol_total_chars + length(_dct_cell_text(dct_addcol_header_cell))
        end
        if dct_addcol_total_cells > dct_addcol_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_addcol_total_cells) + " exceeds max_total_cells " + to_text(dct_addcol_settings.max_total_cells))
        end
        if dct_addcol_total_chars > dct_addcol_settings.max_total_chars then
            _dct_fail("total field length " + to_text(dct_addcol_total_chars) + " exceeds max_total_chars " + to_text(dct_addcol_settings.max_total_chars))
        end
        set dct_addcol_budget_pos to 0
        while dct_addcol_budget_pos < length(dct_addcol_source_rows)
            set dct_addcol_budget_source to dct_addcol_source_rows[dct_addcol_budget_pos]
            set dct_addcol_budget_row_cells to length(dct_addcol_source_header)
            if length(dct_addcol_budget_source) > dct_addcol_budget_row_cells then
                set dct_addcol_budget_row_cells to length(dct_addcol_budget_source)
            end
            set dct_addcol_total_cells to dct_addcol_total_cells + dct_addcol_budget_row_cells + 1
            if dct_addcol_total_cells > dct_addcol_settings.max_total_cells then
                _dct_fail("total cell count " + to_text(dct_addcol_total_cells) + " exceeds max_total_cells " + to_text(dct_addcol_settings.max_total_cells))
            end
            for each dct_addcol_budget_cell in dct_addcol_budget_source
                set dct_addcol_total_chars to dct_addcol_total_chars + length(_dct_cell_text(dct_addcol_budget_cell))
            end
            if dct_addcol_budget_pos < length(dct_addcol_values) then
                set dct_addcol_total_chars to dct_addcol_total_chars + length(dct_addcol_values[dct_addcol_budget_pos])
            else
                set dct_addcol_total_chars to dct_addcol_total_chars + length(dct_addcol_fill)
            end
            if dct_addcol_total_chars > dct_addcol_settings.max_total_chars then
                _dct_fail("total field length " + to_text(dct_addcol_total_chars) + " exceeds max_total_chars " + to_text(dct_addcol_settings.max_total_chars))
            end
            set dct_addcol_budget_pos to dct_addcol_budget_pos + 1
        end
        set dct_addcol_header to []
        for each dct_addcol_name in dct_addcol_source_header
            set dct_addcol_header to push(dct_addcol_header, dct_addcol_name)
        end
        set dct_addcol_header to push(dct_addcol_header, name)
        set dct_addcol_rows to []
        set dct_addcol_pos to 0
        while dct_addcol_pos < length(dct_addcol_source_rows)
            set dct_addcol_source to dct_addcol_source_rows[dct_addcol_pos]
            set dct_addcol_row to []
            set dct_addcol_cell_pos to 0
            while dct_addcol_cell_pos < length(dct_addcol_source_header)
                if dct_addcol_cell_pos < length(dct_addcol_source) then
                    set dct_addcol_row to push(dct_addcol_row, dct_addcol_source[dct_addcol_cell_pos])
                else
                    set dct_addcol_row to push(dct_addcol_row, "")
                end
                set dct_addcol_cell_pos to dct_addcol_cell_pos + 1
            end
            if dct_addcol_pos < length(dct_addcol_values) then
                set dct_addcol_row to push(dct_addcol_row, dct_addcol_values[dct_addcol_pos])
            else
                set dct_addcol_row to push(dct_addcol_row, dct_addcol_fill)
            end
            set dct_addcol_cell_pos to length(dct_addcol_source_header)
            while dct_addcol_cell_pos < length(dct_addcol_source)
                set dct_addcol_row to push(dct_addcol_row, dct_addcol_source[dct_addcol_cell_pos])
                set dct_addcol_cell_pos to dct_addcol_cell_pos + 1
            end
            set dct_addcol_rows to push(dct_addcol_rows, dct_addcol_row)
            set dct_addcol_pos to dct_addcol_pos + 1
        end
        give back _dct_make_table(dct_addcol_header, dct_addcol_rows, dct_addcol_settings)
    end
    to to_records(table)
        set dct_rec_settings to _dct_settings(_dct_options_of(table, nothing))
        set dct_rec_parts to _dct_source_parts_with(table, dct_rec_settings)
        set dct_rec_header to dct_rec_parts.header
        if _dct_has_duplicate_header(dct_rec_header) then
            _dct_fail("to_records requires unique header names")
        end
        set dct_rec_strict_lossy to no
        if dct_rec_settings.lossy_projection_explicit and dct_rec_settings.allow_lossy_projection is no then
            set dct_rec_strict_lossy to yes
        end
        set dct_rec_header_chars to 0
        for each dct_rec_header_cell in dct_rec_header
            set dct_rec_header_chars to dct_rec_header_chars + length(_dct_cell_text(dct_rec_header_cell))
        end
        set dct_rec_chars to 0
        set dct_rec_cells_count to 0
        for each dct_rec_check_row in dct_rec_parts.rows
            if length(dct_rec_check_row) is not length(dct_rec_header) then
                if dct_rec_strict_lossy then
                    _dct_fail("row width " + to_text(length(dct_rec_check_row)) + " does not match header width " + to_text(length(dct_rec_header)) + " (set allow_lossy_projection: yes to project)")
                end
            end
            for each dct_rec_check_cell in dct_rec_check_row
                set dct_rec_chars to dct_rec_chars + length(_dct_cell_text(dct_rec_check_cell))
            end
            set dct_rec_chars to dct_rec_chars + dct_rec_header_chars
            set dct_rec_cells_count to dct_rec_cells_count + length(dct_rec_header)
            _dct_check_output_budget(dct_rec_chars, dct_rec_cells_count, dct_rec_settings)
        end
        set dct_rec_out to []
        for each dct_rec_row in dct_rec_parts.rows
            set dct_rec_values to []
            set dct_rec_pos to 0
            while dct_rec_pos < length(dct_rec_header)
                set dct_rec_values to push(dct_rec_values, _dct_row_cell(dct_rec_row, dct_rec_pos))
                set dct_rec_pos to dct_rec_pos + 1
            end
            set dct_rec_out to push(dct_rec_out, _dct_safe_namedtuple(dct_rec_header, dct_rec_values, "to_records"))
        end
        give back dct_rec_out
    end
    to from_records(records, options)
        if not is_list(records) then
            _dct_fail("from_records expects a list of records")
        end
        set dct_frec_settings to _dct_settings(options)
        set dct_frec_strict_lossy to no
        if dct_frec_settings.lossy_projection_explicit and dct_frec_settings.allow_lossy_projection is no then
            set dct_frec_strict_lossy to yes
        end
        if length(records) > dct_frec_settings.max_rows then
            _dct_fail("row count " + to_text(length(records)) + " exceeds max_rows " + to_text(dct_frec_settings.max_rows))
        end
        set dct_frec_explicit_header to dct_frec_settings.header is not nothing
        if dct_frec_explicit_header then
            set dct_frec_header to _dct_text_row_bounded(dct_frec_settings.header, dct_frec_settings)
        else
            set dct_frec_header to []
            set dct_frec_seen to collections.defaultdict(no)
            set dct_frec_first_cells to 0
            set dct_frec_first_chars to 0
            for each dct_frec_candidate in records
                if not is_record(dct_frec_candidate) then
                    _dct_fail("from_records expects records")
                end
                set dct_frec_candidate_keys to keys(dct_frec_candidate)
                if length(dct_frec_candidate_keys) > dct_frec_settings.max_columns then
                    _dct_fail("column count " + to_text(length(dct_frec_candidate_keys)) + " exceeds max_columns " + to_text(dct_frec_settings.max_columns))
                end
                set dct_frec_first_cells to dct_frec_first_cells + length(dct_frec_candidate_keys)
                if dct_frec_first_cells > dct_frec_settings.max_total_cells then
                    _dct_fail("total cell count " + to_text(dct_frec_first_cells) + " exceeds max_total_cells " + to_text(dct_frec_settings.max_total_cells))
                end
                set dct_frec_record_seen to collections.defaultdict(no)
                for each dct_frec_candidate_name in dct_frec_candidate_keys
                    if not _dct_is_cell_scalar(dct_frec_candidate_name) then
                        _dct_fail("record keys must be scalar values")
                    end
                    set dct_frec_name_text to _dct_cell_text(dct_frec_candidate_name)
                    if length(dct_frec_name_text) > dct_frec_settings.max_field_chars then
                        _dct_fail("field length " + to_text(length(dct_frec_name_text)) + " exceeds max_field_chars " + to_text(dct_frec_settings.max_field_chars))
                    end
                    if collections.get(dct_frec_record_seen, dct_frec_name_text).value is yes then
                        _dct_fail("record keys collide after normalization on '" + _dct_error_token(dct_frec_name_text) + "'")
                    end
                    set dct_frec_record_seen to collections.put(dct_frec_record_seen, dct_frec_name_text, yes)
                    set dct_frec_found to collections.get(dct_frec_seen, dct_frec_name_text)
                    if dct_frec_found.value is no then
                        if length(dct_frec_header) >= dct_frec_settings.max_columns then
                            _dct_fail("column count " + to_text(length(dct_frec_header) + 1) + " exceeds max_columns " + to_text(dct_frec_settings.max_columns))
                        end
                        set dct_frec_first_cells to dct_frec_first_cells + 1
                        if dct_frec_first_cells > dct_frec_settings.max_total_cells then
                            _dct_fail("total cell count " + to_text(dct_frec_first_cells) + " exceeds max_total_cells " + to_text(dct_frec_settings.max_total_cells))
                        end
                        set dct_frec_first_chars to dct_frec_first_chars + length(dct_frec_name_text)
                        if dct_frec_first_chars > dct_frec_settings.max_total_chars then
                            _dct_fail("total field length " + to_text(dct_frec_first_chars) + " exceeds max_total_chars " + to_text(dct_frec_settings.max_total_chars))
                        end
                        set dct_frec_header to push(dct_frec_header, dct_frec_name_text)
                        set dct_frec_seen to collections.put(dct_frec_seen, dct_frec_name_text, yes)
                    end
                    set dct_frec_first_raw_value to collections.field(dct_frec_candidate, dct_frec_candidate_name)
                    if not _dct_is_cell_scalar(dct_frec_first_raw_value) then
                        _dct_fail("each cell must be a scalar value")
                    end
                    set dct_frec_first_value_text to _dct_cell_text(dct_frec_first_raw_value)
                    if length(dct_frec_first_value_text) > dct_frec_settings.max_field_chars then
                        _dct_fail("field length " + to_text(length(dct_frec_first_value_text)) + " exceeds max_field_chars " + to_text(dct_frec_settings.max_field_chars))
                    end
                    set dct_frec_first_chars to dct_frec_first_chars + length(dct_frec_first_value_text)
                    if dct_frec_first_chars > dct_frec_settings.max_total_chars then
                        _dct_fail("total field length " + to_text(dct_frec_first_chars) + " exceeds max_total_chars " + to_text(dct_frec_settings.max_total_chars))
                    end
                end
            end
        end
        if _dct_has_duplicate_header(dct_frec_header) and dct_frec_settings.allow_duplicate_headers is no then
            _dct_fail("duplicate header names are not allowed without allow_duplicate_headers")
        end
        set dct_frec_header_chars to 0
        for each dct_frec_hname in dct_frec_header
            set dct_frec_header_chars to dct_frec_header_chars + length(dct_frec_hname)
        end
        if length(dct_frec_header) > dct_frec_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(length(dct_frec_header)) + " exceeds max_total_cells " + to_text(dct_frec_settings.max_total_cells))
        end
        if dct_frec_header_chars > dct_frec_settings.max_total_chars then
            _dct_fail("total field length " + to_text(dct_frec_header_chars) + " exceeds max_total_chars " + to_text(dct_frec_settings.max_total_chars))
        end
        set dct_frec_total_cells to length(dct_frec_header) + length(records) * length(dct_frec_header)
        if dct_frec_total_cells > dct_frec_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_frec_total_cells) + " exceeds max_total_cells " + to_text(dct_frec_settings.max_total_cells))
        end
        set dct_frec_header_members to collections.defaultdict(no)
        set dct_frec_header_counts to collections.defaultdict(0)
        set dct_frec_header_unique to []
        for each dct_frec_header_name in dct_frec_header
            if collections.get(dct_frec_header_members, dct_frec_header_name).value is no then
                set dct_frec_header_unique to push(dct_frec_header_unique, dct_frec_header_name)
            end
            set dct_frec_header_members to collections.put(dct_frec_header_members, dct_frec_header_name, yes)
            set dct_frec_header_counts to collections.put(dct_frec_header_counts, dct_frec_header_name, collections.get(dct_frec_header_counts, dct_frec_header_name).value + 1)
        end
        if dct_frec_explicit_header then
            set dct_frec_preflight_chars to dct_frec_header_chars
            for each dct_frec_pre_record in records
                if not is_record(dct_frec_pre_record) then
                    _dct_fail("from_records expects records")
                end
                set dct_frec_pre_keys to keys(dct_frec_pre_record)
                if length(dct_frec_pre_keys) > dct_frec_settings.max_columns then
                    _dct_fail("column count " + to_text(length(dct_frec_pre_keys)) + " exceeds max_columns " + to_text(dct_frec_settings.max_columns))
                end
                set dct_frec_pre_seen to collections.defaultdict(no)
                for each dct_frec_pre_key in dct_frec_pre_keys
                    if not _dct_is_cell_scalar(dct_frec_pre_key) then
                        _dct_fail("record keys must be scalar values")
                    end
                    set dct_frec_pre_key_text to _dct_cell_text(dct_frec_pre_key)
                    if length(dct_frec_pre_key_text) > dct_frec_settings.max_field_chars then
                        _dct_fail("field length " + to_text(length(dct_frec_pre_key_text)) + " exceeds max_field_chars " + to_text(dct_frec_settings.max_field_chars))
                    end
                    if collections.get(dct_frec_pre_seen, dct_frec_pre_key_text).value is yes then
                        _dct_fail("record keys collide after normalization on '" + _dct_error_token(dct_frec_pre_key_text) + "'")
                    end
                    set dct_frec_pre_seen to collections.put(dct_frec_pre_seen, dct_frec_pre_key_text, yes)
                    if dct_frec_settings.allow_lossy_projection is no then
                        if collections.get(dct_frec_header_members, dct_frec_pre_key_text).value is no then
                            _dct_fail("record key '" + _dct_error_token(dct_frec_pre_key_text) + "' is not in header (set allow_lossy_projection: yes to project)")
                        end
                    end
                    set dct_frec_pre_raw_value to collections.field(dct_frec_pre_record, dct_frec_pre_key)
                    if not _dct_is_cell_scalar(dct_frec_pre_raw_value) then
                        _dct_fail("each cell must be a scalar value")
                    end
                    set dct_frec_pre_value_text to _dct_cell_text(dct_frec_pre_raw_value)
                    if length(dct_frec_pre_value_text) > dct_frec_settings.max_field_chars then
                        _dct_fail("field length " + to_text(length(dct_frec_pre_value_text)) + " exceeds max_field_chars " + to_text(dct_frec_settings.max_field_chars))
                    end
                    set dct_frec_pre_count to collections.get(dct_frec_header_counts, dct_frec_pre_key_text).value
                    if dct_frec_pre_count > 0 then
                        set dct_frec_preflight_chars to dct_frec_preflight_chars + length(dct_frec_pre_value_text) * dct_frec_pre_count
                        if dct_frec_preflight_chars > dct_frec_settings.max_total_chars then
                            _dct_fail("total field length " + to_text(dct_frec_preflight_chars) + " exceeds max_total_chars " + to_text(dct_frec_settings.max_total_chars))
                        end
                    end
                end
                if dct_frec_strict_lossy then
                    for each dct_frec_required_name in dct_frec_header_unique
                        if collections.get(dct_frec_pre_seen, dct_frec_required_name).value is no then
                            _dct_fail("record is missing header column '" + _dct_error_token(dct_frec_required_name) + "' (set allow_lossy_projection: yes to project)")
                        end
                    end
                end
            end
        end
        set dct_frec_rows to []
        set dct_frec_total_chars to dct_frec_header_chars
        for each dct_frec_record in records
            if not is_record(dct_frec_record) then
                _dct_fail("from_records expects records")
            end
            set dct_frec_record_keys to keys(dct_frec_record)
            if length(dct_frec_record_keys) > dct_frec_settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_frec_record_keys)) + " exceeds max_columns " + to_text(dct_frec_settings.max_columns))
            end
            set dct_frec_lookup to collections.defaultdict("")
            set dct_frec_record_seen to collections.defaultdict(no)
            for each dct_frec_key in dct_frec_record_keys
                if not _dct_is_cell_scalar(dct_frec_key) then
                    _dct_fail("record keys must be scalar values")
                end
                set dct_frec_key_text to _dct_cell_text(dct_frec_key)
                if length(dct_frec_key_text) > dct_frec_settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_frec_key_text)) + " exceeds max_field_chars " + to_text(dct_frec_settings.max_field_chars))
                end
                if collections.get(dct_frec_record_seen, dct_frec_key_text).value is yes then
                    _dct_fail("record keys collide after normalization on '" + _dct_error_token(dct_frec_key_text) + "'")
                end
                set dct_frec_record_seen to collections.put(dct_frec_record_seen, dct_frec_key_text, yes)
                if dct_frec_settings.allow_lossy_projection is no then
                    if collections.get(dct_frec_header_members, dct_frec_key_text).value is no then
                        _dct_fail("record key '" + _dct_error_token(dct_frec_key_text) + "' is not in header (set allow_lossy_projection: yes to project)")
                    end
                end
                set dct_frec_raw_value to collections.field(dct_frec_record, dct_frec_key)
                if not _dct_is_cell_scalar(dct_frec_raw_value) then
                    _dct_fail("each cell must be a scalar value")
                end
                set dct_frec_value_text to _dct_cell_text(dct_frec_raw_value)
                if length(dct_frec_value_text) > dct_frec_settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_frec_value_text)) + " exceeds max_field_chars " + to_text(dct_frec_settings.max_field_chars))
                end
                set dct_frec_lookup to collections.put(dct_frec_lookup, dct_frec_key_text, dct_frec_value_text)
            end
            set dct_frec_cells to []
            for each dct_frec_name in dct_frec_header
                set dct_frec_cell_value to collections.get(dct_frec_lookup, dct_frec_name).value
                set dct_frec_total_chars to dct_frec_total_chars + length(dct_frec_cell_value)
                if dct_frec_total_chars > dct_frec_settings.max_total_chars then
                    _dct_fail("total field length " + to_text(dct_frec_total_chars) + " exceeds max_total_chars " + to_text(dct_frec_settings.max_total_chars))
                end
                set dct_frec_cells to push(dct_frec_cells, dct_frec_cell_value)
            end
            set dct_frec_rows to push(dct_frec_rows, dct_frec_cells)
        end
        give back _dct_make_table(dct_frec_header, dct_frec_rows, dct_frec_settings)
    end
    to _dct_is_formula_dangerous(value)
        if length(value) is 0 then
            give back no
        end
        set dct_fd_first to text.slice(value, 0, 1)
        if dct_fd_first is "\t" or dct_fd_first is "\r" or dct_fd_first is "\n" then
            give back yes
        end
        set dct_fd_pos to 0
        while dct_fd_pos < length(value)
            set dct_fd_char to text.slice(value, dct_fd_pos, 1)
            if _dct_is_formula_ignorable_char(dct_fd_char) then
                set dct_fd_pos to dct_fd_pos + 1
            else
                if dct_fd_char is "=" or dct_fd_char is "+" or dct_fd_char is "-" or dct_fd_char is "@" then
                    give back yes
                end
                give back no
            end
        end
        give back no
    end
    to _dct_encode_field(value, settings, budget)
        set dct_enc_field to _dct_cell_text(value)
        if length(dct_enc_field) > settings.max_field_chars then
            _dct_fail("field length " + to_text(length(dct_enc_field)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
        end
        if settings.neutralize_formulas and _dct_is_formula_dangerous(dct_enc_field) then
            set dct_enc_field to settings.formula_prefix + dct_enc_field
        end
        // The formula prefix is part of the serialized output; it is checked
        // against the output budget, not re-counted as source field length.
        if length(dct_enc_field) > budget then
            _dct_fail("output length exceeds max_output_chars " + to_text(settings.max_output_chars))
        end
        set dct_enc_quote to settings.quote
        set dct_enc_escape to settings.escape
        set dct_enc_need to settings.quote_all
        if contains(dct_enc_field, settings.delimiter) then
            set dct_enc_need to yes
        end
        if dct_enc_quote is not nothing then
            if contains(dct_enc_field, dct_enc_quote) then
                set dct_enc_need to yes
            end
        end
        if contains(dct_enc_field, "\r") or contains(dct_enc_field, "\n") then
            set dct_enc_need to yes
        end
        if text.trim(dct_enc_field) is not dct_enc_field then
            set dct_enc_need to yes
        end
        if settings.comment is not nothing then
            if starts_with(dct_enc_field, settings.comment) then
                set dct_enc_need to yes
            end
        end
        if starts_with(dct_enc_field, DCT_BOM) then
            set dct_enc_need to yes
        end
        if dct_enc_need is no then
            give back dct_enc_field
        end
        if dct_enc_quote is nothing then
            _dct_fail("field requires quoting but quoting is disabled")
        end
        // Precompute the escaped length so the budget is enforced before
        // allocating any replaced/escaped copy of the field.
        set dct_enc_escaped_len to 0
        set dct_enc_pos to 0
        while dct_enc_pos < length(dct_enc_field)
            set dct_enc_char to text.slice(dct_enc_field, dct_enc_pos, 1)
            if dct_enc_escape is not nothing and dct_enc_char is dct_enc_escape then
                set dct_enc_escaped_len to dct_enc_escaped_len + 2
            else if dct_enc_char is dct_enc_quote then
                if dct_enc_escape is not nothing then
                    set dct_enc_escaped_len to dct_enc_escaped_len + length(dct_enc_escape) + 1
                else
                    set dct_enc_escaped_len to dct_enc_escaped_len + 2
                end
            else
                set dct_enc_escaped_len to dct_enc_escaped_len + 1
            end
            set dct_enc_pos to dct_enc_pos + 1
        end
        if dct_enc_escaped_len + 2 > budget then
            _dct_fail("output length exceeds max_output_chars " + to_text(settings.max_output_chars))
        end
        set dct_enc_escaped to dct_enc_field
        if dct_enc_escape is not nothing then
            set dct_enc_escaped to text.replace(dct_enc_escaped, dct_enc_escape, dct_enc_escape + dct_enc_escape)
            set dct_enc_escaped to text.replace(dct_enc_escaped, dct_enc_quote, dct_enc_escape + dct_enc_quote)
        else
            set dct_enc_escaped to text.replace(dct_enc_escaped, dct_enc_quote, dct_enc_quote + dct_enc_quote)
        end
        give back dct_enc_quote + dct_enc_escaped + dct_enc_quote
    end
    to _dct_encode_row(row, settings, forced_settings, budget)
        if not is_list(row) then
            _dct_fail("each row must be a list of cells")
        end
        if settings.zero_width_rows and length(row) is 0 then
            set dct_zero_quote to settings.quote
            if dct_zero_quote is nothing then
                _dct_fail("zero-width row requires quoting")
            end
            if length(dct_zero_quote) * 2 > budget then
                _dct_fail("output length exceeds max_output_chars " + to_text(settings.max_output_chars))
            end
            give back dct_zero_quote + dct_zero_quote
        end
        set dct_encode_cells to []
        set dct_encode_used to 0
        for each dct_encode_cell in row
            if length(dct_encode_cells) > 0 then
                set dct_encode_used to dct_encode_used + length(settings.delimiter)
            end
            if dct_encode_used > budget then
                _dct_fail("output length exceeds max_output_chars " + to_text(settings.max_output_chars))
            end
            set dct_encode_encoded to _dct_encode_field(dct_encode_cell, settings, budget - dct_encode_used)
            set dct_encode_used to dct_encode_used + length(dct_encode_encoded)
            set dct_encode_cells to push(dct_encode_cells, dct_encode_encoded)
        end
        set dct_encode_line to text.join(dct_encode_cells, settings.delimiter)
        if settings.comment is not nothing and length(dct_encode_cells) > 0 then
            if starts_with(dct_encode_line, settings.comment) then
                set dct_encode_rest to length(dct_encode_line) - length(dct_encode_cells[0])
                if dct_encode_rest > budget then
                    _dct_fail("output length exceeds max_output_chars " + to_text(settings.max_output_chars))
                end
                set dct_encode_first to _dct_encode_field(row[0], forced_settings, budget - dct_encode_rest)
                set dct_encode_cells to _dct_list_replace(dct_encode_cells, 0, dct_encode_first)
                set dct_encode_line to text.join(dct_encode_cells, settings.delimiter)
            end
        end
        give back dct_encode_line
    end
    to to_csv(table, options)
        set dct_csv_is_table to _dct_is_table_record(table)
        set dct_csv_settings to _dct_settings(_dct_options_of(table, options))
        set dct_csv_forced_settings to _dct_merge_records(dct_csv_settings, {quote_all: yes})
        set dct_csv_lines to []
        set dct_csv_header to []
        set dct_csv_rows to []
        if dct_csv_is_table then
            if not _dct_is_table(table) then
                _dct_fail("table record is not a valid csv table")
            end
            if not _dct_table_matches_settings(table, dct_csv_settings) then
                _dct_fail("table record is not a valid csv table")
            end
            set dct_csv_header to collections.field(table, "header")
            set dct_csv_rows to collections.field(table, "rows")
            if length(dct_csv_rows) > dct_csv_settings.max_rows then
                _dct_fail("row count " + to_text(length(dct_csv_rows)) + " exceeds max_rows " + to_text(dct_csv_settings.max_rows))
            end
        else if is_list(table) then
            set dct_csv_raw_data_count to length(table)
            if dct_csv_raw_data_count > dct_csv_settings.max_rows then
                _dct_fail("row count " + to_text(dct_csv_raw_data_count) + " exceeds max_rows " + to_text(dct_csv_settings.max_rows))
            end
            if dct_csv_settings.header is not nothing then
                set dct_csv_header to _dct_text_row_bounded(dct_csv_settings.header, dct_csv_settings)
            end
            set dct_csv_rows to table
        else
            _dct_fail("to_csv expects a csv table or a list of rows")
        end
        if length(dct_csv_header) > dct_csv_settings.max_columns then
            _dct_fail("column count " + to_text(length(dct_csv_header)) + " exceeds max_columns " + to_text(dct_csv_settings.max_columns))
        end
        set dct_csv_total_cells to length(dct_csv_header)
        if dct_csv_total_cells > dct_csv_settings.max_total_cells then
            _dct_fail("total cell count " + to_text(dct_csv_total_cells) + " exceeds max_total_cells " + to_text(dct_csv_settings.max_total_cells))
        end
        set dct_csv_total_chars to 0
        for each dct_csv_header_check_cell in dct_csv_header
            set dct_csv_total_chars to dct_csv_total_chars + length(_dct_cell_text(dct_csv_header_check_cell))
        end
        if dct_csv_total_chars > dct_csv_settings.max_total_chars then
            _dct_fail("total field length " + to_text(dct_csv_total_chars) + " exceeds max_total_chars " + to_text(dct_csv_settings.max_total_chars))
        end
        for each dct_csv_width_row in dct_csv_rows
            if not is_list(dct_csv_width_row) then
                _dct_fail("each row must be a list of cells")
            end
            if length(dct_csv_width_row) > dct_csv_settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_csv_width_row)) + " exceeds max_columns " + to_text(dct_csv_settings.max_columns))
            end
            set dct_csv_total_cells to dct_csv_total_cells + length(dct_csv_width_row)
            if dct_csv_total_cells > dct_csv_settings.max_total_cells then
                _dct_fail("total cell count " + to_text(dct_csv_total_cells) + " exceeds max_total_cells " + to_text(dct_csv_settings.max_total_cells))
            end
            for each dct_csv_width_cell in dct_csv_width_row
                if not _dct_is_cell_scalar(dct_csv_width_cell) then
                    _dct_fail("each cell must be a scalar value")
                end
                set dct_csv_width_text to _dct_cell_text(dct_csv_width_cell)
                if length(dct_csv_width_text) > dct_csv_settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_csv_width_text)) + " exceeds max_field_chars " + to_text(dct_csv_settings.max_field_chars))
                end
                set dct_csv_total_chars to dct_csv_total_chars + length(dct_csv_width_text)
                if dct_csv_total_chars > dct_csv_settings.max_total_chars then
                    _dct_fail("total field length " + to_text(dct_csv_total_chars) + " exceeds max_total_chars " + to_text(dct_csv_settings.max_total_chars))
                end
            end
        end
        if dct_csv_settings.strict_width then
            set dct_csv_check_width to length(dct_csv_header)
            if not dct_csv_is_table and length(dct_csv_header) is 0 and length(dct_csv_rows) > 0 then
                set dct_csv_check_width to length(dct_csv_rows[0])
            end
            if dct_csv_is_table or length(dct_csv_header) > 0 or length(dct_csv_rows) > 0 then
                for each dct_csv_checked_row in dct_csv_rows
                    if length(dct_csv_checked_row) is not dct_csv_check_width then
                        _dct_fail("row width " + to_text(length(dct_csv_checked_row)) + " does not match header width " + to_text(dct_csv_check_width))
                    end
                end
            end
        end
        set dct_csv_width_hint to length(dct_csv_header)
        if not dct_csv_is_table and length(dct_csv_header) is 0 and length(dct_csv_rows) > 0 then
            set dct_csv_width_hint to length(dct_csv_rows[0])
        end
        set dct_csv_size to 0
        set dct_csv_trailing_size to 0
        if dct_csv_settings.trailing_newline then
            set dct_csv_trailing_size to length(dct_csv_settings.line_ending)
        end
        if length(dct_csv_header) > 0 and dct_csv_settings.include_header then
            set dct_csv_header_budget to dct_csv_settings.max_output_chars - dct_csv_trailing_size
            if length(dct_csv_lines) > 0 then
                set dct_csv_header_budget to dct_csv_settings.max_output_chars - dct_csv_size - length(dct_csv_settings.line_ending)
            end
            if dct_csv_header_budget < 0 then
                _dct_fail("output length exceeds max_output_chars " + to_text(dct_csv_settings.max_output_chars))
            end
            set dct_csv_header_line to _dct_encode_row(dct_csv_header, dct_csv_settings, dct_csv_forced_settings, dct_csv_header_budget)
            set dct_csv_size to dct_csv_size + length(dct_csv_header_line) + dct_csv_trailing_size
            if dct_csv_size > dct_csv_settings.max_output_chars then
                _dct_fail("output length " + to_text(dct_csv_size) + " exceeds max_output_chars " + to_text(dct_csv_settings.max_output_chars))
            end
            set dct_csv_lines to push(dct_csv_lines, dct_csv_header_line)
        end
        for each dct_csv_row in dct_csv_rows
            if length(dct_csv_row) is 0 and dct_csv_settings.zero_width_rows is no then
                _dct_fail("zero-width row requires zero_width_rows")
            end
            set dct_csv_row_budget to dct_csv_settings.max_output_chars - dct_csv_trailing_size
            if length(dct_csv_lines) > 0 then
                set dct_csv_row_budget to dct_csv_settings.max_output_chars - dct_csv_size - length(dct_csv_settings.line_ending)
            end
            if dct_csv_row_budget < 0 then
                _dct_fail("output length exceeds max_output_chars " + to_text(dct_csv_settings.max_output_chars))
            end
            set dct_csv_line to _dct_encode_row(dct_csv_row, dct_csv_settings, dct_csv_forced_settings, dct_csv_row_budget)
            if length(dct_csv_lines) is 0 then
                set dct_csv_size to length(dct_csv_line) + dct_csv_trailing_size
            else
                set dct_csv_size to dct_csv_size + length(dct_csv_settings.line_ending) + length(dct_csv_line)
            end
            if dct_csv_size > dct_csv_settings.max_output_chars then
                _dct_fail("output length " + to_text(dct_csv_size) + " exceeds max_output_chars " + to_text(dct_csv_settings.max_output_chars))
            end
            set dct_csv_lines to push(dct_csv_lines, dct_csv_line)
        end
        if length(dct_csv_lines) is 0 then
            give back ""
        end
        set dct_csv_text to text.join(dct_csv_lines, dct_csv_settings.line_ending)
        if dct_csv_settings.trailing_newline then
            set dct_csv_text to dct_csv_text + dct_csv_settings.line_ending
        end
        if length(dct_csv_text) > dct_csv_settings.max_output_chars then
            _dct_fail("output length " + to_text(length(dct_csv_text)) + " exceeds max_output_chars " + to_text(dct_csv_settings.max_output_chars))
        end
        give back dct_csv_text
    end
    to stringify(table, options)
        give back to_csv(table, options)
    end
    to serialize(table, options)
        give back to_csv(table, options)
    end
    to format_csv(table, options)
        give back to_csv(table, options)
    end
    export parse_rows, from_rows, parse_csv, parse, parse_table, from_csv
    export headers, columns, column_names, rows, row_count, column_count, has_column
    export select_col, column_values, select_columns, filter_eq, filter_contains
    export group_count, group_counts, value_counts, get_cell, set_cell
    export add_row, add_column, to_records, from_records
    export to_csv, stringify, serialize, format_csv
end
