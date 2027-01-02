// Tests for the media_exif_orient package.
test "parse_tiff_header reads little- and big-endian headers"
    import media_exif_orient to E
    set little to [73, 73, 42, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set little_header to E.parse_tiff_header(little)
    expect little_header.byte_order to be "little"
    expect little_header.endianness to be "little"
    expect little_header.little_endian to be yes
    expect little_header.byte_order_mark to be "II"
    expect little_header.magic to be 42
    expect little_header.ifd_offset to be 8
    expect little_header.first_ifd_offset to be 8
    expect little_header.tiff_start to be 0
    expect little_header.has_exif_prefix to be no
    set big to [77, 77, 0, 42, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0]
    set big_header to E.parse_tiff_header(big)
    expect big_header.byte_order to be "big"
    expect big_header.little_endian to be no
    expect big_header.byte_order_mark to be "MM"
    expect big_header.magic to be 42
    expect big_header.ifd_offset to be 8
end
test "parse_tiff_header accepts an Exif APP1 prefix"
    import media_exif_orient to E
    set data to [69, 120, 105, 102, 0, 0, 73, 73, 42, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set header to E.parse_tiff_header(data)
    expect header.tiff_start to be 6
    expect header.exif_start to be 6
    expect header.has_exif_prefix to be yes
    expect header.app1 to be yes
    expect header.ifd_offset to be 8
end
test "find_orientation returns the same value for both byte orders"
    import media_exif_orient to E
    to meo_fixture(orientation, little, prefix)
        set meo_t_out to []
        if prefix then
            for each meo_t_b in [69, 120, 105, 102, 0, 0]
                set meo_t_out to push(meo_t_out, meo_t_b)
            end
        end
        if little then
            for each meo_t_b in [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0, 0, 0, 0, 0]
                set meo_t_out to push(meo_t_out, meo_t_b)
            end
        else
            for each meo_t_b in [77, 77, 0, 42, 0, 0, 0, 8, 0, 1, 1, 18, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, 0, 0, 0, 0]
                set meo_t_out to push(meo_t_out, meo_t_b)
            end
        end
        give back meo_t_out
    end
    set orientation to 1
    while orientation <= 8
        set little_plain to meo_fixture(orientation, yes, no)
        set big_plain to meo_fixture(orientation, no, no)
        set little_app1 to meo_fixture(orientation, yes, yes)
        set big_app1 to meo_fixture(orientation, no, yes)
        expect E.find_orientation(little_plain) to be orientation
        expect E.find_orientation(big_plain) to be orientation
        expect E.find_orientation(little_app1) to be orientation
        expect E.find_orientation(big_app1) to be orientation
        set orientation to orientation + 1
    end
end
test "find_orientation defaults to 1 when the orientation tag is missing"
    import media_exif_orient to E
    set little_empty to [73, 73, 42, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set big_empty to [77, 77, 0, 42, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0]
    expect E.find_orientation(little_empty) to be 1
    expect E.find_orientation(big_empty) to be 1
    set no_ifd to [73, 73, 42, 0, 0, 0, 0, 0]
    expect E.find_orientation(no_ifd) to be 1
end
test "find_orientation rejects invalid orientation values"
    import media_exif_orient to E
    to meo_value_fixture(orientation)
        give back [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0, 0, 0, 0, 0]
    end
    set invalid_values to [0, 9, 42, 255]
    for each invalid in invalid_values
        set caught to no
        set message to ""
        try
            E.find_orientation(meo_value_fixture(invalid))
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
    end
end
test "read_ifd_entry exposes the orientation entry in both byte orders"
    import media_exif_orient to E
    set little to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0]
    set little_entry to E.read_ifd_entry(little, 8, 0)
    expect little_entry.tag to be 274
    expect little_entry.type to be 3
    expect little_entry.type_name to be "SHORT"
    expect little_entry.count to be 1
    expect little_entry.value to be 6
    expect little_entry.values to be [6]
    expect little_entry.inline to be yes
    set little_header to E.parse_tiff_header(little)
    set little_entry_two to E.read_ifd_entry(little, little_header, 8, 0)
    expect little_entry_two.value to be 6
    set big to [77, 77, 0, 42, 0, 0, 0, 8, 0, 1, 1, 18, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0, 0, 0, 0]
    set big_entry to E.read_ifd_entry(big, 8, 0)
    expect big_entry.tag to be 274
    expect big_entry.type to be 3
    expect big_entry.value to be 6
end
test "apply_orientation maps all eight values to the documented transforms"
    import media_exif_orient to E
    set names to ["normal", "flip_horizontal", "rotate_180", "flip_vertical", "transpose", "rotate_90_cw", "transverse", "rotate_270_cw"]
    set rotations to [0, 0, 180, 0, 270, 90, 90, 270]
    set swaps to [no, no, no, no, yes, yes, yes, yes]
    set flips_x to [no, yes, no, no, yes, no, yes, no]
    set flips_y to [no, no, no, yes, no, no, no, no]
    set transposes to [no, no, no, no, yes, no, no, no]
    set transposes_alt to [no, no, no, no, no, no, yes, no]
    set index to 0
    while index < 8
        set orientation to index + 1
        set transform to E.apply_orientation(orientation, 800, 600)
        expect transform.orientation to be orientation
        expect transform.name to be names[index]
        expect transform.transform to be names[index]
        expect transform.rotate_degrees to be rotations[index]
        expect transform.flip_horizontal to be flips_x[index]
        expect transform.flip_vertical to be flips_y[index]
        expect transform.transpose to be transposes[index]
        expect transform.transverse to be transposes_alt[index]
        expect transform.swap_dimensions to be swaps[index]
        expect transform.source_width to be 800
        expect transform.source_height to be 600
        if swaps[index] is yes then
            expect transform.width to be 600
            expect transform.height to be 800
            expect transform.dimensions to be [600, 800]
        else
            expect transform.width to be 800
            expect transform.height to be 600
            expect transform.dimensions to be [800, 600]
        end
        set index to index + 1
    end
end
test "apply_orientation can read the value from TIFF data"
    import media_exif_orient to E
    set data to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0]
    set transform to E.apply_orientation(data, 100, 200)
    expect transform.orientation to be 6
    expect transform.name to be "rotate_90_cw"
    expect transform.width to be 200
    expect transform.height to be 100
    set no_dimensions to E.apply_orientation(2)
    expect no_dimensions.name to be "flip_horizontal"
    expect no_dimensions.width to be nothing
    expect no_dimensions.height to be nothing
end
test "swap_dimensions swaps width and height only for orientations 5 through 8"
    import media_exif_orient to E
    set orientation to 1
    while orientation <= 8
        set dims to E.swap_dimensions(800, 600, orientation)
        expect dims.orientation to be orientation
        expect dims.source_width to be 800
        expect dims.source_height to be 600
        if orientation >= 5 then
            expect dims.swapped to be yes
            expect dims.swap_dimensions to be yes
            expect dims.width to be 600
            expect dims.height to be 800
            expect dims.dimensions to be [600, 800]
        else
            expect dims.swapped to be no
            expect dims.swap_dimensions to be no
            expect dims.width to be 800
            expect dims.height to be 600
            expect dims.dimensions to be [800, 600]
        end
        set orientation to orientation + 1
    end
    set default_dims to E.swap_dimensions(640, 480)
    expect default_dims.orientation to be 1
    expect default_dims.width to be 640
    expect default_dims.height to be 480
    set orientation_first to E.swap_dimensions(6, {width: 800, height: 600})
    expect orientation_first.orientation to be 6
    expect orientation_first.width to be 600
    expect orientation_first.height to be 800
end
test "swap_dimensions rejects invalid orientations and dimensions"
    import media_exif_orient to E
    set caught to no
    set message to ""
    try
        E.swap_dimensions(800, 600, 0)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set caught to no
    set message to ""
    try
        E.swap_dimensions(800, 600, 9)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set caught to no
    set message to ""
    try
        E.swap_dimensions(-1, 600, 6)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set caught to no
    set message to ""
    try
        E.swap_dimensions(800, 1.5, 6)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
end
test "parse_tiff_header rejects truncated headers and invalid markers"
    import media_exif_orient to E
    set bad_inputs to [[], [73], [73, 73, 42], [73, 73, 42, 0, 8, 0, 0], [88, 88, 0, 42, 0, 0, 0, 8], [73, 73, 43, 0, 8, 0, 0, 0]]
    for each bad in bad_inputs
        set caught to no
        set message to ""
        try
            E.parse_tiff_header(bad)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
    end
end
test "parse_tiff_header rejects IFD offsets outside the buffer"
    import media_exif_orient to E
    set beyond_end to [73, 73, 42, 0, 232, 3, 0, 0]
    set caught to no
    set message to ""
    try
        E.parse_tiff_header(beyond_end)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set inside_header to [73, 73, 42, 0, 2, 0, 0, 0, 0, 0]
    set caught to no
    set message to ""
    try
        E.parse_tiff_header(inside_header)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
end
test "find_orientation rejects truncated IFDs and oversized entry counts"
    import media_exif_orient to E
    set truncated_entry to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3]
    set caught to no
    set message to ""
    try
        E.find_orientation(truncated_entry)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set huge_count to [73, 73, 42, 0, 8, 0, 0, 0, 255, 255, 18, 1, 3, 0]
    set caught to no
    set message to ""
    try
        E.find_orientation(huge_count)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set missing_next_offset to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0]
    set caught to no
    set message to ""
    try
        E.find_orientation(missing_next_offset)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
