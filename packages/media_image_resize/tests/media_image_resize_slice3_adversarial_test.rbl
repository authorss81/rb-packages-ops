test "slice3 adversarial: floating integral angles stay on exact quarter-turn paths"
    import media_image_resize to R
    set source to {width: 4, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}
    set base90 to R.rotate_image(source, 90)
    for each angle in [90.0, 450.0, 0 - 270.0, 810.0]
        set result to R.rotate_image(source, angle)
        expect result.width to be base90.width
        expect result.height to be base90.height
        expect result.pixels to be base90.pixels
    end
    set base180 to R.rotate_image(source, 180)
    for each angle in [180.0, 0 - 180.0, 540.0, 0 - 540.0]
        set result to R.rotate_image(source, angle)
        expect result.width to be base180.width
        expect result.height to be base180.height
        expect result.pixels to be base180.pixels
    end
    set base270 to R.rotate_image(source, 270)
    for each angle in [270.0, 0 - 90.0, 630.0, 0 - 450.0]
        set result to R.rotate_image(source, angle)
        expect result.width to be base270.width
        expect result.height to be base270.height
        expect result.pixels to be base270.pixels
    end
    set base0 to R.rotate_image(source, 0)
    for each angle in [0.0, 360.0, 0 - 360.0, 720.0, 0 - 720.0]
        set result to R.rotate_image(source, angle)
        expect result.width to be base0.width
        expect result.height to be base0.height
        expect result.pixels to be base0.pixels
    end
end

test "slice3 adversarial: omitted rotation options match explicit nothing"
    import media_image_resize to R
    set source to {width: 5, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]}
    set implicit to R.rotate_image(source, 42)
    set explicit to R.rotate_image(source, 42, nothing, nothing)
    expect explicit.width to be implicit.width
    expect explicit.height to be implicit.height
    expect explicit.pixels to be implicit.pixels
    set clipped to R.rotate_image(source, 42, no)
    set clipped_explicit to R.rotate_image(source, 42, no, nothing)
    expect clipped.width to be source.width
    expect clipped.height to be source.height
    expect clipped_explicit.width to be clipped.width
    expect clipped_explicit.height to be clipped.height
    expect clipped_explicit.pixels to be clipped.pixels
end

test "slice3 adversarial: transformations never mutate their inputs"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]}
    set snapshot to [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]
    set nearest to R.resize_nearest(source, 3, 3)
    set bilinear to R.resize_bilinear(source, 3, 3)
    set cropped to R.crop_image(source, 0, 1, 2, 1)
    set turned to R.rotate_image(source, 90)
    set tilted to R.rotate_image(source, 37)
    expect nearest.width to be 3
    expect bilinear.width to be 3
    expect cropped.pixels to be [[7, 8, 9], [10, 11, 12]]
    expect turned.width to be 2
    expect tilted.width > 0 to be yes
    expect source.width to be 2
    expect source.height to be 2
    expect source.pixels to be snapshot
end

test "slice3 adversarial: crop caps clip at the maximum width and height"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set wide to R.crop_image(source, 0, 0, 1000000, 1)
    expect wide.width to be 3
    expect wide.height to be 1
    expect wide.pixels to be [0, 1, 2]
    set tall to R.crop_image(source, 2, 0, 1, 1000000)
    expect tall.width to be 1
    expect tall.height to be 2
    expect tall.pixels to be [2, 5]
    set bad_crops to [
        [1000000, 0, 1, 1],
        [0, 1000000, 1, 1],
        [0, 0, 1000001, 1],
        [0, 0, 1, 1000001]
    ]
    set checks to 0
    set failures to 0
    for each bad in bad_crops
        try
            R.crop_image(source, bad[0], bad[1], bad[2], bad[3])
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be 4
    expect failures to be 0
end

test "slice3 adversarial: target area cap rejects before allocating output"
    import media_image_resize to R
    set source to {width: 1, height: 1, pixels: [0]}
    set checks to 0
    set failures to 0
    try
        R.resize_nearest(source, 2001, 2001)
    catch error of Runtime
        set checks to checks + 1
        if text.contains(to_text(error), "media_image_resize:") then
            expect text.contains(to_text(error), "at most") to be yes
        else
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
    expect checks to be 2
    expect failures to be 0
end

test "slice3 adversarial: every output uses only canonical fields"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [0, 1, 2, 3]}
    set results to [
        R.resize_nearest(source, 3, 1),
        R.resize_bilinear(source, 1, 3),
        R.crop_image(source, 1, 1, 1, 1),
        R.rotate_image(source, 90),
        R.rotate_image(source, 33),
        R.rotate_image(source, 33, no)
    ]
    for each result in results
        set field_names to keys(result)
        expect length(field_names) to be 3
        expect ("width" is in field_names) to be yes
        expect ("height" is in field_names) to be yes
        expect ("pixels" is in field_names) to be yes
        expect ("data" is in field_names) to be no
    end
