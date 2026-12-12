test "media_ppm_raster: new_buffer defaults to a black canvas"
    import media_ppm_raster to M
    set canvas to M.new_buffer(2, 2)
    expect M.buffer_width(canvas) to be 2
    expect M.buffer_height(canvas) to be 2
    expect length(canvas.pixels) to be 12
    expect M.to_ppm(canvas) to be "P3\n2 2\n255\n0 0 0 0 0 0\n0 0 0 0 0 0\n"
end
test "media_ppm_raster: new_buffer accepts every documented color form"
    import media_ppm_raster to M
    expect M.to_ppm(M.new_buffer(1, 1, "#ff0000")) to be "P3\n1 1\n255\n255 0 0\n"
    expect M.to_ppm(M.new_buffer(1, 1, 128)) to be "P3\n1 1\n255\n128 128 128\n"
    expect M.to_ppm(M.new_buffer(1, 1, [1, 2, 3])) to be "P3\n1 1\n255\n1 2 3\n"
    expect M.to_ppm(M.new_buffer(1, 1, [1, 2, 3, 4])) to be "P3\n1 1\n255\n1 2 3\n"
    expect M.to_ppm(M.new_buffer(1, 1, [9])) to be "P3\n1 1\n255\n9 9 9\n"
    expect M.to_ppm(M.new_buffer(1, 1, {r: 0, g: 128, b: 255})) to be "P3\n1 1\n255\n0 128 255\n"
    expect M.to_ppm(M.new_buffer(1, 1, {red: 1, green: 2, blue: 3})) to be "P3\n1 1\n255\n1 2 3\n"
    expect M.to_ppm(M.new_buffer(1, 1, "0X00ff7f")) to be "P3\n1 1\n255\n0 255 127\n"
    expect M.to_ppm(M.new_buffer(1, 1, "#08f")) to be "P3\n1 1\n255\n0 136 255\n"
    expect M.to_ppm(M.new_buffer(1, 1, "  #AbCdEf  ")) to be "P3\n1 1\n255\n171 205 239\n"
end
test "media_ppm_raster: new_buffer rejects invalid dimensions"
    import media_ppm_raster to M
    set bad_dimensions to [[0, 1], [1, 0], [-1, 2], [2, -1], [1.5, 2], ["2", 2], [nothing, 2]]
    for each pair in bad_dimensions
        set rejected to no
        try
            M.new_buffer(pair[0], pair[1])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "media_ppm_raster: new_buffer rejects malformed background colors"
    import media_ppm_raster to M
    set bad_colors to [256, -1, 1.5, [1, 2], [1, 2, 300], {r: 1, g: 2}, {r: 1, g: 2, b: "3"}, "ggg", "12", ""]
    for each bad in bad_colors
        set rejected to no
        try
            M.new_buffer(1, 1, bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "media_ppm_raster: set_pixel writes one pixel and get_pixel reads it back"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 2)
    M.set_pixel(canvas, 0, 0, [255, 0, 0])
    M.set_pixel(canvas, 2, 1, "#00ff00")
    set first to M.get_pixel(canvas, 0, 0)
    expect first.r to be 255
    expect first.g to be 0
    expect first.b to be 0
    set corner to M.get_pixel(canvas, 2, 1)
    expect corner.r to be 0
    expect corner.g to be 255
    expect corner.b to be 0
    set middle to M.get_pixel(canvas, 1, 0)
    expect middle.r to be 0
    expect middle.g to be 0
    expect middle.b to be 0
    expect M.to_ppm(canvas) to be "P3\n3 2\n255\n255 0 0 0 0 0 0 0 0\n0 0 0 0 0 0 0 255 0\n"
