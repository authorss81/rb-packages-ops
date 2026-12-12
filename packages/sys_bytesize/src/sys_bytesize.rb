// sys_bytesize — human-readable byte sizes and durations.
//
// Sizes are represented in bytes and durations in seconds. Both SI decimal
// units (KB = 1000) and IEC binary units (KiB = 1024) are understood, along
// with explicit bit units such as Kbit and Kibit. Duration text accepts
// compact, worded, clock, and ISO 8601 forms. The implementation is original
// pure Redblue; its unit semantics are modelled on the `bytes`,
// `humanfriendly`, and `humansize` family of MIT-licensed helpers.
module sys_bytesize
    constant SI_BYTE_UNITS to ["B", "KB", "MB", "GB", "TB", "PB", "EB", "ZB", "YB"]
    constant IEC_BYTE_UNITS to ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB", "ZiB", "YiB"]
    constant SI_BIT_UNITS to ["bit", "Kbit", "Mbit", "Gbit", "Tbit", "Pbit", "Ebit", "Zbit", "Ybit"]
    constant IEC_BIT_UNITS to ["bit", "Kibit", "Mibit", "Gibit", "Tibit", "Pibit", "Eibit", "Zibit", "Yibit"]
    constant SBS_LONG_UNIT_NAMES to ["byte", "kilobyte", "megabyte", "gigabyte", "terabyte", "petabyte", "exabyte", "zettabyte", "yottabyte", "kibibyte", "mebibyte", "gibibyte", "tebibyte", "pebibyte", "exbibyte", "zebibyte", "yobibyte", "bit", "kilobit", "megabit", "gigabit", "terabit", "petabit", "exabit", "zettabit", "yottabit", "kibibit", "mebibit", "gibibit", "tebibit", "pebibit", "exbibit", "zebibit", "yobibit"]
    constant SBS_MAX_TEXT_LENGTH to 1048576
    constant SBS_MAX_UNIT_LENGTH to 1024
    to _sbs_fail(reason)
        assert(no, "sys_bytesize: " + reason)
        give back nothing
    end
    to _sbs_strip_bom(text_value)
        if not is_text(text_value) then
            give back text_value
        end
        if starts_with(text_value, "﻿") then
            give back text.slice(text_value, 1, length(text_value) - 1)
        end
        give back text_value
    end
    to _sbs_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        set sbs_isf_zero to value * 0
        if sbs_isf_zero is not 0 then
            give back no
        end
        give back yes
    end
    to _sbs_number_text_is_valid(source)
        if not is_text(source) then
            give back no
        end
        set sbs_nv_total to length(source)
        if sbs_nv_total is 0 then
            give back no
        end
        set sbs_nv_index to 0
        set sbs_nv_first to text.slice(source, 0, 1)
        if sbs_nv_first is "+" or sbs_nv_first is "-" then
            set sbs_nv_index to 1
        end
        set sbs_nv_digits_before to 0
        while sbs_nv_index < sbs_nv_total
            if _sbs_is_digit(text.slice(source, sbs_nv_index, 1)) then
                set sbs_nv_digits_before to sbs_nv_digits_before + 1
                set sbs_nv_index to sbs_nv_index + 1
            else
                break
            end
        end
        set sbs_nv_digits_after to 0
        if sbs_nv_index < sbs_nv_total then
            if text.slice(source, sbs_nv_index, 1) is "." then
                set sbs_nv_index to sbs_nv_index + 1
                while sbs_nv_index < sbs_nv_total
                    if _sbs_is_digit(text.slice(source, sbs_nv_index, 1)) then
                        set sbs_nv_digits_after to sbs_nv_digits_after + 1
                        set sbs_nv_index to sbs_nv_index + 1
                    else
                        break
                    end
                end
                if sbs_nv_digits_after is 0 then
                    give back no
                end
            end
        end
        if sbs_nv_digits_before is 0 and sbs_nv_digits_after is 0 then
            give back no
        end
        if sbs_nv_index < sbs_nv_total then
            set sbs_nv_exponent_marker to text.slice(source, sbs_nv_index, 1)
            if sbs_nv_exponent_marker is "e" or sbs_nv_exponent_marker is "E" then
                set sbs_nv_index to sbs_nv_index + 1
                if sbs_nv_index < sbs_nv_total then
                    set sbs_nv_exponent_sign to text.slice(source, sbs_nv_index, 1)
                    if sbs_nv_exponent_sign is "+" or sbs_nv_exponent_sign is "-" then
                        set sbs_nv_index to sbs_nv_index + 1
                    end
                end
                set sbs_nv_exponent_digits to 0
                while sbs_nv_index < sbs_nv_total
                    if _sbs_is_digit(text.slice(source, sbs_nv_index, 1)) then
                        set sbs_nv_exponent_digits to sbs_nv_exponent_digits + 1
                        set sbs_nv_index to sbs_nv_index + 1
                    else
                        break
                    end
                end
                if sbs_nv_exponent_digits is 0 then
                    give back no
                end
            end
        end
        give back sbs_nv_index is sbs_nv_total
    end
    to _sbs_is_digit(character)
        if is_text(character) then
            if length(character) is 1 then
                give back text.index_of("0123456789", character) is not nothing
            end
        end
        give back no
    end
    to _sbs_is_letter(character)
        if is_text(character) then
            if length(character) is 1 then
                give back text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", character) is not nothing
            end
        end
        give back no
    end
    to _sbs_checked_size(value)
        if not _sbs_is_finite_number(value) then
            _sbs_fail("size is out of range")
        end
        give back value
    end
    to _sbs_info(kind, factor, symbol)
        give back {kind: kind, bytes: factor, bits: factor * 8, symbol: symbol}
    end
    to _sbs_unit_info(unit)
        if not is_text(unit) then
            _sbs_fail("unit must be text")
        end
        if length(unit) > SBS_MAX_UNIT_LENGTH then
            _sbs_fail("unit name is too long")
        end
        set sbs_u to lowercase(trim(unit))
        set sbs_u_trimmed to sbs_u
        set sbs_u to text.replace(sbs_u, " ", "")
        set sbs_u to text.replace(sbs_u, "_", "")
        set sbs_u to text.replace(sbs_u, "-", "")
        if length(sbs_u) > 1 then
            if ends_with(sbs_u, "s") then
                set sbs_plural_candidate to text.slice(sbs_u, 0, length(sbs_u) - 1)
                if sbs_plural_candidate is in SBS_LONG_UNIT_NAMES then
                    set sbs_u to sbs_plural_candidate
                end
            end
        end
        if sbs_u is "" then
            if sbs_u_trimmed is not "" then
                _sbs_fail("unknown size unit '" + trim(unit) + "'")
            end
            give back _sbs_info("byte", 1, "B")
        end
        if sbs_u is "b" or sbs_u is "byte" then
            give back _sbs_info("byte", 1, "B")
        end
        if sbs_u is "k" or sbs_u is "kb" or sbs_u is "kilobyte" then
            give back _sbs_info("byte", 1000, "KB")
        end
        if sbs_u is "m" or sbs_u is "mb" or sbs_u is "megabyte" then
            give back _sbs_info("byte", 1000000, "MB")
        end
        if sbs_u is "g" or sbs_u is "gb" or sbs_u is "gigabyte" then
            give back _sbs_info("byte", 1000000000, "GB")
        end
        if sbs_u is "t" or sbs_u is "tb" or sbs_u is "terabyte" then
            give back _sbs_info("byte", 1000000000000, "TB")
        end
        if sbs_u is "p" or sbs_u is "pb" or sbs_u is "petabyte" then
            give back _sbs_info("byte", 1000000000000000, "PB")
        end
        if sbs_u is "e" or sbs_u is "eb" or sbs_u is "exabyte" then
            give back _sbs_info("byte", math.pow(1000, 6), "EB")
        end
        if sbs_u is "z" or sbs_u is "zb" or sbs_u is "zettabyte" then
            give back _sbs_info("byte", math.pow(1000, 7), "ZB")
        end
        if sbs_u is "y" or sbs_u is "yb" or sbs_u is "yottabyte" then
            give back _sbs_info("byte", math.pow(1000, 8), "YB")
        end
        if sbs_u is "ki" or sbs_u is "kib" or sbs_u is "kibibyte" then
            give back _sbs_info("byte", 1024, "KiB")
        end
        if sbs_u is "mi" or sbs_u is "mib" or sbs_u is "mebibyte" then
            give back _sbs_info("byte", 1048576, "MiB")
        end
        if sbs_u is "gi" or sbs_u is "gib" or sbs_u is "gibibyte" then
            give back _sbs_info("byte", 1073741824, "GiB")
        end
        if sbs_u is "ti" or sbs_u is "tib" or sbs_u is "tebibyte" then
            give back _sbs_info("byte", 1099511627776, "TiB")
        end
        if sbs_u is "pi" or sbs_u is "pib" or sbs_u is "pebibyte" then
            give back _sbs_info("byte", 1125899906842624, "PiB")
        end
        if sbs_u is "ei" or sbs_u is "eib" or sbs_u is "exbibyte" then
            give back _sbs_info("byte", math.pow(1024, 6), "EiB")
        end
        if sbs_u is "zi" or sbs_u is "zib" or sbs_u is "zebibyte" then
            give back _sbs_info("byte", math.pow(1024, 7), "ZiB")
        end
        if sbs_u is "yi" or sbs_u is "yib" or sbs_u is "yobibyte" then
            give back _sbs_info("byte", math.pow(1024, 8), "YiB")
        end
        if sbs_u is "bit" then
            give back _sbs_info("bit", 0.125, "bit")
        end
        if sbs_u is "kbit" or sbs_u is "kilobit" then
            give back _sbs_info("bit", 125, "Kbit")
        end
        if sbs_u is "mbit" or sbs_u is "megabit" then
            give back _sbs_info("bit", 125000, "Mbit")
        end
        if sbs_u is "gbit" or sbs_u is "gigabit" then
            give back _sbs_info("bit", 125000000, "Gbit")
        end
        if sbs_u is "tbit" or sbs_u is "terabit" then
            give back _sbs_info("bit", 125000000000, "Tbit")
        end
        if sbs_u is "pbit" or sbs_u is "petabit" then
            give back _sbs_info("bit", 125000000000000, "Pbit")
        end
        if sbs_u is "ebit" or sbs_u is "exabit" then
            give back _sbs_info("bit", math.pow(1000, 6) / 8, "Ebit")
        end
        if sbs_u is "zbit" or sbs_u is "zettabit" then
            give back _sbs_info("bit", math.pow(1000, 7) / 8, "Zbit")
        end
        if sbs_u is "ybit" or sbs_u is "yottabit" then
            give back _sbs_info("bit", math.pow(1000, 8) / 8, "Ybit")
        end
        if sbs_u is "kibit" or sbs_u is "kibibit" then
            give back _sbs_info("bit", 128, "Kibit")
        end
        if sbs_u is "mibit" or sbs_u is "mebibit" then
            give back _sbs_info("bit", 131072, "Mibit")
        end
        if sbs_u is "gibit" or sbs_u is "gibibit" then
            give back _sbs_info("bit", 134217728, "Gibit")
        end
        if sbs_u is "tibit" or sbs_u is "tebibit" then
            give back _sbs_info("bit", 137438953472, "Tibit")
        end
        if sbs_u is "pibit" or sbs_u is "pebibit" then
            give back _sbs_info("bit", 140737488355328, "Pibit")
        end
        if sbs_u is "eibit" or sbs_u is "exbibit" then
            give back _sbs_info("bit", math.pow(1024, 6) / 8, "Eibit")
        end
        if sbs_u is "zibit" or sbs_u is "zebibit" then
            give back _sbs_info("bit", math.pow(1024, 7) / 8, "Zibit")
        end
        if sbs_u is "yibit" or sbs_u is "yobibit" then
            give back _sbs_info("bit", math.pow(1024, 8) / 8, "Yibit")
        end
        _sbs_fail("unknown size unit '" + trim(unit) + "'")
        give back _sbs_info("byte", 1, "B")
    end
    to _sbs_parse_parts(source)
        if is_number(source) then
            if not _sbs_is_finite_number(source) then
                _sbs_fail("size must be a finite number")
            end
            give back {value: source, unit: ""}
        end
        if not is_text(source) then
            _sbs_fail("size must be text or a number")
        end
        if length(source) > SBS_MAX_TEXT_LENGTH then
            _sbs_fail("size text is too long")
        end
        set sbs_source to _sbs_strip_bom(trim(source))
        set sbs_source to trim(sbs_source)
        if length(sbs_source) is 0 then
            _sbs_fail("size must not be empty")
        end
        if length(sbs_source) > SBS_MAX_TEXT_LENGTH then
            _sbs_fail("size text is too long")
        end
        set sbs_total to length(sbs_source)
        set sbs_index to 0
        set sbs_first to text.slice(sbs_source, 0, 1)
        if sbs_first is "+" or sbs_first is "-" then
            set sbs_index to 1
        end
        set sbs_seen_digit to no
        while sbs_index < sbs_total
            set sbs_character to text.slice(sbs_source, sbs_index, 1)
            if _sbs_is_digit(sbs_character) then
                set sbs_seen_digit to yes
                set sbs_index to sbs_index + 1
            else if sbs_character is "." then
                set sbs_index to sbs_index + 1
            else if sbs_character is "e" or sbs_character is "E" then
                set sbs_lookahead to sbs_index + 1
                if sbs_lookahead < sbs_total then
                    set sbs_sign_character to text.slice(sbs_source, sbs_lookahead, 1)
                    if sbs_sign_character is "+" or sbs_sign_character is "-" then
                        set sbs_lookahead to sbs_lookahead + 1
                    end
                end
                if sbs_lookahead < sbs_total then
                    if _sbs_is_digit(text.slice(sbs_source, sbs_lookahead, 1)) then
                        set sbs_index to sbs_lookahead + 1
                        while sbs_index < sbs_total
                            if _sbs_is_digit(text.slice(sbs_source, sbs_index, 1)) then
                                set sbs_index to sbs_index + 1
                            else
                                break
                            end
                        end
                    else
                        break
                    end
                else
                    break
                end
            else
                break
            end
        end
        if not sbs_seen_digit then
            _sbs_fail("size must start with a number")
        end
        set sbs_number_text to text.slice(sbs_source, 0, sbs_index)
        if sbs_first is "+" then
            set sbs_number_text to text.slice(sbs_source, 1, sbs_index - 1)
        end
        if length(sbs_number_text) is 0 then
            _sbs_fail("size must start with a number")
        end
        if not _sbs_number_text_is_valid(sbs_number_text) then
            _sbs_fail("size must contain a valid number")
        end
        set sbs_number_value to to_number(sbs_number_text)
        if not _sbs_is_finite_number(sbs_number_value) then
            _sbs_fail("size must contain a valid number")
        end
        if sbs_index < sbs_total then
            set sbs_trailing_marker to text.slice(sbs_source, sbs_index, 1)
            if sbs_trailing_marker is "e" or sbs_trailing_marker is "E" then
                if sbs_index is sbs_total - 1 then
                    _sbs_fail("size must contain a valid number")
                end
                set sbs_exponent_tail to text.slice(sbs_source, sbs_index + 1, 1)
                if not _sbs_is_letter(sbs_exponent_tail) then
                    _sbs_fail("size must contain a valid number")
                end
            end
        end
        set sbs_unit_text to trim(text.slice(sbs_source, sbs_index, sbs_total - sbs_index))
        give back {value: sbs_number_value, unit: sbs_unit_text}
    end
    to parse_size(source)
        set sbs_parts to _sbs_parse_parts(source)
        set sbs_unit to _sbs_unit_info(sbs_parts.unit)
        set sbs_result to sbs_parts.value * sbs_unit.bytes
        if not _sbs_is_finite_number(sbs_result) then
            _sbs_fail("size is out of range")
        end
        give back sbs_result
    end
    to _sbs_has_unit(unit)
        if unit is nothing then
            give back no
        end
        if is_text(unit) then
            if trim(unit) is "" then
                give back no
            end
        end
        give back yes
    end
    to to_bytes(value, unit)
        if is_text(value) then
            set sbs_parts to _sbs_parse_parts(value)
            if _sbs_has_unit(unit) then
                set sbs_target_unit to _sbs_unit_info(unit)
                if sbs_parts.unit is "" then
                    give back _sbs_checked_size(sbs_parts.value * sbs_target_unit.bytes)
                end
                set sbs_text_unit to _sbs_unit_info(sbs_parts.unit)
                if sbs_text_unit.symbol is not sbs_target_unit.symbol then
                    _sbs_fail("explicit unit conflicts with the unit in the value")
                end
            end
            give back parse_size(value)
        end
        if is_record(value) then
            if "bits" is in keys(value) then
                if not is_number(value.bits) then
                    _sbs_fail("bits field must be a number")
                end
                give back _sbs_checked_size(value.bits / 8)
            end
            if "bytes" is in keys(value) then
                if not is_number(value.bytes) then
                    _sbs_fail("bytes field must be a number")
                end
                give back _sbs_checked_size(value.bytes)
            end
            if "value" is in keys(value) then
                set sbs_record_unit to ""
                if "unit" is in keys(value) then
                    set sbs_record_unit to value.unit
                end
                if _sbs_has_unit(sbs_record_unit) then
                    if not is_number(value.value) then
                        _sbs_fail("value field must be a number")
                    end
                    set sbs_record_info to _sbs_unit_info(sbs_record_unit)
                    give back _sbs_checked_size(value.value * sbs_record_info.bytes)
                end
                if not is_number(value.value) then
                    _sbs_fail("value field must be a number when no unit is given")
                end
                give back _sbs_checked_size(value.value)
            end
            _sbs_fail("size record needs a bytes or value field")
        end
        if not is_number(value) then
            _sbs_fail("size must be text, a number, or a size record")
        end
        if _sbs_has_unit(unit) then
            set sbs_target_unit to _sbs_unit_info(unit)
            give back _sbs_checked_size(value * sbs_target_unit.bytes)
        end
        give back _sbs_checked_size(value)
    end
    to to_bits(value, unit)
        if is_text(value) then
            set sbs_parts to _sbs_parse_parts(value)
            if _sbs_has_unit(unit) then
                set sbs_target_unit to _sbs_unit_info(unit)
                if sbs_parts.unit is "" then
                    give back _sbs_checked_size(sbs_parts.value * sbs_target_unit.bits)
                end
                set sbs_text_unit to _sbs_unit_info(sbs_parts.unit)
                if sbs_text_unit.symbol is not sbs_target_unit.symbol then
                    _sbs_fail("explicit unit conflicts with the unit in the value")
                end
            end
            give back _sbs_checked_size(parse_size(value) * 8)
        end
        if is_record(value) then
            if "bits" is in keys(value) then
                if not is_number(value.bits) then
                    _sbs_fail("bits field must be a number")
                end
                give back _sbs_checked_size(value.bits)
            end
            if "bytes" is in keys(value) then
                if not is_number(value.bytes) then
                    _sbs_fail("bytes field must be a number")
                end
                give back _sbs_checked_size(value.bytes * 8)
            end
            if "value" is in keys(value) then
                set sbs_record_unit to ""
                if "unit" is in keys(value) then
                    set sbs_record_unit to value.unit
                end
                if _sbs_has_unit(sbs_record_unit) then
                    if not is_number(value.value) then
                        _sbs_fail("value field must be a number")
                    end
                    set sbs_record_info to _sbs_unit_info(sbs_record_unit)
                    give back _sbs_checked_size(value.value * sbs_record_info.bits)
                end
                if not is_number(value.value) then
                    _sbs_fail("value field must be a number when no unit is given")
                end
                give back _sbs_checked_size(value.value * 8)
            end
            _sbs_fail("size record needs a bits, bytes, or value field")
        end
        if not is_number(value) then
            _sbs_fail("size must be text, a number, or a size record")
        end
        if _sbs_has_unit(unit) then
            set sbs_target_unit to _sbs_unit_info(unit)
            give back _sbs_checked_size(value * sbs_target_unit.bits)
        end
        give back _sbs_checked_size(value * 8)
    end
    to compare_sizes(left, right)
        set sbs_left_bytes to to_bytes(left, nothing)
        set sbs_right_bytes to to_bytes(right, nothing)
        if sbs_left_bytes < sbs_right_bytes then
            give back -1
        end
        if sbs_left_bytes > sbs_right_bytes then
            give back 1
        end
        give back 0
    end
    to _sbs_field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end
    to _sbs_flag(value)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_text(value) then
            set sbs_flag_text to lowercase(trim(value))
            if sbs_flag_text is "yes" or sbs_flag_text is "true" or sbs_flag_text is "1" then
                give back yes
            end
            give back no
        end
        if is_number(value) then
            give back value is not 0
        end
        give back no
    end
    to _sbs_precision(options)
        set sbs_precision_value to _sbs_field(options, "precision", _sbs_field(options, "decimals", 2))
        if is_text(sbs_precision_value) then
            set sbs_precision_value to to_number(sbs_precision_value)
        end
        if not is_number(sbs_precision_value) then
            _sbs_fail("precision must be a number")
        end
        if not _sbs_is_finite_number(sbs_precision_value) then
            _sbs_fail("precision must be a finite number")
        end
        if sbs_precision_value is not math.floor(sbs_precision_value) then
            _sbs_fail("precision must be a whole number")
        end
        if sbs_precision_value < 0 then
            _sbs_fail("precision must not be negative")
        end
        if sbs_precision_value > 12 then
            set sbs_precision_value to 12
        end
        give back sbs_precision_value
    end
    to _sbs_format_number(value, precision)
        if not is_number(value) then
            give back to_text(value)
        end
        if value is 0 then
            give back "0"
        end
        set sbs_fn_negative to no
        set sbs_fn_absolute to value
        if value < 0 then
            set sbs_fn_negative to yes
            set sbs_fn_absolute to 0 - value
        end
        set sbs_fn_factor to math.pow(10, precision)
        set sbs_fn_scaled to sbs_fn_absolute * sbs_fn_factor
        if not _sbs_is_finite_number(sbs_fn_scaled) then
            _sbs_fail("value is out of range")
        end
        set sbs_fn_rounded to math.round(sbs_fn_scaled) / sbs_fn_factor
        if sbs_fn_rounded is 0 then
            give back "0"
        end
        set sbs_fn_text to to_text(sbs_fn_rounded)
        if contains(sbs_fn_text, "e") or contains(sbs_fn_text, "E") then
            if sbs_fn_negative then
                give back "-" + sbs_fn_text
            end
            give back sbs_fn_text
        end
        while contains(sbs_fn_text, ".") and ends_with(sbs_fn_text, "0")
            set sbs_fn_text to text.slice(sbs_fn_text, 0, length(sbs_fn_text) - 1)
        end
        if ends_with(sbs_fn_text, ".") then
            set sbs_fn_text to text.slice(sbs_fn_text, 0, length(sbs_fn_text) - 1)
        end
        if sbs_fn_negative then
            give back "-" + sbs_fn_text
        end
        give back sbs_fn_text
    end
    to _sbs_format_in_unit(bytes_value, unit, precision, use_space)
        set sbs_info to _sbs_unit_info(unit)
        set sbs_amount to bytes_value / sbs_info.bytes
        set sbs_number_text to _sbs_format_number(sbs_amount, precision)
        if use_space then
            give back sbs_number_text + " " + sbs_info.symbol
        end
        give back sbs_number_text + sbs_info.symbol
    end
    to format_size(value, options)
        set sbs_bytes to to_bytes(value, nothing)
        set sbs_binary to no
        set sbs_bits_mode to no
        set sbs_precision_value to 2
        set sbs_use_space to yes
        set sbs_explicit_unit to nothing
        if options is nothing then
            set sbs_options_kind to "none"
        else if is_text(options) then
            set sbs_options_kind to "text"
        else if is_record(options) then
            set sbs_options_kind to "record"
        else
            _sbs_fail("format options must be text, a record, or nothing")
        end
        if sbs_options_kind is "text" then
            set sbs_mode to lowercase(trim(options))
            if sbs_mode is "" then
                set sbs_options_kind to "none"
            else if sbs_mode is "binary" or sbs_mode is "iec" or sbs_mode is "base2" then
                set sbs_binary to yes
            else if sbs_mode is "decimal" or sbs_mode is "si" or sbs_mode is "base10" then
                set sbs_binary to no
            else if sbs_mode is "bits" then
                set sbs_bits_mode to yes
            else if sbs_mode is "bytes" then
                set sbs_bits_mode to no
            else
                set sbs_explicit_unit to options
            end
        end
        if sbs_options_kind is "record" then
            set sbs_binary to _sbs_flag(_sbs_field(options, "binary", no))
            set sbs_bits_mode to _sbs_flag(_sbs_field(options, "bits", no))
            set sbs_precision_value to _sbs_precision(options)
            set sbs_use_space to _sbs_flag(_sbs_field(options, "space", yes))
            if "base" is in keys(options) then
                set sbs_base_option to _sbs_field(options, "base", 1000)
                if not is_number(sbs_base_option) then
                    _sbs_fail("base must be a number")
                end
                if sbs_base_option is 1024 then
                    set sbs_binary to yes
                else if sbs_base_option is 1000 then
                    set sbs_binary to no
                else
                    _sbs_fail("base must be 1000 or 1024")
                end
            end
            if "units" is in keys(options) then
                set sbs_units_raw to _sbs_field(options, "units", "si")
                if not is_text(sbs_units_raw) then
                    _sbs_fail("units must be text")
                end
                set sbs_units_option to lowercase(trim(sbs_units_raw))
                if sbs_units_option is "binary" or sbs_units_option is "iec" or sbs_units_option is "base2" then
                    set sbs_binary to yes
                else if sbs_units_option is "decimal" or sbs_units_option is "si" or sbs_units_option is "base10" then
                    set sbs_binary to no
                else if sbs_units_option is "bits" or sbs_units_option is "bit" then
                    set sbs_bits_mode to yes
                else if sbs_units_option is "bytes" or sbs_units_option is "byte" then
                    set sbs_bits_mode to no
                else
                    _sbs_fail("units must be one of si, decimal, iec, binary, or bits")
                end
            end
            if "unit" is in keys(options) then
                set sbs_explicit_unit to _sbs_field(options, "unit", nothing)
                if is_text(sbs_explicit_unit) then
                    if trim(sbs_explicit_unit) is "" then
                        set sbs_explicit_unit to nothing
                    end
                end
            end
        end
        if sbs_explicit_unit is not nothing then
            give back _sbs_format_in_unit(sbs_bytes, sbs_explicit_unit, sbs_precision_value, sbs_use_space)
        end
        set sbs_amount to sbs_bytes
        if sbs_bits_mode then
            set sbs_amount to _sbs_checked_size(sbs_amount * 8)
        end
        set sbs_negative to no
        if sbs_amount < 0 then
            set sbs_negative to yes
            set sbs_amount to 0 - sbs_amount
        end
        if sbs_binary then
            set sbs_base to 1024
            if sbs_bits_mode then
                set sbs_units to IEC_BIT_UNITS
            else
                set sbs_units to IEC_BYTE_UNITS
            end
        else
            set sbs_base to 1000
            if sbs_bits_mode then
                set sbs_units to SI_BIT_UNITS
            else
                set sbs_units to SI_BYTE_UNITS
            end
        end
        set sbs_exponent to 0
        set sbs_last_index to length(sbs_units) - 1
        while sbs_amount >= sbs_base and sbs_exponent < sbs_last_index
            set sbs_amount to sbs_amount / sbs_base
            set sbs_exponent to sbs_exponent + 1
        end
        set sbs_factor to math.pow(10, sbs_precision_value)
        set sbs_rounded to math.round(sbs_amount * sbs_factor) / sbs_factor
        while sbs_rounded >= sbs_base and sbs_exponent < sbs_last_index
            set sbs_amount to sbs_amount / sbs_base
            set sbs_exponent to sbs_exponent + 1
            set sbs_rounded to math.round(sbs_amount * sbs_factor) / sbs_factor
        end
        set sbs_number_text to _sbs_format_number(sbs_amount, sbs_precision_value)
        set sbs_unit_text to sbs_units[sbs_exponent]
        if sbs_use_space then
            set sbs_result to sbs_number_text + " " + sbs_unit_text
        else
            set sbs_result to sbs_number_text + sbs_unit_text
        end
        if sbs_negative and sbs_number_text is not "0" then
            give back "-" + sbs_result
        end
        give back sbs_result
    end
    constant SBD_PERIOD_FACTORS to [86400, 3600, 60, 1]
    constant SBD_PERIOD_SHORT to ["d", "h", "m", "s"]
    constant SBD_PERIOD_SINGULAR to ["day", "hour", "minute", "second"]
    constant SBD_PERIOD_PLURAL to ["days", "hours", "minutes", "seconds"]
    constant SBD_SUBSECOND_FACTORS to [1, 0.001, 0.000001, 0.000000001]
    constant SBD_SUBSECOND_SHORT to ["s", "ms", "us", "ns"]
    constant SBD_SUBSECOND_SINGULAR to ["second", "millisecond", "microsecond", "nanosecond"]
    constant SBD_SUBSECOND_PLURAL to ["seconds", "milliseconds", "microseconds", "nanoseconds"]
    constant SBD_RECORD_UNITS to ["weeks", "days", "hours", "minutes", "seconds", "milliseconds", "microseconds", "nanoseconds", "months", "years"]
    constant SBD_MAX_TEXT_LENGTH to 1048576
    constant SBD_MAX_UNIT_LENGTH to 1024
    to _sbd_fail(reason)
        assert(no, "sys_bytesize: " + reason)
        give back nothing
    end
    to _sbd_is_separator(character)
        if character is " " or character is "\t" or character is "\n" then
            give back yes
        end
        if character is "\r" or character is "," or character is ";" then
            give back yes
        end
        give back no
    end
    to _sbd_has_digit_group_separator(source)
        set sbd_dgs_index to 1
        set sbd_dgs_last to length(source) - 2
        while sbd_dgs_index <= sbd_dgs_last
            set sbd_dgs_character to text.slice(source, sbd_dgs_index, 1)
            if sbd_dgs_character is "," or sbd_dgs_character is ";" then
                if _sbs_is_digit(text.slice(source, sbd_dgs_index - 1, 1)) then
                    if _sbs_is_digit(text.slice(source, sbd_dgs_index + 1, 1)) then
                        give back yes
                    end
                end
            end
            set sbd_dgs_index to sbd_dgs_index + 1
        end
        give back no
    end
    to _sbd_is_unit_character(character)
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        set sbd_uc_lower to lowercase(character)
        if text.index_of("abcdefghijklmnopqrstuvwxyz", sbd_uc_lower) is not nothing then
            give back yes
        end
        if character is "µ" or character is "μ" then
            give back yes
        end
        give back no
    end
    to _sbd_unit_seconds(unit)
        if not is_text(unit) then
            _sbd_fail("duration unit must be text")
        end
        if length(unit) > SBD_MAX_UNIT_LENGTH then
            _sbd_fail("duration unit name is too long")
        end
        set sbd_du to lowercase(trim(unit))
        set sbd_du to text.replace(sbd_du, " ", "")
        set sbd_du to text.replace(sbd_du, "_", "")
        set sbd_du to text.replace(sbd_du, "-", "")
        if sbd_du is "" then
            _sbd_fail("duration unit must not be empty")
        end
        if sbd_du is "ns" or sbd_du is "nsec" or sbd_du is "nsecs" then
            give back 0.000000001
        end
        if sbd_du is "nanosecond" or sbd_du is "nanoseconds" then
            give back 0.000000001
        end
        if sbd_du is "us" or sbd_du is "usec" or sbd_du is "usecs" then
            give back 0.000001
        end
        if sbd_du is "µs" or sbd_du is "μs" then
            give back 0.000001
        end
        if sbd_du is "microsecond" or sbd_du is "microseconds" then
            give back 0.000001
        end
        if sbd_du is "ms" or sbd_du is "msec" or sbd_du is "msecs" then
            give back 0.001
        end
        if sbd_du is "millisecond" or sbd_du is "milliseconds" then
            give back 0.001
        end
        if sbd_du is "s" or sbd_du is "sec" or sbd_du is "secs" then
            give back 1
        end
        if sbd_du is "second" or sbd_du is "seconds" then
            give back 1
        end
        if sbd_du is "m" or sbd_du is "min" or sbd_du is "mins" then
            give back 60
        end
        if sbd_du is "minute" or sbd_du is "minutes" then
            give back 60
        end
        if sbd_du is "h" or sbd_du is "hr" or sbd_du is "hrs" then
            give back 3600
        end
        if sbd_du is "hour" or sbd_du is "hours" then
            give back 3600
        end
        if sbd_du is "d" or sbd_du is "day" or sbd_du is "days" then
            give back 86400
        end
        if sbd_du is "w" or sbd_du is "wk" or sbd_du is "wks" then
            give back 604800
        end
        if sbd_du is "week" or sbd_du is "weeks" then
            give back 604800
        end
        if sbd_du is "mo" or sbd_du is "month" or sbd_du is "months" then
            give back 2592000
        end
        if sbd_du is "y" or sbd_du is "yr" or sbd_du is "yrs" then
            give back 31536000
        end
        if sbd_du is "year" or sbd_du is "years" then
            give back 31536000
        end
        _sbd_fail("unknown duration unit '" + trim(unit) + "'")
        give back 0
    end
    to _sbd_parse_number(source, start_index)
        set sbd_pn_total to length(source)
        set sbd_pn_index to start_index
        if sbd_pn_index < sbd_pn_total then
            set sbd_pn_first to text.slice(source, sbd_pn_index, 1)
            if sbd_pn_first is "+" or sbd_pn_first is "-" then
                set sbd_pn_index to sbd_pn_index + 1
            end
        end
        set sbd_pn_seen_digit to no
        while sbd_pn_index < sbd_pn_total
            set sbd_pn_character to text.slice(source, sbd_pn_index, 1)
            if _sbs_is_digit(sbd_pn_character) then
                set sbd_pn_seen_digit to yes
                set sbd_pn_index to sbd_pn_index + 1
            else if sbd_pn_character is "." then
                set sbd_pn_index to sbd_pn_index + 1
            else
                break
            end
        end
        if sbd_pn_index < sbd_pn_total then
            set sbd_pn_character to text.slice(source, sbd_pn_index, 1)
            if sbd_pn_character is "e" or sbd_pn_character is "E" then
                set sbd_pn_lookahead to sbd_pn_index + 1
                if sbd_pn_lookahead < sbd_pn_total then
                    set sbd_pn_sign to text.slice(source, sbd_pn_lookahead, 1)
                    if sbd_pn_sign is "+" or sbd_pn_sign is "-" then
                        set sbd_pn_lookahead to sbd_pn_lookahead + 1
                    end
                end
                if sbd_pn_lookahead < sbd_pn_total then
                    if _sbs_is_digit(text.slice(source, sbd_pn_lookahead, 1)) then
                        set sbd_pn_index to sbd_pn_lookahead + 1
                        while sbd_pn_index < sbd_pn_total
                            if _sbs_is_digit(text.slice(source, sbd_pn_index, 1)) then
                                set sbd_pn_index to sbd_pn_index + 1
                            else
                                break
                            end
                        end
                    end
                end
            end
        end
        if not sbd_pn_seen_digit then
            _sbd_fail("duration component must start with a number")
        end
        set sbd_pn_text to text.slice(source, start_index, sbd_pn_index - start_index)
        if starts_with(sbd_pn_text, "+") then
            set sbd_pn_text to text.slice(sbd_pn_text, 1, length(sbd_pn_text) - 1)
        end
        if not _sbs_number_text_is_valid(sbd_pn_text) then
            _sbd_fail("duration contains an invalid number")
        end
        set sbd_pn_value to to_number(sbd_pn_text)
        if not _sbs_is_finite_number(sbd_pn_value) then
            _sbd_fail("duration contains an invalid number")
        end
        give back {value: sbd_pn_value, finish: sbd_pn_index, fraction: text.index_of(sbd_pn_text, ".") is not nothing}
    end
    to _sbd_plain_number(source)
        set sbd_pnum_text to trim(source)
        set sbd_pnum_text to _sbs_strip_bom(sbd_pnum_text)
        set sbd_pnum_text to trim(sbd_pnum_text)
        if sbd_pnum_text is "" then
            give back nothing
        end
        set sbd_pnum_first to text.slice(sbd_pnum_text, 0, 1)
        if not _sbs_is_digit(sbd_pnum_first) then
            if sbd_pnum_first is not "+" and sbd_pnum_first is not "-" then
                if sbd_pnum_first is not "." then
                    give back nothing
                end
            end
        end
        try
            set sbd_pnum_parsed to _sbd_parse_number(sbd_pnum_text, 0)
            if sbd_pnum_parsed.finish is length(sbd_pnum_text) then
                give back sbd_pnum_parsed.value
            end
        catch error
            give back nothing
        end
        give back nothing
    end
    to _sbd_parse_iso(source)
        set sbd_iso_total to 0
        set sbd_iso_seen to no
        set sbd_iso_in_time to no
        set sbd_iso_t_seen to no
        set sbd_iso_time_seen to no
        set sbd_iso_date_rank to 0
        set sbd_iso_time_rank to 0
        set sbd_iso_week_seen to no
        set sbd_iso_fraction_seen to no
        set sbd_iso_index to 1
        set sbd_iso_length to length(source)
        if sbd_iso_index < sbd_iso_length then
            if _sbd_is_separator(text.slice(source, sbd_iso_index, 1)) then
                _sbd_fail("ISO duration must not start with a separator")
            end
        end
        while sbd_iso_index < sbd_iso_length
            set sbd_iso_character to text.slice(source, sbd_iso_index, 1)
            if sbd_iso_character is "T" or sbd_iso_character is "t" then
                if sbd_iso_fraction_seen then
                    _sbd_fail("ISO duration fraction must be on the final component")
                end
                if sbd_iso_t_seen then
                    _sbd_fail("ISO duration has more than one time designator")
                end
                if sbd_iso_week_seen then
                    _sbd_fail("ISO duration week component cannot be combined with other components")
                end
                set sbd_iso_t_seen to yes
                set sbd_iso_in_time to yes
                set sbd_iso_index to sbd_iso_index + 1
                if sbd_iso_index < sbd_iso_length then
                    if _sbd_is_separator(text.slice(source, sbd_iso_index, 1)) then
                        _sbd_fail("ISO duration time designator must be followed directly by a number")
                    end
                end
            else if _sbd_is_separator(sbd_iso_character) then
                set sbd_iso_index to sbd_iso_index + 1
            else
                if sbd_iso_fraction_seen then
                    _sbd_fail("ISO duration fraction must be on the final component")
                end
                if sbd_iso_character is "+" or sbd_iso_character is "-" then
                    _sbd_fail("ISO duration components must not contain signs")
                end
                set sbd_iso_parsed to _sbd_parse_number(source, sbd_iso_index)
                set sbd_iso_index to sbd_iso_parsed.finish
                if sbd_iso_index < sbd_iso_length then
                    if _sbd_is_separator(text.slice(source, sbd_iso_index, 1)) then
                        _sbd_fail("ISO duration numbers must be followed directly by a unit designator")
                    end
                end
                if sbd_iso_index >= sbd_iso_length then
                    _sbd_fail("ISO duration is missing a unit designator")
                end
                set sbd_iso_marker to lowercase(text.slice(source, sbd_iso_index, 1))
                set sbd_iso_index to sbd_iso_index + 1
                set sbd_iso_factor to 0
                set sbd_iso_rank to 0
                if sbd_iso_in_time then
                    if sbd_iso_week_seen then
                        _sbd_fail("ISO duration week component cannot be combined with other components")
                    end
                    if sbd_iso_marker is "h" then
                        set sbd_iso_factor to 3600
                        set sbd_iso_rank to 1
                    else if sbd_iso_marker is "m" then
                        set sbd_iso_factor to 60
                        set sbd_iso_rank to 2
                    else if sbd_iso_marker is "s" then
                        set sbd_iso_factor to 1
                        set sbd_iso_rank to 3
                    else
                        _sbd_fail("invalid ISO duration time designator")
                    end
                    if sbd_iso_rank <= sbd_iso_time_rank then
                        _sbd_fail("ISO duration time components must be unique and in order")
                    end
                    set sbd_iso_time_rank to sbd_iso_rank
                    set sbd_iso_time_seen to yes
                else
                    if sbd_iso_week_seen then
                        _sbd_fail("ISO duration week component cannot be combined with other components")
                    end
                    if sbd_iso_marker is "y" then
                        set sbd_iso_factor to 31536000
                        set sbd_iso_rank to 1
                    else if sbd_iso_marker is "w" then
                        if sbd_iso_seen then
                            _sbd_fail("ISO duration week component cannot be combined with other components")
                        end
                        set sbd_iso_week_seen to yes
                        set sbd_iso_factor to 604800
                    else if sbd_iso_marker is "d" then
                        set sbd_iso_factor to 86400
                        set sbd_iso_rank to 3
                    else if sbd_iso_marker is "m" then
                        set sbd_iso_factor to 2592000
                        set sbd_iso_rank to 2
                    else
                        _sbd_fail("invalid ISO duration date designator")
                    end
                    if sbd_iso_marker is not "w" then
                        if sbd_iso_rank <= sbd_iso_date_rank then
                            _sbd_fail("ISO duration date components must be unique and in order")
                        end
                        set sbd_iso_date_rank to sbd_iso_rank
                    end
                end
                set sbd_iso_total to sbd_iso_total + sbd_iso_parsed.value * sbd_iso_factor
                if sbd_iso_parsed.fraction or sbd_iso_parsed.value is not math.floor(sbd_iso_parsed.value) then
                    set sbd_iso_fraction_seen to yes
                end
                set sbd_iso_seen to yes
            end
        end
        if sbd_iso_length > 0 then
            if _sbd_is_separator(text.slice(source, sbd_iso_length - 1, 1)) then
                _sbd_fail("ISO duration must not end with a separator")
            end
        end
        if not sbd_iso_seen then
            _sbd_fail("ISO duration must contain at least one component")
        end
        if sbd_iso_in_time then
            if not sbd_iso_time_seen then
                _sbd_fail("ISO duration has a dangling time designator")
            end
        end
        give back sbd_iso_total
    end
    to _sbd_parse_clock(source)
        set sbd_pc_parts to text.split(source, ":")
        set sbd_pc_count to length(sbd_pc_parts)
        if sbd_pc_count < 2 then
            _sbd_fail("clock duration needs at least two parts")
        end
        if sbd_pc_count > 3 then
            _sbd_fail("clock duration has too many parts")
        end
        set sbd_pc_values to []
        set sbd_pc_index to 0
        while sbd_pc_index < sbd_pc_count
            set sbd_pc_raw to trim(sbd_pc_parts[sbd_pc_index])
            if starts_with(sbd_pc_raw, "+") or starts_with(sbd_pc_raw, "-") then
                _sbd_fail("clock duration parts must not contain signs")
            end
            if contains(sbd_pc_raw, "e") or contains(sbd_pc_raw, "E") then
                _sbd_fail("clock duration parts must be plain numbers")
            end
            if sbd_pc_index < sbd_pc_count - 1 then
                if contains(sbd_pc_raw, ".") then
                    _sbd_fail("clock duration hours and minutes must be whole numbers")
                end
            end
            set sbd_pc_part to _sbd_plain_number(sbd_pc_parts[sbd_pc_index])
            if sbd_pc_part is nothing then
                _sbd_fail("clock duration contains an invalid number")
            end
            set sbd_pc_values to push(sbd_pc_values, sbd_pc_part)
            set sbd_pc_index to sbd_pc_index + 1
        end
        if sbd_pc_count is 2 then
            if sbd_pc_values[0] < 0 or sbd_pc_values[1] < 0 then
                _sbd_fail("clock duration parts must not be negative")
            end
            if sbd_pc_values[1] >= 60 then
                _sbd_fail("clock duration seconds must be less than 60")
            end
            give back sbd_pc_values[0] * 60 + sbd_pc_values[1]
        end
        if sbd_pc_values[0] < 0 or sbd_pc_values[1] < 0 or sbd_pc_values[2] < 0 then
            _sbd_fail("clock duration parts must not be negative")
        end
        if sbd_pc_values[1] >= 60 or sbd_pc_values[2] >= 60 then
            _sbd_fail("clock duration minutes and seconds must be less than 60")
        end
        give back sbd_pc_values[0] * 3600 + sbd_pc_values[1] * 60 + sbd_pc_values[2]
    end
    to _sbd_parse_text(source)
        if length(source) > SBD_MAX_TEXT_LENGTH then
            _sbd_fail("duration text is too long")
        end
        set sbd_pt_body to _sbs_strip_bom(trim(source))
        set sbd_pt_body to trim(sbd_pt_body)
        if sbd_pt_body is "" then
            _sbd_fail("duration must not be empty")
        end
        if length(sbd_pt_body) > SBD_MAX_TEXT_LENGTH then
            _sbd_fail("duration text is too long")
        end
        set sbd_pt_negative to no
        set sbd_pt_first to text.slice(sbd_pt_body, 0, 1)
        if sbd_pt_first is "+" or sbd_pt_first is "-" then
            if sbd_pt_first is "-" then
                set sbd_pt_negative to yes
            end
            set sbd_pt_body to trim(text.slice(sbd_pt_body, 1, length(sbd_pt_body) - 1))
        end
        if sbd_pt_body is "" then
            _sbd_fail("duration must include a value")
        end
        if _sbd_has_digit_group_separator(sbd_pt_body) then
            _sbd_fail("duration has an ambiguous digit separator")
        end
        set sbd_pt_marker to text.slice(sbd_pt_body, 0, 1)
        if sbd_pt_marker is "P" or sbd_pt_marker is "p" then
            set sbd_pt_total to _sbd_parse_iso(sbd_pt_body)
            if sbd_pt_negative then
                give back 0 - sbd_pt_total
            end
            give back sbd_pt_total
        end
        if contains(sbd_pt_body, ":") then
            set sbd_pt_total to _sbd_parse_clock(sbd_pt_body)
            if sbd_pt_negative then
                give back 0 - sbd_pt_total
            end
            give back sbd_pt_total
        end
        set sbd_pt_working to lowercase(sbd_pt_body)
        set sbd_pt_working to text.replace(sbd_pt_working, ",", " ")
        set sbd_pt_working to text.replace(sbd_pt_working, ";", " ")
        set sbd_pt_working to text.replace(sbd_pt_working, "&", " ")
        set sbd_pt_working to text.replace(sbd_pt_working, " and ", " ")
        set sbd_pt_working to text.replace(sbd_pt_working, " plus ", " ")
        set sbd_pt_index to 0
        set sbd_pt_length to length(sbd_pt_working)
        set sbd_pt_total to 0
        set sbd_pt_seen to no
        set sbd_pt_bare_unit to no
        while sbd_pt_index < sbd_pt_length
            set sbd_pt_character to text.slice(sbd_pt_working, sbd_pt_index, 1)
            if _sbd_is_separator(sbd_pt_character) then
                set sbd_pt_index to sbd_pt_index + 1
            else
                if sbd_pt_bare_unit then
                    _sbd_fail("duration has an ambiguous unseparated number")
                end
                if sbd_pt_character is "+" or sbd_pt_character is "-" then
                    _sbd_fail("duration components must not contain signs")
                end
                set sbd_pt_parsed to _sbd_parse_number(sbd_pt_working, sbd_pt_index)
                set sbd_pt_index to sbd_pt_parsed.finish
                while sbd_pt_index < sbd_pt_length
                    set sbd_pt_space to text.slice(sbd_pt_working, sbd_pt_index, 1)
                    if sbd_pt_space is " " or sbd_pt_space is "\t" then
                        set sbd_pt_index to sbd_pt_index + 1
                    else
                        break
                    end
                end
                set sbd_pt_unit_start to sbd_pt_index
                while sbd_pt_index < sbd_pt_length
                    if _sbd_is_unit_character(text.slice(sbd_pt_working, sbd_pt_index, 1)) then
                        set sbd_pt_index to sbd_pt_index + 1
                    else
                        break
                    end
                end
                set sbd_pt_unit to text.slice(sbd_pt_working, sbd_pt_unit_start, sbd_pt_index - sbd_pt_unit_start)
                if sbd_pt_unit is "" then
                    set sbd_pt_factor to 1
                    set sbd_pt_bare_unit to yes
                else
                    set sbd_pt_factor to _sbd_unit_seconds(sbd_pt_unit)
                    set sbd_pt_bare_unit to no
                end
                set sbd_pt_total to sbd_pt_total + sbd_pt_parsed.value * sbd_pt_factor
                set sbd_pt_seen to yes
            end
        end
        if not sbd_pt_seen then
            _sbd_fail("duration must contain a number")
        end
        if sbd_pt_negative then
            give back 0 - sbd_pt_total
        end
        give back sbd_pt_total
    end
    to _sbd_parse_record(source)
        set sbd_pr_total to 0
        set sbd_pr_found to no
        for each sbd_pr_key in SBD_RECORD_UNITS
            if sbd_pr_key is in keys(source) then
                set sbd_pr_value to collections.field(source, sbd_pr_key)
                if not is_number(sbd_pr_value) then
                    _sbd_fail("duration field '" + sbd_pr_key + "' must be a number")
                end
                set sbd_pr_total to sbd_pr_total + sbd_pr_value * _sbd_unit_seconds(sbd_pr_key)
                set sbd_pr_found to yes
            end
        end
        if "value" is in keys(source) then
            set sbd_pr_value to collections.field(source, "value")
            if not is_number(sbd_pr_value) then
                _sbd_fail("duration value field must be a number")
            end
            set sbd_pr_unit to ""
            if "unit" is in keys(source) then
                set sbd_pr_unit to collections.field(source, "unit")
            end
            if _sbs_has_unit(sbd_pr_unit) then
                set sbd_pr_total to sbd_pr_total + sbd_pr_value * _sbd_unit_seconds(sbd_pr_unit)
            else
                set sbd_pr_total to sbd_pr_total + sbd_pr_value
            end
            set sbd_pr_found to yes
        end
        if not sbd_pr_found then
            _sbd_fail("duration record needs a recognized field")
        end
        give back sbd_pr_total
    end
    to parse_duration(source, unit)
        if is_number(source) then
            if not _sbs_is_finite_number(source) then
                _sbd_fail("duration must be a finite number")
            end
            set sbd_pd_result to source
            if _sbs_has_unit(unit) then
                set sbd_pd_result to source * _sbd_unit_seconds(unit)
            end
            if not _sbs_is_finite_number(sbd_pd_result) then
                _sbd_fail("duration is out of range")
            end
            give back sbd_pd_result
        end
        if is_record(source) then
            set sbd_pd_result to _sbd_parse_record(source)
            if not _sbs_is_finite_number(sbd_pd_result) then
                _sbd_fail("duration is out of range")
            end
            give back sbd_pd_result
        end
        if not is_text(source) then
            _sbd_fail("duration must be text, a number, or a duration record")
        end
        if length(source) > SBD_MAX_TEXT_LENGTH then
            _sbd_fail("duration text is too long")
        end
        if _sbs_has_unit(unit) then
            set sbd_pd_plain to _sbd_plain_number(source)
            if sbd_pd_plain is not nothing then
                set sbd_pd_result to sbd_pd_plain * _sbd_unit_seconds(unit)
                if not _sbs_is_finite_number(sbd_pd_result) then
                    _sbd_fail("duration is out of range")
                end
                give back sbd_pd_result
            end
        end
        set sbd_pd_result to _sbd_parse_text(source)
        if not _sbs_is_finite_number(sbd_pd_result) then
            _sbd_fail("duration is out of range")
        end
        give back sbd_pd_result
    end
    to _sbd_round(value, precision)
        set sbd_rnd_factor to math.pow(10, precision)
        set sbd_rnd_scaled to value * sbd_rnd_factor
        if not _sbs_is_finite_number(sbd_rnd_scaled) then
            _sbd_fail("duration is out of range")
        end
        give back math.round(sbd_rnd_scaled) / sbd_rnd_factor
    end
    to _sbd_pad(number, width)
        set sbd_pad_text to to_text(number)
        while length(sbd_pad_text) < width
            set sbd_pad_text to "0" + sbd_pad_text
        end
        give back sbd_pad_text
    end
    to _sbd_precision(options)
        set sbd_prec_value to _sbs_field(options, "precision", _sbs_field(options, "decimals", 3))
        if is_text(sbd_prec_value) then
            set sbd_prec_value to to_number(sbd_prec_value)
        end
        if not is_number(sbd_prec_value) then
            _sbd_fail("precision must be a number")
        end
        if not _sbs_is_finite_number(sbd_prec_value) then
            _sbd_fail("precision must be a finite number")
        end
        if sbd_prec_value is not math.floor(sbd_prec_value) then
            _sbd_fail("precision must be a whole number")
        end
        if sbd_prec_value < 0 then
            _sbd_fail("precision must not be negative")
        end
        if sbd_prec_value > 9 then
            set sbd_prec_value to 9
        end
        give back sbd_prec_value
    end
    to _sbd_max_units(options)
        set sbd_mu_value to _sbs_field(options, "max_units", _sbs_field(options, "maxUnits", 0))
        if is_text(sbd_mu_value) then
            set sbd_mu_value to to_number(sbd_mu_value)
        end
        if not is_number(sbd_mu_value) then
            _sbd_fail("max_units must be a number")
        end
        if not _sbs_is_finite_number(sbd_mu_value) then
            _sbd_fail("max_units must be a finite number")
        end
        if sbd_mu_value is not math.floor(sbd_mu_value) then
            _sbd_fail("max_units must be a whole number")
        end
        if sbd_mu_value < 0 then
            _sbd_fail("max_units must not be negative")
        end
        give back sbd_mu_value
    end
    to _sbd_mode(value)
        if not is_text(value) then
            _sbd_fail("duration format mode must be text")
        end
        set sbd_mode_text to lowercase(trim(value))
        if sbd_mode_text is "short" or sbd_mode_text is "compact" then
            give back "short"
        end
        if sbd_mode_text is "default" or sbd_mode_text is "natural" then
            give back "short"
        end
        if sbd_mode_text is "long" or sbd_mode_text is "words" then
            give back "long"
        end
        if sbd_mode_text is "human" or sbd_mode_text is "friendly" then
            give back "long"
        end
        if sbd_mode_text is "clock" or sbd_mode_text is "hms" then
            give back "clock"
        end
        if sbd_mode_text is "stopwatch" then
            give back "clock"
        end
        if sbd_mode_text is "iso" or sbd_mode_text is "iso8601" then
            give back "iso"
        end
        if sbd_mode_text is "iso-8601" or sbd_mode_text is "iso_8601" then
            give back "iso"
        end
        give back "unit"
    end
    to _sbd_make_part(amount, label, precision, use_space)
        set sbd_mp_text to _sbs_format_number(amount, precision)
        if use_space then
            give back sbd_mp_text + " " + label
        end
        give back sbd_mp_text + label
    end
    to _sbd_join_parts(parts, long_form)
        if length(parts) is 0 then
            give back ""
        end
        if length(parts) is 1 then
            give back parts[0]
        end
        if not long_form then
            give back join(parts, " ")
        end
        set sbd_jp_out to ""
        set sbd_jp_index to 0
        set sbd_jp_last to length(parts) - 1
        while sbd_jp_index < sbd_jp_last
            if sbd_jp_index > 0 then
                set sbd_jp_out to sbd_jp_out + ", "
            end
            set sbd_jp_out to sbd_jp_out + parts[sbd_jp_index]
            set sbd_jp_index to sbd_jp_index + 1
        end
        give back sbd_jp_out + " and " + parts[sbd_jp_last]
    end
    to _sbd_format_subsecond(absolute_value, precision, use_space, long_form)
        set sbd_sf_chosen to 3
        if absolute_value >= 0.001 then
            set sbd_sf_chosen to 1
        else if absolute_value >= 0.000001 then
            set sbd_sf_chosen to 2
        end
        set sbd_sf_factor to SBD_SUBSECOND_FACTORS[sbd_sf_chosen]
        set sbd_sf_amount to _sbd_round(absolute_value / sbd_sf_factor, precision)
        while sbd_sf_amount >= 1000 and sbd_sf_chosen > 0
            set sbd_sf_chosen to sbd_sf_chosen - 1
            set sbd_sf_factor to SBD_SUBSECOND_FACTORS[sbd_sf_chosen]
            set sbd_sf_amount to _sbd_round(absolute_value / sbd_sf_factor, precision)
        end
        set sbd_sf_label to SBD_SUBSECOND_SHORT[sbd_sf_chosen]
        if long_form then
            if sbd_sf_amount is 1 then
                set sbd_sf_label to SBD_SUBSECOND_SINGULAR[sbd_sf_chosen]
            else
                set sbd_sf_label to SBD_SUBSECOND_PLURAL[sbd_sf_chosen]
            end
        end
        give back _sbd_make_part(sbd_sf_amount, sbd_sf_label, precision, use_space)
    end
    to _sbd_format_short(seconds_value, precision, max_units, use_space, long_form)
        set sbd_fs_absolute to seconds_value
        set sbd_fs_negative to no
        if sbd_fs_absolute < 0 then
            set sbd_fs_negative to yes
            set sbd_fs_absolute to 0 - sbd_fs_absolute
        end
        if sbd_fs_absolute is 0 then
            set sbd_fs_zero_label to "s"
            if long_form then
                set sbd_fs_zero_label to "seconds"
            end
            give back _sbd_make_part(0, sbd_fs_zero_label, 0, use_space)
        end
        if sbd_fs_absolute < 1 then
            set sbd_fs_result to _sbd_format_subsecond(sbd_fs_absolute, precision, use_space, long_form)
            if sbd_fs_negative and _sbd_round(sbd_fs_absolute * 1000000000, precision) is not 0 then
                give back "-" + sbd_fs_result
            end
            give back sbd_fs_result
        end
        set sbd_fs_absolute to _sbd_round(sbd_fs_absolute, precision)
        set sbd_fs_parts to []
        set sbd_fs_remaining to sbd_fs_absolute
        set sbd_fs_index to 0
        set sbd_fs_last to length(SBD_PERIOD_FACTORS) - 1
        while sbd_fs_index <= sbd_fs_last
            set sbd_fs_factor to SBD_PERIOD_FACTORS[sbd_fs_index]
            if sbd_fs_remaining < sbd_fs_factor and sbd_fs_index < sbd_fs_last then
                set sbd_fs_index to sbd_fs_index + 1
            else
                if sbd_fs_index is sbd_fs_last then
                    set sbd_fs_amount to _sbd_round(sbd_fs_remaining, precision)
                    set sbd_fs_remaining to 0
                    if sbd_fs_amount > 0 then
                        set sbd_fs_label to SBD_PERIOD_SHORT[sbd_fs_index]
                        if long_form then
                            if sbd_fs_amount is 1 then
                                set sbd_fs_label to SBD_PERIOD_SINGULAR[sbd_fs_index]
                            else
                                set sbd_fs_label to SBD_PERIOD_PLURAL[sbd_fs_index]
                            end
                        end
                        set sbd_fs_parts to push(sbd_fs_parts, _sbd_make_part(sbd_fs_amount, sbd_fs_label, precision, use_space))
                    end
                else
                    set sbd_fs_amount to math.floor(sbd_fs_remaining / sbd_fs_factor)
                    if sbd_fs_amount > 0 then
                        set sbd_fs_remaining to sbd_fs_remaining - sbd_fs_amount * sbd_fs_factor
                        set sbd_fs_label to SBD_PERIOD_SHORT[sbd_fs_index]
                        if long_form then
                            if sbd_fs_amount is 1 then
                                set sbd_fs_label to SBD_PERIOD_SINGULAR[sbd_fs_index]
                            else
                                set sbd_fs_label to SBD_PERIOD_PLURAL[sbd_fs_index]
                            end
                        end
                        set sbd_fs_parts to push(sbd_fs_parts, _sbd_make_part(sbd_fs_amount, sbd_fs_label, 0, use_space))
                    end
                end
                set sbd_fs_index to sbd_fs_index + 1
            end
            if max_units > 0 then
                if length(sbd_fs_parts) >= max_units then
                    break
                end
            end
        end
        set sbd_fs_result to _sbd_join_parts(sbd_fs_parts, long_form)
        if sbd_fs_negative then
            give back "-" + sbd_fs_result
        end
        give back sbd_fs_result
    end
    to _sbd_format_clock(seconds_value, precision)
        set sbd_fc_absolute to seconds_value
        set sbd_fc_negative to no
        if sbd_fc_absolute < 0 then
            set sbd_fc_negative to yes
            set sbd_fc_absolute to 0 - sbd_fc_absolute
        end
        set sbd_fc_scale to math.pow(10, precision)
        set sbd_fc_scaled_total to sbd_fc_absolute * sbd_fc_scale
        if not _sbs_is_finite_number(sbd_fc_scaled_total) then
            _sbd_fail("duration is out of range")
        end
        set sbd_fc_total_units to math.round(sbd_fc_scaled_total)
        if sbd_fc_total_units is 0 then
            set sbd_fc_negative to no
        end
        set sbd_fc_hour_units to 3600 * sbd_fc_scale
        set sbd_fc_minute_units to 60 * sbd_fc_scale
        set sbd_fc_hours to math.floor(sbd_fc_total_units / sbd_fc_hour_units)
        set sbd_fc_remaining to sbd_fc_total_units - sbd_fc_hours * sbd_fc_hour_units
        set sbd_fc_minutes to math.floor(sbd_fc_remaining / sbd_fc_minute_units)
        set sbd_fc_remaining to sbd_fc_remaining - sbd_fc_minutes * sbd_fc_minute_units
        set sbd_fc_seconds to sbd_fc_remaining / sbd_fc_scale
        set sbd_fc_seconds_text to _sbs_format_number(sbd_fc_seconds, precision)
        if sbd_fc_seconds < 10 then
            set sbd_fc_seconds_text to "0" + sbd_fc_seconds_text
        end
        set sbd_fc_hours_text to to_text(sbd_fc_hours)
        if length(sbd_fc_hours_text) < 2 then
            set sbd_fc_hours_text to "0" + sbd_fc_hours_text
        end
        set sbd_fc_result to sbd_fc_hours_text + ":" + _sbd_pad(sbd_fc_minutes, 2) + ":" + sbd_fc_seconds_text
        if sbd_fc_negative then
            give back "-" + sbd_fc_result
        end
        give back sbd_fc_result
    end
    to _sbd_format_iso(seconds_value, precision)
        set sbd_fi_absolute to seconds_value
        set sbd_fi_negative to no
        if sbd_fi_absolute < 0 then
            set sbd_fi_negative to yes
            set sbd_fi_absolute to 0 - sbd_fi_absolute
        end
        set sbd_fi_scale to math.pow(10, precision)
        set sbd_fi_scaled_total to sbd_fi_absolute * sbd_fi_scale
        if not _sbs_is_finite_number(sbd_fi_scaled_total) then
            _sbd_fail("duration is out of range")
        end
        set sbd_fi_total_units to math.round(sbd_fi_scaled_total)
        if sbd_fi_total_units is 0 then
            set sbd_fi_negative to no
        end
        set sbd_fi_day_units to 86400 * sbd_fi_scale
        set sbd_fi_hour_units to 3600 * sbd_fi_scale
        set sbd_fi_minute_units to 60 * sbd_fi_scale
        set sbd_fi_days to math.floor(sbd_fi_total_units / sbd_fi_day_units)
        set sbd_fi_remaining to sbd_fi_total_units - sbd_fi_days * sbd_fi_day_units
        set sbd_fi_hours to math.floor(sbd_fi_remaining / sbd_fi_hour_units)
        set sbd_fi_remaining to sbd_fi_remaining - sbd_fi_hours * sbd_fi_hour_units
        set sbd_fi_minutes to math.floor(sbd_fi_remaining / sbd_fi_minute_units)
        set sbd_fi_remaining to sbd_fi_remaining - sbd_fi_minutes * sbd_fi_minute_units
        set sbd_fi_seconds to sbd_fi_remaining / sbd_fi_scale
        set sbd_fi_result to "P"
        if sbd_fi_days > 0 then
            set sbd_fi_result to sbd_fi_result + to_text(sbd_fi_days) + "D"
        end
        if sbd_fi_hours > 0 or sbd_fi_minutes > 0 or sbd_fi_seconds > 0 then
            set sbd_fi_result to sbd_fi_result + "T"
            if sbd_fi_hours > 0 then
                set sbd_fi_result to sbd_fi_result + to_text(sbd_fi_hours) + "H"
            end
            if sbd_fi_minutes > 0 then
                set sbd_fi_result to sbd_fi_result + to_text(sbd_fi_minutes) + "M"
            end
            if sbd_fi_seconds > 0 then
                set sbd_fi_result to sbd_fi_result + _sbs_format_number(sbd_fi_seconds, precision) + "S"
            end
        end
        if sbd_fi_result is "P" then
            set sbd_fi_result to "PT0S"
        end
        if sbd_fi_negative then
            give back "-" + sbd_fi_result
        end
        give back sbd_fi_result
    end
    to _sbd_format_in_unit(seconds_value, unit, precision, use_space)
        set sbd_fu_factor to _sbd_unit_seconds(unit)
        set sbd_fu_amount to seconds_value / sbd_fu_factor
        if not _sbs_is_finite_number(sbd_fu_amount) then
            _sbd_fail("duration is out of range")
        end
        set sbd_fu_text to _sbs_format_number(sbd_fu_amount, precision)
        set sbd_fu_label to trim(unit)
        if use_space then
            give back sbd_fu_text + " " + sbd_fu_label
        end
        give back sbd_fu_text + sbd_fu_label
    end
    to format_duration(value, options)
        set sbd_fd_seconds to parse_duration(value, nothing)
        set sbd_fd_mode to "short"
        set sbd_fd_use_space to no
        set sbd_fd_space_given to no
        set sbd_fd_precision to 3
        set sbd_fd_max_units to 0
        set sbd_fd_explicit_unit to nothing
        set sbd_fd_options_kind to "none"
        if options is nothing then
            set sbd_fd_options_kind to "none"
        else if is_text(options) then
            set sbd_fd_options_kind to "text"
        else if is_record(options) then
            set sbd_fd_options_kind to "record"
        else
            _sbd_fail("duration format options must be text, a record, or nothing")
        end
        if sbd_fd_options_kind is "text" then
            if trim(options) is not "" then
                set sbd_fd_text_mode to _sbd_mode(options)
                if sbd_fd_text_mode is "unit" then
                    set sbd_fd_explicit_unit to trim(options)
                else
                    set sbd_fd_mode to sbd_fd_text_mode
                end
            end
        end
        if sbd_fd_options_kind is "record" then
            set sbd_fd_precision to _sbd_precision(options)
            set sbd_fd_max_units to _sbd_max_units(options)
            if "space" is in keys(options) then
                set sbd_fd_use_space to _sbs_flag(collections.field(options, "space"))
                set sbd_fd_space_given to yes
            end
            if "mode" is in keys(options) then
                set sbd_fd_record_mode to _sbd_mode(collections.field(options, "mode"))
                if sbd_fd_record_mode is "unit" then
                    set sbd_fd_explicit_unit to collections.field(options, "mode")
                else
                    set sbd_fd_mode to sbd_fd_record_mode
                end
            end
            if "units" is in keys(options) then
                set sbd_fd_units_mode to _sbd_mode(collections.field(options, "units"))
                if sbd_fd_units_mode is "unit" then
                    set sbd_fd_explicit_unit to collections.field(options, "units")
                else
                    set sbd_fd_mode to sbd_fd_units_mode
                end
            end
            if "long" is in keys(options) then
                if _sbs_flag(collections.field(options, "long")) then
                    set sbd_fd_mode to "long"
                end
            end
            if "clock" is in keys(options) then
                if _sbs_flag(collections.field(options, "clock")) then
                    set sbd_fd_mode to "clock"
                end
            end
            if "iso" is in keys(options) then
                if _sbs_flag(collections.field(options, "iso")) then
                    set sbd_fd_mode to "iso"
                end
            end
            if "unit" is in keys(options) then
                set sbd_fd_explicit_unit to collections.field(options, "unit")
            end
        end
        if sbd_fd_explicit_unit is nothing then
            if sbd_fd_mode is "long" and sbd_fd_space_given is no then
                set sbd_fd_use_space to yes
            end
        end
        if sbd_fd_explicit_unit is not nothing then
            give back _sbd_format_in_unit(sbd_fd_seconds, sbd_fd_explicit_unit, sbd_fd_precision, sbd_fd_use_space)
        end
        if sbd_fd_mode is "clock" then
            give back _sbd_format_clock(sbd_fd_seconds, sbd_fd_precision)
        end
        if sbd_fd_mode is "iso" then
            give back _sbd_format_iso(sbd_fd_seconds, sbd_fd_precision)
        end
        if sbd_fd_mode is "long" then
            give back _sbd_format_short(sbd_fd_seconds, sbd_fd_precision, sbd_fd_max_units, sbd_fd_use_space, yes)
        end
        give back _sbd_format_short(sbd_fd_seconds, sbd_fd_precision, sbd_fd_max_units, sbd_fd_use_space, no)
    end
    export parse_size
    export format_size
    export to_bytes
    export to_bits
    export compare_sizes
    export parse_duration
    export format_duration
end
