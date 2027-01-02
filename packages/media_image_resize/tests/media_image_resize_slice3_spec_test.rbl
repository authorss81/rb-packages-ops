test "slice3 spec: nearest-neighbor reference vectors"
    import media_image_resize to R
    set wide to R.resize_nearest({width: 3, height: 2, pixels: [0, 10, 20, 30, 40, 50]}, 5, 4)
    expect wide.width to be 5
    expect wide.height to be 4
    expect wide.pixels to be [0, 0, 10, 20, 20, 0, 0, 10, 20, 20, 30, 30, 40, 50, 50, 30, 30, 40, 50, 50]
    set down to R.resize_nearest({width: 4, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}, 2, 2)
    expect down.pixels to be [1, 3, 9, 11]
    set exact to R.resize_nearest({width: 4, height: 1, pixels: [0, 10, 20, 30]}, 2, 1)
    expect exact.pixels to be [10, 30]
end

test "slice3 spec: bilinear reference vectors across aspect ratios"
    import media_image_resize to R
    set wide to R.resize_bilinear({width: 3, height: 2, pixels: [0, 10, 20, 30, 40, 50]}, 5, 4)
    expect wide.pixels to be [0, 4, 10, 16, 20, 8, 12, 18, 24, 28, 23, 27, 33, 39, 43, 30, 34, 40, 46, 50]
    set square to R.resize_bilinear({width: 2, height: 2, pixels: [0, 100, 200, 100]}, 3, 3)
    expect square.pixels to be [0, 50, 100, 100, 100, 100, 200, 150, 100]
    set down to R.resize_bilinear({width: 4, height: 2, pixels: [0, 10, 20, 30, 40, 50, 60, 70]}, 2, 3)
    expect down.pixels to be [5, 25, 25, 45, 45, 65]
end

test "slice3 spec: bilinear rounding and fractional preservation"
    import media_image_resize to R
    set whole to R.resize_bilinear({width: 2, height: 1, pixels: [0, 100]}, 5, 1)
    expect whole.pixels to be [0, 10, 50, 90, 100]
    set fractional to R.resize_bilinear({width: 3, height: 1, pixels: [0, 0.5, 1]}, 4, 1)
    expect fractional.pixels[0] to be 0
    expect fractional.pixels[1] to be 0.3125
    expect fractional.pixels[2] to be 0.6875
    expect fractional.pixels[3] to be 1
    set single to R.resize_bilinear({width: 2, height: 1, pixels: [0, 100]}, 1, 1)
    expect single.pixels to be [50]
    set vertical to R.resize_bilinear({width: 1, height: 3, pixels: [10, 20, 30]}, 1, 5)
    expect vertical.pixels to be [10, 14, 20, 26, 30]
end

test "slice3 spec: bilinear edge clamping matches center mapping"
    import media_image_resize to R
    set clamp_left to R.resize_bilinear({width: 2, height: 1, pixels: [10, 20]}, 5, 1)
    expect clamp_left.pixels to be [10, 11, 15, 19, 20]
    set clamp_row to R.resize_bilinear({width: 4, height: 1, pixels: [0, 10, 20, 30]}, 8, 1)
    expect clamp_row.pixels to be [0, 3, 8, 13, 18, 23, 28, 30]
    set whole_down to R.resize_bilinear({width: 4, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}, 5, 5)
    expect whole_down.pixels to be [0, 1, 2, 2, 3, 2, 2, 3, 4, 5, 4, 5, 6, 6, 7, 6, 7, 8, 9, 9, 8, 9, 10, 10, 11]
end

test "slice3 spec: bilinear channel interpolation is per channel"
    import media_image_resize to R
    set source to {width: 2, height: 2, pixels: [[0, 10, 20], [30, 40, 50], [60, 70, 80], [90, 100, 110]]}
    set result to R.resize_bilinear(source, 3, 3)
    expect result.pixels to be [
        [0, 10, 20],
        [15, 25, 35],
        [30, 40, 50],
        [30, 40, 50],
        [45, 55, 65],
        [60, 70, 80],
        [60, 70, 80],
        [75, 85, 95],
        [90, 100, 110]
    ]
end

test "slice3 spec: crop reference rectangles and boundary clipping"
    import media_image_resize to R
    set source to {width: 4, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}
    set interior to R.crop_image(source, 1, 1, 2, 2)
    expect interior.width to be 2
    expect interior.height to be 2
    expect interior.pixels to be [5, 6, 9, 10]
    set right_clip to R.crop_image(source, 2, 0, 10, 1)
    expect right_clip.width to be 2
    expect right_clip.height to be 1
    expect right_clip.pixels to be [2, 3]
    set bottom_clip to R.crop_image(source, 0, 1, 1, 10)
    expect bottom_clip.width to be 1
    expect bottom_clip.height to be 2
    expect bottom_clip.pixels to be [4, 8]
    set corner to R.crop_image(source, 3, 2, 100, 100)
    expect corner.width to be 1
    expect corner.height to be 1
    expect corner.pixels to be [11]
    set whole to R.crop_image(source, 0, 0, 4, 3)
    expect whole.pixels to be [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
end

test "slice3 spec: exact quarter turns follow clockwise compass orientation"
    import media_image_resize to R
    set source to {width: 4, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}
    set turn90 to R.rotate_image(source, 90)
    expect turn90.width to be 3
    expect turn90.height to be 4
    expect turn90.pixels to be [8, 4, 0, 9, 5, 1, 10, 6, 2, 11, 7, 3]
    set turn180 to R.rotate_image(source, 180)
    expect turn180.width to be 4
    expect turn180.height to be 3
    expect turn180.pixels to be [11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]
    set turn270 to R.rotate_image(source, 270)
    expect turn270.width to be 3
    expect turn270.height to be 4
    expect turn270.pixels to be [3, 7, 11, 2, 6, 10, 1, 5, 9, 0, 4, 8]
    set turn0 to R.rotate_image(source, 0)
    expect turn0.pixels to be source.pixels
end

test "slice3 spec: equivalent arbitrary angles produce identical pixels"
    import media_image_resize to R
    set source to {width: 5, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]}
    set base to R.rotate_image(source, 30)
    for each angle in [390, 0 - 330, 750, 0 - 690]
        set result to R.rotate_image(source, angle)
        expect result.width to be base.width
        expect result.height to be base.height
        expect result.pixels to be base.pixels
    end
    set clipped to R.rotate_image(source, 45, no)
    for each angle in [405, 0 - 315, 765]
        set result to R.rotate_image(source, angle, no)
        expect result.width to be clipped.width
        expect result.height to be clipped.height
        expect result.pixels to be clipped.pixels
    end
end