end
test "media_ppm_raster: set_pixel rejects bad coordinates, colors, and buffers"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 2)
    set bad_points to [[3, 0], [0, 2], [-1, 0], [0, -1], [0.5, 0], [0, "1"]]
    for each point in bad_points
        set rejected to no
        try
            M.set_pixel(canvas, point[0], point[1], [1, 2, 3])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set bad_colors to [[300, 0, 0], [0, -1, 0], [0, 0, 1.5], "ggg", {r: 1}, 1.5]
    for each bad in bad_colors
        set rejected to no
        try
            M.set_pixel(canvas, 0, 0, bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set rejected to no
    try
        M.set_pixel({width: 1, height: 1, pixels: [0, 0, 0]}, 0, 0, [1, 2, 3])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.set_pixel({id: 999999, width: 1, height: 1, pixels: [0, 0, 0]}, 0, 0, [1, 2, 3])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "media_ppm_raster: fill_rect fills the requested rectangle"
    import media_ppm_raster to M
    set canvas to M.new_buffer(4, 4)
    M.fill_rect(canvas, 1, 1, 2, 2, [255, 0, 0])
    set inside to M.get_pixel(canvas, 1, 1)
    expect inside.r to be 255
    expect inside.g to be 0
    expect inside.b to be 0
    expect M.get_pixel(canvas, 0, 0).r to be 0
    expect M.get_pixel(canvas, 3, 3).r to be 0
    expect M.get_pixel(canvas, 2, 2).r to be 255
    expect M.to_ppm(canvas) to be "P3\n4 4\n255\n0 0 0 0 0 0 0 0 0 0 0 0\n0 0 0 255 0 0 255 0 0 0 0 0\n0 0 0 255 0 0 255 0 0 0 0 0\n0 0 0 0 0 0 0 0 0 0 0 0\n"
end
test "media_ppm_raster: fill_rect clips rectangles at every canvas edge"
    import media_ppm_raster to M
    set clipped to M.new_buffer(5, 4)
    M.fill_rect(clipped, -2, -1, 4, 3, [0, 0, 255])
    expect M.to_ppm(clipped) to be "P3\n5 4\n255\n0 0 255 0 0 255 0 0 0 0 0 0 0 0 0\n0 0 255 0 0 255 0 0 0 0 0 0 0 0 0\n0 0 0 0 0 0 0 0 0 0 0 0 0 0 0\n0 0 0 0 0 0 0 0 0 0 0 0 0 0 0\n"
    set corner to M.new_buffer(5, 4)
    M.fill_rect(corner, 4, 3, 10, 10, [0, 255, 0])
    expect M.get_pixel(corner, 4, 3).g to be 255
    expect M.get_pixel(corner, 3, 3).g to be 0
    expect M.get_pixel(corner, 4, 2).g to be 0
    set right to M.new_buffer(4, 2)
    M.fill_rect(right, 2, 0, 10, 2, 200)
    expect M.to_ppm(right) to be "P3\n4 2\n255\n0 0 0 0 0 0 200 200 200 200 200 200\n0 0 0 0 0 0 200 200 200 200 200 200\n"
end
test "media_ppm_raster: fill_rect zero size and fully outside rectangles are no-ops"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 3)
    set before to M.to_ppm(canvas)
    M.fill_rect(canvas, 0, 0, 0, 3, [255, 0, 0])
    M.fill_rect(canvas, 0, 0, 3, 0, [255, 0, 0])
    M.fill_rect(canvas, 10, 10, 2, 2, [255, 0, 0])
    M.fill_rect(canvas, -10, -10, 2, 2, [255, 0, 0])
    expect M.to_ppm(canvas) to be before
end
test "media_ppm_raster: fill_rect rejects malformed geometry and colors"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 3)
    set rejected to no
    try
        M.fill_rect(canvas, 0, 0, -1, 1, [1, 2, 3])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.fill_rect(canvas, 0, 0, 1, -1, [1, 2, 3])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.fill_rect(canvas, 0.5, 0, 1, 1, [1, 2, 3])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.fill_rect(canvas, 0, 0, 1.5, 1, [1, 2, 3])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.fill_rect(canvas, 0, 0, 1, 1, [1, 2, 300])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "media_ppm_raster: draw_line draws horizontal, vertical, and single-point lines"
    import media_ppm_raster to M
    set horizontal to M.new_buffer(5, 1)
    M.draw_line(horizontal, 0, 0, 4, 0, [255, 0, 0])
    expect M.to_ppm(horizontal) to be "P3\n5 1\n255\n255 0 0 255 0 0 255 0 0 255 0 0 255 0 0\n"
    set vertical to M.new_buffer(1, 4)
    M.draw_line(vertical, 0, 0, 0, 3, [0, 0, 255])
    expect M.to_ppm(vertical) to be "P3\n1 4\n255\n0 0 255\n0 0 255\n0 0 255\n0 0 255\n"
    set point to M.new_buffer(3, 3)
    M.draw_line(point, 1, 1, 1, 1, [0, 255, 0])
    expect M.to_ppm(point) to be "P3\n3 3\n255\n0 0 0 0 0 0 0 0 0\n0 0 0 0 255 0 0 0 0\n0 0 0 0 0 0 0 0 0\n"
