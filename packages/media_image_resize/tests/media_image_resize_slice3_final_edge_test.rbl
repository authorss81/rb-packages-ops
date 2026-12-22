test "slice3 final: crop clips oversized rectangles at the last row and column"
    import media_image_resize to R
    set image to {width: 3, height: 2, pixels: [1, 2, 3, 4, 5, 6]}
    set right_edge to R.crop_image(image, 2, 0, 10, 10)
    expect right_edge.width to be 1
    expect right_edge.height to be 2
    expect right_edge.pixels to be [3, 6]
    set bottom_edge to R.crop_image(image, 0, 1, 10, 10)
    expect bottom_edge.width to be 3
    expect bottom_edge.height to be 1
    expect bottom_edge.pixels to be [4, 5, 6]
    set single to R.crop_image(image, 2, 1, 1, 1)
    expect single.width to be 1
    expect single.height to be 1
    expect single.pixels to be [6]
end

test "slice3 final: crop rejects origins at or beyond the image bounds"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set bad_cases to [[2, 0, 1, 1], [0, 2, 1, 1], [3, 3, 1, 1], [0, 0, 0, 1], [0, 0, 1, 0], [0.5, 0, 1, 1], [0, 0.5, 1, 1]]
    set checks to 0
    set failures to 0
    for each bad in bad_cases
        try
            R.crop_image(image, bad[0], bad[1], bad[2], bad[3])
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be length(bad_cases)
    expect failures to be 0
end

test "slice3 final: target and expanded rotation areas are capped before allocation"
    import media_image_resize to R
    set tiny to {width: 1, height: 1, pixels: [0]}
    set checks to 0
    set failures to 0
    for each op in ["nearest", "bilinear"]
        try
            if op is "nearest" then
                R.resize_nearest(tiny, 2001, 2001)
            else
                R.resize_bilinear(tiny, 2001, 2001)
            end
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
            if not text.contains(to_text(error), "at most 4000000 pixels") then
                set failures to failures + 1
            end
        end
    end
    set wide_pixels to []
    set index to 0
    while index < 3000
        set wide_pixels to push(wide_pixels, index)
        set index to index + 1
    end
    set wide to {width: 3000, height: 1, pixels: wide_pixels}
    try
        R.rotate_image(wide, 45, yes, nothing)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
        if not text.contains(to_text(error), "at most 4000000 pixels") then
            set failures to failures + 1
        end
    end
    expect checks to be 3
    expect failures to be 0
end

test "slice3 final: large positive and negative angles match quarter turns"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set base to R.rotate_image(image, 90)
    for each angle in [450, 0 - 270, 3600090, 0 - 3599910]
        set result to R.rotate_image(image, angle)
        expect result.width to be base.width
        expect result.height to be base.height
        expect result.pixels to be base.pixels
    end
    set zero to R.rotate_image(image, 0)
    for each angle in [360, 0 - 360, 720, 0 - 720]
        set result to R.rotate_image(image, angle)
        expect result.width to be zero.width
        expect result.height to be zero.height
        expect result.pixels to be zero.pixels
    end
end

test "slice3 final: 256-channel pixels survive every transform"
    import media_image_resize to R
    set channels_a to []
    set channels_b to []
    set index to 0
    while index < 256
        set channels_a to push(channels_a, index)
        set channels_b to push(channels_b, index + 256)
        set index to index + 1
    end
    set image to {width: 2, height: 1, pixels: [channels_a, channels_b]}
    set results to [
        R.resize_nearest(image, 2, 1),
        R.resize_bilinear(image, 2, 1),
        R.crop_image(image, 1, 0, 1, 1),
        R.rotate_image(image, 90),
        R.rotate_image(image, 45, no)
    ]
    set failures to 0
    for each result in results
        if length(result.pixels) is not result.width * result.height then
            set failures to failures + 1
        end
        for each pixel in result.pixels
            if not is_list(pixel) then
                set failures to failures + 1
            else if length(pixel) is not 256 then
                set failures to failures + 1
            else
                for each channel in pixel
                    if not (channel is channel) or math.abs(channel) > 1e300 then
                        set failures to failures + 1
                    end
                end
            end
        end
    end
    expect failures to be 0
end

