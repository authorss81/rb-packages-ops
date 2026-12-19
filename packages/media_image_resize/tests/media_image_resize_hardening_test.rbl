// Slice 2 hardening tests for the media_image_resize package.
//
// These tests extend the original suite without changing it. They cover
// single-pixel and single-row geometry, edge clamping, channel preservation,
// immutability, malformed images and arguments, safety caps, and error paths
// for every public function.
test "resize_nearest repeats a single pixel across every target shape"
    import media_image_resize to R
    set source to {width: 1, height: 1, pixels: [[1, 2, 3]]}
    set targets to [[1, 1], [2, 3], [4, 2]]
    for each target in targets
        set result to R.resize_nearest(source, target[0], target[1])
        expect result.width to be target[0]
        expect result.height to be target[1]
        expect length(result.pixels) to be target[0] * target[1]
        set index to 0
        while index < length(result.pixels)
            expect result.pixels[index] to be [1, 2, 3]
            set index to index + 1
        end
    end
end
test "resize_nearest preserves a constant grayscale image"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [42, 42, 42, 42, 42, 42]}
    set result to R.resize_nearest(source, 5, 4)
    expect result.width to be 5
    expect result.height to be 4
    set index to 0
    while index < length(result.pixels)
        expect result.pixels[index] to be 42
        set index to index + 1
    end
end
test "resize_nearest clamps when shrinking a single row"
    import media_image_resize to R
    set source to {width: 4, height: 1, pixels: [10, 20, 30, 40]}
    set one to R.resize_nearest(source, 1, 1)
    expect one.pixels to be [30]
    set two to R.resize_nearest(source, 2, 1)
    expect two.pixels to be [20, 40]
end
test "resize_nearest duplicates columns when widening a single row"
    import media_image_resize to R
    set source to {width: 3, height: 1, pixels: [1, 2, 3]}
    set result to R.resize_nearest(source, 6, 1)
    expect result.pixels to be [1, 1, 2, 2, 3, 3]
end
test "resize_nearest accepts the data alias and returns canonical pixels"
    import media_image_resize to R
    set source to {width: 2, height: 1, data: [[1, 2], [3, 4]]}
    set result to R.resize_nearest(source, 2, 1)
    expect result.pixels to be [[1, 2], [3, 4]]
    expect "data" is in keys(result) to be no
    expect "width" is in keys(result) to be yes
    expect "height" is in keys(result) to be yes
    expect "pixels" is in keys(result) to be yes
end
test "resize_nearest does not modify its input"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[1, 2], [3, 4], [5, 6], [7, 8]]}
    set result to R.resize_nearest(source, 4, 4)
    expect source.pixels to be [[1, 2], [3, 4], [5, 6], [7, 8]]
    expect result.pixels[0] to be [1, 2]
    expect result.pixels[15] to be [7, 8]
end
test "resize_bilinear preserves constants for grayscale and channels"
    import media_image_resize to R
    set gray to {width: 3, height: 2, pixels: [7, 7, 7, 7, 7, 7]}
    set gray_result to R.resize_bilinear(gray, 4, 5)
    set index to 0
    while index < length(gray_result.pixels)
        expect gray_result.pixels[index] to be 7
        set index to index + 1
    end
    set rgb to {width: 2, height: 2, pixels: [[10, 20, 30], [10, 20, 30], [10, 20, 30], [10, 20, 30]]}
    set rgb_result to R.resize_bilinear(rgb, 3, 3)
    set index to 0
    while index < length(rgb_result.pixels)
        expect rgb_result.pixels[index] to be [10, 20, 30]
        set index to index + 1
    end
end
test "resize_bilinear interpolates a three pixel ramp exactly"
    import media_image_resize to R
    set source to {width: 3, height: 1, pixels: [0, 50, 100]}
    set result to R.resize_bilinear(source, 5, 1)
    expect result.pixels to be [0, 20, 50, 80, 100]
