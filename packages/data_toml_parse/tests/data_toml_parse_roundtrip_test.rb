test "parse_toml enforces multiline quote run limits"
    import data_toml_parse as T
    set tq to "\"\"\""
    set sq to "'''"
    set valid_source to text.join(["a = " + tq + "x" + tq + "\"", "b = " + tq + "x" + tq + "\"\"", "c = " + sq + "x" + sq + "'", "d = " + sq + "x" + sq + "''"], "\n")
    set valid to T.parse_toml(valid_source)
    expect T.toml_get(valid, "a") to be "x\""
    expect T.toml_get(valid, "b") to be "x\"\""
    expect T.toml_get(valid, "c") to be "x'"
    expect T.toml_get(valid, "d") to be "x''"
    set invalid_sources to []
    set invalid_sources to push(invalid_sources, "a = " + tq + "x" + tq + tq + "\n")
    set invalid_sources to push(invalid_sources, "a = " + tq + "x" + tq + tq + "\"" + "\n")
    set invalid_sources to push(invalid_sources, "a = " + tq + "x" + tq + tq + "\"\"" + "\n")
    set invalid_sources to push(invalid_sources, "a = " + sq + "x" + sq + sq + "\n")
    set invalid_sources to push(invalid_sources, "a = " + sq + "x" + sq + sq + "'" + "\n")
    set invalid_sources to push(invalid_sources, "a = " + sq + "x" + sq + sq + "''" + "\n")
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "toml_stringify escapes C0 controls and DEL in values and keys"
    import data_toml_parse as T
    set control_codes to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 127]
    set all_ok to yes
    for each code in control_codes
        set control to "x" + bytes.text([code]) + "y"
        set rendered_value to T.toml_stringify({v: control})
        if text.index_of(rendered_value, bytes.text([code])) is not nothing then
            set all_ok to no
        end
        set value_again to T.parse_toml(rendered_value)
        if T.toml_get(value_again, "v") is not control then
            set all_ok to no
        end
        set rendered_key to T.toml_stringify(collections.namedtuple([control], [1]))
        if text.index_of(rendered_key, bytes.text([code])) is not nothing then
            set all_ok to no
        end
        set key_again to T.parse_toml(rendered_key)
        if T.toml_get(key_again, [control]) is not 1 then
            set all_ok to no
        end
    end
    expect all_ok to be yes
end

test "toml_stringify round-trips every parsed TOML value class"
    import data_toml_parse as T
    import decimal
    set cases to [
        {line: "i = 42", path: "i", value: 42, rendered: "i = 42"},
        {line: "hex = 0xDEAD_BEEF", path: "hex", value: 3735928559, rendered: "hex = 3735928559"},
        {line: "f = 1.0", path: "f", value: 1.0, rendered: "f = 1.0"},
        {line: "g = 1e3", path: "g", value: 1e3, rendered: "g = 1e3"},
        {line: "h = 6.5e2", path: "h", value: 6.5e2, rendered: "h = 6.5e2"},
        {line: "nz = -0.0", path: "nz", value: -0.0, rendered: "nz = -0.0"},
        {line: "big = 9007199254740993", path: "big", value: decimal.from_text("9007199254740993"), rendered: "big = 9007199254740993"},
        {line: "max = 9223372036854775807", path: "max", value: decimal.from_text("9223372036854775807"), rendered: "max = 9223372036854775807"},
        {line: "huge = 1e308", path: "huge", value: 1e308, rendered: "huge = 1e308"},
        {line: "enabled = true", path: "enabled", value: yes, rendered: "enabled = true"},
        {line: "title = \"TOML\"", path: "title", value: "TOML", rendered: "title = \"TOML\""},
        {line: "literal = 'raw\\path'", path: "literal", value: "raw\\path", rendered: "literal = \"raw\\\\path\""},
        {line: "local_date = 1979-05-27", path: "local_date", value: "1979-05-27", rendered: "local_date = 1979-05-27"},
        {line: "local_time = 07:32:00.123456", path: "local_time", value: "07:32:00.123456", rendered: "local_time = 07:32:00.123456"},
        {line: "local_datetime = 1979-05-27 07:32:00.999999", path: "local_datetime", value: "1979-05-27 07:32:00.999999", rendered: "local_datetime = 1979-05-27 07:32:00.999999"},
        {line: "offset_datetime = 1979-05-27T07:32:00-07:00", path: "offset_datetime", value: "1979-05-27T07:32:00-07:00", rendered: "offset_datetime = 1979-05-27T07:32:00-07:00"},
        {line: "date_string = \"1979-05-27\"", path: "date_string", value: "1979-05-27", rendered: "date_string = \"1979-05-27\""},
        {line: "inf_string = \"inf\"", path: "inf_string", value: "inf", rendered: "inf_string = \"inf\""},
        {line: "neg_inf_string = \"-inf\"", path: "neg_inf_string", value: "-inf", rendered: "neg_inf_string = \"-inf\""},
        {line: "nan_string = \"nan\"", path: "nan_string", value: "nan", rendered: "nan_string = \"nan\""},
        {line: "pos_inf = inf", path: "pos_inf", value: "inf", rendered: "pos_inf = inf"},
        {line: "neg_inf = -inf", path: "neg_inf", value: "-inf", rendered: "neg_inf = -inf"},
        {line: "notnum = nan", path: "notnum", value: "nan", rendered: "notnum = nan"},
        {line: "mixed = [1.0, 1e3, 1979-05-27, \"1979-05-27\", inf, \"inf\", -0.0]", path: "mixed", value: [1.0, 1e3, "1979-05-27", "1979-05-27", "inf", "inf", -0.0], rendered: "mixed = [1.0, 1e3, 1979-05-27, \"1979-05-27\", inf, \"inf\", -0.0]"},
        {line: "inline = { date = 1979-05-27, text = \"1979-05-27\", f = 1.0 }", path: "inline", value: {date: "1979-05-27", text: "1979-05-27", f: 1.0}, rendered: "[inline]"}
    ]
    set lines to []
    for each item in cases
        set lines to push(lines, item.line)
    end
    set doc to T.parse_toml(text.join(lines, "\n"))
    set rendered to T.toml_stringify(doc)
    set again to T.parse_toml(rendered)
    set all_ok to yes
    for each item in cases
        if T.toml_get(doc, item.path) is not item.value then
            set all_ok to no
        end
        if T.toml_get(again, item.path) is not item.value then
            set all_ok to no
        end
        if text.index_of(rendered, item.rendered) is nothing then
            set all_ok to no
        end
    end
    expect all_ok to be yes
    expect T.toml_stringify(again) to be rendered
end

test "toml_stringify rejects nothing values instead of inventing an empty string"
    import data_toml_parse as T
    set rejected to no
    try
        T.toml_stringify({a: nothing})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
