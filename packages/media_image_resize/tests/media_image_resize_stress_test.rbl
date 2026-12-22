// Slice 2 stress tests for the media_image_resize package.
//
// These tests keep runtimes bounded while exercising the public API over
// larger images, repeated transforms, many aspect ratios, and multi-channel
// pixels. They assert structural invariants, identity behavior, monotonic
// ramps, and constant preservation.
test "nearest identity holds for every square size up to twelve"
    import media_image_resize to R
    set size to 1
    while size <= 12
        set pixels to []
        set index to 0
        while index < size * size
            set pixels to push(pixels, index * 3 % 11)
            set index to index + 1
        end
        set source to {width: size, height: size, pixels: pixels}
        set result to R.resize_nearest(source, size, size)
        expect result.width to be size
        expect result.height to be size
        expect result.pixels to be pixels
        set size to size + 1
    end
end
test "bilinear identity holds for every square size up to ten"
    import media_image_resize to R
    set size to 1
    while size <= 10
        set pixels to []
        set index to 0
        while index < size * size
            set pixels to push(pixels, index * 0.5 - 4)
            set index to index + 1
        end
        set source to {width: size, height: size, pixels: pixels}
        set result to R.resize_bilinear(source, size, size)
        expect result.width to be size
        expect result.height to be size
        expect result.pixels to be pixels
        set size to size + 1
    end
end
test "bilinear constants survive many upscale and downscale ratios"
    import media_image_resize to R
    set gray_pixels to []
    set index to 0
    while index < 12
        set gray_pixels to push(gray_pixels, 17)
        set index to index + 1
    end
    set gray to {width: 4, height: 3, pixels: gray_pixels}
    set rgb_pixels to []
    set index to 0
    while index < 12
        set rgb_pixels to push(rgb_pixels, [9, 8, 7])
        set index to index + 1
    end
    set rgb to {width: 4, height: 3, pixels: rgb_pixels}
    set targets to [[1, 1], [2, 5], [7, 3], [9, 8], [16, 12]]
    for each target in targets
        set gray_result to R.resize_bilinear(gray, target[0], target[1])
        expect length(gray_result.pixels) to be target[0] * target[1]
        set index to 0
        while index < length(gray_result.pixels)
            expect gray_result.pixels[index] to be 17
            set index to index + 1
        end
        set rgb_result to R.resize_bilinear(rgb, target[0], target[1])
        expect length(rgb_result.pixels) to be target[0] * target[1]
        set index to 0
        while index < length(rgb_result.pixels)
            expect rgb_result.pixels[index] to be [9, 8, 7]
            set index to index + 1
        end
    end
end
test "resizing preserves channel shapes across many aspect ratios"
    import media_image_resize to R
    set source to {width: 2, height: 3, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12], [13, 14, 15], [16, 17, 18]]}
    set targets to [[1, 1], [3, 2], [5, 7], [8, 4]]
    for each target in targets
        set nearest to R.resize_nearest(source, target[0], target[1])
        set bilinear to R.resize_bilinear(source, target[0], target[1])
        expect nearest.width to be target[0]
        expect nearest.height to be target[1]
        expect length(nearest.pixels) to be target[0] * target[1]
        expect length(bilinear.pixels) to be target[0] * target[1]
        set index to 0
        while index < length(nearest.pixels)
            expect length(nearest.pixels[index]) to be 3
            set index to index + 1
        end
        set index to 0
        while index < length(bilinear.pixels)
            expect length(bilinear.pixels[index]) to be 3
            set index to index + 1
        end
    end
end
test "nearest and bilinear keep a long ramp monotonic and bounded"
    import media_image_resize to R
    set source_pixels to []
    set index to 0
    while index < 100
        set source_pixels to push(source_pixels, index)
        set index to index + 1
    end
    set source to {width: 100, height: 1, pixels: source_pixels}
    set down_nearest to R.resize_nearest(source, 10, 1)
    set down_bilinear to R.resize_bilinear(source, 10, 1)
    set up_nearest to R.resize_nearest(source, 250, 1)
    set up_bilinear to R.resize_bilinear(source, 250, 1)
    for each result in [down_nearest, down_bilinear, up_nearest, up_bilinear]
        set previous to 0 - 1
        set index to 0
        while index < length(result.pixels)
            expect result.pixels[index] >= previous to be yes
            expect result.pixels[index] >= 0 to be yes
            expect result.pixels[index] <= 99 to be yes
            set previous to result.pixels[index]
            set index to index + 1
        end
    end
    expect up_nearest.pixels[0] to be 0
    expect up_nearest.pixels[length(up_nearest.pixels) - 1] to be 99
    expect up_bilinear.pixels[0] to be 0
    expect up_bilinear.pixels[length(up_bilinear.pixels) - 1] to be 99
