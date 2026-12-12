test "slice3 regression: prime and single-line dimensions survive every operation"
    import media_image_resize to R
    set shapes to [[1, 1], [1, 2], [2, 1], [1, 7], [7, 1], [3, 5], [5, 3], [4, 6]]
    for each shape in shapes
        set width to shape[0]
        set height to shape[1]
        set pixels to []
        set y to 0
        while y < height
            set x to 0
            while x < width
                set pixels to push(pixels, x * 3 + y * 5)
                set x to x + 1
            end
            set y to y + 1
        end
        set source to {width: width, height: height, pixels: pixels}
        set nearest to R.resize_nearest(source, width, height)
        expect nearest.width to be width
        expect nearest.height to be height
        expect nearest.pixels to be pixels
        set bilinear to R.resize_bilinear(source, width, height)
        expect bilinear.width to be width
        expect bilinear.height to be height
        expect bilinear.pixels to be pixels
        set cropped to R.crop_image(source, 0, 0, width, height)
        expect cropped.width to be width
        expect cropped.height to be height
        expect cropped.pixels to be pixels
        set right to R.rotate_image(source, 90)
        expect right.width to be height
        expect right.height to be width
        expect length(right.pixels) to be width * height
        set restored to R.rotate_image(right, 270)
        expect restored.width to be width
        expect restored.height to be height
        expect restored.pixels to be pixels
    end
end

test "slice3 regression: full revolutions are exact copies for non-square images"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [1, 2, 3, 4, 5, 6]}
    for each angle in [0, 360, 720, 1080, 0 - 360, 0 - 720]
        set result to R.rotate_image(source, angle)
        expect result.width to be 3
        expect result.height to be 2
        expect result.pixels to be [1, 2, 3, 4, 5, 6]
    end
end

test "slice3 regression: crop clipping keeps row-major order at every origin"
    import media_image_resize to R
    set width to 5
    set height to 4
    set pixels to []
    set index to 0
    while index < width * height
        set pixels to push(pixels, index)
        set index to index + 1
    end
    set source to {width: width, height: height, pixels: pixels}
    set y to 0
    while y < height
        set x to 0
        while x < width
            for each crop_width in [1, 3, 99]
                for each crop_height in [1, 2, 99]
                    set result to R.crop_image(source, x, y, crop_width, crop_height)
                    set expected_width to crop_width
                    if x + crop_width > width then
                        set expected_width to width - x
                    end
                    set expected_height to crop_height
                    if y + crop_height > height then
                        set expected_height to height - y
                    end
                    expect result.width to be expected_width
                    expect result.height to be expected_height
                    expect length(result.pixels) to be expected_width * expected_height
                    expect result.pixels[0] to be y * width + x
                    expect result.pixels[length(result.pixels) - 1] to be (y + expected_height - 1) * width + x + expected_width - 1
                end
            end
            set x to x + 1
        end
        set y to y + 1
    end
end

test "slice3 regression: default rotation background equals explicit zero background"
    import media_image_resize to R
    set scalar to {width: 3, height: 2, pixels: [1, 2, 3, 4, 5, 6]}
    set rgb to {width: 3, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12], [13, 14, 15], [16, 17, 18]]}
    for each angle in [30, 45, 135, 200]
        for each do_expand in [yes, no]
            set scalar_default to R.rotate_image(scalar, angle, do_expand)
            set scalar_explicit to R.rotate_image(scalar, angle, do_expand, 0)
            expect scalar_default.width to be scalar_explicit.width
            expect scalar_default.height to be scalar_explicit.height
            expect scalar_default.pixels to be scalar_explicit.pixels
            set rgb_default to R.rotate_image(rgb, angle, do_expand)
            set rgb_explicit to R.rotate_image(rgb, angle, do_expand, [0, 0, 0])
            expect rgb_default.width to be rgb_explicit.width
            expect rgb_default.height to be rgb_explicit.height
            expect rgb_default.pixels to be rgb_explicit.pixels
        end
    end
end