end
test "read_ifd_entry requires a structurally valid next-IFD pointer"
    import media_exif_orient to E
    set missing_next to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0]
    set malformed_next to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 8, 0, 0, 0]
    for each data in [missing_next, malformed_next]
        set caught to no
        set message to ""
        try
            E.read_ifd_entry(data, 8, 0)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
    end
    set missing_caught to no
    set message to ""
    try
        E.read_ifd_entry(missing_next, 8, 0)
    catch error of Runtime problem
        set missing_caught to yes
        set message to to_text(problem.message)
    end
    expect missing_caught to be yes
    expect contains(message, "next-offset field is truncated") to be yes
end
test "read_ifd_entry rejects bad indexes and external offsets outside the buffer"
    import media_exif_orient to E
    set data to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 4, 0, 2, 0, 0, 0, 244, 1, 0, 0, 0, 0, 0, 0]
    set caught to no
    set message to ""
    try
        E.read_ifd_entry(data, 8, 0)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set caught to no
    set message to ""
    try
        E.read_ifd_entry(data, 8, 1)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set caught to no
    set message to ""
    try
        E.read_ifd_entry(data, 8, -1)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
end
test "all parsers reject non-byte list entries"
    import media_exif_orient to E
    set bad_inputs to [[256], [-1], [1.5], ["x"]]
    for each bad in bad_inputs
        set caught to no
        set message to ""
        try
            E.parse_tiff_header(bad)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
    end
