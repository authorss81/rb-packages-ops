test "resize_nearest upscales a grayscale image"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [10, 20, 30, 40]}
    set result to R.resize_nearest(image, 4, 4)
    expect result.width to be 4
    expect result.height to be 4
    expect result.pixels to be [10, 10, 20, 20, 10, 10, 20, 20, 30, 30, 40, 40, 30, 30, 40, 40]
end
test "resize_nearest downsamples a grayscale image"
    import media_image_resize to R
    set image to {width: 4, height: 4, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]}
    set result to R.resize_nearest(image, 2, 2)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [5, 7, 13, 15]
end
test "resize_nearest keeps channel pixels intact"
    import media_image_resize to R
    set image to {width: 2, height: 1, pixels: [[1, 2, 3], [4, 5, 6]]}
    set result to R.resize_nearest(image, 4, 1)
    expect result.pixels to be [[1, 2, 3], [1, 2, 3], [4, 5, 6], [4, 5, 6]]
end
test "resize_nearest returns an unchanged copy at the same size"
    import media_image_resize to R
    set image to {width: 2, height: 3, pixels: [1, 2, 3, 4, 5, 6]}
    set result to R.resize_nearest(image, 2, 3)
    expect result.width to be 2
    expect result.height to be 3
    expect result.pixels to be [1, 2, 3, 4, 5, 6]
end
test "resize_nearest accepts an image given as rows"
    import media_image_resize to R
    set rows to [[0, 1], [2, 3]]
    set result to R.resize_nearest(rows, 2, 2)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [0, 1, 2, 3]
end
test "resize_nearest accepts row data inside an image record"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [[0, 1], [2, 3]]}
    set result to R.resize_nearest(image, 2, 2)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [0, 1, 2, 3]
end
test "resize_bilinear keeps a constant image constant"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [100, 100, 100, 100]}
    set result to R.resize_bilinear(image, 5, 3)
    set index to 0
    while index < length(result.pixels)
        expect result.pixels[index] to be 100
        set index to index + 1
    end
end
test "resize_bilinear interpolates a horizontal ramp"
    import media_image_resize to R
    set image to {width: 2, height: 1, pixels: [0, 100]}
    set result to R.resize_bilinear(image, 3, 1)
    expect result.width to be 3
    expect result.height to be 1
    expect result.pixels to be [0, 50, 100]
end
test "resize_bilinear averages a two by two image to one pixel"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [0, 100, 200, 100]}
    set result to R.resize_bilinear(image, 1, 1)
    expect result.width to be 1
    expect result.height to be 1
    expect result.pixels to be [100]
end
test "resize_bilinear interpolates RGB channel lists"
    import media_image_resize to R
    set image to {width: 2, height: 1, pixels: [[0, 0, 0], [100, 200, 40]]}
    set result to R.resize_bilinear(image, 3, 1)
    expect result.pixels[0] to be [0, 0, 0]
    expect result.pixels[1] to be [50, 100, 20]
    expect result.pixels[2] to be [100, 200, 40]
end
test "resize_bilinear preserves fractional values"
    import media_image_resize to R
    set image to {width: 2, height: 1, pixels: [0, 0.5]}
    set result to R.resize_bilinear(image, 3, 1)
    expect result.pixels[0] to be 0
    expect math.abs(result.pixels[1] - 0.25) < 0.000000001 to be yes
    expect math.abs(result.pixels[2] - 0.5) < 0.000000001 to be yes
end
test "resize_bilinear handles a single row"
    import media_image_resize to R
    set image to {width: 1, height: 3, pixels: [0, 50, 100]}
    set result to R.resize_bilinear(image, 1, 2)
    expect result.pixels[0] to be 13
    expect result.pixels[1] to be 88
end
test "resize_bilinear returns an unchanged copy at the same size"
    import media_image_resize to R
    set image to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set result to R.resize_bilinear(image, 3, 2)
    expect result.pixels to be [0, 1, 2, 3, 4, 5]
