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
    to _dct_fail(reason)
        assert(no, "data_csv_table: " + reason)
        // Defense in depth: if a host disables assertion checks, still raise a
        // runtime failure rather than returning a usable value from a rejected path.
        set dct_fail_guard to text.slice("", 1, 1)
        give back dct_fail_guard
    end
    to _dct_limit_option(options, key_name, fallback)
        set dct_limit_value to _dct_option(options, key_name, fallback)
        if not _dct_is_whole_number(dct_limit_value) then
            _dct_fail(key_name + " must be a whole number")
        end
        if dct_limit_value < 0 then
            _dct_fail(key_name + " must not be negative")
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
        if key_name is "separator" or key_name is "quote_char" or key_name is "escape_char" or key_name is "comment_prefix" or key_name is "trim" or key_name is "newline" then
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
        give back key_name
    end
    to _dct_known_option_keys()
        give back ["kind", "version", "delimiter", "separator", "quote", "quote_char", "escape", "escape_char", "comment", "comment_prefix", "strict", "trim_fields", "trim", "skip_empty_lines", "has_header", "header", "include_header", "strict_width", "allow_duplicate_headers", "allow_space_after_quote", "quote_all", "trailing_newline", "line_ending", "newline", "neutralize_formulas", "formula_prefix", "zero_width_rows", "max_input_chars", "max_rows", "max_columns", "max_field_chars", "max_output_chars", "case_sensitive"]
    end
    to _dct_is_near_option_key(unknown_key, known_key)
        if unknown_key is known_key then
            give back no
        end
        if length(unknown_key) is 0 then
            give back no
        end
        if text.slice(unknown_key, 0, 1) is not text.slice(known_key, 0, 1) then
            give back no
        end
        set dct_near_unknown_length to length(unknown_key)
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
        if _dct_option(options, "kind", nothing) is "data_csv_table.options" then
            give back nothing
        end
        for each dct_validate_key in keys(options)
            if _dct_index_of(_dct_known_option_keys(), dct_validate_key) is nothing then
                for each dct_validate_known in _dct_known_option_keys()
                    if _dct_is_near_option_key(dct_validate_key, dct_validate_known) then
                        _dct_fail("unknown option '" + _dct_error_token(dct_validate_key) + "' (did you mean '" + dct_validate_known + "'?)")
                    end
                end
            end
        end
        give back nothing
    end
    to _dct_normalize_aliases(override)
        if not is_record(override) then
            give back override
        end
        set dct_norm_names to []
        set dct_norm_values to []
        for each dct_norm_key in keys(override)
            if _dct_is_alias_key(dct_norm_key) is no then
                set dct_norm_pos to _dct_index_of(dct_norm_names, dct_norm_key)
                set dct_norm_value to collections.field(override, dct_norm_key)
                if dct_norm_pos is nothing then
                    set dct_norm_names to push(dct_norm_names, dct_norm_key)
                    set dct_norm_values to push(dct_norm_values, dct_norm_value)
                else
                    set dct_norm_values to _dct_list_replace(dct_norm_values, dct_norm_pos, dct_norm_value)
                end
            end
        end
        for each dct_norm_key in keys(override)
            if _dct_is_alias_key(dct_norm_key) then
                set dct_norm_canonical to _dct_alias_key(dct_norm_key)
                if _dct_index_of(keys(override), dct_norm_canonical) is nothing then
                    set dct_norm_pos to _dct_index_of(dct_norm_names, dct_norm_canonical)
                    set dct_norm_value to collections.field(override, dct_norm_key)
                    if dct_norm_pos is nothing then
                        set dct_norm_names to push(dct_norm_names, dct_norm_canonical)
                        set dct_norm_values to push(dct_norm_values, dct_norm_value)
                    else
                        set dct_norm_values to _dct_list_replace(dct_norm_values, dct_norm_pos, dct_norm_value)
                    end
                end
            end
        end
        give back collections.namedtuple(dct_norm_names, dct_norm_values)
    end
    to _dct_truthy(value, fallback)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if value is nothing then
            give back fallback
        end
        if is_text(value) then
            set dct_truth_word to lowercase(text.trim(value))
            if dct_truth_word is "yes" or dct_truth_word is "true" or dct_truth_word is "on" or dct_truth_word is "1" then
                give back yes
            end
            if dct_truth_word is "no" or dct_truth_word is "false" or dct_truth_word is "off" or dct_truth_word is "0" then
                give back no
            end
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            give back yes
        end
        give back fallback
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
        give back yes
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
        if value is "\r" or value is "\n" then
            _dct_fail(label + " must not be a line break")
        end
        if value is DCT_BOM then
            _dct_fail(label + " must not be the UTF-8 BOM")
        end
        give back value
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
        set dct_settings_delimiter to _dct_option(dct_settings_source, "delimiter", _dct_option(dct_settings_source, "separator", ","))
        if not is_text(dct_settings_delimiter) then
            _dct_fail("delimiter must be text")
        end
        if length(dct_settings_delimiter) is not 1 then
            _dct_fail("delimiter must be a single character")
        end
        if dct_settings_delimiter is "\r" or dct_settings_delimiter is "\n" then
            _dct_fail("delimiter must not be a line break")
        end
        if dct_settings_delimiter is DCT_BOM then
            _dct_fail("delimiter must not be the UTF-8 BOM")
        end
        set dct_settings_quote to _dct_optional_char(_dct_option(dct_settings_source, "quote", _dct_option(dct_settings_source, "quote_char", "\"")), "quote")
        if dct_settings_quote is dct_settings_delimiter then
            _dct_fail("quote and delimiter must differ")
        end
        set dct_settings_escape to _dct_optional_char(_dct_option(dct_settings_source, "escape", _dct_option(dct_settings_source, "escape_char", nothing)), "escape")
        if dct_settings_escape is dct_settings_delimiter then
            _dct_fail("escape and delimiter must differ")
        end
        if dct_settings_escape is not nothing and dct_settings_quote is not nothing then
            if dct_settings_escape is dct_settings_quote then
                _dct_fail("escape and quote must differ")
            end
        end
        set dct_settings_comment to _dct_option(dct_settings_source, "comment", _dct_option(dct_settings_source, "comment_prefix", nothing))
        if dct_settings_comment is not nothing then
            if not is_text(dct_settings_comment) then
                _dct_fail("comment must be text")
            end
            if length(dct_settings_comment) is 0 then
                set dct_settings_comment to nothing
            end
        end
        if dct_settings_comment is not nothing then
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
        set dct_settings_strict to _dct_truthy(_dct_option(dct_settings_source, "strict", yes), yes)
        set dct_settings_trim to _dct_truthy(_dct_option(dct_settings_source, "trim_fields", _dct_option(dct_settings_source, "trim", no)), no)
        set dct_settings_skip_empty to _dct_truthy(_dct_option(dct_settings_source, "skip_empty_lines", no), no)
        set dct_settings_has_header to _dct_truthy(_dct_option(dct_settings_source, "has_header", yes), yes)
        set dct_settings_header to _dct_option(dct_settings_source, "header", nothing)
        if dct_settings_header is not nothing then
            if not is_list(dct_settings_header) then
                _dct_fail("header option must be a list of names")
            end
        end
        set dct_settings_include_header to _dct_truthy(_dct_option(dct_settings_source, "include_header", dct_settings_has_header), dct_settings_has_header)
        set dct_settings_strict_width to _dct_truthy(_dct_option(dct_settings_source, "strict_width", no), no)
        set dct_settings_allow_duplicates to _dct_truthy(_dct_option(dct_settings_source, "allow_duplicate_headers", no), no)
        set dct_settings_space_after_quote to _dct_truthy(_dct_option(dct_settings_source, "allow_space_after_quote", no), no)
        set dct_settings_quote_all to _dct_truthy(_dct_option(dct_settings_source, "quote_all", no), no)
        set dct_settings_trailing to _dct_truthy(_dct_option(dct_settings_source, "trailing_newline", yes), yes)
        set dct_settings_line_ending to _dct_option(dct_settings_source, "line_ending", _dct_option(dct_settings_source, "newline", "\r\n"))
        set dct_settings_line_ending to _dct_line_ending(dct_settings_line_ending)
        set dct_settings_neutralize to _dct_truthy(_dct_option(dct_settings_source, "neutralize_formulas", no), no)
        set dct_settings_formula_prefix to _dct_option(dct_settings_source, "formula_prefix", "'")
        set dct_settings_zero_width to _dct_truthy(_dct_option(dct_settings_source, "zero_width_rows", no), no)
        if not is_text(dct_settings_formula_prefix) then
            _dct_fail("formula_prefix must be text")
        end
        if length(dct_settings_formula_prefix) is 0 then
            _dct_fail("formula_prefix must not be empty")
        end
        set dct_settings_max_input to _dct_limit_option(dct_settings_source, "max_input_chars", DCT_DEFAULT_MAX_INPUT_CHARS)
        set dct_settings_max_rows to _dct_limit_option(dct_settings_source, "max_rows", DCT_DEFAULT_MAX_ROWS)
        set dct_settings_max_columns to _dct_limit_option(dct_settings_source, "max_columns", DCT_DEFAULT_MAX_COLUMNS)
        set dct_settings_max_field to _dct_limit_option(dct_settings_source, "max_field_chars", DCT_DEFAULT_MAX_FIELD_CHARS)
        set dct_settings_max_output to _dct_limit_option(dct_settings_source, "max_output_chars", DCT_DEFAULT_MAX_OUTPUT_CHARS)
        set dct_settings_normalized to {kind: "data_csv_table.options", version: DCT_VERSION, delimiter: dct_settings_delimiter, quote: dct_settings_quote, escape: dct_settings_escape, comment: dct_settings_comment, strict: dct_settings_strict, trim_fields: dct_settings_trim, skip_empty_lines: dct_settings_skip_empty, has_header: dct_settings_has_header, header: dct_settings_header, include_header: dct_settings_include_header, strict_width: dct_settings_strict_width, allow_duplicate_headers: dct_settings_allow_duplicates, allow_space_after_quote: dct_settings_space_after_quote, quote_all: dct_settings_quote_all, trailing_newline: dct_settings_trailing, line_ending: dct_settings_line_ending, neutralize_formulas: dct_settings_neutralize, formula_prefix: dct_settings_formula_prefix, zero_width_rows: dct_settings_zero_width, max_input_chars: dct_settings_max_input, max_rows: dct_settings_max_rows, max_columns: dct_settings_max_columns, max_field_chars: dct_settings_max_field, max_output_chars: dct_settings_max_output}
        give back _dct_merge_records(dct_settings_source, dct_settings_normalized)
    end
    to _dct_line_ending(value)
        if value is nothing then
            give back "\r\n"
        end
        if not is_text(value) then
            _dct_fail("line_ending must be text")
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
        set dct_no_best to length(source)
        set dct_no_rest to text.slice(source, index, length(source) - index)
        for each dct_no_needle in needles
            if dct_no_needle is not nothing then
                if length(dct_no_needle) > 0 then
                    set dct_no_found to text.index_of(dct_no_rest, dct_no_needle)
                    if dct_no_found is not nothing then
                        if index + dct_no_found < dct_no_best then
                            set dct_no_best to index + dct_no_found
                        end
                    end
                end
            end
        end
        give back dct_no_best
    end
    to _dct_parse_field_text(chunks)
        give back text.join(chunks, "")
    end
    to _dct_append_parse_row(rows, row, quoted_only, settings)
        if settings.zero_width_rows and quoted_only and length(row) is 1 then
            if _dct_cell_text(row[0]) is "" then
                set row to []
            end
        end
        give back push(rows, row)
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
                give back []
            end
            set dct_p_source to text.slice(dct_p_source, 1, length(dct_p_source) - 1)
        end
        if dct_p_source is "" then
            give back []
        end
        set dct_p_delimiter to settings.delimiter
        set dct_p_quote to settings.quote
        set dct_p_escape to settings.escape
        set dct_p_comment to settings.comment
        set dct_p_strict to settings.strict
        set dct_p_allow_space to settings.allow_space_after_quote
        set dct_p_rows to []
        set dct_p_row to []
        set dct_p_chunks to []
        set dct_p_size to 0
        set dct_p_in_quotes to no
        set dct_p_after_quote to no
        set dct_p_field_started to no
        set dct_p_quoted_only to no
        set dct_p_index to 0
        set dct_p_total to length(dct_p_source)
        while dct_p_index < dct_p_total
            if dct_p_size > settings.max_field_chars then
                _dct_fail("field length " + to_text(dct_p_size) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
            end
            if length(dct_p_row) > settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_p_row)) + " exceeds max_columns " + to_text(settings.max_columns))
            end
            if length(dct_p_rows) > settings.max_rows then
                _dct_fail("row count " + to_text(length(dct_p_rows)) + " exceeds max_rows " + to_text(settings.max_rows))
            end
            set dct_p_character to text.slice(dct_p_source, dct_p_index, 1)
            if dct_p_in_quotes then
                set dct_p_next to _dct_next_of(dct_p_source, dct_p_index, [dct_p_quote, dct_p_escape])
                if dct_p_next > dct_p_index then
                    set dct_p_run to text.slice(dct_p_source, dct_p_index, dct_p_next - dct_p_index)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_run)
                    set dct_p_size to dct_p_size + length(dct_p_run)
                    set dct_p_quoted_only to no
                    set dct_p_index to dct_p_next
                    skip
                end
                if dct_p_escape is not nothing and dct_p_character is dct_p_escape then
                    if dct_p_index + 1 >= dct_p_total then
                        _dct_fail("escape character at end of input")
                    end
                    set dct_p_append to text.slice(dct_p_source, dct_p_index + 1, 1)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_append)
                    set dct_p_size to dct_p_size + length(dct_p_append)
                    set dct_p_quoted_only to no
                    set dct_p_index to dct_p_index + 2
                else if dct_p_quote is not nothing and dct_p_character is dct_p_quote then
                    if dct_p_index + 1 < dct_p_total then
                        if text.slice(dct_p_source, dct_p_index + 1, 1) is dct_p_quote then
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
                    set dct_p_chunks to push(dct_p_chunks, dct_p_character)
                    set dct_p_size to dct_p_size + 1
                    set dct_p_quoted_only to no
                    set dct_p_index to dct_p_index + 1
                end
            else if dct_p_after_quote then
                if dct_p_character is dct_p_delimiter then
                    set dct_p_row to push(dct_p_row, _dct_parse_field_text(dct_p_chunks))
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_quoted_only to no
                    set dct_p_after_quote to no
                    set dct_p_field_started to no
                    set dct_p_index to dct_p_index + 1
                else if dct_p_character is "\r" then
                    set dct_p_row to push(dct_p_row, _dct_parse_field_text(dct_p_chunks))
                    set dct_p_rows to _dct_append_parse_row(dct_p_rows, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_quoted_only to no
                    set dct_p_after_quote to no
                    set dct_p_field_started to no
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
                    set dct_p_row to push(dct_p_row, _dct_parse_field_text(dct_p_chunks))
                    set dct_p_rows to _dct_append_parse_row(dct_p_rows, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_quoted_only to no
                    set dct_p_after_quote to no
                    set dct_p_field_started to no
                    set dct_p_index to dct_p_index + 1
                else if _dct_is_horizontal_space(dct_p_character) and dct_p_allow_space then
                    set dct_p_index to dct_p_index + 1
                else if dct_p_strict then
                    _dct_fail("unexpected character after closing quote at offset " + to_text(dct_p_index))
                else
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
                set dct_p_next to _dct_next_of(dct_p_source, dct_p_index, [dct_p_delimiter, dct_p_quote, "\r", "\n"])
                if dct_p_next > dct_p_index then
                    set dct_p_run to text.slice(dct_p_source, dct_p_index, dct_p_next - dct_p_index)
                    set dct_p_chunks to push(dct_p_chunks, dct_p_run)
                    set dct_p_size to dct_p_size + length(dct_p_run)
                    set dct_p_quoted_only to no
                    set dct_p_field_started to yes
                    set dct_p_index to dct_p_next
                    skip
                end
                if dct_p_character is dct_p_delimiter then
                    set dct_p_row to push(dct_p_row, _dct_parse_field_text(dct_p_chunks))
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_quoted_only to no
                    set dct_p_field_started to no
                    set dct_p_index to dct_p_index + 1
                else if dct_p_character is "\r" then
                    set dct_p_row to push(dct_p_row, _dct_parse_field_text(dct_p_chunks))
                    set dct_p_rows to _dct_append_parse_row(dct_p_rows, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_quoted_only to no
                    set dct_p_field_started to no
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
                    set dct_p_row to push(dct_p_row, _dct_parse_field_text(dct_p_chunks))
                    set dct_p_rows to _dct_append_parse_row(dct_p_rows, dct_p_row, dct_p_quoted_only, settings)
                    set dct_p_row to []
                    set dct_p_chunks to []
                    set dct_p_size to 0
                    set dct_p_quoted_only to no
                    set dct_p_field_started to no
                    set dct_p_index to dct_p_index + 1
                else if dct_p_quote is not nothing and dct_p_character is dct_p_quote then
                    if dct_p_field_started then
                        if dct_p_strict then
                            _dct_fail("quote inside an unquoted field at offset " + to_text(dct_p_index))
                        else
                            set dct_p_chunks to push(dct_p_chunks, dct_p_character)
                            set dct_p_size to dct_p_size + 1
                            set dct_p_quoted_only to no
                            set dct_p_index to dct_p_index + 1
                        end
                    else
                        set dct_p_in_quotes to yes
                        set dct_p_field_started to yes
                        set dct_p_quoted_only to yes
                        set dct_p_index to dct_p_index + 1
                    end
                else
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
            if length(dct_p_rows) + 1 > settings.max_rows then
                _dct_fail("row count " + to_text(length(dct_p_rows) + 1) + " exceeds max_rows " + to_text(settings.max_rows))
            end
            set dct_p_row to push(dct_p_row, _dct_parse_field_text(dct_p_chunks))
            set dct_p_rows to _dct_append_parse_row(dct_p_rows, dct_p_row, dct_p_quoted_only, settings)
        end
        if length(dct_p_row) > settings.max_columns then
            _dct_fail("column count " + to_text(length(dct_p_row)) + " exceeds max_columns " + to_text(settings.max_columns))
        end
        if length(dct_p_rows) > settings.max_rows then
            _dct_fail("row count " + to_text(length(dct_p_rows)) + " exceeds max_rows " + to_text(settings.max_rows))
        end
        give back dct_p_rows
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
            give back to_text(value)
        end
        give back to_text(value)
    end
    to _dct_char_code(character)
        set dct_cc_bytes to bytes.from_text(character)
        if length(dct_cc_bytes) is 1 then
            give back dct_cc_bytes[0]
        end
        if length(dct_cc_bytes) is 2 then
            give back (dct_cc_bytes[0] - 192) * 64 + (dct_cc_bytes[1] - 128)
        end
        if length(dct_cc_bytes) is 3 then
            give back (dct_cc_bytes[0] - 224) * 4096 + (dct_cc_bytes[1] - 128) * 64 + (dct_cc_bytes[2] - 128)
        end
        if length(dct_cc_bytes) is 4 then
            give back (dct_cc_bytes[0] - 240) * 262144 + (dct_cc_bytes[1] - 128) * 4096 + (dct_cc_bytes[2] - 128) * 64 + (dct_cc_bytes[3] - 128)
        end
        give back -1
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
        if code is 1564 then
            give back yes
        end
        if code is 8206 or code is 8207 then
            give back yes
        end
        if code >= 8234 and code <= 8238 then
            give back yes
        end
        if code >= 8288 and code <= 8297 then
            give back yes
        end
        if code is 8203 or code is 8204 or code is 8205 then
            give back yes
        end
        if code >= 8232 and code <= 8233 then
            give back yes
        end
        if code is 65279 then
            give back yes
        end
        give back no
    end
    to _dct_error_token(value)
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
            set dct_text_row_out to push(dct_text_row_out, _dct_cell_text(dct_text_row_cell))
        end
        give back dct_text_row_out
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
    to _dct_header_info(header)
        set dct_info_indices to collections.defaultdict(-1)
        set dct_info_names to []
        set dct_info_values to []
        set dct_info_pos to 0
        while dct_info_pos < length(header)
            set dct_info_name to header[dct_info_pos]
            set dct_info_found to collections.get(dct_info_indices, dct_info_name)
            if dct_info_found.value is -1 then
                set dct_info_names to push(dct_info_names, dct_info_name)
                set dct_info_values to push(dct_info_values, dct_info_pos)
            end
            set dct_info_indices to collections.put(dct_info_indices, dct_info_name, dct_info_pos)
            set dct_info_pos to dct_info_pos + 1
        end
        set dct_info_duplicates to no
        if length(dct_info_names) < length(header) then
            set dct_info_duplicates to yes
        end
        give back collections.namedtuple(["names", "values", "has_duplicates"], [dct_info_names, dct_info_values, dct_info_duplicates])
    end
    to _dct_unique_names(header)
        give back _dct_header_info(header).names
    end
    to _dct_has_duplicate_header(header)
        give back _dct_header_info(header).has_duplicates
    end
    to _dct_make_index(header)
        set dct_make_info to _dct_header_info(header)
        give back collections.namedtuple(dct_make_info.names, dct_make_info.values)
    end
    to _dct_inherited_settings(table, settings)
        if _dct_has_duplicate_header(_dct_header_of(table)) then
            give back _dct_settings(_dct_merge_records(settings, {allow_duplicate_headers: yes}))
        end
        give back settings
    end
    to _dct_make_table(header, rows, settings)
        set dct_make_header to _dct_text_row(header)
        if _dct_has_duplicate_header(dct_make_header) and settings.allow_duplicate_headers is no then
            _dct_fail("duplicate header names are not allowed without allow_duplicate_headers")
        end
        if length(dct_make_header) > settings.max_columns then
            _dct_fail("column count " + to_text(length(dct_make_header)) + " exceeds max_columns " + to_text(settings.max_columns))
        end
        for each dct_make_header_cell in dct_make_header
            if length(dct_make_header_cell) > settings.max_field_chars then
                _dct_fail("field length " + to_text(length(dct_make_header_cell)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
            end
        end
        set dct_make_rows to []
        for each dct_make_row in rows
            if not is_list(dct_make_row) then
                _dct_fail("each row must be a list of cells")
            end
            if length(dct_make_rows) >= settings.max_rows then
                _dct_fail("row count " + to_text(length(dct_make_rows) + 1) + " exceeds max_rows " + to_text(settings.max_rows))
            end
            if length(dct_make_row) > settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_make_row)) + " exceeds max_columns " + to_text(settings.max_columns))
            end
            set dct_make_cells to []
            for each dct_make_cell in dct_make_row
                set dct_make_cell_text to _dct_cell_text(dct_make_cell)
                if length(dct_make_cell_text) > settings.max_field_chars then
                    _dct_fail("field length " + to_text(length(dct_make_cell_text)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
                end
                set dct_make_cells to push(dct_make_cells, dct_make_cell_text)
            end
            set dct_make_rows to push(dct_make_rows, dct_make_cells)
        end
        if settings.strict_width then
            for each dct_make_check in dct_make_rows
                if length(dct_make_check) is not length(dct_make_header) then
                    _dct_fail("row width " + to_text(length(dct_make_check)) + " does not match header width " + to_text(length(dct_make_header)))
                end
            end
        end
        give back {kind: DCT_KIND, version: DCT_VERSION, header: dct_make_header, headers: dct_make_header, columns: dct_make_header, names: dct_make_header, rows: dct_make_rows, data: dct_make_rows, index: _dct_make_index(dct_make_header), options: settings}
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
        if length(rows) > settings.max_rows then
            _dct_fail("row count " + to_text(length(rows)) + " exceeds max_rows " + to_text(settings.max_rows))
        end
        set dct_build_rows to []
        for each dct_build_row in rows
            set dct_build_rows to push(dct_build_rows, _dct_text_row(dct_build_row))
        end
        set dct_build_header to []
        set dct_build_data to []
        if settings.has_header then
            if settings.header is not nothing then
                set dct_build_header to _dct_text_row(settings.header)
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
                set dct_build_header to _dct_text_row(settings.header)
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
    to _dct_is_table(value)
        if not is_record(value) then
            give back no
        end
        if not ("kind" is in keys(value)) then
            give back no
        end
        if collections.field(value, "kind") is not DCT_KIND then
            give back no
        end
        if not ("header" is in keys(value)) then
            give back no
        end
        if not is_list(collections.field(value, "header")) then
            give back no
        end
        if not ("rows" is in keys(value)) then
            give back no
        end
        if not is_list(collections.field(value, "rows")) then
            give back no
        end
        for each dct_table_row in collections.field(value, "rows")
            if not is_list(dct_table_row) then
                give back no
            end
        end
        if not ("options" is in keys(value)) then
            give back no
        end
        if not is_record(collections.field(value, "options")) then
            give back no
        end
        give back yes
    end
    to _dct_validate_raw_rows(rows)
        for each dct_raw_row in rows
            if not is_list(dct_raw_row) then
                _dct_fail("each row must be a list of cells")
            end
        end
        give back nothing
    end
    to _dct_header_of(table)
        if _dct_is_table(table) then
            give back _dct_text_row(table.header)
        end
        if is_list(table) then
            _dct_validate_raw_rows(table)
            if length(table) > 0 then
                give back _dct_text_row(table[0])
            end
            give back []
        end
        _dct_fail("expected a csv table")
        give back []
    end
    to _dct_rows_of(table)
        if _dct_is_table(table) then
            give back table.rows
        end
        if is_list(table) then
            _dct_validate_raw_rows(table)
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
    to _dct_options_of(table, extra)
        if extra is not nothing and not is_record(extra) then
            _dct_fail("options must be a record")
        end
        _dct_validate_option_keys(extra)
        set dct_opts_extra to _dct_normalize_aliases(extra)
        if _dct_is_table(table) then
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
        set dct_merge_values to []
        if is_record(base) then
            for each dct_merge_name in keys(base)
                set dct_merge_names to push(dct_merge_names, dct_merge_name)
                set dct_merge_values to push(dct_merge_values, collections.field(base, dct_merge_name))
            end
        end
        if is_record(extra) then
            for each dct_merge_name in keys(extra)
                set dct_merge_value to collections.field(extra, dct_merge_name)
                set dct_merge_pos to _dct_index_of(dct_merge_names, dct_merge_name)
                if dct_merge_pos is nothing then
                    set dct_merge_names to push(dct_merge_names, dct_merge_name)
                    set dct_merge_values to push(dct_merge_values, dct_merge_value)
                else
                    set dct_merge_values to _dct_list_replace(dct_merge_values, dct_merge_pos, dct_merge_value)
                end
            end
        end
        give back collections.namedtuple(dct_merge_names, dct_merge_values)
    end
    to _dct_column_index(table, column)
        set dct_col_header to _dct_header_of(table)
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
            if _dct_is_table(table) then
                if "index" is in keys(table) then
                    if is_record(table.index) then
                        if column is in keys(table.index) then
                            set dct_col_indexed to collections.field(table.index, column)
                            if _dct_is_whole_number(dct_col_indexed) then
                                if dct_col_indexed >= 0 then
                                    if dct_col_indexed < length(dct_col_header) then
                                        if dct_col_header[dct_col_indexed] is column then
                                            give back dct_col_indexed
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            set dct_col_pos to _dct_index_of(dct_col_header, column)
            if dct_col_pos is nothing then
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
    to _dct_same_text(left, right, case_sensitive)
        if case_sensitive then
            if left is right then
                give back yes
            end
            give back no
        end
        if lowercase(left) is lowercase(right) then
            give back yes
        end
        give back no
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
    to _dct_filter_empty_rows(rows)
        set dct_empty_out to []
        for each dct_empty_row in rows
            set dct_empty_keep to yes
            if length(dct_empty_row) is 0 then
                set dct_empty_keep to no
            else if length(dct_empty_row) is 1 then
                if _dct_cell_text(dct_empty_row[0]) is "" then
                    set dct_empty_keep to no
                end
            end
            if dct_empty_keep then
                set dct_empty_out to push(dct_empty_out, dct_empty_row)
            end
        end
        give back dct_empty_out
    end
    to _dct_postprocess_rows(rows, settings)
        set dct_post_rows to rows
        if settings.trim_fields then
            set dct_post_rows to _dct_trim_rows(dct_post_rows)
        end
        if settings.skip_empty_lines then
            set dct_post_rows to _dct_filter_empty_rows(dct_post_rows)
        end
        give back dct_post_rows
    end
    to parse_rows(source, options)
        set dct_pr_settings to _dct_settings(options)
        give back _dct_postprocess_rows(_dct_parse_records(source, dct_pr_settings), dct_pr_settings)
    end
    to from_rows(rows, options)
        set dct_fr_settings to _dct_settings(options)
        give back _dct_table_from_rows(rows, dct_fr_settings)
    end
    to parse_csv(source, options)
        set dct_pc_settings to _dct_settings(options)
        set dct_pc_rows to _dct_postprocess_rows(_dct_parse_records(source, dct_pc_settings), dct_pc_settings)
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
        set dct_headers_out to []
        for each dct_headers_name in _dct_header_of(table)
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
        set dct_rows_copy to []
        for each dct_rows_item in _dct_rows_of(table)
            set dct_rows_cells to []
            for each dct_rows_cell in dct_rows_item
                set dct_rows_cells to push(dct_rows_cells, _dct_cell_text(dct_rows_cell))
            end
            set dct_rows_copy to push(dct_rows_copy, dct_rows_cells)
        end
        give back dct_rows_copy
    end
    to row_count(table)
        give back length(_dct_rows_of(table))
    end
    to column_count(table)
        give back length(_dct_header_of(table))
    end
    to has_column(table, column)
        if is_record(column) or is_list(column) then
            give back no
        end
        if not is_text(column) then
            if is_number(column) then
                if not _dct_is_whole_number(column) then
                    give back no
                end
                if column < 0 then
                    give back no
                end
                if column >= length(_dct_header_of(table)) then
                    give back no
                end
                give back yes
            end
            give back no
        end
        if _dct_index_of(_dct_header_of(table), column) is nothing then
            give back no
        end
        give back yes
    end
    to select_col(table, column)
        set dct_select_index to _dct_column_index(table, column)
        set dct_select_out to []
        for each dct_select_row in _dct_rows_of(table)
            set dct_select_out to push(dct_select_out, _dct_row_cell(dct_select_row, dct_select_index))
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
        set dct_selcol_source_header to _dct_header_of(table)
        set dct_selcol_indexes to []
        for each dct_selcol_name in names
            set dct_selcol_indexes to push(dct_selcol_indexes, _dct_column_index(table, dct_selcol_name))
        end
        set dct_selcol_header to []
        for each dct_selcol_index_item in dct_selcol_indexes
            set dct_selcol_header to push(dct_selcol_header, _dct_cell_text(dct_selcol_source_header[dct_selcol_index_item]))
        end
        set dct_selcol_rows to []
        for each dct_selcol_row in _dct_rows_of(table)
            set dct_selcol_cells to []
            for each dct_selcol_index in dct_selcol_indexes
                set dct_selcol_cells to push(dct_selcol_cells, _dct_row_cell(dct_selcol_row, dct_selcol_index))
            end
            set dct_selcol_rows to push(dct_selcol_rows, dct_selcol_cells)
        end
        set dct_selcol_settings to _dct_settings(_dct_merge_records(_dct_options_of(table, nothing), {allow_duplicate_headers: yes}))
        give back _dct_make_table(dct_selcol_header, dct_selcol_rows, dct_selcol_settings)
    end
    to filter_eq(table, column, value, options)
        if options is not nothing and not is_record(options) then
            _dct_fail("options must be a record")
        end
        set dct_filter_index to _dct_column_index(table, column)
        set dct_filter_target to _dct_cell_text(value)
        set dct_filter_case to _dct_truthy(_dct_option(options, "case_sensitive", yes), yes)
        set dct_filter_rows to []
        for each dct_filter_row in _dct_rows_of(table)
            set dct_filter_cell to _dct_row_cell(dct_filter_row, dct_filter_index)
            if _dct_same_text(dct_filter_cell, dct_filter_target, dct_filter_case) then
                set dct_filter_rows to push(dct_filter_rows, dct_filter_row)
            end
        end
        set dct_filter_settings to _dct_settings(_dct_options_of(table, options))
        give back _dct_make_table(_dct_header_of(table), dct_filter_rows, _dct_inherited_settings(table, dct_filter_settings))
    end
    to filter_contains(table, column, needle, options)
        if options is not nothing and not is_record(options) then
            _dct_fail("options must be a record")
        end
        set dct_fc_index to _dct_column_index(table, column)
        set dct_fc_target to _dct_cell_text(needle)
        set dct_fc_case to _dct_truthy(_dct_option(options, "case_sensitive", yes), yes)
        set dct_fc_rows to []
        for each dct_fc_row in _dct_rows_of(table)
            set dct_fc_cell to _dct_row_cell(dct_fc_row, dct_fc_index)
            set dct_fc_haystack to dct_fc_cell
            set dct_fc_search to dct_fc_target
            if dct_fc_case is no then
                set dct_fc_haystack to lowercase(dct_fc_haystack)
                set dct_fc_search to lowercase(dct_fc_search)
            end
            if contains(dct_fc_haystack, dct_fc_search) then
                set dct_fc_rows to push(dct_fc_rows, dct_fc_row)
            end
        end
        set dct_fc_settings to _dct_settings(_dct_options_of(table, options))
        give back _dct_make_table(_dct_header_of(table), dct_fc_rows, _dct_inherited_settings(table, dct_fc_settings))
    end
    to group_count(table, column)
        set dct_group_index to _dct_column_index(table, column)
        set dct_group_counts to collections.defaultdict(0)
        for each dct_group_row in _dct_rows_of(table)
            set dct_group_key to _dct_row_cell(dct_group_row, dct_group_index)
            set dct_group_found to collections.get(dct_group_counts, dct_group_key)
            set dct_group_counts to collections.put(dct_group_counts, dct_group_key, dct_group_found.value + 1)
        end
        set dct_group_names to []
        set dct_group_values to []
        for each dct_group_entry in dct_group_counts.entries
            set dct_group_names to push(dct_group_names, dct_group_entry[0])
            set dct_group_values to push(dct_group_values, dct_group_entry[1])
        end
        give back collections.namedtuple(dct_group_names, dct_group_values)
    end
    to group_counts(table, column)
        set dct_gcs_counts to group_count(table, column)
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
    to value_counts(table, column)
        give back group_counts(table, column)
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
        set dct_get_rows to _dct_rows_of(table)
        if row_index >= length(dct_get_rows) then
            _dct_fail("row index " + to_text(row_index) + " is out of range")
        end
        set dct_get_index to _dct_column_index(table, column)
        give back _dct_row_cell(dct_get_rows[row_index], dct_get_index)
    end
    to set_cell(table, row_index, column, value)
        if not _dct_is_table(table) then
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
        set dct_set_rows to _dct_rows_of(table)
        if row_index >= length(dct_set_rows) then
            _dct_fail("row index " + to_text(row_index) + " is out of range")
        end
        set dct_set_index to _dct_column_index(table, column)
        set dct_set_target to dct_set_rows[row_index]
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
        set dct_set_cells to push(dct_set_cells, _dct_cell_text(value))
        set dct_set_pos to dct_set_index + 1
        while dct_set_pos < length(dct_set_target)
            set dct_set_cells to push(dct_set_cells, dct_set_target[dct_set_pos])
            set dct_set_pos to dct_set_pos + 1
        end
        set dct_set_updated to _dct_list_replace(dct_set_rows, row_index, dct_set_cells)
        give back _dct_make_table(_dct_header_of(table), dct_set_updated, _dct_inherited_settings(table, _dct_settings(table.options)))
    end
    to add_row(table, row)
        if not _dct_is_table(table) then
            _dct_fail("add_row expects a csv table")
        end
        set dct_add_settings to _dct_settings(table.options)
        set dct_add_header to _dct_header_of(table)
        set dct_add_cells to _dct_text_row(row)
        if dct_add_settings.strict_width then
            if length(dct_add_cells) is not length(dct_add_header) then
                _dct_fail("row width " + to_text(length(dct_add_cells)) + " does not match header width " + to_text(length(dct_add_header)))
            end
        end
        set dct_add_rows to []
        for each dct_add_existing in table.rows
            set dct_add_rows to push(dct_add_rows, dct_add_existing)
        end
        set dct_add_rows to push(dct_add_rows, dct_add_cells)
        give back _dct_make_table(dct_add_header, dct_add_rows, _dct_inherited_settings(table, dct_add_settings))
    end
    to add_column(table, name, values, fill)
        if not _dct_is_table(table) then
            _dct_fail("add_column expects a csv table")
        end
        set dct_addcol_settings to _dct_settings(table.options)
        set dct_addcol_source_header to _dct_header_of(table)
        if not is_text(name) then
            _dct_fail("column name must be text")
        end
        if _dct_index_of(dct_addcol_source_header, name) is not nothing and dct_addcol_settings.allow_duplicate_headers is no then
            _dct_fail("column '" + _dct_error_token(name) + "' already exists")
        end
        if not is_list(values) then
            _dct_fail("column values must be a list")
        end
        if length(values) > length(table.rows) then
            _dct_fail("column values must not exceed the row count")
        end
        set dct_addcol_fill to _dct_cell_text(fill)
        set dct_addcol_header to []
        for each dct_addcol_name in dct_addcol_source_header
            set dct_addcol_header to push(dct_addcol_header, dct_addcol_name)
        end
        set dct_addcol_header to push(dct_addcol_header, name)
        set dct_addcol_rows to []
        set dct_addcol_pos to 0
        while dct_addcol_pos < length(table.rows)
            set dct_addcol_source to table.rows[dct_addcol_pos]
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
            if dct_addcol_pos < length(values) then
                set dct_addcol_row to push(dct_addcol_row, _dct_cell_text(values[dct_addcol_pos]))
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
        set dct_rec_header to _dct_header_of(table)
        if _dct_has_duplicate_header(dct_rec_header) then
            _dct_fail("to_records requires unique header names")
        end
        set dct_rec_out to []
        for each dct_rec_row in _dct_rows_of(table)
            set dct_rec_values to []
            set dct_rec_pos to 0
            while dct_rec_pos < length(dct_rec_header)
                set dct_rec_values to push(dct_rec_values, _dct_row_cell(dct_rec_row, dct_rec_pos))
                set dct_rec_pos to dct_rec_pos + 1
            end
            set dct_rec_out to push(dct_rec_out, collections.namedtuple(dct_rec_header, dct_rec_values))
        end
        give back dct_rec_out
    end
    to from_records(records, options)
        if not is_list(records) then
            _dct_fail("from_records expects a list of records")
        end
        set dct_frec_settings to _dct_settings(options)
        if length(records) > dct_frec_settings.max_rows then
            _dct_fail("row count " + to_text(length(records)) + " exceeds max_rows " + to_text(dct_frec_settings.max_rows))
        end
        if dct_frec_settings.header is not nothing then
            set dct_frec_header to _dct_text_row(dct_frec_settings.header)
        else
            set dct_frec_header to []
            set dct_frec_seen to collections.defaultdict(no)
            for each dct_frec_candidate in records
                if not is_record(dct_frec_candidate) then
                    _dct_fail("from_records expects records")
                end
                for each dct_frec_candidate_name in keys(dct_frec_candidate)
                    set dct_frec_name_text to _dct_cell_text(dct_frec_candidate_name)
                    set dct_frec_found to collections.get(dct_frec_seen, dct_frec_name_text)
                    if dct_frec_found.value is no then
                        set dct_frec_header to push(dct_frec_header, dct_frec_name_text)
                        set dct_frec_seen to collections.put(dct_frec_seen, dct_frec_name_text, yes)
                    end
                end
            end
        end
        if _dct_has_duplicate_header(dct_frec_header) and dct_frec_settings.allow_duplicate_headers is no then
            _dct_fail("duplicate header names are not allowed without allow_duplicate_headers")
        end
        set dct_frec_rows to []
        for each dct_frec_record in records
            if not is_record(dct_frec_record) then
                _dct_fail("from_records expects records")
            end
            set dct_frec_lookup to collections.defaultdict("")
            for each dct_frec_key in keys(dct_frec_record)
                set dct_frec_key_text to _dct_cell_text(dct_frec_key)
                set dct_frec_lookup to collections.put(dct_frec_lookup, dct_frec_key_text, _dct_cell_text(collections.field(dct_frec_record, dct_frec_key)))
            end
            set dct_frec_cells to []
            for each dct_frec_name in dct_frec_header
                set dct_frec_cells to push(dct_frec_cells, collections.get(dct_frec_lookup, dct_frec_name).value)
            end
            set dct_frec_rows to push(dct_frec_rows, dct_frec_cells)
        end
        give back _dct_make_table(dct_frec_header, dct_frec_rows, dct_frec_settings)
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
    to _dct_is_formula_dangerous(value)
        if length(value) is 0 then
            give back no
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
    to _dct_encode_field(value, settings)
        set dct_enc_field to _dct_cell_text(value)
        if length(dct_enc_field) > settings.max_field_chars then
            _dct_fail("field length " + to_text(length(dct_enc_field)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
        end
        if settings.neutralize_formulas and _dct_is_formula_dangerous(dct_enc_field) then
            set dct_enc_field to settings.formula_prefix + dct_enc_field
        end
        if length(dct_enc_field) > settings.max_field_chars then
            _dct_fail("field length " + to_text(length(dct_enc_field)) + " exceeds max_field_chars " + to_text(settings.max_field_chars))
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
        if starts_with(dct_enc_field, " ") or ends_with(dct_enc_field, " ") then
            set dct_enc_need to yes
        end
        if starts_with(dct_enc_field, "\t") or ends_with(dct_enc_field, "\t") then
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
        set dct_enc_escaped to dct_enc_field
        if dct_enc_escape is not nothing then
            set dct_enc_escaped to text.replace(dct_enc_escaped, dct_enc_escape, dct_enc_escape + dct_enc_escape)
            set dct_enc_escaped to text.replace(dct_enc_escaped, dct_enc_quote, dct_enc_escape + dct_enc_quote)
        else
            set dct_enc_escaped to text.replace(dct_enc_escaped, dct_enc_quote, dct_enc_quote + dct_enc_quote)
        end
        give back dct_enc_quote + dct_enc_escaped + dct_enc_quote
    end
    to _dct_encode_row(row, settings, forced_settings)
        if not is_list(row) then
            _dct_fail("each row must be a list of cells")
        end
        if settings.zero_width_rows and length(row) is 0 then
            set dct_zero_quote to settings.quote
            if dct_zero_quote is nothing then
                _dct_fail("zero-width row requires quoting")
            end
            give back dct_zero_quote + dct_zero_quote
        end
        set dct_encode_cells to []
        for each dct_encode_cell in row
            set dct_encode_cells to push(dct_encode_cells, _dct_encode_field(dct_encode_cell, settings))
        end
        set dct_encode_line to text.join(dct_encode_cells, settings.delimiter)
        if settings.comment is not nothing and length(dct_encode_cells) > 0 then
            if starts_with(dct_encode_line, settings.comment) then
                set dct_encode_cells to _dct_list_replace(dct_encode_cells, 0, _dct_encode_field(row[0], forced_settings))
                set dct_encode_line to text.join(dct_encode_cells, settings.delimiter)
            end
        end
        give back dct_encode_line
    end
    to to_csv(table, options)
        set dct_csv_settings to _dct_settings(_dct_options_of(table, options))
        set dct_csv_forced_settings to _dct_merge_records(dct_csv_settings, {quote_all: yes})
        set dct_csv_lines to []
        set dct_csv_header to []
        set dct_csv_rows to []
        set dct_csv_is_table to _dct_is_table(table)
        if dct_csv_is_table then
            set dct_csv_header to table.header
            set dct_csv_rows to table.rows
        else if is_list(table) then
            set dct_csv_rows to []
            for each dct_csv_raw_row in table
                set dct_csv_rows to push(dct_csv_rows, _dct_text_row(dct_csv_raw_row))
            end
        else
            _dct_fail("to_csv expects a csv table or a list of rows")
        end
        if length(dct_csv_rows) > dct_csv_settings.max_rows then
            _dct_fail("row count " + to_text(length(dct_csv_rows)) + " exceeds max_rows " + to_text(dct_csv_settings.max_rows))
        end
        if length(dct_csv_header) > dct_csv_settings.max_columns then
            _dct_fail("column count " + to_text(length(dct_csv_header)) + " exceeds max_columns " + to_text(dct_csv_settings.max_columns))
        end
        for each dct_csv_width_row in dct_csv_rows
            if length(dct_csv_width_row) > dct_csv_settings.max_columns then
                _dct_fail("column count " + to_text(length(dct_csv_width_row)) + " exceeds max_columns " + to_text(dct_csv_settings.max_columns))
            end
        end
        if dct_csv_settings.strict_width then
            set dct_csv_check_width to length(dct_csv_header)
            if not dct_csv_is_table and length(dct_csv_rows) > 0 then
                set dct_csv_check_width to length(dct_csv_rows[0])
            end
            if dct_csv_is_table or length(dct_csv_rows) > 0 then
                for each dct_csv_checked_row in dct_csv_rows
                    if length(dct_csv_checked_row) is not dct_csv_check_width then
                        _dct_fail("row width " + to_text(length(dct_csv_checked_row)) + " does not match header width " + to_text(dct_csv_check_width))
                    end
                end
            end
        end
        set dct_csv_size to 0
        set dct_csv_trailing_size to 0
        if dct_csv_settings.trailing_newline then
            set dct_csv_trailing_size to length(dct_csv_settings.line_ending)
        end
        if length(dct_csv_header) > 0 and dct_csv_settings.include_header then
            set dct_csv_header_line to _dct_encode_row(dct_csv_header, dct_csv_settings, dct_csv_forced_settings)
            set dct_csv_size to dct_csv_size + length(dct_csv_header_line) + dct_csv_trailing_size
            if dct_csv_size > dct_csv_settings.max_output_chars then
                _dct_fail("output length " + to_text(dct_csv_size) + " exceeds max_output_chars " + to_text(dct_csv_settings.max_output_chars))
            end
            set dct_csv_lines to push(dct_csv_lines, dct_csv_header_line)
        end
        for each dct_csv_row in dct_csv_rows
            set dct_csv_line to _dct_encode_row(dct_csv_row, dct_csv_settings, dct_csv_forced_settings)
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
    export all
end
