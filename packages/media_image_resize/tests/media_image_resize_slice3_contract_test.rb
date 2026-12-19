// Slice 3 contract coverage for media_image_resize.
//
// These tests complement the existing edge-case, spec, stress, and adversarial
// suites. They pin down argument-coercion and shape contracts that callers rely
// on: whole-number float dimensions, exact right-angle rotations that ignore
// expansion, extreme finite angles, maximum channel counts, one-row and
// one-column images, row-list immutability, and normalized rotation
// backgrounds. Every assertion uses only the public API plus the documented
// package prefix on errors; internal-helper coverage lives in the dedicated
// internal-helpers suite.

test "slice3 contract: whole-number float dimensions and offsets match integer calls"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [[0, 10, 20], [30, 40, 50]]}
    set nearest_float to R.resize_nearest(source, 5.0, 4.0)
    set nearest_int to R.resize_nearest(source, 5, 4)
    expect nearest_float.pixels to be nearest_int.pixels
    expect nearest_float.width to be 5
    expect nearest_float.height to be 4
    set bilinear_float to R.resize_bilinear(source, 5.0, 4.0)
    set bilinear_int to R.resize_bilinear(source, 5, 4)
    expect bilinear_float.pixels to be bilinear_int.pixels
    set crop_float to R.crop_image(source, 1.0, 1.0, 2.0, 1.0)
    set crop_int to R.crop_image(source, 1, 1, 2, 1)
    expect crop_float.pixels to be crop_int.pixels
    expect crop_float.width to be 2
    expect crop_float.height to be 1
    set rotate_float to R.rotate_image(source, 90.0)
    set rotate_int to R.rotate_image(source, 90)
    expect rotate_float.pixels to be rotate_int.pixels
end

test "slice3 contract: right-angle rotations ignore the expand flag"
    import media_image_resize to R
    set source to {width: 4, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}
    for each angle in [0, 90, 180, 270, 360, 0 - 90, 0 - 180]
        set expanded to R.rotate_image(source, angle, yes)
        set clipped to R.rotate_image(source, angle, no)
        expect clipped.width to be expanded.width
        expect clipped.height to be expanded.height
        expect clipped.pixels to be expanded.pixels
    end
end

test "slice3 contract: extreme finite angles stay finite and bounded"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    for each angle in [1e300, 0 - 1e300, 1e15, 0 - 1e15, 123456789.5]
        set result to R.rotate_image(source, angle)
        expect result.width > 0 to be yes
        expect result.height > 0 to be yes
        expect result.width <= 1000000 to be yes
        expect result.height <= 1000000 to be yes
        for each pixel in result.pixels
            expect pixel is pixel to be yes
            expect math.abs(pixel) <= 1e300 to be yes
        end
    end
end

test "slice3 contract: 256-channel pixels survive every transform"
    import media_image_resize to R
    set channels to []
    set index to 0
    while index < 256
        set channels to push(channels, index)
        set index to index + 1
    end
    set source to {width: 2, height: 2, pixels: [channels, channels, channels, channels]}
    set results to [
        R.resize_nearest(source, 2, 2),
        R.resize_bilinear(source, 2, 2),
        R.crop_image(source, 1, 1, 1, 1),
        R.rotate_image(source, 90)
    ]
    for each result in results
        expect length(result.pixels) > 0 to be yes
        for each pixel in result.pixels
            expect is_list(pixel) to be yes
            expect length(pixel) to be 256
            expect pixel[0] to be 0
            expect pixel[255] to be 255
        end
    end
end

test "slice3 contract: single-row and single-column images survive every transform"
    import media_image_resize to R
    set row to {width: 4, height: 1, pixels: [0, 1, 2, 3]}
    set column to {width: 1, height: 4, pixels: [0, 1, 2, 3]}
    for each source in [row, column]
        set nearest to R.resize_nearest(source, 3, 2)
        expect length(nearest.pixels) to be 6
        set bilinear to R.resize_bilinear(source, 3, 2)
        expect length(bilinear.pixels) to be 6
        set cropped to R.crop_image(source, 0, 0, 1, 1)
        expect cropped.width to be 1
        expect cropped.height to be 1
        set quarter to R.rotate_image(source, 90)
        expect quarter.width > 0 to be yes
        expect quarter.height > 0 to be yes
        set arbitrary to R.rotate_image(source, 33)
        expect arbitrary.width > 0 to be yes
        expect arbitrary.height > 0 to be yes
    end