end
test "resize_bilinear handles negative whole samples"
    import media_image_resize to R
    set source to {width: 2, height: 1, pixels: [-10, 10]}
    set result to R.resize_bilinear(source, 5, 1)
    expect result.pixels to be [-10, -8, 0, 8, 10]
end
test "resize_bilinear keeps whole inputs whole"
    import media_image_resize to R
    set source to {width: 2, height: 1, pixels: [0, 3]}
    set result to R.resize_bilinear(source, 5, 1)
    set index to 0
    while index < length(result.pixels)
        expect result.pixels[index] is math.floor(result.pixels[index]) to be yes
        set index to index + 1
    end
end
test "resize_bilinear handles a single row and a single column"
    import media_image_resize to R
    set row to {width: 1, height: 3, pixels: [0, 50, 100]}
    set row_result to R.resize_bilinear(row, 2, 2)
    expect row_result.width to be 2
    expect row_result.height to be 2
    expect row_result.pixels to be [13, 13, 88, 88]
    set column to {width: 3, height: 1, pixels: [0, 50, 100]}
    set column_result to R.resize_bilinear(column, 2, 2)
    expect column_result.width to be 2
    expect column_result.height to be 2
    expect column_result.pixels to be [13, 88, 13, 88]
end
test "resize_bilinear clamps edges when averaging down"
    import media_image_resize to R
    set source to {width: 4, height: 4, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]}
    set result to R.resize_bilinear(source, 1, 1)
    expect result.pixels[0] >= 7 to be yes
    expect result.pixels[0] <= 8 to be yes
end
test "resize_bilinear does not modify its input"
    import media_image_resize to R
    set source to {width: 2, height: 1, pixels: [[1, 2], [3, 4]]}
    set result to R.resize_bilinear(source, 4, 2)
    expect source.pixels to be [[1, 2], [3, 4]]
    expect length(result.pixels) to be 8
    expect result.pixels[0] to be [1, 2]
end
test "crop_image returns each corner pixel"
    import media_image_resize to R
    set source to {width: 3, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8]}
    expect R.crop_image(source, 0, 0, 1, 1).pixels to be [0]
    expect R.crop_image(source, 2, 0, 1, 1).pixels to be [2]
    expect R.crop_image(source, 0, 2, 1, 1).pixels to be [6]
    expect R.crop_image(source, 2, 2, 1, 1).pixels to be [8]
end
test "crop_image clips large rectangles at the last pixel"
    import media_image_resize to R
    set source to {width: 4, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}
    set result to R.crop_image(source, 3, 2, 100, 100)
    expect result.width to be 1
    expect result.height to be 1
    expect result.pixels to be [11]
end
test "crop_image preserves channels and accepts rows"
    import media_image_resize to R
    set rows to [[[1, 2, 3], [4, 5, 6]], [[7, 8, 9], [10, 11, 12]]]
    set result to R.crop_image(rows, 1, 0, 1, 2)
    expect result.width to be 1
    expect result.height to be 2
    expect result.pixels to be [[4, 5, 6], [10, 11, 12]]
    expect "data" is in keys(result) to be no
end
test "crop_image does not modify its input"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[1, 2], [3, 4], [5, 6], [7, 8]]}
    set result to R.crop_image(source, 0, 0, 2, 2)
    expect source.pixels to be [[1, 2], [3, 4], [5, 6], [7, 8]]
    expect result.pixels to be [[1, 2], [3, 4], [5, 6], [7, 8]]
end
test "rotate_image treats equivalent angles identically"
    import media_image_resize to R
    set source to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
    set base90 to R.rotate_image(source, 90)
    set base180 to R.rotate_image(source, 180)
    set base270 to R.rotate_image(source, 270)
    set base0 to R.rotate_image(source, 0)
    for each angle in [90, 450, 810, -270, 90.0]
        expect R.rotate_image(source, angle).pixels to be base90.pixels
    end
    for each angle in [180, 540, -180, 900, 180.0]
        expect R.rotate_image(source, angle).pixels to be base180.pixels
    end
    for each angle in [270, -90, 630, -450, 270.0]
        expect R.rotate_image(source, angle).pixels to be base270.pixels
    end
    for each angle in [0, 360, 720, -360, 0.0]
        expect R.rotate_image(source, angle).pixels to be base0.pixels
    end
