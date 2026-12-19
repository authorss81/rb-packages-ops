// cli_arg_parser — POSIX-style flags, long options and subcommands.
//
// A specification is an immutable record. add_flag, add_option, add_command
// and add_positional return an updated specification, so callers can chain
// builders without hidden global state. parse_args returns a record whose
// flags and options are named tuples, making every declared value available
// with either field access or keys().
module cli_arg_parser
    constant FLAG_KIND to "flag"
    constant OPTION_KIND to "option"
    constant COMMAND_KIND to "command"
    constant POSITIONAL_KIND to "positional"

    to _fail(c_fail_message)
        assert(no, c_fail_message)
        give back nothing
    end

    to _field(c_field_record, c_field_key, c_field_fallback)
        if is_record(c_field_record) then
            if c_field_key is in keys(c_field_record) then
                give back collections.field(c_field_record, c_field_key)
            end
        end
        give back c_field_fallback
    end

    to _has_field(c_has_field_record, c_has_field_key)
        if not is_record(c_has_field_record) then
            give back no
        end
        give back c_has_field_key is in keys(c_has_field_record)
    end

    to _as_text(c_as_text_value, c_as_text_fallback)
        if c_as_text_value is nothing then
            give back c_as_text_fallback
        end
        if is_text(c_as_text_value) then
            give back c_as_text_value
        end
        give back to_text(c_as_text_value)
    end

    to _as_list(c_as_list_value)
        if c_as_list_value is nothing then
            give back []
        end
        if is_list(c_as_list_value) then
            give back c_as_list_value
        end
        give back [c_as_list_value]
    end

    to _is_yes(c_is_yes_value)
        if c_is_yes_value is yes then
            give back yes
        end
        if is_text(c_is_yes_value) then
            set c_is_yes_word to text.lowercase(text.trim(c_is_yes_value))
            if c_is_yes_word is "yes" or c_is_yes_word is "true" or c_is_yes_word is "1" or c_is_yes_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _strip_dashes(c_strip_dashes_value)
        set c_strip_dashes_result to c_strip_dashes_value
        while starts_with(c_strip_dashes_result, "-")
            set c_strip_dashes_result to text.slice(c_strip_dashes_result, 1, length(c_strip_dashes_result) - 1)
        end
        give back c_strip_dashes_result
    end

    to _normalize_name(c_normalize_name_value)
        set c_normalize_name_result to text.lowercase(text.trim(c_normalize_name_value))
        set c_normalize_name_result to text.replace(c_normalize_name_result, "-", "_")
        set c_normalize_name_result to text.replace(c_normalize_name_result, " ", "_")
        set c_normalize_name_result to text.replace(c_normalize_name_result, ".", "_")
        give back c_normalize_name_result
    end

    to _def_aliases(c_def_aliases_short_name, c_def_aliases_long_name)
        set c_def_aliases_aliases to []
        if c_def_aliases_short_name is not nothing and c_def_aliases_short_name is not "" then
            set c_def_aliases_aliases to push(c_def_aliases_aliases, c_def_aliases_short_name)
        end
        if c_def_aliases_long_name is not nothing and c_def_aliases_long_name is not "" then
            set c_def_aliases_aliases to push(c_def_aliases_aliases, c_def_aliases_long_name)
        end
        give back c_def_aliases_aliases
    end

    to _def_label(c_def_label_definition)
        set c_def_label_label to _as_text(_field(c_def_label_definition, "long", nothing), "")
        if c_def_label_label is "" then
            set c_def_label_label to _as_text(_field(c_def_label_definition, "short", nothing), "")
        end
        if c_def_label_label is "" then
            set c_def_label_label to _as_text(_field(c_def_label_definition, "name", ""), "")
        end
        give back c_def_label_label
    end

    to _def_metavar(c_def_metavar_definition)
        set c_def_metavar_explicit to _field(c_def_metavar_definition, "metavar", nothing)
        if c_def_metavar_explicit is not nothing then
            give back _as_text(c_def_metavar_explicit, "VALUE")
        end
        set c_def_metavar_name to _as_text(_field(c_def_metavar_definition, "dest", _field(c_def_metavar_definition, "name", "value")), "value")
        give back uppercase(c_def_metavar_name)
    end

    to _def_default(c_def_default_definition)
        if _has_field(c_def_default_definition, "default") then
            give back _field(c_def_default_definition, "default", nothing)
        end
        set c_def_default_kind to _as_text(_field(c_def_default_definition, "kind", ""), "")
        if c_def_default_kind is FLAG_KIND then
            if _as_text(_field(c_def_default_definition, "action", ""), "") is "count" then
                give back 0
            end
            give back no
        end
        if c_def_default_kind is OPTION_KIND then
            if _is_yes(_field(c_def_default_definition, "multiple", no)) then
                give back []
            end
        end
        give back nothing
    end

    to _build_definition(c_build_definition_kind, c_build_definition_first, c_build_definition_second, c_build_definition_third, c_build_definition_fourth)
        set c_build_definition_def_short to nothing
        set c_build_definition_def_long to nothing
        set c_build_definition_def_description to ""
        set c_build_definition_def_options to {}

        if is_record(c_build_definition_first) then
            set c_build_definition_def_options to c_build_definition_first
            set c_build_definition_first_name to _field(c_build_definition_first, "name", _field(c_build_definition_first, "flag", _field(c_build_definition_first, "option", nothing)))
            if c_build_definition_first_name is not nothing then
                set c_build_definition_first_text to _as_text(c_build_definition_first_name, "")
                if starts_with(c_build_definition_first_text, "--") then
                    set c_build_definition_def_long to c_build_definition_first_text
                else if starts_with(c_build_definition_first_text, "-") and length(c_build_definition_first_text) > 1 then
                    set c_build_definition_def_short to c_build_definition_first_text
                else if c_build_definition_first_text is not "" then
                    set c_build_definition_def_long to "--" + c_build_definition_first_text
                end
            end
            set c_build_definition_def_short to _as_text(_field(c_build_definition_first, "short", c_build_definition_def_short), c_build_definition_def_short)
            set c_build_definition_def_long to _as_text(_field(c_build_definition_first, "long", c_build_definition_def_long), c_build_definition_def_long)
            set c_build_definition_def_description to _as_text(_field(c_build_definition_first, "description", _field(c_build_definition_first, "help", "")), "")
            if is_record(c_build_definition_second) then
                set c_build_definition_def_options to c_build_definition_second
            else if is_text(c_build_definition_second) and c_build_definition_second is not "" then
                set c_build_definition_def_description to c_build_definition_second
            end
            if is_record(c_build_definition_third) then
                set c_build_definition_def_options to c_build_definition_third
            else if is_text(c_build_definition_third) and c_build_definition_third is not "" then
                set c_build_definition_def_description to c_build_definition_third
            end
            if is_record(c_build_definition_fourth) then
                set c_build_definition_def_options to c_build_definition_fourth
            else if is_text(c_build_definition_fourth) and c_build_definition_fourth is not "" then
                set c_build_definition_def_description to c_build_definition_fourth
            end
        else
            set c_build_definition_first_text to _as_text(c_build_definition_first, "")
            set c_build_definition_second_text to _as_text(c_build_definition_second, "")
            set c_build_definition_third_text to _as_text(c_build_definition_third, "")
            set c_build_definition_fourth_text to _as_text(c_build_definition_fourth, "")
            if starts_with(c_build_definition_first_text, "--") then
                set c_build_definition_def_long to c_build_definition_first_text
            else if starts_with(c_build_definition_first_text, "-") and length(c_build_definition_first_text) > 1 then
                set c_build_definition_def_short to c_build_definition_first_text
            else if c_build_definition_first_text is not "" then
                set c_build_definition_def_long to "--" + c_build_definition_first_text
            end
            if is_record(c_build_definition_second) then
                set c_build_definition_def_options to c_build_definition_second
            else if c_build_definition_second_text is not "" then
                if starts_with(c_build_definition_second_text, "--") then
                    set c_build_definition_def_long to c_build_definition_second_text
                else if starts_with(c_build_definition_second_text, "-") and length(c_build_definition_second_text) > 1 then
                    set c_build_definition_def_short to c_build_definition_second_text
                else
                    set c_build_definition_def_description to c_build_definition_second_text
                end
            end
            if is_record(c_build_definition_third) then
                set c_build_definition_def_options to c_build_definition_third
            else if c_build_definition_third_text is not "" then
                set c_build_definition_def_description to c_build_definition_third_text
            end
            if is_record(c_build_definition_fourth) then
                set c_build_definition_def_options to c_build_definition_fourth
            else if c_build_definition_fourth_text is not "" then
                set c_build_definition_def_description to c_build_definition_fourth_text
            end
        end

        if c_build_definition_def_short is nothing and c_build_definition_def_long is nothing then
            _fail("a flag or option needs a short or long name")
        end

        set c_build_definition_source_name to c_build_definition_def_long
        if c_build_definition_source_name is nothing then
            set c_build_definition_source_name to c_build_definition_def_short
        end
        set c_build_definition_canonical to _normalize_name(_strip_dashes(c_build_definition_source_name))
        if c_build_definition_canonical is "" then
            _fail("a flag or option needs a non-empty name")
        end

        set c_build_definition_dest_source to _field(c_build_definition_def_options, "dest", _field(c_build_definition_def_options, "name", c_build_definition_canonical))
        set c_build_definition_dest to _normalize_name(_as_text(c_build_definition_dest_source, c_build_definition_canonical))
        if c_build_definition_dest is "" then
            set c_build_definition_dest to c_build_definition_canonical
        end

        set c_build_definition_description to _as_text(_field(c_build_definition_def_options, "description", _field(c_build_definition_def_options, "help", c_build_definition_def_description)), c_build_definition_def_description)
        set c_build_definition_aliases to _def_aliases(c_build_definition_def_short, c_build_definition_def_long)
        set c_build_definition_default_value to _field(c_build_definition_def_options, "default", nothing)
        set c_build_definition_required_value to _field(c_build_definition_def_options, "required", no)
        set c_build_definition_multiple_value to _field(c_build_definition_def_options, "multiple", no)
        set c_build_definition_action_value to _field(c_build_definition_def_options, "action", nothing)
        set c_build_definition_type_value to _field(c_build_definition_def_options, "type", "text")
        set c_build_definition_choices_value to _field(c_build_definition_def_options, "choices", _field(c_build_definition_def_options, "allowed", nothing))
        set c_build_definition_metavar_value to _field(c_build_definition_def_options, "metavar", _field(c_build_definition_def_options, "value_name", nothing))
        set c_build_definition_hidden_value to _field(c_build_definition_def_options, "hidden", no)

        if c_build_definition_kind is FLAG_KIND then
            if not _has_field(c_build_definition_def_options, "default") then
                set c_build_definition_default_value to no
            end
            if c_build_definition_action_value is "count" then
                set c_build_definition_multiple_value to yes
            end
            set c_build_definition_type_value to "flag"
            set c_build_definition_choices_value to nothing
            set c_build_definition_metavar_value to nothing
        else
            if not _has_field(c_build_definition_def_options, "default") then
                if _is_yes(c_build_definition_multiple_value) then
                    set c_build_definition_default_value to []
                else
                    set c_build_definition_default_value to nothing
                end
            end
        end

        give back {
            kind: c_build_definition_kind,
            short: c_build_definition_def_short,
            long: c_build_definition_def_long,
            name: c_build_definition_canonical,
            dest: c_build_definition_dest,
            description: c_build_definition_description,
            help: c_build_definition_description,
            aliases: c_build_definition_aliases,
            default: c_build_definition_default_value,
            required: c_build_definition_required_value,
            multiple: c_build_definition_multiple_value,
            action: c_build_definition_action_value,
            type: c_build_definition_type_value,
            choices: c_build_definition_choices_value,
            metavar: c_build_definition_metavar_value,
            hidden: c_build_definition_hidden_value
        }
    end

    to _find_def(c_find_def_definitions, c_find_def_token)
        if not is_list(c_find_def_definitions) then
            give back nothing
        end
        for each c_find_def_definition in c_find_def_definitions
            if _field(c_find_def_definition, "short", nothing) is c_find_def_token then
                give back c_find_def_definition
            end
            if _field(c_find_def_definition, "long", nothing) is c_find_def_token then
                give back c_find_def_definition
            end
            set c_find_def_aliases to _field(c_find_def_definition, "aliases", [])
            if is_list(c_find_def_aliases) then
                if c_find_def_token is in c_find_def_aliases then
                    give back c_find_def_definition
                end
            end
        end
        give back nothing
    end

    to _entry_get(c_entry_get_entries, c_entry_get_name, c_entry_get_fallback)
        for each c_entry_get_entry in c_entry_get_entries
            if c_entry_get_entry.name is c_entry_get_name then
                give back c_entry_get_entry.value
            end
        end
        give back c_entry_get_fallback
    end

    to _entry_set(c_entry_set_entries, c_entry_set_name, c_entry_set_value)
        set c_entry_set_result to []
        set c_entry_set_found to no
        for each c_entry_set_entry in c_entry_set_entries
            if c_entry_set_entry.name is c_entry_set_name then
                set c_entry_set_result to push(c_entry_set_result, {name: c_entry_set_name, value: c_entry_set_value})
                set c_entry_set_found to yes
            else
                set c_entry_set_result to push(c_entry_set_result, c_entry_set_entry)
            end
        end
        if c_entry_set_found is no then
            set c_entry_set_result to push(c_entry_set_result, {name: c_entry_set_name, value: c_entry_set_value})
        end
        give back c_entry_set_result
    end

    to _entries_for(c_entries_for_definitions)
        set c_entries_for_entries to []
        for each c_entries_for_definition in c_entries_for_definitions
            set c_entries_for_name to _as_text(_field(c_entries_for_definition, "dest", _field(c_entries_for_definition, "name", "")), "")
            set c_entries_for_entries to _entry_set(c_entries_for_entries, c_entries_for_name, _def_default(c_entries_for_definition))
        end
        give back c_entries_for_entries
    end

    to _add_default_entries(c_add_default_entries_entries, c_add_default_entries_definitions)
        set c_add_default_entries_result to c_add_default_entries_entries
        for each c_add_default_entries_definition in c_add_default_entries_definitions
            set c_add_default_entries_name to _as_text(_field(c_add_default_entries_definition, "dest", _field(c_add_default_entries_definition, "name", "")), "")
            set c_add_default_entries_result to _entry_set(c_add_default_entries_result, c_add_default_entries_name, _def_default(c_add_default_entries_definition))
        end
        give back c_add_default_entries_result
    end

    to _merge_definitions(c_merge_definitions_base, c_merge_definitions_extra)
        set c_merge_definitions_result to c_merge_definitions_base
        for each c_merge_definitions_definition in c_merge_definitions_extra
            set c_merge_definitions_dest to _as_text(_field(c_merge_definitions_definition, "dest", _field(c_merge_definitions_definition, "name", "")), "")
            set c_merge_definitions_replaced to []
            set c_merge_definitions_found to no
            for each c_merge_definitions_existing in c_merge_definitions_result
                if _as_text(_field(c_merge_definitions_existing, "dest", _field(c_merge_definitions_existing, "name", "")), "") is c_merge_definitions_dest then
                    set c_merge_definitions_replaced to push(c_merge_definitions_replaced, c_merge_definitions_definition)
                    set c_merge_definitions_found to yes
                else
                    set c_merge_definitions_replaced to push(c_merge_definitions_replaced, c_merge_definitions_existing)
                end
            end
            if c_merge_definitions_found is no then
                set c_merge_definitions_replaced to push(c_merge_definitions_replaced, c_merge_definitions_definition)
            end
            set c_merge_definitions_result to c_merge_definitions_replaced
        end
        give back c_merge_definitions_result
    end

    to _merge_entries(c_merge_entries_first_entries, c_merge_entries_second_entries)
        set c_merge_entries_result to c_merge_entries_first_entries
        for each c_merge_entries_entry in c_merge_entries_second_entries
            set c_merge_entries_result to _entry_set(c_merge_entries_result, c_merge_entries_entry.name, c_merge_entries_entry.value)
        end
        give back c_merge_entries_result
    end

    to _entries_namedtuple(c_entries_namedtuple_entries)
        set c_entries_namedtuple_names to []
        set c_entries_namedtuple_values to []
        for each c_entries_namedtuple_entry in c_entries_namedtuple_entries
            set c_entries_namedtuple_names to push(c_entries_namedtuple_names, c_entries_namedtuple_entry.name)
            set c_entries_namedtuple_values to push(c_entries_namedtuple_values, c_entries_namedtuple_entry.value)
        end
        give back collections.namedtuple(c_entries_namedtuple_names, c_entries_namedtuple_values)
    end

    to _looks_number(c_looks_number_token)
        set c_looks_number_parsed to nothing
        try
            set c_looks_number_parsed to to_number(c_looks_number_token)
        catch c_looks_number_problem
            set c_looks_number_parsed to nothing
        end
        give back is_number(c_looks_number_parsed)
    end

    to _to_boolean(c_to_boolean_raw)
        set c_to_boolean_word to text.lowercase(text.trim(to_text(c_to_boolean_raw)))
        if c_to_boolean_word is "yes" or c_to_boolean_word is "true" or c_to_boolean_word is "1" or c_to_boolean_word is "on" then
            give back yes
        end
        if c_to_boolean_word is "no" or c_to_boolean_word is "false" or c_to_boolean_word is "0" or c_to_boolean_word is "off" then
            give back no
        end
        _fail("expected a boolean value, not " + to_text(c_to_boolean_raw))
        give back no
    end

    to _coerce_value(c_coerce_value_definition, c_coerce_value_raw)
        set c_coerce_value_value to c_coerce_value_raw
        set c_coerce_value_type_name to text.lowercase(_as_text(_field(c_coerce_value_definition, "type", "text"), "text"))
        if c_coerce_value_type_name is "int" or c_coerce_value_type_name is "integer" then
            set c_coerce_value_value to nothing
            try
                set c_coerce_value_value to to_number(c_coerce_value_raw)
            catch c_coerce_value_problem
                set c_coerce_value_value to nothing
            end
            if c_coerce_value_value is nothing then
                _fail(_def_label(c_coerce_value_definition) + " expects an integer")
            end
            if not is_number(c_coerce_value_value) or c_coerce_value_value is not math.floor(c_coerce_value_value) then
                _fail(_def_label(c_coerce_value_definition) + " expects an integer")
            end
        else if c_coerce_value_type_name is "number" or c_coerce_value_type_name is "float" then
            set c_coerce_value_value to nothing
            try
                set c_coerce_value_value to to_number(c_coerce_value_raw)
            catch c_coerce_value_problem
                set c_coerce_value_value to nothing
            end
            if c_coerce_value_value is nothing then
                _fail(_def_label(c_coerce_value_definition) + " expects a number")
            end
        else if c_coerce_value_type_name is "boolean" or c_coerce_value_type_name is "bool" then
            set c_coerce_value_value to _to_boolean(c_coerce_value_raw)
        else if c_coerce_value_type_name is "text" or c_coerce_value_type_name is "string" then
            set c_coerce_value_value to to_text(c_coerce_value_raw)
        end

        set c_coerce_value_choices to _field(c_coerce_value_definition, "choices", nothing)
        if is_list(c_coerce_value_choices) then
            if not (c_coerce_value_value is in c_coerce_value_choices) then
                _fail("invalid value for " + _def_label(c_coerce_value_definition) + ": " + to_text(c_coerce_value_raw))
            end
        end
        give back c_coerce_value_value
    end

    to _apply_flag(c_apply_flag_entries, c_apply_flag_definition, c_apply_flag_value)
        set c_apply_flag_name to _as_text(_field(c_apply_flag_definition, "dest", _field(c_apply_flag_definition, "name", "")), "")
        set c_apply_flag_current to _entry_get(c_apply_flag_entries, c_apply_flag_name, nothing)
        set c_apply_flag_next to c_apply_flag_value
        if _is_yes(_field(c_apply_flag_definition, "multiple", no)) or _as_text(_field(c_apply_flag_definition, "action", ""), "") is "count" then
            if is_number(c_apply_flag_current) then
                set c_apply_flag_next to c_apply_flag_current + 1
            else
                set c_apply_flag_next to 1
            end
        end
        give back _entry_set(c_apply_flag_entries, c_apply_flag_name, c_apply_flag_next)
    end

    to _apply_option(c_apply_option_entries, c_apply_option_definition, c_apply_option_value)
        set c_apply_option_name to _as_text(_field(c_apply_option_definition, "dest", _field(c_apply_option_definition, "name", "")), "")
        set c_apply_option_current to _entry_get(c_apply_option_entries, c_apply_option_name, nothing)
        if _is_yes(_field(c_apply_option_definition, "multiple", no)) or _as_text(_field(c_apply_option_definition, "action", ""), "") is "append" then
            if is_list(c_apply_option_current) then
                give back _entry_set(c_apply_option_entries, c_apply_option_name, push(c_apply_option_current, c_apply_option_value))
            end
            give back _entry_set(c_apply_option_entries, c_apply_option_name, [c_apply_option_value])
        end
        give back _entry_set(c_apply_option_entries, c_apply_option_name, c_apply_option_value)
    end

    to _find_command(c_find_command_commands, c_find_command_token)
        if not is_list(c_find_command_commands) then
            give back nothing
        end
        for each c_find_command_command in c_find_command_commands
            if _as_text(_field(c_find_command_command, "name", ""), "") is c_find_command_token then
                give back c_find_command_command
            end
            set c_find_command_aliases to _field(c_find_command_command, "aliases", [])
            if is_list(c_find_command_aliases) then
                if c_find_command_token is in c_find_command_aliases then
                    give back c_find_command_command
                end
            end
        end
        give back nothing
    end

    to _positional_name(c_positional_name_definition, c_positional_name_fallback)
        if is_record(c_positional_name_definition) then
            set c_positional_name_raw to _field(c_positional_name_definition, "name", _field(c_positional_name_definition, "dest", c_positional_name_fallback))
            give back _normalize_name(_as_text(c_positional_name_raw, c_positional_name_fallback))
        end
        give back _normalize_name(_as_text(c_positional_name_definition, c_positional_name_fallback))
    end

    to _assign_positionals(c_assign_positionals_definitions, c_assign_positionals_values)
        set c_assign_positionals_names to []
        set c_assign_positionals_assigned to []
        set c_assign_positionals_index to 0
        set c_assign_positionals_total_defs to length(c_assign_positionals_definitions)
        for each c_assign_positionals_definition in c_assign_positionals_definitions
            set c_assign_positionals_name to _positional_name(c_assign_positionals_definition, "arg" + to_text(c_assign_positionals_index))
            set c_assign_positionals_names to push(c_assign_positionals_names, c_assign_positionals_name)
            set c_assign_positionals_required to yes
            set c_assign_positionals_multiple to no
            set c_assign_positionals_default_value to nothing
            if is_record(c_assign_positionals_definition) then
                set c_assign_positionals_required to _field(c_assign_positionals_definition, "required", yes)
                set c_assign_positionals_multiple to _field(c_assign_positionals_definition, "multiple", _field(c_assign_positionals_definition, "variadic", no))
                set c_assign_positionals_default_value to _field(c_assign_positionals_definition, "default", nothing)
            end
            if _is_yes(c_assign_positionals_multiple) and c_assign_positionals_index is c_assign_positionals_total_defs - 1 then
                set c_assign_positionals_collected to []
                set c_assign_positionals_cursor to c_assign_positionals_index
                while c_assign_positionals_cursor < length(c_assign_positionals_values)
                    set c_assign_positionals_collected to push(c_assign_positionals_collected, c_assign_positionals_values[c_assign_positionals_cursor])
                    set c_assign_positionals_cursor to c_assign_positionals_cursor + 1
                end
                if length(c_assign_positionals_collected) is 0 and _is_yes(c_assign_positionals_required) then
                    _fail("missing required argument: " + c_assign_positionals_name)
                end
                set c_assign_positionals_assigned to push(c_assign_positionals_assigned, c_assign_positionals_collected)
            else if c_assign_positionals_index < length(c_assign_positionals_values) then
                set c_assign_positionals_assigned to push(c_assign_positionals_assigned, c_assign_positionals_values[c_assign_positionals_index])
            else
                if _is_yes(c_assign_positionals_required) then
                    _fail("missing required argument: " + c_assign_positionals_name)
                end
                set c_assign_positionals_assigned to push(c_assign_positionals_assigned, c_assign_positionals_default_value)
            end
            set c_assign_positionals_index to c_assign_positionals_index + 1
        end
        give back collections.namedtuple(c_assign_positionals_names, c_assign_positionals_assigned)
    end

    to _pad_right(c_pad_right_value, c_pad_right_width)
        set c_pad_right_result to c_pad_right_value
        while length(c_pad_right_result) < c_pad_right_width
            set c_pad_right_result to c_pad_right_result + " "
        end
        give back c_pad_right_result
    end

    to _format_definition(c_format_definition_definition)
        if _is_yes(_field(c_format_definition_definition, "hidden", no)) then
            give back ""
        end
        set c_format_definition_left to "  "
        set c_format_definition_short_name to _as_text(_field(c_format_definition_definition, "short", nothing), "")
        set c_format_definition_long_name to _as_text(_field(c_format_definition_definition, "long", nothing), "")
        if c_format_definition_short_name is not "" and c_format_definition_long_name is not "" then
            set c_format_definition_left to c_format_definition_left + c_format_definition_short_name + ", " + c_format_definition_long_name
        else if c_format_definition_short_name is not "" then
            set c_format_definition_left to c_format_definition_left + c_format_definition_short_name
        else
            set c_format_definition_left to c_format_definition_left + c_format_definition_long_name
        end
        if _as_text(_field(c_format_definition_definition, "kind", ""), "") is OPTION_KIND then
            set c_format_definition_left to c_format_definition_left + " " + _def_metavar(c_format_definition_definition)
        end
        set c_format_definition_line to _pad_right(c_format_definition_left, 26)
        set c_format_definition_description to _as_text(_field(c_format_definition_definition, "description", ""), "")
        if c_format_definition_description is not "" then
            set c_format_definition_line to c_format_definition_line + c_format_definition_description
        end
        if _as_text(_field(c_format_definition_definition, "kind", ""), "") is OPTION_KIND then
            set c_format_definition_default_value to _field(c_format_definition_definition, "default", nothing)
            if c_format_definition_default_value is not nothing then
                if is_list(c_format_definition_default_value) then
                    if length(c_format_definition_default_value) > 0 then
                        set c_format_definition_line to c_format_definition_line + " (default: " + join(c_format_definition_default_value, ", ") + ")"
                    end
                else
                    set c_format_definition_line to c_format_definition_line + " (default: " + to_text(c_format_definition_default_value) + ")"
                end
            end
            if _is_yes(_field(c_format_definition_definition, "required", no)) then
                set c_format_definition_line to c_format_definition_line + " (required)"
            end
        end
        give back c_format_definition_line
    end

    to _format_command(c_format_command_command)
        set c_format_command_left to "  " + _as_text(_field(c_format_command_command, "name", ""), "")
        set c_format_command_aliases to _field(c_format_command_command, "aliases", [])
        if is_list(c_format_command_aliases) then
            if length(c_format_command_aliases) > 0 then
                set c_format_command_left to c_format_command_left + " (" + join(c_format_command_aliases, ", ") + ")"
            end
        end
        set c_format_command_line to _pad_right(c_format_command_left, 26)
        set c_format_command_description to _as_text(_field(c_format_command_command, "description", ""), "")
        if c_format_command_description is not "" then
            set c_format_command_line to c_format_command_line + c_format_command_description
        end
        give back c_format_command_line
    end

    to _positional_usage(c_positional_usage_definitions)
        set c_positional_usage_parts to []
        for each c_positional_usage_definition in c_positional_usage_definitions
            set c_positional_usage_name to _positional_name(c_positional_usage_definition, "arg")
            set c_positional_usage_multiple to no
            if is_record(c_positional_usage_definition) then
                set c_positional_usage_multiple to _field(c_positional_usage_definition, "multiple", _field(c_positional_usage_definition, "variadic", no))
            end
            if _is_yes(c_positional_usage_multiple) then
                set c_positional_usage_parts to push(c_positional_usage_parts, "<" + c_positional_usage_name + ">...")
            else
                set c_positional_usage_parts to push(c_positional_usage_parts, "<" + c_positional_usage_name + ">")
            end
        end
        give back join(c_positional_usage_parts, " ")
    end

    to add_flag(c_add_flag_spec, c_add_flag_first, c_add_flag_second, c_add_flag_third, c_add_flag_fourth)
        if not is_record(c_add_flag_spec) then
            _fail("add_flag expects a specification record")
        end
        set c_add_flag_definition to _build_definition(FLAG_KIND, c_add_flag_first, c_add_flag_second, c_add_flag_third, c_add_flag_fourth)
        set c_add_flag_flags to _as_list(_field(c_add_flag_spec, "flags", []))
        set c_add_flag_spec.flags to push(c_add_flag_flags, c_add_flag_definition)
        give back c_add_flag_spec
    end

    to add_option(c_add_option_spec, c_add_option_first, c_add_option_second, c_add_option_third, c_add_option_fourth)
        if not is_record(c_add_option_spec) then
            _fail("add_option expects a specification record")
        end
        set c_add_option_definition to _build_definition(OPTION_KIND, c_add_option_first, c_add_option_second, c_add_option_third, c_add_option_fourth)
        set c_add_option_options to _as_list(_field(c_add_option_spec, "options", []))
        set c_add_option_spec.options to push(c_add_option_options, c_add_option_definition)
        give back c_add_option_spec
    end

    to add_positional(c_add_positional_spec, c_add_positional_name, c_add_positional_description, c_add_positional_options)
        if not is_record(c_add_positional_spec) then
            _fail("add_positional expects a specification record")
        end
        set c_add_positional_pos_name to ""
        set c_add_positional_pos_description to ""
        set c_add_positional_pos_options to {}
        if is_record(c_add_positional_name) then
            set c_add_positional_pos_options to c_add_positional_name
            set c_add_positional_pos_name to _as_text(_field(c_add_positional_name, "name", _field(c_add_positional_name, "dest", "")), "")
            set c_add_positional_pos_description to _as_text(_field(c_add_positional_name, "description", _field(c_add_positional_name, "help", "")), "")
        else
            set c_add_positional_pos_name to _as_text(c_add_positional_name, "")
            if is_record(c_add_positional_description) then
                set c_add_positional_pos_options to c_add_positional_description
            else
                set c_add_positional_pos_description to _as_text(c_add_positional_description, "")
                if is_record(c_add_positional_options) then
                    set c_add_positional_pos_options to c_add_positional_options
                end
            end
        end
        if c_add_positional_pos_name is "" then
            _fail("a positional argument needs a name")
        end
        if c_add_positional_pos_description is "" then
            set c_add_positional_pos_description to _as_text(_field(c_add_positional_pos_options, "description", _field(c_add_positional_pos_options, "help", "")), "")
        end
        set c_add_positional_definition to {
            kind: POSITIONAL_KIND,
            name: _normalize_name(c_add_positional_pos_name),
            dest: _normalize_name(_as_text(_field(c_add_positional_pos_options, "dest", c_add_positional_pos_name), c_add_positional_pos_name)),
            description: c_add_positional_pos_description,
            help: c_add_positional_pos_description,
            required: _field(c_add_positional_pos_options, "required", yes),
            multiple: _field(c_add_positional_pos_options, "multiple", _field(c_add_positional_pos_options, "variadic", no)),
            default: _field(c_add_positional_pos_options, "default", nothing)
        }
        set c_add_positional_positionals to _as_list(_field(c_add_positional_spec, "positionals", []))
        set c_add_positional_spec.positionals to push(c_add_positional_positionals, c_add_positional_definition)
        give back c_add_positional_spec
    end

    to _command_from_record(c_command_from_record_spec, c_command_from_record_name, c_command_from_record_description, c_command_from_record_options)
        set c_command_from_record_command_name to ""
        set c_command_from_record_command_description to ""
        set c_command_from_record_command_options to {}
        if is_record(c_command_from_record_name) then
            set c_command_from_record_command_options to c_command_from_record_name
            set c_command_from_record_command_name to _as_text(_field(c_command_from_record_name, "name", _field(c_command_from_record_name, "command", "")), "")
            set c_command_from_record_command_description to _as_text(_field(c_command_from_record_name, "description", _field(c_command_from_record_name, "help", "")), "")
        else
            set c_command_from_record_command_name to _as_text(c_command_from_record_name, "")
            if is_record(c_command_from_record_description) then
                set c_command_from_record_command_options to c_command_from_record_description
            else
                set c_command_from_record_command_description to _as_text(c_command_from_record_description, "")
                if is_record(c_command_from_record_options) then
                    set c_command_from_record_command_options to c_command_from_record_options
                end
            end
        end
        if c_command_from_record_command_name is "" then
            _fail("a command needs a name")
        end
        if c_command_from_record_command_description is "" then
            set c_command_from_record_command_description to _as_text(_field(c_command_from_record_command_options, "description", _field(c_command_from_record_command_options, "help", "")), "")
        end
        set c_command_from_record_parent_program to _as_text(_field(c_command_from_record_spec, "program", ""), "")
        set c_command_from_record_command to {
            kind: COMMAND_KIND,
            name: c_command_from_record_command_name,
            program: (c_command_from_record_parent_program + " " + c_command_from_record_command_name),
            description: c_command_from_record_command_description,
            aliases: _as_list(_field(c_command_from_record_command_options, "aliases", [])),
            flags: [],
            options: [],
            commands: [],
            positionals: [],
            nested: _as_list(_field(c_command_from_record_command_options, "commands", [])),
            allow_unknown: _field(c_command_from_record_command_options, "allow_unknown", _field(c_command_from_record_spec, "allow_unknown", no)),
            last_command: nothing
        }
        if _has_field(c_command_from_record_command_options, "flags") then
            for each c_command_from_record_item in _as_list(_field(c_command_from_record_command_options, "flags", []))
                set c_command_from_record_command to add_flag(c_command_from_record_command, c_command_from_record_item)
            end
        end
        if _has_field(c_command_from_record_command_options, "options") then
            for each c_command_from_record_item in _as_list(_field(c_command_from_record_command_options, "options", []))
                set c_command_from_record_command to add_option(c_command_from_record_command, c_command_from_record_item)
            end
        end
        if _has_field(c_command_from_record_command_options, "positionals") then
            for each c_command_from_record_item in _as_list(_field(c_command_from_record_command_options, "positionals", []))
                set c_command_from_record_command to add_positional(c_command_from_record_command, c_command_from_record_item)
            end
        end
        give back c_command_from_record_command
    end

    to _make_grandchild_command(c_make_grandchild_command_parent, c_make_grandchild_command_item)
        give back _command_from_record(c_make_grandchild_command_parent, c_make_grandchild_command_item)
    end

    to _make_child_command(c_make_child_command_parent, c_make_child_command_item)
        set c_make_child_command_child to _command_from_record(c_make_child_command_parent, c_make_child_command_item)
        for each c_make_child_command_nested_item in c_make_child_command_child.nested
            set c_make_child_command_grandchild to _make_grandchild_command(c_make_child_command_child, c_make_child_command_nested_item)
            set c_make_child_command_child.commands to push(c_make_child_command_child.commands, c_make_child_command_grandchild)
            set c_make_child_command_child.last_command to c_make_child_command_grandchild
        end
        give back c_make_child_command_child
    end

    to _make_command(c_make_command_spec, c_make_command_name, c_make_command_description, c_make_command_options)
        set c_make_command_command to _command_from_record(c_make_command_spec, c_make_command_name, c_make_command_description, c_make_command_options)
        for each c_make_command_nested_item in c_make_command_command.nested
            set c_make_command_child to _make_child_command(c_make_command_command, c_make_command_nested_item)
            set c_make_command_command.commands to push(c_make_command_command.commands, c_make_command_child)
            set c_make_command_command.last_command to c_make_command_child
        end
        give back c_make_command_command
    end

    to add_command(c_add_command_spec, c_add_command_name, c_add_command_description, c_add_command_options)
        if not is_record(c_add_command_spec) then
            _fail("add_command expects a specification record")
        end
        set c_add_command_command to _make_command(c_add_command_spec, c_add_command_name, c_add_command_description, c_add_command_options)
        set c_add_command_commands to _as_list(_field(c_add_command_spec, "commands", []))
        set c_add_command_spec.commands to push(c_add_command_commands, c_add_command_command)
        set c_add_command_spec.last_command to c_add_command_command
        give back c_add_command_spec
    end

    to _copy_field(c_copy_field_record, c_copy_field_key, c_copy_field_value)
        set c_copy_field_result to c_copy_field_record
        if c_copy_field_key is "name" then
            set c_copy_field_result.name to c_copy_field_value
        else if c_copy_field_key is "command" then
            set c_copy_field_result.command to c_copy_field_value
        else if c_copy_field_key is "description" then
            set c_copy_field_result.description to c_copy_field_value
        else if c_copy_field_key is "help" then
            set c_copy_field_result.help to c_copy_field_value
        else if c_copy_field_key is "aliases" then
            set c_copy_field_result.aliases to c_copy_field_value
        else if c_copy_field_key is "flags" then
            set c_copy_field_result.flags to c_copy_field_value
        else if c_copy_field_key is "options" then
            set c_copy_field_result.options to c_copy_field_value
        else if c_copy_field_key is "commands" then
            set c_copy_field_result.commands to c_copy_field_value
        else if c_copy_field_key is "positionals" then
            set c_copy_field_result.positionals to c_copy_field_value
        else if c_copy_field_key is "allow_unknown" then
            set c_copy_field_result.allow_unknown to c_copy_field_value
        end
        give back c_copy_field_result
    end

    to _install_commands(c_install_commands_spec, c_install_commands_commands)
        set c_install_commands_result to c_install_commands_spec
        if is_list(c_install_commands_commands) then
            for each c_install_commands_item in c_install_commands_commands
                if is_record(c_install_commands_item) then
                    set c_install_commands_result to add_command(c_install_commands_result, c_install_commands_item)
                else
                    set c_install_commands_result to add_command(c_install_commands_result, _as_text(c_install_commands_item, ""))
                end
            end
        else if is_record(c_install_commands_commands) then
            if _has_field(c_install_commands_commands, "name") then
                set c_install_commands_result to add_command(c_install_commands_result, c_install_commands_commands)
            else
                for each c_install_commands_key in keys(c_install_commands_commands)
                    set c_install_commands_value to collections.field(c_install_commands_commands, c_install_commands_key)
                    if is_record(c_install_commands_value) then
                        set c_install_commands_copied to {}
                        for each c_install_commands_value_key in keys(c_install_commands_value)
                            set c_install_commands_copied to _copy_field(c_install_commands_copied, c_install_commands_value_key, collections.field(c_install_commands_value, c_install_commands_value_key))
                        end
                        set c_install_commands_copied.name to c_install_commands_key
                        set c_install_commands_result to add_command(c_install_commands_result, c_install_commands_copied)
                    else
                        set c_install_commands_result to add_command(c_install_commands_result, c_install_commands_key, _as_text(c_install_commands_value, ""))
                    end
                end
            end
        end
        give back c_install_commands_result
    end

    to new_spec(c_new_spec_program, c_new_spec_description, c_new_spec_options)
        set c_new_spec_spec_program to ""
        set c_new_spec_spec_description to ""
        set c_new_spec_spec_options to {}

        if is_record(c_new_spec_program) then
            set c_new_spec_spec_options to c_new_spec_program
            set c_new_spec_spec_program to _as_text(_field(c_new_spec_program, "program", _field(c_new_spec_program, "name", "")), "")
            set c_new_spec_spec_description to _as_text(_field(c_new_spec_program, "description", _field(c_new_spec_program, "about", "")), "")
        else
            set c_new_spec_spec_program to _as_text(c_new_spec_program, "")
            if is_record(c_new_spec_description) then
                set c_new_spec_spec_options to c_new_spec_description
            else
                set c_new_spec_spec_description to _as_text(c_new_spec_description, "")
                if is_record(c_new_spec_options) then
                    set c_new_spec_spec_options to c_new_spec_options
                end
            end
        end

        if c_new_spec_spec_program is "" then
            set c_new_spec_spec_program to _as_text(_field(c_new_spec_spec_options, "program", _field(c_new_spec_spec_options, "name", "")), "")
        end
        if c_new_spec_spec_description is "" then
            set c_new_spec_spec_description to _as_text(_field(c_new_spec_spec_options, "description", _field(c_new_spec_spec_options, "about", "")), "")
        end

        set c_new_spec_spec to {
            kind: "spec",
            program: c_new_spec_spec_program,
            name: c_new_spec_spec_program,
            description: c_new_spec_spec_description,
            usage: _field(c_new_spec_spec_options, "usage", nothing),
            epilog: _field(c_new_spec_spec_options, "epilog", nothing),
            version: _field(c_new_spec_spec_options, "version", nothing),
            flags: [],
            options: [],
            commands: [],
            positionals: [],
            allow_unknown: _field(c_new_spec_spec_options, "allow_unknown", no),
            last_command: nothing
        }

        if _has_field(c_new_spec_spec_options, "flags") then
            for each c_new_spec_item in _as_list(_field(c_new_spec_spec_options, "flags", []))
                set c_new_spec_spec to add_flag(c_new_spec_spec, c_new_spec_item)
            end
        end
        if _has_field(c_new_spec_spec_options, "options") then
            for each c_new_spec_item in _as_list(_field(c_new_spec_spec_options, "options", []))
                set c_new_spec_spec to add_option(c_new_spec_spec, c_new_spec_item)
            end
        end
        if _has_field(c_new_spec_spec_options, "positionals") then
            for each c_new_spec_item in _as_list(_field(c_new_spec_spec_options, "positionals", []))
                set c_new_spec_spec to add_positional(c_new_spec_spec, c_new_spec_item)
            end
        end
        if _has_field(c_new_spec_spec_options, "commands") then
            set c_new_spec_spec to _install_commands(c_new_spec_spec, _field(c_new_spec_spec_options, "commands", []))
        end
        give back c_new_spec_spec
    end

    to parse_args(c_parse_args_spec, c_parse_args_argv)
        if not is_record(c_parse_args_spec) then
            _fail("parse_args expects a specification record")
        end
        set c_parse_args_args to []
        if c_parse_args_argv is nothing then
            set c_parse_args_args to []
        else if is_list(c_parse_args_argv) then
            set c_parse_args_args to c_parse_args_argv
        else
            _fail("parse_args expects a list of arguments")
        end

        set c_parse_args_active_flags to _as_list(_field(c_parse_args_spec, "flags", []))
        set c_parse_args_active_options to _as_list(_field(c_parse_args_spec, "options", []))
        set c_parse_args_active_positionals to _as_list(_field(c_parse_args_spec, "positionals", []))
        set c_parse_args_flag_entries to _entries_for(c_parse_args_active_flags)
        set c_parse_args_option_entries to _entries_for(c_parse_args_active_options)
        set c_parse_args_positionals to []
        set c_parse_args_command_path to []
        set c_parse_args_current_command to nothing
        set c_parse_args_end_options to no
        set c_parse_args_index to 0

        while c_parse_args_index < length(c_parse_args_args)
            set c_parse_args_token to _as_text(c_parse_args_args[c_parse_args_index], "")
            set c_parse_args_handled to no

            if c_parse_args_end_options is no and c_parse_args_token is "--" then
                set c_parse_args_end_options to yes
                set c_parse_args_index to c_parse_args_index + 1
                set c_parse_args_handled to yes
            end

            if c_parse_args_handled is no and c_parse_args_end_options is no and starts_with(c_parse_args_token, "--") and length(c_parse_args_token) > 2 then
                set c_parse_args_handled to yes
                set c_parse_args_equals_at to text.index_of(c_parse_args_token, "=")
                set c_parse_args_name_token to c_parse_args_token
                set c_parse_args_inline_value to nothing
                if c_parse_args_equals_at is not nothing then
                    set c_parse_args_name_token to text.slice(c_parse_args_token, 0, c_parse_args_equals_at)
                    set c_parse_args_inline_value to text.slice(c_parse_args_token, c_parse_args_equals_at + 1, length(c_parse_args_token) - c_parse_args_equals_at - 1)
                end
                set c_parse_args_option_def to _find_def(c_parse_args_active_options, c_parse_args_name_token)
                if c_parse_args_option_def is not nothing then
                    if c_parse_args_inline_value is nothing then
                        if c_parse_args_index + 1 >= length(c_parse_args_args) then
                            _fail("option " + c_parse_args_name_token + " requires a value")
                        end
                        set c_parse_args_raw_value to _as_text(c_parse_args_args[c_parse_args_index + 1], "")
                        set c_parse_args_index to c_parse_args_index + 1
                    else
                        set c_parse_args_raw_value to c_parse_args_inline_value
                    end
                    set c_parse_args_option_entries to _apply_option(c_parse_args_option_entries, c_parse_args_option_def, _coerce_value(c_parse_args_option_def, c_parse_args_raw_value))
                    set c_parse_args_index to c_parse_args_index + 1
                else
                    set c_parse_args_flag_def to _find_def(c_parse_args_active_flags, c_parse_args_name_token)
                    if c_parse_args_flag_def is not nothing then
                        if c_parse_args_inline_value is not nothing then
                            _fail("flag " + c_parse_args_name_token + " does not take a value")
                        end
                        set c_parse_args_flag_entries to _apply_flag(c_parse_args_flag_entries, c_parse_args_flag_def, yes)
                        set c_parse_args_index to c_parse_args_index + 1
                    else if starts_with(c_parse_args_name_token, "--no-") then
                        set c_parse_args_positive_token to "--" + text.slice(c_parse_args_name_token, 5, length(c_parse_args_name_token) - 5)
                        set c_parse_args_positive_def to _find_def(c_parse_args_active_flags, c_parse_args_positive_token)
                        if c_parse_args_positive_def is not nothing then
                            if c_parse_args_inline_value is not nothing then
                                _fail("flag " + c_parse_args_name_token + " does not take a value")
                            end
                            set c_parse_args_flag_entries to _apply_flag(c_parse_args_flag_entries, c_parse_args_positive_def, no)
                            set c_parse_args_index to c_parse_args_index + 1
                        else if _is_yes(_field(c_parse_args_spec, "allow_unknown", no)) then
                            set c_parse_args_positionals to push(c_parse_args_positionals, c_parse_args_token)
                            set c_parse_args_index to c_parse_args_index + 1
                        else
                            _fail("unknown option: " + c_parse_args_name_token)
                        end
                    else if _is_yes(_field(c_parse_args_spec, "allow_unknown", no)) then
                        set c_parse_args_positionals to push(c_parse_args_positionals, c_parse_args_token)
                        set c_parse_args_index to c_parse_args_index + 1
                    else
                        _fail("unknown option: " + c_parse_args_name_token)
                    end
                end
            end

            if c_parse_args_handled is no and c_parse_args_end_options is no and starts_with(c_parse_args_token, "-") and length(c_parse_args_token) > 1 then
                set c_parse_args_handled to yes
                set c_parse_args_cluster to text.slice(c_parse_args_token, 1, length(c_parse_args_token) - 1)
                set c_parse_args_pos to 0
                set c_parse_args_cluster_done to no
                while c_parse_args_pos < length(c_parse_args_cluster) and c_parse_args_cluster_done is no
                    set c_parse_args_short_token to "-" + text.slice(c_parse_args_cluster, c_parse_args_pos, 1)
                    set c_parse_args_option_def to _find_def(c_parse_args_active_options, c_parse_args_short_token)
                    if c_parse_args_option_def is not nothing then
                        if c_parse_args_pos + 1 < length(c_parse_args_cluster) then
                            set c_parse_args_raw_value to text.slice(c_parse_args_cluster, c_parse_args_pos + 1, length(c_parse_args_cluster) - c_parse_args_pos - 1)
                            if starts_with(c_parse_args_raw_value, "=") then
                                set c_parse_args_raw_value to text.slice(c_parse_args_raw_value, 1, length(c_parse_args_raw_value) - 1)
                            end
                            set c_parse_args_option_entries to _apply_option(c_parse_args_option_entries, c_parse_args_option_def, _coerce_value(c_parse_args_option_def, c_parse_args_raw_value))
                            set c_parse_args_cluster_done to yes
                        else
                            if c_parse_args_index + 1 >= length(c_parse_args_args) then
                                _fail("option " + c_parse_args_short_token + " requires a value")
                            end
                            set c_parse_args_raw_value to _as_text(c_parse_args_args[c_parse_args_index + 1], "")
                            set c_parse_args_option_entries to _apply_option(c_parse_args_option_entries, c_parse_args_option_def, _coerce_value(c_parse_args_option_def, c_parse_args_raw_value))
                            set c_parse_args_index to c_parse_args_index + 1
                            set c_parse_args_cluster_done to yes
                        end
                    else
                        set c_parse_args_flag_def to _find_def(c_parse_args_active_flags, c_parse_args_short_token)
                        if c_parse_args_flag_def is not nothing then
                            set c_parse_args_flag_entries to _apply_flag(c_parse_args_flag_entries, c_parse_args_flag_def, yes)
                            set c_parse_args_pos to c_parse_args_pos + 1
                        else if c_parse_args_pos is 0 and _looks_number(c_parse_args_token) then
                            set c_parse_args_positionals to push(c_parse_args_positionals, c_parse_args_token)
                            set c_parse_args_cluster_done to yes
                        else if _is_yes(_field(c_parse_args_spec, "allow_unknown", no)) then
                            set c_parse_args_positionals to push(c_parse_args_positionals, c_parse_args_token)
                            set c_parse_args_cluster_done to yes
                        else
                            _fail("unknown option: " + c_parse_args_short_token)
                        end
                    end
                end
                set c_parse_args_index to c_parse_args_index + 1
            end

            if c_parse_args_handled is no then
                set c_parse_args_handled to yes
                if c_parse_args_end_options is yes then
                    set c_parse_args_positionals to push(c_parse_args_positionals, c_parse_args_token)
                else if c_parse_args_current_command is nothing then
                    set c_parse_args_found_command to _find_command(_as_list(_field(c_parse_args_spec, "commands", [])), c_parse_args_token)
                    if c_parse_args_found_command is not nothing then
                        set c_parse_args_current_command to c_parse_args_found_command
                        set c_parse_args_command_path to push(c_parse_args_command_path, _as_text(_field(c_parse_args_found_command, "name", ""), ""))
                        set c_parse_args_active_flags to _merge_definitions(c_parse_args_active_flags, _as_list(_field(c_parse_args_found_command, "flags", [])))
                        set c_parse_args_active_options to _merge_definitions(c_parse_args_active_options, _as_list(_field(c_parse_args_found_command, "options", [])))
                        set c_parse_args_active_positionals to _merge_definitions(c_parse_args_active_positionals, _as_list(_field(c_parse_args_found_command, "positionals", [])))
                        set c_parse_args_flag_entries to _add_default_entries(c_parse_args_flag_entries, _as_list(_field(c_parse_args_found_command, "flags", [])))
                        set c_parse_args_option_entries to _add_default_entries(c_parse_args_option_entries, _as_list(_field(c_parse_args_found_command, "options", [])))
                    else
                        set c_parse_args_positionals to push(c_parse_args_positionals, c_parse_args_token)
                    end
                else
                    set c_parse_args_nested_command to _find_command(_as_list(_field(c_parse_args_current_command, "commands", [])), c_parse_args_token)
                    if c_parse_args_nested_command is not nothing then
                        set c_parse_args_current_command to c_parse_args_nested_command
                        set c_parse_args_command_path to push(c_parse_args_command_path, _as_text(_field(c_parse_args_nested_command, "name", ""), ""))
                        set c_parse_args_active_flags to _merge_definitions(c_parse_args_active_flags, _as_list(_field(c_parse_args_nested_command, "flags", [])))
                        set c_parse_args_active_options to _merge_definitions(c_parse_args_active_options, _as_list(_field(c_parse_args_nested_command, "options", [])))
                        set c_parse_args_active_positionals to _merge_definitions(c_parse_args_active_positionals, _as_list(_field(c_parse_args_nested_command, "positionals", [])))
                        set c_parse_args_flag_entries to _add_default_entries(c_parse_args_flag_entries, _as_list(_field(c_parse_args_nested_command, "flags", [])))
                        set c_parse_args_option_entries to _add_default_entries(c_parse_args_option_entries, _as_list(_field(c_parse_args_nested_command, "options", [])))
                    else
                        set c_parse_args_positionals to push(c_parse_args_positionals, c_parse_args_token)
                    end
                end
                set c_parse_args_index to c_parse_args_index + 1
            end
        end

        for each c_parse_args_definition in c_parse_args_active_options
            if _is_yes(_field(c_parse_args_definition, "required", no)) then
                set c_parse_args_name to _as_text(_field(c_parse_args_definition, "dest", _field(c_parse_args_definition, "name", "")), "")
                set c_parse_args_value to _entry_get(c_parse_args_option_entries, c_parse_args_name, nothing)
                if c_parse_args_value is nothing then
                    _fail("missing required option: " + _def_label(c_parse_args_definition))
                end
                if is_list(c_parse_args_value) and length(c_parse_args_value) is 0 then
                    _fail("missing required option: " + _def_label(c_parse_args_definition))
                end
            end
        end

        for each c_parse_args_definition in c_parse_args_active_flags
            if _is_yes(_field(c_parse_args_definition, "required", no)) then
                set c_parse_args_name to _as_text(_field(c_parse_args_definition, "dest", _field(c_parse_args_definition, "name", "")), "")
                set c_parse_args_value to _entry_get(c_parse_args_flag_entries, c_parse_args_name, no)
                if _is_yes(c_parse_args_value) is no then
                    _fail("missing required flag: " + _def_label(c_parse_args_definition))
                end
            end
        end

        set c_parse_args_named_positionals to _assign_positionals(c_parse_args_active_positionals, c_parse_args_positionals)
        set c_parse_args_result_flags to _entries_namedtuple(c_parse_args_flag_entries)
        set c_parse_args_result_options to _entries_namedtuple(c_parse_args_option_entries)
        set c_parse_args_result_values to _entries_namedtuple(_merge_entries(c_parse_args_flag_entries, c_parse_args_option_entries))
        set c_parse_args_command_name to nothing
        if length(c_parse_args_command_path) > 0 then
            set c_parse_args_command_name to c_parse_args_command_path[length(c_parse_args_command_path) - 1]
        end

        give back {
            program: _as_text(_field(c_parse_args_spec, "program", ""), ""),
            command: c_parse_args_command_name,
            subcommand: c_parse_args_command_name,
            command_path: c_parse_args_command_path,
            flags: c_parse_args_result_flags,
            options: c_parse_args_result_options,
            values: c_parse_args_result_values,
            positionals: c_parse_args_positionals,
            args: c_parse_args_positionals,
            rest: c_parse_args_positionals,
            command_args: c_parse_args_positionals,
            positional_values: c_parse_args_named_positionals,
            command_spec: c_parse_args_current_command
        }
    end

    to format_help(c_format_help_spec)
        if not is_record(c_format_help_spec) then
            _fail("format_help expects a specification record")
        end
        set c_format_help_program to _as_text(_field(c_format_help_spec, "program", _field(c_format_help_spec, "name", "")), "")
        if c_format_help_program is "" then
            set c_format_help_program to "program"
        end
        set c_format_help_lines to []
        set c_format_help_usage to _field(c_format_help_spec, "usage", nothing)
        if is_text(c_format_help_usage) and c_format_help_usage is not "" then
            set c_format_help_lines to push(c_format_help_lines, "Usage: " + c_format_help_usage)
        else
            set c_format_help_usage_parts to [c_format_help_program, "[options]"]
            set c_format_help_commands to _as_list(_field(c_format_help_spec, "commands", []))
            if length(c_format_help_commands) > 0 then
                set c_format_help_usage_parts to push(c_format_help_usage_parts, "<command>")
            end
            set c_format_help_positional_text to _positional_usage(_as_list(_field(c_format_help_spec, "positionals", [])))
            if c_format_help_positional_text is not "" then
                set c_format_help_usage_parts to push(c_format_help_usage_parts, c_format_help_positional_text)
            end
            set c_format_help_lines to push(c_format_help_lines, "Usage: " + join(c_format_help_usage_parts, " "))
        end

        set c_format_help_description to _as_text(_field(c_format_help_spec, "description", ""), "")
        if c_format_help_description is not "" then
            set c_format_help_lines to push(c_format_help_lines, "")
            set c_format_help_lines to push(c_format_help_lines, c_format_help_description)
        end

        set c_format_help_flags to _as_list(_field(c_format_help_spec, "flags", []))
        set c_format_help_visible_flags to []
        for each c_format_help_definition in c_format_help_flags
            set c_format_help_formatted to _format_definition(c_format_help_definition)
            if c_format_help_formatted is not "" then
                set c_format_help_visible_flags to push(c_format_help_visible_flags, c_format_help_formatted)
            end
        end
        if length(c_format_help_visible_flags) > 0 then
            set c_format_help_lines to push(c_format_help_lines, "")
            set c_format_help_lines to push(c_format_help_lines, "Flags:")
            for each c_format_help_line in c_format_help_visible_flags
                set c_format_help_lines to push(c_format_help_lines, c_format_help_line)
            end
        end

        set c_format_help_options to _as_list(_field(c_format_help_spec, "options", []))
        set c_format_help_visible_options to []
        for each c_format_help_definition in c_format_help_options
            set c_format_help_formatted to _format_definition(c_format_help_definition)
            if c_format_help_formatted is not "" then
                set c_format_help_visible_options to push(c_format_help_visible_options, c_format_help_formatted)
            end
        end
        if length(c_format_help_visible_options) > 0 then
            set c_format_help_lines to push(c_format_help_lines, "")
            set c_format_help_lines to push(c_format_help_lines, "Options:")
            for each c_format_help_line in c_format_help_visible_options
                set c_format_help_lines to push(c_format_help_lines, c_format_help_line)
            end
        end

        set c_format_help_commands to _as_list(_field(c_format_help_spec, "commands", []))
        set c_format_help_visible_commands to []
        for each c_format_help_command in c_format_help_commands
            set c_format_help_visible_commands to push(c_format_help_visible_commands, _format_command(c_format_help_command))
        end
        if length(c_format_help_visible_commands) > 0 then
            set c_format_help_lines to push(c_format_help_lines, "")
            set c_format_help_lines to push(c_format_help_lines, "Commands:")
            for each c_format_help_line in c_format_help_visible_commands
                set c_format_help_lines to push(c_format_help_lines, c_format_help_line)
            end
        end

        set c_format_help_epilog to _field(c_format_help_spec, "epilog", nothing)
        if c_format_help_epilog is not nothing then
            set c_format_help_epilog_text to _as_text(c_format_help_epilog, "")
            if c_format_help_epilog_text is not "" then
                set c_format_help_lines to push(c_format_help_lines, "")
                set c_format_help_lines to push(c_format_help_lines, c_format_help_epilog_text)
            end
        end
        give back join(c_format_help_lines, "\n")
    end

    export new_spec, add_flag, add_option, add_positional, add_command, parse_args, format_help
end
