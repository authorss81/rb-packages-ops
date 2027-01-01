module media_color_space
    constant HEX_DIGITS to "0123456789abcdef"

    to _refuse(reason)
        assert(no, "media_color_space: " + reason)
        give back nothing
    end

    to _is_whole(value)
        if not is_number(value) then
            give back no
        end
        give back value is math.floor(value)
    end

    to _channel(value, label)
        if not is_number(value) then
            _refuse(label + " must be a number")
        end
        if not _is_whole(value) then
            _refuse(label + " must be a whole number")
        end
        if value < 0 or value > 255 then
            _refuse(label + " must be between 0 and 255")
        end
        give back value
    end

    to _percent(value, label)
        if not is_number(value) then
            _refuse(label + " must be a number")
        end
        if value < 0 or value > 100 then
            _refuse(label + " must be between 0 and 100")
        end
        give back value
    end

    to _hue(value)
        if not is_number(value) then
            _refuse("hue must be a number")
        end
        set mcs_hue_wrapped to value
        while mcs_hue_wrapped < 0
            set mcs_hue_wrapped to mcs_hue_wrapped + 360
        end
        while mcs_hue_wrapped >= 360
            set mcs_hue_wrapped to mcs_hue_wrapped - 360
        end
        give back mcs_hue_wrapped
    end

    to _hex_digit(character)
        give back text.index_of(HEX_DIGITS, lowercase(character))
    end

    to from_hex(value)
        if not is_text(value) then
            _refuse("hex color must be text")
        end
        set mcs_fh_digits to trim(value)
        if starts_with(mcs_fh_digits, "#") then
            set mcs_fh_digits to text.slice(mcs_fh_digits, 1, length(mcs_fh_digits) - 1)
        end

        if length(mcs_fh_digits) is 3 then
            set mcs_fh_red to _hex_digit(text.slice(mcs_fh_digits, 0, 1))
            set mcs_fh_green to _hex_digit(text.slice(mcs_fh_digits, 1, 1))
            set mcs_fh_blue to _hex_digit(text.slice(mcs_fh_digits, 2, 1))
            if mcs_fh_red is nothing or mcs_fh_green is nothing or mcs_fh_blue is nothing then
                _refuse("hex color contains a non-hexadecimal digit")
            end
            give back {r: mcs_fh_red * 17, g: mcs_fh_green * 17, b: mcs_fh_blue * 17}
        end

        if length(mcs_fh_digits) is 6 then
            set mcs_fh_red_high to _hex_digit(text.slice(mcs_fh_digits, 0, 1))
            set mcs_fh_red_low to _hex_digit(text.slice(mcs_fh_digits, 1, 1))
            set mcs_fh_green_high to _hex_digit(text.slice(mcs_fh_digits, 2, 1))
            set mcs_fh_green_low to _hex_digit(text.slice(mcs_fh_digits, 3, 1))
            set mcs_fh_blue_high to _hex_digit(text.slice(mcs_fh_digits, 4, 1))
            set mcs_fh_blue_low to _hex_digit(text.slice(mcs_fh_digits, 5, 1))
            if mcs_fh_red_high is nothing or mcs_fh_red_low is nothing then
                _refuse("hex color contains a non-hexadecimal digit")
            end
            if mcs_fh_green_high is nothing or mcs_fh_green_low is nothing then
                _refuse("hex color contains a non-hexadecimal digit")
            end
            if mcs_fh_blue_high is nothing or mcs_fh_blue_low is nothing then
                _refuse("hex color contains a non-hexadecimal digit")
            end
            give back {
                r: mcs_fh_red_high * 16 + mcs_fh_red_low,
                g: mcs_fh_green_high * 16 + mcs_fh_green_low,
                b: mcs_fh_blue_high * 16 + mcs_fh_blue_low
            }
        end

        _refuse("hex color must have 3 or 6 hexadecimal digits")
        give back {r: 0, g: 0, b: 0}
    end

    to _make_rgb(red, green, blue)
        give back {
            r: _channel(red, "red"),
            g: _channel(green, "green"),
            b: _channel(blue, "blue")
        }
    end

    to _make_hsl(hue, saturation, lightness)
        give back {
            h: _hue(hue),
            s: _percent(saturation, "saturation"),
            l: _percent(lightness, "lightness")
        }
    end

    to rgb(red, green, blue)
        if is_text(red) then
            give back from_hex(red)
        end

        if is_list(red) then
            if length(red) is not 3 then
                _refuse("an RGB list must contain exactly three channels")
            end
            give back _make_rgb(red[0], red[1], red[2])
        end

        if is_record(red) then
            if "r" is in keys(red) and "g" is in keys(red) and "b" is in keys(red) then
                give back _make_rgb(red.r, red.g, red.b)
            end
            if "red" is in keys(red) and "green" is in keys(red) and "blue" is in keys(red) then
                give back _make_rgb(red.red, red.green, red.blue)
            end
            if "h" is in keys(red) and "s" is in keys(red) and "l" is in keys(red) then
                give back from_hsl(red)
            end
            if "hue" is in keys(red) and "saturation" is in keys(red) and "lightness" is in keys(red) then
                give back from_hsl(red)
            end
            _refuse("an RGB record needs r, g, b or red, green, blue fields")
        end

        if green is nothing or blue is nothing then
            _refuse("rgb needs red, green, and blue channels")
        end

        give back _make_rgb(red, green, blue)
    end

    to hsl(hue, saturation, lightness)
        if is_record(hue) then
            if "h" is in keys(hue) and "s" is in keys(hue) and "l" is in keys(hue) then
                give back _make_hsl(hue.h, hue.s, hue.l)
            end
            if "hue" is in keys(hue) and "saturation" is in keys(hue) and "lightness" is in keys(hue) then
                give back _make_hsl(hue.hue, hue.saturation, hue.lightness)
            end
            _refuse("an HSL record needs h, s, l or hue, saturation, lightness fields")
        end

        if is_list(hue) then
            if length(hue) is not 3 then
                _refuse("an HSL list must contain exactly three components")
            end
            give back _make_hsl(hue[0], hue[1], hue[2])
        end

        if saturation is nothing or lightness is nothing then
            _refuse("hsl needs hue, saturation, and lightness")
        end

        give back _make_hsl(hue, saturation, lightness)
    end

    to _rgb_record_to_hsl(color)
        set mcs_th_r to color.r / 255
        set mcs_th_g to color.g / 255
        set mcs_th_b to color.b / 255
        set mcs_th_max to mcs_th_r
        set mcs_th_min to mcs_th_r
        if mcs_th_g > mcs_th_max then
            set mcs_th_max to mcs_th_g
        end
        if mcs_th_b > mcs_th_max then
            set mcs_th_max to mcs_th_b
        end
        if mcs_th_g < mcs_th_min then
            set mcs_th_min to mcs_th_g
        end
        if mcs_th_b < mcs_th_min then
            set mcs_th_min to mcs_th_b
        end

        set mcs_th_lightness to (mcs_th_max + mcs_th_min) / 2
        set mcs_th_delta to mcs_th_max - mcs_th_min
        set mcs_th_hue to 0
        set mcs_th_saturation to 0

        if mcs_th_delta is not 0 then
            if mcs_th_lightness > 0.5 then
                set mcs_th_saturation to mcs_th_delta / (2 - mcs_th_max - mcs_th_min)
            else
                set mcs_th_saturation to mcs_th_delta / (mcs_th_max + mcs_th_min)
            end

            if mcs_th_max is mcs_th_r then
                set mcs_th_hue to (mcs_th_g - mcs_th_b) / mcs_th_delta
                if mcs_th_hue < 0 then
                    set mcs_th_hue to mcs_th_hue + 6
                end
            else if mcs_th_max is mcs_th_g then
                set mcs_th_hue to (mcs_th_b - mcs_th_r) / mcs_th_delta + 2
            else
                set mcs_th_hue to (mcs_th_r - mcs_th_g) / mcs_th_delta + 4
            end
            set mcs_th_hue to mcs_th_hue * 60
        end

        give back {
            h: mcs_th_hue,
            s: mcs_th_saturation * 100,
            l: mcs_th_lightness * 100
        }
    end

    to to_hsl(value)
        if is_text(value) then
            give back _rgb_record_to_hsl(from_hex(value))
        end

        if is_record(value) then
            if "h" is in keys(value) and "s" is in keys(value) and "l" is in keys(value) then
                give back hsl(value)
            end
            if "hue" is in keys(value) and "saturation" is in keys(value) and "lightness" is in keys(value) then
                give back hsl(value)
            end
            give back _rgb_record_to_hsl(rgb(value))
        end

        if is_list(value) then
            if length(value) is not 3 then
                _refuse("a color list must contain exactly three components")
            end
            give back _rgb_record_to_hsl(rgb(value))
        end

        _refuse("expected an RGB, HSL, or hex color")
        give back {h: 0, s: 0, l: 0}
    end

    to _coerce_rgb(value)
        if is_text(value) then
            give back from_hex(value)
        end

        if is_record(value) then
            if "r" is in keys(value) or "red" is in keys(value) then
                give back rgb(value)
            end
            if "h" is in keys(value) or "hue" is in keys(value) then
                give back from_hsl(value)
            end
            _refuse("expected an RGB, HSL, or hex color record")
        end

        if is_list(value) then
            give back rgb(value)
        end

        _refuse("expected an RGB, HSL, or hex color")
        give back {r: 0, g: 0, b: 0}
    end

    to from_hsl(value)
        set mcs_fh_color to hsl(value)
        set mcs_fh_hue to mcs_fh_color.h
        set mcs_fh_saturation to mcs_fh_color.s / 100
        set mcs_fh_lightness to mcs_fh_color.l / 100
        set mcs_fh_chroma to (1 - math.abs(2 * mcs_fh_lightness - 1)) * mcs_fh_saturation
        set mcs_fh_sector to mcs_fh_hue / 60
        set mcs_fh_second to mcs_fh_chroma * (1 - math.abs((mcs_fh_sector mod 2) - 1))

        set mcs_fh_red to 0
        set mcs_fh_green to 0
        set mcs_fh_blue to 0

        if mcs_fh_sector < 1 then
            set mcs_fh_red to mcs_fh_chroma
            set mcs_fh_green to mcs_fh_second
        else if mcs_fh_sector < 2 then
            set mcs_fh_red to mcs_fh_second
            set mcs_fh_green to mcs_fh_chroma
        else if mcs_fh_sector < 3 then
            set mcs_fh_green to mcs_fh_chroma
            set mcs_fh_blue to mcs_fh_second
        else if mcs_fh_sector < 4 then
            set mcs_fh_green to mcs_fh_second
            set mcs_fh_blue to mcs_fh_chroma
        else if mcs_fh_sector < 5 then
            set mcs_fh_red to mcs_fh_second
            set mcs_fh_blue to mcs_fh_chroma
        else
            set mcs_fh_red to mcs_fh_chroma
            set mcs_fh_blue to mcs_fh_second
        end

        set mcs_fh_match to mcs_fh_lightness - mcs_fh_chroma / 2
        set mcs_fh_red_out to math.round((mcs_fh_red + mcs_fh_match) * 255)
        set mcs_fh_green_out to math.round((mcs_fh_green + mcs_fh_match) * 255)
        set mcs_fh_blue_out to math.round((mcs_fh_blue + mcs_fh_match) * 255)
        give back rgb(mcs_fh_red_out, mcs_fh_green_out, mcs_fh_blue_out)
    end

    to to_hex(value)
        set mcs_hex_color to _coerce_rgb(value)
        set mcs_hex_output to "#"
        for each mcs_hex_channel in [mcs_hex_color.r, mcs_hex_color.g, mcs_hex_color.b]
            set mcs_hex_high to math.floor(mcs_hex_channel / 16)
            set mcs_hex_low to mcs_hex_channel - mcs_hex_high * 16
            set mcs_hex_output to mcs_hex_output + text.slice(HEX_DIGITS, mcs_hex_high, 1) + text.slice(HEX_DIGITS, mcs_hex_low, 1)
        end
        give back mcs_hex_output
    end

    to _linear(channel)
        if channel <= 0.03928 then
            give back channel / 12.92
        end
        give back math.pow((channel + 0.055) / 1.055, 2.4)
    end

    to relative_luminance(value)
        set mcs_lum_color to _coerce_rgb(value)
        set mcs_lum_red to _linear(mcs_lum_color.r / 255)
        set mcs_lum_green to _linear(mcs_lum_color.g / 255)
        set mcs_lum_blue to _linear(mcs_lum_color.b / 255)
        give back 0.2126 * mcs_lum_red + 0.7152 * mcs_lum_green + 0.0722 * mcs_lum_blue
    end

    to contrast_ratio(first, second)
        set mcs_cr_first to relative_luminance(first)
        set mcs_cr_second to relative_luminance(second)
        if mcs_cr_first < mcs_cr_second then
            set mcs_cr_lower to mcs_cr_first
            set mcs_cr_first to mcs_cr_second
            set mcs_cr_second to mcs_cr_lower
        end
        give back (mcs_cr_first + 0.05) / (mcs_cr_second + 0.05)
    end

    export rgb, hsl, from_hex, to_hex, to_hsl, from_hsl, relative_luminance, contrast_ratio
end