end

test "slice3 adversarial: scalar and one-channel list images keep distinct shapes"
    import media_image_resize to R
    set scalar to {width: 2, height: 1, pixels: [5, 6]}
    set listed to {width: 2, height: 1, pixels: [[5], [6]]}
    set scalar_up to R.resize_nearest(scalar, 4, 1)
    set listed_up to R.resize_nearest(listed, 4, 1)
    expect scalar_up.pixels to be [5, 5, 6, 6]
    expect listed_up.pixels to be [[5], [5], [6], [6]]
    for each pixel in scalar_up.pixels
        expect is_number(pixel) to be yes
    end
    for each pixel in listed_up.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 1
    end
    set scalar_turn to R.rotate_image(scalar, 90)
    set listed_turn to R.rotate_image(listed, 90)
    expect scalar_turn.width to be 1
    expect scalar_turn.height to be 2
    expect listed_turn.width to be 1
    expect listed_turn.height to be 2
    expect scalar_turn.pixels to be [5, 6]
    expect listed_turn.pixels to be [[5], [6]]
end

test "slice3 adversarial: negative extreme samples stay finite and exact"
    import media_image_resize to R
    set max to 1e300
    set floor to 0 - max
    set image to {width: 2, height: 2, pixels: [floor, floor, floor, floor]}
    set resized to R.resize_bilinear(image, 3, 3)
    for each pixel in resized.pixels
        expect pixel is pixel to be yes
        expect math.abs(pixel) <= 1e300 to be yes
        expect pixel to be floor
    end
    set rotated to R.rotate_image(image, 45)
    for each pixel in rotated.pixels
        expect pixel is pixel to be yes
        expect math.abs(pixel) <= 1e300 to be yes
        expect pixel >= floor to be yes
        expect pixel <= 0 to be yes
    end
    set cropped to R.crop_image(image, 0, 0, 1, 1)
    expect cropped.pixels[0] to be floor
end

test "slice3 adversarial: nullable rotation options reject hostile values cleanly"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [0, 1, 2, 3]}
    set rgb to {width: 1, height: 1, pixels: [[1, 2, 3]]}
    set checks to 0
    set failures to 0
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
    for each bad in ["bg", [], [[]], [1, [2]], {}, yes, [1, 2]]
        try
            R.rotate_image(source, 45, yes, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    try
        R.rotate_image(rgb, 45, yes, 1)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "media_image_resize:") then
            set failures to failures + 1
        end
    end
    expect checks to be 13
    expect failures to be 0
end

test "slice3 adversarial: returned images stay independent after mutation"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]}
    set snapshot to [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]
    set nearest_a to R.resize_nearest(source, 3, 3)
    set nearest_b to R.resize_nearest(source, 3, 3)
    set bilinear_a to R.resize_bilinear(source, 3, 3)
    set bilinear_b to R.resize_bilinear(source, 3, 3)
    set crop_a to R.crop_image(source, 0, 1, 2, 1)
    set crop_b to R.crop_image(source, 0, 1, 2, 1)
    set rotate_a to R.rotate_image(source, 90)
    set rotate_b to R.rotate_image(source, 90)
    set tilt_a to R.rotate_image(source, 37)
    set tilt_b to R.rotate_image(source, 37)
    expect nearest_a.pixels to be nearest_b.pixels
    expect bilinear_a.pixels to be bilinear_b.pixels
    expect crop_a.pixels to be crop_b.pixels
    expect rotate_a.pixels to be rotate_b.pixels
    expect tilt_a.pixels to be tilt_b.pixels
    set nearest_a.width to 99
    expect nearest_b.width to be 3
    expect source.width to be 2
    set bilinear_a.height to 99
    expect bilinear_b.height to be 3
    expect source.height to be 2
    set crop_a.pixels to []
    expect crop_b.pixels to be [[7, 8, 9], [10, 11, 12]]
    set rotate_a.pixels to []
    expect rotate_b.pixels to be [[7, 8, 9], [1, 2, 3], [10, 11, 12], [4, 5, 6]]
    set tilt_a.pixels to []
    expect length(tilt_b.pixels) > 0 to be yes
    set source.pixels to []
    expect length(nearest_b.pixels) to be 9
    expect length(bilinear_b.pixels) to be 9
    expect crop_b.pixels to be [[7, 8, 9], [10, 11, 12]]
    expect length(rotate_b.pixels) to be 4
    expect length(tilt_b.pixels) > 0 to be yes
    set source.pixels to snapshot
    set fresh_nearest to R.resize_nearest(source, 3, 3)
    set fresh_bilinear to R.resize_bilinear(source, 3, 3)
    set fresh_crop to R.crop_image(source, 0, 1, 2, 1)
    set fresh_rotate to R.rotate_image(source, 90)
    set fresh_tilt to R.rotate_image(source, 37)
    set nearest_b.pixels to []
    expect length(fresh_nearest.pixels) to be 9
    set bilinear_b.pixels to []
    expect length(fresh_bilinear.pixels) to be 9
    set crop_b.pixels to []
    expect fresh_crop.pixels to be [[7, 8, 9], [10, 11, 12]]
    set rotate_b.pixels to []
    expect length(fresh_rotate.pixels) to be 4
    set tilt_b.pixels to []
    expect length(fresh_tilt.pixels) > 0 to be yes
    expect source.pixels to be snapshot