end
test "rotate_image exact right angles preserve channel pixels"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[1, 2], [3, 4], [5, 6], [7, 8]]}
    set result to R.rotate_image(source, 90)
    expect result.width to be 2
    expect result.height to be 2
    expect result.pixels to be [[5, 6], [1, 2], [7, 8], [3, 4]]
end
test "rotate_image expands tall and wide images correctly"
    import media_image_resize to R
    set tall to {width: 1, height: 4, pixels: [1, 2, 3, 4]}
    set tall_result to R.rotate_image(tall, 90)
    expect tall_result.width to be 4
    expect tall_result.height to be 1
    expect tall_result.pixels to be [4, 3, 2, 1]
    set wide to {width: 4, height: 1, pixels: [1, 2, 3, 4]}
    set wide_result to R.rotate_image(wide, -90)
    expect wide_result.width to be 1
    expect wide_result.height to be 4
    expect wide_result.pixels to be [4, 3, 2, 1]
end
test "rotate_image keeps constants constant inside the rotated area"
    import media_image_resize to R
    set source to {width: 5, height: 5, pixels: [42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42]}
    set result to R.rotate_image(source, 37)
    expect result.width > 5 to be yes
    expect result.height > 5 to be yes
    set index to 0
    while index < length(result.pixels)
        if result.pixels[index] is not 42 then
            expect result.pixels[index] to be 0
        end
        set index to index + 1
    end
end
test "rotate_image without expansion clips corners to the background"
    import media_image_resize to R
    set source to {width: 3, height: 3, pixels: [7, 7, 7, 7, 7, 7, 7, 7, 7]}
    set result to R.rotate_image(source, 45, no)
    expect result.width to be 3
    expect result.height to be 3
    expect result.pixels[0] to be 0
    expect result.pixels[4] to be 7
end
test "rotate_image uses a scalar background for grayscale images"
    import media_image_resize to R
    set source to {width: 3, height: 3, pixels: [5, 5, 5, 5, 5, 5, 5, 5, 5]}
    set result to R.rotate_image(source, 45, yes, 9)
    expect result.pixels[0] to be 9
    expect result.pixels[12] to be 5
end
test "rotate_image handles a single pixel"
    import media_image_resize to R
    set source to {width: 1, height: 1, pixels: [3]}
    set exact to R.rotate_image(source, 90)
    expect exact.width to be 1
    expect exact.height to be 1
    expect exact.pixels to be [3]
    set clipped to R.rotate_image(source, 30, no)
    expect clipped.width to be 1
    expect clipped.height to be 1
    expect clipped.pixels to be [3]
    set expanded to R.rotate_image(source, 30)
    expect expanded.width >= 1 to be yes
    expect expanded.height >= 1 to be yes
    set index to 0
    while index < length(expanded.pixels)
        if expanded.pixels[index] is not 3 then
            expect expanded.pixels[index] to be 0
        end
        set index to index + 1
    end
end
test "resize functions reject malformed image containers"
    import media_image_resize to R
    set bad_images to [nothing, 5, 3.5, "image", yes, no, [], [1, 2, 3]]
    for each bad in bad_images
        set nearest_caught to no
        try
            R.resize_nearest(bad, 1, 1)
        catch problem
            set nearest_caught to yes
        end
        set bilinear_caught to no
        try
            R.resize_bilinear(bad, 1, 1)
        catch problem
            set bilinear_caught to yes
        end
        expect nearest_caught to be yes
        expect bilinear_caught to be yes
    end
