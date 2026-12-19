// Internal-helper coverage for media_image_resize.
//
// These tests pierce the private _mir_* namespace on purpose. Public contract
// suites stay restricted to the exported API so they cannot pass by relying
// on non-exported helpers.

test "slice3 final: rotation helpers accept raw row-list images"
    import media_image_resize to R
    set rows to [[1, 2], [3, 4]]
    set free to R._mir_rotate_free(rows, 0, yes, nothing)
    expect free.width to be 2
    expect free.height to be 2
    expect free.pixels to be [1, 2, 3, 4]
    set exact to R._mir_rotate_exact(rows, 1)
    expect exact.width to be 2
    expect exact.height to be 2
    expect exact.pixels to be [3, 1, 4, 2]
    set public to R.rotate_image(rows, 90)
    expect exact.width to be public.width
    expect exact.height to be public.height
    expect exact.pixels to be public.pixels
end

test "slice3 final: rotation helpers reject malformed images with package errors"
    import media_image_resize to R
    set bad_images to [
        nothing,
        0,
        "image",
        {},
        [],
        [1, 2],
        [[1, 2], [3]],
        {width: 1},
        {width: 1, height: 1},
        {width: 0, height: 1, pixels: [1]},
        {width: 1, height: 1, pixels: [nothing]},
        {width: 2, height: 2, pixels: [1, 2, 3]}
    ]
    set checks to 0
    set failures to 0
    for each bad in bad_images
        try
            R._mir_rotate_exact(bad, 1)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
        try
            R._mir_rotate_free(bad, 45, yes, nothing)
        catch error of Runtime
            set checks to checks + 1
            if not text.contains(to_text(error), "media_image_resize:") then
                set failures to failures + 1
            end
        end
    end
    expect checks to be length(bad_images) * 2
    expect failures to be 0
end

test "slice3 internal: row builder rejects non-list containers as package errors"
    import media_image_resize to R
    set valid to R._mir_image_from_rows([[1, 2], [3, 4]])
    expect valid.width to be 2
    expect valid.height to be 2
    expect valid.pixels to be [1, 2, 3, 4]
    set rgb to R._mir_image_from_rows([[[1, 2, 3], [4, 5, 6]]])
    expect rgb.width to be 2
    expect rgb.height to be 1
    expect rgb.pixels to be [[1, 2, 3], [4, 5, 6]]
    set bad_rows to [nothing, 0, 3.5, "rows", {}, yes, no, [], [1, 2], [[1, 2], 3], [[1, 2], [3]]]
    set failures to 0
    for each bad in bad_rows
        set caught to no
        try
            R._mir_image_from_rows(bad)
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

