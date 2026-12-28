module data_human_bytes
    constant DHB_MAX_SAFE to 9007199254740991
    constant DHB_MAX_TEXT_LENGTH to 512
    constant DHB_MAX_EXPONENT to 8
    constant DHB_DIGITS to "0123456789"
    constant DHB_SI_SYMBOLS to ["B", "KB", "MB", "GB", "TB", "PB", "EB", "ZB", "YB"]
    constant DHB_IEC_SYMBOLS to ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB", "ZiB", "YiB"]
    constant DHB_SI_KEYS to ["b", "kb", "mb", "gb", "tb", "pb", "eb", "zb", "yb"]
    constant DHB_IEC_KEYS to ["b", "kib", "mib", "gib", "tib", "pib", "eib", "zib", "yib"]
    constant DHB_SI_LONG to ["byte", "kilobyte", "megabyte", "gigabyte", "terabyte", "petabyte", "exabyte", "zettabyte", "yottabyte"]
    constant DHB_IEC_LONG to ["byte", "kibibyte", "mebibyte", "gibibyte", "tebibyte", "pebibyte", "exbibyte", "zebibyte", "yobibyte"]

    to _dhb_fail(reason)
        assert(no, "data_human_bytes: " + reason)
        give back nothing
    end

    to _dhb_is_digit(character)
        if is_text(character) then
            if length(character) is 1 then
                give back text.index_of(DHB_DIGITS, character) is not nothing
            end
        end
        give back no
    end

    to _dhb_all_digits(source)
        if not is_text(source) then
            give back no
        end
        if length(source) is 0 then
            give back no
        end
        set dhb_ad_index to 0
        while dhb_ad_index < length(source)
            if not _dhb_is_digit(text.slice(source, dhb_ad_index, 1)) then
                give back no
            end
            set dhb_ad_index to dhb_ad_index + 1
        end
        give back yes
    end

    to _dhb_is_space(character)
        if character is " " or character is "\t" or character is "\n" or character is "\r" then
            give back yes
        end
        give back no
    end

    to _dhb_index_of(items, value)
        set dhb_io_index to 0
        while dhb_io_index < length(items)
            if items[dhb_io_index] is value then
                give back dhb_io_index
            end
            set dhb_io_index to dhb_io_index + 1
        end
        give back nothing
    end

    to _dhb_is_whole(value)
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
        if math.abs(value) > DHB_MAX_SAFE then
            give back no
        end
        give back yes
    end

    to _dhb_try_number(value)
        if type_of(value) is "decimal" then
            set dhb_tn_ok to yes
            set dhb_tn_number to 0
            try
                set dhb_tn_number to decimal.to_number(value)
            catch dhb_tn_problem
                set dhb_tn_ok to no
            end
            if dhb_tn_ok is no then
                give back nothing
            end
            set value to dhb_tn_number
        end
        if not _dhb_is_whole(value) then
            give back nothing
        end
        give back value
    end

    to _dhb_flag(value)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_text(value) then
            set dhb_f_text to lowercase(trim(value))
            if dhb_f_text is "yes" or dhb_f_text is "true" or dhb_f_text is "1" then
                give back yes
            end
            give back no
        end
        if is_number(value) then
            give back value is not 0
        end
        give back no
    end

    to _dhb_field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end

    to _dhb_precision(value)
        if value is nothing then
            give back nothing
        end
        if is_text(value) then
            set dhb_p_text to trim(value)
            if not _dhb_all_digits(dhb_p_text) then
                _dhb_fail("precision must be a whole number")
            end
            set value to to_number(dhb_p_text)
        end
        set dhb_p_number to _dhb_try_number(value)
        if dhb_p_number is nothing then
            _dhb_fail("precision must be a whole number")
        end
        if dhb_p_number < 0 then
            _dhb_fail("precision must not be negative")
        end
        if dhb_p_number > 12 then
            set dhb_p_number to 12
        end
        give back dhb_p_number
    end

    to _dhb_base_number(value)
        if is_text(value) then
            set dhb_bn_text to trim(value)
            if not _dhb_all_digits(dhb_bn_text) then
                _dhb_fail("base must be 1000 or 1024")
            end
            set value to to_number(dhb_bn_text)
        end
        set dhb_bn_number to _dhb_try_number(value)
        if dhb_bn_number is nothing then
            _dhb_fail("base must be 1000 or 1024")
        end
        if dhb_bn_number is not 1000 and dhb_bn_number is not 1024 then
            _dhb_fail("base must be 1000 or 1024")
        end
        give back dhb_bn_number
    end

    to _dhb_format_options(options, precision_override)
        set dhb_fo_base to 1024
        set dhb_fo_precision to 2
        set dhb_fo_space to yes
        if options is not nothing then
            if is_number(options) then
                set dhb_fo_number to _dhb_try_number(options)
                if dhb_fo_number is nothing then
                    _dhb_fail("format options must be a base, precision, text, or record")
                end
                if dhb_fo_number is 1000 or dhb_fo_number is 1024 then
                    set dhb_fo_base to dhb_fo_number
                else
                    set dhb_fo_precision to _dhb_precision(dhb_fo_number)
                end
            else if is_text(options) then
                set dhb_fo_key to lowercase(trim(options))
                set dhb_fo_key to text.replace(dhb_fo_key, " ", "")
                set dhb_fo_key to text.replace(dhb_fo_key, "_", "")
                set dhb_fo_key to text.replace(dhb_fo_key, "-", "")
                if dhb_fo_key is "binary" or dhb_fo_key is "iec" or dhb_fo_key is "base2" or dhb_fo_key is "base1024" or dhb_fo_key is "1024" then
                    set dhb_fo_base to 1024
                else if dhb_fo_key is "decimal" or dhb_fo_key is "si" or dhb_fo_key is "base10" or dhb_fo_key is "base1000" or dhb_fo_key is "1000" then
                    set dhb_fo_base to 1000
                else if starts_with(dhb_fo_key, "base=") then
                    set dhb_fo_base to _dhb_base_number(text.slice(dhb_fo_key, 5, length(dhb_fo_key) - 5))
                else if starts_with(dhb_fo_key, "precision=") then
                    set dhb_fo_precision to _dhb_precision(text.slice(dhb_fo_key, 10, length(dhb_fo_key) - 10))
                else if starts_with(dhb_fo_key, "decimals=") then
                    set dhb_fo_precision to _dhb_precision(text.slice(dhb_fo_key, 9, length(dhb_fo_key) - 9))
                else if dhb_fo_key is not "" then
                    _dhb_fail("unknown format option '" + options + "'")
                end
            else if is_record(options) then
                if "binary" is in keys(options) then
                    if _dhb_flag(_dhb_field(options, "binary", no)) then
                        set dhb_fo_base to 1024
                    else
                        set dhb_fo_base to 1000
                    end
                end
                if "base" is in keys(options) then
                    set dhb_fo_base to _dhb_base_number(_dhb_field(options, "base", 1024))
                end
                if "precision" is in keys(options) then
                    set dhb_fo_precision to _dhb_precision(_dhb_field(options, "precision", 2))
                else if "decimals" is in keys(options) then
                    set dhb_fo_precision to _dhb_precision(_dhb_field(options, "decimals", 2))
                end
                if "space" is in keys(options) then
                    set dhb_fo_space to _dhb_flag(_dhb_field(options, "space", yes))
                end
            else
                _dhb_fail("format options must be a base, precision, text, or record")
            end
        end
        if precision_override is not nothing then
            set dhb_fo_precision to _dhb_precision(precision_override)
        end
        give back {base: dhb_fo_base, precision: dhb_fo_precision, space: dhb_fo_space}
    end

    to _dhb_requested_base(options)
        if options is nothing then
            give back nothing
        end
        if is_number(options) then
            set dhb_rb_number to _dhb_try_number(options)
            if dhb_rb_number is nothing then
                give back nothing
            end
            if dhb_rb_number is 1000 or dhb_rb_number is 1024 then
                give back dhb_rb_number
            end
            give back nothing
        end
        if is_text(options) then
            set dhb_rb_key to lowercase(trim(options))
            set dhb_rb_key to text.replace(dhb_rb_key, " ", "")
            set dhb_rb_key to text.replace(dhb_rb_key, "_", "")
            set dhb_rb_key to text.replace(dhb_rb_key, "-", "")
            if dhb_rb_key is "binary" or dhb_rb_key is "iec" or dhb_rb_key is "base2" or dhb_rb_key is "base1024" or dhb_rb_key is "1024" then
                give back 1024
            end
            if dhb_rb_key is "decimal" or dhb_rb_key is "si" or dhb_rb_key is "base10" or dhb_rb_key is "base1000" or dhb_rb_key is "1000" then
                give back 1000
            end
            if starts_with(dhb_rb_key, "base=") then
                give back _dhb_base_number(text.slice(dhb_rb_key, 5, length(dhb_rb_key) - 5))
            end
            if dhb_rb_key is "" then
                give back nothing
            end
            _dhb_fail("unknown parse option '" + options + "'")
        end
        if is_record(options) then
            if "base" is in keys(options) then
                give back _dhb_base_number(_dhb_field(options, "base", 1024))
            end
            if "binary" is in keys(options) then
                if _dhb_flag(_dhb_field(options, "binary", no)) then
                    give back 1024
                end
                give back 1000
            end
            give back nothing
        end
        _dhb_fail("parse options must be a base, text, or record")
    end

    to _dhb_unit_info(raw_unit, force_base)
        if not is_text(raw_unit) then
            _dhb_fail("unit must be text")
        end
        set dhb_ui_key to lowercase(trim(raw_unit))
        set dhb_ui_key to text.replace(dhb_ui_key, " ", "")
        set dhb_ui_key to text.replace(dhb_ui_key, "_", "")
        set dhb_ui_key to text.replace(dhb_ui_key, "-", "")
        if dhb_ui_key is "" then
            set dhb_ui_key to "b"
        end
        set dhb_ui_index to _dhb_index_of(DHB_SI_KEYS, dhb_ui_key)
        set dhb_ui_is_iec to no
        if dhb_ui_index is nothing then
            set dhb_ui_index to _dhb_index_of(DHB_IEC_KEYS, dhb_ui_key)
            if dhb_ui_index is not nothing then
                set dhb_ui_is_iec to yes
            end
        end
        if dhb_ui_index is nothing then
            set dhb_ui_index to _dhb_index_of(DHB_SI_LONG, dhb_ui_key)
        end
        if dhb_ui_index is nothing then
            set dhb_ui_index to _dhb_index_of(DHB_IEC_LONG, dhb_ui_key)
            if dhb_ui_index is not nothing then
                set dhb_ui_is_iec to yes
            end
        end
        if dhb_ui_index is nothing then
            if length(dhb_ui_key) > 1 and ends_with(dhb_ui_key, "s") then
                give back _dhb_unit_info(text.slice(dhb_ui_key, 0, length(dhb_ui_key) - 1), force_base)
            end
            _dhb_fail("unknown unit '" + trim(raw_unit) + "'")
        end
        if dhb_ui_index is 0 then
            give back {two: 0, five: 0, symbol: "B", exponent: 0}
        end
        if dhb_ui_is_iec then
            give back {two: 10 * dhb_ui_index, five: 0, symbol: DHB_IEC_SYMBOLS[dhb_ui_index], exponent: dhb_ui_index}
        end
        if force_base is 1024 then
            give back {two: 10 * dhb_ui_index, five: 0, symbol: DHB_IEC_SYMBOLS[dhb_ui_index], exponent: dhb_ui_index}
        end
        give back {two: 3 * dhb_ui_index, five: 3 * dhb_ui_index, symbol: DHB_SI_SYMBOLS[dhb_ui_index], exponent: dhb_ui_index}
    end

    to _dhb_scaled_text(scaled, precision)
        if scaled is 0 then
            give back "0"
        end
        if precision is 0 then
            give back to_text(math.floor(scaled))
        end
        set dhb_st_factor to math.pow(10, precision)
        set dhb_st_whole to math.floor(scaled / dhb_st_factor)
        set dhb_st_frac to scaled - dhb_st_whole * dhb_st_factor
        set dhb_st_frac_text to to_text(dhb_st_frac)
        while length(dhb_st_frac_text) < precision
            set dhb_st_frac_text to "0" + dhb_st_frac_text
        end
        while length(dhb_st_frac_text) > 0 and ends_with(dhb_st_frac_text, "0")
            set dhb_st_frac_text to text.slice(dhb_st_frac_text, 0, length(dhb_st_frac_text) - 1)
        end
        if dhb_st_frac_text is "" then
            give back to_text(dhb_st_whole)
        end
        give back to_text(dhb_st_whole) + "." + dhb_st_frac_text
    end

    to _dhb_do_format(bytes, base, precision, use_space)
        if base is 1024 then
            set dhb_df_units to DHB_IEC_SYMBOLS
        else
            set dhb_df_units to DHB_SI_SYMBOLS
        end
        set dhb_df_exponent to 0
        set dhb_df_amount to bytes
        while dhb_df_amount >= base and dhb_df_exponent < DHB_MAX_EXPONENT
            set dhb_df_amount to dhb_df_amount / base
            set dhb_df_exponent to dhb_df_exponent + 1
        end
        set dhb_df_scale to math.pow(10, precision)
        set dhb_df_scaled to math.round(dhb_df_amount * dhb_df_scale)
        while dhb_df_scaled >= base * dhb_df_scale and dhb_df_exponent < DHB_MAX_EXPONENT
            set dhb_df_exponent to dhb_df_exponent + 1
            set dhb_df_amount to bytes
            set dhb_df_step to 0
            while dhb_df_step < dhb_df_exponent
                set dhb_df_amount to dhb_df_amount / base
                set dhb_df_step to dhb_df_step + 1
            end
            set dhb_df_scaled to math.round(dhb_df_amount * dhb_df_scale)
        end
        set dhb_df_number_text to _dhb_scaled_text(dhb_df_scaled, precision)
        set dhb_df_unit_text to dhb_df_units[dhb_df_exponent]
        if use_space then
            give back dhb_df_number_text + " " + dhb_df_unit_text
        end
        give back dhb_df_number_text + dhb_df_unit_text
    end

    to format_bytes(value, options, precision)
        set dhb_fb_number to _dhb_try_number(value)
        if dhb_fb_number is nothing then
            _dhb_fail("byte count must be a whole number")
        end
        if dhb_fb_number < 0 then
            _dhb_fail("byte count must not be negative")
        end
        if dhb_fb_number > DHB_MAX_SAFE then
            _dhb_fail("byte count overflows the exact integer range")
        end
        set dhb_fb_options to _dhb_format_options(options, precision)
        give back _dhb_do_format(dhb_fb_number, dhb_fb_options.base, dhb_fb_options.precision, dhb_fb_options.space)
    end

    to format_bytes_binary(value, options)
        set dhb_fbb_precision to 2
        if options is not nothing then
            if is_number(options) then
                set dhb_fbb_precision to _dhb_precision(options)
            else if is_text(options) then
                set dhb_fbb_precision to _dhb_precision(options)
            else if is_record(options) then
                set dhb_fbb_precision to _dhb_precision(_dhb_field(options, "precision", _dhb_field(options, "decimals", 2)))
            else
                _dhb_fail("format options must be a precision, text, or record")
            end
        end
        give back format_bytes(value, {base: 1024}, dhb_fbb_precision)
    end

    to humanize_size(value, options, precision)
        give back format_bytes(value, options, precision)
    end

    to _dhb_parse(source, force_base)
        if not is_text(source) then
            _dhb_fail("value must be text")
        end
        set dhb_p_source to trim(source)
        if length(dhb_p_source) is 0 then
            _dhb_fail("value must not be empty")
        end
        if length(dhb_p_source) > DHB_MAX_TEXT_LENGTH then
            _dhb_fail("value must contain at most " + to_text(DHB_MAX_TEXT_LENGTH) + " characters")
        end
        set dhb_p_length to length(dhb_p_source)
        set dhb_p_index to 0
        set dhb_p_first to text.slice(dhb_p_source, 0, 1)
        if dhb_p_first is "-" then
            _dhb_fail("value must not be negative")
        end
        if dhb_p_first is "+" then
            set dhb_p_index to 1
        end
        set dhb_p_int_start to dhb_p_index
        while dhb_p_index < dhb_p_length and _dhb_is_digit(text.slice(dhb_p_source, dhb_p_index, 1))
            set dhb_p_index to dhb_p_index + 1
        end
        set dhb_p_int_digits to text.slice(dhb_p_source, dhb_p_int_start, dhb_p_index - dhb_p_int_start)
        set dhb_p_frac_digits to ""
        if dhb_p_index < dhb_p_length then
            if text.slice(dhb_p_source, dhb_p_index, 1) is "." then
                set dhb_p_index to dhb_p_index + 1
                set dhb_p_frac_start to dhb_p_index
                while dhb_p_index < dhb_p_length and _dhb_is_digit(text.slice(dhb_p_source, dhb_p_index, 1))
                    set dhb_p_index to dhb_p_index + 1
                end
                set dhb_p_frac_digits to text.slice(dhb_p_source, dhb_p_frac_start, dhb_p_index - dhb_p_frac_start)
            end
        end
        if dhb_p_int_digits is "" and dhb_p_frac_digits is "" then
            _dhb_fail("value must contain a number")
        end
        set dhb_p_exponent to 0
        if dhb_p_index < dhb_p_length then
            set dhb_p_marker to text.slice(dhb_p_source, dhb_p_index, 1)
            if dhb_p_marker is "e" or dhb_p_marker is "E" then
                set dhb_p_exp_index to dhb_p_index + 1
                set dhb_p_exp_sign to 1
                if dhb_p_exp_index < dhb_p_length then
                    set dhb_p_exp_marker to text.slice(dhb_p_source, dhb_p_exp_index, 1)
                    if dhb_p_exp_marker is "+" then
                        set dhb_p_exp_index to dhb_p_exp_index + 1
                    else if dhb_p_exp_marker is "-" then
                        set dhb_p_exp_index to dhb_p_exp_index + 1
                        set dhb_p_exp_sign to -1
                    end
                end
                set dhb_p_exp_start to dhb_p_exp_index
                while dhb_p_exp_index < dhb_p_length and _dhb_is_digit(text.slice(dhb_p_source, dhb_p_exp_index, 1))
                    set dhb_p_exp_index to dhb_p_exp_index + 1
                end
                if dhb_p_exp_index > dhb_p_exp_start then
                    set dhb_p_exponent to to_number(text.slice(dhb_p_source, dhb_p_exp_start, dhb_p_exp_index - dhb_p_exp_start)) * dhb_p_exp_sign
                    set dhb_p_index to dhb_p_exp_index
                else
                    if dhb_p_exp_index >= dhb_p_length then
                        _dhb_fail("numeric exponent must contain digits")
                    end
                    if _dhb_is_space(text.slice(dhb_p_source, dhb_p_exp_index, 1)) then
                        _dhb_fail("numeric exponent must contain digits")
                    end
                end
            end
        end
        set dhb_p_unit_text to trim(text.slice(dhb_p_source, dhb_p_index, dhb_p_length - dhb_p_index))
        set dhb_p_info to _dhb_unit_info(dhb_p_unit_text, force_base)
        while length(dhb_p_frac_digits) > 0 and ends_with(dhb_p_frac_digits, "0")
            set dhb_p_frac_digits to text.slice(dhb_p_frac_digits, 0, length(dhb_p_frac_digits) - 1)
        end
        set dhb_p_digits to dhb_p_int_digits + dhb_p_frac_digits
        set dhb_p_coefficient to 0
        set dhb_p_digit_index to 0
        while dhb_p_digit_index < length(dhb_p_digits)
            set dhb_p_digit to text.index_of(DHB_DIGITS, text.slice(dhb_p_digits, dhb_p_digit_index, 1))
            if dhb_p_digit is nothing then
                _dhb_fail("value must contain a number")
            end
            if dhb_p_coefficient > math.floor(DHB_MAX_SAFE / 10) then
                _dhb_fail("byte count overflows the exact integer range")
            end
            set dhb_p_coefficient to dhb_p_coefficient * 10 + dhb_p_digit
            set dhb_p_digit_index to dhb_p_digit_index + 1
        end
        if dhb_p_exponent > 64 or dhb_p_exponent < -64 then
            _dhb_fail("numeric exponent is out of range")
        end
        if dhb_p_exponent > 0 then
            set dhb_p_step to 0
            while dhb_p_step < dhb_p_exponent
                if dhb_p_coefficient > math.floor(DHB_MAX_SAFE / 10) then
                    _dhb_fail("byte count overflows the exact integer range")
                end
                set dhb_p_coefficient to dhb_p_coefficient * 10
                set dhb_p_step to dhb_p_step + 1
            end
        end
        set dhb_p_fraction to length(dhb_p_frac_digits)
        if dhb_p_exponent < 0 then
            set dhb_p_fraction to dhb_p_fraction + (0 - dhb_p_exponent)
        end
        if dhb_p_fraction > DHB_MAX_TEXT_LENGTH then
            _dhb_fail("numeric precision is out of range")
        end
        set dhb_p_twos to dhb_p_fraction
        set dhb_p_fives to dhb_p_fraction
        set dhb_p_unit_twos to dhb_p_info.two
        set dhb_p_unit_fives to dhb_p_info.five
        while dhb_p_twos > 0
            if dhb_p_coefficient % 2 is 0 then
                set dhb_p_coefficient to dhb_p_coefficient / 2
                set dhb_p_twos to dhb_p_twos - 1
            else if dhb_p_unit_twos > 0 then
                set dhb_p_unit_twos to dhb_p_unit_twos - 1
                set dhb_p_twos to dhb_p_twos - 1
            else
                break
            end
        end
        while dhb_p_fives > 0
            if dhb_p_coefficient % 5 is 0 then
                set dhb_p_coefficient to dhb_p_coefficient / 5
                set dhb_p_fives to dhb_p_fives - 1
            else if dhb_p_unit_fives > 0 then
                set dhb_p_unit_fives to dhb_p_unit_fives - 1
                set dhb_p_fives to dhb_p_fives - 1
            else
                break
            end
        end
        set dhb_p_numerator to dhb_p_coefficient
        while dhb_p_unit_twos > 0
            set dhb_p_numerator to dhb_p_numerator * 2
            set dhb_p_unit_twos to dhb_p_unit_twos - 1
        end
        while dhb_p_unit_fives > 0
            set dhb_p_numerator to dhb_p_numerator * 5
            set dhb_p_unit_fives to dhb_p_unit_fives - 1
        end
        set dhb_p_denominator to 1
        while dhb_p_twos > 0
            set dhb_p_denominator to dhb_p_denominator * 2
            set dhb_p_twos to dhb_p_twos - 1
        end
        while dhb_p_fives > 0
            set dhb_p_denominator to dhb_p_denominator * 5
            set dhb_p_fives to dhb_p_fives - 1
        end
        if dhb_p_denominator is 1 then
            set dhb_p_result to dhb_p_numerator
        else
            set dhb_p_result to math.round(dhb_p_numerator / dhb_p_denominator)
        end
        if dhb_p_result > DHB_MAX_SAFE then
            _dhb_fail("byte count overflows the exact integer range")
        end
        give back dhb_p_result
    end

    to parse_bytes(source, options)
        set dhb_pb_base to _dhb_requested_base(options)
        give back _dhb_parse(source, dhb_pb_base)
    end

    to parse_bytes_binary(source, options)
        give back _dhb_parse(source, 1024)
    end

    export format_bytes, parse_bytes, format_bytes_binary, parse_bytes_binary, humanize_size
end