end
test "crop_image selects every single pixel position"
    import media_image_resize to R
    set width to 6
    set height to 5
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
            set result to R.crop_image(source, x, y, 1, 1)
            expect result.width to be 1
            expect result.height to be 1
            expect result.pixels to be [y * width + x]
            set x to x + 1
        end
        set y to y + 1
    end
end
test "four quarter turns restore landscape and portrait images"
    import media_image_resize to R
    set landscape_pixels to []
    set index to 0
    while index < 15
        set landscape_pixels to push(landscape_pixels, index)
        set index to index + 1
    end
    set portrait_pixels to []
    set index to 0
    while index < 15
        set portrait_pixels to push(portrait_pixels, index * 2)
        set index to index + 1
    end
    set images to [
        {width: 5, height: 3, pixels: landscape_pixels},
        {width: 3, height: 5, pixels: portrait_pixels}
    ]
    for each source in images
        set current to R.rotate_image(source, 90)
        set current to R.rotate_image(current, 90)
        set current to R.rotate_image(current, 90)
        set current to R.rotate_image(current, 90)
        expect current.width to be source.width
        expect current.height to be source.height
        expect current.pixels to be source.pixels
    end
end
test "arbitrary rotation keeps a large constant image inside the canvas"
    import media_image_resize to R
    set pixels to []
    set index to 0
    while index < 16 * 12
        set pixels to push(pixels, 33)
        set index to index + 1
    end
    set source to {width: 16, height: 12, pixels: pixels}
    set result to R.rotate_image(source, 30)
    expect result.width > 0 to be yes
    expect result.height > 0 to be yes
    expect length(result.pixels) to be result.width * result.height
    set inside to 0
    set index to 0
    while index < length(result.pixels)
        if result.pixels[index] is 33 then
            set inside to inside + 1
        else
            expect result.pixels[index] to be 0
        end
        set index to index + 1
    end
    expect inside > 0 to be yes
end
test "crop resize and rotate pipeline stays consistent"
    import media_image_resize to R
    set pixels to []
    set y to 0
    while y < 30
        set x to 0
        while x < 40
            set pixels to push(pixels, (x * 3 + y * 5) % 256)
            set x to x + 1
        end
        set y to y + 1
    end
    set source to {width: 40, height: 30, pixels: pixels}
    set cropped to R.crop_image(source, 10, 5, 16, 12)
    expect cropped.width to be 16
    expect cropped.height to be 12
    set resized to R.resize_bilinear(cropped, 32, 24)
    expect resized.width to be 32
    expect resized.height to be 24
    expect length(resized.pixels) to be 32 * 24
    set index to 0
    while index < length(resized.pixels)
        expect resized.pixels[index] >= 0 to be yes
        expect resized.pixels[index] <= 255 to be yes
        set index to index + 1
    end
    set turned to R.rotate_image(resized, 90)
    expect turned.width to be 24
    expect turned.height to be 32
    set restored to R.rotate_image(turned, -90)
    expect restored.width to be 32
    expect restored.height to be 24
    expect restored.pixels to be resized.pixels
end
test "large grayscale downscale and upscale stay in range"
    import media_image_resize to R
    set pixels to []
    set y to 0
    while y < 64
        set x to 0
        while x < 64
            set pixels to push(pixels, (x * 3 + y * 5) % 256)
            set x to x + 1
        end
        set y to y + 1
    end
    set source to {width: 64, height: 64, pixels: pixels}
    set small to R.resize_bilinear(source, 16, 16)
    expect small.width to be 16
    expect small.height to be 16
    expect length(small.pixels) to be 256
    set large to R.resize_bilinear(small, 80, 60)
    expect large.width to be 80
    expect large.height to be 60
    expect length(large.pixels) to be 4800
    set index to 0
    while index < length(large.pixels)
        expect large.pixels[index] is math.floor(large.pixels[index]) to be yes
        expect large.pixels[index] >= 0 to be yes
        expect large.pixels[index] <= 255 to be yes
        set index to index + 1
    end
end
test "multi-channel stress preserves RGBA pixel shape"
    import media_image_resize to R
    set pixels to []
    set index to 0
    while index < 24 * 18
        set pixels to push(pixels, [1, 2, 3, 4])
        set index to index + 1
    end
    set source to {width: 24, height: 18, pixels: pixels}
    set result to R.rotate_image(source, 37)
    expect length(result.pixels) to be result.width * result.height
    set inside to 0
    set index to 0
    while index < length(result.pixels)
        expect length(result.pixels[index]) to be 4
        if result.pixels[index] is [1, 2, 3, 4] then
            set inside to inside + 1
        else
            expect result.pixels[index] to be [0, 0, 0, 0]
        end
        set index to index + 1
    end
    expect inside > 0 to be yes
end
