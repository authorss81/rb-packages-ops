// Slice 3 hardening, round 5: additional edge and failure coverage for every
// public entry point. These cases focus on the data-alias row builder,
// fractional one-pixel channel images, corner crops with channel rows, and
// signed-zero/full-revolution rotation validation.

test "slice3 round5: resize_nearest accepts data-alias channel rows and extreme samples"
    import media_image_resize to R
    set source to {
        width: 2,
        height: 2,
        data: [
            [[0, 0, 0, 0], [0 - 1e300, 1e300, 0.5, 0 - 0.5]],
            [[1, 2, 3, 4], [5, 6, 7, 8]]
        ]
    }
    set result to R.resize_nearest(source, 4, 2)
    expect result.width to be 4
    expect result.height to be 2
    expect length(result.pixels) to be 8
    expect result.pixels[0] to be [0, 0, 0, 0]
    expect result.pixels[1] to be [0, 0, 0, 0]
    expect result.pixels[2] to be [0 - 1e300, 1e300, 0.5, 0 - 0.5]
    expect result.pixels[3] to be [0 - 1e300, 1e300, 0.5, 0 - 0.5]
    expect result.pixels[4] to be [1, 2, 3, 4]
    expect result.pixels[5] to be [1, 2, 3, 4]
    expect result.pixels[6] to be [5, 6, 7, 8]
    expect result.pixels[7] to be [5, 6, 7, 8]
    expect source.data[0][1] to be [0 - 1e300, 1e300, 0.5, 0 - 0.5]
    set caught to no
    try
        R.resize_nearest({width: 2, height: 2, data: [[[1, 2], [3, 4]], [[5, 6], 7]]}, 1, 1)
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "slice3 round5: resize_bilinear keeps fractional single-pixel channels exact"
    import media_image_resize to R
    set single to {width: 1, height: 1, pixels: [[0.25, 0 - 0.5, 1.5, 2]]}
    set upscaled to R.resize_bilinear(single, 3, 2)
    expect upscaled.width to be 3
    expect upscaled.height to be 2
    for each pixel in upscaled.pixels
        expect pixel to be [0.25, 0 - 0.5, 1.5, 2]
    end
    set row_source to [[[0, 0], [2, 4]], [[4, 8], [6, 12]]]
    set flat to {width: 2, height: 2, pixels: [[0, 0], [2, 4], [4, 8], [6, 12]]}
    set from_rows to R.resize_bilinear(row_source, 1, 1)
    set from_flat to R.resize_bilinear(flat, 1, 1)
    expect from_rows.pixels to be [[3, 6]]
    expect from_flat.pixels to be from_rows.pixels
    set caught to no
    try
        R.resize_bilinear({width: 2, height: 2, data: [[[1, 2], [3, 4]], [[], [5, 6]]]}, 1, 1)
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "slice3 round5: crop_image returns the bottom-right channel pixel from rows"
    import media_image_resize to R
    set source to {
        width: 2,
        height: 2,
        pixels: [
            [[1, 2, 3, 4], [5, 6, 7, 8]],
            [[9, 10, 11, 12], [13, 14, 15, 16]]
        ]
    }
    set corner to R.crop_image(source, 1, 1, 1000000, 1000000)
    expect corner.width to be 1
    expect corner.height to be 1
    expect corner.pixels to be [[13, 14, 15, 16]]
    expect source.pixels[1][1] to be [13, 14, 15, 16]
    set caught to no
    try
        R.crop_image({width: 2, height: 1, data: [[[1, 2], [3, [4]]]]}, 0, 0, 1, 1)
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "slice3 round5: rotate_image canonicalizes signed-zero and full revolutions"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12], [13, 14, 15], [16, 17, 18]]}
    set base to R.rotate_image(source, 0)
    for each angle in [0 - 0.0, 360.0, 0 - 360.0, 1080.0, 0 - 1080.0]
        set result to R.rotate_image(source, angle)
        expect result.width to be base.width
        expect result.height to be base.height
        expect result.pixels to be base.pixels
    end
    expect source.pixels[0] to be [1, 2, 3]
    set caught to no
    try
        R.rotate_image(source, 0 - 0.0, yes, [[1, 2, 3]])
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end