end
test "resize functions reject incomplete image records"
    import media_image_resize to R
    set bad_records to [
        {height: 2, pixels: [1, 2, 3, 4]},
        {width: 2, pixels: [1, 2, 3, 4]},
        {width: 2, height: 2},
        {width: 2, height: 2, pixels: "1234"},
        {width: 2, height: 2, data: 5},
        {width: 2, height: 2, pixels: nothing},
        {width: 2, height: 2, data: nothing}
    ]
    for each bad in bad_records
        set nearest_caught to no
        try
            R.resize_nearest(bad, 1, 1)
        catch problem
            set nearest_caught to yes
        end
        set bilinear_caught to no
        try
            R.resize_bilinear(bad, 1, 1)
        catch problem
            set bilinear_caught to yes
        end
        expect nearest_caught to be yes
        expect bilinear_caught to be yes
    end
end
test "resize functions reject invalid dimensions"
    import media_image_resize to R
    set bad_dimensions to [
        {width: 0, height: 2, pixels: []},
        {width: -1, height: 1, pixels: [1]},
        {width: 2.5, height: 1, pixels: [1, 2]},
        {width: "2", height: 1, pixels: [1, 2]},
        {width: yes, height: 1, pixels: [1]},
        {width: nothing, height: 1, pixels: [1]},
        {width: 2, height: 0, pixels: []},
        {width: 2, height: -1, pixels: []},
        {width: 2, height: 1.5, pixels: [1, 2, 3]},
        {width: 2, height: "1", pixels: [1, 2]},
        {width: 2, height: no, pixels: [1, 2]}
    ]
    for each bad in bad_dimensions
        set nearest_caught to no
        try
            R.resize_nearest(bad, 1, 1)
        catch problem
            set nearest_caught to yes
        end
        set bilinear_caught to no
        try
            R.resize_bilinear(bad, 1, 1)
        catch problem
            set bilinear_caught to yes
        end
        expect nearest_caught to be yes
        expect bilinear_caught to be yes
    end
end
test "resize functions reject ragged and malformed row images"
    import media_image_resize to R
    set bad_rows to [
        [],
        [[1, 2], [3]],
        [[1, 2], []],
        [[1, 2], 3],
        [5],
        [[1, 2], [[3, 4], 5]],
        [[1, 2], [[]]],
        [[1, 2], [[3], [4, 5]]]
    ]
    for each bad in bad_rows
        set nearest_caught to no
        try
            R.resize_nearest(bad, 1, 1)
        catch problem
            set nearest_caught to yes
        end
        set bilinear_caught to no
        try
            R.resize_bilinear(bad, 1, 1)
        catch problem
            set bilinear_caught to yes
        end
        expect nearest_caught to be yes
        expect bilinear_caught to be yes
    end
end
test "resize functions reject pixel counts that do not match dimensions"
    import media_image_resize to R
    set bad_images to [
        {width: 2, height: 2, pixels: [1]},
        {width: 2, height: 2, pixels: [1, 2, 3]},
        {width: 2, height: 2, pixels: [1, 2, 3, 4, 5]},
        {width: 3, height: 2, pixels: [1, 2, 3, 4, 5]},
        {width: 1, height: 3, pixels: [[1], [2]]}
    ]
    for each bad in bad_images
        set nearest_caught to no
        try
            R.resize_nearest(bad, 1, 1)
        catch problem
            set nearest_caught to yes
        end
        set bilinear_caught to no
        try
            R.resize_bilinear(bad, 1, 1)
        catch problem
            set bilinear_caught to yes
        end
        expect nearest_caught to be yes
        expect bilinear_caught to be yes
    end
