test "parse_toml reads scalar values and comments"
    import data_toml_parse as T
    set doc to T.parse_toml("# a comment\ntitle = \"TOML\"\ncount = 42\nratio = 1.5\nenabled = true\noff = false\n")
    expect T.toml_get(doc, "title") to be "TOML"
    expect T.toml_get(doc, "count") to be 42
    expect T.toml_get(doc, "ratio") to be 1.5
    expect T.toml_get(doc, "enabled") to be yes
    expect T.toml_get(doc, "off") to be no
end

test "parse_toml reads tables, dotted tables and table keys"
    import data_toml_parse as T
    set source to "name = \"root\"\n[database]\nserver = \"192.168.1.1\"\nports = [8001, 8001, 8002]\n[servers.alpha]\nip = \"10.0.0.1\"\n[servers.beta]\nip = \"10.0.0.2\"\n"
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "name") to be "root"
    expect T.toml_get(doc, "database.server") to be "192.168.1.1"
    expect T.toml_get(doc, "database.ports") to be [8001, 8001, 8002]
    expect T.toml_get(doc, "servers.alpha.ip") to be "10.0.0.1"
    expect T.toml_get(doc, "servers.beta.ip") to be "10.0.0.2"
    expect T.toml_table_keys(doc) to be ["name", "database", "servers"]
    expect T.toml_table_keys(doc, "database") to be ["server", "ports"]
    expect T.toml_table_keys(doc, ["servers", "alpha"]) to be ["ip"]
end

test "parse_toml reads dotted keys and quoted keys"
    import data_toml_parse as T
    set doc to T.parse_toml("physical.color = \"orange\"\nphysical.shape = \"round\"\n\"key.with.dot\" = 7\n\"\" = \"empty\"\n")
    expect T.toml_get(doc, "physical.color") to be "orange"
    expect T.toml_get(doc, "physical.shape") to be "round"
    expect T.toml_get(doc, "key.with.dot") to be 7
    expect T.toml_get(doc, ["key.with.dot"]) to be 7
    expect T.toml_get(doc, [""]) to be "empty"
end

test "parse_toml reads basic, literal, multiline and unicode strings"
    import data_toml_parse as T
    set source to text.join(["basic = \"a\\tb\\nc\"", "literal = 'raw\\path'", "unicode = \"caf\\u00E9 \\U0001F600\"", "multi = \"\"\"", "first", "second\"\"\"", ""], "\n")
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "basic") to be "a\tb\nc"
    expect T.toml_get(doc, "literal") to be "raw\\path"
    expect T.toml_get(doc, "unicode") to be "café 😀"
    expect T.toml_get(doc, "multi") to be "first\nsecond"
end

test "parse_toml reads arrays, nested arrays and inline tables"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set source to "numbers = [1, 2, 3,]\nnested = [[1, 2], [3, 4]]\nempty = []\ninline = " + lb + " name = \"x\", point = " + lb + " x = 1, y = 2 " + rb + " " + rb + "\n"
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "numbers") to be [1, 2, 3]
    expect T.toml_get(doc, "nested") to be [[1, 2], [3, 4]]
    expect T.toml_get(doc, "empty") to be []
    expect T.toml_get(doc, "inline.name") to be "x"
    expect T.toml_get(doc, "inline.point.x") to be 1
    expect T.toml_get(doc, "inline.point.y") to be 2
end

test "parse_toml reads inline tables with dotted keys"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set doc to T.parse_toml("dotted = " + lb + " a.b = 3, a.c = 4 " + rb + "\n")
    expect T.toml_get(doc, "dotted.a.b") to be 3
    expect T.toml_get(doc, "dotted.a.c") to be 4
end

test "parse_toml reads arrays of tables and subtables of the last element"
    import data_toml_parse as T
    set source to "[[products]]\nname = \"Hammer\"\nsku = 738594937\n[[products]]\nname = \"Nail\"\nsku = 284758393\n[products.meta]\nkind = \"fastener\"\n"
    set doc to T.parse_toml(source)
    expect length(T.toml_get(doc, "products")) to be 2
    expect T.toml_get(doc, "products.0.name") to be "Hammer"
    expect T.toml_get(doc, "products.1.name") to be "Nail"
    expect T.toml_get(doc, "products.1.sku") to be 284758393
    expect T.toml_get(doc, "products.1.meta.kind") to be "fastener"
