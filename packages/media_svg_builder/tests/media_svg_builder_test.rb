// media_svg_builder tests: nominal scene construction, shape serialization,
// option attributes, escaping, and the validation boundaries that must fail.
test "new_canvas creates an empty scene with the requested dimensions"
    import media_svg_builder to S
    set canvas to S.new_canvas(120, 80)
    expect canvas.width to be 120
    expect canvas.height to be 80
    expect canvas.shapes to be []
    expect canvas.elements to be []
    expect canvas.viewBox is nothing to be yes
    expect S.to_svg(canvas) to be "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"120\" height=\"80\">\n</svg>"
end
test "rect appends a serialized rectangle"
    import media_svg_builder to S
    set canvas to S.rect(S.new_canvas(100, 100), 10, 20, 30, 40)
    expect length(canvas.shapes) to be 1
    expect canvas.shapes[0].kind to be "rect"
    expect S.to_svg(canvas) to be "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100\" height=\"100\">\n  <rect x=\"10\" y=\"20\" width=\"30\" height=\"40\" />\n</svg>"
end
test "circle appends a serialized circle"
    import media_svg_builder to S
    set canvas to S.circle(S.new_canvas(100, 100), 50, 40, 25)
    expect canvas.shapes[0].kind to be "circle"
    expect S.to_svg(canvas) to be "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100\" height=\"100\">\n  <circle cx=\"50\" cy=\"40\" r=\"25\" />\n</svg>"
end
test "line appends a serialized line"
    import media_svg_builder to S
    set canvas to S.line(S.new_canvas(100, 100), 1, 2, 90, 80)
    expect canvas.shapes[0].kind to be "line"
    expect S.to_svg(canvas) to be "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100\" height=\"100\">\n  <line x1=\"1\" y1=\"2\" x2=\"90\" y2=\"80\" />\n</svg>"
end
test "shapes keep the order they were added"
    import media_svg_builder to S
    set canvas to S.new_canvas(40, 40)
    set canvas to S.rect(canvas, 0, 0, 10, 10)
    set canvas to S.circle(canvas, 20, 20, 5)
    set canvas to S.line(canvas, 0, 40, 40, 0)
    set svg to S.to_svg(canvas)
    expect length(canvas.shapes) to be 3
    expect starts_with(svg, "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"40\" height=\"40\">\n  <rect") to be yes
    expect contains(svg, "  <circle") to be yes
    expect ends_with(svg, "  <line x1=\"0\" y1=\"40\" x2=\"40\" y2=\"0\" />\n</svg>") to be yes
end
test "shape options become hyphenated SVG attributes"
    import media_svg_builder to S
    set canvas to S.rect(S.new_canvas(100, 100), 5, 6, 7, 8, {fill: "red", stroke_width: 2, opacity: 0.5, hidden: no})
    expect S.to_svg(canvas) to be "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100\" height=\"100\">\n  <rect x=\"5\" y=\"6\" width=\"7\" height=\"8\" fill=\"red\" stroke-width=\"2\" opacity=\"0.5\" hidden=\"false\" />\n</svg>"
end
test "geometry keys in a shape spec are not duplicated as attributes"
    import media_svg_builder to S
    set canvas to S.rect(S.new_canvas(50, 50), {x: 1, y: 2, width: 3, height: 4, fill: "blue", id: "box"})
    set svg to S.to_svg(canvas)
    expect contains(svg, "<rect x=\"1\" y=\"2\" width=\"3\" height=\"4\" fill=\"blue\" id=\"box\" />") to be yes
    expect contains(svg, "width=\"3\" width=") to be no
end
test "circle and line accept record specs"
    import media_svg_builder to S
    set canvas to S.new_canvas(30, 30)
    set canvas to S.circle(canvas, {cx: 10, cy: 11, r: 3, fill: "green"})
    set canvas to S.line(canvas, {x1: 0, y1: 1, x2: 2, y2: 3, stroke: "black"})
    set svg to S.to_svg(canvas)
    expect contains(svg, "<circle cx=\"10\" cy=\"11\" r=\"3\" fill=\"green\" />") to be yes
    expect contains(svg, "<line x1=\"0\" y1=\"1\" x2=\"2\" y2=\"3\" stroke=\"black\" />") to be yes
