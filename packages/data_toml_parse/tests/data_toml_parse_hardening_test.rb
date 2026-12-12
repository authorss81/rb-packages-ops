test "parse_toml handles every supported string escape form"
    import data_toml_parse as T
    set source to text.join(["b = \"\\b\"", "t = \"\\t\"", "n = \"\\n\"", "f = \"\\f\"", "r = \"\\r\"", "quote = \"\\\"\"", "slash = \"\\\\\"", "small = \"\\u00E9\"", "big = \"\\U0001F600\"", "nul = \"\\u0000\"", ""], "\n")
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "b") to be bytes.text([8])
    expect T.toml_get(doc, "t") to be bytes.text([9])
    expect T.toml_get(doc, "n") to be bytes.text([10])
    expect T.toml_get(doc, "f") to be bytes.text([12])
    expect T.toml_get(doc, "r") to be bytes.text([13])
    expect T.toml_get(doc, "quote") to be "\""
    expect T.toml_get(doc, "slash") to be "\\"
    expect T.toml_get(doc, "small") to be "é"
    expect T.toml_get(doc, "big") to be "😀"
    expect T.toml_get(doc, "nul") to be bytes.text([0])
end

test "parse_toml validates unicode escape boundaries"
    import data_toml_parse as T
    set valid to T.parse_toml("low = \"\\uD7FF\"\nhigh = \"\\uE000\"\nmax = \"\\U0010FFFF\"\n")
    expect length(T.toml_get(valid, "low")) to be 1
    expect length(T.toml_get(valid, "high")) to be 1
    expect length(T.toml_get(valid, "max")) to be 1
    set invalid_sources to ["a = \"\\uD800\"\n", "a = \"\\uDFFF\"\n", "a = \"\\uDBFF\"\n", "a = \"\\U00110000\"\n", "a = \"\\UFFFFFFFF\"\n", "a = \"\\u123\"\n", "a = \"\\u12G4\"\n", "a = \"\\U0001F60\"\n", "a = \"\\u\"\n", "a = \"\\U\"\n"]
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

test "parse_toml trims multiline openers and handles quote runs"
    import data_toml_parse as T
    set tq to "\"\"\""
    set sq to "'''"
    set source to text.join(["a = " + tq, "immediate" + tq, "b = " + tq + "one \" two" + tq, "c = " + tq + "x" + tq + "\"", "d = " + tq + "x" + tq + "\"\"", "e = " + sq, "raw ' text" + sq, "f = " + sq + "x" + sq + "'", "g = " + sq + "x" + sq + "''"], "\n")
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "a") to be "immediate"
    expect T.toml_get(doc, "b") to be "one \" two"
    expect T.toml_get(doc, "c") to be "x\""
    expect T.toml_get(doc, "d") to be "x\"\""
    expect T.toml_get(doc, "e") to be "raw ' text"
    expect T.toml_get(doc, "f") to be "x'"
    expect T.toml_get(doc, "g") to be "x''"
end

test "parse_toml rejects multiline delimiter overruns"
    import data_toml_parse as T
    set tq to "\"\"\""
    set sq to "'''"
    set invalid_sources to ["a = " + tq + "x" + tq + tq + "\n", "a = " + tq + "x" + tq + tq + "\"\n", "a = " + tq + "x" + tq + tq + "\"\"\n", "a = " + sq + "x" + sq + sq + "\n", "a = " + sq + "x" + sq + sq + "'\n", "a = " + sq + "x" + sq + sq + "''\n"]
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

test "parse_toml validates calendar and clock boundaries"
    import data_toml_parse as T
    set valid to T.parse_toml(text.join(["first = 0001-01-01", "last = 9999-12-31", "leap2000 = 2000-02-29", "leap2024 = 2024-02-29", "midnight = 00:00:00", "endclock = 23:59:59", "edgeoffset = 1979-05-27T07:32:00+23:59", "lower = 1979-05-27t07:32:00z", "space = 1979-05-27 07:32:00", ""], "\n"))
    expect T.toml_get(valid, "first") to be "0001-01-01"
    expect T.toml_get(valid, "last") to be "9999-12-31"
    expect T.toml_get(valid, "leap2000") to be "2000-02-29"
    expect T.toml_get(valid, "leap2024") to be "2024-02-29"
    expect T.toml_get(valid, "midnight") to be "00:00:00"
    expect T.toml_get(valid, "endclock") to be "23:59:59"
    expect T.toml_get(valid, "edgeoffset") to be "1979-05-27T07:32:00+23:59"
    expect T.toml_get(valid, "lower") to be "1979-05-27t07:32:00z"
    expect T.toml_get(valid, "space") to be "1979-05-27 07:32:00"
    set invalid_sources to ["a = 1979-02-29\n", "a = 1900-02-29\n", "a = 2100-02-29\n", "a = 2000-02-30\n", "a = 0000-01-01\n", "a = 1979-00-01\n", "a = 1979-13-01\n", "a = 1979-01-00\n", "a = 24:00:00\n", "a = 23:60:00\n", "a = 23:59:60\n", "a = 23:59\n", "a = 1979-05-27T07:32:00+24:00\n", "a = 1979-05-27T07:32:00+07\n"]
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