end
test "media_ppm_raster: draw_line covers diagonals in both directions"
    import media_ppm_raster to M
    set down to M.new_buffer(4, 4)
    M.draw_line(down, 0, 0, 3, 3, [255, 0, 0])
    expect M.to_ppm(down) to be "P3\n4 4\n255\n255 0 0 0 0 0 0 0 0 0 0 0\n0 0 0 255 0 0 0 0 0 0 0 0\n0 0 0 0 0 0 255 0 0 0 0 0\n0 0 0 0 0 0 0 0 0 255 0 0\n"
    set up to M.new_buffer(4, 4)
    M.draw_line(up, 3, 0, 0, 3, [0, 0, 255])
    expect M.get_pixel(up, 3, 0).b to be 255
    expect M.get_pixel(up, 2, 1).b to be 255
    expect M.get_pixel(up, 1, 2).b to be 255
    expect M.get_pixel(up, 0, 3).b to be 255
    expect M.get_pixel(up, 0, 0).b to be 0
end
test "media_ppm_raster: draw_line handles steep lines and reversed endpoints"
    import media_ppm_raster to M
    set steep to M.new_buffer(2, 4)
    M.draw_line(steep, 0, 0, 1, 3, [0, 255, 0])
    expect M.get_pixel(steep, 0, 0).g to be 255
    expect M.get_pixel(steep, 0, 1).g to be 255
    expect M.get_pixel(steep, 1, 2).g to be 255
    expect M.get_pixel(steep, 1, 3).g to be 255
    expect M.get_pixel(steep, 1, 0).g to be 0
    set reverse to M.new_buffer(4, 4)
    M.draw_line(reverse, 3, 3, 0, 0, [255, 0, 0])
    expect M.get_pixel(reverse, 0, 0).r to be 255
    expect M.get_pixel(reverse, 1, 1).r to be 255
    expect M.get_pixel(reverse, 2, 2).r to be 255
    expect M.get_pixel(reverse, 3, 3).r to be 255
    expect M.get_pixel(reverse, 0, 3).r to be 0
end
test "media_ppm_raster: draw_line clips points outside the canvas"
    import media_ppm_raster to M
    set horizontal to M.new_buffer(3, 1)
    M.draw_line(horizontal, -2, 0, 2, 0, [255, 0, 0])
    expect M.to_ppm(horizontal) to be "P3\n3 1\n255\n255 0 0 255 0 0 255 0 0\n"
    set vertical to M.new_buffer(1, 3)
    M.draw_line(vertical, 0, -2, 0, 2, [0, 0, 255])
    expect M.to_ppm(vertical) to be "P3\n1 3\n255\n0 0 255\n0 0 255\n0 0 255\n"
    set untouched to M.new_buffer(2, 2)
    set before to M.to_ppm(untouched)
    M.draw_line(untouched, 10, 10, 12, 12, [255, 0, 0])
    expect M.to_ppm(untouched) to be before
end
test "media_ppm_raster: draw_line rejects malformed coordinates and colors"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 3)
    set bad_lines to [[0, 0, 0.5, 1], [0, 0, 1, "1"], [0.5, 0, 1, 1], [0, "0", 1, 1]]
    for each line in bad_lines
        set rejected to no
        try
            M.draw_line(canvas, line[0], line[1], line[2], line[3], [1, 2, 3])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set rejected to no
    try
        M.draw_line(canvas, 0, 0, 1, 1, [1, 2, 300])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "media_ppm_raster: to_ppm emits a canonical P3 header and trailing newline"
    import media_ppm_raster to M
    set canvas to M.new_buffer(2, 3)
    set ppm to M.to_ppm(canvas)
    expect ppm to be "P3\n2 3\n255\n0 0 0 0 0 0\n0 0 0 0 0 0\n0 0 0 0 0 0\n"
    expect length(ppm) to be 47
end
test "media_ppm_raster: buffers are independent live objects"
    import media_ppm_raster to M
    set first to M.new_buffer(2, 1)
    set second to M.new_buffer(2, 1)
    M.set_pixel(first, 0, 0, [255, 0, 0])
    expect M.get_pixel(second, 0, 0).r to be 0
    M.set_pixel(second, 1, 0, [0, 0, 255])
    expect M.get_pixel(first, 1, 0).b to be 0
    expect M.get_pixel(second, 0, 0).r to be 0
    expect M.get_pixel(second, 1, 0).b to be 255
