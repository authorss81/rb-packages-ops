// cli_ansi_color - pure Redblue ANSI terminal colour styling and stripping.
//
// The module emits standard ECMA-48 SGR escape sequences, always resets the
// style after coloured text, converts #rgb/#rrggbb colours to truecolor SGR
// prefixes, removes ANSI/VT escape sequences for plain-text measurement, and
// reports whether a terminal is expected to support colour. No host FFI,
// dependencies or bytecode shims are used.
module cli_ansi_color
    constant ESC to "\u001b"
    constant RESET to "\u001b[0m"
    constant HEX_DIGITS to "0123456789abcdef"
    constant COLOR_SEPARATOR_CLASS to "[ \t\n\r\u000b\u000c\u0085\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000_-]"
    constant COLOR_SEPARATOR_PATTERN to COLOR_SEPARATOR_CLASS + "+"
    constant SEPARATOR_LEADING_PATTERN to "^" + COLOR_SEPARATOR_CLASS + "+"
    constant SEPARATOR_TRAILING_PATTERN to COLOR_SEPARATOR_CLASS + "+$"
    constant ESC_BYTE to 27
    constant BEL_BYTE to 7
    constant CAN_BYTE to 24
    constant SUB_BYTE to 26
    constant BACKSLASH_BYTE to 92
    constant C1_LEAD_BYTE to 194
    constant C1_MIN_BYTE to 128
    constant C1_MAX_BYTE to 159
    constant C1_CSI_BYTE to 155
    constant C1_SS3_BYTE to 143
    constant C1_OSC_BYTE to 157
    constant C1_ST_BYTE to 156
    constant C1_DCS_BYTE to 144
    constant C1_SOS_BYTE to 152
    constant C1_PM_BYTE to 158
    constant C1_APC_BYTE to 159
    constant INTERMEDIATE_MIN_BYTE to 32
    constant INTERMEDIATE_MAX_BYTE to 47
    constant CSI_PARAM_MAX_BYTE to 63
    constant CSI_FINAL_MIN_BYTE to 64
    constant FINAL_MIN_BYTE to 48
    constant FINAL_MAX_BYTE to 126
    // Only a second "[" after CSI is the legacy Linux-console introducer.
    // Treating other parameter, intermediate or final bytes as prefixes (for
    // example the valid final byte "]") makes the scanner swallow following
    // printable text until the next final byte.
    constant CSI_PREFIX_BYTES to [91]
    constant SCAN_NORMAL to 0
    constant SCAN_ESC to 1
    constant SCAN_CSI to 2
    constant SCAN_STRING to 3
    constant SCAN_SS3 to 4
    constant SCAN_ESC_INTERMEDIATE to 5
    constant SCAN_CHUNK_BYTES to 250000

    constant NAMED_COLORS to {
        black: 30,
        red: 31,
        green: 32,
        yellow: 33,
        blue: 34,
        magenta: 35,
        purple: 35,
        cyan: 36,
        aqua: 36,
        white: 37,
        default: 39,
        gray: 90,
        grey: 90,
        bright_black: 90,
        bright_red: 91,
        bright_green: 92,
        bright_yellow: 93,
        bright_blue: 94,
        bright_magenta: 95,
        bright_purple: 95,
        bright_cyan: 96,
        bright_white: 97,
        light_black: 90,
        light_red: 91,
        light_green: 92,
        light_yellow: 93,
        light_blue: 94,
        light_magenta: 95,
        light_purple: 95,
        light_cyan: 96,
        light_white: 97,
        dark_gray: 90,
        dark_grey: 90
    }

    to _fail(cfc_fail_reason)
        assert(no, "cli_ansi_color: " + cfc_fail_reason)
        give back nothing
    end

    to _field(cfc_field_record, cfc_field_key, cfc_field_fallback)
        if is_record(cfc_field_record) then
            if contains(keys(cfc_field_record), cfc_field_key) then
                give back collections.field(cfc_field_record, cfc_field_key)
            end
        end
        give back cfc_field_fallback
    end

    to _has_field(cfc_hf_record, cfc_hf_key)
        if not is_record(cfc_hf_record) then
            give back no
        end
        give back contains(keys(cfc_hf_record), cfc_hf_key)
    end

    to _is_yes(cfc_iy_value)
        if cfc_iy_value is yes then
            give back yes
        end
        if is_number(cfc_iy_value) then
            if cfc_iy_value is 1 then
                give back yes
            end
            give back no
        end
        if is_text(cfc_iy_value) then
            set cfc_iy_word to text.lowercase(text.trim(cfc_iy_value))
            if cfc_iy_word is "yes" or cfc_iy_word is "true" or cfc_iy_word is "1" or cfc_iy_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _is_off_switch(cfc_ios_value)
        if cfc_ios_value is no then
            give back yes
        end
        if is_number(cfc_ios_value) then
            if cfc_ios_value is 0 then
                give back yes
            end
            give back no
        end
        if is_text(cfc_ios_value) then
            set cfc_ios_word to text.lowercase(text.trim(cfc_ios_value))
            if cfc_ios_word is "0" or cfc_ios_word is "false" or cfc_ios_word is "off" or cfc_ios_word is "no" then
                give back yes
            end
        end
        give back no
    end

    to _background_flag(cfc_bf_value)
        if cfc_bf_value is nothing then
            give back no
        end
        if cfc_bf_value is yes then
            give back yes
        end
        if cfc_bf_value is no then
            give back no
        end
        if is_record(cfc_bf_value) then
            if not _has_field(cfc_bf_value, "background") then
                give back no
            end
            give back _background_flag(_field(cfc_bf_value, "background", nothing))
        end
        if is_number(cfc_bf_value) then
            if cfc_bf_value is 1 then
                give back yes
            end
            if cfc_bf_value is 0 then
                give back no
            end
            _fail("background option must be yes/no, 0/1, a text switch, or a record")
        end
        if is_text(cfc_bf_value) then
            set cfc_bf_word to text.lowercase(text.trim(cfc_bf_value))
            if cfc_bf_word is "bg" or cfc_bf_word is "background" or cfc_bf_word is "back" or cfc_bf_word is "yes" or cfc_bf_word is "true" or cfc_bf_word is "1" or cfc_bf_word is "on" then
                give back yes
            end
            if cfc_bf_word is "fg" or cfc_bf_word is "foreground" or cfc_bf_word is "front" or cfc_bf_word is "no" or cfc_bf_word is "false" or cfc_bf_word is "0" or cfc_bf_word is "off" then
                give back no
            end
            _fail("background option must be yes/no, bg/fg, or a record")
        end
        _fail("background option must be yes/no, 0/1, a text switch, or a record")
        give back no
    end

    to _require_text(cfc_rt_value, cfc_rt_label)
        if not is_text(cfc_rt_value) then
            _fail(cfc_rt_label + " must be text")
        end
        give back cfc_rt_value
    end

    to _is_finite_number(cfc_fn_value)
        if not is_number(cfc_fn_value) then
            give back no
        end
        if cfc_fn_value is not cfc_fn_value then
            give back no
        end
        if cfc_fn_value - cfc_fn_value is not 0 then
            give back no
        end
        give back yes
    end

    to _channel(cfc_ch_value, cfc_ch_label)
        if not _is_finite_number(cfc_ch_value) then
            _fail(cfc_ch_label + " must be a finite number")
        end
        if cfc_ch_value is not math.floor(cfc_ch_value) then
            _fail(cfc_ch_label + " must be a whole number")
        end
        if cfc_ch_value < 0 or cfc_ch_value > 255 then
            _fail(cfc_ch_label + " must be between 0 and 255")
        end
        give back cfc_ch_value
    end

    to _trim_separator_edges(cfc_tse_value)
        set cfc_tse_text to regex.replace(cfc_tse_value, SEPARATOR_LEADING_PATTERN, "")
        give back regex.replace(cfc_tse_text, SEPARATOR_TRAILING_PATTERN, "")
    end

    to _normalize_color(cfc_nc_value)
        set cfc_nc_name to text.lowercase(text.trim(cfc_nc_value))
        set cfc_nc_name to regex.replace(cfc_nc_name, COLOR_SEPARATOR_PATTERN, "_")
        while starts_with(cfc_nc_name, "_")
            set cfc_nc_name to text.slice(cfc_nc_name, 1, length(cfc_nc_name) - 1)
        end
        while ends_with(cfc_nc_name, "_")
            set cfc_nc_name to text.slice(cfc_nc_name, 0, length(cfc_nc_name) - 1)
        end
        give back cfc_nc_name
    end

    to _named_code(cfc_nd_name)
        if contains(keys(NAMED_COLORS), cfc_nd_name) then
            give back collections.field(NAMED_COLORS, cfc_nd_name)
        end
        give back nothing
    end

    to _hex_digit(cfc_hd_character)
        give back text.index_of(HEX_DIGITS, text.lowercase(cfc_hd_character))
    end

    to _hex_rgb(cfc_hr_value)
        set cfc_hr_raw to text.lowercase(_require_text(cfc_hr_value, "hex color"))
        set cfc_hr_trimmed to _trim_separator_edges(cfc_hr_raw)
        if starts_with(cfc_hr_trimmed, "#") or starts_with(cfc_hr_trimmed, "0x") then
            set cfc_hr_text to cfc_hr_trimmed
        else
            if cfc_hr_raw is not cfc_hr_trimmed then
                _fail("hex color must not have surrounding separators without a prefix")
            end
            set cfc_hr_text to cfc_hr_raw
        end
        if starts_with(cfc_hr_text, "#") then
            set cfc_hr_text to text.slice(cfc_hr_text, 1, length(cfc_hr_text) - 1)
        else if starts_with(cfc_hr_text, "0x") then
            set cfc_hr_text to text.slice(cfc_hr_text, 2, length(cfc_hr_text) - 2)
        end
        if length(cfc_hr_text) is not 3 and length(cfc_hr_text) is not 6 then
            _fail("hex color must have 3 or 6 hexadecimal digits")
        end
        set cfc_hr_digits to []
        set cfc_hr_index to 0
        while cfc_hr_index < length(cfc_hr_text)
            set cfc_hr_digit to _hex_digit(text.slice(cfc_hr_text, cfc_hr_index, 1))
            if cfc_hr_digit is nothing then
                _fail("hex color contains a non-hexadecimal digit")
            end
            set cfc_hr_digits to push(cfc_hr_digits, cfc_hr_digit)
            set cfc_hr_index to cfc_hr_index + 1
        end
        if length(cfc_hr_digits) is 3 then
            give back {
                r: cfc_hr_digits[0] * 17,
                g: cfc_hr_digits[1] * 17,
                b: cfc_hr_digits[2] * 17
            }
        end
        give back {
            r: cfc_hr_digits[0] * 16 + cfc_hr_digits[1],
            g: cfc_hr_digits[2] * 16 + cfc_hr_digits[3],
            b: cfc_hr_digits[4] * 16 + cfc_hr_digits[5]
        }
    end

    to _rgb_code(cfc_rc_red, cfc_rc_green, cfc_rc_blue)
        set cfc_rc_red_value to _channel(cfc_rc_red, "red")
        set cfc_rc_green_value to _channel(cfc_rc_green, "green")
        set cfc_rc_blue_value to _channel(cfc_rc_blue, "blue")
        give back "38;2;" + to_text(cfc_rc_red_value) + ";" + to_text(cfc_rc_green_value) + ";" + to_text(cfc_rc_blue_value)
    end

    to _record_rgb_code(cfc_rr_color)
        if "r" is in keys(cfc_rr_color) and "g" is in keys(cfc_rr_color) and "b" is in keys(cfc_rr_color) then
            give back _rgb_code(cfc_rr_color.r, cfc_rr_color.g, cfc_rr_color.b)
        end
        if "red" is in keys(cfc_rr_color) and "green" is in keys(cfc_rr_color) and "blue" is in keys(cfc_rr_color) then
            give back _rgb_code(cfc_rr_color.red, cfc_rr_color.green, cfc_rr_color.blue)
        end
        if "hex" is in keys(cfc_rr_color) then
            set cfc_rr_rgb to _hex_rgb(_require_text(cfc_rr_color.hex, "hex"))
            give back _rgb_code(cfc_rr_rgb.r, cfc_rr_rgb.g, cfc_rr_rgb.b)
        end
        _fail("RGB record needs r, g, b or red, green, blue fields")
        give back nothing
    end

    to _color_code(cfc_cc_color)
        if is_number(cfc_cc_color) then
            give back "38;5;" + to_text(_channel(cfc_cc_color, "color"))
        end
        if is_list(cfc_cc_color) then
            if length(cfc_cc_color) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            give back _rgb_code(cfc_cc_color[0], cfc_cc_color[1], cfc_cc_color[2])
        end
        if is_record(cfc_cc_color) then
            give back _record_rgb_code(cfc_cc_color)
        end
        if is_text(cfc_cc_color) then
            set cfc_cc_name to _normalize_color(cfc_cc_color)
            if cfc_cc_name is "" then
                _fail("color name must not be empty")
            end
            if starts_with(cfc_cc_name, "#") or starts_with(cfc_cc_name, "0x") then
                set cfc_cc_rgb to _hex_rgb(cfc_cc_name)
                give back _rgb_code(cfc_cc_rgb.r, cfc_cc_rgb.g, cfc_cc_rgb.b)
            end
            set cfc_cc_code to _named_code(cfc_cc_name)
            if cfc_cc_code is nothing then
                _fail("unknown color '" + cfc_cc_name + "'")
            end
            give back to_text(cfc_cc_code)
        end
        _fail("color must be a name, number, list, or record")
        give back nothing
    end

    to colorize(cfc_cz_value, cfc_cz_color)
        set cfc_cz_text to _require_text(cfc_cz_value, "text")
        set cfc_cz_code to _color_code(cfc_cz_color)
        give back ESC + "[" + cfc_cz_code + "m" + cfc_cz_text + RESET
    end

    to style_bold(cfc_sb_value)
        set cfc_sb_text to _require_text(cfc_sb_value, "text")
        give back ESC + "[1m" + cfc_sb_text + RESET
    end

    to bold(cfc_bd_value)
        give back style_bold(cfc_bd_value)
    end

    to dim(cfc_dm_value)
        set cfc_dm_text to _require_text(cfc_dm_value, "text")
        give back ESC + "[2m" + cfc_dm_text + RESET
    end

    to fg_rgb(cfc_fg_value, cfc_fg_red, cfc_fg_green, cfc_fg_blue)
        set cfc_fg_text to _require_text(cfc_fg_value, "text")
        set cfc_fg_code to ""
        if is_list(cfc_fg_red) then
            if length(cfc_fg_red) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            set cfc_fg_code to _rgb_code(cfc_fg_red[0], cfc_fg_red[1], cfc_fg_red[2])
        else if is_record(cfc_fg_red) then
            set cfc_fg_code to _record_rgb_code(cfc_fg_red)
        else if is_text(cfc_fg_red) then
            set cfc_fg_rgb to _hex_rgb(cfc_fg_red)
            set cfc_fg_code to _rgb_code(cfc_fg_rgb.r, cfc_fg_rgb.g, cfc_fg_rgb.b)
        else
            if cfc_fg_green is nothing or cfc_fg_blue is nothing then
                _fail("fg_rgb needs red, green, and blue channels")
            end
            set cfc_fg_code to _rgb_code(cfc_fg_red, cfc_fg_green, cfc_fg_blue)
        end
        give back ESC + "[" + cfc_fg_code + "m" + cfc_fg_text + RESET
    end

    to hex_to_ansi(cfc_ha_value, cfc_ha_options)
        set cfc_ha_rgb to _hex_rgb(cfc_ha_value)
        set cfc_ha_background to no
        if is_record(cfc_ha_options) then
            set cfc_ha_background to _background_flag(_field(cfc_ha_options, "background", nothing))
        else if cfc_ha_options is not nothing then
            set cfc_ha_background to _background_flag(cfc_ha_options)
        end
        if cfc_ha_background then
            give back ESC + "[48;2;" + to_text(cfc_ha_rgb.r) + ";" + to_text(cfc_ha_rgb.g) + ";" + to_text(cfc_ha_rgb.b) + "m"
        end
        give back ESC + "[38;2;" + to_text(cfc_ha_rgb.r) + ";" + to_text(cfc_ha_rgb.g) + ";" + to_text(cfc_ha_rgb.b) + "m"
    end

    to reset()
        give back RESET
    end

    to _scan_ansi_range(cfc_sr_source, cfc_sr_start, cfc_sr_stop, cfc_sr_count, cfc_sr_mode, cfc_sr_allow_bel, cfc_sr_prefixing)
        set cfc_sr_out to []
        set cfc_sr_index to cfc_sr_start
        while cfc_sr_index < cfc_sr_stop
            set cfc_sr_byte to cfc_sr_source[cfc_sr_index]
            if cfc_sr_mode is SCAN_NORMAL then
                if cfc_sr_byte is ESC_BYTE then
                    set cfc_sr_mode to SCAN_ESC
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is C1_LEAD_BYTE and cfc_sr_index + 1 < cfc_sr_count then
                    set cfc_sr_next to cfc_sr_source[cfc_sr_index + 1]
                    if cfc_sr_next >= C1_MIN_BYTE and cfc_sr_next <= C1_MAX_BYTE then
                        if cfc_sr_next is C1_CSI_BYTE then
                            set cfc_sr_mode to SCAN_CSI
                            set cfc_sr_prefixing to yes
                        else if cfc_sr_next is C1_SS3_BYTE then
                            set cfc_sr_mode to SCAN_SS3
                        else if cfc_sr_next is C1_OSC_BYTE then
                            set cfc_sr_mode to SCAN_STRING
                            set cfc_sr_allow_bel to yes
                        else if cfc_sr_next is C1_DCS_BYTE or cfc_sr_next is C1_SOS_BYTE or cfc_sr_next is C1_PM_BYTE or cfc_sr_next is C1_APC_BYTE then
                            set cfc_sr_mode to SCAN_STRING
                            set cfc_sr_allow_bel to no
                        else
                            set cfc_sr_mode to SCAN_NORMAL
                        end
                        set cfc_sr_index to cfc_sr_index + 2
                    else
                        append("cfc_sr_out", cfc_sr_byte)
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                else
                    append("cfc_sr_out", cfc_sr_byte)
                    set cfc_sr_index to cfc_sr_index + 1
                end
            else if cfc_sr_mode is SCAN_ESC then
                if cfc_sr_byte is 91 then
                    set cfc_sr_mode to SCAN_CSI
                    set cfc_sr_prefixing to yes
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is 93 then
                    set cfc_sr_mode to SCAN_STRING
                    set cfc_sr_allow_bel to yes
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is 79 then
                    set cfc_sr_mode to SCAN_SS3
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is 80 or cfc_sr_byte is 88 or cfc_sr_byte is 94 or cfc_sr_byte is 95 then
                    set cfc_sr_mode to SCAN_STRING
                    set cfc_sr_allow_bel to no
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte >= INTERMEDIATE_MIN_BYTE and cfc_sr_byte <= INTERMEDIATE_MAX_BYTE then
                    set cfc_sr_mode to SCAN_ESC_INTERMEDIATE
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte >= FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else
                    set cfc_sr_mode to SCAN_NORMAL
                end
            else if cfc_sr_mode is SCAN_CSI then
                if cfc_sr_prefixing and contains(CSI_PREFIX_BYTES, cfc_sr_byte) then
                    set cfc_sr_index to cfc_sr_index + 1
                else
                    set cfc_sr_prefixing to no
                    if cfc_sr_byte >= CSI_FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                        set cfc_sr_mode to SCAN_NORMAL
                        set cfc_sr_index to cfc_sr_index + 1
                    else if cfc_sr_byte < INTERMEDIATE_MIN_BYTE or cfc_sr_byte > CSI_PARAM_MAX_BYTE then
                        set cfc_sr_mode to SCAN_NORMAL
                    else
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                end
            else if cfc_sr_mode is SCAN_STRING then
                if cfc_sr_allow_bel and cfc_sr_byte is BEL_BYTE then
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is CAN_BYTE or cfc_sr_byte is SUB_BYTE then
                    append("cfc_sr_out", cfc_sr_byte)
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte is ESC_BYTE then
                    if cfc_sr_index + 1 < cfc_sr_count then
                        set cfc_sr_next to cfc_sr_source[cfc_sr_index + 1]
                        if cfc_sr_next is BACKSLASH_BYTE then
                            set cfc_sr_mode to SCAN_NORMAL
                            set cfc_sr_index to cfc_sr_index + 2
                        else
                            set cfc_sr_index to cfc_sr_index + 1
                        end
                    else
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                else if cfc_sr_byte is C1_LEAD_BYTE then
                    if cfc_sr_index + 1 < cfc_sr_count then
                        set cfc_sr_next to cfc_sr_source[cfc_sr_index + 1]
                        if cfc_sr_next is C1_ST_BYTE then
                            set cfc_sr_mode to SCAN_NORMAL
                            set cfc_sr_index to cfc_sr_index + 2
                        else
                            set cfc_sr_index to cfc_sr_index + 1
                        end
                    else
                        set cfc_sr_index to cfc_sr_index + 1
                    end
                else
                    set cfc_sr_index to cfc_sr_index + 1
                end
            else if cfc_sr_mode is SCAN_SS3 then
                if cfc_sr_byte >= FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                    set cfc_sr_index to cfc_sr_index + 1
                end
                set cfc_sr_mode to SCAN_NORMAL
            else
                if cfc_sr_byte >= INTERMEDIATE_MIN_BYTE and cfc_sr_byte <= INTERMEDIATE_MAX_BYTE then
                    set cfc_sr_index to cfc_sr_index + 1
                else if cfc_sr_byte >= FINAL_MIN_BYTE and cfc_sr_byte <= FINAL_MAX_BYTE then
                    set cfc_sr_mode to SCAN_NORMAL
                    set cfc_sr_index to cfc_sr_index + 1
                else
                    set cfc_sr_mode to SCAN_NORMAL
                end
            end
        end
        give back {
            next: cfc_sr_index,
            mode: cfc_sr_mode,
            allow_bel: cfc_sr_allow_bel,
            prefixing: cfc_sr_prefixing,
            out: cfc_sr_out
        }
    end

    to strip_ansi(cfc_sa_value)
        set cfc_sa_text to _require_text(cfc_sa_value, "text")
        set cfc_sa_source to bytes.from_text(cfc_sa_text)
        set cfc_sa_count to length(cfc_sa_source)
        set cfc_sa_pieces to []
        set cfc_sa_index to 0
        set cfc_sa_mode to SCAN_NORMAL
        set cfc_sa_allow_bel to no
        set cfc_sa_prefixing to no
        while cfc_sa_index < cfc_sa_count
            set cfc_sa_stop to cfc_sa_index + SCAN_CHUNK_BYTES
            if cfc_sa_stop > cfc_sa_count then
                set cfc_sa_stop to cfc_sa_count
            end
            set cfc_sa_part to _scan_ansi_range(cfc_sa_source, cfc_sa_index, cfc_sa_stop, cfc_sa_count, cfc_sa_mode, cfc_sa_allow_bel, cfc_sa_prefixing)
            append("cfc_sa_pieces", cfc_sa_part.out)
            set cfc_sa_index to cfc_sa_part.next
            set cfc_sa_mode to cfc_sa_part.mode
            set cfc_sa_allow_bel to cfc_sa_part.allow_bel
            set cfc_sa_prefixing to cfc_sa_part.prefixing
        end
        set cfc_sa_result to []
        for each cfc_sa_piece in cfc_sa_pieces
            for each cfc_sa_byte in cfc_sa_piece
                append("cfc_sa_result", cfc_sa_byte)
            end
        end
        give back bytes.text(cfc_sa_result)
    end

    to visible_len(cfc_vl_value)
        give back length(strip_ansi(cfc_vl_value))
    end

    to _env_text(cfc_et_value)
        if cfc_et_value is nothing then
            give back ""
        end
        if is_text(cfc_et_value) then
            give back cfc_et_value
        end
        give back to_text(cfc_et_value)
    end

    to _env_key_is(cfc_eki_key, cfc_eki_target)
        if not is_text(cfc_eki_key) then
            give back cfc_eki_key is cfc_eki_target
        end
        give back text.lowercase(cfc_eki_key) is text.lowercase(cfc_eki_target)
    end

    to _env_lookup(cfc_el_environment, cfc_el_key)
        if is_record(cfc_el_environment) then
            if contains(keys(cfc_el_environment), cfc_el_key) then
                give back {found: yes, value: collections.field(cfc_el_environment, cfc_el_key)}
            end
            for each cfc_el_name in keys(cfc_el_environment)
                if _env_key_is(cfc_el_name, cfc_el_key) then
                    give back {found: yes, value: collections.field(cfc_el_environment, cfc_el_name)}
                end
            end
            give back {found: no, value: nothing}
        end
        if is_list(cfc_el_environment) then
            for each cfc_el_entry in cfc_el_environment
                if is_record(cfc_el_entry) then
                    if _has_field(cfc_el_entry, "name") then
                        if _env_key_is(_field(cfc_el_entry, "name", ""), cfc_el_key) then
                            give back {found: yes, value: _field(cfc_el_entry, "value", "")}
                        end
                    end
                else if is_text(cfc_el_entry) then
                    set cfc_el_equals to text.index_of(cfc_el_entry, "=")
                    if cfc_el_equals is not nothing then
                        set cfc_el_name to text.slice(cfc_el_entry, 0, cfc_el_equals)
                        if _env_key_is(cfc_el_name, cfc_el_key) then
                            give back {found: yes, value: text.slice(cfc_el_entry, cfc_el_equals + 1, length(cfc_el_entry) - cfc_el_equals - 1)}
                        end
                    end
                end
            end
            give back {found: no, value: nothing}
        end
        _fail("environment must be a record or list")
        give back {found: no, value: nothing}
    end

    to _env_value(cfc_ev_environment, cfc_ev_key)
        set cfc_ev_entry to _env_lookup(cfc_ev_environment, cfc_ev_key)
        if cfc_ev_entry.found then
            give back _env_text(cfc_ev_entry.value)
        end
        give back ""
    end

    to _normalize_environment(cfc_ne_value)
        if is_record(cfc_ne_value) or is_list(cfc_ne_value) then
            give back cfc_ne_value
        end
        _fail("environment must be a record or list")
        give back []
    end

    to _process_environment()
        set cfc_pe_entries to []
        set cfc_pe_exists to no
        try
            set cfc_pe_exists to files.exists("/proc/self/environ")
        catch cfc_pe_exists_error
            set cfc_pe_exists to no
        end
        if cfc_pe_exists is not yes then
            give back cfc_pe_entries
        end
        set cfc_pe_raw to nothing
        try
            set cfc_pe_raw to files.read("/proc/self/environ")
        catch cfc_pe_read_error
            set cfc_pe_raw to nothing
        end
        if cfc_pe_raw is nothing then
            give back cfc_pe_entries
        end
        for each cfc_pe_part in text.split(cfc_pe_raw, "\u0000")
            set cfc_pe_equals to text.index_of(cfc_pe_part, "=")
            if cfc_pe_equals is not nothing then
                if cfc_pe_equals > 0 then
                    set cfc_pe_name to text.slice(cfc_pe_part, 0, cfc_pe_equals)
                    set cfc_pe_value to text.slice(cfc_pe_part, cfc_pe_equals + 1, length(cfc_pe_part) - cfc_pe_equals - 1)
                    set cfc_pe_entries to push(cfc_pe_entries, {name: cfc_pe_name, value: cfc_pe_value})
                end
            end
        end
        give back cfc_pe_entries
    end

    to _env_is_blank(cfc_eib_value)
        if cfc_eib_value is nothing then
            give back yes
        end
        if is_text(cfc_eib_value) then
            give back text.trim(cfc_eib_value) is ""
        end
        give back no
    end

    to _env_is_whitespace_only(cfc_eiwo_value)
        if cfc_eiwo_value is nothing then
            give back yes
        end
        if is_text(cfc_eiwo_value) then
            if cfc_eiwo_value is not "" and text.trim(cfc_eiwo_value) is "" then
                give back yes
            end
            give back no
        end
        if is_list(cfc_eiwo_value) then
            if length(cfc_eiwo_value) is 0 then
                give back yes
            end
            give back no
        end
        if is_record(cfc_eiwo_value) then
            if length(keys(cfc_eiwo_value)) is 0 then
                give back yes
            end
            give back no
        end
        give back no
    end

    to supports_color(cfc_sp_options)
        set cfc_sp_config to cfc_sp_options
        if cfc_sp_config is nothing then
            set cfc_sp_config to {}
        end
        if not is_record(cfc_sp_config) then
            _fail("supports_color options must be a record")
        end

        set cfc_sp_environment to []
        if _has_field(cfc_sp_config, "env") then
            set cfc_sp_environment to _normalize_environment(_field(cfc_sp_config, "env", {}))
        else
            set cfc_sp_environment to _process_environment()
        end

        set cfc_sp_tty to nothing
        if _has_field(cfc_sp_config, "is_tty") then
            set cfc_sp_tty to _is_yes(_field(cfc_sp_config, "is_tty", no))
        end

        set cfc_sp_force to _env_lookup(cfc_sp_environment, "FORCE_COLOR")
        if cfc_sp_force.found and not _env_is_whitespace_only(cfc_sp_force.value) then
            if _is_off_switch(cfc_sp_force.value) then
                give back no
            end
            give back yes
        end

        set cfc_sp_no_color to _env_lookup(cfc_sp_environment, "NO_COLOR")
        if cfc_sp_no_color.found and not _env_is_blank(cfc_sp_no_color.value) then
            give back no
        end

        set cfc_sp_clicolor_force to _env_lookup(cfc_sp_environment, "CLICOLOR_FORCE")
        if cfc_sp_clicolor_force.found and not _env_is_whitespace_only(cfc_sp_clicolor_force.value) then
            if not _is_off_switch(cfc_sp_clicolor_force.value) then
                give back yes
            end
        end

        set cfc_sp_clicolor to _env_lookup(cfc_sp_environment, "CLICOLOR")
        if cfc_sp_clicolor.found then
            set cfc_sp_clicolor_word to text.lowercase(text.trim(_env_text(cfc_sp_clicolor.value)))
            if cfc_sp_clicolor_word is "0" or cfc_sp_clicolor_word is "false" or cfc_sp_clicolor_word is "off" or cfc_sp_clicolor_word is "no" then
                give back no
            end
        end

        set cfc_sp_term to text.lowercase(text.trim(_env_value(cfc_sp_environment, "TERM")))
        if cfc_sp_term is "dumb" then
            give back no
        end

        if cfc_sp_tty is no then
            give back no
        end

        if text.trim(_env_value(cfc_sp_environment, "COLORTERM")) is not "" then
            give back yes
        end
        if text.trim(_env_value(cfc_sp_environment, "TERM_PROGRAM")) is not "" then
            give back yes
        end
        if cfc_sp_term is not "" then
            give back yes
        end
        if cfc_sp_tty is yes then
            give back yes
        end
        give back no
    end

    export colorize, strip_ansi, hex_to_ansi, style_bold, supports_color, bold, dim, fg_rgb, reset, visible_len
end
