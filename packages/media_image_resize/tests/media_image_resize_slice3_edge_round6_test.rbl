// Slice 3 hardening, round 6: channel-expanded sample budgets and
// floating-point seam handling for every public entry point.
//
// A pixel cap alone still allows multi-channel images to materialize
// hundreds of millions of samples, so the public operations reject any
// source or destination whose pixel count times channel count exceeds the
// documented sample budget. Tiny rotation angles exposed a second seam:
// the expanded bounding box used ceil without tolerance and boundary
// samples were rejected before clamping, turning whole border rows into
// background. These tests pin down both fixes without touching the
// documented quarter-turn, clipping, or enlargement behavior.

test "slice3 round6: resize_nearest enforces the channel-expanded sample budget"
    import media_image_resize to R
    set channels to []
    set index to 0
    while index < 256
        set channels to push(channels, index)
        set index to index + 1
    end
    set source to {width: 1, height: 1, pixels: [channels]}
    set small to R.resize_nearest(source, 4, 4)
    expect small.width to be 4
    expect small.height to be 4
    expect length(small.pixels) to be 16
    expect length(small.pixels[0]) to be 256
    expect small.pixels[15][255] to be 255
    set message to ""
    try
        R.resize_nearest(source, 260, 260)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "samples") to be yes
end

test "slice3 round6: resize_bilinear enforces the channel-expanded sample budget"
    import media_image_resize to R
    set channels to []
    set index to 0
    while index < 256
        set channels to push(channels, index + 0.5)
        set index to index + 1
    end
    set source to {width: 1, height: 1, pixels: [channels]}
    set small to R.resize_bilinear(source, 2, 2)
    expect small.width to be 2
    expect small.height to be 2
    expect length(small.pixels) to be 4
    expect small.pixels[0] to be channels
    expect small.pixels[3] to be channels
    set message to ""
    try
        R.resize_bilinear(source, 260, 260)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "samples") to be yes
end

test "slice3 round6: crop_image rejects source images above the sample budget"
    import media_image_resize to R
    set channels to []
    set index to 0
    while index < 256
        set channels to push(channels, index)
        set index to index + 1
    end
    set pixels to []
    set index to 0
    while index < 62501
        set pixels to push(pixels, channels)
        set index to index + 1
    end
    set oversized to {width: 62501, height: 1, pixels: pixels}
    set message to ""
    try
        R.crop_image(oversized, 0, 0, 1, 1)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "samples") to be yes
    set single to R.crop_image({width: 1, height: 1, pixels: [channels]}, 0, 0, 1, 1)
    expect single.width to be 1
    expect single.height to be 1
    expect length(single.pixels[0]) to be 256
end

test "slice3 round6: crop_image canonicalizes row images with whole floats and rejects edge origins"
    import media_image_resize to R
    set rows to [[[0, 1], [2, 3], [4, 5]], [[6, 7], [8, 9], [10, 11]]]
    set cropped to R.crop_image(rows, 1.0, 0.0, 2.0, 2.0)
    expect cropped.width to be 2
    expect cropped.height to be 2
    expect cropped.pixels to be [[2, 3], [4, 5], [8, 9], [10, 11]]
    set message to ""
    try
        R.crop_image(rows, 3.0, 1.0, 1.0, 1.0)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "outside") to be yes
end

test "slice3 round6: rotate_image snaps expanded bounds and boundary samples for tiny angles"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [1, 2, 3, 4, 5, 6]}
    for each angle in [1e-12, 0 - 1e-12, 1e-7, 359.999999999999]
        set result to R.rotate_image(source, angle, yes, 0)
        expect result.width to be 3
        expect result.height to be 2
        expect result.pixels to be [1, 2, 3, 4, 5, 6]
    end
    set clipped to R.rotate_image({width: 3, height: 3, pixels: [7, 7, 7, 7, 7, 7, 7, 7, 7]}, 45, no, 9)
    expect clipped.pixels[0] to be 9
    expect clipped.pixels[4] to be 7
end

test "slice3 round6: rotate_image rejects expanded outputs above the sample budget"
    import media_image_resize to R
    set channels to []
    set index to 0
    while index < 256
        set channels to push(channels, index)
        set index to index + 1
    end
    set pixels to []
    set index to 0
    while index < 354
        set pixels to push(pixels, channels)
        set index to index + 1
    end
    set source to {width: 354, height: 1, pixels: pixels}
    set message to ""
    try
        R.rotate_image(source, 45, yes)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "samples") to be yes
    set turned to R.rotate_image(source, 90)
    expect turned.width to be 1
    expect turned.height to be 354
    expect length(turned.pixels[0]) to be 256
    expect turned.pixels[0] to be channels
end

test "slice3 round6: wide channel pixel lists stay independent across outputs"
    import media_image_resize to R
    set channels to []
    set index to 0
    while index < 256
        set channels to push(channels, index + 0.5)
        set index to index + 1
    end
    set source to {width: 1, height: 1, pixels: [channels]}
    set resized to R.resize_bilinear(source, 2, 2)
    set turned to R.rotate_image(source, 90)
    set source_pixel to source.pixels[0]
    set first_pixel to resized.pixels[0]
    set last_pixel to resized.pixels[3]
    set turned_pixel to turned.pixels[0]
    append("source_pixel", 99)
    append("first_pixel", 99)
    append("last_pixel", 99)
    append("turned_pixel", 99)
    expect length(source.pixels[0]) to be 256
    expect length(resized.pixels[0]) to be 256
    expect length(resized.pixels[3]) to be 256
    expect length(turned.pixels[0]) to be 256
    expect resized.pixels[0][0] to be 0.5
    expect resized.pixels[3][255] to be 255.5
    expect turned.pixels[0][0] to be 0.5
end
