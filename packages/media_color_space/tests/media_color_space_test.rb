test "media_color_space: rgb builds a canonical channel record"
    import media_color_space
    set color to media_color_space.rgb(12, 34, 56)
    expect color.r to be 12
    expect color.g to be 34
    expect color.b to be 56
end

test "media_color_space: rgb accepts lists, records, and hex text"
    import media_color_space
    set from_list to media_color_space.rgb([255, 128, 0])
    expect from_list.r to be 255
    expect from_list.g to be 128
    expect from_list.b to be 0

    set from_short_names to media_color_space.rgb({r: 1, g: 2, b: 3})
    expect from_short_names.r to be 1
    expect from_short_names.g to be 2
    expect from_short_names.b to be 3

    set from_long_names to media_color_space.rgb({red: 10, green: 20, blue: 30})
    expect from_long_names.r to be 10
    expect from_long_names.g to be 20
    expect from_long_names.b to be 30

    set from_text to media_color_space.rgb("#0f0")
    expect from_text.r to be 0
    expect from_text.g to be 255
    expect from_text.b to be 0
end

test "media_color_space: rgb rejects invalid channels"
    import media_color_space
    set rejected to no
    try
        media_color_space.rgb(-1, 0, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.rgb(0, 256, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.rgb(0, 0, 1.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.rgb("not a number", 0, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.rgb(1, 2, nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.rgb({r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.rgb([1, 2])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_space: hsl builds a canonical component record"
    import media_color_space
    set color to media_color_space.hsl(210, 50, 40)
    expect color.h to be 210
    expect color.s to be 50
    expect color.l to be 40
end

test "media_color_space: hsl wraps hue and accepts records and lists"
    import media_color_space
    expect media_color_space.hsl(-30, 100, 50).h to be 330
    expect media_color_space.hsl(390, 100, 50).h to be 30
    expect media_color_space.hsl(720, 100, 50).h to be 0

    set from_short_names to media_color_space.hsl({h: 120, s: 25, l: 75})
    expect from_short_names.h to be 120
    expect from_short_names.s to be 25
    expect from_short_names.l to be 75

    set from_long_names to media_color_space.hsl({hue: 240, saturation: 80, lightness: 20})
    expect from_long_names.h to be 240
    expect from_long_names.s to be 80
    expect from_long_names.l to be 20

    set from_list to media_color_space.hsl([90, 10, 60])
    expect from_list.h to be 90
    expect from_list.s to be 10
    expect from_list.l to be 60
end

test "media_color_space: hsl rejects invalid components"
    import media_color_space
    set rejected to no
    try
        media_color_space.hsl(0, -1, 50)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.hsl(0, 50, 101)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.hsl("0", 50, 50)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.hsl(0, 50, nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.hsl({h: 0, s: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.hsl([0, 50])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_space: from_hex expands shorthand and parses long form"
    import media_color_space
    set short to media_color_space.from_hex("#abc")
    expect short.r to be 170
    expect short.g to be 187
    expect short.b to be 204

    set long to media_color_space.from_hex("#A1B2C3")
    expect long.r to be 161
    expect long.g to be 178
    expect long.b to be 195

    set bare to media_color_space.from_hex(" 00ff7f ")
    expect bare.r to be 0
    expect bare.g to be 255
    expect bare.b to be 127
end

test "media_color_space: from_hex rejects malformed values"
    import media_color_space
    set rejected to no
    try
        media_color_space.from_hex("#12")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.from_hex("#12345")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.from_hex("#ggg")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.from_hex("1234zz")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.from_hex("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.from_hex(123456)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_space: to_hex formats lowercase six-digit colors"
    import media_color_space
    expect media_color_space.to_hex({r: 0, g: 0, b: 0}) to be "#000000"
    expect media_color_space.to_hex({r: 255, g: 255, b: 255}) to be "#ffffff"
    expect media_color_space.to_hex({r: 10, g: 11, b: 12}) to be "#0a0b0c"
    expect media_color_space.to_hex([171, 205, 239]) to be "#abcdef"
    expect media_color_space.to_hex("#ABC") to be "#aabbcc"
    expect media_color_space.to_hex({h: 0, s: 100, l: 50}) to be "#ff0000"
end

test "media_color_space: to_hex rejects invalid colors"
    import media_color_space
    set rejected to no
    try
        media_color_space.to_hex({r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.to_hex(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_space: to_hsl converts primary colors"
    import media_color_space
    set red to media_color_space.to_hsl("#ff0000")
    expect red.h to be 0
    expect math.abs(red.s - 100) is less than 0.000001 to be yes
    expect math.abs(red.l - 50) is less than 0.000001 to be yes

    set green to media_color_space.to_hsl([0, 255, 0])
    expect math.abs(green.h - 120) is less than 0.000001 to be yes
    expect math.abs(green.s - 100) is less than 0.000001 to be yes
    expect math.abs(green.l - 50) is less than 0.000001 to be yes

    set blue to media_color_space.to_hsl({r: 0, g: 0, b: 255})
    expect math.abs(blue.h - 240) is less than 0.000001 to be yes
    expect math.abs(blue.s - 100) is less than 0.000001 to be yes
    expect math.abs(blue.l - 50) is less than 0.000001 to be yes
end

test "media_color_space: to_hsl converts neutrals and mixed colors"
    import media_color_space
    set white to media_color_space.to_hsl("#ffffff")
    expect white.h to be 0
    expect white.s to be 0
    expect white.l to be 100

    set black to media_color_space.to_hsl("#000000")
    expect black.h to be 0
    expect black.s to be 0
    expect black.l to be 0

    set gray to media_color_space.to_hsl("#808080")
    expect gray.h to be 0
    expect gray.s to be 0
    expect math.abs(gray.l - 50.19607843137255) is less than 0.000001 to be yes

    set crimson to media_color_space.to_hsl("#be1e2d")
    expect math.abs(crimson.h - 354.375) is less than 0.000001 to be yes
    expect math.abs(crimson.s - 72.72727272727272) is less than 0.000001 to be yes
    expect math.abs(crimson.l - 43.13725490196079) is less than 0.000001 to be yes
end

test "media_color_space: to_hsl normalizes HSL records"
    import media_color_space
    set color to media_color_space.to_hsl({h: -30, s: 100, l: 50})
    expect color.h to be 330
    expect color.s to be 100
    expect color.l to be 50

    set rename to media_color_space.to_hsl({hue: 400, saturation: 75, lightness: 25})
    expect math.abs(rename.h - 40) is less than 0.000001 to be yes
    expect rename.s to be 75
    expect rename.l to be 25

    set gray to media_color_space.to_hsl("#777777")
    expect math.abs(gray.l - 46.666666666666664) is less than 0.000001 to be yes
end

test "media_color_space: to_hsl rejects invalid values"
    import media_color_space
    set rejected to no
    try
        media_color_space.to_hsl(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.to_hsl([1, 2])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.to_hsl("#12")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_space: from_hsl converts primary and neutral colors"
    import media_color_space
    set red to media_color_space.from_hsl({h: 0, s: 100, l: 50})
    expect red.r to be 255
    expect red.g to be 0
    expect red.b to be 0

    set green to media_color_space.from_hsl([120, 100, 50])
    expect green.r to be 0
    expect green.g to be 255
    expect green.b to be 0

    set blue to media_color_space.from_hsl({hue: 240, saturation: 100, lightness: 50})
    expect blue.r to be 0
    expect blue.g to be 0
    expect blue.b to be 255

    set white to media_color_space.from_hsl({h: 0, s: 0, l: 100})
    expect white.r to be 255
    expect white.g to be 255
    expect white.b to be 255

    set black to media_color_space.from_hsl({h: 0, s: 0, l: 0})
    expect black.r to be 0
    expect black.g to be 0
    expect black.b to be 0
end

test "media_color_space: from_hsl handles fractional and wrapped hues"
    import media_color_space
    set mixed to media_color_space.from_hsl({h: 30, s: 50, l: 50})
    expect mixed.r to be 191
    expect mixed.g to be 128
    expect mixed.b to be 64

    set wrapped to media_color_space.from_hsl({h: 390, s: 100, l: 50})
    expect wrapped.r to be 255
    expect wrapped.g to be 128
    expect wrapped.b to be 0

    set full_turn to media_color_space.from_hsl({h: 420, s: 100, l: 50})
    expect full_turn.r to be 255
    expect full_turn.g to be 255
    expect full_turn.b to be 0
end

test "media_color_space: HSL and RGB round trip through canonical values"
    import media_color_space
    set colors to [[18, 52, 86], [190, 30, 45], [64, 128, 192], [250, 128, 7], [13, 14, 15]]
    for each color in colors
        set round_trip to media_color_space.from_hsl(media_color_space.to_hsl(color))
        expect round_trip.r to be color[0]
        expect round_trip.g to be color[1]
        expect round_trip.b to be color[2]
    end
end

test "media_color_space: from_hsl rejects invalid values"
    import media_color_space
    set rejected to no
    try
        media_color_space.from_hsl({h: 0, s: 101, l: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.from_hsl({h: 0, s: 50, l: -1})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.from_hsl("red")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_space: relative_luminance matches WCAG primaries"
    import media_color_space
    expect media_color_space.relative_luminance("#000000") to be 0
    expect media_color_space.relative_luminance("#ffffff") to be 1
    expect math.abs(media_color_space.relative_luminance("#ff0000") - 0.2126) is less than 0.000001 to be yes
    expect math.abs(media_color_space.relative_luminance("#00ff00") - 0.7152) is less than 0.000001 to be yes
    expect math.abs(media_color_space.relative_luminance("#0000ff") - 0.0722) is less than 0.000001 to be yes
end

test "media_color_space: relative_luminance handles neutral and mixed colors"
    import media_color_space
    expect math.abs(media_color_space.relative_luminance("#808080") - 0.21586050011389923) is less than 0.000001 to be yes
    expect math.abs(media_color_space.relative_luminance("#777777") - 0.184474994500441) is less than 0.000001 to be yes
    expect math.abs(media_color_space.relative_luminance("#be1e2d") - 0.12065157661097876) is less than 0.000001 to be yes

    set from_record to media_color_space.relative_luminance({r: 255, g: 255, b: 255})
    expect from_record to be 1

    set from_list to media_color_space.relative_luminance([0, 0, 0])
    expect from_list to be 0

    set from_hsl to media_color_space.relative_luminance({h: 0, s: 100, l: 50})
    expect math.abs(from_hsl - 0.2126) is less than 0.000001 to be yes
end

test "media_color_space: relative_luminance rejects invalid colors"
    import media_color_space
    set rejected to no
    try
        media_color_space.relative_luminance("not a color")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.relative_luminance({r: 300, g: 0, b: 0})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.relative_luminance(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_space: contrast_ratio matches WCAG extremes and symmetry"
    import media_color_space
    expect media_color_space.contrast_ratio("#000000", "#ffffff") to be 21
    expect media_color_space.contrast_ratio("#ffffff", "#000000") to be 21
    expect media_color_space.contrast_ratio("#abcdef", "#abcdef") to be 1
    expect media_color_space.contrast_ratio({r: 0, g: 0, b: 0}, [255, 255, 255]) to be 21
end

test "media_color_space: contrast_ratio matches known WCAG pairs"
    import media_color_space
    expect math.abs(media_color_space.contrast_ratio("#777777", "#ffffff") - 4.478089453577214) is less than 0.000001 to be yes
    expect math.abs(media_color_space.contrast_ratio("#be1e2d", "#ffffff") - 6.152887777846929) is less than 0.000001 to be yes
    expect math.abs(media_color_space.contrast_ratio("#ff0000", "#008000") - 1.28483997166146) is less than 0.000001 to be yes
    expect math.abs(media_color_space.contrast_ratio("#123456", "#ffffff") - 12.717304079982272) is less than 0.000001 to be yes
end

test "media_color_space: contrast_ratio accepts HSL and rejects invalid colors"
    import media_color_space
    expect math.abs(media_color_space.contrast_ratio({h: 0, s: 100, l: 50}, {h: 120, s: 100, l: 25}) - 1.28483997166146) is less than 0.000001 to be yes

    set rejected to no
    try
        media_color_space.contrast_ratio("#fff", "#ggg")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        media_color_space.contrast_ratio("#fff", nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
