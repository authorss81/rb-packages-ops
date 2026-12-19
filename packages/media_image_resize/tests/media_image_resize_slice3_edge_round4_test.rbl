test "slice3 round4: resize_nearest maps a single-column target across rows"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [0, 10, 20, 30, 40, 50]}
    set result to R.resize_nearest(source, 1, 5)
    expect result.width to be 1
    expect result.height to be 5
    expect result.pixels to be [10, 10, 40, 40, 40]
    set column to R.resize_nearest(source, 5, 1)
    expect column.width to be 5
    expect column.height to be 1
    expect column.pixels to be [30, 30, 40, 50, 50]
    expect source.pixels to be [0, 10, 20, 30, 40, 50]
end

test "slice3 round4: resize_bilinear samples the exact middle and preserves negative fractions"
    import media_image_resize to R
    set fractional to {width: 3, height: 1, pixels: [0, 0.5, 1]}
    set middle to R.resize_bilinear(fractional, 1, 1)
    expect middle.width to be 1
    expect middle.height to be 1
    expect middle.pixels to be [0.5]
    set signed to {width: 2, height: 1, pixels: [[-10, -0.5], [10, 0.5]]}
    set ramp to R.resize_bilinear(signed, 3, 1)
    expect ramp.pixels[0] to be [-10, -0.5]
    expect ramp.pixels[1] to be [0, 0]
    expect ramp.pixels[2] to be [10, 0.5]
end

test "slice3 round4: crop_image clips width and height at the same corner"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set result to R.crop_image(source, 1, 1, 1000000, 1000000)
    expect result.width to be 2
    expect result.height to be 1
    expect result.pixels to be [4, 5]
    set corner to R.crop_image(source, 2, 1, 1000000, 1000000)
    expect corner.width to be 1
    expect corner.height to be 1
    expect corner.pixels to be [5]
end

test "slice3 round4: right-angle rotation ignores an otherwise valid background"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set plain to R.rotate_image(source, 90)
    set padded to R.rotate_image(source, 90, yes, 999)
    expect padded.width to be plain.width
    expect padded.height to be plain.height
    expect padded.pixels to be plain.pixels
    set saw_background to no
    for each pixel in padded.pixels
        if pixel is 999 then
            set saw_background to yes
        end
    end
    expect saw_background to be no
    set rgb to {width: 2, height: 1, pixels: [[1, 2, 3], [4, 5, 6]]}
    set rgb_plain to R.rotate_image(rgb, 270)
    set rgb_padded to R.rotate_image(rgb, 270, no, [9, 8, 7])
    expect rgb_padded.pixels to be rgb_plain.pixels
    expect rgb_padded.width to be rgb_plain.width
    expect rgb_padded.height to be rgb_plain.height
end