end

test "slice3 adversarial: nested pixel and channel lists stay independent after mutation"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]}
    set nearest to R.resize_nearest(source, 2, 2)
    set bilinear to R.resize_bilinear(source, 2, 2)
    set cropped to R.crop_image(source, 0, 0, 2, 2)
    set rotated to R.rotate_image(source, 90)
    set tilted to R.rotate_image(source, 37)
    set source_pixel to source.pixels[0]
    append("source_pixel", 99)
    expect source.pixels[0] to be [1, 2, 3]
    expect source.pixels[0][0] to be 1
    set nearest_pixel to nearest.pixels[0]
    append("nearest_pixel", 99)
    expect nearest.pixels[0] to be [1, 2, 3]
    expect nearest.pixels[0][0] to be 1
    set bilinear_pixel to bilinear.pixels[1]
    append("bilinear_pixel", 99)
    expect bilinear.pixels[1] to be [4, 5, 6]
    set cropped_pixel to cropped.pixels[3]
    append("cropped_pixel", 99)
    expect cropped.pixels[3] to be [10, 11, 12]
    expect cropped.pixels[3][2] to be 12
    set rotated_pixel to rotated.pixels[0]
    append("rotated_pixel", 99)
    expect rotated.pixels[0] to be [7, 8, 9]
    set tilt_pixel to tilted.pixels[0]
    append("tilt_pixel", 99)
    expect length(tilted.pixels[0]) to be 3
    expect source.pixels[0] to be [1, 2, 3]
end

test "slice3 adversarial: width-one records reject ambiguous nested row shapes deterministically"
    import media_image_resize to R
    set ambiguous_width_one to [
        {width: 1, height: 1, pixels: [[[1, 2, 3]]]},
        {width: 1, height: 2, pixels: [[[1, 2]], [[3, 4]]]},
        {width: 1, height: 1, pixels: [[[1]]]}
    ]
    for each bad in ambiguous_width_one
        set caught to no
        try
            R.crop_image(bad, 0, 0, 1, 1)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        expect caught to be yes
    end
    set flat_wins to R.crop_image({width: 1, height: 2, pixels: [[7], [8]]}, 0, 0, 1, 2)
    expect flat_wins.pixels to be [[7], [8]]
    for each pixel in flat_wins.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 1
    end
    set scalar_rows to R.crop_image({width: 1, height: 2, pixels: [7, 8]}, 0, 0, 1, 2)
    expect scalar_rows.pixels to be [7, 8]
    set row_list to R.crop_image([[[1, 2, 3]], [[4, 5, 6]]], 0, 0, 1, 2)
    expect row_list.width to be 1
    expect row_list.height to be 2
    expect row_list.pixels to be [[1, 2, 3], [4, 5, 6]]
    set caught to no
    try
        R.crop_image({width: 1, height: 2, pixels: [[[1, 2]], 3]}, 0, 0, 1, 1)
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "slice3 adversarial: rotation helper normalizes huge finite angles safely"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    for each angle in [1.7e308, 0 - 1.7e308, 360, 720, 0 - 1080]
        set result to R._mir_rotate_free(source, angle, yes, 0)
        expect R._mir_is_finite(result.width) to be yes
        expect R._mir_is_finite(result.height) to be yes
        expect result.width >= 1 to be yes
        expect result.height >= 1 to be yes
        expect length(result.pixels) to be result.width * result.height
        for each pixel in result.pixels
            expect R._mir_is_finite(pixel) to be yes
        end
    end
    set zero_turn to R._mir_rotate_free(source, 360, yes, nothing)
    expect zero_turn.width to be 2
    expect zero_turn.height to be 2
    expect zero_turn.pixels to be [1, 2, 3, 4]
    set bad_angle to no
    try
        R._mir_rotate_free(source, 1.0 / 0.0, yes, nothing)
    catch error of Runtime
        set bad_angle to yes
    end
    expect bad_angle to be yes
end