test "parse_toml accepts narrow numeric forms and rejects malformed ones"
    import data_toml_parse as T
    set valid to T.parse_toml(text.join(["plus_zero = +0", "minus_zero = -0", "zero_exp = 0e0", "neg_zero_float = -0.0", "under = 1_000_000", "hex_under = 0xdead_BEEF", "oct = 0o777", "bin = 0b1010", "exp_plus = 5e+22", "exp_neg = 6.626e-34", "frac_under = 224_617.445_991_228", ""], "\n"))
    expect T.toml_get(valid, "plus_zero") to be 0
    expect T.toml_get(valid, "minus_zero") to be 0
    expect T.toml_get(valid, "zero_exp") to be 0
    expect T.toml_get(valid, "under") to be 1000000
    expect T.toml_get(valid, "hex_under") to be 3735928559
    expect T.toml_get(valid, "oct") to be 511
    expect T.toml_get(valid, "bin") to be 10
    expect T.toml_get(valid, "exp_plus") to be 5e22
    set invalid_sources to ["a = 01\n", "a = +01\n", "a = -01\n", "a = 1__2\n", "a = 0x_1\n", "a = 0x1_\n", "a = 0b2\n", "a = 0o8\n", "a = 1e\n", "a = 1e+\n", "a = 1e-\n", "a = 1.2.3\n", "a = .5\n", "a = 5.\n", "a = 0x\n", "a = +0x1\n", "a = -0b1\n", "a = 1_\n", "a = _1\n", "a = +_1\n", "a = 1_e2\n", "a = 1e_2\n", "a = 1e2_\n", "a = 0e\n", "a = inf_\n", "a = nanx\n"]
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

test "parse_toml enforces key and table header grammar"
    import data_toml_parse as T
    set doc to T.parse_toml(text.join(["1234 = \"numeric\"", "true = \"keyword\"", "1979-05-27 = \"date-like\"", "\"quoted.key\" = \"quoted\"", "'literal key' = 1", "\"\" = \"empty\"", "a . b . c = 2", ""], "\n"))
    expect T.toml_get(doc, "1234") to be "numeric"
    expect T.toml_get(doc, "true") to be "keyword"
    expect T.toml_get(doc, "1979-05-27") to be "date-like"
    expect T.toml_get(doc, ["quoted.key"]) to be "quoted"
    expect T.toml_get(doc, ["literal key"]) to be 1
    expect T.toml_get(doc, [""]) to be "empty"
    expect T.toml_get(doc, "a.b.c") to be 2
    set invalid_sources to ["café = 1\n", "a..b = 1\n", ".a = 1\n", "a. = 1\n", "\"\"\"key\"\"\" = 1\n", "'''key''' = 1\n", "\"a\nb\" = 1\n", "[]\n", "[[]]\n", "[a]]\n", "[[a]\nx = 1\n", "[a\n", "[a\nb]\n", "a b = 1\n", "a = 1 b = 2\n"]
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

test "parse_toml rejects conflicting table and array definitions"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set inline to "a = " + lb + " b = 1 " + rb + "\n"
    set invalid_sources to [text.join(["[a]", "x = 1", "[a]", "y = 2", ""], "\n"), text.join(["[a]", "x = 1", "[[a]]", "y = 2", ""], "\n"), "a = 1\n[a]\n", "a.b = 1\n[a]\n", "a = 1\n[[a]]\n", "a = [1]\n[[a]]\n", "a = []\n[[a]]\n", "[[a]]\nx = 1\n[a]\ny = 2\n", text.join(["[a.b]", "x = 1", "[a.b]", "y = 2", ""], "\n"), inline + "a.c = 2\n", inline + "[a.c]\nd = 2\n", "a = " + lb + " b = " + lb + " c = 1 " + rb + ", b.d = 2 " + rb + "\n", "a = [1]\na.b = 2\n", "[[tab.arr]]\n[tab]\narr.val1 = 1\n", "[[a.b]]\n[a]\nb.y = 2\n"]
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
    set valid to T.parse_toml(text.join(["[a.b]", "c.d = 1", "[a]", "e = 2", "[a.b.e]", "f = 3", ""], "\n"))
    expect T.toml_get(valid, "a.b.c.d") to be 1
    expect T.toml_get(valid, "a.e") to be 2
    expect T.toml_get(valid, "a.b.e.f") to be 3
end

test "parse_toml enforces inline table and array separators"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set invalid_sources to ["a = " + lb + " b = 1, " + rb + "\n", "a = " + lb + " b = 1,\n c = 2 " + rb + "\n", "a = " + lb + " b = 1\n " + rb + "\n", "a = " + lb + " b = 1 # comment\n " + rb + "\n", "a = " + lb + " b = 1 c = 2 " + rb + "\n", "a = " + lb + " b = 1, b = 2 " + rb + "\n", "a = [1,,2]\n", "a = [,1]\n", "a = [1 2]\n", "a = [1,\n", "a = [1, 2\n", "a = " + lb + " b = " + rb + "\n"]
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
    set valid to T.parse_toml("a = [1, 2,]\nb = " + lb + " x = 1, y = " + lb + " z = 2 " + rb + " " + rb + "\nc = [\n 1, # one\n 2,\n]\n")
    expect T.toml_get(valid, "a") to be [1, 2]
    expect T.toml_get(valid, "b.y.z") to be 2
    expect T.toml_get(valid, "c") to be [1, 2]