end
test "resize functions reject invalid pixel shapes and channel values"
    import media_image_resize to R
    set bad_pixels to [
        {width: 1, height: 1, pixels: [[]]},
        {width: 1, height: 1, pixels: [[[1], 2]]},
        {width: 1, height: 1, pixels: [[1, [2]]]},
        {width: 2, height: 1, pixels: [1, [2, 3]]},
        {width: 2, height: 1, pixels: [[1, 2], [3, 4, 5]]}
    ]
    for each bad in bad_pixels
        set nearest_caught to no
        try
            R.resize_nearest(bad, 1, 1)
        catch problem
            set nearest_caught to yes
        end
        set bilinear_caught to no
        try
            R.resize_bilinear(bad, 1, 1)
        catch problem
            set bilinear_caught to yes
        end
        expect nearest_caught to be yes
        expect bilinear_caught to be yes
    end
    set bad_values to [nothing, yes, no, "1", {value: 1}]
    for each bad in bad_values
        set caught to no
        try
            R.resize_nearest({width: 1, height: 1, pixels: [bad]}, 1, 1)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set channel_caught to no
        try
            R.resize_bilinear({width: 1, height: 1, pixels: [[bad]]}, 1, 1)
        catch problem
            set channel_caught to yes
        end
        expect channel_caught to be yes
    end
end
test "resize functions reject images above the channel cap"
    import media_image_resize to R
    set wide to []
    set index to 0
    while index <= 256
        set wide to push(wide, index)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        R.resize_nearest({width: 1, height: 1, pixels: [wide]}, 1, 1)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "at most 256 channels") to be yes
    set allowed to []
    set index to 0
    while index < 256
        set allowed to push(allowed, index)
        set index to index + 1
    end
    set result to R.resize_nearest({width: 1, height: 1, pixels: [allowed]}, 1, 1)
    expect length(result.pixels[0]) to be 256
end
test "resize functions reject huge finite pixel magnitudes"
    import media_image_resize to R
    set huge to 1.7e308
    set bad_images to [
        {width: 2, height: 1, pixels: [huge, 0 - huge]},
        {width: 1, height: 1, pixels: [[huge, 0, 0]]}
    ]
    for each bad in bad_images
        set nearest_caught to no
        set nearest_message to ""
        try
            R.resize_nearest(bad, 1, 1)
        catch error of Runtime
            set nearest_caught to yes
            set nearest_message to to_text(error)
        end
        expect nearest_caught to be yes
        expect text.contains(nearest_message, "media_image_resize:") to be yes
        expect text.contains(nearest_message, "magnitude") to be yes
        set bilinear_caught to no
        set bilinear_message to ""
        try
            R.resize_bilinear(bad, 1, 1)
        catch error of Runtime
            set bilinear_caught to yes
            set bilinear_message to to_text(error)
        end
        expect bilinear_caught to be yes
        expect text.contains(bilinear_message, "media_image_resize:") to be yes
        expect text.contains(bilinear_message, "magnitude") to be yes
    end
end
test "resize and crop reject dimensions above the safety caps"
    import media_image_resize to R
    set source to {width: 1, height: 1, pixels: [1]}
    set wide_caught to no
    set wide_message to ""
    try
        R.resize_nearest(source, 1000001, 1)
    catch error of Runtime
        set wide_caught to yes
        set wide_message to to_text(error)
    end
    expect wide_caught to be yes
    expect text.contains(wide_message, "at most 1000000") to be yes
    set tall_caught to no
    try
        R.resize_bilinear(source, 1, 1000001)
    catch problem
        set tall_caught to yes
    end
    expect tall_caught to be yes
    set area_caught to no
    set area_message to ""
    try
        R.resize_bilinear(source, 2001, 2001)
    catch error of Runtime
        set area_caught to yes
        set area_message to to_text(error)
    end
    expect area_caught to be yes
    expect text.contains(area_message, "at most 4000000 pixels") to be yes
    set source_area_caught to no
    set source_area_message to ""
    try
        R.resize_nearest({width: 2001, height: 2001, pixels: []}, 1, 1)
    catch error of Runtime
        set source_area_caught to yes
        set source_area_message to to_text(error)
    end
    expect source_area_caught to be yes
    expect text.contains(source_area_message, "at most 4000000 pixels") to be yes
    set source_width_caught to no
    try
        R.crop_image({width: 1000001, height: 1, pixels: []}, 0, 0, 1, 1)
    catch problem
        set source_width_caught to yes
    end
    expect source_width_caught to be yes
