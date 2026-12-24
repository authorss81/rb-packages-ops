module data_semver_parse
    constant DSP_U64_MAX_TEXT to "18446744073709551615"
    constant DSP_U64_MAX_LENGTH to 20
    constant DSP_SAFE_INTEGER_MAX_TEXT to "9007199254740991"
    constant DSP_MAX_RANGE_LENGTH to 16384
    constant DSP_MAX_COMPARATORS to 1024
    constant DSP_MAX_VERSION_LENGTH to 4096
    constant DSP_MAX_IDENTIFIERS to 1024
    constant DSP_MAX_VERSION_LIST to 100000
    constant DSP_MAX_VERSION_LIST_CHARS to 131072
    to _dsp_fail(reason)
        assert(no, "data_semver_parse: " + reason)
        give back nothing
    end
    to _dsp_error_token(value)
        if not is_text(value) then
            give back "<non-text>"
        end
        set dsp_et_data to bytes.from_text(value)
        set dsp_et_total to length(dsp_et_data)
        set dsp_et_limit to dsp_et_total
        if dsp_et_limit > 80 then
            set dsp_et_limit to 80
        end
        set dsp_et_out to []
        set dsp_et_index to 0
        while dsp_et_index < dsp_et_limit
            set dsp_et_byte to dsp_et_data[dsp_et_index]
            if dsp_et_byte >= 32 and dsp_et_byte <= 126 then
                if dsp_et_byte is 39 or dsp_et_byte is 92 then
                    append("dsp_et_out", 63)
                else
                    append("dsp_et_out", dsp_et_byte)
                end
            else
                append("dsp_et_out", 63)
            end
            set dsp_et_index to dsp_et_index + 1
        end
        if dsp_et_total > dsp_et_limit then
            append("dsp_et_out", 46)
            append("dsp_et_out", 46)
            append("dsp_et_out", 46)
        end
        give back bytes.text(dsp_et_out)
    end
    to _dsp_is_whitespace_byte(byte)
        if byte is 32 or byte is 9 or byte is 10 or byte is 13 then
            give back yes
        end
        give back no
    end
    to _dsp_is_digit_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        give back no
    end
    to _dsp_is_identifier_byte(byte)
        if _dsp_is_digit_byte(byte) then
            give back yes
        end
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte is 45 then
            give back yes
        end
        give back no
    end
    to _dsp_is_operator_byte(byte)
        if byte is 61 or byte is 60 or byte is 62 or byte is 126 or byte is 94 then
            give back yes
        end
        give back no
    end
    to _dsp_bytes_text_range(data, start, stop)
        set dsp_btr_out to []
        set dsp_btr_index to start
        while dsp_btr_index < stop
            append("dsp_btr_out", data[dsp_btr_index])
            set dsp_btr_index to dsp_btr_index + 1
        end
        give back bytes.text(dsp_btr_out)
    end
    to _dsp_normalize_whitespace(value)
        set dsp_nw_data to bytes.from_text(value)
        set dsp_nw_total to length(dsp_nw_data)
        set dsp_nw_parts to []
        set dsp_nw_pending_space to no
        set dsp_nw_index to 0
        while dsp_nw_index < dsp_nw_total
            set dsp_nw_byte to dsp_nw_data[dsp_nw_index]
            if _dsp_is_whitespace_byte(dsp_nw_byte) then
                if length(dsp_nw_parts) > 0 then
                    set dsp_nw_pending_space to yes
                end
            else
                if dsp_nw_pending_space then
                    append("dsp_nw_parts", 32)
                    set dsp_nw_pending_space to no
                end
                append("dsp_nw_parts", dsp_nw_byte)
            end
            set dsp_nw_index to dsp_nw_index + 1
        end
        give back bytes.text(dsp_nw_parts)
    end
    to _dsp_trim_ascii(value)
        set dsp_ta_data to bytes.from_text(value)
        set dsp_ta_total to length(dsp_ta_data)
        set dsp_ta_start to 0
        set dsp_ta_finish to dsp_ta_total
        while dsp_ta_start < dsp_ta_finish
            if not _dsp_is_whitespace_byte(dsp_ta_data[dsp_ta_start]) then
                break
            end
            set dsp_ta_start to dsp_ta_start + 1
        end
        while dsp_ta_finish > dsp_ta_start
            if not _dsp_is_whitespace_byte(dsp_ta_data[dsp_ta_finish - 1]) then
                break
            end
            set dsp_ta_finish to dsp_ta_finish - 1
        end
        if dsp_ta_start is 0 and dsp_ta_finish is dsp_ta_total then
            give back value
        end
        give back _dsp_bytes_text_range(dsp_ta_data, dsp_ta_start, dsp_ta_finish)
    end
    to _dsp_is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        set dsp_digits_data to bytes.from_text(value)
        set dsp_digits_total to length(dsp_digits_data)
        if dsp_digits_total is 0 then
            give back no
        end
        set dsp_digits_index to 0
        while dsp_digits_index < dsp_digits_total
            if not _dsp_is_digit_byte(dsp_digits_data[dsp_digits_index]) then
                give back no
            end
            set dsp_digits_index to dsp_digits_index + 1
        end
        give back yes
    end
    to _dsp_compare_digit_text(left, right)
        if left is right then
            give back 0
        end
        if length(left) < length(right) then
            give back -1
        end
        if length(left) > length(right) then
            give back 1
        end
        set dsp_cdt_left_data to bytes.from_text(left)
        set dsp_cdt_right_data to bytes.from_text(right)
        set dsp_cdt_total to length(dsp_cdt_left_data)
        set dsp_cdt_index to 0
        while dsp_cdt_index < dsp_cdt_total
            set dsp_cdt_left to dsp_cdt_left_data[dsp_cdt_index]
            set dsp_cdt_right to dsp_cdt_right_data[dsp_cdt_index]
            if dsp_cdt_left < dsp_cdt_right then
                give back -1
            end
            if dsp_cdt_left > dsp_cdt_right then
                give back 1
            end
            set dsp_cdt_index to dsp_cdt_index + 1
        end
        give back 0
    end
    to _dsp_is_safe_integer_text(value)
        if not _dsp_is_all_digits(value) then
            give back no
        end
        if length(value) > length(DSP_SAFE_INTEGER_MAX_TEXT) then
            give back no
        end
        if length(value) < length(DSP_SAFE_INTEGER_MAX_TEXT) then
            give back yes
        end
        if _dsp_compare_digit_text(value, DSP_SAFE_INTEGER_MAX_TEXT) > 0 then
            give back no
        end
        give back yes
    end
    to _dsp_number_if_safe(value)
        if _dsp_is_safe_integer_text(value) then
            give back to_number(value)
        end
        give back nothing
    end
    to _dsp_require_u64_digits(value, label)
        if not is_text(value) then
            _dsp_fail(label + " must be a non-negative integer")
        end
        if length(value) > DSP_U64_MAX_LENGTH then
            _dsp_fail(label + " must not exceed u64")
        end
        if not _dsp_is_all_digits(value) then
            _dsp_fail(label + " must be a non-negative integer")
        end
        if length(value) > 1 then
            if starts_with(value, "0") then
                _dsp_fail(label + " must not have leading zeros")
            end
        end
        if length(value) is DSP_U64_MAX_LENGTH then
            if _dsp_compare_digit_text(value, DSP_U64_MAX_TEXT) > 0 then
                _dsp_fail(label + " must not exceed u64")
            end
        end
        give back value
    end
    to _dsp_require_text(value, label)
        if not is_text(value) then
            _dsp_fail(label + " must be text")
        end
        give back value
    end
    to _dsp_require_whole(value, label)
        if not is_number(value) then
            _dsp_fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            _dsp_fail(label + " must be a whole number")
        end
        if value < 0 then
            _dsp_fail(label + " must not be negative")
        end
        if value > to_number(DSP_SAFE_INTEGER_MAX_TEXT) then
            _dsp_fail(label + " must not exceed 9007199254740991; use a *_text component field for larger values")
        end
        give back value
    end
    to _dsp_whole_component_text(value, label)
        set dsp_wct_value to _dsp_require_whole(value, label)
        give back to_text(dsp_wct_value)
    end
    to _dsp_parse_numeric_component(value, label)
        give back _dsp_require_u64_digits(value, label)
    end
    to _dsp_validate_identifier(value, label)
        if length(value) is 0 then
            _dsp_fail(label + " must not be empty")
        end
        set dsp_identifier_data to bytes.from_text(value)
        set dsp_identifier_total to length(dsp_identifier_data)
        set dsp_identifier_index to 0
        while dsp_identifier_index < dsp_identifier_total
            if not _dsp_is_identifier_byte(dsp_identifier_data[dsp_identifier_index]) then
                _dsp_fail(label + " must contain only ASCII letters, digits, or hyphens")
            end
            set dsp_identifier_index to dsp_identifier_index + 1
        end
        give back value
    end
    to _dsp_parse_prerelease(value)
        set dsp_prerelease_parts to text.split(value, ".")
        if length(dsp_prerelease_parts) > DSP_MAX_IDENTIFIERS then
            _dsp_fail("prerelease must not have more than 1024 identifiers")
        end
        set dsp_prerelease_texts to []
        set dsp_prerelease_values to []
        set dsp_prerelease_numeric to []
        set dsp_prerelease_bytes to []
        for each dsp_prerelease_part in dsp_prerelease_parts
            if dsp_prerelease_part is "" then
                _dsp_fail("prerelease identifiers must not be empty")
            end
            _dsp_validate_identifier(dsp_prerelease_part, "prerelease identifier")
            append("dsp_prerelease_bytes", bytes.from_text(dsp_prerelease_part))
            if _dsp_is_all_digits(dsp_prerelease_part) then
                _dsp_require_u64_digits(dsp_prerelease_part, "numeric prerelease identifier")
                append("dsp_prerelease_texts", dsp_prerelease_part)
                set dsp_prerelease_id to _dsp_number_if_safe(dsp_prerelease_part)
                if dsp_prerelease_id is nothing then
                    set dsp_prerelease_id to dsp_prerelease_part
                end
                append("dsp_prerelease_values", dsp_prerelease_id)
                append("dsp_prerelease_numeric", yes)
            else
                append("dsp_prerelease_texts", dsp_prerelease_part)
                append("dsp_prerelease_values", dsp_prerelease_part)
                append("dsp_prerelease_numeric", no)
            end
        end
        give back {texts: dsp_prerelease_texts, values: dsp_prerelease_values, numeric: dsp_prerelease_numeric, bytes: dsp_prerelease_bytes}
    end
    to _dsp_parse_build(value)
        set dsp_build_parts to text.split(value, ".")
        if length(dsp_build_parts) > DSP_MAX_IDENTIFIERS then
            _dsp_fail("build metadata must not have more than 1024 identifiers")
        end
        set dsp_build_texts to []
        for each dsp_build_part in dsp_build_parts
            if dsp_build_part is "" then
                _dsp_fail("build identifiers must not be empty")
            end
            _dsp_validate_identifier(dsp_build_part, "build identifier")
            append("dsp_build_texts", dsp_build_part)
        end
        give back dsp_build_texts
    end
    to _dsp_split_version_text(work)
        set dsp_split_core_and_pre to work
        set dsp_split_build_text to ""
        set dsp_split_plus to text.index_of(work, "+")
        if dsp_split_plus is not nothing then
            set dsp_split_build_text to text.slice(work, dsp_split_plus + 1, length(work) - dsp_split_plus - 1)
            set dsp_split_core_and_pre to text.slice(work, 0, dsp_split_plus)
            if dsp_split_build_text is "" then
                _dsp_fail("build metadata must not be empty")
            end
        end
        set dsp_split_core_text to dsp_split_core_and_pre
        set dsp_split_prerelease_text to ""
        set dsp_split_dash to text.index_of(dsp_split_core_and_pre, "-")
        if dsp_split_dash is not nothing then
            set dsp_split_core_text to text.slice(dsp_split_core_and_pre, 0, dsp_split_dash)
            set dsp_split_prerelease_text to text.slice(dsp_split_core_and_pre, dsp_split_dash + 1, length(dsp_split_core_and_pre) - dsp_split_dash - 1)
            if dsp_split_prerelease_text is "" then
                _dsp_fail("prerelease identifiers must not be empty")
            end
        end
        give back {core_text: dsp_split_core_text, prerelease_text: dsp_split_prerelease_text, build_text: dsp_split_build_text}
    end
    to _dsp_parse_text(version)
        set dsp_parse_source to _dsp_require_text(version, "version")
        if length(dsp_parse_source) > DSP_MAX_VERSION_LENGTH then
            _dsp_fail("version must not exceed 4096 characters")
        end
        set dsp_parse_work to _dsp_trim_ascii(dsp_parse_source)
        while starts_with(dsp_parse_work, "=")
            set dsp_parse_work to _dsp_trim_ascii(text.slice(dsp_parse_work, 1, length(dsp_parse_work) - 1))
        end
        if starts_with(dsp_parse_work, "v") or starts_with(dsp_parse_work, "V") then
            set dsp_parse_work to _dsp_trim_ascii(text.slice(dsp_parse_work, 1, length(dsp_parse_work) - 1))
        end
        while starts_with(dsp_parse_work, "=")
            set dsp_parse_work to _dsp_trim_ascii(text.slice(dsp_parse_work, 1, length(dsp_parse_work) - 1))
        end
        if length(dsp_parse_work) is 0 then
            _dsp_fail("version must not be empty")
        end
        set dsp_parse_split to _dsp_split_version_text(dsp_parse_work)
        set dsp_parse_core_parts to text.split(dsp_parse_split.core_text, ".")
        if length(dsp_parse_core_parts) is not 3 then
            _dsp_fail("version must have major, minor, and patch components")
        end
        set dsp_parse_major_text to _dsp_parse_numeric_component(dsp_parse_core_parts[0], "major version")
        set dsp_parse_minor_text to _dsp_parse_numeric_component(dsp_parse_core_parts[1], "minor version")
        set dsp_parse_patch_text to _dsp_parse_numeric_component(dsp_parse_core_parts[2], "patch version")
        set dsp_parse_prerelease_texts to []
        set dsp_parse_prerelease_values to []
        set dsp_parse_prerelease_numeric to []
        set dsp_parse_prerelease_bytes to []
        if dsp_parse_split.prerelease_text is not "" then
            set dsp_parse_prerelease_info to _dsp_parse_prerelease(dsp_parse_split.prerelease_text)
            set dsp_parse_prerelease_texts to dsp_parse_prerelease_info.texts
            set dsp_parse_prerelease_values to dsp_parse_prerelease_info.values
            set dsp_parse_prerelease_numeric to dsp_parse_prerelease_info.numeric
            set dsp_parse_prerelease_bytes to dsp_parse_prerelease_info.bytes
        end
        set dsp_parse_build_texts to []
        if dsp_parse_split.build_text is not "" then
            set dsp_parse_build_texts to _dsp_parse_build(dsp_parse_split.build_text)
        end
        set dsp_parse_canonical to dsp_parse_major_text + "." + dsp_parse_minor_text + "." + dsp_parse_patch_text
        if dsp_parse_split.prerelease_text is not "" then
            set dsp_parse_canonical to dsp_parse_canonical + "-" + dsp_parse_split.prerelease_text
        end
        if dsp_parse_split.build_text is not "" then
            set dsp_parse_canonical to dsp_parse_canonical + "+" + dsp_parse_split.build_text
        end
        give back {major: _dsp_number_if_safe(dsp_parse_major_text), minor: _dsp_number_if_safe(dsp_parse_minor_text), patch: _dsp_number_if_safe(dsp_parse_patch_text), major_text: dsp_parse_major_text, minor_text: dsp_parse_minor_text, patch_text: dsp_parse_patch_text, prerelease: dsp_parse_prerelease_texts, prerelease_ids: dsp_parse_prerelease_values, prerelease_numeric: dsp_parse_prerelease_numeric, prerelease_bytes: dsp_parse_prerelease_bytes, prerelease_text: dsp_parse_split.prerelease_text, build: dsp_parse_build_texts, build_text: dsp_parse_split.build_text, original: dsp_parse_source, text: dsp_parse_canonical, version: dsp_parse_canonical}
    end
    to _dsp_record_join_identifiers(items, label)
        if length(items) > DSP_MAX_IDENTIFIERS then
            _dsp_fail(label + " must not have more than 1024 identifiers")
        end
        set dsp_rji_parts to []
        set dsp_rji_chars to 0
        for each dsp_rji_item in items
            if is_number(dsp_rji_item) then
                set dsp_rji_text to _dsp_whole_component_text(dsp_rji_item, label)
            else if is_text(dsp_rji_item) then
                set dsp_rji_text to dsp_rji_item
            else
                _dsp_fail(label + " identifiers must be text or numbers")
            end
            if dsp_rji_text is "" then
                _dsp_fail(label + " identifiers must not be empty")
            end
            if text.index_of(dsp_rji_text, ".") is not nothing then
                _dsp_fail(label + " list entries must be single identifiers")
            end
            if length(dsp_rji_parts) > 0 then
                set dsp_rji_chars to dsp_rji_chars + 1
            end
            set dsp_rji_chars to dsp_rji_chars + length(dsp_rji_text)
            if dsp_rji_chars > DSP_MAX_VERSION_LENGTH then
                _dsp_fail(label + " must not exceed 4096 characters")
            end
            append("dsp_rji_parts", dsp_rji_text)
        end
        give back text.join(dsp_rji_parts, ".")
    end
    to _dsp_record_prerelease(value)
        if "prerelease_text" is in keys(value) then
            if value.prerelease_text is not nothing and value.prerelease_text is not "" then
                set dsp_rp_text to _dsp_require_text(value.prerelease_text, "version prerelease_text")
                _dsp_parse_prerelease(dsp_rp_text)
                give back dsp_rp_text
            end
        end
        if "prerelease" is in keys(value) then
            if is_text(value.prerelease) then
                if value.prerelease is "" then
                    give back ""
                end
                _dsp_parse_prerelease(value.prerelease)
                give back value.prerelease
            end
            if is_list(value.prerelease) then
                set dsp_rp_joined to _dsp_record_join_identifiers(value.prerelease, "version prerelease")
                if dsp_rp_joined is not "" then
                    _dsp_parse_prerelease(dsp_rp_joined)
                end
                give back dsp_rp_joined
            end
            if value.prerelease is not nothing then
                _dsp_fail("version prerelease must be text, a list, or null")
            end
        end
        give back ""
    end
    to _dsp_record_build(value)
        if "build_text" is in keys(value) then
            if value.build_text is not nothing and value.build_text is not "" then
                set dsp_rb_text to _dsp_require_text(value.build_text, "version build_text")
                _dsp_parse_build(dsp_rb_text)
                give back dsp_rb_text
            end
        end
        if "build" is in keys(value) then
            if is_text(value.build) then
                if value.build is "" then
                    give back ""
                end
                _dsp_parse_build(value.build)
                give back value.build
            end
            if is_list(value.build) then
                set dsp_rb_joined to _dsp_record_join_identifiers(value.build, "version build")
                if dsp_rb_joined is not "" then
                    _dsp_parse_build(dsp_rb_joined)
                end
                give back dsp_rb_joined
            end
            if value.build is not nothing then
                _dsp_fail("version build must be text, a list, or null")
            end
        end
        give back ""
    end
    to _dsp_record_component_text(value, field_name, label)
        set dsp_rc_text_name to field_name + "_text"
        if dsp_rc_text_name is in keys(value) then
            set dsp_rc_text_value to collections.field(value, dsp_rc_text_name)
            if dsp_rc_text_value is not nothing and dsp_rc_text_value is not "" then
                set dsp_rc_text to _dsp_require_text(dsp_rc_text_value, label + " text")
                give back _dsp_require_u64_digits(dsp_rc_text, label)
            end
        end
        if not (field_name is in keys(value)) then
            _dsp_fail("version record must have a " + field_name + " or " + dsp_rc_text_name + " field")
        end
        give back _dsp_whole_component_text(collections.field(value, field_name), label)
    end
    to _dsp_record_to_version(value)
        set dsp_record_major to _dsp_record_component_text(value, "major", "version major")
        set dsp_record_minor to _dsp_record_component_text(value, "minor", "version minor")
        set dsp_record_patch to _dsp_record_component_text(value, "patch", "version patch")
        set dsp_record_prerelease to _dsp_record_prerelease(value)
        set dsp_record_build to _dsp_record_build(value)
        set dsp_record_text to dsp_record_major + "." + dsp_record_minor + "." + dsp_record_patch
        if dsp_record_prerelease is not "" then
            set dsp_record_text to dsp_record_text + "-" + dsp_record_prerelease
        end
        if dsp_record_build is not "" then
            set dsp_record_text to dsp_record_text + "+" + dsp_record_build
        end
        give back _dsp_parse_text(dsp_record_text)
    end
    to _dsp_record_as_version(value)
        if "text" is in keys(value) then
            set dsp_rav_text to collections.field(value, "text")
            if not is_text(dsp_rav_text) then
                _dsp_fail("version text must be text")
            end
            if dsp_rav_text is not "" then
                give back _dsp_parse_text(dsp_rav_text)
            end
        end
        give back _dsp_record_to_version(value)
    end
    to _dsp_as_version(value)
        if is_record(value) then
            give back _dsp_record_as_version(value)
        end
        give back _dsp_parse_text(value)
    end
    to _dsp_compare_numbers(left, right)
        if left < right then
            give back -1
        end
        if left > right then
            give back 1
        end
        give back 0
    end
    to _dsp_compare_byte_lists(left, right)
        set dsp_compare_text_index to 0
        set dsp_compare_text_limit to length(left)
        if length(right) < dsp_compare_text_limit then
            set dsp_compare_text_limit to length(right)
        end
        while dsp_compare_text_index < dsp_compare_text_limit
            set dsp_compare_text_left to left[dsp_compare_text_index]
            set dsp_compare_text_right to right[dsp_compare_text_index]
            if dsp_compare_text_left < dsp_compare_text_right then
                give back -1
            end
            if dsp_compare_text_left > dsp_compare_text_right then
                give back 1
            end
            set dsp_compare_text_index to dsp_compare_text_index + 1
        end
        give back _dsp_compare_numbers(length(left), length(right))
    end
    to _dsp_compare_text(left, right)
        give back _dsp_compare_byte_lists(bytes.from_text(left), bytes.from_text(right))
    end
    to _dsp_compare_prerelease(left, right, left_numeric, right_numeric, left_bytes, right_bytes)
        set dsp_cp_limit to length(left)
        if length(right) < dsp_cp_limit then
            set dsp_cp_limit to length(right)
        end
        set dsp_cp_index to 0
        while dsp_cp_index < dsp_cp_limit
            set dsp_cp_left to left[dsp_cp_index]
            set dsp_cp_right to right[dsp_cp_index]
            set dsp_cp_left_number to left_numeric[dsp_cp_index]
            set dsp_cp_right_number to right_numeric[dsp_cp_index]
            if dsp_cp_left_number and dsp_cp_right_number then
                set dsp_cp_order to _dsp_compare_digit_text(dsp_cp_left, dsp_cp_right)
                if dsp_cp_order is not 0 then
                    give back dsp_cp_order
                end
            else if dsp_cp_left_number then
                give back -1
            else if dsp_cp_right_number then
                give back 1
            else
                set dsp_cp_order to _dsp_compare_byte_lists(left_bytes[dsp_cp_index], right_bytes[dsp_cp_index])
                if dsp_cp_order is not 0 then
                    give back dsp_cp_order
                end
            end
            set dsp_cp_index to dsp_cp_index + 1
        end
        give back _dsp_compare_numbers(length(left), length(right))
    end
    to _dsp_compare_versions(first, second)
        set dsp_compare_core to _dsp_compare_digit_text(first.major_text, second.major_text)
        if dsp_compare_core is not 0 then
            give back dsp_compare_core
        end
        set dsp_compare_core to _dsp_compare_digit_text(first.minor_text, second.minor_text)
        if dsp_compare_core is not 0 then
            give back dsp_compare_core
        end
        set dsp_compare_core to _dsp_compare_digit_text(first.patch_text, second.patch_text)
        if dsp_compare_core is not 0 then
            give back dsp_compare_core
        end
        set dsp_compare_first_has_prerelease to length(first.prerelease) > 0
        set dsp_compare_second_has_prerelease to length(second.prerelease) > 0
        if not dsp_compare_first_has_prerelease and not dsp_compare_second_has_prerelease then
            give back 0
        end
        if not dsp_compare_first_has_prerelease then
            give back 1
        end
        if not dsp_compare_second_has_prerelease then
            give back -1
        end
        give back _dsp_compare_prerelease(first.prerelease, second.prerelease, first.prerelease_numeric, second.prerelease_numeric, first.prerelease_bytes, second.prerelease_bytes)
    end
    to _dsp_partial_component(parts, position, label)
        if position >= length(parts) then
            give back nothing
        end
        set dsp_partial_part to _dsp_trim_ascii(parts[position])
        if dsp_partial_part is "" then
            _dsp_fail(label + " must not be empty")
        end
        if dsp_partial_part is "x" or dsp_partial_part is "X" or dsp_partial_part is "*" then
            give back nothing
        end
        give back _dsp_require_u64_digits(dsp_partial_part, label)
    end
    to _dsp_any_partial()
        give back {major: nothing, minor: nothing, patch: nothing, prerelease: [], prerelease_ids: [], prerelease_numeric: [], prerelease_text: "", build: [], build_text: ""}
    end
    to _dsp_parse_partial(value, label)
        set dsp_partial_source to _dsp_require_text(value, label)
        if length(dsp_partial_source) > DSP_MAX_VERSION_LENGTH then
            _dsp_fail(label + " must not exceed 4096 characters")
        end
        set dsp_partial_work to _dsp_trim_ascii(dsp_partial_source)
        set dsp_partial_had_source to length(dsp_partial_work) > 0
        while starts_with(dsp_partial_work, "=")
            set dsp_partial_work to _dsp_trim_ascii(text.slice(dsp_partial_work, 1, length(dsp_partial_work) - 1))
        end
        if starts_with(dsp_partial_work, "v") or starts_with(dsp_partial_work, "V") then
            set dsp_partial_work to _dsp_trim_ascii(text.slice(dsp_partial_work, 1, length(dsp_partial_work) - 1))
        end
        while starts_with(dsp_partial_work, "=")
            set dsp_partial_work to _dsp_trim_ascii(text.slice(dsp_partial_work, 1, length(dsp_partial_work) - 1))
        end
        if length(dsp_partial_work) is 0 then
            if dsp_partial_had_source then
                _dsp_fail(label + " must include a version")
            end
            give back _dsp_any_partial()
        end
        set dsp_partial_split to _dsp_split_version_text(dsp_partial_work)
        set dsp_partial_core_parts to text.split(dsp_partial_split.core_text, ".")
        if length(dsp_partial_core_parts) > 3 then
            _dsp_fail(label + " has too many core components")
        end
        set dsp_partial_major to _dsp_partial_component(dsp_partial_core_parts, 0, label + " major")
        set dsp_partial_minor to _dsp_partial_component(dsp_partial_core_parts, 1, label + " minor")
        set dsp_partial_patch to _dsp_partial_component(dsp_partial_core_parts, 2, label + " patch")
        if dsp_partial_major is nothing then
            if dsp_partial_minor is not nothing or dsp_partial_patch is not nothing then
                _dsp_fail(label + " wildcard must not be followed by concrete components")
            end
        else if dsp_partial_minor is nothing then
            if dsp_partial_patch is not nothing then
                _dsp_fail(label + " wildcard must not be followed by concrete components")
            end
        end
        set dsp_partial_prerelease_texts to []
        set dsp_partial_prerelease_values to []
        set dsp_partial_prerelease_numeric to []
        if dsp_partial_split.prerelease_text is not "" then
            if dsp_partial_major is nothing or dsp_partial_minor is nothing or dsp_partial_patch is nothing then
                _dsp_fail(label + " prerelease requires major, minor, and patch")
            end
            set dsp_partial_prerelease_info to _dsp_parse_prerelease(dsp_partial_split.prerelease_text)
            set dsp_partial_prerelease_texts to dsp_partial_prerelease_info.texts
            set dsp_partial_prerelease_values to dsp_partial_prerelease_info.values
            set dsp_partial_prerelease_numeric to dsp_partial_prerelease_info.numeric
        end
        set dsp_partial_build_texts to []
        if dsp_partial_split.build_text is not "" then
            set dsp_partial_build_texts to _dsp_parse_build(dsp_partial_split.build_text)
        end
        give back {major: dsp_partial_major, minor: dsp_partial_minor, patch: dsp_partial_patch, prerelease: dsp_partial_prerelease_texts, prerelease_ids: dsp_partial_prerelease_values, prerelease_numeric: dsp_partial_prerelease_numeric, prerelease_text: dsp_partial_split.prerelease_text, build: dsp_partial_build_texts, build_text: dsp_partial_split.build_text}
    end
    to _dsp_partial_is_any(partial)
        if partial.major is nothing then
            give back yes
        end
        give back no
    end
    to _dsp_partial_is_full(partial)
        if partial.major is nothing or partial.minor is nothing or partial.patch is nothing then
            give back no
        end
        give back yes
    end
    to _dsp_component_is_zero(value)
        if value is "0" then
            give back yes
        end
        give back no
    end
    to _dsp_increment_text(value)
        set dsp_increment_result to ""
        set dsp_increment_carry to 1
        set dsp_increment_index to length(value) - 1
        while dsp_increment_index >= 0
            set dsp_increment_digit to text.index_of("0123456789", text.slice(value, dsp_increment_index, 1))
            set dsp_increment_sum to dsp_increment_digit + dsp_increment_carry
            if dsp_increment_sum >= 10 then
                set dsp_increment_sum to dsp_increment_sum - 10
                set dsp_increment_carry to 1
            else
                set dsp_increment_carry to 0
            end
            set dsp_increment_result to text.slice("0123456789", dsp_increment_sum, 1) + dsp_increment_result
            set dsp_increment_index to dsp_increment_index - 1
        end
        if dsp_increment_carry is 1 then
            set dsp_increment_result to "1" + dsp_increment_result
        end
        give back dsp_increment_result
    end
    to _dsp_version_text(major, minor, patch, prerelease_text)
        set dsp_version_text_value to major + "." + minor + "." + patch
        if prerelease_text is not "" then
            set dsp_version_text_value to dsp_version_text_value + "-" + prerelease_text
        end
        give back dsp_version_text_value
    end
    to _dsp_full_version(major, minor, patch, prerelease_text)
        give back _dsp_parse_text(_dsp_version_text(major, minor, patch, prerelease_text))
    end
    to _dsp_comparator(op, major, minor, patch, prerelease_text)
        give back {op: op, version: _dsp_full_version(major, minor, patch, prerelease_text)}
    end
    to _dsp_lower_bound(op, partial)
        if partial.major is nothing then
            give back nothing
        end
        set dsp_lower_minor to partial.minor
        if dsp_lower_minor is nothing then
            set dsp_lower_minor to "0"
        end
        set dsp_lower_patch to partial.patch
        if dsp_lower_patch is nothing then
            set dsp_lower_patch to "0"
        end
        set dsp_lower_prerelease to ""
        if _dsp_partial_is_full(partial) then
            set dsp_lower_prerelease to partial.prerelease_text
        else if op is "<" then
            set dsp_lower_prerelease to "0"
        end
        give back _dsp_comparator(op, partial.major, dsp_lower_minor, dsp_lower_patch, dsp_lower_prerelease)
    end
    to _dsp_bound_prerelease(op)
        if op is "<" then
            give back "0"
        end
        give back ""
    end
    to _dsp_impossible_comparator()
        give back {op: "impossible", version: _dsp_full_version("0", "0", "0", "")}
    end
    to _dsp_never_comparator()
        give back {op: "never", version: _dsp_full_version("0", "0", "0", "")}
    end
    to _dsp_append_comparator(result, comparator)
        if comparator is nothing then
            give back result
        end
        give back push(result, comparator)
    end
    to _dsp_next_major_comparator(op, major)
        if major is DSP_U64_MAX_TEXT then
            if op is ">=" then
                give back _dsp_never_comparator()
            end
            give back nothing
        end
        give back _dsp_comparator(op, _dsp_increment_text(major), "0", "0", _dsp_bound_prerelease(op))
    end
    to _dsp_next_minor_comparator(op, major, minor)
        if minor is not DSP_U64_MAX_TEXT then
            give back _dsp_comparator(op, major, _dsp_increment_text(minor), "0", _dsp_bound_prerelease(op))
        end
        if major is DSP_U64_MAX_TEXT then
            if op is ">=" then
                give back _dsp_never_comparator()
            end
            give back nothing
        end
        give back _dsp_comparator(op, _dsp_increment_text(major), "0", "0", _dsp_bound_prerelease(op))
    end
    to _dsp_next_patch_comparator(op, major, minor, patch)
        if patch is not DSP_U64_MAX_TEXT then
            give back _dsp_comparator(op, major, minor, _dsp_increment_text(patch), _dsp_bound_prerelease(op))
        end
        if minor is not DSP_U64_MAX_TEXT then
            give back _dsp_comparator(op, major, _dsp_increment_text(minor), "0", _dsp_bound_prerelease(op))
        end
        if major is DSP_U64_MAX_TEXT then
            if op is ">=" then
                give back _dsp_never_comparator()
            end
            give back nothing
        end
        give back _dsp_comparator(op, _dsp_increment_text(major), "0", "0", _dsp_bound_prerelease(op))
    end
    to _dsp_expand_comparator(op, partial)
        if _dsp_partial_is_any(partial) then
            if op is ">" or op is "<" then
                give back [_dsp_impossible_comparator()]
            end
            give back []
        end
        if op is "" or op is "=" then
            if _dsp_partial_is_full(partial) then
                give back [_dsp_comparator("=", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set dsp_expand_result to []
            set dsp_expand_lower to _dsp_lower_bound(">=", partial)
            if dsp_expand_lower is not nothing then
                set dsp_expand_result to push(dsp_expand_result, dsp_expand_lower)
            end
            if partial.minor is nothing then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_major_comparator("<", partial.major))
            else
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back dsp_expand_result
        end
        if op is ">=" then
            set dsp_expand_lower to _dsp_lower_bound(">=", partial)
            if dsp_expand_lower is nothing then
                give back []
            end
            give back [dsp_expand_lower]
        end
        if op is ">" then
            if _dsp_partial_is_full(partial) then
                give back [_dsp_comparator(">", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set dsp_expand_result to []
            if partial.minor is nothing then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_major_comparator(">=", partial.major))
            else
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_minor_comparator(">=", partial.major, partial.minor))
            end
            give back dsp_expand_result
        end
        if op is "<" then
            if _dsp_partial_is_full(partial) then
                give back [_dsp_comparator("<", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            give back [_dsp_lower_bound("<", partial)]
        end
        if op is "<=" then
            if _dsp_partial_is_full(partial) then
                give back [_dsp_comparator("<=", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set dsp_expand_result to []
            if partial.minor is nothing then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_major_comparator("<", partial.major))
            else
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back dsp_expand_result
        end
        if op is "~" then
            set dsp_expand_result to []
            set dsp_expand_lower to _dsp_lower_bound(">=", partial)
            if dsp_expand_lower is not nothing then
                set dsp_expand_result to push(dsp_expand_result, dsp_expand_lower)
            end
            if partial.minor is nothing then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_major_comparator("<", partial.major))
            else
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back dsp_expand_result
        end
        if op is "^" then
            set dsp_expand_result to []
            set dsp_expand_lower to _dsp_lower_bound(">=", partial)
            if dsp_expand_lower is not nothing then
                set dsp_expand_result to push(dsp_expand_result, dsp_expand_lower)
            end
            if not _dsp_component_is_zero(partial.major) then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_major_comparator("<", partial.major))
            else if partial.minor is nothing then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_major_comparator("<", "0"))
            else if not _dsp_component_is_zero(partial.minor) then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_minor_comparator("<", "0", partial.minor))
            else if partial.patch is nothing then
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_minor_comparator("<", "0", "0"))
            else
                set dsp_expand_result to _dsp_append_comparator(dsp_expand_result, _dsp_next_patch_comparator("<", "0", "0", partial.patch))
            end
            give back dsp_expand_result
        end
        _dsp_fail("unknown range operator '" + op + "'")
        give back []
    end
    to _dsp_expand_hyphen(left_text, right_text)
        set dsp_hyphen_result to []
        set dsp_hyphen_left to _dsp_parse_partial(left_text, "hyphen range lower bound")
        if not _dsp_partial_is_any(dsp_hyphen_left) then
            set dsp_hyphen_lower to _dsp_lower_bound(">=", dsp_hyphen_left)
            if dsp_hyphen_lower is not nothing then
                set dsp_hyphen_result to push(dsp_hyphen_result, dsp_hyphen_lower)
            end
        end
        set dsp_hyphen_right to _dsp_parse_partial(right_text, "hyphen range upper bound")
        if not _dsp_partial_is_any(dsp_hyphen_right) then
            if _dsp_partial_is_full(dsp_hyphen_right) then
                set dsp_hyphen_result to push(dsp_hyphen_result, _dsp_comparator("<=", dsp_hyphen_right.major, dsp_hyphen_right.minor, dsp_hyphen_right.patch, dsp_hyphen_right.prerelease_text))
            else if dsp_hyphen_right.minor is nothing then
                set dsp_hyphen_result to _dsp_append_comparator(dsp_hyphen_result, _dsp_next_major_comparator("<", dsp_hyphen_right.major))
            else
                set dsp_hyphen_result to _dsp_append_comparator(dsp_hyphen_result, _dsp_next_minor_comparator("<", dsp_hyphen_right.major, dsp_hyphen_right.minor))
            end
        end
        give back dsp_hyphen_result
    end
    to _dsp_parse_comparator_token(token)
        set dsp_token_op to ""
        set dsp_token_body to token
        if starts_with(token, ">=") then
            set dsp_token_op to ">="
            set dsp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "<=") then
            set dsp_token_op to "<="
            set dsp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "==") then
            set dsp_token_op to "="
            set dsp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, ">") then
            set dsp_token_op to ">"
            set dsp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "<") then
            set dsp_token_op to "<"
            set dsp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "~>") then
            set dsp_token_op to "~"
            set dsp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "~") then
            set dsp_token_op to "~"
            set dsp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "^") then
            set dsp_token_op to "^"
            set dsp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "=") then
            set dsp_token_op to "="
            set dsp_token_body to text.slice(token, 1, length(token) - 1)
        end
        set dsp_token_body to _dsp_trim_ascii(dsp_token_body)
        if length(dsp_token_body) > 0 then
            set dsp_token_body_bytes to bytes.from_text(dsp_token_body)
            if _dsp_is_operator_byte(dsp_token_body_bytes[0]) then
                _dsp_fail("range comparator '" + _dsp_error_token(token) + "' has an invalid operator")
            end
        end
        if length(dsp_token_body) is 0 then
            if dsp_token_op is "" then
                give back []
            end
            _dsp_fail("range comparator '" + _dsp_error_token(token) + "' is missing a version")
        end
        set dsp_token_partial to _dsp_parse_partial(dsp_token_body, "range comparator version")
        give back _dsp_expand_comparator(dsp_token_op, dsp_token_partial)
    end
    to _dsp_parse_comparator_set(part)
        set dsp_set_trimmed to _dsp_normalize_whitespace(part)
        if length(dsp_set_trimmed) is 0 then
            give back []
        end
        if dsp_set_trimmed is "*" or dsp_set_trimmed is "x" or dsp_set_trimmed is "X" then
            give back []
        end
        set dsp_set_hyphen_parts to text.split(dsp_set_trimmed, " - ")
        if length(dsp_set_hyphen_parts) > 1 then
            if length(dsp_set_hyphen_parts) is not 2 then
                _dsp_fail("range may contain only one hyphen range")
            end
            give back _dsp_expand_hyphen(dsp_set_hyphen_parts[0], dsp_set_hyphen_parts[1])
        end
        set dsp_set_tokens to []
        for each dsp_set_raw_token in text.split(dsp_set_trimmed, " ")
            set dsp_set_token to _dsp_trim_ascii(dsp_set_raw_token)
            if length(dsp_set_token) > 0 then
                set dsp_set_tokens to push(dsp_set_tokens, dsp_set_token)
            end
        end
        if length(dsp_set_tokens) > DSP_MAX_COMPARATORS then
            _dsp_fail("range must not contain more than 1024 tokens")
        end
        set dsp_set_result to []
        set dsp_set_index to 0
        while dsp_set_index < length(dsp_set_tokens)
            set dsp_set_token to dsp_set_tokens[dsp_set_index]
            if dsp_set_token is ">" or dsp_set_token is ">=" or dsp_set_token is "<" or dsp_set_token is "<=" or dsp_set_token is "=" or dsp_set_token is "==" or dsp_set_token is "~" or dsp_set_token is "~>" or dsp_set_token is "^" then
                if dsp_set_index + 1 < length(dsp_set_tokens) then
                    set dsp_set_token to dsp_set_token + dsp_set_tokens[dsp_set_index + 1]
                    set dsp_set_index to dsp_set_index + 1
                end
            end
            set dsp_set_expanded to _dsp_parse_comparator_token(dsp_set_token)
            for each dsp_set_comparator in dsp_set_expanded
                set dsp_set_result to push(dsp_set_result, dsp_set_comparator)
            end
            set dsp_set_index to dsp_set_index + 1
        end
        if length(dsp_set_result) > DSP_MAX_COMPARATORS then
            _dsp_fail("range must not contain more than 1024 comparators")
        end
        give back dsp_set_result
    end
    to _dsp_check_comparator_set(comparators)
        set dsp_check_lower to nothing
        set dsp_check_upper to nothing
        set dsp_check_equality to nothing
        for each dsp_check_comparator in comparators
            if dsp_check_comparator.op is "impossible" then
                _dsp_fail("range is contradictory")
            end
            if dsp_check_comparator.op is "=" then
                if dsp_check_equality is nothing then
                    set dsp_check_equality to dsp_check_comparator.version
                else if _dsp_compare_versions(dsp_check_equality, dsp_check_comparator.version) is not 0 then
                    _dsp_fail("range is contradictory")
                end
            else if dsp_check_comparator.op is ">" or dsp_check_comparator.op is ">=" then
                set dsp_check_inclusive to dsp_check_comparator.op is ">="
                if dsp_check_lower is nothing then
                    set dsp_check_lower to {version: dsp_check_comparator.version, inclusive: dsp_check_inclusive}
                else
                    set dsp_check_order to _dsp_compare_versions(dsp_check_comparator.version, dsp_check_lower.version)
                    if dsp_check_order > 0 then
                        set dsp_check_lower to {version: dsp_check_comparator.version, inclusive: dsp_check_inclusive}
                    else if dsp_check_order is 0 then
                        if dsp_check_inclusive is no then
                            set dsp_check_lower to {version: dsp_check_comparator.version, inclusive: no}
                        end
                    end
                end
            else if dsp_check_comparator.op is "<" or dsp_check_comparator.op is "<=" then
                set dsp_check_inclusive to dsp_check_comparator.op is "<="
                if dsp_check_upper is nothing then
                    set dsp_check_upper to {version: dsp_check_comparator.version, inclusive: dsp_check_inclusive}
                else
                    set dsp_check_order to _dsp_compare_versions(dsp_check_comparator.version, dsp_check_upper.version)
                    if dsp_check_order < 0 then
                        set dsp_check_upper to {version: dsp_check_comparator.version, inclusive: dsp_check_inclusive}
                    else if dsp_check_order is 0 then
                        if dsp_check_inclusive is no then
                            set dsp_check_upper to {version: dsp_check_comparator.version, inclusive: no}
                        end
                    end
                end
            else
                if dsp_check_comparator.op is not "never" then
                    _dsp_fail("unknown comparator operator '" + dsp_check_comparator.op + "'")
                end
            end
        end
        if dsp_check_equality is not nothing then
            if dsp_check_lower is not nothing then
                set dsp_check_order to _dsp_compare_versions(dsp_check_equality, dsp_check_lower.version)
                if dsp_check_order < 0 then
                    _dsp_fail("range is contradictory")
                end
                if dsp_check_order is 0 and dsp_check_lower.inclusive is no then
                    _dsp_fail("range is contradictory")
                end
            end
            if dsp_check_upper is not nothing then
                set dsp_check_order to _dsp_compare_versions(dsp_check_equality, dsp_check_upper.version)
                if dsp_check_order > 0 then
                    _dsp_fail("range is contradictory")
                end
                if dsp_check_order is 0 and dsp_check_upper.inclusive is no then
                    _dsp_fail("range is contradictory")
                end
            end
            give back nothing
        end
        if dsp_check_lower is not nothing and dsp_check_upper is not nothing then
            set dsp_check_order to _dsp_compare_versions(dsp_check_lower.version, dsp_check_upper.version)
            if dsp_check_order > 0 then
                _dsp_fail("range is contradictory")
            end
            if dsp_check_order is 0 then
                if dsp_check_lower.inclusive is no or dsp_check_upper.inclusive is no then
                    _dsp_fail("range is contradictory")
                end
            end
        end
        give back nothing
    end
    to _dsp_branch_is_consistent(comparators)
        try
            _dsp_check_comparator_set(comparators)
            give back yes
        catch problem
            give back no
        end
    end
    to _dsp_parse_range(range)
        set dsp_range_text to _dsp_require_text(range, "range")
        if length(dsp_range_text) > DSP_MAX_RANGE_LENGTH then
            _dsp_fail("range must not exceed 16384 characters")
        end
        set dsp_range_trimmed to _dsp_normalize_whitespace(dsp_range_text)
        if length(dsp_range_trimmed) is 0 then
            give back [[]]
        end
        set dsp_range_parts to text.split(dsp_range_trimmed, "||")
        if length(dsp_range_parts) is 1 then
            set dsp_range_set to _dsp_parse_comparator_set(dsp_range_parts[0])
            _dsp_check_comparator_set(dsp_range_set)
            give back [dsp_range_set]
        end
        set dsp_range_sets to []
        set dsp_range_comparator_count to 0
        for each dsp_range_part in dsp_range_parts
            set dsp_range_set to _dsp_parse_comparator_set(dsp_range_part)
            set dsp_range_comparator_count to dsp_range_comparator_count + length(dsp_range_set)
            if dsp_range_comparator_count > DSP_MAX_COMPARATORS then
                _dsp_fail("range must not contain more than 1024 comparators")
            end
            if _dsp_branch_is_consistent(dsp_range_set) then
                append("dsp_range_sets", dsp_range_set)
            end
        end
        if length(dsp_range_sets) is 0 then
            _dsp_fail("range is contradictory")
        end
        for each dsp_range_any_set in dsp_range_sets
            if length(dsp_range_any_set) is 0 then
                give back [[]]
            end
        end
        give back dsp_range_sets
    end
    to _dsp_comparator_matches(version, comparator)
        if comparator.op is "impossible" or comparator.op is "never" then
            give back no
        end
        set dsp_match_order to _dsp_compare_versions(version, comparator.version)
        if comparator.op is "=" then
            if dsp_match_order is 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is ">" then
            if dsp_match_order > 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is ">=" then
            if dsp_match_order >= 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is "<" then
            if dsp_match_order < 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is "<=" then
            if dsp_match_order <= 0 then
                give back yes
            end
            give back no
        end
        _dsp_fail("unknown comparator operator '" + comparator.op + "'")
        give back no
    end
    to _dsp_set_allows_prerelease(version, comparator_set)
        if length(version.prerelease) is 0 then
            give back yes
        end
        for each dsp_allow_comparator in comparator_set
            if dsp_allow_comparator.op is not "impossible" and dsp_allow_comparator.op is not "never" then
                if length(dsp_allow_comparator.version.prerelease) > 0 then
                    if _dsp_compare_digit_text(dsp_allow_comparator.version.major_text, version.major_text) is 0 and _dsp_compare_digit_text(dsp_allow_comparator.version.minor_text, version.minor_text) is 0 and _dsp_compare_digit_text(dsp_allow_comparator.version.patch_text, version.patch_text) is 0 then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to _dsp_set_matches(version, comparator_set)
        for each dsp_set_comparator in comparator_set
            if not _dsp_comparator_matches(version, dsp_set_comparator) then
                give back no
            end
        end
        if not _dsp_set_allows_prerelease(version, comparator_set) then
            give back no
        end
        give back yes
    end
    to semver_parse(version)
        if is_record(version) then
            give back _dsp_record_as_version(version)
        end
        give back _dsp_parse_text(version)
    end
    to semver_compare(first, second)
        set dsp_compare_first to _dsp_as_version(first)
        set dsp_compare_second to _dsp_as_version(second)
        give back _dsp_compare_versions(dsp_compare_first, dsp_compare_second)
    end
    to semver_satisfies(version, range)
        set dsp_satisfies_version to _dsp_as_version(version)
        set dsp_satisfies_sets to _dsp_parse_range(range)
        for each dsp_satisfies_set in dsp_satisfies_sets
            if _dsp_set_matches(dsp_satisfies_version, dsp_satisfies_set) then
                give back yes
            end
        end
        give back no
    end
    to semver_is_valid(version)
        set dsp_valid_result to yes
        try
            _dsp_as_version(version)
        catch problem
            set dsp_valid_result to no
        end
        give back dsp_valid_result
    end
    to _dsp_merge_sort_versions(items)
        set dsp_msv_count to length(items)
        if dsp_msv_count <= 1 then
            give back items
        end
        set dsp_msv_current to items
        set dsp_msv_width to 1
        while dsp_msv_width < dsp_msv_count
            set dsp_msv_next to []
            set dsp_msv_start to 0
            while dsp_msv_start < dsp_msv_count
                set dsp_msv_middle to dsp_msv_start + dsp_msv_width
                if dsp_msv_middle > dsp_msv_count then
                    set dsp_msv_middle to dsp_msv_count
                end
                set dsp_msv_end to dsp_msv_start + dsp_msv_width * 2
                if dsp_msv_end > dsp_msv_count then
                    set dsp_msv_end to dsp_msv_count
                end
                set dsp_msv_left_index to dsp_msv_start
                set dsp_msv_right_index to dsp_msv_middle
                while dsp_msv_left_index < dsp_msv_middle and dsp_msv_right_index < dsp_msv_end
                    if _dsp_compare_versions(dsp_msv_current[dsp_msv_left_index], dsp_msv_current[dsp_msv_right_index]) <= 0 then
                        append("dsp_msv_next", dsp_msv_current[dsp_msv_left_index])
                        set dsp_msv_left_index to dsp_msv_left_index + 1
                    else
                        append("dsp_msv_next", dsp_msv_current[dsp_msv_right_index])
                        set dsp_msv_right_index to dsp_msv_right_index + 1
                    end
                end
                while dsp_msv_left_index < dsp_msv_middle
                    append("dsp_msv_next", dsp_msv_current[dsp_msv_left_index])
                    set dsp_msv_left_index to dsp_msv_left_index + 1
                end
                while dsp_msv_right_index < dsp_msv_end
                    append("dsp_msv_next", dsp_msv_current[dsp_msv_right_index])
                    set dsp_msv_right_index to dsp_msv_right_index + 1
                end
                set dsp_msv_start to dsp_msv_end
            end
            set dsp_msv_current to dsp_msv_next
            set dsp_msv_width to dsp_msv_width * 2
        end
        give back dsp_msv_current
    end
    to _dsp_input_cost(value)
        if is_text(value) then
            give back length(value)
        end
        if not is_record(value) then
            give back 0
        end
        set dsp_ic_cost to 0
        for each dsp_ic_field in ["text", "original", "major_text", "minor_text", "patch_text", "prerelease_text", "build_text"]
            if dsp_ic_field is in keys(value) then
                set dsp_ic_field_value to collections.field(value, dsp_ic_field)
                if is_text(dsp_ic_field_value) then
                    set dsp_ic_cost to dsp_ic_cost + length(dsp_ic_field_value)
                end
            end
        end
        for each dsp_ic_list_name in ["prerelease", "build"]
            if dsp_ic_list_name is in keys(value) then
                set dsp_ic_list_value to collections.field(value, dsp_ic_list_name)
                if is_list(dsp_ic_list_value) then
                    set dsp_ic_cost to dsp_ic_cost + length(dsp_ic_list_value)
                    for each dsp_ic_item in dsp_ic_list_value
                        if is_text(dsp_ic_item) then
                            set dsp_ic_cost to dsp_ic_cost + length(dsp_ic_item)
                        else if is_number(dsp_ic_item) then
                            set dsp_ic_cost to dsp_ic_cost + length(to_text(dsp_ic_item))
                        else
                            set dsp_ic_cost to dsp_ic_cost + 1
                        end
                    end
                end
            end
        end
        give back dsp_ic_cost
    end
    to _dsp_check_version_list_budget(versions)
        if length(versions) > DSP_MAX_VERSION_LIST then
            _dsp_fail("versions must not contain more than " + to_text(DSP_MAX_VERSION_LIST) + " entries")
        end
        set dsp_vlb_total to 0
        for each dsp_vlb_value in versions
            set dsp_vlb_total to dsp_vlb_total + _dsp_input_cost(dsp_vlb_value)
            if dsp_vlb_total > DSP_MAX_VERSION_LIST_CHARS then
                _dsp_fail("versions must not exceed " + to_text(DSP_MAX_VERSION_LIST_CHARS) + " total characters")
            end
        end
        give back nothing
    end
    to semver_sort(versions)
        if not is_list(versions) then
            _dsp_fail("versions must be a list")
        end
        _dsp_check_version_list_budget(versions)
        set dsp_sort_versions to []
        for each dsp_sort_value in versions
            append("dsp_sort_versions", _dsp_as_version(dsp_sort_value))
        end
        set dsp_sort_result to _dsp_merge_sort_versions(dsp_sort_versions)
        set dsp_sort_texts to []
        for each dsp_sort_version in dsp_sort_result
            append("dsp_sort_texts", dsp_sort_version.text)
        end
        give back dsp_sort_texts
    end
    to semver_max_satisfying(versions, range)
        if not is_list(versions) then
            _dsp_fail("versions must be a list")
        end
        _dsp_check_version_list_budget(versions)
        set dsp_max_sets to _dsp_parse_range(range)
        set dsp_max_found to nothing
        for each dsp_max_value in versions
            set dsp_max_version to _dsp_as_version(dsp_max_value)
            set dsp_max_matches to no
            for each dsp_max_set in dsp_max_sets
                if _dsp_set_matches(dsp_max_version, dsp_max_set) then
                    set dsp_max_matches to yes
                end
            end
            if dsp_max_matches then
                if dsp_max_found is nothing then
                    set dsp_max_found to dsp_max_version
                else if _dsp_compare_versions(dsp_max_version, dsp_max_found) > 0 then
                    set dsp_max_found to dsp_max_version
                end
            end
        end
        if dsp_max_found is nothing then
            give back nothing
        end
        give back dsp_max_found.text
    end
    export semver_parse, semver_compare, semver_satisfies, semver_is_valid, semver_sort, semver_max_satisfying
end
