test "slice3 edge: mixed scalar and list pixels are rejected everywhere"
    import media_image_resize to R
    set bad_images to [
        {width: 2, height: 1, pixels: [5, [6]]},
        {width: 2, height: 1, pixels: [[5], 6]},
        {width: 2, height: 2, pixels: [1, [2], 3, [4]]},
        {width: 2, height: 2, pixels: [[1, 2], [3, 4], [5, 6], 7]},
        [[1, [2]], [[3], 4]]
    ]
    set failures to 0
    for each bad in bad_images
        set caught to 0
        try
            R.resize_nearest(bad, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.resize_bilinear(bad, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.crop_image(bad, 0, 0, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.rotate_image(bad, 90)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        if caught is not 4 then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "slice3 edge: pixels above the magnitude cap are rejected everywhere"
    import media_image_resize to R
    set huge to 1.7e308
    set negative_huge to 0 - 1.7e308
    set bad_images to [
        {width: 1, height: 1, pixels: [huge]},
        {width: 1, height: 1, pixels: [negative_huge]},
        {width: 1, height: 1, pixels: [[huge, 0, 0]]},
        {width: 2, height: 1, pixels: [[0, 0, 0], [huge, 0, 0]]},
        [[1, huge], [2, 3]],
        {width: 2, height: 1, data: [0, negative_huge]}
    ]
    set failures to 0
    for each bad in bad_images
        set caught to 0
        try
            R.resize_nearest(bad, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.resize_bilinear(bad, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.crop_image(bad, 0, 0, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.rotate_image(bad, 45)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        if caught is not 4 then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "slice3 edge: oversized and malformed arguments fail with package prefixes"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set huge to 1.7e308
    set negative_huge to 0 - 1.7e308
    set checks to 0
    set failures to 0
    try
        R.resize_nearest(source, huge, 1)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    try
        R.resize_bilinear(source, 1, negative_huge)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    try
        R.crop_image(source, huge, 0, 1, 1)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    try
        R.crop_image(source, 0, 0, huge, 1)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    try
        R.rotate_image(source, "north")
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    try
        R.rotate_image(source, 45, yes, [huge])
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    expect checks to be 6
    expect failures to be 0
end

test "slice3 edge: finite probe accepts finite values and rejects non-numbers"
    import media_image_resize to R
    expect R._mir_is_finite(0) to be yes
    expect R._mir_is_finite(0 - 0) to be yes
    expect R._mir_is_finite(1.5) to be yes
    expect R._mir_is_finite(0 - 1.5) to be yes
    expect R._mir_is_finite(1000000) to be yes
    expect R._mir_is_finite(1e300) to be yes
    expect R._mir_is_finite(0 - 1e300) to be yes
    expect R._mir_is_finite(1.7e308) to be yes
    expect R._mir_is_finite(0 - 1.7e308) to be yes
    for each bad in [nothing, yes, no, "0", "", [], [1], {}, {value: 1}]
        expect R._mir_is_finite(bad) to be no
    end
end

test "slice3 edge: integer guards accept boundaries and reject malformed values"
    import media_image_resize to R
    set huge to 1.7e308
    set negative_huge to 0 - 1.7e308
    expect R._mir_positive_int(1, "probe") to be 1
    expect R._mir_positive_int(1.0, "probe") to be 1
    expect R._mir_positive_int(1000000, "probe") to be 1000000
    expect R._mir_nonnegative_int(0, "probe") to be 0
    expect R._mir_nonnegative_int(1000000, "probe") to be 1000000
    set bad_positive to [0, 0 - 1, 1.5, huge, negative_huge, 1000001, "1", yes, no, nothing, [], {}]
    set failures to 0
    for each bad in bad_positive
        set caught to no
        try
            R._mir_positive_int(bad, "probe")
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    set bad_nonnegative to [0 - 1, 0.5, huge, negative_huge, 1000001, "0", yes, no, nothing, [], {}]
    for each bad in bad_nonnegative
        set caught to no
        try
            R._mir_nonnegative_int(bad, "probe")
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "slice3 edge: pixel probes accept valid shapes and reject hostile shapes"
    import media_image_resize to R
    for each good in [0, 0 - 1, 1.5, 1e300, 0 - 1e300, [1, 2, 3], [0], [1e300, 0 - 1e300]]
        expect R._mir_pixel_is_valid(good) to be yes
        expect R._mir_pixel_in_range(good) to be yes
    end
    for each bad in [nothing, yes, no, "1", "", [], [[]], [1, [2]], [[1], 2], {}, {value: 1}]
        expect R._mir_pixel_is_valid(bad) to be no
        expect R._mir_pixel_in_range(bad) to be no
    end
    expect R._mir_pixel_is_valid(1.7e308) to be yes
    expect R._mir_pixel_in_range(1.7e308) to be no
    expect R._mir_pixel_is_valid(0 - 1.7e308) to be yes
    expect R._mir_pixel_in_range(0 - 1.7e308) to be no
    expect R._mir_pixel_in_range([1, 1.7e308]) to be no
    expect R._mir_pixel_width(5) to be 1
    expect R._mir_pixel_width([1, 2, 3, 4]) to be 4
end

test "slice3 edge: angles normalize modulo full turns including negatives"
    import media_image_resize to R
    expect R._mir_normalize_angle(0) to be 0
    expect R._mir_normalize_angle(90) to be 90
    expect R._mir_normalize_angle(450) to be 90
    expect R._mir_normalize_angle(0 - 270) to be 90
    expect R._mir_normalize_angle(360) to be 0
    expect R._mir_normalize_angle(720) to be 0
    expect R._mir_normalize_angle(0 - 360) to be 0
    expect R._mir_normalize_angle(180) to be 180
    expect R._mir_normalize_angle(540) to be 180
    expect R._mir_normalize_angle(45.5) to be 45.5
    expect R._mir_normalize_angle(359.5) to be 359.5
    expect R._mir_normalize_angle(0 - 45) to be 315
    set failures to 0
    for each bad in ["90", yes, no, nothing, [], {}]
        set caught to no
        try
            R._mir_normalize_angle(bad)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "slice3 edge: direct pixel-list validation guards shape, length, and caps"
    import media_image_resize to R
    set valid to R._mir_validate_pixels([1, 2, 3, 4], 2, 2)
    expect valid.width to be 2
    expect valid.height to be 2
    expect valid.pixels to be [1, 2, 3, 4]
    set channels to R._mir_validate_pixels([[1, 2], [3, 4]], 2, 1)
    expect channels.pixels to be [[1, 2], [3, 4]]
    set bad_cases to [
        ["x", 1, 1],
        [[1, 2, 3], 2, 2],
        [[1], 0, 1],
        [[1], 1, 0],
        [[1], 1.5, 1],
        [[1], 1, 1.5],
        [[1], 1000001, 1],
        [[1], 1, 1000001],
        [[], 2001, 2001],
        [[nothing], 1, 1],
        [[[]], 1, 1],
        [[[1], 2], 1, 1],
        [[1, [2]], 2, 1],
        [[[1, 2], [3]], 2, 1],
        [[1.7e308], 1, 1]
    ]
    set failures to 0
    for each bad in bad_cases
        set caught to no
        try
            R._mir_validate_pixels(bad[0], bad[1], bad[2])
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "slice3 edge: channel cap accepts 256 and rejects 257 directly"
    import media_image_resize to R
    set allowed to []
    set index to 0
    while index < 256
        set allowed to push(allowed, index)
        set index to index + 1
    end
    set valid to R._mir_validate_pixels([allowed], 1, 1)
    expect length(valid.pixels[0]) to be 256
    set wide to []
    set index to 0
    while index <= 256
        set wide to push(wide, index)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        R._mir_validate_pixels([wide], 1, 1)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "at most 256 channels") to be yes
end

test "slice3 edge: rotation backgrounds honor channel count and magnitude caps"
    import media_image_resize to R
    set one_channel to {width: 1, height: 2, pixels: [[7], [8]]}
    set result to R.rotate_image(one_channel, 45, yes, 9)
    expect result.width > 0 to be yes
    expect result.height > 0 to be yes
    set index to 0
    while index < length(result.pixels)
        expect is_list(result.pixels[index]) to be yes
        set value to result.pixels[index][0]
        expect value >= 7 to be yes
        expect value <= 9 to be yes
        set index to index + 1
    end
    set scalar_image to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set scalar_result to R.rotate_image(scalar_image, 45, yes, [9])
    set index to 0
    while index < length(scalar_result.pixels)
        expect is_number(scalar_result.pixels[index]) to be yes
        set index to index + 1
    end
    set bad_backgrounds to [[9, 8], [], [1.7e308], 1.7e308, 0 - 1.7e308]
    set failures to 0
    for each bad in bad_backgrounds
        set caught to no
        try
            R.rotate_image(one_channel, 45, yes, bad)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "slice3 edge: pixels field takes precedence over data and extra fields are ignored"
    import media_image_resize to R
    set both to {width: 2, height: 1, pixels: [[1, 2], [3, 4]], data: [[9, 9], [9, 9]], label: "kept-out"}
    set result to R.resize_nearest(both, 2, 1)
    expect result.pixels to be [[1, 2], [3, 4]]
    set alias to {width: 2, height: 1, data: [[1, 2], [3, 4]], label: "ignored"}
    set alias_result to R.crop_image(alias, 0, 0, 2, 1)
    expect alias_result.pixels to be [[1, 2], [3, 4]]
    set broken to {width: 2, height: 1, pixels: nothing, data: [[1, 2], [3, 4]]}
    set caught to no
    try
        R.resize_nearest(broken, 2, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "slice3 edge: maximum finite samples interpolate without overflow"
    import media_image_resize to R
    set max to 1e300
    set ramp to {width: 2, height: 1, pixels: [max, 0 - max]}
    set result to R.resize_bilinear(ramp, 3, 1)
    expect result.pixels[0] to be max
    expect result.pixels[1] to be 0
    expect result.pixels[2] to be 0 - max
    set constant_image to {width: 2, height: 2, pixels: [max, max, max, max]}
    set constant_result to R.resize_bilinear(constant_image, 3, 3)
    set index to 0
    while index < length(constant_result.pixels)
        expect constant_result.pixels[index] to be max
        set index to index + 1
    end
end

test "slice3 edge: malformed containers fail with package-prefixed errors"
    import media_image_resize to R
    set bad_images to [
        nothing,
        yes,
        no,
        0,
        3.5,
        "image",
        [],
        [1, 2, 3],
        {},
        {width: 2, height: 2},
        {width: 2, height: 2, pixels: "1234"},
        {width: 0, height: 1, pixels: []},
        {width: 2, height: 2, pixels: [1, 2, 3]},
        [[1, 2], [3]],
        [[1, 2], []],
        [[1, 2], 3]
    ]
    set failures to 0
    for each bad in bad_images
        set caught to 0
        try
            R.resize_nearest(bad, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.resize_bilinear(bad, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.crop_image(bad, 0, 0, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        try
            R.rotate_image(bad, 90)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to caught + 1
            end
        end
        if caught is not 4 then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "slice3 edge: row images and flat images agree across every operation"
    import media_image_resize to R
    set rows to [[[1, 2, 3], [4, 5, 6]], [[7, 8, 9], [10, 11, 12]]]
    set flat to {width: 2, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]}
    expect R.resize_nearest(rows, 2, 2).pixels to be R.resize_nearest(flat, 2, 2).pixels
    expect R.resize_bilinear(rows, 3, 3).pixels to be R.resize_bilinear(flat, 3, 3).pixels
    expect R.crop_image(rows, 1, 0, 1, 2).pixels to be R.crop_image(flat, 1, 0, 1, 2).pixels
    expect R.rotate_image(rows, 90).pixels to be R.rotate_image(flat, 90).pixels
    expect R.rotate_image(rows, 37).pixels to be R.rotate_image(flat, 37).pixels
end

test "slice3 edge: accepted boundary values behave exactly like ordinary values"
    import media_image_resize to R
    set source to {width: 1, height: 1, pixels: [1]}
    set high to R._mir_positive_int(1000000, "probe")
    set low to R._mir_nonnegative_int(0, "probe")
    expect high to be 1000000
    expect low to be 0
    set zero_offset to R.crop_image(source, 0, 0, 1, 1)
    expect zero_offset.pixels to be [1]
    set full_turn to R.rotate_image(source, 360)
    expect full_turn.pixels to be [1]
    set negative_full_turn to R.rotate_image(source, 0 - 360)
    expect negative_full_turn.pixels to be [1]
end
