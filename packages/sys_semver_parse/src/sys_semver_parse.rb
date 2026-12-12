// sys_semver_parse - pure Redblue Semantic Versioning 2.0.0 parsing.
//
// Versions are parsed into records with major, minor, patch, prerelease and
// build fields. semver_compare implements the precedence rules from the
// Semantic Versioning 2.0.0 specification, semver_satisfies evaluates npm
// style ranges (exact, comparison, caret, tilde, wildcard, hyphen and OR
// groups), and semver_bump increments a requested release component.
//
// The behaviour is modelled on the battle-tested node-semver package (ISC),
// the Rust semver crate (MIT OR Apache-2.0) and Python's packaging library
// (Apache-2.0 OR BSD-2-Clause). This is an original pure Redblue
// implementation with no FFI, native shims or external processes.
module sys_semver_parse
    constant SSP_SAFE_MAX to 9007199254740991
    constant SSP_SAFE_MAX_TEXT to "9007199254740991"
    constant SSP_WHITESPACE to " \t\n\r"
    constant SSP_MAX_VERSION_LENGTH to 4096
    constant SSP_MAX_RANGE_LENGTH to 16384
    constant SSP_MAX_COMPARATORS to 1024
    constant SSP_MAX_IDENTIFIERS to 1024
    to _ssp_fail(reason)
        assert(no, "sys_semver_parse: " + reason)
        give back nothing
    end
    to _ssp_error_token(value)
        if not is_text(value) then
            give back "<non-text>"
        end
        set ssp_et_data to bytes.from_text(value)
        set ssp_et_total to length(ssp_et_data)
        set ssp_et_limit to ssp_et_total
        if ssp_et_limit > 80 then
            set ssp_et_limit to 80
        end
        set ssp_et_out to []
        set ssp_et_index to 0
        while ssp_et_index < ssp_et_limit
            set ssp_et_byte to ssp_et_data[ssp_et_index]
            if ssp_et_byte >= 32 and ssp_et_byte <= 126 then
                if ssp_et_byte is 39 or ssp_et_byte is 92 then
                    append("ssp_et_out", 63)
                else
                    append("ssp_et_out", ssp_et_byte)
                end
            else
                append("ssp_et_out", 63)
            end
            set ssp_et_index to ssp_et_index + 1
        end
        if ssp_et_total > ssp_et_limit then
            append("ssp_et_out", 46)
            append("ssp_et_out", 46)
            append("ssp_et_out", 46)
        end
        give back bytes.text(ssp_et_out)
    end
    to _ssp_is_whitespace(character)
        if character is "" then
            give back no
        end
        if text.index_of(SSP_WHITESPACE, character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_normalize_whitespace(value)
        set ssp_nw_result to ""
        set ssp_nw_pending_space to no
        set ssp_nw_index to 0
        while ssp_nw_index < length(value)
            set ssp_nw_character to text.slice(value, ssp_nw_index, 1)
            if _ssp_is_whitespace(ssp_nw_character) then
                if ssp_nw_result is not "" then
                    set ssp_nw_pending_space to yes
                end
            else
                if ssp_nw_pending_space then
                    set ssp_nw_result to ssp_nw_result + " "
                    set ssp_nw_pending_space to no
                end
                set ssp_nw_result to ssp_nw_result + ssp_nw_character
            end
            set ssp_nw_index to ssp_nw_index + 1
        end
        give back ssp_nw_result
    end
    to _ssp_trim_ascii(value)
        set ssp_ta_start to 0
        set ssp_ta_end to length(value)
        while ssp_ta_start < ssp_ta_end
            if not _ssp_is_whitespace(text.slice(value, ssp_ta_start, 1)) then
                break
            end
            set ssp_ta_start to ssp_ta_start + 1
        end
        while ssp_ta_end > ssp_ta_start
            if not _ssp_is_whitespace(text.slice(value, ssp_ta_end - 1, 1)) then
                break
            end
            set ssp_ta_end to ssp_ta_end - 1
        end
        give back text.slice(value, ssp_ta_start, ssp_ta_end - ssp_ta_start)
    end
    to _ssp_skip_whitespace(value, start)
        set ssp_sw_index to start
        while ssp_sw_index < length(value)
            if not _ssp_is_whitespace(text.slice(value, ssp_sw_index, 1)) then
                break
            end
            set ssp_sw_index to ssp_sw_index + 1
        end
        give back ssp_sw_index
    end
    to _ssp_strip_version_prefix(value)
        set ssp_sp_index to _ssp_skip_whitespace(value, 0)
        while ssp_sp_index < length(value)
            if text.slice(value, ssp_sp_index, 1) is not "=" then
                break
            end
            set ssp_sp_index to _ssp_skip_whitespace(value, ssp_sp_index + 1)
        end
        if ssp_sp_index < length(value) then
            set ssp_sp_character to text.slice(value, ssp_sp_index, 1)
            if ssp_sp_character is "v" or ssp_sp_character is "V" then
                set ssp_sp_index to _ssp_skip_whitespace(value, ssp_sp_index + 1)
            end
        end
        while ssp_sp_index < length(value)
            if text.slice(value, ssp_sp_index, 1) is not "=" then
                break
            end
            set ssp_sp_index to _ssp_skip_whitespace(value, ssp_sp_index + 1)
        end
        give back text.slice(value, ssp_sp_index, length(value) - ssp_sp_index)
    end
    to _ssp_is_operator_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("<>~^=", character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_is_identifier_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-", character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set ssp_digits_index to 0
        while ssp_digits_index < length(value)
            if not _ssp_is_digit(text.slice(value, ssp_digits_index, 1)) then
                give back no
            end
            set ssp_digits_index to ssp_digits_index + 1
        end
        give back yes
    end
    to _ssp_require_safe_digits(value, label)
        if length(value) > length(SSP_SAFE_MAX_TEXT) then
            _ssp_fail(label + " must be within the safe integer range")
        end
        if length(value) is length(SSP_SAFE_MAX_TEXT) then
            set ssp_rsd_index to 0
            while ssp_rsd_index < length(value)
                set ssp_rsd_digit to text.index_of("0123456789", text.slice(value, ssp_rsd_index, 1))
                set ssp_rsd_limit to text.index_of("0123456789", text.slice(SSP_SAFE_MAX_TEXT, ssp_rsd_index, 1))
                if ssp_rsd_digit < ssp_rsd_limit then
                    give back value
                end
                if ssp_rsd_digit > ssp_rsd_limit then
                    _ssp_fail(label + " must be within the safe integer range")
                end
                set ssp_rsd_index to ssp_rsd_index + 1
            end
        end
        give back value
    end
    to _ssp_require_text(value, label)
        if not is_text(value) then
            _ssp_fail(label + " must be text")
        end
        give back value
    end
    to _ssp_require_whole(value, label)
        if not is_number(value) then
            _ssp_fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            _ssp_fail(label + " must be a whole number")
        end
        if value < 0 then
            _ssp_fail(label + " must not be negative")
        end
        if value > SSP_SAFE_MAX then
            _ssp_fail(label + " must be within the safe integer range")
        end
        give back value
    end
    to _ssp_parse_numeric_component(value, label)
        if not _ssp_is_all_digits(value) then
            _ssp_fail(label + " must be a non-negative integer")
        end
        if length(value) > 1 then
            if text.slice(value, 0, 1) is "0" then
                _ssp_fail(label + " must not have leading zeros")
            end
        end
        _ssp_require_safe_digits(value, label)
        give back to_number(value)
    end
    to _ssp_validate_identifier(value, label)
        set ssp_identifier_index to 0
        while ssp_identifier_index < length(value)
            if not _ssp_is_identifier_character(text.slice(value, ssp_identifier_index, 1)) then
                _ssp_fail(label + " must contain only ASCII letters, digits, or hyphens")
            end
            set ssp_identifier_index to ssp_identifier_index + 1
        end
        give back value
    end
    to _ssp_parse_prerelease(value)
        if length(value) > SSP_MAX_VERSION_LENGTH then
            _ssp_fail("prerelease must not exceed 4096 characters")
        end
        set ssp_prerelease_parts to text.split(value, ".")
        if length(ssp_prerelease_parts) > SSP_MAX_IDENTIFIERS then
            _ssp_fail("prerelease must not have more than 1024 identifiers")
        end
        set ssp_prerelease_texts to []
        set ssp_prerelease_values to []
        for each ssp_prerelease_part in ssp_prerelease_parts
            if ssp_prerelease_part is "" then
                _ssp_fail("prerelease identifiers must not be empty")
            end
            _ssp_validate_identifier(ssp_prerelease_part, "prerelease identifier")
            if _ssp_is_all_digits(ssp_prerelease_part) then
                if length(ssp_prerelease_part) > 1 then
                    if text.slice(ssp_prerelease_part, 0, 1) is "0" then
                        _ssp_fail("numeric prerelease identifiers must not have leading zeros")
                    end
                end
                _ssp_require_safe_digits(ssp_prerelease_part, "numeric prerelease identifier")
                set ssp_prerelease_texts to push(ssp_prerelease_texts, ssp_prerelease_part)
                set ssp_prerelease_values to push(ssp_prerelease_values, to_number(ssp_prerelease_part))
            else
                set ssp_prerelease_texts to push(ssp_prerelease_texts, ssp_prerelease_part)
                set ssp_prerelease_values to push(ssp_prerelease_values, ssp_prerelease_part)
            end
        end
        give back {texts: ssp_prerelease_texts, values: ssp_prerelease_values}
    end
    to _ssp_parse_build(value)
        if length(value) > SSP_MAX_VERSION_LENGTH then
            _ssp_fail("build metadata must not exceed 4096 characters")
        end
        set ssp_build_parts to text.split(value, ".")
        if length(ssp_build_parts) > SSP_MAX_IDENTIFIERS then
            _ssp_fail("build metadata must not have more than 1024 identifiers")
        end
        set ssp_build_texts to []
        for each ssp_build_part in ssp_build_parts
            if ssp_build_part is "" then
                _ssp_fail("build identifiers must not be empty")
            end
            _ssp_validate_identifier(ssp_build_part, "build identifier")
            set ssp_build_texts to push(ssp_build_texts, ssp_build_part)
        end
        give back ssp_build_texts
    end
    to _ssp_split_version_text(work)
        set ssp_split_core_and_pre to work
        set ssp_split_build_text to ""
        set ssp_split_plus to text.index_of(work, "+")
        if ssp_split_plus is not nothing then
            set ssp_split_build_text to text.slice(work, ssp_split_plus + 1, length(work) - ssp_split_plus - 1)
            set ssp_split_core_and_pre to text.slice(work, 0, ssp_split_plus)
            if ssp_split_build_text is "" then
                _ssp_fail("build metadata must not be empty")
            end
        end
        set ssp_split_core_text to ssp_split_core_and_pre
        set ssp_split_prerelease_text to ""
        set ssp_split_dash to text.index_of(ssp_split_core_and_pre, "-")
        if ssp_split_dash is not nothing then
            set ssp_split_core_text to text.slice(ssp_split_core_and_pre, 0, ssp_split_dash)
            set ssp_split_prerelease_text to text.slice(ssp_split_core_and_pre, ssp_split_dash + 1, length(ssp_split_core_and_pre) - ssp_split_dash - 1)
            if ssp_split_prerelease_text is "" then
                _ssp_fail("prerelease identifiers must not be empty")
            end
        end
        give back {core_text: ssp_split_core_text, prerelease_text: ssp_split_prerelease_text, build_text: ssp_split_build_text}
    end
    to _ssp_parse_text(version)
        set ssp_parse_source to _ssp_require_text(version, "version")
        if length(ssp_parse_source) > SSP_MAX_VERSION_LENGTH then
            _ssp_fail("version must not exceed 4096 characters")
        end
        set ssp_parse_work to _ssp_strip_version_prefix(_ssp_trim_ascii(ssp_parse_source))
        if length(ssp_parse_work) is 0 then
            _ssp_fail("version must not be empty")
        end
        set ssp_parse_split to _ssp_split_version_text(ssp_parse_work)
        set ssp_parse_core_parts to text.split(ssp_parse_split.core_text, ".")
        if length(ssp_parse_core_parts) is not 3 then
            _ssp_fail("version must have major, minor, and patch components")
        end
        set ssp_parse_major to _ssp_parse_numeric_component(ssp_parse_core_parts[0], "major version")
        set ssp_parse_minor to _ssp_parse_numeric_component(ssp_parse_core_parts[1], "minor version")
        set ssp_parse_patch to _ssp_parse_numeric_component(ssp_parse_core_parts[2], "patch version")
        set ssp_parse_prerelease_texts to []
        set ssp_parse_prerelease_values to []
        if ssp_parse_split.prerelease_text is not "" then
            set ssp_parse_prerelease_info to _ssp_parse_prerelease(ssp_parse_split.prerelease_text)
            set ssp_parse_prerelease_texts to ssp_parse_prerelease_info.texts
            set ssp_parse_prerelease_values to ssp_parse_prerelease_info.values
        end
        set ssp_parse_build_texts to []
        if ssp_parse_split.build_text is not "" then
            set ssp_parse_build_texts to _ssp_parse_build(ssp_parse_split.build_text)
        end
        set ssp_parse_canonical to to_text(ssp_parse_major) + "." + to_text(ssp_parse_minor) + "." + to_text(ssp_parse_patch)
        if ssp_parse_split.prerelease_text is not "" then
            set ssp_parse_canonical to ssp_parse_canonical + "-" + ssp_parse_split.prerelease_text
        end
        if ssp_parse_split.build_text is not "" then
            set ssp_parse_canonical to ssp_parse_canonical + "+" + ssp_parse_split.build_text
        end
        give back {major: ssp_parse_major, minor: ssp_parse_minor, patch: ssp_parse_patch, prerelease: ssp_parse_prerelease_texts, prerelease_ids: ssp_parse_prerelease_values, prerelease_text: ssp_parse_split.prerelease_text, build: ssp_parse_build_texts, build_text: ssp_parse_split.build_text, original: ssp_parse_source, text: ssp_parse_canonical, version: ssp_parse_canonical}
    end
    to _ssp_partial_component(parts, position, label)
        if position >= length(parts) then
            give back nothing
        end
        set ssp_partial_part to _ssp_trim_ascii(parts[position])
        if ssp_partial_part is "" then
            _ssp_fail(label + " must not be empty")
        end
        if ssp_partial_part is "x" or ssp_partial_part is "X" or ssp_partial_part is "*" then
            give back nothing
        end
        give back _ssp_parse_numeric_component(ssp_partial_part, label)
    end
    to _ssp_any_partial()
        give back {major: nothing, minor: nothing, patch: nothing, prerelease: [], prerelease_ids: [], prerelease_text: "", build: [], build_text: ""}
    end
    to _ssp_parse_partial(value, label)
        set ssp_partial_source to _ssp_require_text(value, label)
        if length(ssp_partial_source) > SSP_MAX_VERSION_LENGTH then
            _ssp_fail(label + " must not exceed 4096 characters")
        end
        set ssp_partial_work to _ssp_trim_ascii(ssp_partial_source)
        set ssp_partial_had_source to length(ssp_partial_work) > 0
        set ssp_partial_work to _ssp_strip_version_prefix(ssp_partial_work)
        if length(ssp_partial_work) is 0 then
            if ssp_partial_had_source then
                _ssp_fail(label + " must include a version")
            end
            give back _ssp_any_partial()
        end
        set ssp_partial_split to _ssp_split_version_text(ssp_partial_work)
        set ssp_partial_core_parts to text.split(ssp_partial_split.core_text, ".")
        if length(ssp_partial_core_parts) > 3 then
            _ssp_fail(label + " has too many core components")
        end
        set ssp_partial_major to _ssp_partial_component(ssp_partial_core_parts, 0, label + " major")
        set ssp_partial_minor to _ssp_partial_component(ssp_partial_core_parts, 1, label + " minor")
        set ssp_partial_patch to _ssp_partial_component(ssp_partial_core_parts, 2, label + " patch")
        if ssp_partial_major is nothing then
            if ssp_partial_minor is not nothing or ssp_partial_patch is not nothing then
                _ssp_fail(label + " wildcard must not be followed by concrete components")
            end
        else if ssp_partial_minor is nothing then
            if ssp_partial_patch is not nothing then
                _ssp_fail(label + " wildcard must not be followed by concrete components")
            end
        end
        set ssp_partial_prerelease_texts to []
        set ssp_partial_prerelease_values to []
        if ssp_partial_split.prerelease_text is not "" then
            if ssp_partial_major is nothing or ssp_partial_minor is nothing or ssp_partial_patch is nothing then
                _ssp_fail(label + " prerelease requires major, minor, and patch")
            end
            set ssp_partial_prerelease_info to _ssp_parse_prerelease(ssp_partial_split.prerelease_text)
            set ssp_partial_prerelease_texts to ssp_partial_prerelease_info.texts
            set ssp_partial_prerelease_values to ssp_partial_prerelease_info.values
        end
        set ssp_partial_build_texts to []
        if ssp_partial_split.build_text is not "" then
            set ssp_partial_build_texts to _ssp_parse_build(ssp_partial_split.build_text)
        end
        give back {major: ssp_partial_major, minor: ssp_partial_minor, patch: ssp_partial_patch, prerelease: ssp_partial_prerelease_texts, prerelease_ids: ssp_partial_prerelease_values, prerelease_text: ssp_partial_split.prerelease_text, build: ssp_partial_build_texts, build_text: ssp_partial_split.build_text}
    end
    to _ssp_partial_is_any(partial)
        if partial.major is nothing then
            give back yes
        end
        give back no
    end
    to _ssp_partial_is_full(partial)
        if partial.major is nothing or partial.minor is nothing or partial.patch is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_version_text(major, minor, patch, prerelease_text)
        set ssp_version_text_value to to_text(major) + "." + to_text(minor) + "." + to_text(patch)
        if prerelease_text is not nothing and prerelease_text is not "" then
            set ssp_version_text_value to ssp_version_text_value + "-" + to_text(prerelease_text)
        end
        give back ssp_version_text_value
    end
    to _ssp_full_version(major, minor, patch, prerelease_text)
        give back _ssp_parse_text(_ssp_version_text(major, minor, patch, prerelease_text))
    end
    to _ssp_comparator(op, major, minor, patch, prerelease_text)
        give back {op: op, version: _ssp_full_version(major, minor, patch, prerelease_text)}
    end
    to _ssp_lower_bound(op, partial, prerelease_override)
        if partial.major is nothing then
            give back nothing
        end
        set ssp_lower_minor to partial.minor
        if ssp_lower_minor is nothing then
            set ssp_lower_minor to 0
        end
        set ssp_lower_patch to partial.patch
        if ssp_lower_patch is nothing then
            set ssp_lower_patch to 0
        end
        set ssp_lower_prerelease to prerelease_override
        if ssp_lower_prerelease is nothing or ssp_lower_prerelease is "" then
            if _ssp_partial_is_full(partial) then
                set ssp_lower_prerelease to partial.prerelease_text
            end
        end
        give back _ssp_comparator(op, partial.major, ssp_lower_minor, ssp_lower_patch, ssp_lower_prerelease)
    end
    to _ssp_impossible_comparator()
        give back {op: "impossible", version: _ssp_full_version(0, 0, 0, "")}
    end
    to _ssp_append_comparator(result, comparator)
        if comparator is nothing then
            give back result
        end
        give back push(result, comparator)
    end
    to _ssp_is_gte_zero(comparator)
        if comparator is nothing then
            give back no
        end
        if comparator.op is not ">=" then
            give back no
        end
        if comparator.version.major is not 0 then
            give back no
        end
        if comparator.version.minor is not 0 then
            give back no
        end
        if comparator.version.patch is not 0 then
            give back no
        end
        if length(comparator.version.prerelease_ids) > 0 then
            give back no
        end
        give back yes
    end
    to _ssp_drop_gte_zero(comparators)
        set ssp_dgz_result to []
        for each ssp_dgz_comparator in comparators
            if not _ssp_is_gte_zero(ssp_dgz_comparator) then
                set ssp_dgz_result to push(ssp_dgz_result, ssp_dgz_comparator)
            end
        end
        give back ssp_dgz_result
    end
    to _ssp_bound_prerelease(op)
        if op is "<" then
            give back "0"
        end
        give back ""
    end
    to _ssp_next_major_comparator(op, major)
        if major >= SSP_SAFE_MAX then
            if op is ">=" then
                give back _ssp_impossible_comparator()
            end
            give back nothing
        end
        give back _ssp_comparator(op, major + 1, 0, 0, _ssp_bound_prerelease(op))
    end
    to _ssp_next_minor_comparator(op, major, minor)
        set ssp_next_minor_prerelease to _ssp_bound_prerelease(op)
        if minor < SSP_SAFE_MAX then
            give back _ssp_comparator(op, major, minor + 1, 0, ssp_next_minor_prerelease)
        end
        if major >= SSP_SAFE_MAX then
            if op is ">=" then
                give back _ssp_impossible_comparator()
            end
            give back nothing
        end
        give back _ssp_comparator(op, major + 1, 0, 0, ssp_next_minor_prerelease)
    end
    to _ssp_next_patch_comparator(op, major, minor, patch)
        set ssp_next_patch_prerelease to _ssp_bound_prerelease(op)
        if patch < SSP_SAFE_MAX then
            give back _ssp_comparator(op, major, minor, patch + 1, ssp_next_patch_prerelease)
        end
        if minor < SSP_SAFE_MAX then
            give back _ssp_comparator(op, major, minor + 1, 0, ssp_next_patch_prerelease)
        end
        if major >= SSP_SAFE_MAX then
            if op is ">=" then
                give back _ssp_impossible_comparator()
            end
            give back nothing
        end
        give back _ssp_comparator(op, major + 1, 0, 0, ssp_next_patch_prerelease)
    end
    to _ssp_expand_comparator(op, partial)
        if _ssp_partial_is_any(partial) then
            if op is ">" or op is "<" then
                give back [{op: "impossible", version: _ssp_full_version(0, 0, 0, "")}]
            end
            give back []
        end
        if op is "" or op is "=" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator("=", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set ssp_expand_result to []
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is not nothing then
                set ssp_expand_result to push(ssp_expand_result, ssp_expand_lower)
            end
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is ">=" then
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is nothing then
                give back []
            end
            give back [ssp_expand_lower]
        end
        if op is ">" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator(">", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set ssp_expand_result to []
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator(">=", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator(">=", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is "<" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator("<", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            give back [_ssp_lower_bound("<", partial, _ssp_bound_prerelease("<"))]
        end
        if op is "<=" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator("<=", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set ssp_expand_result to []
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is "~" then
            set ssp_expand_result to []
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is not nothing then
                set ssp_expand_result to push(ssp_expand_result, ssp_expand_lower)
            end
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is "^" then
            set ssp_expand_result to []
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is not nothing then
                set ssp_expand_result to push(ssp_expand_result, ssp_expand_lower)
            end
            if partial.major > 0 then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", 0))
            else if partial.minor > 0 then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", 0, partial.minor))
            else if partial.patch is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", 0, 0))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_patch_comparator("<", 0, 0, partial.patch))
            end
            give back ssp_expand_result
        end
        _ssp_fail("unknown range operator '" + op + "'")
        give back []
    end
    to _ssp_expand_hyphen(left_text, right_text)
        set ssp_hyphen_result to []
        set ssp_hyphen_left to _ssp_parse_partial(left_text, "hyphen range lower bound")
        if not _ssp_partial_is_any(ssp_hyphen_left) then
            set ssp_hyphen_lower to _ssp_lower_bound(">=", ssp_hyphen_left)
            if ssp_hyphen_lower is not nothing then
                set ssp_hyphen_result to push(ssp_hyphen_result, ssp_hyphen_lower)
            end
        end
        set ssp_hyphen_right to _ssp_parse_partial(right_text, "hyphen range upper bound")
        if not _ssp_partial_is_any(ssp_hyphen_right) then
            if _ssp_partial_is_full(ssp_hyphen_right) then
                set ssp_hyphen_result to push(ssp_hyphen_result, _ssp_comparator("<=", ssp_hyphen_right.major, ssp_hyphen_right.minor, ssp_hyphen_right.patch, ssp_hyphen_right.prerelease_text))
            else if ssp_hyphen_right.minor is nothing then
                set ssp_hyphen_result to _ssp_append_comparator(ssp_hyphen_result, _ssp_next_major_comparator("<", ssp_hyphen_right.major))
            else
                set ssp_hyphen_result to _ssp_append_comparator(ssp_hyphen_result, _ssp_next_minor_comparator("<", ssp_hyphen_right.major, ssp_hyphen_right.minor))
            end
        end
        give back ssp_hyphen_result
    end
    to _ssp_parse_comparator_token(token)
        set ssp_token_op to ""
        set ssp_token_body to token
        if starts_with(token, ">=") then
            set ssp_token_op to ">="
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "<=") then
            set ssp_token_op to "<="
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "==") then
            set ssp_token_op to "="
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, ">") then
            set ssp_token_op to ">"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "<") then
            set ssp_token_op to "<"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "~>") then
            set ssp_token_op to "~"
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "~") then
            set ssp_token_op to "~"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "^") then
            set ssp_token_op to "^"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "=") then
            set ssp_token_op to "="
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        end
        set ssp_token_body to _ssp_trim_ascii(ssp_token_body)
        if length(ssp_token_body) is 0 then
            if ssp_token_op is "" then
                give back []
            end
            _ssp_fail("range comparator '" + _ssp_error_token(token) + "' is missing a version")
        end
        if _ssp_is_operator_character(text.slice(ssp_token_body, 0, 1)) then
            _ssp_fail("range comparator '" + _ssp_error_token(token) + "' has an invalid operator sequence")
        end
        set ssp_token_partial to _ssp_parse_partial(ssp_token_body, "range comparator version")
        give back _ssp_expand_comparator(ssp_token_op, ssp_token_partial)
    end
    to _ssp_parse_comparator_set(part)
        set ssp_set_trimmed to _ssp_normalize_whitespace(part)
        if length(ssp_set_trimmed) is 0 then
            give back []
        end
        if ssp_set_trimmed is "*" or ssp_set_trimmed is "x" or ssp_set_trimmed is "X" then
            give back []
        end
        set ssp_set_hyphen_parts to text.split(ssp_set_trimmed, " - ")
        if length(ssp_set_hyphen_parts) > 1 then
            if length(ssp_set_hyphen_parts) is not 2 then
                _ssp_fail("range may contain only one hyphen range")
            end
            set ssp_set_hyphen_result to _ssp_expand_hyphen(ssp_set_hyphen_parts[0], ssp_set_hyphen_parts[1])
            give back _ssp_drop_gte_zero(ssp_set_hyphen_result)
        end
        set ssp_set_tokens to []
        for each ssp_set_raw_token in text.split(ssp_set_trimmed, " ")
            set ssp_set_token to _ssp_trim_ascii(ssp_set_raw_token)
            if length(ssp_set_token) > 0 then
                set ssp_set_tokens to push(ssp_set_tokens, ssp_set_token)
            end
        end
        set ssp_set_result to []
        set ssp_set_index to 0
        while ssp_set_index < length(ssp_set_tokens)
            set ssp_set_token to ssp_set_tokens[ssp_set_index]
            if ssp_set_token is ">" or ssp_set_token is ">=" or ssp_set_token is "<" or ssp_set_token is "<=" or ssp_set_token is "=" or ssp_set_token is "==" or ssp_set_token is "~" or ssp_set_token is "~>" or ssp_set_token is "^" then
                if ssp_set_index + 1 < length(ssp_set_tokens) then
                    set ssp_set_next_token to ssp_set_tokens[ssp_set_index + 1]
                    if length(ssp_set_next_token) > 0 then
                        if _ssp_is_operator_character(text.slice(ssp_set_next_token, 0, 1)) then
                            _ssp_fail("range comparator '" + _ssp_error_token(ssp_set_token + " " + ssp_set_next_token) + "' has an invalid operator sequence")
                        end
                    end
                    set ssp_set_token to ssp_set_token + ssp_set_next_token
                    set ssp_set_index to ssp_set_index + 1
                end
            end
            set ssp_set_expanded to _ssp_parse_comparator_token(ssp_set_token)
            for each ssp_set_comparator in ssp_set_expanded
                set ssp_set_result to push(ssp_set_result, ssp_set_comparator)
                if length(ssp_set_result) > SSP_MAX_COMPARATORS then
                    _ssp_fail("range must not contain more than 1024 comparators")
                end
            end
            set ssp_set_index to ssp_set_index + 1
        end
        give back _ssp_drop_gte_zero(ssp_set_result)
    end
    to _ssp_parse_range(range)
        set ssp_range_text to _ssp_require_text(range, "range")
        if length(ssp_range_text) > SSP_MAX_RANGE_LENGTH then
            _ssp_fail("range must not exceed 16384 characters")
        end
        set ssp_range_trimmed to _ssp_normalize_whitespace(ssp_range_text)
        if length(ssp_range_trimmed) is 0 then
            give back [[]]
        end
        set ssp_range_sets to []
        set ssp_range_comparator_count to 0
        for each ssp_range_part in text.split(ssp_range_trimmed, "||")
            set ssp_range_set to _ssp_parse_comparator_set(ssp_range_part)
            set ssp_range_comparator_count to ssp_range_comparator_count + length(ssp_range_set)
            if ssp_range_comparator_count > SSP_MAX_COMPARATORS then
                _ssp_fail("range must not contain more than 1024 comparators")
            end
            set ssp_range_sets to push(ssp_range_sets, ssp_range_set)
        end
        if length(ssp_range_sets) > 1 then
            for each ssp_range_any_set in ssp_range_sets
                if length(ssp_range_any_set) is 0 then
                    give back [[]]
                end
            end
        end
        give back ssp_range_sets
    end
    to _ssp_record_to_version(value)
        if "text" is in keys(value) then
            set ssp_record_text_value to value.text
            if not is_text(ssp_record_text_value) then
                _ssp_fail("version text must be text")
            end
            if ssp_record_text_value is not "" then
                give back _ssp_parse_text(ssp_record_text_value)
            end
        end
        if not ("major" is in keys(value)) then
            _ssp_fail("version record must have a major field")
        end
        if not ("minor" is in keys(value)) then
            _ssp_fail("version record must have a minor field")
        end
        if not ("patch" is in keys(value)) then
            _ssp_fail("version record must have a patch field")
        end
        set ssp_record_major to _ssp_require_whole(value.major, "version major")
        set ssp_record_minor to _ssp_require_whole(value.minor, "version minor")
        set ssp_record_patch to _ssp_require_whole(value.patch, "version patch")
        set ssp_record_prerelease to ""
        if "prerelease_text" is in keys(value) then
            if value.prerelease_text is not nothing and value.prerelease_text is not "" then
                set ssp_record_prerelease to _ssp_require_text(value.prerelease_text, "version prerelease_text")
            end
        end
        if ssp_record_prerelease is "" and "prerelease" is in keys(value) then
            if is_text(value.prerelease) then
                set ssp_record_prerelease to value.prerelease
            else if is_list(value.prerelease) then
                if length(value.prerelease) > SSP_MAX_IDENTIFIERS then
                    _ssp_fail("version prerelease must not have more than 1024 identifiers")
                end
                set ssp_record_prerelease_parts to []
                set ssp_record_prerelease_chars to 0
                for each ssp_record_prerelease_item in value.prerelease
                    if not is_text(ssp_record_prerelease_item) and not is_number(ssp_record_prerelease_item) then
                        _ssp_fail("version prerelease identifiers must be text or numbers")
                    end
                    if is_number(ssp_record_prerelease_item) then
                        _ssp_require_whole(ssp_record_prerelease_item, "prerelease identifier")
                    end
                    set ssp_record_prerelease_item_text to to_text(ssp_record_prerelease_item)
                    if ssp_record_prerelease_item_text is "" then
                        _ssp_fail("version prerelease identifiers must not be empty")
                    end
                    _ssp_validate_identifier(ssp_record_prerelease_item_text, "prerelease identifier")
                    set ssp_record_prerelease_chars to ssp_record_prerelease_chars + length(ssp_record_prerelease_item_text) + 1
                    if ssp_record_prerelease_chars > SSP_MAX_VERSION_LENGTH then
                        _ssp_fail("version prerelease must not exceed 4096 characters")
                    end
                    set ssp_record_prerelease_parts to push(ssp_record_prerelease_parts, ssp_record_prerelease_item_text)
                end
                set ssp_record_prerelease to text.join(ssp_record_prerelease_parts, ".")
            else if value.prerelease is not nothing then
                _ssp_fail("version prerelease must be text, a list, or null")
            end
        end
        if ssp_record_prerelease is not "" then
            _ssp_parse_prerelease(ssp_record_prerelease)
        end
        set ssp_record_build to ""
        if "build_text" is in keys(value) then
            if value.build_text is not nothing and value.build_text is not "" then
                set ssp_record_build to _ssp_require_text(value.build_text, "version build_text")
            end
        end
        if ssp_record_build is "" and "build" is in keys(value) then
            if is_text(value.build) then
                set ssp_record_build to value.build
            else if is_list(value.build) then
                if length(value.build) > SSP_MAX_IDENTIFIERS then
                    _ssp_fail("version build must not have more than 1024 identifiers")
                end
                set ssp_record_build_parts to []
                set ssp_record_build_chars to 0
                for each ssp_record_build_item in value.build
                    if not is_text(ssp_record_build_item) and not is_number(ssp_record_build_item) then
                        _ssp_fail("version build identifiers must be text or numbers")
                    end
                    if is_number(ssp_record_build_item) then
                        _ssp_require_whole(ssp_record_build_item, "build identifier")
                    end
                    set ssp_record_build_item_text to to_text(ssp_record_build_item)
                    if ssp_record_build_item_text is "" then
                        _ssp_fail("version build identifiers must not be empty")
                    end
                    _ssp_validate_identifier(ssp_record_build_item_text, "build identifier")
                    set ssp_record_build_chars to ssp_record_build_chars + length(ssp_record_build_item_text) + 1
                    if ssp_record_build_chars > SSP_MAX_VERSION_LENGTH then
                        _ssp_fail("version build must not exceed 4096 characters")
                    end
                    set ssp_record_build_parts to push(ssp_record_build_parts, ssp_record_build_item_text)
                end
                set ssp_record_build to text.join(ssp_record_build_parts, ".")
            else if value.build is not nothing then
                _ssp_fail("version build must be text, a list, or null")
            end
        end
        if ssp_record_build is not "" then
            _ssp_parse_build(ssp_record_build)
        end
        set ssp_record_text to to_text(ssp_record_major) + "." + to_text(ssp_record_minor) + "." + to_text(ssp_record_patch)
        if ssp_record_prerelease is not "" then
            set ssp_record_text to ssp_record_text + "-" + ssp_record_prerelease
        end
        if ssp_record_build is not "" then
            set ssp_record_text to ssp_record_text + "+" + ssp_record_build
        end
        give back _ssp_parse_text(ssp_record_text)
    end
    to _ssp_as_version(value)
        if is_record(value) then
            give back _ssp_record_to_version(value)
        end
        give back _ssp_parse_text(value)
    end
    to _ssp_compare_numbers(left, right)
        if left < right then
            give back -1
        end
        if left > right then
            give back 1
        end
        give back 0
    end
    to _ssp_character_rank(character)
        set ssp_character_result to text.index_of("-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", character)
        if ssp_character_result is nothing then
            give back -1
        end
        give back ssp_character_result
    end
    to _ssp_compare_text(left, right)
        set ssp_compare_text_index to 0
        set ssp_compare_text_limit to length(left)
        if length(right) < ssp_compare_text_limit then
            set ssp_compare_text_limit to length(right)
        end
        while ssp_compare_text_index < ssp_compare_text_limit
            set ssp_compare_text_left to _ssp_character_rank(text.slice(left, ssp_compare_text_index, 1))
            set ssp_compare_text_right to _ssp_character_rank(text.slice(right, ssp_compare_text_index, 1))
            if ssp_compare_text_left < ssp_compare_text_right then
                give back -1
            end
            if ssp_compare_text_left > ssp_compare_text_right then
                give back 1
            end
            set ssp_compare_text_index to ssp_compare_text_index + 1
        end
        give back _ssp_compare_numbers(length(left), length(right))
    end
    to _ssp_compare_prerelease(left, right)
        set ssp_compare_prerelease_limit to length(left)
        if length(right) < ssp_compare_prerelease_limit then
            set ssp_compare_prerelease_limit to length(right)
        end
        set ssp_compare_prerelease_index to 0
        while ssp_compare_prerelease_index < ssp_compare_prerelease_limit
            set ssp_compare_prerelease_left to left[ssp_compare_prerelease_index]
            set ssp_compare_prerelease_right to right[ssp_compare_prerelease_index]
            set ssp_compare_prerelease_left_number to is_number(ssp_compare_prerelease_left)
            set ssp_compare_prerelease_right_number to is_number(ssp_compare_prerelease_right)
            if ssp_compare_prerelease_left_number and ssp_compare_prerelease_right_number then
                set ssp_compare_prerelease_order to _ssp_compare_numbers(ssp_compare_prerelease_left, ssp_compare_prerelease_right)
                if ssp_compare_prerelease_order is not 0 then
                    give back ssp_compare_prerelease_order
                end
            else if ssp_compare_prerelease_left_number then
                give back -1
            else if ssp_compare_prerelease_right_number then
                give back 1
            else
                set ssp_compare_prerelease_order to _ssp_compare_text(to_text(ssp_compare_prerelease_left), to_text(ssp_compare_prerelease_right))
                if ssp_compare_prerelease_order is not 0 then
                    give back ssp_compare_prerelease_order
                end
            end
            set ssp_compare_prerelease_index to ssp_compare_prerelease_index + 1
        end
        give back _ssp_compare_numbers(length(left), length(right))
    end
    to _ssp_compare_versions(first, second)
        set ssp_compare_core to _ssp_compare_numbers(first.major, second.major)
        if ssp_compare_core is not 0 then
            give back ssp_compare_core
        end
        set ssp_compare_core to _ssp_compare_numbers(first.minor, second.minor)
        if ssp_compare_core is not 0 then
            give back ssp_compare_core
        end
        set ssp_compare_core to _ssp_compare_numbers(first.patch, second.patch)
        if ssp_compare_core is not 0 then
            give back ssp_compare_core
        end
        set ssp_compare_first_has_prerelease to length(first.prerelease_ids) > 0
        set ssp_compare_second_has_prerelease to length(second.prerelease_ids) > 0
        if not ssp_compare_first_has_prerelease and not ssp_compare_second_has_prerelease then
            give back 0
        end
        if not ssp_compare_first_has_prerelease then
            give back 1
        end
        if not ssp_compare_second_has_prerelease then
            give back -1
        end
        give back _ssp_compare_prerelease(first.prerelease_ids, second.prerelease_ids)
    end
    to _ssp_comparator_matches(version, comparator)
        if comparator.op is "impossible" then
            give back no
        end
        set ssp_match_order to _ssp_compare_versions(version, comparator.version)
        if comparator.op is "=" then
            if ssp_match_order is 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is ">" then
            if ssp_match_order > 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is ">=" then
            if ssp_match_order >= 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is "<" then
            if ssp_match_order < 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is "<=" then
            if ssp_match_order <= 0 then
                give back yes
            end
            give back no
        end
        _ssp_fail("unknown comparator operator '" + comparator.op + "'")
        give back no
    end
    to _ssp_set_allows_prerelease(version, comparator_set)
        if length(version.prerelease_ids) is 0 then
            give back yes
        end
        for each ssp_allow_comparator in comparator_set
            if ssp_allow_comparator.op is not "impossible" then
                if length(ssp_allow_comparator.version.prerelease_ids) > 0 then
                    if ssp_allow_comparator.version.major is version.major and ssp_allow_comparator.version.minor is version.minor and ssp_allow_comparator.version.patch is version.patch then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to _ssp_set_matches(version, comparator_set)
        for each ssp_set_comparator in comparator_set
            if not _ssp_comparator_matches(version, ssp_set_comparator) then
                give back no
            end
        end
        if not _ssp_set_allows_prerelease(version, comparator_set) then
            give back no
        end
        give back yes
    end
    to semver_parse(version)
        if is_record(version) then
            give back _ssp_record_to_version(version)
        end
        give back _ssp_parse_text(version)
    end
    to semver_compare(first, second)
        set ssp_compare_first to _ssp_as_version(first)
        set ssp_compare_second to _ssp_as_version(second)
        give back _ssp_compare_versions(ssp_compare_first, ssp_compare_second)
    end
    to semver_satisfies(version, range)
        set ssp_satisfies_version to _ssp_as_version(version)
        set ssp_satisfies_sets to _ssp_parse_range(range)
        for each ssp_satisfies_set in ssp_satisfies_sets
            if _ssp_set_matches(ssp_satisfies_version, ssp_satisfies_set) then
                give back yes
            end
        end
        give back no
    end
    to _ssp_next_safe(value, label)
        if value >= SSP_SAFE_MAX then
            _ssp_fail(label + " exceeds the safe integer range")
        end
        give back value + 1
    end
    to semver_bump(version, part)
        set ssp_bump_version to _ssp_as_version(version)
        if not is_text(part) then
            _ssp_fail("bump part must be text")
        end
        if length(part) > SSP_MAX_VERSION_LENGTH then
            _ssp_fail("bump part must not exceed 4096 characters")
        end
        set ssp_bump_part to text.lowercase(_ssp_trim_ascii(part))
        if ssp_bump_part is "major" or ssp_bump_part is "breaking" or ssp_bump_part is "break" then
            give back to_text(_ssp_next_safe(ssp_bump_version.major, "major version")) + ".0.0"
        end
        if ssp_bump_part is "minor" or ssp_bump_part is "feature" or ssp_bump_part is "feat" then
            give back to_text(ssp_bump_version.major) + "." + to_text(_ssp_next_safe(ssp_bump_version.minor, "minor version")) + ".0"
        end
        if ssp_bump_part is "patch" or ssp_bump_part is "fix" or ssp_bump_part is "bugfix" then
            give back to_text(ssp_bump_version.major) + "." + to_text(ssp_bump_version.minor) + "." + to_text(_ssp_next_safe(ssp_bump_version.patch, "patch version"))
        end
        if ssp_bump_part is "release" or ssp_bump_part is "none" then
            give back to_text(ssp_bump_version.major) + "." + to_text(ssp_bump_version.minor) + "." + to_text(ssp_bump_version.patch)
        end
        _ssp_fail("unknown bump part '" + _ssp_error_token(part) + "'")
        give back ""
    end
    export semver_parse, semver_compare, semver_satisfies, semver_bump
end
