test "slice3 hardening: rotation helper validates backgrounds like the public API"
    import media_image_resize to R
    set scalar to {width: 1, height: 1, pixels: [5]}
    set one_channel to {width: 1, height: 1, pixels: [[5]]}
    set rgb to {width: 1, height: 1, pixels: [[1, 2, 3]]}
    set scalar_result to R._mir_rotate_free(scalar, 45, yes, 9)
    expect scalar_result.width > 0 to be yes
    expect scalar_result.height > 0 to be yes
    set index to 0
    while index < length(scalar_result.pixels)
        expect is_number(scalar_result.pixels[index]) to be yes
        expect scalar_result.pixels[index] >= 5 to be yes
        expect scalar_result.pixels[index] <= 9 to be yes
        set index to index + 1
    end
    set one_result to R._mir_rotate_free(one_channel, 45, yes, 9)
    set index to 0
    while index < length(one_result.pixels)
        expect is_list(one_result.pixels[index]) to be yes
        expect length(one_result.pixels[index]) to be 1
        set index to index + 1
    end
    set rgb_result to R._mir_rotate_free(rgb, 45, yes, [7, 8, 9])
    set index to 0
    while index < length(rgb_result.pixels)
        expect is_list(rgb_result.pixels[index]) to be yes
        expect length(rgb_result.pixels[index]) to be 3
        expect R._mir_is_finite(rgb_result.pixels[index][0]) to be yes
        set index to index + 1
    end
    set bad_backgrounds to [[1, 2], [], [1, 2, 3, 4], [1.7e308, 0, 0], 1.7e308, "red", {}, [1, "2", 3]]
    set failures to 0
    for each bad in bad_backgrounds
        set caught to no
        try
            R._mir_rotate_free(rgb, 45, yes, bad)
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

test "slice3 hardening: bilinear helper clamps negative sample neighborhoods"
    import media_image_resize to R
    set row to {width: 2, height: 1, pixels: [10, 20]}
    expect R._mir_bilinear_pixel(row, 0 - 1.5, 0, yes) to be 10
    expect R._mir_bilinear_pixel(row, 0 - 10, 0, yes) to be 10
    expect R._mir_bilinear_pixel(row, 0.5, 0, yes) to be 15
    set column to {width: 1, height: 2, pixels: [10, 20]}
    expect R._mir_bilinear_pixel(column, 0, 0 - 1.5, yes) to be 10
    expect R._mir_bilinear_pixel(column, 0, 2.75, yes) to be 20
    set corner to {width: 2, height: 2, pixels: [10, 20, 30, 40]}
    expect R._mir_bilinear_pixel(corner, 0 - 4, 0 - 4, yes) to be 10
    expect R._mir_bilinear_pixel(corner, 5, 5, yes) to be 40
end

test "slice3 hardening: oversized source areas fail before payload allocation"
    import media_image_resize to R
    set bad_images to [
        {width: 2001, height: 2001, pixels: []},
        {width: 2001, height: 2001, data: []},
        {width: 2001, height: 2001, pixels: [[]]}
    ]
    set checks to 0
    set failures to 0
    for each bad in bad_images
        try
            R.resize_nearest(bad, 1, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R.resize_bilinear(bad, 1, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R.crop_image(bad, 0, 0, 1, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R.rotate_image(bad, 45)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be 12
    expect failures to be 0
end

test "slice3 hardening: oversized target and validation areas are rejected"
    import media_image_resize to R
    set source to {width: 1, height: 1, pixels: [1]}
    set checks to 0
    set failures to 0
    try
        R.resize_nearest(source, 2001, 2001)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    try
        R.resize_bilinear(source, 2001, 2001)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    set bad_dimensions to [[2001, 2001], [4000001, 1], [1, 4000001]]
    for each dims in bad_dimensions
        try
            R._mir_validate_pixels([], dims[0], dims[1])
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be 5
    expect failures to be 0
end

test "slice3 hardening: maximum-size crops clip correctly at every origin"
    import media_image_resize to R
    set source to {width: 5, height: 4, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]}
    set y to 0
    while y < source.height
        set x to 0
        while x < source.width
            set result to R.crop_image(source, x, y, 1000000, 1000000)
            expect result.width to be source.width - x
            expect result.height to be source.height - y
            expect length(result.pixels) to be result.width * result.height
            expect result.pixels[0] to be y * source.width + x
            expect result.pixels[length(result.pixels) - 1] to be 19
            set x to x + 1
        end
        set y to y + 1
    end
end

test "slice3 hardening: tiny finite samples interpolate without underflow"
    import media_image_resize to R
    set tiny to 1e-300
    set result to R.resize_bilinear({width: 2, height: 1, pixels: [tiny, 0 - tiny]}, 3, 1)
    expect result.pixels[0] to be tiny
    expect result.pixels[1] to be 0
    expect result.pixels[2] to be 0 - tiny
    for each pixel in result.pixels
        expect R._mir_is_finite(pixel) to be yes
        expect math.abs(pixel) <= tiny to be yes
    end
end

test "slice3 hardening: empty and non-list rows fail with package prefixes"
    import media_image_resize to R
    set bad_rows to [[], [[]], [[], []], [[1, 2], []], [[1, 2], [3, 4], []], [[1, 2], 5], [5], [[1, 2], [3, 4], 5]]
    set failures to 0
    for each bad in bad_rows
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

test "slice3 hardening: right-angle rotations validate but ignore backgrounds"
    import media_image_resize to R
    set scalar to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set rgb to {width: 2, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]}
    set rgb_base to R.rotate_image(rgb, 90)
    set rgb_background to R.rotate_image(rgb, 90, yes, [9, 8, 7])
    expect rgb_background.width to be rgb_base.width
    expect rgb_background.height to be rgb_base.height
    expect rgb_background.pixels to be rgb_base.pixels
    set scalar_base to R.rotate_image(scalar, 270)
    set scalar_background to R.rotate_image(scalar, 270, yes, 42)
    expect scalar_background.pixels to be scalar_base.pixels
    set bad_backgrounds to [[9, 8], [], [1.7e308, 0, 0]]
    set failures to 0
    for each bad in bad_backgrounds
        set caught to no
        try
            R.rotate_image(rgb, 90, yes, bad)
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
