// media_svg_builder — pure Redblue W3C SVG scene and shape serializer.
//
// A canvas is a record with width, height, shapes, viewBox, attributes and
// title. Shape helpers return a new canvas, so a caller can branch a scene
// without mutating the original. to_svg renders the scene as standalone SVG
// markup with deterministic attribute order and XML-escaped values.
module media_svg_builder
    constant SVG_NAMESPACE to "http://www.w3.org/2000/svg"
    to _fail(message)
        assert(no, message)
        give back nothing
    end
    to _field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end
    to _has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end
    to _format_number(value)
        if not is_number(value) then
            give back to_text(value)
        end
        if value is math.floor(value) then
            give back to_text(value)
        end
        set mvs_text to to_text(math.round(value * 1000000) / 1000000)
        while contains(mvs_text, ".") and ends_with(mvs_text, "0")
            set mvs_text to text.slice(mvs_text, 0, length(mvs_text) - 1)
        end
        if ends_with(mvs_text, ".") then
            set mvs_text to text.slice(mvs_text, 0, length(mvs_text) - 1)
        end
        give back mvs_text
    end
    to _escape(value)
        set mvs_text to to_text(value)
        set mvs_text to text.replace(mvs_text, "&", "&amp;")
        set mvs_text to text.replace(mvs_text, "<", "&lt;")
        set mvs_text to text.replace(mvs_text, ">", "&gt;")
        set mvs_text to text.replace(mvs_text, "\"", "&quot;")
        set mvs_text to text.replace(mvs_text, "'", "&apos;")
        give back mvs_text
    end
    to _attr_text(key, value)
        if value is nothing then
            give back ""
        end
        set mvs_name to text.replace(to_text(key), "_", "-")
        set mvs_value to ""
        if type_of(value) is "yes/no" then
            if value is yes then
                set mvs_value to "true"
            else
                set mvs_value to "false"
            end
        else
            set mvs_value to _format_number(value)
        end
        give back " " + mvs_name + "=\"" + _escape(mvs_value) + "\""
    end
    to _skip_name(skip_names, name)
        if not is_list(skip_names) then
            give back no
        end
        set mvs_target to text.replace(to_text(name), "_", "-")
        for each mvs_item in skip_names
            if text.replace(to_text(mvs_item), "_", "-") is mvs_target then
                give back yes
            end
        end
        give back no
    end
    to _options_attrs(options, skip_names)
        set mvs_out to ""
        if not is_record(options) then
            give back mvs_out
        end
        for each mvs_key in keys(options)
            if not _skip_name(skip_names, mvs_key) then
                set mvs_out to mvs_out + _attr_text(mvs_key, collections.field(options, mvs_key))
            end
        end
        give back mvs_out
    end
    to _require_number(value, label)
        if not is_number(value) then
            _fail(label + " must be a number")
        end
        give back value
    end
    to _require_positive(value, label)
        _require_number(value, label)
        if value <= 0 then
            _fail(label + " must be greater than zero")
        end
        give back value
    end
    to _require_non_negative(value, label)
        _require_number(value, label)
        if value < 0 then
            _fail(label + " must not be negative")
        end
        give back value
    end
    to _require_canvas(canvas)
        if not is_record(canvas) then
            _fail("canvas must be a record")
        end
        if not _has_field(canvas, "shapes") then
            _fail("canvas is missing shapes")
        end
        if not is_list(canvas.shapes) then
            _fail("canvas shapes must be a list")
        end
        _require_positive(_field(canvas, "width", nothing), "canvas width")
        _require_positive(_field(canvas, "height", nothing), "canvas height")
        give back canvas
    end
    to _view_box_text(value)
        if value is nothing then
            give back nothing
        end
        if is_text(value) then
            set mvs_trimmed to trim(value)
            if length(mvs_trimmed) is 0 then
                give back nothing
            end
            give back mvs_trimmed
        end
        if is_list(value) then
            if length(value) is not 4 then
                _fail("viewBox list must contain four numbers")
            end
            give back _format_number(_require_number(value[0], "viewBox x")) + " " + _format_number(_require_number(value[1], "viewBox y")) + " " + _format_number(_require_number(value[2], "viewBox width")) + " " + _format_number(_require_number(value[3], "viewBox height"))
        end
        if is_record(value) then
            set mvs_x to _field(value, "x", _field(value, "min_x", _field(value, "minX", 0)))
            set mvs_y to _field(value, "y", _field(value, "min_y", _field(value, "minY", 0)))
            set mvs_w to _field(value, "width", _field(value, "w", nothing))
            set mvs_h to _field(value, "height", _field(value, "h", nothing))
            give back _format_number(_require_number(mvs_x, "viewBox x")) + " " + _format_number(_require_number(mvs_y, "viewBox y")) + " " + _format_number(_require_number(mvs_w, "viewBox width")) + " " + _format_number(_require_number(mvs_h, "viewBox height"))
        end
        _fail("viewBox must be text, a list of four numbers, or a record")
    end
    to _with_shape(canvas, shape)
        set mvs_shapes to []
        for each mvs_item in canvas.shapes
            set mvs_shapes to push(mvs_shapes, mvs_item)
        end
        set mvs_shapes to push(mvs_shapes, shape)
        set mvs_view_box to _field(canvas, "viewBox", _field(canvas, "view_box", nothing))
        give back {width: _field(canvas, "width", nothing), height: _field(canvas, "height", nothing), shapes: mvs_shapes, elements: mvs_shapes, viewBox: mvs_view_box, view_box: mvs_view_box, attributes: _field(canvas, "attributes", {}), title: _field(canvas, "title", nothing)}
    end
    to new_canvas(width, height, options)
        set mvs_width to width
        set mvs_height to height
        set mvs_options to options
        if is_record(width) then
            set mvs_options to width
            set mvs_width to _field(width, "width", nothing)
            set mvs_height to _field(width, "height", nothing)
        end
        _require_positive(mvs_width, "canvas width")
        _require_positive(mvs_height, "canvas height")
        set mvs_view_box to nothing
        set mvs_attributes to {}
        set mvs_title to nothing
        if is_record(mvs_options) then
            set mvs_view_box to _field(mvs_options, "viewBox", _field(mvs_options, "view_box", _field(mvs_options, "viewbox", nothing)))
            set mvs_attributes to _field(mvs_options, "attributes", {})
            set mvs_title to _field(mvs_options, "title", nothing)
        end
        set mvs_view_text to _view_box_text(mvs_view_box)
        give back {width: mvs_width, height: mvs_height, shapes: [], elements: [], viewBox: mvs_view_text, view_box: mvs_view_text, attributes: mvs_attributes, title: mvs_title}
    end
    to rect(canvas, x, y, width, height, options)
        _require_canvas(canvas)
        set mvs_x to x
        set mvs_y to y
        set mvs_w to width
        set mvs_h to height
        set mvs_options to options
        if is_record(x) then
            if mvs_options is nothing and is_record(y) then
                set mvs_options to y
            end
            if mvs_options is nothing then
                set mvs_options to x
            end
            set mvs_x to _field(x, "x", 0)
            set mvs_y to _field(x, "y", 0)
            set mvs_w to _field(x, "width", _field(x, "w", nothing))
            set mvs_h to _field(x, "height", _field(x, "h", nothing))
        end
        _require_number(mvs_x, "rect x")
        _require_number(mvs_y, "rect y")
        _require_non_negative(mvs_w, "rect width")
        _require_non_negative(mvs_h, "rect height")
        if mvs_options is not nothing and not is_record(mvs_options) then
            _fail("rect options must be a record")
        end
        set mvs_shape to {kind: "rect", x: mvs_x, y: mvs_y, width: mvs_w, height: mvs_h, options: mvs_options}
        give back _with_shape(canvas, mvs_shape)
    end
    to circle(canvas, cx, cy, r, options)
        _require_canvas(canvas)
        set mvs_cx to cx
        set mvs_cy to cy
        set mvs_r to r
        set mvs_options to options
        if is_record(cx) then
            if mvs_options is nothing and is_record(cy) then
                set mvs_options to cy
            end
            if mvs_options is nothing then
                set mvs_options to cx
            end
            set mvs_cx to _field(cx, "cx", _field(cx, "x", 0))
            set mvs_cy to _field(cx, "cy", _field(cx, "y", 0))
            set mvs_r to _field(cx, "r", _field(cx, "radius", nothing))
        end
        _require_number(mvs_cx, "circle cx")
        _require_number(mvs_cy, "circle cy")
        _require_non_negative(mvs_r, "circle r")
        if mvs_options is not nothing and not is_record(mvs_options) then
            _fail("circle options must be a record")
        end
        set mvs_shape to {kind: "circle", cx: mvs_cx, cy: mvs_cy, r: mvs_r, options: mvs_options}
        give back _with_shape(canvas, mvs_shape)
    end
    to line(canvas, x1, y1, x2, y2, options)
        _require_canvas(canvas)
        set mvs_x1 to x1
        set mvs_y1 to y1
        set mvs_x2 to x2
        set mvs_y2 to y2
        set mvs_options to options
        if is_record(x1) then
            if mvs_options is nothing and is_record(y1) then
                set mvs_options to y1
            end
            if mvs_options is nothing then
                set mvs_options to x1
            end
            set mvs_x1 to _field(x1, "x1", _field(x1, "from_x", 0))
            set mvs_y1 to _field(x1, "y1", _field(x1, "from_y", 0))
            set mvs_x2 to _field(x1, "x2", _field(x1, "to_x", nothing))
            set mvs_y2 to _field(x1, "y2", _field(x1, "to_y", nothing))
        end
        _require_number(mvs_x1, "line x1")
        _require_number(mvs_y1, "line y1")
        _require_number(mvs_x2, "line x2")
        _require_number(mvs_y2, "line y2")
        if mvs_options is not nothing and not is_record(mvs_options) then
            _fail("line options must be a record")
        end
        set mvs_shape to {kind: "line", x1: mvs_x1, y1: mvs_y1, x2: mvs_x2, y2: mvs_y2, options: mvs_options}
        give back _with_shape(canvas, mvs_shape)
    end
    to _shape_to_svg(shape)
        set mvs_kind to _field(shape, "kind", "")
        if mvs_kind is "rect" then
            give back "<rect x=\"" + _format_number(_field(shape, "x", 0)) + "\" y=\"" + _format_number(_field(shape, "y", 0)) + "\" width=\"" + _format_number(_field(shape, "width", 0)) + "\" height=\"" + _format_number(_field(shape, "height", 0)) + "\"" + _options_attrs(_field(shape, "options", nothing), ["kind", "x", "y", "width", "height"]) + " />"
        end
        if mvs_kind is "circle" then
            give back "<circle cx=\"" + _format_number(_field(shape, "cx", 0)) + "\" cy=\"" + _format_number(_field(shape, "cy", 0)) + "\" r=\"" + _format_number(_field(shape, "r", 0)) + "\"" + _options_attrs(_field(shape, "options", nothing), ["kind", "cx", "cy", "r", "radius"]) + " />"
        end
        if mvs_kind is "line" then
            give back "<line x1=\"" + _format_number(_field(shape, "x1", 0)) + "\" y1=\"" + _format_number(_field(shape, "y1", 0)) + "\" x2=\"" + _format_number(_field(shape, "x2", 0)) + "\" y2=\"" + _format_number(_field(shape, "y2", 0)) + "\"" + _options_attrs(_field(shape, "options", nothing), ["kind", "x1", "y1", "x2", "y2"]) + " />"
        end
        give back ""
    end
    to to_svg(canvas)
        _require_canvas(canvas)
        set mvs_lines to []
        set mvs_root to " xmlns=\"" + SVG_NAMESPACE + "\" width=\"" + _format_number(_field(canvas, "width", 0)) + "\" height=\"" + _format_number(_field(canvas, "height", 0)) + "\""
        set mvs_view_box to _field(canvas, "viewBox", _field(canvas, "view_box", nothing))
        if mvs_view_box is not nothing and length(to_text(mvs_view_box)) > 0 then
            set mvs_root to mvs_root + " viewBox=\"" + _escape(mvs_view_box) + "\""
        end
        set mvs_root to mvs_root + _options_attrs(_field(canvas, "attributes", {}), ["xmlns", "width", "height", "viewBox", "view_box"])
        set mvs_lines to push(mvs_lines, "<svg" + mvs_root + ">")
        set mvs_title to _field(canvas, "title", nothing)
        if mvs_title is not nothing and length(to_text(mvs_title)) > 0 then
            set mvs_lines to push(mvs_lines, "  <title>" + _escape(mvs_title) + "</title>")
        end
        for each mvs_shape in canvas.shapes
            set mvs_lines to push(mvs_lines, "  " + _shape_to_svg(mvs_shape))
        end
        set mvs_lines to push(mvs_lines, "</svg>")
        give back join(mvs_lines, "\n")
    end
    to render(canvas)
        give back to_svg(canvas)
    end
    export all
end
