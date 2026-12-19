module media_color_convert
    constant HEX_DIGITS to "0123456789abcdef"

    to _mcc_fail(reason)
        assert(no, "media_color_convert: " + reason)
        give back nothing
    end

    to _mcc_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    to _mcc_is_whole(value)
        if not _mcc_is_finite(value) then
            give back no
        end
        give back value is math.floor(value)
    end

    to _mcc_channel(value, label)
        if not is_number(value) then
            _mcc_fail(label + " must be a number")
        end
        if not _mcc_is_whole(value) then
            _mcc_fail(label + " must be a whole number")
        end
        if value < 0 or value > 255 then
            _mcc_fail(label + " must be between 0 and 255")
        end
        give back value
    end

    to _mcc_percent(value, label)
        if not is_number(value) then
            _mcc_fail(label + " must be a number")
        end
        if not _mcc_is_finite(value) then
            _mcc_fail(label + " must be a finite number")
        end
        if value < 0 or value > 100 then
            _mcc_fail(label + " must be between 0 and 100")
        end
        give back value
    end

    to _mcc_hue(value)
        if not is_number(value) then
            _mcc_fail("hue must be a number")
        end
        if not _mcc_is_finite(value) then
            _mcc_fail("hue must be a finite number")
        end
        set mcc_wrapped to value mod 360
        if mcc_wrapped < 0 then
            set mcc_wrapped to mcc_wrapped + 360
        end
        if mcc_wrapped >= 360 then
            set mcc_wrapped to 0
        end
        give back mcc_wrapped
    end

    to _mcc_hex_digit(character)
        if length(character) is not 1 then
            give back nothing
        end
        set mcc_folded to lowercase(character)
        if length(mcc_folded) is not 1 then
            give back nothing
        end
        set mcc_index to text.index_of(HEX_DIGITS, mcc_folded)
        if mcc_index is nothing then
            give back nothing
        end
        if mcc_index < 0 or mcc_index > 15 then
            give back nothing
        end
        give back mcc_index
    end

    to _mcc_make_rgb(red, green, blue)
        give back {
            r: _mcc_channel(red, "red"),
            g: _mcc_channel(green, "green"),
            b: _mcc_channel(blue, "blue")
        }
    end

    to _mcc_make_hsl(hue, saturation, lightness)
        give back {
            h: _mcc_hue(hue),
            s: _mcc_percent(saturation, "saturation"),
            l: _mcc_percent(lightness, "lightness")
        }
    end

    to hex_to_rgb(value)
        if not is_text(value) then
            _mcc_fail("hex color must be text")
        end

        set mcc_text to trim(value)
        if starts_with(mcc_text, "#") then
            set mcc_text to text.slice(mcc_text, 1, length(mcc_text) - 1)
        else if length(mcc_text) >= 2 and lowercase(text.slice(mcc_text, 0, 2)) is "0x" then
            set mcc_text to text.slice(mcc_text, 2, length(mcc_text) - 2)
        end

        if length(mcc_text) is not 3 and length(mcc_text) is not 6 then
            _mcc_fail("hex color must have 3 or 6 hexadecimal digits")
        end

        if length(mcc_text) is 3 then
            set mcc_red to _mcc_hex_digit(text.slice(mcc_text, 0, 1))
            set mcc_green to _mcc_hex_digit(text.slice(mcc_text, 1, 1))
            set mcc_blue to _mcc_hex_digit(text.slice(mcc_text, 2, 1))
            if mcc_red is nothing or mcc_green is nothing or mcc_blue is nothing then
                _mcc_fail("hex color contains a non-hexadecimal digit")
            end
            give back {r: mcc_red * 17, g: mcc_green * 17, b: mcc_blue * 17}
        end

        if length(mcc_text) is 6 then
            set mcc_red_high to _mcc_hex_digit(text.slice(mcc_text, 0, 1))
            set mcc_red_low to _mcc_hex_digit(text.slice(mcc_text, 1, 1))
            set mcc_green_high to _mcc_hex_digit(text.slice(mcc_text, 2, 1))
            set mcc_green_low to _mcc_hex_digit(text.slice(mcc_text, 3, 1))
            set mcc_blue_high to _mcc_hex_digit(text.slice(mcc_text, 4, 1))
            set mcc_blue_low to _mcc_hex_digit(text.slice(mcc_text, 5, 1))
            if mcc_red_high is nothing or mcc_red_low is nothing then
                _mcc_fail("hex color contains a non-hexadecimal digit")
            end
            if mcc_green_high is nothing or mcc_green_low is nothing then
                _mcc_fail("hex color contains a non-hexadecimal digit")
            end
            if mcc_blue_high is nothing or mcc_blue_low is nothing then
                _mcc_fail("hex color contains a non-hexadecimal digit")
            end
            give back {
                r: mcc_red_high * 16 + mcc_red_low,
                g: mcc_green_high * 16 + mcc_green_low,
                b: mcc_blue_high * 16 + mcc_blue_low
            }
        end

        _mcc_fail("hex color must have 3 or 6 hexadecimal digits")
        give back {r: 0, g: 0, b: 0}
    end

    to _mcc_record_rgb(value)
        if "r" is in keys(value) and "g" is in keys(value) and "b" is in keys(value) then
            give back _mcc_make_rgb(value.r, value.g, value.b)
        end
        if "red" is in keys(value) and "green" is in keys(value) and "blue" is in keys(value) then
            give back _mcc_make_rgb(value.red, value.green, value.blue)
        end
        if "h" is in keys(value) and "s" is in keys(value) and "l" is in keys(value) then
            give back hsl_to_rgb(value)
        end
        if "hue" is in keys(value) and "saturation" is in keys(value) and "lightness" is in keys(value) then
            give back hsl_to_rgb(value)
        end
        _mcc_fail("expected RGB fields r/g/b or red/green/blue, or HSL fields h/s/l or hue/saturation/lightness")
        give back {r: 0, g: 0, b: 0}
    end

    to _mcc_coerce_rgb(value)
        if is_text(value) then
            give back hex_to_rgb(value)
        end
        if is_record(value) then
            give back _mcc_record_rgb(value)
        end
        if is_list(value) then
            if length(value) is not 3 then
                _mcc_fail("an RGB list must contain exactly three channels")
            end
            give back _mcc_make_rgb(value[0], value[1], value[2])
        end
        _mcc_fail("expected an RGB record, an RGB list, an HSL record, or hex text")
        give back {r: 0, g: 0, b: 0}
    end

    to _mcc_rgb_input(red, green, blue)
        if green is nothing and blue is nothing then
            give back _mcc_coerce_rgb(red)
        end
        if green is nothing or blue is nothing then
            _mcc_fail("rgb needs red, green, and blue channels")
        end
        give back _mcc_make_rgb(red, green, blue)
    end

    to _mcc_hsl_input(hue, saturation, lightness)
        if saturation is nothing and lightness is nothing then
            if is_record(hue) then
                if "h" is in keys(hue) and "s" is in keys(hue) and "l" is in keys(hue) then
                    give back _mcc_make_hsl(hue.h, hue.s, hue.l)
                end
                if "hue" is in keys(hue) and "saturation" is in keys(hue) and "lightness" is in keys(hue) then
                    give back _mcc_make_hsl(hue.hue, hue.saturation, hue.lightness)
                end
                _mcc_fail("an HSL record needs h/s/l or hue/saturation/lightness fields")
            end
            if is_list(hue) then
                if length(hue) is not 3 then
                    _mcc_fail("an HSL list must contain exactly three components")
                end
                give back _mcc_make_hsl(hue[0], hue[1], hue[2])
            end
            _mcc_fail("hsl needs hue, saturation, and lightness")
        end

        if saturation is nothing or lightness is nothing then
            _mcc_fail("hsl needs hue, saturation, and lightness")
        end
        give back _mcc_make_hsl(hue, saturation, lightness)
    end

    to _mcc_rgb_record_to_hsl(color)
        set mcc_red to color.r / 255
        set mcc_green to color.g / 255
        set mcc_blue to color.b / 255

        set mcc_max to mcc_red
        set mcc_min to mcc_red
        if mcc_green > mcc_max then
            set mcc_max to mcc_green
        end
        if mcc_blue > mcc_max then
            set mcc_max to mcc_blue
        end
        if mcc_green < mcc_min then
            set mcc_min to mcc_green
        end
        if mcc_blue < mcc_min then
            set mcc_min to mcc_blue
        end

        set mcc_lightness to (mcc_max + mcc_min) / 2
        set mcc_delta to mcc_max - mcc_min
        set mcc_hue to 0
        set mcc_saturation to 0

        if mcc_delta is not 0 then
            if mcc_lightness > 0.5 then
                set mcc_saturation to mcc_delta / (2 - mcc_max - mcc_min)
            else
                set mcc_saturation to mcc_delta / (mcc_max + mcc_min)
            end

            if mcc_max is mcc_red then
                set mcc_hue to (mcc_green - mcc_blue) / mcc_delta
                if mcc_hue < 0 then
                    set mcc_hue to mcc_hue + 6
                end
            else if mcc_max is mcc_green then
                set mcc_hue to (mcc_blue - mcc_red) / mcc_delta + 2
            else
                set mcc_hue to (mcc_red - mcc_green) / mcc_delta + 4
            end
            set mcc_hue to mcc_hue * 60
        end

        give back {
            h: mcc_hue,
            s: mcc_saturation * 100,
            l: mcc_lightness * 100
        }
    end

    to hsl_to_rgb(hue, saturation, lightness)
        set mcc_color to _mcc_hsl_input(hue, saturation, lightness)
        set mcc_hue to mcc_color.h
        set mcc_saturation to mcc_color.s / 100
        set mcc_lightness to mcc_color.l / 100
        set mcc_chroma to (1 - math.abs(2 * mcc_lightness - 1)) * mcc_saturation
        set mcc_sector to mcc_hue / 60
        set mcc_second to mcc_chroma * (1 - math.abs((mcc_sector mod 2) - 1))

        set mcc_red to 0
        set mcc_green to 0
        set mcc_blue to 0

        if mcc_sector < 1 then
            set mcc_red to mcc_chroma
            set mcc_green to mcc_second
        else if mcc_sector < 2 then
            set mcc_red to mcc_second
            set mcc_green to mcc_chroma
        else if mcc_sector < 3 then
            set mcc_green to mcc_chroma
            set mcc_blue to mcc_second
        else if mcc_sector < 4 then
            set mcc_green to mcc_second
            set mcc_blue to mcc_chroma
        else if mcc_sector < 5 then
            set mcc_red to mcc_second
            set mcc_blue to mcc_chroma
        else
            set mcc_red to mcc_chroma
            set mcc_blue to mcc_second
        end

        set mcc_match to mcc_lightness - mcc_chroma / 2
        set mcc_red_out to math.round((mcc_red + mcc_match) * 255)
        set mcc_green_out to math.round((mcc_green + mcc_match) * 255)
        set mcc_blue_out to math.round((mcc_blue + mcc_match) * 255)
        give back _mcc_make_rgb(mcc_red_out, mcc_green_out, mcc_blue_out)
    end

    to rgb_to_hsl(red, green, blue)
        give back _mcc_rgb_record_to_hsl(_mcc_rgb_input(red, green, blue))
    end

    to rgb_to_hex(red, green, blue)
        set mcc_color to _mcc_rgb_input(red, green, blue)
        set mcc_output to "#"
        for each mcc_channel_value in [mcc_color.r, mcc_color.g, mcc_color.b]
            set mcc_high to math.floor(mcc_channel_value / 16)
            set mcc_low to mcc_channel_value - mcc_high * 16
            set mcc_output to mcc_output + text.slice(HEX_DIGITS, mcc_high, 1) + text.slice(HEX_DIGITS, mcc_low, 1)
        end
        give back mcc_output
    end

    to _mcc_linear(channel)
        if channel <= 0.03928 then
            give back channel / 12.92
        end
        give back math.pow((channel + 0.055) / 1.055, 2.4)
    end

    to relative_luminance(red, green, blue)
        set mcc_color to _mcc_rgb_input(red, green, blue)
        set mcc_red to _mcc_linear(mcc_color.r / 255)
        set mcc_green to _mcc_linear(mcc_color.g / 255)
        set mcc_blue to _mcc_linear(mcc_color.b / 255)
        give back 0.2126 * mcc_red + 0.7152 * mcc_green + 0.0722 * mcc_blue
    end

    to contrast_ratio(first, second)
        set mcc_first to relative_luminance(first)
        set mcc_second to relative_luminance(second)
        if mcc_first < mcc_second then
            set mcc_lower to mcc_first
            set mcc_first to mcc_second
            set mcc_second to mcc_lower
        end
        give back (mcc_first + 0.05) / (mcc_second + 0.05)
    end

    to is_hex_color(value)
        if not is_text(value) then
            give back no
        end
        set mcc_ihc_ok to yes
        try
            hex_to_rgb(value)
        catch mcc_ihc_problem
            set mcc_ihc_ok to no
        end
        give back mcc_ihc_ok
    end

    to is_color(red, green, blue)
        set mcc_ic_ok to yes
        try
            _mcc_rgb_input(red, green, blue)
        catch mcc_ic_problem
            set mcc_ic_ok to no
        end
        if mcc_ic_ok is no and green is nothing and blue is nothing and is_list(red) then
            try
                _mcc_hsl_input(red, green, blue)
                set mcc_ic_ok to yes
            catch mcc_ic_problem
                set mcc_ic_ok to no
            end
        end
        give back mcc_ic_ok
    end

    to is_hsl_color(hue, saturation, lightness)
        set mcc_ihl_ok to yes
        try
            _mcc_hsl_input(hue, saturation, lightness)
        catch mcc_ihl_problem
            set mcc_ihl_ok to no
        end
        give back mcc_ihl_ok
    end

    export hex_to_rgb, rgb_to_hsl, hsl_to_rgb, rgb_to_hex, relative_luminance, contrast_ratio
    export is_hex_color, is_color, is_hsl_color
end
