test "slice3 hardening2: resize_nearest uses floor centers for odd non-square downscales"
    import media_image_resize to R
    set source to {width: 3, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8]}
    set result to R.resize_nearest(source, 2, 2)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [0, 2, 6, 8]
    set center to R.resize_nearest(source, 1, 1)
    expect center.pixels to be [4]
    set caught to no
    try
        R.resize_nearest(source, [2], 1)
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "slice3 hardening2: resize_bilinear averages RGBA corners per channel"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[0, 10, 20, 30], [40, 50, 60, 70], [80, 90, 100, 110], [120, 130, 140, 150]]}
    set result to R.resize_bilinear(source, 1, 1)
    expect result.width to be 1
    expect result.height to be 1
    expect result.pixels[0] to be [60, 70, 80, 90]
    set caught to no
    try
        R.resize_bilinear(source, 2, {value: 1})
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "slice3 hardening2: crop_image rejects non-scalar rectangle components"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set bad_rectangles to [
        [[1], 0, 1, 1],
        [0, {y: 1}, 1, 1],
        [0, 0, [1, 2], 1],
        [0, 0, 1, {h: 1}]
    ]
    set failures to 0
    for each rect in bad_rectangles
        set caught to no
        try
            R.crop_image(source, rect[0], rect[1], rect[2], rect[3])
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

test "slice3 hardening2: crop_image reads the data alias as rows"
    import media_image_resize to R
    set source to {width: 3, height: 2, data: [[1, 2, 3], [4, 5, 6]]}
    set result to R.crop_image(source, 1, 0, 2, 2)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [2, 3, 5, 6]
    expect "data" is in keys(result) to be no
end

test "slice3 hardening2: rotate_image exposes a custom background on a fixed canvas"
    import media_image_resize to R
    set source to {width: 3, height: 3, pixels: [[1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3]]}
    set result to R.rotate_image(source, 45, no, [9, 8, 7])
    expect result.width to be 3
    expect result.height to be 3
    expect result.pixels[0] to be [9, 8, 7]
    expect result.pixels[4] to be [1, 2, 3]
    set caught to no
    try
        R.rotate_image(source, [45])
    catch error of Runtime
        if text.contains(to_text(error), "media_image_resize:") then
            set caught to yes
        end
    end
    expect caught to be yes
end
