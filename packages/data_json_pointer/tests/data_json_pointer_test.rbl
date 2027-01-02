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
    set bad_prefix_message to ""
    try
        pointer.parse_json_pointer("foo/bar")
    catch error of Runtime problem
        set bad_prefix to yes
        set bad_prefix_message to to_text(problem.message)
    end

    set bad_escape to no
    set bad_escape_message to ""
    try
        pointer.parse_json_pointer("/a~2b")
    catch error of Runtime problem
        set bad_escape to yes
        set bad_escape_message to to_text(problem.message)
    end

    set trailing_escape to no
    set trailing_escape_message to ""
    try
        pointer.parse_json_pointer("/a~")
    catch error of Runtime problem
        set trailing_escape to yes
        set trailing_escape_message to to_text(problem.message)
    end

    set non_text to no
    set non_text_message to ""
    try
        pointer.parse_json_pointer(42)
    catch error of Runtime problem
        set non_text to yes
        set non_text_message to to_text(problem.message)
    end

    expect bad_prefix to be yes
    expect contains(bad_prefix_message, "data_json_pointer:") to be yes
    expect contains(bad_prefix_message, "must be empty or start with") to be yes
    expect bad_escape to be yes
    expect contains(bad_escape_message, "data_json_pointer:") to be yes
    expect contains(bad_escape_message, "invalid escape sequence") to be yes
    expect trailing_escape to be yes
    expect contains(trailing_escape_message, "data_json_pointer:") to be yes
    expect contains(trailing_escape_message, "invalid escape sequence") to be yes
    expect non_text to be yes
    expect contains(non_text_message, "data_json_pointer:") to be yes
    expect contains(non_text_message, "pointer must be text") to be yes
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
    set message to ""
    try
        pointer.escape_pointer_token(7)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "data_json_pointer:") to be yes
    expect contains(message, "token must be text") to be yes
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
    set missing_key_message to ""
    try
        pointer.resolve_json_pointer(document, "/missing")
    catch error of Runtime problem
        set missing_key to yes
        set missing_key_message to to_text(problem.message)
    end

    set out_of_range to no
    set out_of_range_message to ""
    try
        pointer.resolve_json_pointer(document, "/tags/2")
    catch error of Runtime problem
        set out_of_range to yes
        set out_of_range_message to to_text(problem.message)
    end

    set leading_zero to no
    set leading_zero_message to ""
    try
        pointer.resolve_json_pointer(document, "/tags/01")
    catch error of Runtime problem
        set leading_zero to yes
        set leading_zero_message to to_text(problem.message)
    end

    set not_a_number to no
    set not_a_number_message to ""
    try
        pointer.resolve_json_pointer(document, "/tags/one")
    catch error of Runtime problem
        set not_a_number to yes
        set not_a_number_message to to_text(problem.message)
    end

    set dash_index to no
    set dash_index_message to ""
    try
        pointer.resolve_json_pointer(document, "/tags/-")
    catch error of Runtime problem
        set dash_index to yes
        set dash_index_message to to_text(problem.message)
    end

    expect missing_key to be yes
    expect contains(missing_key_message, "data_json_pointer:") to be yes
    expect contains(missing_key_message, "record has no key") to be yes
    expect out_of_range to be yes
    expect contains(out_of_range_message, "data_json_pointer:") to be yes
    expect contains(out_of_range_message, "is out of range") to be yes
    expect leading_zero to be yes
    expect contains(leading_zero_message, "data_json_pointer:") to be yes
    expect contains(leading_zero_message, "is not a valid array index") to be yes
    expect not_a_number to be yes
    expect contains(not_a_number_message, "data_json_pointer:") to be yes
    expect contains(not_a_number_message, "is not a valid array index") to be yes
    expect dash_index to be yes
    expect contains(dash_index_message, "data_json_pointer:") to be yes
    expect contains(dash_index_message, "does not reference an existing array element") to be yes
end

test "resolve_json_pointer refuses descent into a scalar and non-text tokens"
    import data_json_pointer as pointer
    set document to {name: "Ada"}

    set scalar_descent to no
    set scalar_descent_message to ""
    try
        pointer.resolve_json_pointer(document, "/name/first")
    catch error of Runtime problem
        set scalar_descent to yes
        set scalar_descent_message to to_text(problem.message)
    end

    set non_text_token to no
    set non_text_token_message to ""
    try
        pointer.resolve_json_pointer(document, [1])
    catch error of Runtime problem
        set non_text_token to yes
        set non_text_token_message to to_text(problem.message)
    end

    set non_text_pointer to no
    set non_text_pointer_message to ""
    try
        pointer.resolve_json_pointer(document, 42)
    catch error of Runtime problem
        set non_text_pointer to yes
        set non_text_pointer_message to to_text(problem.message)
    end

    expect scalar_descent to be yes
    expect contains(scalar_descent_message, "data_json_pointer:") to be yes
    expect contains(scalar_descent_message, "cannot descend into") to be yes
    expect non_text_token to be yes
    expect contains(non_text_token_message, "data_json_pointer:") to be yes
    expect contains(non_text_token_message, "must be text") to be yes
    expect non_text_pointer to be yes
    expect contains(non_text_pointer_message, "data_json_pointer:") to be yes
    expect contains(non_text_pointer_message, "pointer must be text") to be yes
end