end

test "parse_toml reads nested array tables under the last parent element"
    import data_toml_parse as T
    set source to "[[fruits]]\nname = \"apple\"\n[[fruits.varieties]]\nname = \"red delicious\"\n[[fruits.varieties]]\nname = \"granny smith\"\n[[fruits]]\nname = \"banana\"\n[[fruits.varieties]]\nname = \"plantain\"\n"
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, ["fruits", 0, "varieties", 0, "name"]) to be "red delicious"
    expect T.toml_get(doc, ["fruits", 0, "varieties", 1, "name"]) to be "granny smith"
    expect T.toml_get(doc, ["fruits", 1, "varieties", 0, "name"]) to be "plantain"
end

test "parse_toml reads integer bases, signs, underscores and floats"
    import data_toml_parse as T
    set source to "hex = 0xDEAD_BEEF\noct = 0o755\nbin = 0b1101\nneg = -42\nplus = +7\nbig = 1_000_000\nflt = 6.5e2\n"
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "hex") to be 3735928559
    expect T.toml_get(doc, "oct") to be 493
    expect T.toml_get(doc, "bin") to be 13
    expect T.toml_get(doc, "neg") to be -42
    expect T.toml_get(doc, "plus") to be 7
    expect T.toml_get(doc, "big") to be 1000000
    expect T.toml_get(doc, "flt") to be 650
end

test "parse_toml preserves dates and times as text"
    import data_toml_parse as T
    set source to "offset = 1979-05-27T07:32:00Z\nlocal_date = 1979-05-27\nlocal_time = 07:32:00\nlocal_datetime = 1979-05-27 07:32:00.999999\n"
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "offset") to be "1979-05-27T07:32:00Z"
    expect T.toml_get(doc, "local_date") to be "1979-05-27"
    expect T.toml_get(doc, "local_time") to be "07:32:00"
    expect T.toml_get(doc, "local_datetime") to be "1979-05-27 07:32:00.999999"
end

test "parse_toml accepts CRLF, empty documents and comments only"
    import data_toml_parse as T
    set doc to T.parse_toml("a = 1\r\n[b]\r\nc = 2\r\n")
    expect T.toml_get(doc, "a") to be 1
    expect T.toml_get(doc, "b.c") to be 2
    expect T.parse_toml("") to be {}
    expect T.parse_toml("# only a comment\n\n") to be {}
    set bom_doc to T.parse_toml(bytes.text([239, 187, 191]) + "bom = 1\n")
    expect T.toml_get(bom_doc, "bom") to be 1
end

test "parse_toml accepts comments inside arrays"
    import data_toml_parse as T
    set doc to T.parse_toml("b = [1, # one\n 2, # two\n 3]\n")
    expect T.toml_get(doc, "b") to be [1, 2, 3]
end

test "toml_get supports fallbacks and missing paths"
    import data_toml_parse as T
    set doc to T.parse_toml("[server]\nhost = \"localhost\"\n")
    expect T.toml_get(doc, "missing") is nothing to be yes
    expect T.toml_get(doc, "missing", "fallback") to be "fallback"
    expect T.toml_get(doc, "server.missing", 0) to be 0
    expect T.toml_get(doc, ["server", "host"]) to be "localhost"
    expect T.toml_get(doc, 42, "fallback") to be "fallback"
    expect T.toml_get("not a record", "x") is nothing to be yes
end

test "toml_table_keys returns empty lists for missing and non-table paths"
    import data_toml_parse as T
    set doc to T.parse_toml("[server]\nhost = \"localhost\"\nport = 8080\n")
    expect T.toml_table_keys(doc) to be ["server"]
    expect T.toml_table_keys(doc, "missing") to be []
    expect T.toml_table_keys(doc, "server.host") to be []
    expect T.toml_table_keys({}) to be []
end

test "toml_stringify writes stable scalar and table output"
    import data_toml_parse as T
    set doc to T.parse_toml("name = \"demo\"\n[server]\nhost = \"localhost\"\nport = 8080\n")
    expect T.toml_stringify(doc) to be "name = \"demo\"\n\n[server]\nhost = \"localhost\"\nport = 8080"
end