end
test "crop_image rejects malformed rectangles and oversized offsets"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set bad_rectangles to [
        [-1, 0, 1, 1],
        [0, -1, 1, 1],
        [0, 0, 0, 1],
        [0, 0, 1, 0],
        [0.5, 0, 1, 1],
        [0, 0, 1.5, 1],
        ["0", 0, 1, 1],
        [0, nothing, 1, 1],
        [0, 0, yes, 1]
    ]
    for each rect in bad_rectangles
        set caught to no
        try
            R.crop_image(source, rect[0], rect[1], rect[2], rect[3])
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set offset_caught to no
    try
        R.crop_image(source, 1000001, 0, 1, 1)
    catch problem
        set offset_caught to yes
    end
    expect offset_caught to be yes
    set size_caught to no
    try
        R.crop_image(source, 0, 0, 1000001, 1)
    catch problem
        set size_caught to yes
    end
    expect size_caught to be yes
end
test "rotate_image rejects malformed angles, expansion flags, and backgrounds"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [5, 5, 5, 5]}
    for each bad in ["90", nothing, yes, no]
        set caught to no
        try
            R.rotate_image(source, bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    for each bad in [0, 1, "yes", [], {}]
        set caught to no
        try
            R.rotate_image(source, 45, bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    for each bad in [[], [1, "2"], [[1], 2], {r: 1}, "red"]
        set caught to no
        try
            R.rotate_image(source, 45, yes, bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "rotate_image rejects huge finite background magnitudes"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3]]}
    set caught to no
    set message to ""
    try
        R.rotate_image(source, 45, yes, [1.7e308, 0, 0])
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_image_resize:") to be yes
    expect text.contains(message, "magnitude") to be yes
end
test "all public operations return canonical image records"
    import media_image_resize to R
    set nearest to R.resize_nearest([[1, 2], [3, 4]], 2, 2)
    set bilinear to R.resize_bilinear([[1, 2], [3, 4]], 2, 2)
    set cropped to R.crop_image([[1, 2], [3, 4]], 0, 0, 1, 1)
    set rotated to R.rotate_image([[1, 2], [3, 4]], 90)
    for each result in [nearest, bilinear, cropped, rotated]
        expect "width" is in keys(result) to be yes
        expect "height" is in keys(result) to be yes
        expect "pixels" is in keys(result) to be yes
        expect "data" is in keys(result) to be no
        expect length(result.pixels) to be result.width * result.height
    end
end
test "non-finite arithmetic and parsed non-finite numbers are rejected by the runtime"
    import media_image_resize to R
    set caught to 0
    try
        set probe to 0 / 0
    catch error of Runtime
        set caught to caught + 1
    end
    try
        set probe to 1.0 / 0.0
    catch error of Runtime
        set caught to caught + 1
    end
    try
        set probe to (0 - 1.0) / 0.0
    catch error of Runtime
        set caught to caught + 1
    end
    try
        set probe to to_number("NaN")
    catch error of Runtime
        set caught to caught + 1
    end
    try
        set probe to to_number("Infinity")
    catch error of Runtime
        set caught to caught + 1
    end
    try
        set probe to to_number("-Infinity")
    catch error of Runtime
        set caught to caught + 1
    end
    expect caught to be 6
end