end
test "resize functions reject invalid target dimensions"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set caught to no
    try
        R.resize_nearest(image, 0, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_bilinear(image, 2, -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_bilinear(image, 2.5, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_nearest(image, "4", 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "resize functions reject malformed images"
    import media_image_resize to R
    set caught to no
    try
        R.resize_nearest({width: 2, height: 2, pixels: [1, 2, 3]}, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_bilinear({width: 2, height: 2}, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_bilinear({width: 2, height: 2, pixels: [1, [2, 3], 4, 5]}, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_bilinear({width: 2, height: 2, pixels: [[1, 2], [3, 4], [5, 6], 7]}, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_nearest([], 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_nearest([[1, 2], [3]], 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.resize_nearest("not an image", 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "crop_image extracts an interior rectangle"
    import media_image_resize to R
    set image to {width: 4, height: 4, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]}
    set result to R.crop_image(image, 1, 1, 2, 2)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [5, 6, 9, 10]
end
test "crop_image clips a rectangle that reaches past the edge"
    import media_image_resize to R
    set image to {width: 4, height: 4, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]}
    set result to R.crop_image(image, 2, 2, 4, 4)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [10, 11, 14, 15]
end
test "crop_image can return the whole image"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]}
    set result to R.crop_image(image, 0, 0, 2, 2)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]
end
test "crop_image rejects invalid rectangles"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set caught to no
    try
        R.crop_image(image, -1, 0, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.crop_image(image, 0, -1, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.crop_image(image, 0, 0, 0, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.crop_image(image, 0, 0, 1, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.crop_image(image, 0.5, 0, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.crop_image(image, 2, 0, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.crop_image(image, 0, 2, 1, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rotate_image turns a rectangle ninety degrees clockwise"
    import media_image_resize to R
    set image to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set result to R.rotate_image(image, 90)
    expect result.width to be 2
    expect result.height to be 3
    expect result.pixels to be [3, 0, 4, 1, 5, 2]
end
test "rotate_image turns a rectangle one hundred eighty degrees"
    import media_image_resize to R
    set image to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set result to R.rotate_image(image, 180)
    expect result.width to be 3
    expect result.height to be 2
    expect result.pixels to be [5, 4, 3, 2, 1, 0]
end
test "rotate_image turns a rectangle two hundred seventy degrees"
    import media_image_resize to R
    set image to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set result to R.rotate_image(image, 270)
    expect result.width to be 2
    expect result.height to be 3
    expect result.pixels to be [2, 5, 1, 4, 0, 3]
end
test "rotate_image treats negative angles as clockwise turns"
    import media_image_resize to R
    set image to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set result to R.rotate_image(image, -90)
    expect result.pixels to be [2, 5, 1, 4, 0, 3]
end
test "rotate_image returns a copy for zero and full turns"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [[1, 2], [3, 4], [5, 6], [7, 8]]}
    set zero to R.rotate_image(image, 0)
    set full to R.rotate_image(image, 360)
    expect zero.width to be 2
    expect zero.height to be 2
    expect zero.pixels to be [[1, 2], [3, 4], [5, 6], [7, 8]]
    expect full.pixels to be [[1, 2], [3, 4], [5, 6], [7, 8]]
end
test "rotate_image expands an arbitrary rotation to fit the image"
    import media_image_resize to R
    set image to {width: 3, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8]}
    set result to R.rotate_image(image, 45)
    expect result.width to be 5
    expect result.height to be 5
    expect result.pixels[12] to be 4
end
test "rotate_image can keep the original canvas size"
    import media_image_resize to R
    set image to {width: 3, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8]}
    set result to R.rotate_image(image, 45, no)
    expect result.width to be 3
    expect result.height to be 3
    expect result.pixels[4] to be 4
end
test "rotate_image uses a custom background for exposed corners"
    import media_image_resize to R
    set image to {width: 3, height: 3, pixels: [[1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3]]}
    set result to R.rotate_image(image, 45, yes, [9, 8, 7])
    expect result.pixels[0] to be [9, 8, 7]
    expect result.pixels[12] to be [1, 2, 3]
end
test "rotate_image rejects malformed arguments"
    import media_image_resize to R
    set image to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set caught to no
    try
        R.rotate_image(image, "90")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.rotate_image(image, 90, "yes")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.rotate_image({width: 2, height: 2, pixels: [[1, 2], [3, 4], [5, 6], [7, 8]]}, 45, yes, [1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        R.rotate_image({width: 2, height: 2, pixels: [1, 2, 3]}, 90)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
