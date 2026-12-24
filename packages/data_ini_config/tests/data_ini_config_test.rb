test "parse_ini reads root keys, comments and sections"
    import data_ini_config to I
    set source to "# global comment\nname = demo\n; another comment\n\n[server]\nhost = localhost\nport = 8080\n"
    set config to I.parse_ini(source)
    expect I.get_key(config, "", "name") to be "demo"
    expect I.get_key(config, "server", "host") to be "localhost"
    expect I.get_key(config, "server", "port") to be "8080"
    expect I.sections(config) to be ["server"]
    expect I.sections(config, yes) to be ["", "server"]
    expect I.section_keys(config, "") to be ["name"]
    expect I.section_keys(config, "server") to be ["host", "port"]
    expect I.has_key(config, "", "name") to be yes
    expect I.has_key(config, "server", "missing") to be no
end
test "parse_ini handles empty documents, blank lines and comment-only input"
    import data_ini_config to I
    expect I.sections(I.parse_ini("")) to be []
    expect I.stringify(I.parse_ini("")) to be ""
    expect I.sections(I.parse_ini("\n\n   \n")) to be []
    expect I.sections(I.parse_ini("# only\n; comments\n\t\n")) to be []
    expect I.section_keys(I.parse_ini(""), "") to be []
    expect I.get_key(I.parse_ini(""), "", "missing") is nothing to be yes
end
test "parse_ini normalizes BOM, CRLF, lone CR and surrounding whitespace"
    import data_ini_config to I
    set source to bytes.text([239, 187, 191]) + "a = 1\r\n[b]\r\nc = 2\rd = 3\n  [ spaced ]  \n key = value \n"
    set config to I.parse_ini(source)
    expect I.get_key(config, "", "a") to be "1"
    expect I.get_key(config, "b", "c") to be "2"
    expect I.get_key(config, "b", "d") to be "3"
    expect I.sections(config) to be ["b", "spaced"]
    expect I.get_key(config, "spaced", "key") to be "value"
end
test "parse_ini reads both equals and colon delimiters"
    import data_ini_config to I
    set config to I.parse_ini("name : value\n[server]\nhost = localhost\nport:8080\n")
    expect I.get_key(config, "", "name") to be "value"
    expect I.get_key(config, "server", "host") to be "localhost"
    expect I.get_key(config, "server", "port") to be "8080"
end
test "parse_ini treats only the first delimiter as the separator"
    import data_ini_config to I
    set config to I.parse_ini("url = http://example.com/a=b#frag\nexpr = a=b=c\n[paths]\nwin = C:\\temp\n")
    expect I.get_key(config, "", "url") to be "http://example.com/a=b#frag"
    expect I.get_key(config, "", "expr") to be "a=b=c"
    expect I.get_key(config, "paths", "win") to be "C:\\temp"
end
test "parse_ini keeps inline comment markers in values by default"
    import data_ini_config to I
    set config to I.parse_ini("color = #ff0000\na = value ; tail\nb = value # tail\n")
    expect I.get_key(config, "", "color") to be "#ff0000"
    expect I.get_key(config, "", "a") to be "value ; tail"
    expect I.get_key(config, "", "b") to be "value # tail"
end
test "parse_ini strips inline comments only when enabled and respects quotes"
    import data_ini_config to I
    set options to {inline_comment_prefixes: [";", "#"]}
    set config to I.parse_ini("a = value # comment\nb = \"x # y\" ; tail\nc = 'p ; q'\nd = # whole comment\n", options)
    expect I.get_key(config, "", "a") to be "value"
    expect I.get_key(config, "", "b") to be "\"x # y\""
    expect I.get_key(config, "", "c") to be "'p ; q'"
    expect I.get_key(config, "", "d") to be ""
end
test "parse_ini preserves quotes by default and can strip them on request"
    import data_ini_config to I
    set kept to I.parse_ini("a = \"hello\"\nb = 'world'\nc = \"\"\n")
    expect I.get_key(kept, "", "a") to be "\"hello\""
    expect I.get_key(kept, "", "b") to be "'world'"
    expect I.get_key(kept, "", "c") to be "\"\""
    set stripped to I.parse_ini("a = \"hello\"\nb = 'world'\nc = \"\"\nd = \"unterminated\n", {strip_quotes: yes})
    expect I.get_key(stripped, "", "a") to be "hello"
    expect I.get_key(stripped, "", "b") to be "world"
    expect I.get_key(stripped, "", "c") to be ""
    expect I.get_key(stripped, "", "d") to be "\"unterminated"
end
test "parse_ini reads unicode keys, values and sections"
    import data_ini_config to I
    set config to I.parse_ini("café = über\n[sección]\nключ = значение 😀\n")
    expect I.get_key(config, "", "café") to be "über"
    expect I.sections(config) to be ["sección"]
    expect I.get_key(config, "sección", "ключ") to be "значение 😀"
    set again to I.parse_ini(I.stringify(config))
    expect I.get_key(again, "", "café") to be "über"
    expect I.get_key(again, "sección", "ключ") to be "значение 😀"
end
test "parse_ini accepts section names with spaces and dots"
    import data_ini_config to I
    set config to I.parse_ini("[my section.v1]\nkey = 1\n[a.b.c]\nkey = 2\n")
    expect I.sections(config) to be ["my section.v1", "a.b.c"]
    expect I.get_key(config, "my section.v1", "key") to be "1"
    expect I.get_key(config, "a.b.c", "key") to be "2"
end
test "parse_ini allows trailing comments after a section header"
    import data_ini_config to I
    set config to I.parse_ini("[a] ; trailing\nkey = 1\n[b]\t# trailing\nkey = 2\n")
    expect I.sections(config) to be ["a", "b"]
    expect I.get_key(config, "a", "key") to be "1"
    expect I.get_key(config, "b", "key") to be "2"
end
test "parse_ini accepts a list of lines"
    import data_ini_config to I
    set config to I.parse_ini(["root = top", "[server]", "host = localhost"])
    expect I.get_key(config, "", "root") to be "top"
    expect I.get_key(config, "server", "host") to be "localhost"