test "toml_stringify writes arrays, inline tables and array tables"
    import data_toml_parse as T
    set doc to T.parse_toml("numbers = [1, 2]\n[[items]]\nname = \"first\"\n[[items]]\nname = \"second\"\n")
    expect T.toml_stringify(doc) to be "numbers = [1, 2]\n\n[[items]]\nname = \"first\"\n\n[[items]]\nname = \"second\""
end

test "toml_stringify round-trips a parsed document"
    import data_toml_parse as T
    set source to "title = \"demo\"\n[server]\nhost = \"localhost\"\nport = 8080\n[[items]]\nname = \"first\"\n[[items]]\nname = \"second\"\n"
    set original to T.parse_toml(source)
    set again to T.parse_toml(T.toml_stringify(original))
    expect T.toml_get(again, "title") to be "demo"
    expect T.toml_get(again, "server.host") to be "localhost"
    expect T.toml_get(again, "server.port") to be 8080
    expect T.toml_get(again, "items.0.name") to be "first"
    expect T.toml_get(again, "items.1.name") to be "second"
end

test "parse_toml refuses duplicate keys"
    import data_toml_parse as T
    set caught to no
    set caught_message to ""
    try
        T.parse_toml("a = 1\na = 2\n")
    catch error of Runtime failure
        set caught to yes
        set caught_message to failure.message
    end
    expect caught to be yes
    expect contains(caught_message, "duplicate TOML key") to be yes

    set duplicate_table to no
    set table_message to ""
    try
        T.parse_toml("[a]\nx = 1\n[a]\ny = 2\n")
    catch error of Runtime failure
        set duplicate_table to yes
        set table_message to failure.message
    end
    expect duplicate_table to be yes
    expect contains(table_message, "table is defined more than once") to be yes
    // Failed parses release all parser state for the next public call.
    expect T.toml_get(T.parse_toml("ok = 7\n"), "ok") to be 7
    expect T.toml_stringify({ok: 7}) to be "ok = 7"
end

test "parse_toml refuses malformed documents"
    import data_toml_parse as T
    set cases to [
        ["a = \"unterminated", "unterminated basic string"],
        ["a = \"bad\\q\"", "invalid escape sequence"],
        ["a = 0x\n", "based integer needs at least one digit"],
        ["a =\n", "a TOML key needs a value"],
        ["a = [1, 2\n", "unterminated array"],
        [42, "parse_toml expects text"]
    ]
    for each case_pair in cases
        set rejected to no
        set message to ""
        try
            T.parse_toml(case_pair[0])
        catch error of Runtime failure
            set rejected to yes
            set message to failure.message
        end
        expect rejected to be yes
        expect contains(message, "data_toml_parse:") to be yes
        expect contains(message, case_pair[1]) to be yes
        // Every malformed parse leaves the public API usable.
        expect T.toml_get(T.parse_toml("ok = 1\n"), "ok") to be 1
        expect T.toml_stringify({ok: 1}) to be "ok = 1"
    end
end

