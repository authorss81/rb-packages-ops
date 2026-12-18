// cli_ansi_style - pure Redblue ANSI styling and escape-sequence stripping.
//
// Styling helpers wrap text with standard SGR escape sequences and always end
// with a reset. strip_ansi removes CSI, OSC, DCS and two-character escapes so
// callers can measure the visible width of coloured terminal output.
module cli_ansi_style
    constant ESC to "\u001b"
    constant BEL to "\u0007"
    constant C1_CSI to "\u009b"
    constant C1_ST to "\u009c"
    constant RESET to "\u001b[0m"
    constant CSI_FINAL to "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
    constant INTERMEDIATES to " !\"#$%&'()*+,-./"
    constant HEX_DIGITS to "0123456789abcdef"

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
        bright_white: 97
    }

    to _fail(reason)
        assert(no, "cli_ansi_style: " + reason)
        give back nothing
    end

    to _require_text(value, label)
        if not is_text(value) then
            _fail(label + " must be text")
        end
        give back value
    end

    to _channel(value, label)
        if not is_number(value) then
            _fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            _fail(label + " must be a whole number")
        end
        if value < 0 or value > 255 then
            _fail(label + " must be between 0 and 255")
        end
        give back value
    end

    to _normalize_color(value)
        set cas_nc_name to text.lowercase(text.trim(value))
        set cas_nc_name to text.replace(cas_nc_name, " ", "_")
        set cas_nc_name to text.replace(cas_nc_name, "-", "_")
        give back cas_nc_name
    end

    to _named_code(name)
        if contains(keys(NAMED_COLORS), name) then
            give back collections.field(NAMED_COLORS, name)
        end
        give back nothing
    end

    to _hex_digit(character)
        give back text.index_of(HEX_DIGITS, text.lowercase(character))
    end

    to _hex_rgb(value)
        set cas_hr_text to text.lowercase(text.trim(value))
        if starts_with(cas_hr_text, "#") then
            set cas_hr_text to text.slice(cas_hr_text, 1, length(cas_hr_text) - 1)
        end
        if length(cas_hr_text) is not 3 and length(cas_hr_text) is not 6 then
            _fail("hex color must have 3 or 6 hexadecimal digits")
        end
        set cas_hr_digits to []
        set cas_hr_index to 0
        while cas_hr_index < length(cas_hr_text)
            set cas_hr_digit to _hex_digit(text.slice(cas_hr_text, cas_hr_index, 1))
            if cas_hr_digit is nothing then
                _fail("hex color contains a non-hexadecimal digit")
            end
            set cas_hr_digits to push(cas_hr_digits, cas_hr_digit)
            set cas_hr_index to cas_hr_index + 1
        end
        if length(cas_hr_digits) is 3 then
            give back {
                r: cas_hr_digits[0] * 17,
                g: cas_hr_digits[1] * 17,
                b: cas_hr_digits[2] * 17
            }
        end
        give back {
            r: cas_hr_digits[0] * 16 + cas_hr_digits[1],
            g: cas_hr_digits[2] * 16 + cas_hr_digits[3],
            b: cas_hr_digits[4] * 16 + cas_hr_digits[5]
        }
    end

    to _rgb_code(red, green, blue)
        set cas_rc_red to _channel(red, "red")
        set cas_rc_green to _channel(green, "green")
        set cas_rc_blue to _channel(blue, "blue")
        give back "38;2;" + to_text(cas_rc_red) + ";" + to_text(cas_rc_green) + ";" + to_text(cas_rc_blue)
    end

    to _record_rgb_code(color)
        if "r" is in keys(color) and "g" is in keys(color) and "b" is in keys(color) then
            give back _rgb_code(color.r, color.g, color.b)
        end
        if "red" is in keys(color) and "green" is in keys(color) and "blue" is in keys(color) then
            give back _rgb_code(color.red, color.green, color.blue)
        end
        if "hex" is in keys(color) then
            set cas_rrc_rgb to _hex_rgb(_require_text(color.hex, "hex"))
            give back _rgb_code(cas_rrc_rgb.r, cas_rrc_rgb.g, cas_rrc_rgb.b)
        end
        _fail("RGB record needs r, g, b or red, green, blue fields")
        give back nothing
    end

    to _color_code(color)
        if is_number(color) then
            give back "38;5;" + to_text(_channel(color, "color"))
        end
        if is_list(color) then
            if length(color) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            give back _rgb_code(color[0], color[1], color[2])
        end
        if is_record(color) then
            give back _record_rgb_code(color)
        end
        if is_text(color) then
            set cas_cc_name to _normalize_color(color)
            if cas_cc_name is "" then
                _fail("color name must not be empty")
            end
            if starts_with(cas_cc_name, "#") then
                set cas_cc_rgb to _hex_rgb(cas_cc_name)
                give back _rgb_code(cas_cc_rgb.r, cas_cc_rgb.g, cas_cc_rgb.b)
            end
            set cas_cc_code to _named_code(cas_cc_name)
            if cas_cc_code is nothing then
                _fail("unknown color '" + cas_cc_name + "'")
            end
            give back to_text(cas_cc_code)
        end
        _fail("color must be a name, number, list, or record")
        give back nothing
    end

    to bold(value)
        set cas_b_text to _require_text(value, "text")
        give back ESC + "[1m" + cas_b_text + RESET
    end

    to dim(value)
        set cas_d_text to _require_text(value, "text")
        give back ESC + "[2m" + cas_d_text + RESET
    end

    to colorize(value, color)
        set cas_c_text to _require_text(value, "text")
        set cas_c_code to _color_code(color)
        give back ESC + "[" + cas_c_code + "m" + cas_c_text + RESET
    end

    to fg_rgb(value, red, green, blue)
        set cas_fr_text to _require_text(value, "text")
        set cas_fr_code to ""
        if is_list(red) then
            if length(red) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            set cas_fr_code to _rgb_code(red[0], red[1], red[2])
        else if is_record(red) then
            set cas_fr_code to _record_rgb_code(red)
        else if is_text(red) then
            set cas_fr_rgb to _hex_rgb(red)
            set cas_fr_code to _rgb_code(cas_fr_rgb.r, cas_fr_rgb.g, cas_fr_rgb.b)
        else
            if green is nothing or blue is nothing then
                _fail("fg_rgb needs red, green, and blue channels")
            end
            set cas_fr_code to _rgb_code(red, green, blue)
        end
        give back ESC + "[" + cas_fr_code + "m" + cas_fr_text + RESET
    end

    to reset()
        give back RESET
    end

    to _skip_csi(value, start)
        set cas_sc_index to start
        while cas_sc_index < length(value)
            set cas_sc_char to text.slice(value, cas_sc_index, 1)
            if contains(CSI_FINAL, cas_sc_char) then
                give back cas_sc_index + 1
            end
            set cas_sc_index to cas_sc_index + 1
        end
        give back length(value)
    end

    to _skip_string(value, start)
        set cas_ss_index to start
        while cas_ss_index < length(value)
            set cas_ss_char to text.slice(value, cas_ss_index, 1)
            if cas_ss_char is BEL or cas_ss_char is C1_ST then
                give back cas_ss_index + 1
            end
            if cas_ss_char is ESC and cas_ss_index + 1 < length(value) then
                if text.slice(value, cas_ss_index + 1, 1) is "\\" then
                    give back cas_ss_index + 2
                end
            end
            set cas_ss_index to cas_ss_index + 1
        end
        give back length(value)
    end

    to _skip_escape(value, start)
        set cas_se_index to start + 1
        if cas_se_index >= length(value) then
            give back length(value)
        end
        set cas_se_next to text.slice(value, cas_se_index, 1)
        if cas_se_next is "[" then
            give back _skip_csi(value, cas_se_index + 1)
        end
        if cas_se_next is "]" or cas_se_next is "P" or cas_se_next is "X" or cas_se_next is "^" or cas_se_next is "_" then
            give back _skip_string(value, cas_se_index + 1)
        end
        while cas_se_index < length(value)
            set cas_se_char to text.slice(value, cas_se_index, 1)
            if not contains(INTERMEDIATES, cas_se_char) then
                give back cas_se_index + 1
            end
            set cas_se_index to cas_se_index + 1
        end
        give back length(value)
    end

    to strip_ansi(value)
        set cas_sa_text to _require_text(value, "text")
        set cas_sa_result to ""
        set cas_sa_index to 0
        while cas_sa_index < length(cas_sa_text)
            set cas_sa_char to text.slice(cas_sa_text, cas_sa_index, 1)
            if cas_sa_char is ESC then
                set cas_sa_index to _skip_escape(cas_sa_text, cas_sa_index)
            else if cas_sa_char is C1_CSI then
                set cas_sa_index to _skip_csi(cas_sa_text, cas_sa_index + 1)
            else if cas_sa_char is "\u0090" or cas_sa_char is "\u0098" or cas_sa_char is "\u009d" or cas_sa_char is "\u009e" or cas_sa_char is "\u009f" then
                set cas_sa_index to _skip_string(cas_sa_text, cas_sa_index + 1)
            else
                set cas_sa_result to cas_sa_result + cas_sa_char
                set cas_sa_index to cas_sa_index + 1
            end
        end
        give back cas_sa_result
    end

    to visible_len(value)
        give back length(strip_ansi(value))
    end

    export bold, dim, colorize, fg_rgb, reset, strip_ansi, visible_len
end