end
test "media_ppm_raster: get_pixel validates bounds and rejects unknown buffers"
    import media_ppm_raster to M
    set canvas to M.new_buffer(2, 2)
    set rejected to no
    try
        M.get_pixel(canvas, 2, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.get_pixel(canvas, 0, -1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.get_pixel(canvas, 0.5, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.to_ppm({width: 1, height: 1, pixels: [0, 0, 0]})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.buffer_width({id: 999999})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.buffer_height(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "media_ppm_raster: new_buffer rejects empty and malformed color shapes"
    import media_ppm_raster to M
    set bad_colors to [[], {}, [1, 2, 3, 4, 5], "0x", "#", "0x12345", "   ", {r: 1, g: 2}, [1, 2, "3"]]
    for each bad in bad_colors
        set rejected to no
        try
            M.new_buffer(1, 1, bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "media_ppm_raster: nothing background and gray boundaries work for every color form"
    import media_ppm_raster to M
    expect M.to_ppm(M.new_buffer(1, 1, nothing)) to be "P3\n1 1\n255\n0 0 0\n"
    expect M.to_ppm(M.new_buffer(1, 1, 0)) to be "P3\n1 1\n255\n0 0 0\n"
    expect M.to_ppm(M.new_buffer(1, 1, 255)) to be "P3\n1 1\n255\n255 255 255\n"
    expect M.to_ppm(M.new_buffer(1, 1, [0])) to be "P3\n1 1\n255\n0 0 0\n"
    expect M.to_ppm(M.new_buffer(1, 1, [255])) to be "P3\n1 1\n255\n255 255 255\n"
    expect M.to_ppm(M.new_buffer(1, 1, "#000")) to be "P3\n1 1\n255\n0 0 0\n"
    expect M.to_ppm(M.new_buffer(1, 1, "#fff")) to be "P3\n1 1\n255\n255 255 255\n"
    expect M.to_ppm(M.new_buffer(1, 1, {r: 0, g: 0, b: 0})) to be "P3\n1 1\n255\n0 0 0\n"
    expect M.to_ppm(M.new_buffer(1, 1, {red: 255, green: 255, blue: 255})) to be "P3\n1 1\n255\n255 255 255\n"
end
test "media_ppm_raster: fill_rect handles exact edges, one-pixel canvases, and zero floats"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 3)
    set before to M.to_ppm(canvas)
    M.fill_rect(canvas, 3, 0, 5, 5, [255, 0, 0])
    M.fill_rect(canvas, 0, 3, 5, 5, [255, 0, 0])
    M.fill_rect(canvas, -3, 0, 3, 3, [255, 0, 0])
    M.fill_rect(canvas, 0, -3, 3, 3, [255, 0, 0])
    set zero_float to 0.5 - 0.5
    M.fill_rect(canvas, 0, 0, zero_float, 3, [255, 0, 0])
    M.fill_rect(canvas, 0, 0, 3, zero_float, [255, 0, 0])
    expect M.to_ppm(canvas) to be before
    set single to M.new_buffer(1, 1)
    M.fill_rect(single, 0, 0, 1, 1, [1, 2, 3])
    set pixel to M.get_pixel(single, 0, 0)
    expect pixel.r to be 1
    expect pixel.g to be 2
    expect pixel.b to be 3
    M.fill_rect(single, 0, 0, 0, 0, [9, 9, 9])
    expect M.get_pixel(single, 0, 0).r to be 1
end
test "media_ppm_raster: every buffer operation rejects forged and unknown buffers"
    import media_ppm_raster to M
    set bad_buffers to [{id: 999999, width: 1, height: 1, pixels: [0, 0, 0]}, {width: 1, height: 1, pixels: [0, 0, 0]}]
    for each bad in bad_buffers
        set rejected to no
        try
            M.get_pixel(bad, 0, 0)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            M.fill_rect(bad, 0, 0, 1, 1, [1, 2, 3])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            M.draw_line(bad, 0, 0, 0, 0, [1, 2, 3])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            M.set_pixel(bad, 0, 0, [1, 2, 3])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            M.to_ppm(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            M.delete_buffer(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "media_ppm_raster: mutators return the same live buffer and can be chained"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 3)
    set returned to M.set_pixel(canvas, 0, 0, [1, 2, 3])
    expect returned.id to be canvas.id
    expect length(returned.pixels) to be 27
    expect M.get_pixel(returned, 0, 0).r to be 1
    set returned to M.fill_rect(returned, 1, 1, 1, 1, [4, 5, 6])
    expect returned.id to be canvas.id
    expect M.get_pixel(returned, 1, 1).g to be 5
    set returned to M.draw_line(returned, 0, 2, 2, 2, [7, 8, 9])
    expect returned.id to be canvas.id
    expect M.get_pixel(returned, 0, 2).r to be 7
    expect M.get_pixel(returned, 2, 2).r to be 7
    set current to returned
    set index to 0
    while index < 3
        set current to M.set_pixel(current, index, 0, index)
        set index to index + 1
    end
    expect M.get_pixel(current, 0, 0).r to be 0
    expect M.get_pixel(current, 2, 0).r to be 2
    expect length(current.pixels) to be 27
end
test "media_ppm_raster: PPM token count and channel range match the dimensions"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 2, "#123456")
    M.set_pixel(canvas, 0, 0, 0)
    M.set_pixel(canvas, 2, 1, 255)
    set ppm to M.to_ppm(canvas)
    set tokens to split(trim(text.replace(ppm, "\n", " ")), " ")
    expect length(tokens) to be 4 + 3 * 2 * 3
    expect tokens[0] to be "P3"
    expect tokens[1] to be "3"
    expect tokens[2] to be "2"
    expect tokens[3] to be "255"
    set index to 4
    while index < length(tokens)
        set channel to to_number(tokens[index])
        expect channel >= 0 to be yes
        expect channel <= 255 to be yes
        set index to index + 1
    end
end
test "media_ppm_raster: large canvases can be written and read past the plot loop cap"
    import media_ppm_raster to M
    set canvas to M.new_buffer(600, 600, [5, 6, 7])
    M.set_pixel(canvas, 0, 0, [255, 0, 0])
    M.set_pixel(canvas, 599, 599, [0, 255, 0])
    M.set_pixel(canvas, 300, 300, [0, 0, 255])
    expect M.buffer_width(canvas) to be 600
    expect M.buffer_height(canvas) to be 600
    expect M.get_pixel(canvas, 0, 0).r to be 255
    expect M.get_pixel(canvas, 599, 599).g to be 255
    expect M.get_pixel(canvas, 300, 300).b to be 255
    expect M.get_pixel(canvas, 1, 1).r to be 5
    expect M.get_pixel(canvas, 1, 1).g to be 6
    expect M.get_pixel(canvas, 1, 1).b to be 7
end
test "media_ppm_raster: draw_line clips huge and crossing coordinates to the canvas"
    import media_ppm_raster to M
    set across to M.new_buffer(3, 3)
    M.draw_line(across, -1000000, 0, 1000000, 0, [255, 0, 0])
    expect M.get_pixel(across, 0, 0).r to be 255
    expect M.get_pixel(across, 1, 0).r to be 255
    expect M.get_pixel(across, 2, 0).r to be 255
    expect M.get_pixel(across, 0, 1).r to be 0
    set crossing to M.new_buffer(3, 3)
    M.draw_line(crossing, -2, -2, 5, 5, [0, 255, 0])
    expect M.get_pixel(crossing, 0, 0).g to be 255
    expect M.get_pixel(crossing, 1, 1).g to be 255
    expect M.get_pixel(crossing, 2, 2).g to be 255
    expect M.get_pixel(crossing, 0, 2).g to be 0
    set steep to M.new_buffer(3, 3)
    M.draw_line(steep, 0, -1000000, 2, 1000000, [0, 0, 255])
    expect M.get_pixel(steep, 1, 0).b to be 255
    expect M.get_pixel(steep, 1, 1).b to be 255
    expect M.get_pixel(steep, 1, 2).b to be 255
    expect M.get_pixel(steep, 0, 1).b to be 0
    expect M.get_pixel(steep, 2, 1).b to be 0
    set outside to M.new_buffer(3, 3)
    set before to M.to_ppm(outside)
    M.draw_line(outside, 1000000, 1000000, 1000000, 1000000, [1, 2, 3])
    M.draw_line(outside, -1000000, -1000000, -999999, -999999, [1, 2, 3])
    expect M.to_ppm(outside) to be before
end
test "media_ppm_raster: realistic canvas renders a line and exports PPM"
    import media_ppm_raster to M
    set canvas to M.new_buffer(100, 100, "#000000")
    M.draw_line(canvas, -50, 50, 149, 50, [255, 0, 0])
    M.fill_rect(canvas, 10, 10, 20, 20, [0, 255, 0])
    expect M.get_pixel(canvas, 0, 50).r to be 255
    expect M.get_pixel(canvas, 99, 50).r to be 255
    expect M.get_pixel(canvas, 10, 10).g to be 255
    expect M.get_pixel(canvas, 29, 29).g to be 255
    expect M.get_pixel(canvas, 30, 30).g to be 0
    set ppm to M.to_ppm(canvas)
    set tokens to split(trim(text.replace(ppm, "\n", " ")), " ")
    expect length(tokens) to be 4 + 100 * 100 * 3
    expect tokens[0] to be "P3"
    expect tokens[4] to be "0"
    for each line in split(ppm, "\n")
        expect length(line) <= 70 to be yes
    end
end
test "media_ppm_raster: delete_buffer and clear_buffers release canvases"
    import media_ppm_raster to M
    set first to M.new_buffer(1, 1)
    set second to M.new_buffer(1, 1, [9, 9, 9])
    M.delete_buffer(first)
    set rejected to no
    try
        M.get_pixel(first, 0, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    expect M.get_pixel(second, 0, 0).r to be 9
    set rejected to no
    try
        M.delete_buffer(first)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    M.clear_buffers()
    set rejected to no
    try
        M.get_pixel(second, 0, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set fresh to M.new_buffer(1, 1, [1, 2, 3])
    expect M.get_pixel(fresh, 0, 0).b to be 3
end
test "media_ppm_raster: single-pixel and full-canvas rectangles cover every pixel"
    import media_ppm_raster to M
    set tiny to M.new_buffer(1, 1, "#FFFFFF")
    expect M.to_ppm(tiny) to be "P3\n1 1\n255\n255 255 255\n"
    M.fill_rect(tiny, 0, 0, 1, 1, [0, 0, 0])
    expect M.to_ppm(tiny) to be "P3\n1 1\n255\n0 0 0\n"
    set full to M.new_buffer(2, 2)
    M.fill_rect(full, 0, 0, 2, 2, "#112233")
    expect M.to_ppm(full) to be "P3\n2 2\n255\n17 34 51 17 34 51\n17 34 51 17 34 51\n"
end
test "media_ppm_raster: overlapping rectangles apply in draw order"
    import media_ppm_raster to M
    set canvas to M.new_buffer(4, 1, [10, 20, 30])
    M.fill_rect(canvas, 0, 0, 3, 1, [255, 0, 0])
    M.fill_rect(canvas, 1, 0, 2, 1, [0, 0, 255])
    expect M.to_ppm(canvas) to be "P3\n4 1\n255\n255 0 0 0 0 255 0 0 255 10 20 30\n"
end
test "media_ppm_raster: draw_line clips anti-diagonals and corner touches"
    import media_ppm_raster to M
    set across to M.new_buffer(5, 5)
    M.draw_line(across, 10, -6, -6, 10, [0, 0, 255])
    expect M.get_pixel(across, 4, 0).b to be 255
    expect M.get_pixel(across, 3, 1).b to be 255
    expect M.get_pixel(across, 2, 2).b to be 255
    expect M.get_pixel(across, 1, 3).b to be 255
    expect M.get_pixel(across, 0, 4).b to be 255
    expect M.get_pixel(across, 0, 0).b to be 0
    expect M.get_pixel(across, 4, 4).b to be 0
    set corner to M.new_buffer(5, 5)
    M.draw_line(corner, -2, -2, 0, 0, [255, 0, 0])
    expect M.get_pixel(corner, 0, 0).r to be 255
    expect M.get_pixel(corner, 1, 1).r to be 0
    expect M.get_pixel(corner, 0, 1).r to be 0
    set endpoint to M.new_buffer(5, 5)
    M.draw_line(endpoint, 4, 4, 10, 10, [0, 255, 0])
    expect M.get_pixel(endpoint, 4, 4).g to be 255
    expect M.get_pixel(endpoint, 4, 3).g to be 0
    expect M.get_pixel(endpoint, 3, 4).g to be 0
end
test "media_ppm_raster: draw_line handles one-visible-endpoint segments in both directions"
    import media_ppm_raster to M
    set canvas to M.new_buffer(6, 3)
    M.draw_line(canvas, -5, 1, 2, 1, [255, 0, 0])
    expect M.get_pixel(canvas, 0, 1).r to be 255
    expect M.get_pixel(canvas, 1, 1).r to be 255
    expect M.get_pixel(canvas, 2, 1).r to be 255
    expect M.get_pixel(canvas, 3, 1).r to be 0
    M.draw_line(canvas, 5, 2, 2, 2, [0, 255, 0])
    expect M.get_pixel(canvas, 2, 2).g to be 255
    expect M.get_pixel(canvas, 3, 2).g to be 255
    expect M.get_pixel(canvas, 4, 2).g to be 255
    expect M.get_pixel(canvas, 5, 2).g to be 255
    expect M.get_pixel(canvas, 1, 2).g to be 0
    M.draw_line(canvas, 5, 0, 9, 0, [0, 0, 255])
    expect M.get_pixel(canvas, 5, 0).b to be 255
    expect M.get_pixel(canvas, 4, 0).b to be 0
    M.draw_line(canvas, 4, 0, 4, -9, [9, 8, 7])
    expect M.get_pixel(canvas, 4, 0).r to be 9
    expect M.get_pixel(canvas, 4, 1).r to be 0
end
test "media_ppm_raster: PPM exports every channel boundary value"
    import media_ppm_raster to M
    set canvas to M.new_buffer(2, 2)
    M.set_pixel(canvas, 0, 0, [0, 255, 0])
    M.set_pixel(canvas, 1, 0, [255, 0, 255])
    M.set_pixel(canvas, 0, 1, [1, 2, 3])
    M.set_pixel(canvas, 1, 1, [254, 253, 252])
    expect M.to_ppm(canvas) to be "P3\n2 2\n255\n0 255 0 255 0 255\n1 2 3 254 253 252\n"
end
test "media_ppm_raster: released buffers do not disturb live buffers or ids"
    import media_ppm_raster to M
    set first to M.new_buffer(1, 1, [1, 1, 1])
    set second to M.new_buffer(1, 1, [2, 2, 2])
    expect first.id < second.id to be yes
    M.delete_buffer(first)
    expect M.get_pixel(second, 0, 0).r to be 2
    set third to M.new_buffer(1, 1, [3, 3, 3])
    expect second.id < third.id to be yes
    expect M.get_pixel(third, 0, 0).r to be 3
    M.delete_buffer(second)
    M.delete_buffer(third)
    set rejected to no
    try
        M.get_pixel(third, 0, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "media_ppm_raster: set_pixels writes batches, records, duplicates, and empty lists"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 2)
    set returned to M.set_pixels(canvas, [[0, 0, [1, 2, 3]], [2, 1, "#ff0000"]])
    expect returned.id to be canvas.id
    expect M.get_pixel(canvas, 0, 0).r to be 1
    expect M.get_pixel(canvas, 0, 0).g to be 2
    expect M.get_pixel(canvas, 0, 0).b to be 3
    expect M.get_pixel(canvas, 2, 1).r to be 255
    expect M.get_pixel(canvas, 1, 0).r to be 0
    set records to M.new_buffer(2, 2)
    M.set_pixels(records, [{x: 0, y: 0, color: 7}, {x: 1, y: 1, color: {r: 4, g: 5, b: 6}}])
    expect M.get_pixel(records, 0, 0).r to be 7
    expect M.get_pixel(records, 1, 1).g to be 5
    expect M.get_pixel(records, 1, 1).b to be 6
    set duplicate to M.new_buffer(3, 1)
    M.set_pixels(duplicate, [[1, 0, [10, 10, 10]], [1, 0, [20, 20, 20]]])
    expect M.get_pixel(duplicate, 1, 0).r to be 20
    M.set_pixels(duplicate, [[2, 0, [30, 30, 30]], [1, 0, [40, 40, 40]]])
    expect M.get_pixel(duplicate, 1, 0).r to be 40
    expect M.get_pixel(duplicate, 2, 0).r to be 30
    set empty to M.new_buffer(2, 1, [9, 8, 7])
    set before to M.to_ppm(empty)
    M.set_pixels(empty, [])
    expect M.to_ppm(empty) to be before
end
test "media_ppm_raster: set_pixels rejects malformed batches and out-of-bounds entries"
    import media_ppm_raster to M
    set canvas to M.new_buffer(3, 2)
    set before to M.to_ppm(canvas)
    set bad_batches to ["nope", 5, [5], [[0, 0]], [[0.5, 0, [1, 2, 3]]], [[0, "0", [1, 2, 3]]], [[3, 0, [1, 2, 3]]], [[0, 2, [1, 2, 3]]], [[0, 0, [300, 0, 0]]], [{x: 0, y: 0}], [{x: 0, y: 0, color: "ggg"}]]
    for each bad in bad_batches
        set rejected to no
        try
            M.set_pixels(canvas, bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect M.to_ppm(canvas) to be before
end
test "media_ppm_raster: draw_line clips mirrored anti-diagonals in both directions"
    import media_ppm_raster to M
    set inside to M.new_buffer(4, 4)
    M.draw_line(inside, 0, 3, 3, 0, [0, 255, 0])
    expect M.get_pixel(inside, 0, 3).g to be 255
    expect M.get_pixel(inside, 1, 2).g to be 255
    expect M.get_pixel(inside, 2, 1).g to be 255
    expect M.get_pixel(inside, 3, 0).g to be 255
    expect M.get_pixel(inside, 0, 0).g to be 0
    expect M.get_pixel(inside, 3, 3).g to be 0
    set leaving to M.new_buffer(5, 5)
    M.draw_line(leaving, 0, 4, 6, -2, [0, 0, 255])
    expect M.get_pixel(leaving, 0, 4).b to be 255
    expect M.get_pixel(leaving, 1, 3).b to be 255
    expect M.get_pixel(leaving, 2, 2).b to be 255
    expect M.get_pixel(leaving, 3, 1).b to be 255
    expect M.get_pixel(leaving, 4, 0).b to be 255
    expect M.get_pixel(leaving, 0, 0).b to be 0
    expect M.get_pixel(leaving, 4, 4).b to be 0
    set crossing to M.new_buffer(5, 5)
    M.draw_line(crossing, -6, 10, 10, -6, [255, 0, 0])
    expect M.get_pixel(crossing, 4, 0).r to be 255
    expect M.get_pixel(crossing, 3, 1).r to be 255
    expect M.get_pixel(crossing, 2, 2).r to be 255
    expect M.get_pixel(crossing, 1, 3).r to be 255
    expect M.get_pixel(crossing, 0, 4).r to be 255
    expect M.get_pixel(crossing, 0, 0).r to be 0
    expect M.get_pixel(crossing, 4, 4).r to be 0
end
test "media_ppm_raster: PPM sample lines wrap at 70 columns without losing tokens"
    import media_ppm_raster to M
    set canvas to M.new_buffer(30, 3, [255, 128, 0])
    set ppm to M.to_ppm(canvas)
    set lines to split(ppm, "\n")
    expect lines[0] to be "P3"
    expect lines[1] to be "30 3"
    expect lines[2] to be "255"
    for each line in lines
        expect length(line) <= 70 to be yes
    end
    set tokens to split(trim(text.replace(ppm, "\n", " ")), " ")
    expect length(tokens) to be 4 + 30 * 3 * 3
    expect tokens[0] to be "P3"
    expect tokens[1] to be "30"
    expect tokens[2] to be "3"
    expect tokens[3] to be "255"
    expect tokens[4] to be "255"
    expect tokens[5] to be "128"
    expect tokens[6] to be "0"
    expect tokens[length(tokens) - 1] to be "0"
end
test "media_ppm_raster: new_buffer enforces the maximum pixel count"
    import media_ppm_raster to M
    set rejected to no
    try
        M.new_buffer(1000, 1001)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        M.new_buffer(1000001, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "media_ppm_raster: 1000x1000 canvas renders several rects and a line within limits"
    import media_ppm_raster to M
    set canvas to M.new_buffer(1000, 1000, [1, 2, 3])
    M.fill_rect(canvas, 10, 10, 20, 20, [4, 5, 6])
    M.fill_rect(canvas, 500, 500, 20, 20, [7, 8, 9])
    M.draw_line(canvas, 0, 0, 999, 999, [10, 11, 12])
    expect M.get_pixel(canvas, 10, 11).r to be 4
    expect M.get_pixel(canvas, 10, 11).g to be 5
    expect M.get_pixel(canvas, 10, 11).b to be 6
    expect M.get_pixel(canvas, 28, 29).r to be 4
    expect M.get_pixel(canvas, 500, 505).r to be 7
    expect M.get_pixel(canvas, 519, 518).g to be 8
    expect M.get_pixel(canvas, 0, 0).r to be 10
    expect M.get_pixel(canvas, 999, 999).b to be 12
    expect M.get_pixel(canvas, 500, 500).r to be 10
    set ppm to M.to_ppm(canvas)
    expect starts_with(ppm, "P3\n1000 1000\n255\n10 11 12 ") to be yes
    expect ends_with(ppm, "10 11 12\n") to be yes
    expect text.count(ppm, " ") + text.count(ppm, "\n") to be 4 + 1000 * 1000 * 3
    set lines to split(ppm, "\n")
    for each line in lines
        expect length(line) <= 70 to be yes
    end
end
