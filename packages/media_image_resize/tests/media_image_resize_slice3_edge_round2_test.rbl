// Slice 3 hardening, round 2: extra edge and failure coverage that the
// existing suites do not exercise. Each public operation gets fresh cases.

test "slice3 round2: nearest maps a single-column image by destination row centers"
    import media_image_resize to R
    set source to {width: 1, height: 5, pixels: [10, 11, 12, 13, 14]}
    set result to R.resize_nearest(source, 3, 2)
    expect result.width to be 3
    expect result.height to be 2
    expect result.pixels to be [11, 11, 11, 13, 13, 13]
    set tall to R.resize_nearest({width: 1, height: 3, pixels: [7, 8, 9]}, 5, 2)
    expect tall.width to be 5
    expect tall.height to be 2
    expect tall.pixels to be [7, 7, 7, 7, 7, 9, 9, 9, 9, 9]
end

test "slice3 round2: nearest rejects float, boolean, and nested target sizes"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set bad_sizes to [[2.0001, 1], [1, 2.0001], [yes, 1], [1, no], [[2], 1], [1, [2]]]
    set failures to 0
    for each bad in bad_sizes
        set caught to no
        try
            R.resize_nearest(source, bad[0], bad[1])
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

test "slice3 round2: bilinear odd multi-channel rows sample the exact center"
    import media_image_resize to R
    set source to {width: 3, height: 1, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9]]}
    set result to R.resize_bilinear(source, 1, 1)
    expect result.width to be 1
    expect result.height to be 1
    expect result.pixels to be [[4, 5, 6]]
end

test "slice3 round2: bilinear single-column ramps clamp at both vertical edges"
    import media_image_resize to R
    set source to {width: 1, height: 3, pixels: [0, 90, 180]}
    set result to R.resize_bilinear(source, 1, 5)
    expect result.width to be 1
    expect result.height to be 5
    expect result.pixels to be [0, 36, 90, 144, 180]
end

test "slice3 round2: bilinear rejects rows whose channel counts disagree"
    import media_image_resize to R
    set source to {width: 2, height: 1, pixels: [[1, 2, 3], [4, 5]]}
    set caught to no
    set message to ""
    try
        R.resize_bilinear(source, 1, 1)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "consistent channel count") to be yes
end

test "slice3 round2: crop clips list-valued rows at right and bottom edges"
    import media_image_resize to R
    set source to {width: 3, height: 2, data: [[[1, 2], [3, 4], [5, 6]], [[7, 8], [9, 10], [11, 12]]]}
    set right_edge to R.crop_image(source, 2, 0, 9, 9)
    expect right_edge.width to be 1
    expect right_edge.height to be 2
    expect right_edge.pixels to be [[5, 6], [11, 12]]
    set bottom_edge to R.crop_image(source, 1, 1, 9, 9)
    expect bottom_edge.width to be 2
    expect bottom_edge.height to be 1
    expect bottom_edge.pixels to be [[9, 10], [11, 12]]
    set single to R.crop_image(source, 2, 1, 9, 9)
    expect single.width to be 1
    expect single.height to be 1
    expect single.pixels to be [[11, 12]]
end

test "slice3 round2: crop accepts float-zero origins and rejects zero float sizes"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set whole_float to R.crop_image(source, 0.0, 0.0, 1.0, 1.0)
    expect whole_float.width to be 1
    expect whole_float.height to be 1
    expect whole_float.pixels to be [1]
    set bad_rectangles to [[0, 0, 0.0, 1], [0, 0, 1, 0.0], [yes, 0, 1, 1], [0, 0, no, 1]]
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
end

test "slice3 round2: rotation near a right angle stays on the fixed canvas"
    import media_image_resize to R
    set source to {width: 4, height: 2, pixels: [0, 1, 2, 3, 4, 5, 6, 7]}
    set result to R.rotate_image(source, 89.999, no)
    expect result.width to be 4
    expect result.height to be 2
    expect length(result.pixels) to be 8
    for each pixel in result.pixels
        expect R._mir_is_finite(pixel) to be yes
    end
    set portrait to R.rotate_image(source, 90.001, no)
    expect portrait.width to be 4
    expect portrait.height to be 2
    expect length(portrait.pixels) to be 8
    for each pixel in portrait.pixels
        expect R._mir_is_finite(pixel) to be yes
    end
end

test "slice3 round2: free rotation uses zero backgrounds for multi-channel images"
    import media_image_resize to R
    set pixels to []
    set index to 0
    while index < 6
        set pixels to push(pixels, [10, 20, 30])
        set index to index + 1
    end
    set source to {width: 3, height: 2, pixels: pixels}
    set result to R.rotate_image(source, 45)
    expect result.width > 0 to be yes
    expect result.height > 0 to be yes
    expect length(result.pixels) to be result.width * result.height
    set blanks to 0
    set originals to 0
    for each pixel in result.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 3
        for each channel in pixel
            expect R._mir_is_finite(channel) to be yes
        end
        if pixel is [0, 0, 0] then
            set blanks to blanks + 1
        end
        if pixel is [10, 20, 30] then
            set originals to originals + 1
        end
    end
    expect blanks > 0 to be yes
    expect originals > 0 to be yes
end

test "slice3 round2: rotation rejects backgrounds that match no image shape"
    import media_image_resize to R
    set source to {width: 2, height: 1, pixels: [[1, 2, 3], [4, 5, 6]]}
    set bad_backgrounds to [[7, 8], [7, 8, 9, 10], [], [[]], [7.7e307, 0, 0]]
    set failures to 0
    for each bad in bad_backgrounds
        set caught to no
        try
            R.rotate_image(source, 45, yes, bad)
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