end
test "viewBox accepts text a four-number list and a record"
    import media_svg_builder to S
    set text_canvas to S.new_canvas(10, 10, {viewBox: "0 0 10 10"})
    set list_canvas to S.new_canvas(10, 10, {viewBox: [0, 0, 5, 5]})
    set record_canvas to S.new_canvas({width: 10, height: 10, viewBox: {x: 1, y: 2, width: 8, height: 9}})
    expect contains(S.to_svg(text_canvas), "viewBox=\"0 0 10 10\"") to be yes
    expect contains(S.to_svg(list_canvas), "viewBox=\"0 0 5 5\"") to be yes
    expect contains(S.to_svg(record_canvas), "viewBox=\"1 2 8 9\"") to be yes
end
test "canvas title and root attributes are rendered"
    import media_svg_builder to S
    set canvas to S.new_canvas(20, 10, {title: "A & B", attributes: {class: "scene", role: "img"}})
    expect S.to_svg(canvas) to be "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"20\" height=\"10\" class=\"scene\" role=\"img\">\n  <title>A &amp; B</title>\n</svg>"
end
test "attribute text is XML escaped"
    import media_svg_builder to S
    set canvas to S.rect(S.new_canvas(10, 10), 0, 0, 10, 10, {fill: "a&<b>\"c'"})
    expect contains(S.to_svg(canvas), "fill=\"a&amp;&lt;b&gt;&quot;c&apos;\"") to be yes
end
test "fractional coordinates are rounded and trailing zeros are trimmed"
    import media_svg_builder to S
    set canvas to S.rect(S.new_canvas(10, 10), 0.30000000000000004, 1.25, 10, 2.5)
    expect contains(S.to_svg(canvas), "<rect x=\"0.3\" y=\"1.25\" width=\"10\" height=\"2.5\" />") to be yes
end
test "zero size shapes and negative coordinates are allowed"
    import media_svg_builder to S
    set canvas to S.new_canvas(10, 10)
    set canvas to S.rect(canvas, -5, -6, 0, 0)
    set canvas to S.circle(canvas, -1, -2, 0)
    set canvas to S.line(canvas, -1, -2, -3, -4)
    expect length(canvas.shapes) to be 3
    expect contains(S.to_svg(canvas), "<rect x=\"-5\" y=\"-6\" width=\"0\" height=\"0\" />") to be yes
end
test "adding a shape does not mutate the original canvas"
    import media_svg_builder to S
    set base to S.new_canvas(10, 10)
    set with_rect to S.rect(base, 0, 0, 1, 1)
    set with_circle to S.circle(base, 5, 5, 2)
    expect length(base.shapes) to be 0
    expect length(with_rect.shapes) to be 1
    expect length(with_circle.shapes) to be 1
    expect with_rect.shapes[0].kind to be "rect"
    expect with_circle.shapes[0].kind to be "circle"
end
test "render is an alias for to_svg"
    import media_svg_builder to S
    set canvas to S.rect(S.new_canvas(10, 10), 1, 2, 3, 4)
    expect S.render(canvas) to be S.to_svg(canvas)
end
test "edge_new_canvas_refuses_zero negative and non-number dimensions"
    import media_svg_builder to S
    set zero_caught to no
    try
        set bad_zero to S.new_canvas(0, 10)
    catch problem
        set zero_caught to yes
    end
    expect zero_caught to be yes
    set negative_caught to no
    try
        set bad_negative to S.new_canvas(10, -1)
    catch problem
        set negative_caught to yes
    end
    expect negative_caught to be yes
    set text_caught to no
    try
        set bad_text to S.new_canvas("wide", 10)
    catch problem
        set text_caught to yes
    end
    expect text_caught to be yes
end
test "edge_rect_refuses_bad_coordinates and negative sizes"
    import media_svg_builder to S
    set canvas to S.new_canvas(10, 10)
    set coord_caught to no
    try
        set bad_coord to S.rect(canvas, "x", 0, 1, 1)
    catch problem
        set coord_caught to yes
    end
    expect coord_caught to be yes
    set size_caught to no
    try
        set bad_size to S.rect(canvas, 0, 0, -1, 1)
    catch problem
        set size_caught to yes
    end
    expect size_caught to be yes
    set missing_caught to no
    try
        set bad_missing to S.rect(canvas, {x: 0, y: 0})
    catch problem
        set missing_caught to yes
    end
    expect missing_caught to be yes
end
test "edge_shape_helpers_refuse_a_bad_options_value"
    import media_svg_builder to S
    set canvas to S.new_canvas(10, 10)
    set rect_caught to no
    try
        set bad_rect to S.rect(canvas, 0, 0, 1, 1, "red")
    catch problem
        set rect_caught to yes
    end
    expect rect_caught to be yes
    set circle_caught to no
    try
        set bad_circle to S.circle(canvas, 0, 0, 1, 5)
    catch problem
        set circle_caught to yes
    end
    expect circle_caught to be yes
    set line_caught to no
    try
        set bad_line to S.line(canvas, 0, 0, 1, 1, [])
    catch problem
        set line_caught to yes
    end
    expect line_caught to be yes
