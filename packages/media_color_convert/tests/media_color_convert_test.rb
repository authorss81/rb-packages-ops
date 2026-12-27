test "media_color_convert: hex_to_rgb expands shorthand and parses long form"
    import media_color_convert to C
    set short to C.hex_to_rgb("#abc")
    expect short.r to be 170
    expect short.g to be 187
    expect short.b to be 204

    set long to C.hex_to_rgb("#A1B2C3")
    expect long.r to be 161
    expect long.g to be 178
    expect long.b to be 195

    set bare to C.hex_to_rgb(" 00ff7f ")
    expect bare.r to be 0
    expect bare.g to be 255
    expect bare.b to be 127
end

test "media_color_convert: hex_to_rgb accepts the 0x prefix and mixed case"
    import media_color_convert to C
    set result to C.hex_to_rgb("0x0F0")
    expect result.r to be 0
    expect result.g to be 255
    expect result.b to be 0

    set mixed to C.hex_to_rgb("0XaBcDeF")
    expect mixed.r to be 171
    expect mixed.g to be 205
    expect mixed.b to be 239
end

test "media_color_convert: hex_to_rgb rejects malformed values"
    import media_color_convert to C
    set rejected to no
    try
        C.hex_to_rgb("#12")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#12345")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#ggg")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("1234zz")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb(123456)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#abcd")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("   ")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("0x")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("0X")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#11223344")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: rgb_to_hex formats lowercase six-digit colors"
    import media_color_convert to C
    expect C.rgb_to_hex(0, 0, 0) to be "#000000"
    expect C.rgb_to_hex(255, 255, 255) to be "#ffffff"
    expect C.rgb_to_hex(10, 11, 12) to be "#0a0b0c"
    expect C.rgb_to_hex({r: 171, g: 205, b: 239}) to be "#abcdef"
    expect C.rgb_to_hex([0, 128, 255]) to be "#0080ff"
    expect C.rgb_to_hex("#ABC") to be "#aabbcc"
    expect C.rgb_to_hex({h: 0, s: 100, l: 50}) to be "#ff0000"
end