end

test "slice3 contract: row-list inputs are never mutated"
    import media_image_resize to R
    set rows to [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]
    set snapshot to [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12]]
    set nearest to R.resize_nearest(rows, 3, 3)
    set bilinear to R.resize_bilinear(rows, 3, 3)
    set cropped to R.crop_image(rows, 1, 1, 2, 2)
    set rotated to R.rotate_image(rows, 37)
    expect nearest.width to be 3
    expect bilinear.width to be 3
    expect cropped.pixels to be [5, 6, 8, 9]
    expect rotated.width > 0 to be yes
    expect rows to be snapshot
end

test "slice3 contract: rotation backgrounds keep scalar and list shapes"
    import media_image_resize to R
    set scalar to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set listed to {width: 2, height: 2, pixels: [[1], [2], [3], [4]]}
    set scalar_result to R.rotate_image(scalar, 45, yes, 0)
    set listed_result to R.rotate_image(listed, 45, yes, [0])
    for each pixel in scalar_result.pixels
        expect is_number(pixel) to be yes
        expect pixel >= 0 to be yes
        expect pixel <= 4 to be yes
    end
    for each pixel in listed_result.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 1
        expect pixel[0] >= 0 to be yes
        expect pixel[0] <= 4 to be yes
    end
end

test "slice3 contract: flat pixel lists win when counts match dimensions"
    import media_image_resize to R
    set flat to {width: 1, height: 2, pixels: [[7], [8]]}
    set result to R.crop_image(flat, 0, 0, 1, 2)
    expect result.pixels to be [[7], [8]]
    for each pixel in result.pixels
        expect is_list(pixel) to be yes
        expect length(pixel) to be 1
    end
end

test "slice3 contract: whole-number float source dimensions match integer sources"
    import media_image_resize to R
    set float_source to {width: 2.0, height: 1.0, pixels: [[1, 2, 3], [4, 5, 6]]}
    set int_source to {width: 2, height: 1, pixels: [[1, 2, 3], [4, 5, 6]]}
    set float_nearest to R.resize_nearest(float_source, 3, 2)
    set int_nearest to R.resize_nearest(int_source, 3, 2)
    expect float_nearest.pixels to be int_nearest.pixels
    expect to_text(float_nearest.width) to be "3"
    expect to_text(float_nearest.height) to be "2"
    set float_bilinear to R.resize_bilinear(float_source, 3, 2)
    set int_bilinear to R.resize_bilinear(int_source, 3, 2)
    expect float_bilinear.pixels to be int_bilinear.pixels
    expect to_text(float_bilinear.width) to be "3"
    expect to_text(float_bilinear.height) to be "2"
    set float_crop to R.crop_image(float_source, 0, 0, 2, 1)
    set int_crop to R.crop_image(int_source, 0, 0, 2, 1)
    expect float_crop.pixels to be int_crop.pixels
    expect to_text(float_crop.width) to be "2"
    expect to_text(float_crop.height) to be "1"
    set float_rotate to R.rotate_image(float_source, 90)
    set int_rotate to R.rotate_image(int_source, 90)
    expect float_rotate.pixels to be int_rotate.pixels
    expect to_text(float_rotate.width) to be "1"
    expect to_text(float_rotate.height) to be "2"
    set float_free to R.rotate_image(float_source, 90.0)
    set int_free to R.rotate_image(int_source, 90)
    expect float_free.pixels to be int_free.pixels
    expect to_text(float_free.width) to be "1"
    expect to_text(float_free.height) to be "2"
    set float_tilt to R.rotate_image(float_source, 45.0)
    set int_tilt to R.rotate_image(int_source, 45)
    expect float_tilt.pixels to be int_tilt.pixels
    expect to_text(float_tilt.width) to be to_text(int_tilt.width)
    expect to_text(float_tilt.height) to be to_text(int_tilt.height)
end
