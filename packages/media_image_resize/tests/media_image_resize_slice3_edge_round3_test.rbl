test "slice3 round3: resize_nearest rejects nested pixel containers and signed zero targets"
    import media_image_resize to R
    set bad_images to [
        {width: 1, height: 1, pixels: {value: 1}},
        {width: 1, height: 1, data: {value: 1}},
        {width: 2, height: 1, pixels: [{value: 1}, 2]},
        {width: 2, height: 1, pixels: [[1, 2], {value: 3}]},
        [[1, {value: 2}]]
    ]
    set failures to 0
    for each bad in bad_images
        set caught to no
        try
            R.resize_nearest(bad, 1, 1)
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
    set source to {width: 1, height: 1, pixels: [7]}
    for each bad in [-0.0, 0.0, -1.0, -0.5]
        set caught to no
        try
            R.resize_nearest(source, bad, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        expect caught to be yes
    end
end

test "slice3 round3: resize_bilinear keeps fractional list channels and rejects nested channels"
    import media_image_resize to R
    set source to {width: 2, height: 1, pixels: [[0, 0], [100, 0.5]]}
    set result to R.resize_bilinear(source, 3, 1)
    expect result.width to be 3
    expect result.height to be 1
    expect result.pixels[0] to be [0, 0]
    expect result.pixels[1] to be [50, 0.25]
    expect result.pixels[2] to be [100, 0.5]
    set single to R.resize_bilinear({width: 1, height: 1, pixels: [[0.5]]}, 3, 2)
    set index to 0
    while index < length(single.pixels)
        expect single.pixels[index] to be [0.5]
        set index to index + 1
    end
    set bad_images to [
        {width: 1, height: 1, pixels: [[[1]]]},
        {width: 1, height: 1, pixels: [[1, [2]]]},
        {width: 1, height: 1, pixels: [[[1, 2], 3]]}
    ]
    set failures to 0
    for each bad in bad_images
        set caught to no
        try
            R.resize_bilinear(bad, 1, 1)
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

test "slice3 round3: crop_image rejects negative sizes and accepts signed zero origins"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set bad_rectangles to [
        [0, 0, -1, 1],
        [0, 0, 1, -1],
        [0, 0, -1000000, 1],
        [0, 0, 1, -1000000],
        [0, 0, -0.0, 1],
        [0, 0, 1, -0.0]
    ]
    set failures to 0
    for each bad in bad_rectangles
        set caught to no
        try
            R.crop_image(source, bad[0], bad[1], bad[2], bad[3])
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
    set result to R.crop_image(source, -0.0, -0.0, 2.0, 1.0)
    expect result.width to be 2
    expect result.height to be 1
    expect result.pixels to be [1, 2]
    set corner to R.crop_image(source, -0.0, 1.0, 1.0, 1.0)
    expect corner.width to be 1
    expect corner.height to be 1
    expect corner.pixels to be [3]
end

test "slice3 round3: rotate_image enforces the exact background magnitude boundary"
    import media_image_resize to R
    set maximum to 1e300
    set above to 1.1e300
    set scalar to {width: 2, height: 2, pixels: [0, 1, 2, 3]}
    set scalar_result to R.rotate_image(scalar, 45, yes, maximum)
    expect scalar_result.width > 0 to be yes
    expect scalar_result.height > 0 to be yes
    set saw_maximum to no
    for each pixel in scalar_result.pixels
        expect R._mir_is_finite(pixel) to be yes
        if pixel is maximum then
            set saw_maximum to yes
        end
    end
    expect saw_maximum to be yes
    set rgb to {width: 2, height: 1, pixels: [[1, 2, 3], [4, 5, 6]]}
    set rgb_result to R.rotate_image(rgb, 45, yes, [maximum, 0 - maximum, 0])
    for each pixel in rgb_result.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 3
        for each channel in pixel
            expect R._mir_is_finite(channel) to be yes
        end
    end
    set failures to 0
    for each bad in [above, 0 - above, [above, 0, 0], [0, 0 - above, 0]]
        set caught to no
        try
            R.rotate_image(rgb, 45, yes, bad)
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

test "slice3 round3: every public operation rejects a nested channel list in a flat pixel"
    import media_image_resize to R
    set bad to {width: 1, height: 1, pixels: [[[1, 2]]]}
    set checks to 0
    set failures to 0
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
        R.rotate_image(bad, 90)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    expect checks to be 4
    expect failures to be 0
end