test "slice3 regression: bilinear output stays inside the source value range"
    import media_image_resize to R
    set width to 8
    set height to 6
    set pixels to []
    set minimum to 1000000
    set maximum to 0 - 1000000
    set y to 0
    while y < height
        set x to 0
        while x < width
            set value to (x * 7 + y * 11) % 23
            if value < minimum then
                set minimum to value
            end
            if value > maximum then
                set maximum to value
            end
            set pixels to push(pixels, value)
            set x to x + 1
        end
        set y to y + 1
    end
    set source to {width: width, height: height, pixels: pixels}
    for each target in [[1, 1], [3, 8], [12, 2], [5, 5], [17, 9]]
        set result to R.resize_bilinear(source, target[0], target[1])
        expect result.width to be target[0]
        expect result.height to be target[1]
        expect length(result.pixels) to be target[0] * target[1]
        set index to 0
        while index < length(result.pixels)
            expect result.pixels[index] >= minimum to be yes
            expect result.pixels[index] <= maximum to be yes
            set index to index + 1
        end
    end
end

test "slice3 regression: row-list and flat-record inputs agree across operations"
    import media_image_resize to R
    set rows to [[1, 2, 3], [4, 5, 6], [7, 8, 9]]
    set flat to {width: 3, height: 3, pixels: [1, 2, 3, 4, 5, 6, 7, 8, 9]}
    set nearest_rows to R.resize_nearest(rows, 5, 4)
    set nearest_flat to R.resize_nearest(flat, 5, 4)
    expect nearest_rows.width to be nearest_flat.width
    expect nearest_rows.height to be nearest_flat.height
    expect nearest_rows.pixels to be nearest_flat.pixels
    set bilinear_rows to R.resize_bilinear(rows, 2, 7)
    set bilinear_flat to R.resize_bilinear(flat, 2, 7)
    expect bilinear_rows.pixels to be bilinear_flat.pixels
    set crop_rows to R.crop_image(rows, 1, 1, 2, 2)
    set crop_flat to R.crop_image(flat, 1, 1, 2, 2)
    expect crop_rows.width to be crop_flat.width
    expect crop_rows.height to be crop_flat.height
    expect crop_rows.pixels to be crop_flat.pixels
    set rotate_rows to R.rotate_image(rows, 37)
    set rotate_flat to R.rotate_image(flat, 37)
    expect rotate_rows.width to be rotate_flat.width
    expect rotate_rows.height to be rotate_flat.height
    expect rotate_rows.pixels to be rotate_flat.pixels
    set exact_rows to R.rotate_image(rows, 90)
    set exact_flat to R.rotate_image(flat, 90)
    expect exact_rows.width to be exact_flat.width
    expect exact_rows.height to be exact_flat.height
    expect exact_rows.pixels to be exact_flat.pixels
end

test "slice3 regression: malformed arguments always carry the package prefix"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set failures to 0
    set checks to 0
    for each bad in [0, 0 - 1, 1.5, 1000001, "2", yes, no, nothing, [], {}]
        try
            R.resize_nearest(source, bad, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R.resize_bilinear(source, 1, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R.crop_image(source, 0, 0, bad, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R.crop_image(source, 0, 0, 1, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    for each bad in [0 - 1, 0.5, 1000001, "0", yes, no, nothing, [], {}]
        try
            R.crop_image(source, bad, 0, 1, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R.crop_image(source, 0, bad, 1, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    for each bad in ["45", yes, no, nothing, [], {}]
        try
            R.rotate_image(source, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    for each bad in [0, 1, "yes", [], {}]
        try
            R.rotate_image(source, 45, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    for each bad in [[], [1, "2"], [[1], 2], {r: 1}, "red"]
        try
            R.rotate_image(source, 45, yes, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be 74
    expect failures to be 0
end

test "slice3 regression: defensive rotation helper rejects hostile options"
    import media_image_resize to R
    set source to {width: 2, height: 1, pixels: [1, 2]}
    set valid to R._mir_rotate_free(source, 45, yes, nothing)
    expect valid.width > 0 to be yes
    expect valid.height > 0 to be yes
    expect length(valid.pixels) to be valid.width * valid.height
    set failures to 0
    set checks to 0
    for each bad in [nothing, yes, no, "45", [], {}, [1]]
        try
            R._mir_rotate_free(source, bad, yes, nothing)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    for each bad in [0, 1, "yes", [], {}, nothing]
        try
            R._mir_rotate_free(source, 45, bad, nothing)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be 13
    expect failures to be 0
end
