module DataJsonValidator
    constant DEFAULT_TYPE to "any"

    to _option(opt_options, opt_key, opt_fallback)
        if is_record(opt_options) then
            if opt_key is in keys(opt_options) then
                give back collections.field(opt_options, opt_key)
            end
        end
        give back opt_fallback
    end

    to _normalise_kind(nk_kind)
        if is_list(nk_kind) then
            set nk_kinds to []
            for each nk_item in nk_kind
                set nk_kinds to push(nk_kinds, _normalise_kind(nk_item))
            end
            give back nk_kinds
        end
        if nk_kind is nothing then
            give back DEFAULT_TYPE
        end
        set nk_name to lowercase(to_text(nk_kind))
        if nk_name is "string" then
            give back "text"
        end
        if nk_name is "str" then
            give back "text"
        end
        if nk_name is "int" then
            give back "integer"
        end
        if nk_name is "float" then
            give back "number"
        end
        if nk_name is "double" then
            give back "number"
        end
        if nk_name is "bool" then
            give back "boolean"
        end
        if nk_name is "boolean" then
            give back "boolean"
        end
        if nk_name is "array" then
            give back "list"
        end
        if nk_name is "object" then
            give back "record"
        end
        if nk_name is "dict" then
            give back "record"
        end
        if nk_name is "map" then
            give back "record"
        end
        if nk_name is "null" then
            give back "nothing"
        end
        if nk_name is "none" then
            give back "nothing"
        end
        if nk_name is "value" then
            give back DEFAULT_TYPE
        end
        if nk_name is "anything" then
            give back DEFAULT_TYPE
        end
        give back nk_name
    end

    to _type_matches_single(tms_value, tms_kind)
        set tms_expected to _normalise_kind(tms_kind)
        if tms_expected is DEFAULT_TYPE then
            give back yes
        end
        if tms_expected is "number" then
            give back is_number(tms_value)
        end
        if tms_expected is "integer" then
            if is_number(tms_value) then
                if tms_value is floor(tms_value) then
                    give back yes
                end
            end
            give back no
        end
        if tms_expected is "text" then
            give back is_text(tms_value)
        end
        if tms_expected is "boolean" then
            give back type_of(tms_value) is "yes/no"
        end
        if tms_expected is "list" then
            give back is_list(tms_value)
        end
        if tms_expected is "record" then
            give back is_record(tms_value)
        end
        if tms_expected is "nothing" then
            give back tms_value is nothing
        end
        give back type_of(tms_value) is tms_expected
    end

    to _type_matches(tm_value, tm_kind)
        set tm_expected to _normalise_kind(tm_kind)
        if is_list(tm_expected) then
            for each tm_item in tm_expected
                if _type_matches_single(tm_value, tm_item) then
                    give back yes
                end
            end
            give back no
        end
        give back _type_matches_single(tm_value, tm_expected)
    end

    to _rule_name(rn_rule)
        if is_text(rn_rule) then
            give back rn_rule
        end
        if is_record(rn_rule) then
            if "name" is in keys(rn_rule) then
                give back to_text(collections.field(rn_rule, "name"))
            end
            if "field" is in keys(rn_rule) then
                give back to_text(collections.field(rn_rule, "field"))
            end
        end
        give back ""
    end

    to _rule_type(rt_rule)
        if is_record(rt_rule) then
            give back _option(rt_rule, "type", _option(rt_rule, "kind", DEFAULT_TYPE))
        end
        give back DEFAULT_TYPE
    end

    to _rule_required(rr_rule)
        set rr_required to _option(rr_rule, "required", yes)
        if rr_required is no then
            give back no
        end
        if is_text(rr_required) then
            set rr_word to lowercase(rr_required)
            if rr_word is "no" then
                give back no
            end
            if rr_word is "false" then
                give back no
            end
            if rr_word is "optional" then
                give back no
            end
        end
        give back yes
    end

    to _rule_nullable(rnull_rule)
        set rnull_nullable to _option(rnull_rule, "nullable", _option(rnull_rule, "allow_nothing", no))
        if rnull_nullable is yes then
            give back yes
        end
        if is_text(rnull_nullable) then
            set rnull_word to lowercase(rnull_nullable)
            if rnull_word is "yes" then
                give back yes
            end
            if rnull_word is "true" then
                give back yes
            end
        end
        give back no
    end

    to _rule_minimum(rmin_rule)
        give back _option(rmin_rule, "min", _option(rmin_rule, "minimum", _option(rmin_rule, "gte", _option(rmin_rule, "low", nothing))))
    end

    to _rule_maximum(rmax_rule)
        give back _option(rmax_rule, "max", _option(rmax_rule, "maximum", _option(rmax_rule, "lte", _option(rmax_rule, "high", nothing))))
    end

    to _rule_min_length(rml_rule)
        give back _option(rml_rule, "min_length", _option(rml_rule, "min_len", _option(rml_rule, "length_min", nothing)))
    end

    to _rule_max_length(rmxl_rule)
        give back _option(rmxl_rule, "max_length", _option(rmxl_rule, "max_len", _option(rmxl_rule, "length_max", nothing)))
    end

    to _rule_choices(rc_rule)
        give back _option(rc_rule, "choices", _option(rc_rule, "allowed", _option(rc_rule, "one_of", _option(rc_rule, "enum", nothing))))
    end

    to _measure(measure_value)
        if is_text(measure_value) then
            give back length(measure_value)
        end
        if is_list(measure_value) then
            give back length(measure_value)
        end
        if is_record(measure_value) then
            give back length(keys(measure_value))
        end
        give back nothing
    end

    to _within(wr_value, wr_minimum, wr_maximum)
        if not is_number(wr_value) then
            give back no
        end
        if wr_minimum is not nothing then
            if not is_number(wr_minimum) then
                give back no
            end
            if wr_value < wr_minimum then
                give back no
            end
        end
        if wr_maximum is not nothing then
            if not is_number(wr_maximum) then
                give back no
            end
            if wr_value > wr_maximum then
                give back no
            end
        end
        give back yes
    end

    to _error(err_field, err_code, err_message)
        give back {field: err_field, code: err_code, message: err_message}
    end

    to _range_message(rmg_name, rmg_minimum, rmg_maximum)
        if rmg_minimum is not nothing and rmg_maximum is not nothing then
            give back "{rmg_name} must be between {rmg_minimum} and {rmg_maximum}"
        end
        if rmg_minimum is not nothing then
            give back "{rmg_name} must be at least {rmg_minimum}"
        end
        give back "{rmg_name} must be at most {rmg_maximum}"
    end

    to _length_message(lmg_name, lmg_minimum, lmg_maximum, lmg_actual)
        if lmg_minimum is not nothing and lmg_maximum is not nothing then
            give back "{lmg_name} must have a length between {lmg_minimum} and {lmg_maximum}, not {lmg_actual}"
        end
        if lmg_minimum is not nothing then
            give back "{lmg_name} must have a length of at least {lmg_minimum}, not {lmg_actual}"
        end
        give back "{lmg_name} must have a length of at most {lmg_maximum}, not {lmg_actual}"
    end

    to _check_rule_value(crv_name, crv_value, crv_rule, crv_errors)
        set crv_expected to _rule_type(crv_rule)
        if not _type_matches(crv_value, crv_expected) then
            set crv_errors to push(crv_errors, _error(crv_name, "type", "{crv_name} must be {crv_expected}, not {type_of(crv_value)}"))
            give back crv_errors
        end

        set crv_choices to _rule_choices(crv_rule)
        if crv_choices is not nothing then
            if is_list(crv_choices) then
                if not (crv_value is in crv_choices) then
                    set crv_errors to push(crv_errors, _error(crv_name, "choice", "{crv_name} must be one of {crv_choices}"))
                end
            end
        end

        if is_number(crv_value) then
            set crv_minimum to _rule_minimum(crv_rule)
            set crv_maximum to _rule_maximum(crv_rule)
            if not _within(crv_value, crv_minimum, crv_maximum) then
                set crv_errors to push(crv_errors, _error(crv_name, "range", _range_message(crv_name, crv_minimum, crv_maximum)))
            end
        end

        set crv_measured to _measure(crv_value)
        if crv_measured is not nothing then
            set crv_min_length to _rule_min_length(crv_rule)
            set crv_max_length to _rule_max_length(crv_rule)
            if crv_min_length is not nothing and is_number(crv_min_length) then
                if crv_measured < crv_min_length then
                    set crv_errors to push(crv_errors, _error(crv_name, "length", _length_message(crv_name, crv_min_length, crv_max_length, crv_measured)))
                end
            end
            if crv_max_length is not nothing and is_number(crv_max_length) then
                if crv_measured > crv_max_length then
                    set crv_errors to push(crv_errors, _error(crv_name, "length", _length_message(crv_name, crv_min_length, crv_max_length, crv_measured)))
                end
            end
        end

        if is_text(crv_value) then
            set crv_pattern to _option(crv_rule, "pattern", nothing)
            if is_text(crv_pattern) then
                set crv_matched to no
                try
                    set crv_matched to regex.is_match(crv_value, crv_pattern)
                catch crv_problem
                    set crv_matched to no
                end
                if crv_matched is no then
                    set crv_errors to push(crv_errors, _error(crv_name, "pattern", "{crv_name} does not match {crv_pattern}"))
                end
            end
        end

        give back crv_errors
    end

    to _map_rule(mr_name, mr_value)
        set mr_base to {}
        set mr_type to mr_value

        if is_record(mr_value) then
            set mr_base to mr_value
            set mr_type to _option(mr_value, "type", _option(mr_value, "kind", DEFAULT_TYPE))
        end

        if mr_type is nothing then
            set mr_type to DEFAULT_TYPE
        end
        if type_of(mr_type) is "yes/no" then
            set mr_type to DEFAULT_TYPE
        end

        give back {
            name: to_text(mr_name),
            type: _normalise_kind(mr_type),
            required: _option(mr_base, "required", yes),
            nullable: _option(mr_base, "nullable", _option(mr_base, "allow_nothing", no)),
            min: _option(mr_base, "min", _option(mr_base, "minimum", _option(mr_base, "gte", _option(mr_base, "low", nothing)))),
            max: _option(mr_base, "max", _option(mr_base, "maximum", _option(mr_base, "lte", _option(mr_base, "high", nothing)))),
            min_length: _option(mr_base, "min_length", _option(mr_base, "min_len", _option(mr_base, "length_min", nothing))),
            max_length: _option(mr_base, "max_length", _option(mr_base, "max_len", _option(mr_base, "length_max", nothing))),
            choices: _option(mr_base, "choices", _option(mr_base, "allowed", _option(mr_base, "one_of", _option(mr_base, "enum", nothing)))),
            pattern: _option(mr_base, "pattern", nothing)
        }
    end

    to _rules_from_map(rm_map)
        set rm_rules to []
        for each rm_key in keys(rm_map)
            set rm_value to collections.field(rm_map, rm_key)
            set rm_rules to push(rm_rules, _map_rule(rm_key, rm_value))
        end
        give back rm_rules
    end

    to _looks_like_rule(lr_record)
        if not is_record(lr_record) then
            give back no
        end
        if "name" is in keys(lr_record) then
            if "type" is in keys(lr_record) or "kind" is in keys(lr_record) then
                give back yes
            end
        end
        if "field" is in keys(lr_record) then
            if "type" is in keys(lr_record) or "kind" is in keys(lr_record) then
                give back yes
            end
        end
        give back no
    end

    to _normalise_rules(nr_rules)
        if nr_rules is nothing then
            give back []
        end
        if is_list(nr_rules) then
            give back nr_rules
        end
        if is_record(nr_rules) then
            if _looks_like_rule(nr_rules) then
                give back [nr_rules]
            end
            if "rules" is in keys(nr_rules) then
                set nr_found to collections.field(nr_rules, "rules")
                if is_list(nr_found) then
                    give back nr_found
                end
                if is_record(nr_found) then
                    if _looks_like_rule(nr_found) then
                        give back [nr_found]
                    end
                    give back _rules_from_map(nr_found)
                end
            end
            if "fields" is in keys(nr_rules) then
                set nr_found to collections.field(nr_rules, "fields")
                if is_list(nr_found) then
                    give back nr_found
                end
                if is_record(nr_found) then
                    if _looks_like_rule(nr_found) then
                        give back [nr_found]
                    end
                    give back _rules_from_map(nr_found)
                end
            end
            give back _rules_from_map(nr_rules)
        end
        give back [nr_rules]
    end

    to define_rule(dr_name, dr_kind, dr_options)
        set dr_base to {}
        set dr_field to dr_name
        set dr_expected to dr_kind

        if is_record(dr_name) then
            set dr_base to dr_name
            set dr_field to _option(dr_name, "name", _option(dr_name, "field", ""))
            set dr_expected to _option(dr_name, "type", _option(dr_name, "kind", DEFAULT_TYPE))
        else
            if is_record(dr_kind) then
                set dr_base to dr_kind
                set dr_expected to _option(dr_kind, "type", _option(dr_kind, "kind", DEFAULT_TYPE))
            end
            if is_record(dr_options) then
                set dr_base to dr_options
            end
        end

        if type_of(dr_kind) is "yes/no" then
            set dr_expected to DEFAULT_TYPE
        end

        set dr_required to _option(dr_base, "required", yes)
        if type_of(dr_kind) is "yes/no" then
            set dr_required to dr_kind
        end
        if type_of(dr_options) is "yes/no" then
            set dr_required to dr_options
        end

        give back {
            name: to_text(dr_field),
            type: _normalise_kind(dr_expected),
            required: dr_required,
            nullable: _option(dr_base, "nullable", _option(dr_base, "allow_nothing", no)),
            min: _option(dr_base, "min", _option(dr_base, "minimum", _option(dr_base, "gte", _option(dr_base, "low", nothing)))),
            max: _option(dr_base, "max", _option(dr_base, "maximum", _option(dr_base, "lte", _option(dr_base, "high", nothing)))),
            min_length: _option(dr_base, "min_length", _option(dr_base, "min_len", _option(dr_base, "length_min", nothing))),
            max_length: _option(dr_base, "max_length", _option(dr_base, "max_len", _option(dr_base, "length_max", nothing))),
            choices: _option(dr_base, "choices", _option(dr_base, "allowed", _option(dr_base, "one_of", _option(dr_base, "enum", nothing)))),
            pattern: _option(dr_base, "pattern", nothing)
        }
    end

    to validate(val_data, val_rules)
        set val_errors to []
        set val_missing to []
        set val_rule_list to _normalise_rules(val_rules)

        if not is_record(val_data) then
            set val_errors to push(val_errors, _error("", "record", "value must be a record, not {type_of(val_data)}"))
            give back {valid: no, errors: val_errors, missing: val_missing, count: length(val_errors), error_count: length(val_errors)}
        end

        for each val_rule in val_rule_list
            set val_name to _rule_name(val_rule)
            if val_name is "" then
                set val_errors to push(val_errors, _error("", "rule", "rule has no field name"))
            else
                if val_name is in keys(val_data) then
                    set val_value to collections.field(val_data, val_name)
                    if val_value is nothing then
                        if _rule_nullable(val_rule) is no then
                            set val_errors to push(val_errors, _error(val_name, "nothing", "{val_name} must not be nothing"))
                        end
                    else
                        set val_errors to _check_rule_value(val_name, val_value, val_rule, val_errors)
                    end
                else
                    if _rule_required(val_rule) then
                        set val_missing to push(val_missing, val_name)
                        set val_errors to push(val_errors, _error(val_name, "missing", "{val_name} is required"))
                    end
                end
            end
        end

        set val_valid to length(val_errors) is 0
        give back {valid: val_valid, errors: val_errors, missing: val_missing, count: length(val_errors), error_count: length(val_errors)}
    end

    to missing_fields(mf_data, mf_rules)
        set mf_missing to []
        set mf_rule_list to _normalise_rules(mf_rules)
        for each mf_rule in mf_rule_list
            set mf_name to _rule_name(mf_rule)
            if mf_name is not "" then
                if _rule_required(mf_rule) then
                    set mf_present to no
                    if is_record(mf_data) then
                        if mf_name is in keys(mf_data) then
                            set mf_present to yes
                        end
                    end
                    if mf_present is no then
                        set mf_missing to push(mf_missing, mf_name)
                    end
                end
            end
        end
        give back mf_missing
    end

    to check_range(chr_value, chr_minimum, chr_maximum)
        set chr_low to chr_minimum
        set chr_high to chr_maximum

        if is_record(chr_minimum) then
            set chr_low to _rule_minimum(chr_minimum)
            if chr_maximum is nothing then
                set chr_high to _rule_maximum(chr_minimum)
            end
        end

        if is_list(chr_minimum) then
            if length(chr_minimum) is 2 then
                set chr_low to chr_minimum[0]
                set chr_high to chr_minimum[1]
            end
        end

        give back _within(chr_value, chr_low, chr_high)
    end

    to _error_list(el_errors)
        if el_errors is nothing then
            give back []
        end
        if is_text(el_errors) then
            give back [el_errors]
        end
        if is_list(el_errors) then
            give back el_errors
        end
        if is_record(el_errors) then
            if "errors" is in keys(el_errors) then
                set el_inner to collections.field(el_errors, "errors")
                if is_list(el_inner) then
                    give back el_inner
                end
                if el_inner is nothing then
                    give back []
                end
                give back [el_inner]
            end
            give back [el_errors]
        end
        give back [el_errors]
    end

    to _format_one(fo_item)
        if is_text(fo_item) then
            give back fo_item
        end
        if is_record(fo_item) then
            set fo_field to _option(fo_item, "field", "")
            set fo_message to _option(fo_item, "message", nothing)
            if fo_message is not nothing then
                set fo_text to to_text(fo_message)
                if fo_field is "" then
                    give back fo_text
                end
                if starts_with(fo_text, fo_field) then
                    give back fo_text
                end
                give back "{fo_field}: {fo_text}"
            end
            set fo_code to _option(fo_item, "code", "error")
            if fo_field is "" then
                give back to_text(fo_code)
            end
            give back "{fo_field}: {fo_code}"
        end
        give back to_text(fo_item)
    end

    to format_errors(fe_errors)
        set fe_items to _error_list(fe_errors)
        if length(fe_items) is 0 then
            give back ""
        end
        set fe_lines to []
        for each fe_item in fe_items
            set fe_lines to push(fe_lines, _format_one(fe_item))
        end
        give back join(fe_lines, "\n")
    end

    export all
end
