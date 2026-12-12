test "slice3 stress: rectangle identity holds for nearest and bilinear"
    import media_image_resize to R
    set height to 1
    while height <= 6
        set width to 1
        while width <= 7
            set pixels to []
            set y to 0
            while y < height
                set x to 0
                while x < width
                    set value to (x * 7 + y * 11) % 23
                    if (x + y) % 3 is 0 then
                        set value to value + 0.25
                    end
                    set pixels to push(pixels, value)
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
            set width to width + 1
        end
        set height to height + 1
    end
end

test "slice3 stress: every crop rectangle keeps exact position and contents"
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
            set crop_width to 1
            while x + crop_width <= width
                set crop_height to 1
                while y + crop_height <= height
                    set result to R.crop_image(source, x, y, crop_width, crop_height)
                    expect result.width to be crop_width
                    expect result.height to be crop_height
                    expect length(result.pixels) to be crop_width * crop_height
                    expect result.pixels[0] to be y * width + x
                    expect result.pixels[length(result.pixels) - 1] to be (y + crop_height - 1) * width + x + crop_width - 1
                    set crop_height to crop_height + 1
                end
                set crop_width to crop_width + 1
            end
            set x to x + 1
        end
        set y to y + 1
    end
end

test "slice3 stress: deterministic resampling sweep stays in range and shape"
    import media_image_resize to R
    set source_width to 9
    set source_height to 7
    set pixels to []
    set y to 0
    while y < source_height
        set x to 0
        while x < source_width
            set pixels to push(pixels, (x * 13 + y * 29) % 256)
            set x to x + 1
        end
        set y to y + 1
    end
    set source to {width: source_width, height: source_height, pixels: pixels}
    set seed to 12345
    set iteration to 0
    while iteration < 80
        set seed to (seed * 48271) % 2147483647
        set target_width to seed % 24 + 1
        set seed to (seed * 48271) % 2147483647
        set target_height to seed % 24 + 1
        set result to nothing
        if iteration % 2 is 0 then
            set result to R.resize_nearest(source, target_width, target_height)
        else
            set result to R.resize_bilinear(source, target_width, target_height)
        end
        expect result.width to be target_width
        expect result.height to be target_height
        expect length(result.pixels) to be target_width * target_height
        set index to 0
        while index < length(result.pixels)
            expect result.pixels[index] >= 0 to be yes
            expect result.pixels[index] <= 255 to be yes
            expect result.pixels[index] is math.floor(result.pixels[index]) to be yes
            set index to index + 1
        end
        set iteration to iteration + 1
    end
end

test "slice3 stress: four quarter turns restore every small rectangle"
    import media_image_resize to R
    set height to 1
    while height <= 6
        set width to 1
        while width <= 6
            set pixels to []
            set index to 0
            while index < width * height
                set pixels to push(pixels, (index * 17 + width * 3 + height * 5) % 251)
                set index to index + 1
            end
            set source to {width: width, height: height, pixels: pixels}
            set current to R.rotate_image(source, 90)
            set current to R.rotate_image(current, 90)
            set current to R.rotate_image(current, 90)
            set current to R.rotate_image(current, 90)
            expect current.width to be width
            expect current.height to be height
            expect current.pixels to be pixels
            set width to width + 1
        end
        set height to height + 1
    end
end

test "slice3 stress: arbitrary rotations keep constants inside the canvas"
    import media_image_resize to R
    set angles to [15, 30, 45, 60, 75, 105, 135, 225, 315]
    set pixels to []
    set index to 0
    while index < 10 * 7
        set pixels to push(pixels, 41)
        set index to index + 1
    end
    set source to {width: 10, height: 7, pixels: pixels}
    for each angle in angles
        set result to R.rotate_image(source, angle)
        expect result.width > 0 to be yes
        expect result.height > 0 to be yes
        expect length(result.pixels) to be result.width * result.height
        set inside to 0
        set index to 0
        while index < length(result.pixels)
            if result.pixels[index] is 41 then
                set inside to inside + 1
            else
                expect result.pixels[index] to be 0
            end
            set index to index + 1
        end
        expect inside > 0 to be yes
    end
end

test "slice3 stress: extreme finite constants stay finite through every operation"
    import media_image_resize to R
    set max to 1e300
    set pixels to []
    set index to 0
    while index < 12 * 9
        set pixels to push(pixels, max)
        set index to index + 1
    end
    set source to {width: 12, height: 9, pixels: pixels}
    set results to [
        R.resize_nearest(source, 18, 12),
        R.resize_bilinear(source, 18, 12),
        R.crop_image(source, 2, 1, 7, 6),
        R.rotate_image(source, 90),
        R.rotate_image(source, 37)
    ]
    for each result in results
        expect length(result.pixels) to be result.width * result.height
        set index to 0
        while index < length(result.pixels)
            set value to result.pixels[index]
            expect math.abs(value) <= max to be yes
            expect value >= 0 to be yes
            set index to index + 1
        end
    end
end

test "slice3 stress: RGBA pipelines preserve channel shape and bounds"
    import media_image_resize to R
    set pixels to []
    set y to 0
    while y < 20
        set x to 0
        while x < 24
            set pixels to push(pixels, [x % 256, y % 256, (x + y) % 256, 255])
            set x to x + 1
        end
        set y to y + 1
    end
    set source to {width: 24, height: 20, pixels: pixels}
    set cropped to R.crop_image(source, 3, 2, 18, 15)
    set resized to R.resize_bilinear(cropped, 36, 30)
    set turned to R.rotate_image(resized, 90)
    set turned_back to R.rotate_image(turned, 0 - 90)
    expect turned_back.width to be 36
    expect turned_back.height to be 30
    expect turned_back.pixels to be resized.pixels
    set index to 0
    while index < length(turned.pixels)
        expect length(turned.pixels[index]) to be 4
        expect turned.pixels[index][3] to be 255
        set index to index + 1
    end
end

test "slice3 stress: mixed row scales preserve multi-row monotonic ramps"
    import media_image_resize to R
    set pixels to []
    set y to 0
    while y < 8
        set x to 0
        while x < 40
            set pixels to push(pixels, x * 2 + y)
            set x to x + 1
        end
        set y to y + 1
    end
    set source to {width: 40, height: 8, pixels: pixels}
    set targets to [[8, 2], [20, 4], [80, 16], [120, 3]]
    for each target in targets
        set result to R.resize_bilinear(source, target[0], target[1])
        expect result.width to be target[0]
        expect result.height to be target[1]
        set y to 0
        while y < result.height
            set previous to 0 - 1
            set x to 0
            while x < result.width
                set value to result.pixels[y * result.width + x]
                expect value >= previous to be yes
                expect value >= 0 to be yes
                expect value <= 79 + 7 to be yes
                set previous to value
                set x to x + 1
            end
            set y to y + 1
        end
    end
end
