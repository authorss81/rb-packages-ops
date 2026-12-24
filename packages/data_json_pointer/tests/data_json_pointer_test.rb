test "parse_json_pointer reads empty, root and nested pointers"
    import data_json_pointer as pointer
    expect pointer.parse_json_pointer("") to be []
    expect pointer.parse_json_pointer("/foo/bar") to be ["foo", "bar"]
    expect pointer.parse_json_pointer("/") to be [""]
    expect pointer.parse_json_pointer("//") to be ["", ""]
end

test "parse_json_pointer decodes RFC 6901 escapes"
    import data_json_pointer as pointer
    expect pointer.parse_json_pointer("/a~1b/c~0d") to be ["a/b", "c~d"]
    expect pointer.parse_json_pointer("/~01") to be ["~1"]
    expect pointer.parse_json_pointer("/m~0n~1o") to be ["m~n/o"]
end

test "parse_json_pointer refuses malformed pointers"
    import data_json_pointer as pointer

    set bad_prefix to no
    try
        pointer.parse_json_pointer("foo/bar")
    catch problem
        set bad_prefix to yes
    end

    set bad_escape to no
    try
        pointer.parse_json_pointer("/a~2b")
    catch problem
        set bad_escape to yes
    end

    set trailing_escape to no
    try
        pointer.parse_json_pointer("/a~")
    catch problem
        set trailing_escape to yes
    end

    set non_text to no
    try
        pointer.parse_json_pointer(42)
    catch problem
        set non_text to yes
    end

    expect bad_prefix to be yes
    expect bad_escape to be yes
    expect trailing_escape to be yes
    expect non_text to be yes
end

test "escape_pointer_token escapes tilde and slash in the RFC order"
    import data_json_pointer as pointer
    expect pointer.escape_pointer_token("") to be ""
    expect pointer.escape_pointer_token("plain") to be "plain"
    expect pointer.escape_pointer_token("a/b") to be "a~1b"
    expect pointer.escape_pointer_token("m~n") to be "m~0n"
    expect pointer.escape_pointer_token("~1") to be "~01"
    expect pointer.escape_pointer_token("a/b~c") to be "a~1b~0c"
end

test "escape_pointer_token round-trips through parse_json_pointer"
    import data_json_pointer as pointer
    set token to "a/b~c"
    set escaped to pointer.escape_pointer_token(token)
    expect pointer.parse_json_pointer("/" + escaped) to be [token]
end

test "escape_pointer_token refuses a non-text token"
    import data_json_pointer as pointer
    set caught to no
    try
        pointer.escape_pointer_token(7)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "resolve_json_pointer walks records and arrays"
    import data_json_pointer as pointer
    set document to {name: "Ada", active: yes, address: {city: "London", tags: ["math", "code"]}}
    expect pointer.resolve_json_pointer(document, "").name to be "Ada"
    expect pointer.resolve_json_pointer(document, "/name") to be "Ada"
    expect pointer.resolve_json_pointer(document, "/active") to be yes
    expect pointer.resolve_json_pointer(document, "/address/city") to be "London"
    expect pointer.resolve_json_pointer(document, "/address/tags/0") to be "math"
    expect pointer.resolve_json_pointer(document, "/address/tags/1") to be "code"
end

test "resolve_json_pointer accepts an array document and parsed token lists"
    import data_json_pointer as pointer
    set document to json.parse("[10, 20, {\"baz\": \"qux\"}]")
    expect pointer.resolve_json_pointer(document, "/0") to be 10
    expect pointer.resolve_json_pointer(document, "/2/baz") to be "qux"
    expect pointer.resolve_json_pointer(document, ["2", "baz"]) to be "qux"
end

test "resolve_json_pointer decodes escaped keys and empty keys"
    import data_json_pointer as pointer
    set document to json.parse("{\"a/b\": {\"m~n\": 5}, \"\": 7, \"01\": \"leading\", \"-\": \"dash\"}")
    expect pointer.resolve_json_pointer(document, "/a~1b/m~0n") to be 5
    expect pointer.resolve_json_pointer(document, "/") to be 7
    expect pointer.resolve_json_pointer(document, "/01") to be "leading"
    expect pointer.resolve_json_pointer(document, "/-") to be "dash"
end

test "resolve_json_pointer refuses missing keys and bad array indexes"
    import data_json_pointer as pointer
    set document to {name: "Ada", tags: ["math", "code"]}

    set missing_key to no
    try
        pointer.resolve_json_pointer(document, "/missing")
    catch problem
        set missing_key to yes
    end

    set out_of_range to no
    try
        pointer.resolve_json_pointer(document, "/tags/2")
    catch problem
        set out_of_range to yes
    end

    set leading_zero to no
    try
        pointer.resolve_json_pointer(document, "/tags/01")
    catch problem
        set leading_zero to yes
    end

    set not_a_number to no
    try
        pointer.resolve_json_pointer(document, "/tags/one")
    catch problem
        set not_a_number to yes
    end

    set dash_index to no
    try
        pointer.resolve_json_pointer(document, "/tags/-")
    catch problem
        set dash_index to yes
    end

    expect missing_key to be yes
    expect out_of_range to be yes
    expect leading_zero to be yes
    expect not_a_number to be yes
    expect dash_index to be yes
end

test "resolve_json_pointer refuses descent into a scalar and non-text tokens"
    import data_json_pointer as pointer
    set document to {name: "Ada"}

    set scalar_descent to no
    try
        pointer.resolve_json_pointer(document, "/name/first")
    catch problem
        set scalar_descent to yes
    end

    set non_text_token to no
    try
        pointer.resolve_json_pointer(document, [1])
    catch problem
        set non_text_token to yes
    end

    set non_text_pointer to no
    try
        pointer.resolve_json_pointer(document, 42)
    catch problem
        set non_text_pointer to yes
    end

    expect scalar_descent to be yes
    expect non_text_token to be yes
    expect non_text_pointer to be yes
end