end
test "edge_circle_and_line_refuse_bad_geometry"
    import media_svg_builder to S
    set canvas to S.new_canvas(10, 10)
    set radius_caught to no
    try
        set bad_radius to S.circle(canvas, 0, 0, -1)
    catch problem
        set radius_caught to yes
    end
    expect radius_caught to be yes
    set line_caught to no
    try
        set bad_line to S.line(canvas, 0, 0, "end", 1)
    catch problem
        set line_caught to yes
    end
    expect line_caught to be yes
end
test "edge_view_box_refuses_a_short_list and non-number entries"
    import media_svg_builder to S
    set length_caught to no
    try
        set bad_length to S.new_canvas(10, 10, {viewBox: [0, 0, 10]})
    catch problem
        set length_caught to yes
    end
    expect length_caught to be yes
    set entry_caught to no
    try
        set bad_entry to S.new_canvas(10, 10, {viewBox: [0, 0, "wide", 10]})
    catch problem
        set entry_caught to yes
    end
    expect entry_caught to be yes
end
test "edge_to_svg_refuses_a_value_that_is_not_a_canvas"
    import media_svg_builder to S
    set caught to no
    try
        set bad to S.to_svg("not a canvas")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set shape_caught to no
    try
        set bad_shapes to S.to_svg({width: 10, height: 10, shapes: "bad"})
    catch problem
        set shape_caught to yes
    end
    expect shape_caught to be yes
end

test "edge_hardening_blocks_attribute_injection_and_event_handlers"
    import media_svg_builder to S
    set canvas to S.new_canvas(10, 10)
    set bad_keys to collections.namedtuple(["fill\" onload=\"x"], ["red"])
    set key_caught to no
    try
        set bad to S.rect(canvas, 0, 0, 1, 1, bad_keys)
    catch problem
        set key_caught to yes
    end
    expect key_caught to be yes
    set event_opts to collections.namedtuple(["onload"], ["alert(1)"])
    set event_caught to no
    try
        set bad to S.rect(canvas, 0, 0, 1, 1, event_opts)
    catch problem
        set event_caught to yes
    end
    expect event_caught to be yes
    set duplicate_opts to collections.namedtuple(["stroke_width", "stroke-width"], [1, 2])
    set dup_caught to no
    try
        set bad to S.rect(canvas, 0, 0, 1, 1, duplicate_opts)
    catch problem
        set dup_caught to yes
    end
    expect dup_caught to be yes
end
test "edge_hardening_revalidates_hand_built_shapes_and_control_characters"
    import media_svg_builder to S
    set shape_caught to no
    try
        set bad to S.to_svg({width: 10, height: 10, shapes: [{kind: "rect", x: "\"/><script>", y: 0, width: 1, height: 1}]})
    catch problem
        set shape_caught to yes
    end
    expect shape_caught to be yes
    set bad_title to "a" + bytes.text([0]) + "b"
    set title_caught to no
    try
        set bad to S.new_canvas(10, 10, {title: bad_title})
    catch problem
        set title_caught to yes
    end
    expect title_caught to be yes
end
test "edge_hardening_validates_viewbox_overloads_and_limits"
    import media_svg_builder to S
    for each bad_box in ["0 0 -1 10", "0 0 0 10", "1 2 3"]
        set caught to no
        try
            set bad to S.new_canvas(10, 10, {viewBox: bad_box})
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set overload_caught to no
    try
        set bad to S.new_canvas({width: 10, height: 10}, nothing, {title: "drop"})
    catch problem
        set overload_caught to yes
    end
    expect overload_caught to be yes
    set option_caught to no
    try
        set bad to S.new_canvas(10, 10, "options")
    catch problem
        set option_caught to yes
    end
    expect option_caught to be yes
    set unknown_caught to no
    try
        set bad to S.new_canvas(10, 10, {surprise: yes})
    catch problem
        set unknown_caught to yes
    end
    expect unknown_caught to be yes
    set many_shapes to []
    set index to 0
    while index < 4097
        append("many_shapes", {kind: "rect", x: 0, y: 0, width: 1, height: 1})
        set index to index + 1
    end
    set limit_caught to no
    try
        set bad to S.to_svg({width: 10, height: 10, shapes: many_shapes})
    catch problem
        set limit_caught to yes
    end
    expect limit_caught to be yes
end