test "media_color_convert: rgb_to_hex rejects invalid colors and channels"
    import media_color_convert to C
    set rejected to no
    try
        C.rgb_to_hex({r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex(0, 256, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex(0, 0, 1.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex([1, 2])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: rgb_to_hsl converts primary colors"
    import media_color_convert to C
    set red to C.rgb_to_hsl("#ff0000")
    expect red.h to be 0
    expect math.abs(red.s - 100) is less than 0.000001 to be yes
    expect math.abs(red.l - 50) is less than 0.000001 to be yes

    set green to C.rgb_to_hsl([0, 255, 0])
    expect math.abs(green.h - 120) is less than 0.000001 to be yes
    expect math.abs(green.s - 100) is less than 0.000001 to be yes
    expect math.abs(green.l - 50) is less than 0.000001 to be yes

    set blue to C.rgb_to_hsl({r: 0, g: 0, b: 255})
    expect math.abs(blue.h - 240) is less than 0.000001 to be yes
    expect math.abs(blue.s - 100) is less than 0.000001 to be yes
    expect math.abs(blue.l - 50) is less than 0.000001 to be yes

    set named to C.rgb_to_hsl({red: 255, green: 0, blue: 0})
    expect named.h to be 0
    expect math.abs(named.s - 100) is less than 0.000001 to be yes
end

test "media_color_convert: rgb_to_hsl handles neutrals and mixed colors"
    import media_color_convert to C
    set white to C.rgb_to_hsl(255, 255, 255)
    expect white.h to be 0
    expect white.s to be 0
    expect white.l to be 100

    set black to C.rgb_to_hsl(0, 0, 0)
    expect black.h to be 0
    expect black.s to be 0
    expect black.l to be 0

    set gray to C.rgb_to_hsl("#808080")
    expect gray.h to be 0
    expect gray.s to be 0
    expect math.abs(gray.l - 50.19607843137255) is less than 0.000001 to be yes

    set crimson to C.rgb_to_hsl("#be1e2d")
    expect math.abs(crimson.h - 354.375) is less than 0.000001 to be yes
    expect math.abs(crimson.s - 72.72727272727272) is less than 0.000001 to be yes
    expect math.abs(crimson.l - 43.13725490196079) is less than 0.000001 to be yes
end

test "media_color_convert: rgb_to_hsl rejects invalid values"
    import media_color_convert to C
    set rejected to no
    try
        C.rgb_to_hsl(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl([1, 2])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl("#12")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl({r: 300, g: 0, b: 0})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: hsl_to_rgb converts primary and neutral colors"
    import media_color_convert to C
    set red to C.hsl_to_rgb({h: 0, s: 100, l: 50})
    expect red.r to be 255
    expect red.g to be 0
    expect red.b to be 0

    set green to C.hsl_to_rgb([120, 100, 50])
    expect green.r to be 0
    expect green.g to be 255
    expect green.b to be 0

    set blue to C.hsl_to_rgb({hue: 240, saturation: 100, lightness: 50})
    expect blue.r to be 0
    expect blue.g to be 0
    expect blue.b to be 255

    set white to C.hsl_to_rgb(0, 0, 100)
    expect white.r to be 255
    expect white.g to be 255
    expect white.b to be 255

    set black to C.hsl_to_rgb(0, 0, 0)
    expect black.r to be 0
    expect black.g to be 0
    expect black.b to be 0
end

test "media_color_convert: hsl_to_rgb handles fractional and wrapped hues"
    import media_color_convert to C
    set mixed to C.hsl_to_rgb({h: 30, s: 50, l: 50})
    expect mixed.r to be 191
    expect mixed.g to be 128
    expect mixed.b to be 64

    set wrapped to C.hsl_to_rgb({h: 390, s: 100, l: 50})
    expect wrapped.r to be 255
    expect wrapped.g to be 128
    expect wrapped.b to be 0

    set full_turn to C.hsl_to_rgb({h: 420, s: 100, l: 50})
    expect full_turn.r to be 255
    expect full_turn.g to be 255
    expect full_turn.b to be 0

    set negative to C.hsl_to_rgb({h: -30, s: 100, l: 50})
    expect negative.r to be 255
    expect negative.g to be 0
    expect negative.b to be 128
end

test "media_color_convert: hsl_to_rgb wraps very large and fractional multi-turn hues"
    import media_color_convert to C
    set huge to C.hsl_to_rgb({h: 1000000000, s: 100, l: 50})
    set expected_huge to C.hsl_to_rgb({h: 280, s: 100, l: 50})
    expect huge.r to be expected_huge.r
    expect huge.g to be expected_huge.g
    expect huge.b to be expected_huge.b

    set fractional to C.hsl_to_rgb({h: 1000000000.5, s: 100, l: 50})
    set expected_fractional to C.hsl_to_rgb({h: 280.5, s: 100, l: 50})
    expect fractional.r to be expected_fractional.r
    expect fractional.g to be expected_fractional.g
    expect fractional.b to be expected_fractional.b

    set plus_turn to C.hsl_to_rgb({h: 360, s: 100, l: 50})
    expect plus_turn.r to be 255
    expect plus_turn.g to be 0
    expect plus_turn.b to be 0

    set double_turn to C.hsl_to_rgb({h: 720, s: 100, l: 50})
    expect double_turn.r to be 255
    expect double_turn.g to be 0
    expect double_turn.b to be 0

    set minus_turn to C.hsl_to_rgb({h: -360, s: 100, l: 50})
    expect minus_turn.r to be 255
    expect minus_turn.g to be 0
    expect minus_turn.b to be 0

    set minus_wrapped to C.hsl_to_rgb({h: -390, s: 100, l: 50})
    expect minus_wrapped.r to be 255
    expect minus_wrapped.g to be 0
    expect minus_wrapped.b to be 128
end

test "media_color_convert: hsl_to_rgb handles sector boundaries and zero saturation"
    import media_color_convert to C
    set yellow to C.hsl_to_rgb({h: 60, s: 100, l: 50})
    expect yellow.r to be 255
    expect yellow.g to be 255
    expect yellow.b to be 0

    set cyan to C.hsl_to_rgb({h: 180, s: 100, l: 50})
    expect cyan.r to be 0
    expect cyan.g to be 255
    expect cyan.b to be 255

    set magenta to C.hsl_to_rgb({h: 300, s: 100, l: 50})
    expect magenta.r to be 255
    expect magenta.g to be 0
    expect magenta.b to be 255

    set full_circle to C.hsl_to_rgb({h: 360, s: 100, l: 50})
    expect full_circle.r to be 255
    expect full_circle.g to be 0
    expect full_circle.b to be 0

    set desaturated to C.hsl_to_rgb({h: 123, s: 0, l: 50})
    expect desaturated.r to be 128
    expect desaturated.g to be 128
    expect desaturated.b to be 128
end

test "media_color_convert: HSL and RGB round trip through canonical values"
    import media_color_convert to C
    set colors to [[18, 52, 86], [190, 30, 45], [64, 128, 192], [250, 128, 7], [13, 14, 15]]
    for each color in colors
        set round_trip to C.hsl_to_rgb(C.rgb_to_hsl(color))
        expect round_trip.r to be color[0]
        expect round_trip.g to be color[1]
        expect round_trip.b to be color[2]
    end
end

test "media_color_convert: hsl_to_rgb rejects invalid values"
    import media_color_convert to C
    set rejected to no
    try
        C.hsl_to_rgb({h: 0, s: 101, l: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb({h: 0, s: 50, l: -1})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb("red")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb([0, 50])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb({h: 0, s: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: relative_luminance matches WCAG primaries"
    import media_color_convert to C
    expect C.relative_luminance("#000000") to be 0
    expect C.relative_luminance("#ffffff") to be 1
    expect math.abs(C.relative_luminance("#ff0000") - 0.2126) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#00ff00") - 0.7152) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#0000ff") - 0.0722) is less than 0.000001 to be yes
end

test "media_color_convert: relative_luminance handles neutral and mixed colors"
    import media_color_convert to C
    expect math.abs(C.relative_luminance("#808080") - 0.21586050011389923) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#777777") - 0.184474994500441) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#be1e2d") - 0.12065157661097876) is less than 0.000001 to be yes

    expect C.relative_luminance({r: 255, g: 255, b: 255}) to be 1
    expect C.relative_luminance([0, 0, 0]) to be 0
    expect math.abs(C.relative_luminance({h: 0, s: 100, l: 50}) - 0.2126) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance(255, 255, 255) - 1) is less than 0.000001 to be yes
end

test "media_color_convert: relative_luminance rejects invalid colors"
    import media_color_convert to C
    set rejected to no
    try
        C.relative_luminance("not a color")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.relative_luminance({r: 300, g: 0, b: 0})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.relative_luminance(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.relative_luminance({r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: contrast_ratio matches WCAG extremes and symmetry"
    import media_color_convert to C
    expect C.contrast_ratio("#000000", "#ffffff") to be 21
    expect C.contrast_ratio("#ffffff", "#000000") to be 21
    expect C.contrast_ratio("#abcdef", "#abcdef") to be 1
    expect C.contrast_ratio({r: 0, g: 0, b: 0}, [255, 255, 255]) to be 21
end

test "media_color_convert: contrast_ratio matches known WCAG pairs"
    import media_color_convert to C
    expect math.abs(C.contrast_ratio("#777777", "#ffffff") - 4.478089453577214) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio("#be1e2d", "#ffffff") - 6.152887777846929) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio("#123456", "#ffffff") - 12.717304079982272) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio({h: 0, s: 100, l: 50}, {h: 0, s: 0, l: 100}) - 3.9984767707539985) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio({hue: 0, saturation: 100, lightness: 50}, {hue: 0, saturation: 0, lightness: 100}) - 3.9984767707539985) is less than 0.000001 to be yes
end

test "media_color_convert: contrast_ratio rejects invalid colors in either argument"
    import media_color_convert to C
    set bad_colors to ["#ggg", "", 42, {r: 1, g: 2}, nothing, {r: 300, g: 0, b: 0}]
    for each bad in bad_colors
        set rejected to no
        try
            C.contrast_ratio(bad, "#ffffff")
        catch error
            set rejected to yes
        end
        expect rejected to be yes

        set rejected to no
        try
            C.contrast_ratio("#ffffff", bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end

test "media_color_convert: extended real-world color forms and grayscale sweep"
    import media_color_convert to C
    expect C.rgb_to_hex({red: 18, green: 52, blue: 86}) to be "#123456"
    expect C.rgb_to_hex("0XABCDEF") to be "#abcdef"
    expect C.hex_to_rgb(" 0xAbCdEf ").g to be 205

    set wrapped to C.rgb_to_hsl({hue: 750, saturation: 100, lightness: 50})
    set direct to C.rgb_to_hsl(C.hsl_to_rgb({h: 30, s: 100, l: 50}))
    expect math.abs(wrapped.h - direct.h) is less than 0.000001 to be yes
    expect math.abs(wrapped.s - direct.s) is less than 0.000001 to be yes
    expect math.abs(wrapped.l - direct.l) is less than 0.000001 to be yes

    set grays to [0, 1, 2, 15, 16, 17, 50, 127, 128, 129, 200, 254, 255]
    for each value in grays
        set gray_hsl to C.rgb_to_hsl({r: value, g: value, b: value})
        expect gray_hsl.h to be 0
        expect gray_hsl.s to be 0
        set gray_rgb to C.hsl_to_rgb(gray_hsl)
        expect gray_rgb.r to be value
        expect gray_rgb.g to be value
        expect gray_rgb.b to be value
    end
end

test "media_color_convert: extended malformed hex and component rejection"
    import media_color_convert to C
    set rejected to no
    try
        C.hex_to_rgb("0xabcde")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("0xz")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb({h: "0", s: 50, l: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb([0, 50, 50, 10])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl([255, 255, 255, 0])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.contrast_ratio({h: 0, s: 50, l: 50}, {r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: hex_to_rgb expands every shorthand digit and trims whitespace"
    import media_color_convert to C
    set pairs to [["0", 0], ["1", 17], ["2", 34], ["3", 51], ["4", 68], ["5", 85], ["6", 102], ["7", 119], ["8", 136], ["9", 153], ["a", 170], ["b", 187], ["c", 204], ["d", 221], ["e", 238], ["f", 255]]
    for each pair in pairs
        set color to C.hex_to_rgb("#" + pair[0] + pair[0] + pair[0])
        expect color.r to be pair[1]
        expect color.g to be pair[1]
        expect color.b to be pair[1]
    end

    set tabbed to C.hex_to_rgb("\t#AbC\n")
    expect tabbed.r to be 170
    expect tabbed.g to be 187
    expect tabbed.b to be 204

    set crlf to C.hex_to_rgb("\r\n0XfFf\r\n")
    expect crlf.r to be 255
    expect crlf.g to be 255
    expect crlf.b to be 255

    set spaced to C.hex_to_rgb("   #A1B2C3   ")
    expect spaced.r to be 161
    expect spaced.g to be 178
    expect spaced.b to be 195
end

test "media_color_convert: hex_to_rgb rejects a broad corpus of malformed text"
    import media_color_convert to C
    set bad_hexes to ["", " ", "\t", "\n", "#", "0x", "0X", "#0", "#12", "#1234", "#12345", "#1234567", "#12345678", "#11223344", "#ggg", "#12g", "gggggg", "12 345", "#12 34 56", " # 123 ", "0x 123", "0x#123", "##abc", "#0xabc", "-fff", "+fff", "0b111", "0o777", "rgb(1,2,3)", "red", "#12_456", "0x1234567", "deadbeef\n0", "abc\tdef", "１２３"]
    for each bad in bad_hexes
        set rejected to no
        try
            C.hex_to_rgb(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end

    set bad_values to [nothing, yes, no, 0, 42, 1.5, [], [0, 0, 0], {}, {r: 0, g: 0, b: 0}]
    for each bad in bad_values
        set rejected to no
        try
            C.hex_to_rgb(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end

test "media_color_convert: rgb_to_hex accepts every documented input form"
    import media_color_convert to C
    expect C.rgb_to_hex({red: 18, green: 52, blue: 86, alpha: 1}) to be "#123456"
    expect C.rgb_to_hex([255, 128, 0]) to be "#ff8000"
    expect C.rgb_to_hex("0XABCDEF") to be "#abcdef"
    expect C.rgb_to_hex("  #AbC  ") to be "#aabbcc"
    expect C.rgb_to_hex({hue: 210, saturation: 50, lightness: 40}) to be "#336699"
    expect C.rgb_to_hex({r: 0, g: 0, b: 255, alpha: 0.5}) to be "#0000ff"
    expect C.rgb_to_hex(255, 255, 255) to be "#ffffff"
    expect C.rgb_to_hex(0, 0, 0) to be "#000000"
end

test "media_color_convert: rgb_to_hex rejects invalid channels in any position"
    import media_color_convert to C
    set bad_channels to [nothing, yes, no, "", "1", [], {}, -1, -0.5, 1.5, 256, 1000, 255.0001, [1], {r: 1}]
    for each bad in bad_channels
        set rejected to no
        try
            C.rgb_to_hex(bad, 0, 0)
        catch error
            set rejected to yes
        end
        expect rejected to be yes

        set rejected to no
        try
            C.rgb_to_hex(0, bad, 0)
        catch error
            set rejected to yes
        end
        expect rejected to be yes

        set rejected to no
        try
            C.rgb_to_hex(0, 0, bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end

test "media_color_convert: single-argument color functions reject malformed colors"
    import media_color_convert to C
    set bad_colors to [nothing, yes, no, 42, 1.5, -1, 300, "", " ", "red", "#ggg", "#12", "#1234", [], [1, 2], [1, 2, 3, 4], [255, 0, "x"], {}, {r: 1, g: 2}, {r: 300, g: 0, b: 0}, {r: 1.5, g: 0, b: 0}, {h: 0, s: 101, l: 50}, {h: 0, s: 50, l: -1}]
    for each bad in bad_colors
        set rejected to no
        try
            C.rgb_to_hex(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes

        set rejected to no
        try
            C.rgb_to_hsl(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes

        set rejected to no
        try
            C.relative_luminance(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end

test "media_color_convert: rgb_to_hsl reports every primary and secondary sector"
    import media_color_convert to C
    set sectors to [["#ff0000", 0], ["#ffff00", 60], ["#00ff00", 120], ["#00ffff", 180], ["#0000ff", 240], ["#ff00ff", 300]]
    for each entry in sectors
        set color to C.rgb_to_hsl(entry[0])
        expect math.abs(color.h - entry[1]) is less than 0.000001 to be yes
        expect math.abs(color.s - 100) is less than 0.000001 to be yes
        expect math.abs(color.l - 50) is less than 0.000001 to be yes
    end
end

test "media_color_convert: rgb_to_hsl tracks hues around sector boundaries"
    import media_color_convert to C
    set red_wrap to C.rgb_to_hsl("#ff0001")
    expect math.abs(red_wrap.h - 359.7647058823529) is less than 0.000000001 to be yes
    expect math.abs(red_wrap.s - 100) is less than 0.000000001 to be yes

    set red_start to C.rgb_to_hsl("#ff0100")
    expect math.abs(red_start.h - 0.235294117647058) is less than 0.000000001 to be yes

    set green_start to C.rgb_to_hsl("#00ff01")
    expect math.abs(green_start.h - 120.23529411764706) is less than 0.000000001 to be yes

    set blue_wrap to C.rgb_to_hsl("#0001ff")
    expect math.abs(blue_wrap.h - 239.76470588235293) is less than 0.000000001 to be yes
end

test "media_color_convert: rgb_to_hsl accepts long-field records and ignores extra keys"
    import media_color_convert to C
    set color to C.rgb_to_hsl({red: 255, green: 0, blue: 0, alpha: 0.5})
    expect color.h to be 0
    expect math.abs(color.s - 100) is less than 0.000001 to be yes
    expect math.abs(color.l - 50) is less than 0.000001 to be yes

    set gray to C.rgb_to_hsl({red: 192, green: 192, blue: 192, name: "silver"})
    expect gray.h to be 0
    expect gray.s to be 0
    expect math.abs(gray.l - 75.29411764705883) is less than 0.000001 to be yes
end

test "media_color_convert: hsl_to_rgb rounds fractional results and wraps negative fractions"
    import media_color_convert to C
    set pink to C.hsl_to_rgb({h: 0, s: 50, l: 50})
    expect pink.r to be 191
    expect pink.g to be 64
    expect pink.b to be 64

    set dark_red to C.hsl_to_rgb({h: 0, s: 100, l: 25})
    expect dark_red.r to be 128
    expect dark_red.g to be 0
    expect dark_red.b to be 0

    set navy to C.hsl_to_rgb({h: 210, s: 50, l: 40})
    expect navy.r to be 51
    expect navy.g to be 102
    expect navy.b to be 153

    set negative_fraction to C.hsl_to_rgb({h: -0.5, s: 100, l: 50})
    set positive_fraction to C.hsl_to_rgb({h: 359.5, s: 100, l: 50})
    expect negative_fraction.r to be positive_fraction.r
    expect negative_fraction.g to be positive_fraction.g
    expect negative_fraction.b to be positive_fraction.b
    expect positive_fraction.r to be 255
    expect positive_fraction.g to be 0
    expect positive_fraction.b to be 2
end

test "media_color_convert: hsl_to_rgb handles zero saturation across the lightness range"
    import media_color_convert to C
    set percent to 0
    while percent <= 100
        set color to C.hsl_to_rgb({h: 123, s: 0, l: percent})
        set expected to math.round(percent * 255 / 100)
        expect color.r to be expected
        expect color.g to be expected
        expect color.b to be expected
        set percent to percent + 10
    end

    set black to C.hsl_to_rgb({h: 123, s: 100, l: 0})
    expect black.r to be 0
    expect black.g to be 0
    expect black.b to be 0

    set white to C.hsl_to_rgb({h: 123, s: 100, l: 100})
    expect white.r to be 255
    expect white.g to be 255
    expect white.b to be 255
end

test "media_color_convert: hsl_to_rgb wraps trillion-turn hues consistently"
    import media_color_convert to C
    set trillion to C.hsl_to_rgb({h: 1000000000000, s: 100, l: 50})
    set expected to C.hsl_to_rgb({h: 280, s: 100, l: 50})
    expect trillion.r to be expected.r
    expect trillion.g to be expected.g
    expect trillion.b to be expected.b

    set trillion_fraction to C.hsl_to_rgb({h: 1000000000000.5, s: 100, l: 50})
    set expected_fraction to C.hsl_to_rgb({h: 280.5, s: 100, l: 50})
    expect trillion_fraction.r to be expected_fraction.r
    expect trillion_fraction.g to be expected_fraction.g
    expect trillion_fraction.b to be expected_fraction.b
end

test "media_color_convert: hsl_to_rgb rejects a broad corpus of malformed inputs"
    import media_color_convert to C
    set bad_hsl to [nothing, yes, no, "", "red", 42, 1.5, [], [0], [0, 50], [0, 50, 50, 10], [0, 50, "x"], [0, -1, 50], [0, 50, 101], {}, {h: 0}, {h: 0, s: 50}, {h: 0, s: 101, l: 50}, {h: 0, s: -1, l: 50}, {h: 0, s: 50, l: 101}, {h: "0", s: 50, l: 50}, {h: 0, s: "50", l: 50}, {h: 0, s: 50, l: nothing}]
    for each bad in bad_hsl
        set rejected to no
        try
            C.hsl_to_rgb(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end

test "media_color_convert: partial three-argument calls are rejected for every function"
    import media_color_convert to C
    set rejected to no
    try
        C.rgb_to_hex(0, 128)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex(0, nothing, 255)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl(0, 128)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl(0, nothing, 255)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.relative_luminance(0, 128)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb(0, 50)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb(0, nothing, 50)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: relative_luminance respects the sRGB linearization threshold"
    import media_color_convert to C
    expect math.abs(C.relative_luminance(10, 10, 10) - 0.003035269835488375) is less than 0.000000000001 to be yes
    expect math.abs(C.relative_luminance(11, 11, 11) - 0.003346535763899161) is less than 0.000000000001 to be yes
    expect math.abs(C.relative_luminance("#0a0a0a") - 0.003035269835488375) is less than 0.000000000001 to be yes
    expect math.abs(C.relative_luminance("#0b0b0b") - 0.003346535763899161) is less than 0.000000000001 to be yes
end

test "media_color_convert: relative_luminance stays monotonic across the grayscale ramp"
    import media_color_convert to C
    set value to 0
    set previous to -1
    set failures to 0
    while value <= 255
        set luminance to C.relative_luminance(value, value, value)
        if luminance < previous then
            set failures to failures + 1
        end
        if luminance < 0 or luminance > 1 then
            set failures to failures + 1
        end
        set previous to luminance
        set value to value + 1
    end
    expect failures to be 0
end

test "media_color_convert: contrast_ratio is symmetric and bounded over a color corpus"
    import media_color_convert to C
    set corpus to ["#000000", "#ffffff", "#777777", "#be1e2d", "#123456", "#abcdef", "#010101", "#fefefe", {h: 0, s: 100, l: 50}, {h: 120, s: 100, l: 50}, {hue: 240, saturation: 100, lightness: 50}, [0, 0, 0], [255, 255, 255]]
    set failures to 0
    for each first in corpus
        set identity to C.contrast_ratio(first, first)
        if math.abs(identity - 1) > 0.000000001 then
            set failures to failures + 1
        end
        for each second in corpus
            set forward to C.contrast_ratio(first, second)
            set backward to C.contrast_ratio(second, first)
            if math.abs(forward - backward) > 0.000000001 then
                set failures to failures + 1
            end
            if forward < 1 or forward > 21 then
                set failures to failures + 1
            end
        end
    end
    expect failures to be 0
end

test "media_color_convert: validators report parseability without raising"
    import media_color_convert to C
    expect C.is_hex_color("#abc") to be yes
    expect C.is_hex_color(" 0XAbCdEf ") to be yes
    expect C.is_hex_color("0x123") to be yes
    expect C.is_hex_color("#abcd") to be no
    expect C.is_hex_color("#ggg") to be no
    expect C.is_hex_color("") to be no
    expect C.is_hex_color(42) to be no

    expect C.is_color("#abc") to be yes
    expect C.is_color({r: 1, g: 2, b: 3}) to be yes
    expect C.is_color({red: 1, green: 2, blue: 3}) to be yes
    expect C.is_color({h: 0, s: 50, l: 50}) to be yes
    expect C.is_color([255, 0, 0]) to be yes
    expect C.is_color([300, 100, 50]) to be yes
    expect C.is_color([360, 100, 50]) to be yes
    expect C.is_color([300, 200, 50]) to be no
    expect C.is_color(255, 0, 0) to be yes
    expect C.is_color(255, 0) to be no
    expect C.is_color("#ggg") to be no
    expect C.is_color([1, 2]) to be no
    expect C.is_color({r: 1, g: 2}) to be no
    expect C.is_color(42) to be no
    expect C.is_color(nothing) to be no

    expect C.is_hsl_color({h: 0, s: 50, l: 50}) to be yes
    expect C.is_hsl_color({hue: 0, saturation: 50, lightness: 50}) to be yes
    expect C.is_hsl_color([0, 50, 50]) to be yes
    expect C.is_hsl_color(0, 50, 50) to be yes
    expect C.is_hsl_color(0, 50) to be no
    expect C.is_hsl_color(0) to be no
    expect C.is_hsl_color({h: 0, s: 101, l: 50}) to be no
    expect C.is_hsl_color({r: 0, g: 0, b: 0}) to be no
    expect C.is_hsl_color("#fff") to be no
    expect C.is_hsl_color(nothing) to be no
end

test "media_color_convert: is_color accepts HSL lists without misclassifying malformed lists"
    import media_color_convert to C
    expect C.is_color([300, 100, 50]) to be yes
    expect C.is_color([-30, 100, 50]) to be yes
    expect C.is_color([360, 100, 50]) to be yes
    expect C.is_color([720.5, 100, 50]) to be yes
    expect C.is_color([300, 0, 100]) to be yes
    expect C.is_color({h: 300, s: 100, l: 50}) to be yes
    expect C.is_color({hue: 300, saturation: 100, lightness: 50}) to be yes
    expect C.is_color([300, 101, 50]) to be no
    expect C.is_color([300, 50, 101]) to be no
    expect C.is_color([300, 50, -1]) to be no
    expect C.is_color([300, "50", 50]) to be no
    expect C.is_color([300, 50]) to be no
    expect C.is_color([300, 50, 50, 1]) to be no
end

test "media_color_convert: hsl_to_rgb normalizes tiny negative and near-boundary hues"
    import media_color_convert to C
    set zero_hue to C.hsl_to_rgb({h: 0, s: 100, l: 50})
    set tiny_negative to C.hsl_to_rgb({h: -0.000000000000001, s: 100, l: 50})
    expect tiny_negative.r to be zero_hue.r
    expect tiny_negative.g to be zero_hue.g
    expect tiny_negative.b to be zero_hue.b
    expect C.is_hsl_color({h: -0.000000000000001, s: 100, l: 50}) to be yes

    set negative_zero to C.hsl_to_rgb({h: -0.0, s: 100, l: 50})
    expect negative_zero.r to be zero_hue.r
    expect negative_zero.g to be zero_hue.g
    expect negative_zero.b to be zero_hue.b

    set just_below to C.hsl_to_rgb({h: 359.999999999999, s: 100, l: 50})
    set zero_again to C.hsl_to_rgb({h: 0, s: 100, l: 50})
    expect just_below.r to be zero_again.r
    expect just_below.g to be zero_again.g
    expect just_below.b to be zero_again.b
end

test "media_color_convert: validators tolerate arbitrary malformed values"
    import media_color_convert to C
    set weird to [nothing, yes, no, 0, -1, 1.5, "", " ", "red", "#ggg", "#abc", [], [1], [1, 2], [1, 2, 3], {}, {r: 1}, {r: 1, g: 2, b: 3}, {h: 0, s: 50, l: 50}, {h: 0, s: 101, l: 50}]
    for each value in weird
        set hex_result to C.is_hex_color(value)
        set hex_boolean to hex_result is yes or hex_result is no
        expect hex_boolean to be yes

        set color_result to C.is_color(value)
        set color_boolean to color_result is yes or color_result is no
        expect color_boolean to be yes

        set hsl_result to C.is_hsl_color(value)
        set hsl_boolean to hsl_result is yes or hsl_result is no
        expect hsl_boolean to be yes
    end
end

test "media_color_convert: stress RGB, HSL, and hex round trips across a channel grid"
    import media_color_convert to C
    set checked to 0
    set failures to 0
    set red to 0
    while red <= 255
        set green to 0
        while green <= 255
            set blue to 0
            while blue <= 255
                set hex_text to C.rgb_to_hex(red, green, blue)
                set parsed to C.hex_to_rgb(hex_text)
                if parsed.r is not red or parsed.g is not green or parsed.b is not blue then
                    set failures to failures + 1
                end
                set as_hsl to C.rgb_to_hsl({r: red, g: green, b: blue})
                set round_trip to C.hsl_to_rgb(as_hsl)
                if round_trip.r is not red or round_trip.g is not green or round_trip.b is not blue then
                    set failures to failures + 1
                end
                set checked to checked + 1
                set blue to blue + 17
            end
            set green to green + 17
        end
        set red to red + 17
    end
    expect checked to be 4096
    expect failures to be 0
end

test "media_color_convert: stress exhaustive grayscale and integer hue sweeps"
    import media_color_convert to C
    set failures to 0
    set value to 0
    while value <= 255
        set gray_hsl to C.rgb_to_hsl(value, value, value)
        if gray_hsl.h is not 0 or gray_hsl.s is not 0 then
            set failures to failures + 1
        end
        set gray_rgb to C.hsl_to_rgb(gray_hsl)
        if gray_rgb.r is not value or gray_rgb.g is not value or gray_rgb.b is not value then
            set failures to failures + 1
        end
        set value to value + 1
    end

    set hue to 0
    while hue < 360
        set rgb to C.hsl_to_rgb({h: hue, s: 100, l: 50})
        if rgb.r < 0 or rgb.r > 255 or rgb.g < 0 or rgb.g > 255 or rgb.b < 0 or rgb.b > 255 then
            set failures to failures + 1
        end
        set returned to C.rgb_to_hsl(rgb)
        if math.abs(returned.h - hue) > 0.25 then
            set failures to failures + 1
        end
        if math.abs(returned.s - 100) > 0.25 then
            set failures to failures + 1
        end
        if math.abs(returned.l - 50) > 0.25 then
            set failures to failures + 1
        end
        set hue to hue + 1
    end
    expect failures to be 0
end