end

test "parse_toml rejects malformed comment and whitespace bytes"
    import data_toml_parse as T
    set valid to T.parse_toml("# tab\there café 😀\na = 1\r\n[b]\r\nc = 2\r\n")
    expect T.toml_get(valid, "a") to be 1
    expect T.toml_get(valid, "b.c") to be 2
    set invalid_sources to []
    for each code in [0, 7, 8, 11, 12, 27, 31, 127]
        set invalid_sources to push(invalid_sources, "a = 1 #" + bytes.text([code]) + "x\n")
    end
    set invalid_sources to push(invalid_sources, "a = 1\rb = 2\n")
    set invalid_sources to push(invalid_sources, "a = 1" + bytes.text([12]) + "\n")
    set invalid_sources to push(invalid_sources, "a = 1\n" + bytes.text([11]) + "\n")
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

test "parse_toml reports the failing line and column"
    import data_toml_parse as T
    set message to ""
    try
        T.parse_toml("a = 1\nb =\n")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "data_toml_parse:") to be yes
    expect contains(message, "line 2") to be yes

    set header_message to ""
    try
        T.parse_toml("ok = 1\n[bad\n")
    catch error of Runtime failure
        set header_message to failure.message
    end
    expect contains(header_message, "line 2") to be yes

    set non_text_message to ""
    try
        T.parse_toml(42)
    catch error of Runtime failure
        set non_text_message to failure.message
    end
    expect contains(non_text_message, "parse_toml expects text") to be yes
    expect contains(non_text_message, "line ") to be no
end

test "parse_toml rejects truncation inside every token class"
    import data_toml_parse as T
    set tq to "\"\"\""
    set lb to "{"
    set rb to "}"
    set invalid_sources to ["a = \"unterminated", "a = 'unterminated", "a = " + tq + "unterminated", "a = '''unterminated", "a = \"bad\\", "a = \"bad\\u12", "a = [1, 2", "a = " + lb + " b = 1", "a = 1979-05-27T", "a = 0x", "[a", "[[a]", "a = 1 \\", "a = \"\"\"x\\"]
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

test "parse_toml handles prefixes of a complex document without failing unexpectedly"
    import data_toml_parse as T
    set tq to "\"\"\""
    set lb to "{"
    set rb to "}"
    set inline_source to "inline = " + lb + " x = 1, y = " + lb + " z = 2 " + rb + " " + rb
    set source to text.join(["title = \"demo\"", "[server]", "host = \"localhost\"", "port = 8080", "tags = [\"a\", \"b\",] # inline list", inline_source, "[[items]]", "name = \"first\"", "[[items]]", "name = \"second\"", "note = " + tq, "line one", "line two" + tq, ""], "\n")
    set full to T.parse_toml(source)
    expect T.toml_get(full, "items.1.name") to be "second"
    set prefix to ""
    set index to 0
    set completed to yes
    while index is less than length(source)
        set prefix to prefix + text.slice(source, index, 1)
        try
            T.parse_toml(prefix)
        catch problem
            set completed to yes
        end
        set index to index + 1
    end
    expect completed to be yes
end

test "public API handles odd paths and values without crashing"
    import data_toml_parse as T
    set doc to T.parse_toml("[a]\nb = 1\nc = [10, 20]\nd.e = \"deep\"\n[\"x.y\"]\nz = 5\n")
    expect T.toml_get(doc, "a.c.0") to be 10
    expect T.toml_get(doc, "a.c.1") to be 20
    expect T.toml_get(doc, "a.c.2", "missing") to be "missing"
    expect T.toml_get(doc, "a.c.-1", "missing") to be "missing"
    expect T.toml_get(doc, ["a", "c", 0]) to be 10
    expect T.toml_get(doc, ["a", "c", 5], "missing") to be "missing"
    expect T.toml_get(doc, [], "unused") is not nothing to be yes
    expect is_record(T.toml_get(doc, "x.y")) to be yes
    expect T.toml_get(doc, ["x.y", "z"]) to be 5
    expect T.toml_get(doc, ["a", "b"]) to be 1
    expect T.toml_get(nothing, "a", 7) to be 7
    expect T.toml_get([1, 2], 0, 7) to be 7
    expect T.toml_table_keys(doc, "") to be ["a", "x.y"]
    expect T.toml_table_keys(doc, []) to be ["a", "x.y"]
    expect T.toml_table_keys(doc, ["a", "c"]) to be []
    expect T.toml_table_keys(doc, 42) to be ["a", "x.y"]
    set rejected to no
    try
        T.toml_stringify({a: [1, nothing]})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected_nested to no
    try
        T.toml_stringify({a: {b: nothing}})
    catch problem
        set rejected_nested to yes
    end
    expect rejected_nested to be yes
    expect T.toml_stringify({}) to be ""
end