end
test "find_orientation rejects malformed unrelated entries consistently with read_ifd_entry"
    import media_exif_orient to E
    set data to [73, 73, 42, 0, 8, 0, 0, 0, 2, 0, 0, 1, 13, 0, 1, 0, 0, 0, 0, 0, 0, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0]
    set caught to no
    set message to ""
    try
        E.find_orientation(data)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    expect contains(message, "unsupported TIFF field type 13") to be yes
    set caught to no
    set message to ""
    try
        E.read_ifd_entry(data, 8, 0)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
end
test "all parsers reject non-byte list entries across every public entry point"
    import media_exif_orient to E
    set bad_inputs to [[256], [-1], [1.5], ["x"]]
    for each bad in bad_inputs
        set caught to no
        set message to ""
        try
            E.parse_tiff_header(bad)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
        set caught to no
        set message to ""
        try
            E.find_orientation(bad)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
        set caught to no
        set message to ""
        try
            E.read_ifd_entry(bad, 8, 0)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
        set caught to no
        set message to ""
        try
            E.apply_orientation(bad, 100, 200)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
    end
end
test "read_ifd_entry rejects IFD offset zero sentinel and accepts explicit nothing"
    import media_exif_orient to E
    set data to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0]
    set caught to no
    set message to ""
    try
        E.read_ifd_entry(data, 0, 0)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set zero_header to E.parse_tiff_header({tiff_start: 0, ifd_offset: 0, little_endian: yes})
    set caught to no
    set message to ""
    try
        E.read_ifd_entry(data, zero_header, zero_header.ifd_offset, 0)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    set entry to E.read_ifd_entry(data, 8, 0, nothing)
    expect entry.tag to be 274
    expect entry.value to be 6
end
test "swap_dimensions handles orientation-like widths deterministically and rejects ambiguous two-argument form"
    import media_exif_orient to E
    set width_first to E.swap_dimensions(2, 600, 6)
    expect width_first.orientation to be 6
    expect width_first.source_width to be 2
    expect width_first.source_height to be 600
    expect width_first.width to be 600
    expect width_first.height to be 2
    set orientation_first to E.swap_dimensions(6, {width: 800, height: 600})
    expect orientation_first.orientation to be 6
    expect orientation_first.source_width to be 800
    set caught to no
    set message to ""
    try
        E.swap_dimensions(6, 800, 600)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
    expect orientation_first.width to be 600
    set caught to no
    set message to ""
    try
        E.swap_dimensions(6, 800)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "media_exif_orient:") to be yes
end
test "read_ifd_entry rejects external value offsets pointing inside the TIFF header"
    import media_exif_orient to E
    set offset to 0
    while offset < 8
        set data to [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 3, 0, 0, 0, offset, 0, 0, 0, 0, 0, 0, 0, 6, 0, 4, 0, 5, 0]
        set caught to no
        set message to ""
        try
            E.read_ifd_entry(data, 8, 0)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
        set offset to offset + 1
    end
end
test "find_orientation rejects duplicate and conflicting orientation tags"
    import media_exif_orient to E
    set duplicate_same to [73, 73, 42, 0, 8, 0, 0, 0, 2, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0]
    set duplicate_conflict to [73, 73, 42, 0, 8, 0, 0, 0, 2, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 18, 1, 3, 0, 1, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 0]
    for each data in [duplicate_same, duplicate_conflict]
        set caught to no
        set message to ""
        try
            E.find_orientation(data)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "media_exif_orient:") to be yes
    end
end