test "slice3 final: extreme finite samples stay finite through transforms"
    import media_image_resize to R
    set image to {width: 2, height: 1, pixels: [1e300, 0 - 1e300]}
    set results to [
        R.resize_nearest(image, 3, 1),
        R.resize_bilinear(image, 3, 1),
        R.crop_image(image, 1, 0, 1, 1),
        R.rotate_image(image, 45, yes, nothing),
        R.rotate_image(image, 33, no, nothing)
    ]
    set failures to 0
    for each result in results
        for each pixel in result.pixels
            if not (pixel is pixel) or math.abs(pixel) > 1e300 then
                set failures to failures + 1
            end
        end
    end
    expect failures to be 0
end

test "slice3 final: scalar and list backgrounds keep the image pixel shape"
    import media_image_resize to R
    set scalar to {width: 2, height: 1, pixels: [5, 6]}
    set one_channel to {width: 2, height: 1, pixels: [[5], [6]]}
    set scalar_list_background to R.rotate_image(scalar, 45, yes, [7])
    for each pixel in scalar_list_background.pixels
        expect is_number(pixel) to be yes
        expect pixel is pixel to be yes
        expect math.abs(pixel) <= 1e300 to be yes
    end
    set scalar_background to R.rotate_image(one_channel, 45, yes, 9)
    for each pixel in scalar_background.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 1
        expect pixel[0] is pixel[0] to be yes
        expect math.abs(pixel[0]) <= 1e300 to be yes
    end
    set list_background to R.rotate_image(one_channel, 45, yes, [11])
    for each pixel in list_background.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 1
        expect pixel[0] is pixel[0] to be yes
        expect math.abs(pixel[0]) <= 1e300 to be yes
    end
end

test "slice3 final: every public operation rejects malformed images cleanly"
    import media_image_resize to R
    set bad_images to [
        nothing,
        0,
        "image",
        {},
        [],
        [1, 2],
        [[1, 2], [3]],
        {width: 1},
        {width: 1, height: 1},
        {width: 1, height: 1, pixels: []},
        {width: 2, height: 2, pixels: [1, 2, 3]},
        {width: 1, height: 1, pixels: [[]]},
        {width: 1, height: 1, pixels: [nothing]},
        {width: 1, height: 1, pixels: [[1, nothing]]},
        {width: 1.5, height: 1, pixels: [1]},
        {width: 1, height: 1, pixels: [[1], 2]}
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
    expect checks to be length(bad_images) * 4
    expect failures to be 0
end

test "slice3 final: pixels take precedence over data and rows stay equivalent"
    import media_image_resize to R
    set both to {width: 2, height: 1, pixels: [1, 2], data: [3, 4]}
    expect R.resize_nearest(both, 2, 1).pixels to be [1, 2]
    set alias to {width: 2, height: 1, data: [3, 4]}
    expect R.resize_nearest(alias, 2, 1).pixels to be [3, 4]
    set flat to {width: 3, height: 2, pixels: [1, 2, 3, 4, 5, 6]}
    set rows to [[1, 2, 3], [4, 5, 6]]
    set row_record to {width: 3, height: 2, pixels: rows}
    expect R.resize_nearest(row_record, 2, 2).pixels to be R.resize_nearest(flat, 2, 2).pixels
    expect R.resize_bilinear(row_record, 4, 1).pixels to be R.resize_bilinear(flat, 4, 1).pixels
    expect R.crop_image(row_record, 1, 1, 2, 1).pixels to be R.crop_image(flat, 1, 1, 2, 1).pixels
    expect R.rotate_image(row_record, 90).pixels to be R.rotate_image(flat, 90).pixels
    expect R.rotate_image(row_record, 45).pixels to be R.rotate_image(flat, 45).pixels
end

test "slice3 final: single-pixel images survive every operation"
    import media_image_resize to R
    set image to {width: 1, height: 1, pixels: [[12, 34, 56]]}
    set results to [
        R.resize_nearest(image, 1, 1),
        R.resize_nearest(image, 4, 3),
        R.resize_bilinear(image, 1, 1),
        R.resize_bilinear(image, 5, 2),
        R.crop_image(image, 0, 0, 1, 1),
        R.crop_image(image, 0, 0, 9, 9),
        R.rotate_image(image, 90),
        R.rotate_image(image, 180),
        R.rotate_image(image, 270, no),
        R.rotate_image(image, 45, yes, [1, 2, 3]),
        R.rotate_image(image, 0 - 30, no, [4, 5, 6])
    ]
    set failures to 0
    for each result in results
        expect result.width >= 1 to be yes
        expect result.height >= 1 to be yes
        if length(result.pixels) is not result.width * result.height then
            set failures to failures + 1
        end
        for each pixel in result.pixels
            if length(pixel) is not 3 then
                set failures to failures + 1
            end
        end
    end
    expect failures to be 0
end