test "NaN and infinities are rejected across every numeric input position"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [1, 2, 3, 4]}
    set rgb to {width: 1, height: 1, pixels: [[1, 2, 3]]}
    // NaN
    set caught to 0
    try
        R.resize_nearest({width: 1, height: 1, pixels: [0 / 0]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest({width: 1, height: 1, pixels: [[0 / 0]]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear({width: 1, height: 1, pixels: [0 / 0]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear({width: 1, height: 1, pixels: [[1, 0 / 0, 3]]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 1, pixels: [0 / 0]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 1, pixels: [[0 / 0]]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image({width: 1, height: 1, pixels: [0 / 0]}, 90)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image({width: 1, height: 1, pixels: [[0 / 0]]}, 90)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest({width: 0 / 0, height: 1, pixels: [1]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 0 / 0, pixels: [1]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest(source, 0 / 0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest(source, 1, 0 / 0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear(source, 0 / 0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear(source, 1, 0 / 0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0 / 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 0 / 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 0, 0 / 0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 0, 1, 0 / 0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(source, 0 / 0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(source, 45, yes, 0 / 0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(rgb, 45, yes, [0 / 0, 0, 0])
    catch error of Runtime
        set caught to caught + 1
    end
    expect caught to be 21
    // positive infinity
    set caught to 0
    try
        R.resize_nearest({width: 1, height: 1, pixels: [1.0 / 0.0]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest({width: 1, height: 1, pixels: [[1.0 / 0.0]]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear({width: 1, height: 1, pixels: [1.0 / 0.0]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear({width: 1, height: 1, pixels: [[1, 1.0 / 0.0, 3]]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 1, pixels: [1.0 / 0.0]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 1, pixels: [[1.0 / 0.0]]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image({width: 1, height: 1, pixels: [1.0 / 0.0]}, 90)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image({width: 1, height: 1, pixels: [[1.0 / 0.0]]}, 90)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest({width: 1.0 / 0.0, height: 1, pixels: [1]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 1.0 / 0.0, pixels: [1]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest(source, 1.0 / 0.0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest(source, 1, 1.0 / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear(source, 1.0 / 0.0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear(source, 1, 1.0 / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 1.0 / 0.0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 1.0 / 0.0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 0, 1.0 / 0.0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 0, 1, 1.0 / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(source, 1.0 / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(source, 45, yes, 1.0 / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(rgb, 45, yes, [1.0 / 0.0, 0, 0])
    catch error of Runtime
        set caught to caught + 1
    end
    expect caught to be 21
    // negative infinity
    set caught to 0
    try
        R.resize_nearest({width: 1, height: 1, pixels: [(0 - 1.0) / 0.0]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest({width: 1, height: 1, pixels: [[(0 - 1.0) / 0.0]]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear({width: 1, height: 1, pixels: [(0 - 1.0) / 0.0]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear({width: 1, height: 1, pixels: [[1, (0 - 1.0) / 0.0, 3]]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 1, pixels: [(0 - 1.0) / 0.0]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: 1, pixels: [[(0 - 1.0) / 0.0]]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image({width: 1, height: 1, pixels: [(0 - 1.0) / 0.0]}, 90)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image({width: 1, height: 1, pixels: [[(0 - 1.0) / 0.0]]}, 90)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest({width: (0 - 1.0) / 0.0, height: 1, pixels: [1]}, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image({width: 1, height: (0 - 1.0) / 0.0, pixels: [1]}, 0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest(source, (0 - 1.0) / 0.0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_nearest(source, 1, (0 - 1.0) / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear(source, (0 - 1.0) / 0.0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.resize_bilinear(source, 1, (0 - 1.0) / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, (0 - 1.0) / 0.0, 0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, (0 - 1.0) / 0.0, 1, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 0, (0 - 1.0) / 0.0, 1)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.crop_image(source, 0, 0, 1, (0 - 1.0) / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(source, (0 - 1.0) / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(source, 45, yes, (0 - 1.0) / 0.0)
    catch error of Runtime
        set caught to caught + 1
    end
    try
        R.rotate_image(rgb, 45, yes, [(0 - 1.0) / 0.0, 0, 0])
    catch error of Runtime
        set caught to caught + 1
    end
    expect caught to be 21
end
