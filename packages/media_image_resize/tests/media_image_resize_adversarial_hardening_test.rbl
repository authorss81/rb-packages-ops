// Adversarial hardening coverage for media_image_resize.
//
// These tests close review gaps around private exact-rotation validation,
// strict free-rotation boundary/background geometry, pre-allocation resource
// limits, configurable work budgets, and row-list validation before flattening.

test "adversarial hardening: exact rotation helper validates turns strictly"
    import media_image_resize to R
    set source to {width: 2, height: 3, pixels: [1, 2, 3, 4, 5, 6]}
    set bad_turns to [0 - 1, 4, 1.5, "1", yes, no, nothing, [], {}]
    set checks to 0
    set failures to 0
    for each bad in bad_turns
        try
            R._mir_rotate_exact(source, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
            if not text.contains(to_text(error), "turns") then
                set failures to failures + 1
            end
        end
        try
            R._mir_rotate_exact_normalized(source, bad)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be length(bad_turns) * 2
    expect failures to be 0
    set zero to R._mir_rotate_exact(source, 0)
    expect zero.width to be 2
    expect zero.height to be 3
    expect zero.pixels to be [1, 2, 3, 4, 5, 6]
    set one to R._mir_rotate_exact(source, 1)
    expect one.width to be 3
    expect one.height to be 2
    expect one.pixels to be [5, 3, 1, 6, 4, 2]
    set three to R._mir_rotate_exact(source, 3)
    expect three.width to be 3
    expect three.height to be 2
    expect three.pixels to be [2, 4, 6, 1, 3, 5]
end

test "adversarial hardening: free rotation snaps quadrants without canvas growth"
    import media_image_resize to R
    set source to {width: 4, height: 2, pixels: [1, 2, 3, 4, 5, 6, 7, 8]}
    for each angle in [90, 270, 90.0000004, 269.9999996]
        set result to R._mir_rotate_free(source, angle, yes, 7)
        expect result.width to be 2
        expect result.height to be 4
        expect length(result.pixels) to be 8
        for each pixel in result.pixels
            expect R._mir_is_finite(pixel) to be yes
        end
    end
    set tiny to R.rotate_image({width: 3, height: 2, pixels: [1, 2, 3, 4, 5, 6]}, 1e-7, yes, 0)
    expect tiny.width to be 3
    expect tiny.height to be 2
    expect tiny.pixels to be [1, 2, 3, 4, 5, 6]
    set neg_tiny to R.rotate_image({width: 3, height: 2, pixels: [1, 2, 3, 4, 5, 6]}, 0 - 1e-7, yes, 0)
    expect neg_tiny.width to be 3
    expect neg_tiny.height to be 2
    expect neg_tiny.pixels to be [1, 2, 3, 4, 5, 6]
end

test "adversarial hardening: free rotation never clamps out-of-bounds samples"
    import media_image_resize to R
    set uniform to {width: 2, height: 2, pixels: [5, 5, 5, 5]}
    set tilted to R._mir_rotate_free(uniform, 60, yes, 9)
    expect tilted.width to be 3
    expect tilted.height to be 3
    // The top-middle destination center maps to source y = -1.11e-16,
    // which must be background rather than being tolerance-clamped to row 0.
    expect tilted.pixels[1] to be 9
    set diamond to R.rotate_image({width: 3, height: 3, pixels: [5, 5, 5, 5, 5, 5, 5, 5, 5]}, 45, yes, 9)
    expect diamond.width to be 5
    expect diamond.height to be 5
    expect diamond.pixels[0] to be 9
    expect diamond.pixels[4] to be 9
    expect diamond.pixels[20] to be 9
    expect diamond.pixels[24] to be 9
    expect diamond.pixels[12] to be 5
    for each pixel in diamond.pixels
        expect pixel is 5 or pixel is 9 to be yes
    end
end

test "adversarial hardening: default lower limits reject before allocation"
    import media_image_resize to R
    set tiny to {width: 1, height: 1, pixels: [0]}
    set pixel_message to ""
    try
        R.resize_nearest(tiny, 1000, 1001)
    catch error of Runtime
        set pixel_message to to_text(error)
    end
    expect text.contains(pixel_message, "media_image_resize:") to be yes
    expect text.contains(pixel_message, "configured pixel limit") to be yes
    set exact_cap_message to ""
    try
        R.resize_bilinear({width: 1000, height: 1000, pixels: []}, 1, 1)
    catch error of Runtime
        set exact_cap_message to to_text(error)
    end
    expect text.contains(exact_cap_message, "length") to be yes
    set channels to []
    set index to 0
    while index < 256
        set channels to push(channels, index)
        set index to index + 1
    end
    set wide to {width: 1, height: 1, pixels: [channels]}
    set sample_message to ""
    try
        R.resize_bilinear(wide, 128, 128)
    catch error of Runtime
        set sample_message to to_text(error)
    end
    expect text.contains(sample_message, "configured sample limit") to be yes
    set wide_pixels to []
    set index to 0
    while index < 1500
        set wide_pixels to push(wide_pixels, 1)
        set index to index + 1
    end
    set rotate_message to ""
    try
        R.rotate_image({width: 1500, height: 1, pixels: wide_pixels}, 45)
    catch error of Runtime
        set rotate_message to to_text(error)
    end
    expect text.contains(rotate_message, "configured pixel limit") to be yes
end

test "adversarial hardening: configured limits accept exact boundary and reject one over"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set exact to R.resize_nearest(source, 1, 1, {max_pixels: 4, max_samples: 4, max_work: 5})
    expect exact.width to be 1
    expect exact.height to be 1
    expect exact.pixels to be [4]
    set pixel_limits to {max_pixels: 3}
    set sample_limits to {max_samples: 3}
    set work_limits to {max_work: 4}
    set target_pixel_limits to {max_pixels: 5}
    set bad_limits to [0, "x", yes, [], {unknown: 1}, {max_pixels: 0}, {max_pixels: 0 - 1}, {max_pixels: 1.5}, {max_pixels: 4000001}, {max_samples: 16000001}, {max_work: 64000001}, {max_pixels: "4"}]
    set checks to 0
    set failures to 0
    for each limits in [pixel_limits, sample_limits, work_limits]
        try
            R.resize_nearest(source, 1, 1, limits)
        catch error of Runtime
            set checks to checks + 1
            if text.contains(to_text(error), "media_image_resize:") then
                if not text.contains(to_text(error), "configured") then
                    set failures to failures + 1
                end
            else
                set failures to failures + 1
            end
        end
    end
    try
        R.resize_nearest({width: 1, height: 1, pixels: [7]}, 3, 2, target_pixel_limits)
    catch error of Runtime
        set checks to checks + 1
        if not text.contains(to_text(error), "configured pixel limit") then
            set failures to failures + 1
        end
    end
    for each limits in bad_limits
        set caught to no
        try
            R.resize_nearest(source, 1, 1, limits)
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    expect checks to be 4
    expect failures to be 0
    set target_ok to R.resize_nearest({width: 1, height: 1, pixels: [7]}, 3, 2, {max_pixels: 6})
    expect target_ok.width to be 3
    expect target_ok.height to be 2
    set raised to R.resize_nearest(source, 1, 1, {max_pixels: 4000000, max_samples: 16000000, max_work: 64000000})
    expect raised.width to be 1
end

test "adversarial hardening: hard caps and row inputs fail before flattening"
    import media_image_resize to R
    set hard_pixel_message to ""
    try
        R.resize_nearest({width: 4000, height: 1001, pixels: []}, 1, 1)
    catch error of Runtime
        set hard_pixel_message to to_text(error)
    end
    expect text.contains(hard_pixel_message, "at most 4000000 pixels") to be yes
    set four_million_message to ""
    try
        R.crop_image({width: 2000, height: 2000, pixels: []}, 0, 0, 1, 1)
    catch error of Runtime
        set four_million_message to to_text(error)
    end
    expect text.contains(four_million_message, "configured pixel limit") to be yes
    set rows to [[[1, 2, 3], [4, 5, 6]]]
    set row_sample_message to ""
    try
        R.resize_bilinear(rows, 1, 1, {max_samples: 5})
    catch error of Runtime
        set row_sample_message to to_text(error)
    end
    expect text.contains(row_sample_message, "configured sample limit") to be yes
    set wide to []
    set index to 0
    while index <= 256
        set wide to push(wide, index)
        set index to index + 1
    end
    set bad_rows to [
        [[wide, wide]],
        [[1, 2], [3, "x"]],
        [[1, 2], [[3], [4]]],
        [[[1], 2]]
    ]
    set checks to 0
    set failures to 0
    for each bad in bad_rows
        try
            R.resize_nearest(bad, 1, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be length(bad_rows)
    expect failures to be 0
end

test "adversarial hardening: repeated rejected limit calls stay bounded and clean"
    import media_image_resize to R
    set source to {width: 1, height: 1, pixels: [42]}
    set failures to 0
    set iteration to 0
    while iteration < 40
        set caught to no
        try
            if iteration % 2 is 0 then
                R.resize_bilinear(source, 1000, 1001)
            else
                R.rotate_image(source, 45, yes, 9, {max_pixels: 1})
            end
        catch error of Runtime
            if text.contains(to_text(error), "media_image_resize:") then
                set caught to yes
            end
        end
        if caught is not yes then
            set failures to failures + 1
        end
        set iteration to iteration + 1
    end
    expect failures to be 0
    set still_valid to R.resize_nearest(source, 2, 2)
    expect still_valid.width to be 2
    expect still_valid.height to be 2
    expect still_valid.pixels to be [42, 42, 42, 42]
end