end
test "parse_ini rejects malformed input"
    import data_ini_config to I
    set invalid_sources to ["[a\n", "[]\n", "[a] trailing\n", "[a]]\n", "[[a]]\n", "= 1\n", "   = 1\n", "novalue\n", "a = 1\n[a\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            I.parse_ini(source)
        catch error of Runtime problem
            expect contains(problem.message, "data_ini_config:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "parse_ini rejects NUL bytes and invalid option records"
    import data_ini_config to I
    set nul_source to "a = 1" + bytes.text([0]) + "\n"
    set rejected_nul to no
    try
        I.parse_ini(nul_source)
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected_nul to yes
    end
    expect rejected_nul to be yes
    set rejected_non_text to no
    try
        I.parse_ini(42)
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected_non_text to yes
    end
    expect rejected_non_text to be yes
    set bad_options to ["not a record", {delimiters: ""}, {delimiters: ["=="]}, {comment_prefixes: [""]}]
    set all_rejected to yes
    for each options in bad_options
        set rejected to no
        try
            I.parse_ini("a = 1\n", options)
        catch error of Runtime problem
            expect contains(problem.message, "data_ini_config:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "parse_ini refuses duplicate keys and sections in strict mode"
    import data_ini_config to I
    set invalid_sources to ["a = 1\na = 2\n", "[s]\na = 1\na = 2\n", "[s]\na = 1\n[s]\nb = 2\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            I.parse_ini(source)
        catch error of Runtime problem
            expect contains(problem.message, "data_ini_config:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "parse_ini merges duplicates and keeps first insertion order when not strict"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\nb = 2\na = 9\n[s]\nx = 1\ny = 2\n[s]\nx = 8\nz = 3\n", {strict: no})
    expect I.section_keys(config, "") to be ["a", "b"]
    expect I.get_key(config, "", "a") to be "9"
    expect I.section_keys(config, "s") to be ["x", "y", "z"]
    expect I.get_key(config, "s", "x") to be "8"
    expect I.sections(config) to be ["s"]
end
test "parse_ini allows duplicate keys in different sections"
    import data_ini_config to I
    set config to I.parse_ini("[a]\nkey = 1\n[b]\nkey = 2\n")
    expect I.get_key(config, "a", "key") to be "1"
    expect I.get_key(config, "b", "key") to be "2"
end
test "parse_ini is case sensitive by default"
    import data_ini_config to I
    set config to I.parse_ini("Name = 1\nname = 2\n[Server]\nHost = x\n")
    expect I.section_keys(config, "") to be ["Name", "name"]
    expect I.get_key(config, "", "Name") to be "1"
    expect I.get_key(config, "", "name") to be "2"
    expect I.sections(config) to be ["Server"]
    expect I.get_key(config, "Server", "Host") to be "x"
end
test "parse_ini can fold keys and sections case-insensitively"
    import data_ini_config to I
    set config to I.parse_ini("Name = Demo\n[Server]\nHost = x\n", {case_sensitive: no, strict: no})
    expect I.sections(config) to be ["server"]
    expect I.section_keys(config, "") to be ["name"]
    expect I.get_key(config, "SERVER", "HOST") to be "x"
    expect I.get_key(config, "", "NAME") to be "Demo"
    set rejected to no
    try
        I.parse_ini("Name = 1\nname = 2\n", {case_sensitive: no})
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse_ini supports allow_no_value"
    import data_ini_config to I
    set rejected to no
    try
        I.parse_ini("flag\n")
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
    set config to I.parse_ini("flag\n[s]\nother\n", {allow_no_value: yes})
    expect I.has_key(config, "", "flag") to be yes
    expect I.get_key(config, "", "flag") is nothing to be yes
    expect I.has_key(config, "s", "other") to be yes
    expect I.stringify(config) to be "flag\n\n[s]\nother\n"
end
test "parse_ini supports custom delimiters and comment prefixes"
    import data_ini_config to I
    set config to I.parse_ini("a | 1\n[s]\nb | 2\n// comment\n", {delimiters: "|", comment_prefixes: ["//"]})
    expect I.get_key(config, "", "a") to be "1"
    expect I.get_key(config, "s", "b") to be "2"
    expect I.stringify(config) to be "a | 1\n\n[s]\nb | 2\n"
    set rejected to no
    try
        I.parse_ini("a : 1\n", {delimiters: "="})
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
end
test "get_key supports root, section, dotted, fallback and missing lookups"
    import data_ini_config to I
    set config to I.parse_ini("name = demo\n[server]\nhost = localhost\nport = 8080\n")
    expect I.get_key(config, "", "name") to be "demo"
    expect I.get_key(config, "server", "host") to be "localhost"
    expect I.get_key(config, "server.host") to be "localhost"
    expect I.get_key(config, "server", "missing") is nothing to be yes
    expect I.get_key(config, "server", "missing", 7) to be 7
    expect I.get_key(config, "missing") is nothing to be yes
    expect I.get_key(config, "missing", 0) to be 0
    expect I.get_key(config, "", "missing", "fallback") to be "fallback"
    expect I.get_key(config, "missing", "key", "fallback") to be "fallback"
    expect I.get_key("not a record", "", "key", "fallback") to be "fallback"
    expect I.get_key(config, "server", "host") to be "localhost"
end
test "get_key returns a stored no-value key as nothing"
    import data_ini_config to I
    set config to I.parse_ini("flag\n", {allow_no_value: yes})
    expect I.get_key(config, "", "flag") is nothing to be yes
    expect I.has_key(config, "", "flag") to be yes
end
test "set_key creates and overwrites keys without mutating the original"
    import data_ini_config to I
    set base to I.parse_ini("a = 1\n[s]\nb = 2\n")
    set config to I.set_key(base, "", "root", "yes")
    set config to I.set_key(config, "s", "c", "3")
    set config to I.set_key(config, "new", "x", "9")
    set config to I.set_key(config, "s", "b", "20")
    expect I.get_key(base, "", "root") is nothing to be yes
    expect I.get_key(config, "", "root") to be "yes"
    expect I.section_keys(config, "") to be ["a", "root"]
    expect I.section_keys(config, "s") to be ["b", "c"]
    expect I.get_key(config, "s", "b") to be "20"
    expect I.get_key(config, "s", "c") to be "3"
    expect I.get_key(config, "new", "x") to be "9"
    expect I.sections(config) to be ["s", "new"]
end
test "set_root_key supports the root convenience form"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set config to I.set_root_key(config, "global", "value")
    expect I.get_key(config, "", "global") to be "value"
    expect I.section_keys(config, "") to be ["a", "global"]
end
test "set_key rejects the ambiguous three argument form even with allow_no_value"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n", {allow_no_value: yes})
    set rejected to no
    try
        I.set_key(config, "global", "value")
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
    expect I.sections(config) to be []
    expect I.get_key(config, "", "global") is nothing to be yes
    set updated to I.set_root_key(config, "global", "value")
    expect I.sections(updated) to be []
    expect I.get_key(updated, "", "global") to be "value"
end
test "set_key rejects the ambiguous three argument form for an existing section name"
    import data_ini_config to I
    set config to I.parse_ini("[server]\nhost = x\n")
    set rejected to no
    try
        I.set_key(config, "server", "on")
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
    expect I.sections(config) to be ["server"]
    expect I.get_key(config, "", "server") is nothing to be yes
    expect I.get_key(config, "server", "host") to be "x"
    set updated to I.set_root_key(config, "server", "on")
    expect I.sections(updated) to be ["server"]
    expect I.get_key(updated, "", "server") to be "on"
    expect I.get_key(updated, "server", "host") to be "x"
end
test "set_root_key accepts non-text values and writes them at the root"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set config to I.set_root_key(config, "number", 42)
    expect I.get_key(config, "", "number") to be 42
    set config to I.set_root_key(config, "flag", yes)
    expect I.get_key(config, "", "flag") to be yes
    set config to I.set_root_key(config, "items", [1, 2])
    expect I.get_key(config, "", "items") to be [1, 2]
end
test "set_key rejects four argument no-value writes when allow_no_value is disabled"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set rejected to no
    try
        I.set_key(config, "new", "flag", nothing)
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
    expect I.has_key(config, "", "new") to be no
    expect I.sections(config) to be []
end
test "set_root_key and set_no_value provide unambiguous no-value paths"
    import data_ini_config to I
    set options to {allow_no_value: yes}
    set config to I.parse_ini("a = 1\n", options)
    set config to I.set_root_key(config, "server", "on")
    expect I.get_key(config, "", "server") to be "on"
    expect I.sections(config) to be []
    set config to I.set_no_value(config, "server", "flag")
    expect I.has_key(config, "server", "flag") to be yes
    expect I.get_key(config, "server", "flag") is nothing to be yes
    set config to I.set_no_value(config, "", "global")
    expect I.has_key(config, "", "global") to be yes
    set root to I.set_root_key(config, "key", "value")
    expect I.get_key(root, "", "key") to be "value"
end
test "set_no_value rejects when allow_no_value is disabled"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set rejected to no
    try
        I.set_no_value(config, "new", "flag")
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
end
test "set_key honors case-insensitive configuration"
    import data_ini_config to I
    set config to I.parse_ini("[S]\nA = 1\n", {case_sensitive: no})
    set config to I.set_key(config, "s", "a", "2")
    set config to I.set_key(config, "T", "B", "3")
    expect I.sections(config) to be ["s", "t"]
    expect I.get_key(config, "S", "A") to be "2"
    expect I.get_key(config, "t", "b") to be "3"
end
test "set_key rejects invalid input"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set bad_calls to [{kind: "non_record"}, {kind: "empty_key", section: "", key: ""}, {kind: "spaced_key", section: "", key: " a"}, {kind: "delimiter_key", section: "", key: "a=b"}, {kind: "comment_key", section: "", key: "#a"}, {kind: "bracket_key", section: "", key: "[a"}, {kind: "bad_section", section: "a]", key: "b"}, {kind: "newline_value", section: "", key: "b", value: "x\ny"}]
    set all_rejected to yes
    for each call in bad_calls
        set rejected to no
        try
            if call.kind is "non_record" then
                I.set_key("not a record", "k", "v")
            else if call.kind is "newline_value" then
                I.set_key(config, call.section, call.key, call.value)
            else
                I.set_key(config, call.section, call.key, "v")
            end
        catch error of Runtime problem
            expect contains(problem.message, "data_ini_config:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "sections and section_keys tolerate missing and non-record inputs"
    import data_ini_config to I
    set config to I.parse_ini("[a]\nx = 1\n[b]\ny = 2\n")
    expect I.sections(config) to be ["a", "b"]
    expect I.sections(config, no) to be ["a", "b"]
    expect I.sections(config, yes) to be ["", "a", "b"]
    expect I.sections("not a record") to be []
    expect I.section_keys(config, "missing") to be []
    expect I.section_keys(config, 42) to be []
    expect I.section_keys("not a record", "") to be []
end
test "stringify writes stable canonical output and round-trips"
    import data_ini_config to I
    set config to I.parse_ini("name = demo\n[server]\nhost = localhost\nport = 8080\n")
    expect I.stringify(config) to be "name = demo\n\n[server]\nhost = localhost\nport = 8080\n"
    set again to I.parse_ini(I.stringify(config))
    expect I.get_key(again, "", "name") to be "demo"
    expect I.get_key(again, "server", "host") to be "localhost"
    expect I.get_key(again, "server", "port") to be "8080"
    expect I.stringify(again) to be I.stringify(config)
end
test "stringify writes sections without a leading blank line when there are no root keys"
    import data_ini_config to I
    set config to I.parse_ini("[a]\nx = 1\n[b]\ny = 2\n")
    expect I.stringify(config) to be "[a]\nx = 1\n\n[b]\ny = 2\n"
    set config to I.parse_ini("only = 1\n")
    expect I.stringify(config) to be "only = 1\n"
end
test "stringify writes non-text values deterministically"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set config to I.set_key(config, "", "number", 42)
    set config to I.set_key(config, "", "flag", yes)
    set config to I.set_key(config, "", "off", no)
    set config to I.set_key(config, "", "items", [1, 2, 3])
    set rendered to I.stringify(config)
    expect text.index_of(rendered, "number = 42") is not nothing to be yes
    expect text.index_of(rendered, "flag = true") is not nothing to be yes
    expect text.index_of(rendered, "off = false") is not nothing to be yes
    expect text.index_of(rendered, "items = [1, 2, 3]") is not nothing to be yes
    set again to I.parse_ini(rendered)
    expect I.get_key(again, "", "number") to be "42"
    expect I.get_key(again, "", "flag") to be "true"
    expect I.get_key(again, "", "off") to be "false"
    expect I.get_key(again, "", "items") to be "[1, 2, 3]"
end
test "stringify accepts a plain nested record"
    import data_ini_config to I
    expect I.stringify({a: "1", s: {b: "2"}}) to be "a = 1\n\n[s]\nb = 2\n"
    expect I.stringify({}) to be ""
    expect I.stringify({root: "x"}) to be "root = x\n"
end
test "stringify rejects invalid configs and unsafe text"
    import data_ini_config to I
    set bad_values to [{kind: "non_record"}, {kind: "empty_key", record: collections.namedtuple([""], ["x"])}, {kind: "delimiter_key", record: collections.namedtuple(["a=b"], ["x"])}, {kind: "bracket_key", record: collections.namedtuple(["[a"], ["x"])}, {kind: "comment_key", record: collections.namedtuple(["#a"], ["x"])}, {kind: "bad_section", record: collections.namedtuple(["a]"], [{b: "1"}])}, {kind: "newline_value", record: {a: "x\ny"}}, {kind: "carriage_value", record: {a: "x\ry"}}, {kind: "space_value", record: {a: " x"}}, {kind: "nul_value", record: {a: "x" + bytes.text([0])}}]
    set all_rejected to yes
    for each item in bad_values
        set rejected to no
        try
            if item.kind is "non_record" then
                I.stringify([1, 2])
            else
                I.stringify(item.record)
            end
        catch error of Runtime problem
            expect contains(problem.message, "data_ini_config:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "stringify can reuse a custom delimiter"
    import data_ini_config to I
    set config to I.parse_ini("a | 1\n[s]\nb | 2\n", {delimiters: "|"})
    expect I.stringify(config) to be "a | 1\n\n[s]\nb | 2\n"
    set again to I.parse_ini(I.stringify(config), {delimiters: "|"})
    expect I.get_key(again, "", "a") to be "1"
    expect I.get_key(again, "s", "b") to be "2"
end
test "parse_ini handles a large deterministic document"
    import data_ini_config to I
    set lines to ["root = top"]
    set expected_sections to []
    set index to 0
    while index < 200
        set name to "section_" + to_text(index)
        set expected_sections to push(expected_sections, name)
        set lines to push(lines, "[" + name + "]")
        set lines to push(lines, "key = value_" + to_text(index))
        set index to index + 1
    end
    set config to I.parse_ini(text.join(lines, "\n") + "\n")
    expect length(I.sections(config)) to be 200
    expect I.get_key(config, "", "root") to be "top"
    expect I.get_key(config, "section_0", "key") to be "value_0"
    expect I.get_key(config, "section_199", "key") to be "value_199"
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered)
    expect I.get_key(again, "section_150", "key") to be "value_150"
    expect I.stringify(again) to be rendered
end
test "parse_ini handles a large value and many keys in one section"
    import data_ini_config to I
    set pieces to []
    set index to 0
    while index < 2000
        set pieces to push(pieces, "x")
        set index to index + 1
    end
    set big to text.join(pieces, "")
    set source to "big = " + big + "\n[s]\n"
    set keys to []
    set index to 0
    while index < 300
        set key to "k" + to_text(index)
        set keys to push(keys, key)
        set source to source + key + " = " + to_text(index) + "\n"
        set index to index + 1
    end
    set config to I.parse_ini(source)
    expect length(I.get_key(config, "", "big")) to be 2000
    expect I.get_key(config, "", "big") to be big
    expect I.section_keys(config, "s") to be keys
    expect I.get_key(config, "s", "k299") to be "299"
    expect I.stringify(I.parse_ini(I.stringify(config))) to be I.stringify(config)
end
test "stringify round-trips strip_quotes values with surrounding spaces and tabs"
    import data_ini_config to I
    set options to {strip_quotes: yes}
    set config to I.parse_ini("a = \" x \"\nb = \"\ty\t\"\nc = '  z  '\n", options)
    set config to I.set_key(config, "", "d", "  set  ")
    expect I.get_key(config, "", "a") to be " x "
    expect I.get_key(config, "", "b") to be "\ty\t"
    expect I.get_key(config, "", "c") to be "  z  "
    expect I.get_key(config, "", "d") to be "  set  "
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.get_key(again, "", "a") to be " x "
    expect I.get_key(again, "", "b") to be "\ty\t"
    expect I.get_key(again, "", "c") to be "  z  "
    expect I.get_key(again, "", "d") to be "  set  "
    expect I.stringify(again) to be rendered
end
test "stringify round-trips strip_quotes values that start and end with quotes"
    import data_ini_config to I
    set options to {strip_quotes: yes}
    set config to I.parse_ini("a = 1\n", options)
    set config to I.set_key(config, "", "double", "\"hello\"")
    set config to I.set_key(config, "", "single", "'hello'")
    set config to I.set_key(config, "", "mixed", "'a\"b'")
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.get_key(again, "", "double") to be "\"hello\""
    expect I.get_key(again, "", "single") to be "'hello'"
    expect I.get_key(again, "", "mixed") to be "'a\"b'"
    expect I.stringify(again) to be rendered
end
test "stringify quotes inline-marker values when strip_quotes is enabled"
    import data_ini_config to I
    set options to {inline_comment_prefixes: [";", "#"], strip_quotes: yes}
    set config to I.parse_ini("a = x\n", options)
    set config to I.set_key(config, "", "a", "left ; right")
    set config to I.set_key(config, "", "b", "#x")
    set config to I.set_key(config, "", "c", "said \"left ; right\"")
    set config to I.set_key(config, "", "d", "'left ; right'")
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.get_key(again, "", "a") to be "left ; right"
    expect I.get_key(again, "", "b") to be "#x"
    expect I.get_key(again, "", "c") to be "said \"left ; right\""
    expect I.get_key(again, "", "d") to be "'left ; right'"
    expect I.stringify(again) to be rendered
end
test "mutation and stringify reject inline-marker values that cannot round-trip without strip_quotes"
    import data_ini_config to I
    set options to {inline_comment_prefixes: [";", "#"]}
    set config to I.parse_ini("a = x\n", options)
    set bad_values to ["left ; right", "#x"]
    for each bad_value in bad_values
        set rejected to no
        try
            I.set_key(config, "", "a", bad_value)
        catch error of Runtime problem
            expect contains(problem.message, "cannot be safely encoded") to be yes
            set rejected to yes
        end
        expect rejected to be yes
        set manual to {kind: "ini_config", marker: "data_ini_config/canonical/v1", version: "1", order: [], root: collections.namedtuple(["a"], [bad_value]), sections: {}, options: options}
        set rejected to no
        try
            I.stringify(manual)
        catch error of Runtime problem
            expect contains(problem.message, "data_ini_config:") to be yes
            set rejected to yes
        end
        expect rejected to be yes
    end
    set config to I.set_key(config, "", "a", "said \"left ; right\"")
    set again to I.parse_ini(I.stringify(config), options)
    expect I.get_key(again, "", "a") to be "said \"left ; right\""
end
test "set_key rejects no-value writes unless allow_no_value is enabled"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set rejected to no
    try
        I.set_key(config, "", "flag", nothing)
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        I.stringify({flag: nothing})
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
    set options to {allow_no_value: yes}
    set config to I.parse_ini("a = 1\n", options)
    set config to I.set_no_value(config, "", "flag")
    expect I.has_key(config, "", "flag") to be yes
    expect I.get_key(config, "", "flag") is nothing to be yes
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.has_key(again, "", "flag") to be yes
    expect I.get_key(again, "", "flag") is nothing to be yes
    expect I.stringify(again) to be rendered
end
test "stringify rejects empty section names instead of dropping them"
    import data_ini_config to I
    set rejected to no
    try
        I.stringify(collections.namedtuple([""], [{a: "1"}]))
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse_ini rejects configparser-style continuation lines explicitly"
    import data_ini_config to I
    set rejected to no
    try
        I.parse_ini("description = first line\n    second line\n")
    catch error of Runtime problem
        expect contains(problem.message, "data_ini_config:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse_ini handles BOM-only documents and BOM with CRLF"
    import data_ini_config to I
    set zz_bom to bytes.text([239, 187, 191])
    set zz_empty to I.parse_ini(zz_bom)
    expect I.sections(zz_empty) to be []
    expect I.stringify(zz_empty) to be ""
    set zz_config to I.parse_ini(zz_bom + "[s]\r\nk = v\r\n")
    expect I.sections(zz_config) to be ["s"]
    expect I.get_key(zz_config, "s", "k") to be "v"
end
test "parse_ini accepts missing trailing newline and indented entries"
    import data_ini_config to I
    set zz_config to I.parse_ini("  root = 1\n[s]\n\tkey = 2")
    expect I.get_key(zz_config, "", "root") to be "1"
    expect I.get_key(zz_config, "s", "key") to be "2"
    expect I.stringify(zz_config) to be "root = 1\n\n[s]\nkey = 2\n"
end
test "parse_ini preserves internal whitespace and tabs in keys and values"
    import data_ini_config to I
    set zz_config to I.parse_ini("key with space = a b\tc\nnested\tkey = x  y\n")
    expect I.section_keys(zz_config, "") to be ["key with space", "nested\tkey"]
    expect I.get_key(zz_config, "", "key with space") to be "a b\tc"
    expect I.get_key(zz_config, "", "nested\tkey") to be "x  y"
    set zz_again to I.parse_ini(I.stringify(zz_config))
    expect I.get_key(zz_again, "", "key with space") to be "a b\tc"
    expect I.get_key(zz_again, "", "nested\tkey") to be "x  y"
end
test "parse_ini handles empty values and values beginning with delimiters"
    import data_ini_config to I
    set zz_config to I.parse_ini("a =\nb == 1\nc = =x\nd : = : y\n")
    expect I.get_key(zz_config, "", "a") to be ""
    expect I.get_key(zz_config, "", "b") to be "= 1"
    expect I.get_key(zz_config, "", "c") to be "=x"
    expect I.get_key(zz_config, "", "d") to be "= : y"
end
test "parse_ini splits on the earliest delimiter across both delimiter characters"
    import data_ini_config to I
    set zz_config to I.parse_ini("url: http://example.com/a=b\n[a]\nwin = C:\\temp:dir\n")
    expect I.get_key(zz_config, "", "url") to be "http://example.com/a=b"
    expect I.get_key(zz_config, "a", "win") to be "C:\\temp:dir"
end
test "parse_ini accepts delimiter lists and text comment prefixes"
    import data_ini_config to I
    set zz_options to {delimiters: ["=", "|"], comment_prefixes: "//", inline_comment_prefixes: ";"}
    set zz_config to I.parse_ini("// header\na = 1 # keep\n[s]\nb | 2 ; tail\n", zz_options)
    expect I.get_key(zz_config, "", "a") to be "1 # keep"
    expect I.get_key(zz_config, "s", "b") to be "2"
    expect I.stringify(zz_config) to be "a = 1 # keep\n\n[s]\nb = 2\n"
end
test "parse_ini rejects unsafe delimiter and comment prefix options"
    import data_ini_config to I
    set zz_nul to bytes.text([0])
    set zz_bad to [{delimiters: []}, {delimiters: [1]}, {delimiters: [zz_nul]}, {delimiters: ["\n"]}, {delimiters: ["\r"]}, {comment_prefixes: [1]}, {comment_prefixes: [zz_nul]}, {comment_prefixes: ["\n"]}, {comment_prefixes: ["\r"]}, {inline_comment_prefixes: [1]}, {inline_comment_prefixes: [zz_nul]}, {inline_comment_prefixes: ["\n"]}]
    set zz_all_rejected to yes
    for each zz_option in zz_bad
        set zz_rejected to no
        try
            I.parse_ini("a = 1\n", zz_option)
        catch error of Runtime zz_problem
            expect contains(zz_problem.message, "data_ini_config:") to be yes
            set zz_rejected to yes
        end
        if zz_rejected is no then
            set zz_all_rejected to no
        end
    end
    expect zz_all_rejected to be yes
end
test "parse_ini rejects non-text line lists and NUL in line lists"
    import data_ini_config to I
    set zz_bad_lists to [["a = 1", 2], ["a = 1", nothing], [bytes.text([0])]]
    set zz_all_rejected to yes
    for each zz_lines in zz_bad_lists
        set zz_rejected to no
        try
            I.parse_ini(zz_lines)
        catch error of Runtime zz_problem
            expect contains(zz_problem.message, "data_ini_config:") to be yes
            set zz_rejected to yes
        end
        if zz_rejected is no then
            set zz_all_rejected to no
        end
    end
    expect zz_all_rejected to be yes
end
test "parse_ini accepts empty line lists"
    import data_ini_config to I
    expect I.sections(I.parse_ini([])) to be []
    expect I.stringify(I.parse_ini([])) to be ""
end
test "parse_ini strips inline comments from no-value keys when enabled"
    import data_ini_config to I
    set zz_options to {allow_no_value: yes, inline_comment_prefixes: [";"]}
    set zz_config to I.parse_ini("flag ; note\n[s]\nother ; note\n", zz_options)
    expect I.section_keys(zz_config, "") to be ["flag"]
    expect I.section_keys(zz_config, "s") to be ["other"]
    expect I.get_key(zz_config, "", "flag") is nothing to be yes
    expect I.stringify(zz_config) to be "flag\n\n[s]\nother\n"
end
test "parse_ini strips only matching surrounding quote pairs"
    import data_ini_config to I
    set zz_config to I.parse_ini("a = \"x'\nb = 'x\"\nc = \"'\"\nd = ''\ne = \"unterminated\n", {strip_quotes: yes})
    expect I.get_key(zz_config, "", "a") to be "\"x'"
    expect I.get_key(zz_config, "", "b") to be "'x\""
    expect I.get_key(zz_config, "", "c") to be "'"
    expect I.get_key(zz_config, "", "d") to be ""
    expect I.get_key(zz_config, "", "e") to be "\"unterminated"
end
test "parse_ini keeps delimiters and inline markers inside quoted values"
    import data_ini_config to I
    set zz_options to {strip_quotes: yes, inline_comment_prefixes: [";", "#"]}
    set zz_config to I.parse_ini("a = \"x = y ; z\" # tail\nb = 'p : q # r' ; tail\n", zz_options)
    expect I.get_key(zz_config, "", "a") to be "x = y ; z"
    expect I.get_key(zz_config, "", "b") to be "p : q # r"
end
test "parse_ini merges non-adjacent duplicate sections when not strict"
    import data_ini_config to I
    set zz_config to I.parse_ini("a = 1\n[s]\nx = 1\n[t]\ny = 2\n[s]\nz = 3\n", {strict: no})
    expect I.sections(zz_config) to be ["s", "t"]
    expect I.section_keys(zz_config, "s") to be ["x", "z"]
    expect I.get_key(zz_config, "s", "x") to be "1"
    expect I.get_key(zz_config, "s", "z") to be "3"
    expect I.get_key(zz_config, "t", "y") to be "2"
end
test "parse_ini folds duplicate names case-insensitively when not strict"
    import data_ini_config to I
    set zz_config to I.parse_ini("[S]\nA = 1\n[s]\na = 2\n", {case_sensitive: no, strict: no})
    expect I.sections(zz_config) to be ["s"]
    expect I.section_keys(zz_config, "s") to be ["a"]
    expect I.get_key(zz_config, "S", "A") to be "2"
end
test "parse_ini supports section names containing delimiters and quotes"
    import data_ini_config to I
    set zz_config to I.parse_ini("[a=b:c]\nk = 1\n[\"q\"]\nx = 2\n")
    expect I.sections(zz_config) to be ["a=b:c", "\"q\""]
    expect I.get_key(zz_config, "a=b:c", "k") to be "1"
    expect I.get_key(zz_config, "\"q\"", "x") to be "2"
    set zz_again to I.parse_ini(I.stringify(zz_config))
    expect I.sections(zz_again) to be ["a=b:c", "\"q\""]
end
test "parse_ini can disable full-line comments with an empty prefix list"
    import data_ini_config to I
    set zz_config to I.parse_ini("a = #not a comment\n", {comment_prefixes: ""})
    expect I.get_key(zz_config, "", "a") to be "#not a comment"
    set zz_rejected to no
    try
        I.parse_ini("# raw\n", {comment_prefixes: ""})
    catch error of Runtime zz_problem
        expect contains(zz_problem.message, "data_ini_config:") to be yes
        set zz_rejected to yes
    end
    expect zz_rejected to be yes
end
test "parse_ini folds unicode keys and sections case-insensitively"
    import data_ini_config to I
    set zz_config to I.parse_ini("[Ä]\nÖ = Wert\n", {case_sensitive: no})
    expect I.sections(zz_config) to be ["ä"]
    expect I.get_key(zz_config, "Ä", "Ö") to be "Wert"
    expect I.get_key(zz_config, "ä", "ö") to be "Wert"
end
test "get_key resolves dotted section names"
    import data_ini_config to I
    set zz_config to I.parse_ini("[a.b]\nc = 1\n[server]\nhost = x\n")
    expect I.get_key(zz_config, "a.b.c") to be "1"
    expect I.get_key(zz_config, "server.host") to be "x"
    expect I.get_key(zz_config, "missing.key") is nothing to be yes
end
test "get_key prefers exact root keys over dotted section lookup"
    import data_ini_config to I
    set zz_config to I.parse_ini("server.host = root\n[server]\nhost = section\n")
    expect I.get_key(zz_config, "server.host") to be "root"
    expect I.get_key(zz_config, "server", "host") to be "section"
end
test "get_key and has_key reject non-text lookups with fallbacks"
    import data_ini_config to I
    set zz_config to I.parse_ini("a = 1\n[s]\nb = 2\n")
    expect I.get_key(zz_config, "", 42, "fb") to be "fb"
    expect I.get_key(zz_config, 42, "a", "fb") to be "fb"
    expect I.get_key(zz_config, "s", 42, "fb") to be "fb"
    expect I.has_key(zz_config, "", 42) to be no
    expect I.has_key(zz_config, 42, "a") to be no
end
test "has_key distinguishes empty sections and no-value keys"
    import data_ini_config to I
    set zz_config to I.parse_ini("flag\n[s]\n", {allow_no_value: yes})
    expect I.has_key(zz_config, "", "flag") to be yes
    expect I.get_key(zz_config, "", "flag") is nothing to be yes
    expect I.sections(zz_config) to be ["s"]
    expect I.section_keys(zz_config, "s") to be []
    expect I.section_keys(zz_config, "missing") to be []
end
test "set_key updates existing sections without reordering them"
    import data_ini_config to I
    set zz_base to I.parse_ini("[a]\nx = 1\n[b]\ny = 2\n")
    set zz_config to I.set_key(zz_base, "a", "z", "3")
    expect I.sections(zz_config) to be ["a", "b"]
    expect I.section_keys(zz_config, "a") to be ["x", "z"]
    expect I.get_key(zz_config, "b", "y") to be "2"
    expect I.get_key(zz_base, "a", "z") is nothing to be yes
end
test "set_key stores record values as JSON text"
    import data_ini_config to I
    set zz_config to I.parse_ini("a = 1\n")
    set zz_config to I.set_key(zz_config, "", "record", {x: 1})
    set zz_rendered to I.stringify(zz_config)
    set zz_again to I.parse_ini(zz_rendered)
    expect text.index_of(I.get_key(zz_again, "", "record"), "\"x\"") is not nothing to be yes
    expect text.index_of(I.get_key(zz_again, "", "record"), "1") is not nothing to be yes
end
test "set_key rejects NUL, newlines and unsafe whitespace"
    import data_ini_config to I
    set zz_config to I.parse_ini("a = 1\n")
    set zz_nul to bytes.text([0])
    set zz_bad to [{section: "", key: "k", value: "x" + zz_nul}, {section: "", key: "a\nb", value: "v"}, {section: "", key: "a\rb", value: "v"}, {section: "bad\nsection", key: "k", value: "v"}, {section: "bad\rsection", key: "k", value: "v"}, {section: " bad", key: "k", value: "v"}, {section: "", key: "k", value: " x"}]
    set zz_all_rejected to yes
    for each zz_case in zz_bad
        set zz_rejected to no
        try
            I.set_key(zz_config, zz_case.section, zz_case.key, zz_case.value)
        catch error of Runtime zz_problem
            expect contains(zz_problem.message, "data_ini_config:") to be yes
            set zz_rejected to yes
        end
        if zz_rejected is no then
            set zz_all_rejected to no
        end
    end
    expect zz_all_rejected to be yes
end
test "set_key permits surrounding whitespace only when strip_quotes is enabled"
    import data_ini_config to I
    set zz_options to {strip_quotes: yes}
    set zz_config to I.parse_ini("a = 1\n", zz_options)
    set zz_config to I.set_key(zz_config, "", "spaced", "  x  ")
    expect I.get_key(zz_config, "", "spaced") to be "  x  "
    set zz_again to I.parse_ini(I.stringify(zz_config), zz_options)
    expect I.get_key(zz_again, "", "spaced") to be "  x  "
    set zz_rejected to no
    try
        I.set_key(zz_config, "", "bad", "x\ny")
    catch error of Runtime zz_problem
        expect contains(zz_problem.message, "data_ini_config:") to be yes
        set zz_rejected to yes
    end
    expect zz_rejected to be yes
end
test "stringify preserves empty sections and empty nested records"
    import data_ini_config to I
    set zz_config to I.parse_ini("[a]\n[b]\nx = 1\n")
    expect I.stringify(zz_config) to be "[a]\n\n[b]\nx = 1\n"
    set zz_again to I.parse_ini(I.stringify(zz_config))
    expect I.sections(zz_again) to be ["a", "b"]
    expect I.stringify({a: {}}) to be "[a]\n"
    expect I.sections(I.parse_ini(I.stringify({a: {}}))) to be ["a"]
end
test "stringify round-trips custom delimiters and unicode section names"
    import data_ini_config to I
    set zz_options to {delimiters: "|"}
    set zz_config to I.parse_ini("[sección.v1]\nключ | значение\n", zz_options)
    expect I.stringify(zz_config) to be "[sección.v1]\nключ | значение\n"
    set zz_again to I.parse_ini(I.stringify(zz_config), zz_options)
    expect I.get_key(zz_again, "sección.v1", "ключ") to be "значение"
end
test "stringify round-trips quoted, delimited and marker values"
    import data_ini_config to I
    set zz_options to {strip_quotes: yes, inline_comment_prefixes: [";", "#"]}
    set zz_config to I.parse_ini("a = 1\n", zz_options)
    set zz_config to I.set_key(zz_config, "", "q", "\"quoted\"")
    set zz_config to I.set_key(zz_config, "", "eq", "a=b:c")
    set zz_config to I.set_key(zz_config, "", "hash", "#hash")
    set zz_config to I.set_key(zz_config, "", "semi", "left ; right")
    set zz_config to I.set_key(zz_config, "", "both", "both ' and \"")
    set zz_rendered to I.stringify(zz_config)
    set zz_again to I.parse_ini(zz_rendered, zz_options)
    expect I.get_key(zz_again, "", "q") to be "\"quoted\""
    expect I.get_key(zz_again, "", "eq") to be "a=b:c"
    expect I.get_key(zz_again, "", "hash") to be "#hash"
    expect I.get_key(zz_again, "", "semi") to be "left ; right"
    expect I.get_key(zz_again, "", "both") to be "both ' and \""
    expect I.stringify(zz_again) to be zz_rendered
end
test "parse_ini and stringify are idempotent for a complex document"
    import data_ini_config to I
    set zz_options to {strict: no, case_sensitive: no, strip_quotes: yes, inline_comment_prefixes: [";"]}
    set zz_source to "# header\nRoot = 1\nroot = 2\n\n[Server]\nHost = \"localhost\" ; local\nPort = 8080\n[Paths]\nWin = C:\\temp\n[server]\nExtra = yes\n"
    set zz_first to I.parse_ini(zz_source, zz_options)
    set zz_text to I.stringify(zz_first)
    set zz_second to I.parse_ini(zz_text, zz_options)
    expect I.stringify(zz_second) to be zz_text
    expect I.get_key(zz_second, "SERVER", "HOST") to be "localhost"
    expect I.get_key(zz_second, "server", "extra") to be "yes"
    expect I.get_key(zz_second, "", "root") to be "2"
    expect I.get_key(zz_second, "paths", "win") to be "C:\\temp"
end
test "parse_ini and stringify handle a large stress document"
    import data_ini_config to I
    set zz_lines to []
    set zz_index to 0
    while zz_index < 100
        set zz_lines to push(zz_lines, "root_" + to_text(zz_index) + " = " + to_text(zz_index))
        set zz_index to zz_index + 1
    end
    set zz_index to 0
    while zz_index < 500
        set zz_lines to push(zz_lines, "[section_" + to_text(zz_index) + "]")
        set zz_key_index to 0
        while zz_key_index < 5
            set zz_lines to push(zz_lines, "key_" + to_text(zz_key_index) + " = value_" + to_text(zz_index) + "_" + to_text(zz_key_index))
            set zz_key_index to zz_key_index + 1
        end
        set zz_index to zz_index + 1
    end
    set zz_config to I.parse_ini(text.join(zz_lines, "\n") + "\n")
    expect length(I.sections(zz_config)) to be 500
    expect length(I.section_keys(zz_config, "")) to be 100
    expect I.get_key(zz_config, "section_0", "key_0") to be "value_0_0"
    expect I.get_key(zz_config, "section_499", "key_4") to be "value_499_4"
    set zz_rendered to I.stringify(zz_config)
    set zz_again to I.parse_ini(zz_rendered)
    expect I.stringify(zz_again) to be zz_rendered
end
test "parse_ini handles a very long value"
    import data_ini_config to I
    set zz_pieces to []
    set zz_index to 0
    while zz_index < 5000
        set zz_pieces to push(zz_pieces, "x")
        set zz_index to zz_index + 1
    end
    set zz_value to text.join(zz_pieces, "")
    set zz_config to I.parse_ini("[s]\nbig = " + zz_value + "\n")
    expect length(I.get_key(zz_config, "s", "big")) to be 5000
    expect I.get_key(zz_config, "s", "big") to be zz_value
    set zz_again to I.parse_ini(I.stringify(zz_config))
    expect I.get_key(zz_again, "s", "big") to be zz_value
end
test "parse_ini rejects malformed section headers and empty keys"
    import data_ini_config to I
    set zz_bad to ["[a]b\n", "[a][b]\n", "[a]=1\n", "[a]:1\n", "[\t]\n", "[: 1\n", " : 1\n", "[a]\n[]\n", "[a]\n[ ]\n"]
    set zz_all_rejected to yes
    for each zz_source in zz_bad
        set zz_rejected to no
        try
            I.parse_ini(zz_source)
        catch error of Runtime zz_problem
            expect contains(zz_problem.message, "data_ini_config:") to be yes
            set zz_rejected to yes
        end
        if zz_rejected is no then
            set zz_all_rejected to no
        end
    end
    expect zz_all_rejected to be yes
end
test "parse_ini only accepts section trailing comments matching configured prefixes"
    import data_ini_config to I
    set zz_options to {comment_prefixes: ["//"]}
    set zz_config to I.parse_ini("[a] // note\nk = 1\n", zz_options)
    expect I.get_key(zz_config, "a", "k") to be "1"
    set zz_rejected to no
    try
        I.parse_ini("[a] ; note\nk = 1\n", zz_options)
    catch error of Runtime zz_problem
        expect contains(zz_problem.message, "data_ini_config:") to be yes
        set zz_rejected to yes
    end
    expect zz_rejected to be yes
end
test "stringify rejects newline keys and sections"
    import data_ini_config to I
    set zz_bad to [{kind: "newline_key", record: collections.namedtuple(["a\nb"], ["1"])}, {kind: "carriage_key", record: collections.namedtuple(["a\rb"], ["1"])}, {kind: "nul_key", record: collections.namedtuple(["a" + bytes.text([0])], ["1"])}, {kind: "newline_section", record: collections.namedtuple(["a\nb"], [{k: "1"}])}, {kind: "space_section", record: collections.namedtuple([" a"], [{k: "1"}])}, {kind: "empty_section", record: collections.namedtuple([""], [{k: "1"}])}]
    set zz_all_rejected to yes
    for each zz_case in zz_bad
        set zz_rejected to no
        try
            I.stringify(zz_case.record)
        catch error of Runtime zz_problem
            expect contains(zz_problem.message, "data_ini_config:") to be yes
            set zz_rejected to yes
        end
        if zz_rejected is no then
            set zz_all_rejected to no
        end
    end
    expect zz_all_rejected to be yes
end
test "set_no_value can create no-value keys in new sections when allow_no_value is enabled"
    import data_ini_config to I
    set zz_options to {allow_no_value: yes}
    set zz_config to I.parse_ini("a = 1\n", zz_options)
    set zz_config to I.set_no_value(zz_config, "new", "flag")
    expect I.has_key(zz_config, "new", "flag") to be yes
    expect I.get_key(zz_config, "new", "flag") is nothing to be yes
    expect I.sections(zz_config) to be ["new"]
    set zz_again to I.parse_ini(I.stringify(zz_config), zz_options)
    expect I.has_key(zz_again, "new", "flag") to be yes
end
test "plain records agree across lookup, sections, section_keys and stringify"
    import data_ini_config to I
    set pr_plain to {a: "1", s: {b: "2"}}
    expect I.get_key(pr_plain, "", "a") to be "1"
    expect I.get_key(pr_plain, "s", "b") to be "2"
    expect I.has_key(pr_plain, "", "a") to be yes
    expect I.has_key(pr_plain, "s", "b") to be yes
    expect I.sections(pr_plain) to be ["s"]
    expect I.sections(pr_plain, yes) to be ["", "s"]
    expect I.section_keys(pr_plain, "") to be ["a"]
    expect I.section_keys(pr_plain, "s") to be ["b"]
    expect I.stringify(pr_plain) to be "a = 1\n\n[s]\nb = 2\n"
end
test "set_key converts plain scalar records before mutation"
    import data_ini_config to I
    set pr_plain to {a: "1"}
    set pr_updated to I.set_key(pr_plain, "", "b", "2")
    expect I.section_keys(pr_updated, "") to be ["a", "b"]
    expect I.sections(pr_updated) to be []
    expect I.stringify(pr_updated) to be "a = 1\nb = 2\n"
    set pr_updated to I.set_key(pr_updated, "s", "c", "3")
    expect I.stringify(pr_updated) to be "a = 1\nb = 2\n\n[s]\nc = 3\n"
    expect I.get_key(pr_plain, "", "b") is nothing to be yes
end
test "set_key preserves plain nested records before mutation"
    import data_ini_config to I
    set pr_plain to {a: "1", s: {b: "2"}}
    set pr_updated to I.set_key(pr_plain, "", "root", "3")
    expect I.get_key(pr_updated, "", "a") to be "1"
    expect I.get_key(pr_updated, "", "root") to be "3"
    expect I.get_key(pr_updated, "s", "b") to be "2"
    expect I.section_keys(pr_updated, "") to be ["a", "root"]
    expect I.section_keys(pr_updated, "s") to be ["b"]
    expect I.stringify(pr_updated) to be "a = 1\nroot = 3\n\n[s]\nb = 2\n"
    set pr_updated to I.set_key(pr_updated, "s", "c", "4")
    expect I.get_key(pr_updated, "s", "c") to be "4"
    expect I.get_key(pr_updated, "s", "b") to be "2"
    expect I.get_key(pr_plain, "", "root") is nothing to be yes
end
test "set_no_value rejects no-value keys truncated by inline comment prefixes"
    import data_ini_config to I
    set nv_options to {allow_no_value: yes, inline_comment_prefixes: [";"]}
    set nv_config to I.parse_ini("a = 1\n", nv_options)
    set nv_rejected to no
    try
        I.set_no_value(nv_config, "", "b ;c")
    catch error of Runtime nv_problem
        expect contains(nv_problem.message, "data_ini_config:") to be yes
        set nv_rejected to yes
    end
    expect nv_rejected to be yes
    expect I.has_key(nv_config, "", "b ;c") to be no
    expect I.stringify(nv_config) to be "a = 1\n"
    set nv_bare_options to {allow_no_value: yes, inline_comment_prefixes: [";"], comment_prefixes: []}
    set nv_bare to I.parse_ini("a = 1\n", nv_bare_options)
    set nv_rejected to no
    try
        I.set_no_value(nv_bare, "", ";flag")
    catch error of Runtime nv_problem
        expect contains(nv_problem.message, "data_ini_config:") to be yes
        set nv_rejected to yes
    end
    expect nv_rejected to be yes
    expect I.has_key(nv_bare, "", ";flag") to be no
    expect I.stringify(nv_bare) to be "a = 1\n"
    set nv_safe to I.set_no_value(I.parse_ini("a = 1\n", nv_options), "", "safe;key")
    set nv_rendered to I.stringify(nv_safe)
    set nv_again to I.parse_ini(nv_rendered, nv_options)
    expect I.has_key(nv_again, "", "safe;key") to be yes
    expect I.get_key(nv_again, "", "safe;key") is nothing to be yes
    expect I.stringify(nv_again) to be nv_rendered
end
test "no-value keys with inline markers round-trip without corruption"
    import data_ini_config to I
    set nv_options to {allow_no_value: yes, inline_comment_prefixes: [";"]}
    set nv_config to I.parse_ini("flag ; note\n[s]\nother ; note\n", nv_options)
    set nv_rendered to I.stringify(nv_config)
    set nv_again to I.parse_ini(nv_rendered, nv_options)
    expect I.section_keys(nv_again, "") to be ["flag"]
    expect I.section_keys(nv_again, "s") to be ["other"]
    expect I.has_key(nv_again, "", "flag") to be yes
    expect I.has_key(nv_again, "s", "other") to be yes
    expect I.stringify(nv_again) to be nv_rendered
end
test "parse_ini strips inline comments after unmatched apostrophes"
    import data_ini_config to I
    set iq_options to {inline_comment_prefixes: [";", "#"]}
    set iq_config to I.parse_ini("a = it's value ; comment\nb = \"x ; y\" ; tail\nc = 'p # q'\nd = said \"a ; b\" # tail\ne = it's 'fine ; still' ; tail\nf = x 'unterminated ; tail\n", iq_options)
    expect I.get_key(iq_config, "", "a") to be "it's value"
    expect I.get_key(iq_config, "", "b") to be "\"x ; y\""
    expect I.get_key(iq_config, "", "c") to be "'p # q'"
    expect I.get_key(iq_config, "", "d") to be "said \"a ; b\""
    expect I.get_key(iq_config, "", "e") to be "it's 'fine ; still'"
    expect I.get_key(iq_config, "", "f") to be "x 'unterminated"
end