test "parse_toml rejects array tables that extend static arrays"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set invalid_sources to ["a = [1, 2]\n[[a]]\nx = 3\n", "a = []\n[[a]]\n", "a = [" + lb + " x = 1 " + rb + "]\n[[a]]\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        set message to ""
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
            set message to failure.message
        end
        if rejected is no or not contains(message, "data_toml_parse:") then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    expect T.toml_get(T.parse_toml("ok = 3\n"), "ok") to be 3
    set valid to T.parse_toml("[[a]]\nx = 1\n[[a]]\nx = 2\n")
    expect T.toml_get(valid, "a.1.x") to be 2
end

test "parse_toml validates date, time and offset ranges"
    import data_toml_parse as T
    set invalid_sources to ["a = 0000-01-01\n", "a = 1979-99-99\n", "a = 1979-02-31\n", "a = 1999-02-29\n", "a = 99:99:99\n", "a = 1979-05-27T25:00:00Z\n", "a = 1979-05-27T07:32:00+99:99\n", "a = 1979-05-27T07:32:00+1\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        set message to ""
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
            set message to failure.message
        end
        expect rejected to be yes
        expect contains(message, "data_toml_parse:") to be yes
        expect length(message) is greater than 0 to be yes
    end
    expect all_rejected to be yes
    set valid to T.parse_toml("leap = 2000-02-29\nleap2 = 2024-02-29\noffset = 1979-05-27T07:32:00-07:00\nfrac = 07:32:00.123456\nlower = 1979-05-27t07:32:00z\n")
    expect T.toml_get(valid, "leap") to be "2000-02-29"
    expect T.toml_get(valid, "offset") to be "1979-05-27T07:32:00-07:00"
    expect T.toml_get(valid, "frac") to be "07:32:00.123456"
    expect T.toml_get(valid, "lower") to be "1979-05-27t07:32:00z"
    expect T.toml_get(T.parse_toml("ok = 2\n"), "ok") to be 2
end

test "parse_toml rejects redeclaring dotted and inline namespaces"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set inline to "a = " + lb + " b = 1 " + rb + "\n"
    set nested_inline to "a = " + lb + " b = " + lb + " c = 1 " + rb + " " + rb + "\n"
    set invalid_sources to ["a.b = 1\n[a]\n", "[a]\nb.c = 1\n[a.b]\n", "[a.b]\nc.d = 1\n[a.b.c]\ne = 2\n", "[a.b]\nx = 1\n[a]\nb.c = 2\n", inline + "a.c = 2\n", inline + "[a.c]\nd = 2\n", "a = " + lb + " b = " + lb + " c = 1 " + rb + ", b.d = 2 " + rb + "\n", nested_inline + "a.b.d = 2\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        set message to ""
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
            set message to failure.message
        end
        if rejected is no or not contains(message, "data_toml_parse:") then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    expect T.toml_get(T.parse_toml("ok = 4\n"), "ok") to be 4
    set valid to T.parse_toml("[fruit]\napple.color = \"red\"\n[fruit.apple.texture]\nsmooth = true\n")
    expect T.toml_get(valid, "fruit.apple.color") to be "red"
    expect T.toml_get(valid, "fruit.apple.texture.smooth") to be yes
    set siblings to T.parse_toml("physical.color = \"orange\"\nphysical.shape = \"round\"\n")
    expect T.toml_get(siblings, "physical.color") to be "orange"
    expect T.toml_get(siblings, "physical.shape") to be "round"
    set super_table to T.parse_toml("[a.b]\nc.d = 1\n[a]\ne = 2\n")
    expect T.toml_get(super_table, "a.b.c.d") to be 1
    expect T.toml_get(super_table, "a.e") to be 2
end

test "parse_toml enforces single-line inline table grammar"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set invalid_sources to ["a = " + lb + " b = 1,\n c = 2 " + rb + "\n", "a = " + lb + " b = 1\n " + rb + "\n", "a = " + lb + " b = 1, " + rb + "\n", "a = " + lb + " b = 1 # comment\n " + rb + "\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set valid to T.parse_toml("a = " + lb + " b = 1, c = " + lb + " d = 2 " + rb + " " + rb + "\n")
    expect T.toml_get(valid, "a.c.d") to be 2
end

test "parse_toml enforces based integer prefixes and special float serialization"
    import data_toml_parse as T
    set invalid_sources to ["a = +0x10\n", "a = -0x10\n", "a = 0X10\n", "a = 0O10\n", "a = 0B10\n", "a = 0xG\n", "a = 0b2\n", "a = 0o8\n", "a = 0x_1\n", "a = 0x1_\n", "a = 1__0\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set doc to T.parse_toml("pos = inf\nneg = -inf\nnotnum = nan\nhex = 0xDEAD_BEEF\n")
    expect T.toml_get(doc, "pos") to be "inf"
    expect T.toml_get(doc, "neg") to be "-inf"
    expect T.toml_get(doc, "notnum") to be "nan"
    expect T.toml_get(doc, "hex") to be 3735928559
    expect T.toml_stringify(doc) to be "pos = inf\nneg = -inf\nnotnum = nan\nhex = 3735928559"
    set again to T.parse_toml(T.toml_stringify(doc))
    expect T.toml_get(again, "pos") to be "inf"
    expect T.toml_get(again, "notnum") to be "nan"
end

test "parse_toml rejects raw control characters in strings"
    import data_toml_parse as T
    set invalid_sources to ["a = \"x" + bytes.text([1]) + "y\"\n", "a = 'x" + bytes.text([7]) + "y'\n", "a = \"\"\"x" + bytes.text([11]) + "y\"\"\"\n", "a = '''x" + bytes.text([31]) + "y'''\n", "a = \"x" + bytes.text([127]) + "y\"\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set valid to T.parse_toml("a = \"x" + bytes.text([9]) + "y\"\n")
    expect T.toml_get(valid, "a") to be "x\ty"
end

test "toml_table_keys resolves literal dotted table keys"
    import data_toml_parse as T
    set doc to T.parse_toml("[\"a.b\"]\nx = 1\n[\"a.b\".c]\ny = 2\n")
    expect T.toml_table_keys(doc, "a.b") to be ["x", "c"]
    expect T.toml_table_keys(doc, ["a.b"]) to be ["x", "c"]
    expect T.toml_table_keys(doc, ["a.b", "c"]) to be ["y"]
    expect T.toml_get(doc, ["a.b", "c", "y"]) to be 2
end

test "parse_toml handles empty strings, bad unicode, bad headers and lone CR"
    import data_toml_parse as T
    set empties to T.parse_toml("empty_basic = \"\"\nempty_literal = ''\n")
    expect T.toml_get(empties, "empty_basic") to be ""
    expect T.toml_get(empties, "empty_literal") to be ""
    set invalid_sources to ["a = \"\\uD800\"\n", "a = \"\\U00110000\"\n", "a = \"\\uZZZZ\"\n", "[a\n", "[]\n", "[[a]\nx = 1\n", "[a]]\n", "a = 1\rb = 2\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "toml_stringify rejects non-record values"
    import data_toml_parse as T
    set rejected to no
    set message to ""
    try
        T.toml_stringify([1, 2])
    catch error of Runtime failure
        set rejected to yes
        set message to failure.message
    end
    expect rejected to be yes
    expect contains(message, "toml_stringify expects a table record") to be yes
    expect T.toml_stringify({ok: 2}) to be "ok = 2"
    expect T.toml_get(T.parse_toml("ok = 2\n"), "ok") to be 2
end

test "parse_toml enforces comment character rules"
    import data_toml_parse as T
    set valid to T.parse_toml("a = 1 # tab\there and café 😀\n")
    expect T.toml_get(valid, "a") to be 1
    set invalid_sources to []
    for each code in [0, 7, 8, 11, 12, 27, 31, 127]
        set invalid_sources to push(invalid_sources, "a = 1 #" + bytes.text([code]) + "x\n")
    end
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        set message to ""
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
            set message to failure.message
        end
        if rejected is no or not contains(message, "a comment cannot contain a raw control character") then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    expect T.toml_get(T.parse_toml("ok = 5\n"), "ok") to be 5
end

test "parse_toml handles multiline line continuations and CRLF normalization"
    import data_toml_parse as T
    set bs to "\\"
    set lf_source to "a = \"\"\"x" + bs + "\n   y" + bs + "\n\n\t z\"\"\"\n"
    set doc to T.parse_toml(lf_source)
    expect T.toml_get(doc, "a") to be "xyz"
    set crlf_source to "a = \"\"\"x" + bs + "\r\n\t y\"\"\"\r\n"
    set crlf_doc to T.parse_toml(crlf_source)
    expect T.toml_get(crlf_doc, "a") to be "xy"
    set normalized to T.parse_toml("a = \"\"\"line1\r\nline2\"\"\"\r\n")
    expect T.toml_get(normalized, "a") to be "line1\nline2"
    set invalid_sources to ["a = \"\"\"x" + bs + "\n\ry\"\"\"\n", "a = \"\"\"x" + bs + "\r\n\ry\"\"\"\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "parse_toml handles multiline quote runs and literal content"
    import data_toml_parse as T
    set tq to "\"\"\""
    set sq to "'''"
    set source to text.join(["a = " + tq + "one \"\" two" + tq, "b = " + tq + "quote\"\"\"\"", "c = " + sq + "it's '' fine" + sq, "d = " + sq + "apostrophe''''", "e = " + tq, "  first", "second" + tq], "\n")
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "a") to be "one \"\" two"
    expect T.toml_get(doc, "b") to be "quote\""
    expect T.toml_get(doc, "c") to be "it's '' fine"
    expect T.toml_get(doc, "d") to be "apostrophe'"
    expect T.toml_get(doc, "e") to be "  first\nsecond"
end

test "parse_toml supports empty quoted keys in values, tables and arrays"
    import data_toml_parse as T
    set doc to T.parse_toml("\"\" = 1\n")
    expect T.toml_table_keys(doc) to be [""]
    expect T.toml_get(doc, [""]) to be 1
    set table_doc to T.parse_toml("[\"\"]\nx = 2\n")
    expect T.toml_get(table_doc, ["", "x"]) to be 2
    expect T.toml_table_keys(table_doc, [""]) to be ["x"]
    set array_doc to T.parse_toml("[[\"\"]]\ny = 3\n[[\"\"]]\ny = 4\n")
    expect length(T.toml_get(array_doc, [""])) to be 2
    expect T.toml_get(array_doc, ["", 1, "y"]) to be 4
end

test "toml_stringify preserves quoted keys, escapes and nested tables"
    import data_toml_parse as T
    set source to text.join(["\"quoted key\" = \"line\\nbreak\\t\\\"quote\\\"\"", "unicode = \"café 😀\"", "empty = \"\"", "empty_array = []", "mixed = [1, \"two\", true, 4.5]", "digits_123-key = 9", "[server]", "host = \"localhost\"", "port = 8080", "[server.tls]", "enabled = true", "[[items]]", "name = \"first\"", "[[items]]", "name = \"second\""], "\n")
    set doc to T.parse_toml(source)
    set rendered to T.toml_stringify(doc)
    set again to T.parse_toml(rendered)
    expect T.toml_get(again, ["quoted key"]) to be "line\nbreak\t\"quote\""
    expect T.toml_get(again, "unicode") to be "café 😀"
    expect T.toml_get(again, "empty") to be ""
    expect T.toml_get(again, "empty_array") to be []
    expect T.toml_get(again, "mixed") to be [1, "two", yes, 4.5]
    expect T.toml_get(again, "digits_123-key") to be 9
    expect T.toml_get(again, "server.host") to be "localhost"
    expect T.toml_get(again, "server.port") to be 8080
    expect T.toml_get(again, "server.tls.enabled") to be yes
    expect T.toml_get(again, "items.1.name") to be "second"
    expect T.toml_table_keys(again, "server") to be ["host", "port", "tls"]
end

test "parse_toml rejects static array extension and array-descending dotted keys"
    import data_toml_parse as T
    set lb to "{"
    set rb to "}"
    set inline_array to "a = [" + lb + " b = 1 " + rb + "]\n"
    set invalid_sources to [
        inline_array + "[a.c]\nfoo = 1\n",
        inline_array + "[[a.c]]\nfoo = 1\n",
        "a = [1]\na.b = 2\n",
        "tab = " + lb + " inner.table = [" + lb + rb + "], inner.table.val = \"bad\" " + rb + "\n",
        "[[tab.arr]]\n[tab]\narr.val1 = 1\n",
        "[[a.b]]\n[a]\nb.y = 2\n"
    ]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "parse_toml extends array tables by header and keeps numeric table keys"
    import data_toml_parse as T
    set source to text.join(["[[a]]", "x = 1", "[a.foo]", "v = 1", "[a.bar]", "v = 2", "[[a]]", "x = 2", "[a.foo]", "v = 3", "[a.0]", "y = 4", ""], "\n")
    set doc to T.parse_toml(source)
    expect T.toml_get(doc, "a.0.x") to be 1
    expect T.toml_get(doc, "a.0.foo.v") to be 1
    expect T.toml_get(doc, "a.0.bar.v") to be 2
    expect T.toml_get(doc, "a.1.x") to be 2
    expect T.toml_get(doc, "a.1.foo.v") to be 3
    expect T.toml_get(doc, ["a", 1, "0", "y"]) to be 4
end

test "parse_toml rejects raw control characters in bare value tokens"
    import data_toml_parse as T
    set vt to bytes.text([11])
    set invalid_sources to ["a = 1" + vt + "\n", "a = 1.5" + vt + "\n", "a = 0xff" + vt + "\n", "a = +inf" + vt + "\n", "a = true" + vt + "\n", "a = " + vt + "1\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            T.parse_toml(source)
        catch error of Runtime failure
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set valid to T.parse_toml("a = 1\t\n")
    expect T.toml_get(valid, "a") to be 1
end
