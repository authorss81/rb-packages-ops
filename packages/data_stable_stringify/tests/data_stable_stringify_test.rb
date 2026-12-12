test "stable_stringify sorts object keys and ignores insertion order"
    import data_stable_stringify as stable
    set first to {b: 2, a: 1, meta: {z: yes, y: no}}
    set second to {meta: {y: no, z: yes}, a: 1, b: 2}
    set expected to "{\"a\":1,\"b\":2,\"meta\":{\"y\":false,\"z\":true}}"
    expect stable.stable_stringify(first) to be expected
    expect stable.stable_stringify(second) to be expected
    expect stable.stable_stringify(first) to be stable.stable_stringify(second)
end

test "stable_stringify preserves array order while sorting nested object keys"
    import data_stable_stringify as stable
    set value to {items: [3, {b: 1, a: 2}, [], {}], b: 0}
    expect stable.stable_stringify(value) to be "{\"b\":0,\"items\":[3,{\"a\":2,\"b\":1},[],{}]}"
end

test "stable_stringify handles nested empty objects and arrays"
    import data_stable_stringify as stable
    expect stable.stable_stringify({}) to be "{}"
    expect stable.stable_stringify([]) to be "[]"
    expect stable.stable_stringify({empty_object: {}, empty_array: [], nested: [{a: []}]}) to be "{\"empty_array\":[],\"empty_object\":{},\"nested\":[{\"a\":[]}]}"
end

test "stable_stringify handles JSON primitives and normalises negative zero"
    import data_stable_stringify as stable
    expect stable.stable_stringify(nothing) to be "null"
    expect stable.stable_stringify(yes) to be "true"
    expect stable.stable_stringify(no) to be "false"
    expect stable.stable_stringify(0.0) to be "0"
    expect stable.stable_stringify(-0.0) to be "0"
    expect stable.stable_stringify(1.0) to be "1"
    expect stable.stable_stringify(1.5) to be "1.5"
    expect stable.stable_stringify(-2.25) to be "-2.25"
end

test "stable_stringify uses ECMAScript compatible number boundaries"
    import data_stable_stringify as stable
    expect stable.stable_stringify(100000000000000000000) to be "100000000000000000000"
    expect stable.stable_stringify(1e21) to be "1e+21"
    expect stable.stable_stringify(1.23e22) to be "1.23e+22"
    expect stable.stable_stringify(0.000001) to be "0.000001"
    expect stable.stable_stringify(1e-7) to be "1e-7"
    expect stable.stable_stringify(2.5e-7) to be "2.5e-7"
end

test "escape_json_string escapes quotes backslashes and control characters"
    import data_stable_stringify as stable
    set input to "a\"b\\c\n\t" + "\u0001"
    set expected to "\"a\\\"b\\\\c\\n\\t\\u0001\""
    expect stable.escape_json_string(input) to be expected
end

test "escape_json_string can omit the surrounding quotes"
    import data_stable_stringify as stable
    expect stable.escape_json_string("plain", no) to be "plain"
    expect stable.escape_json_string("a\nb", no) to be "a\\nb"
    expect stable.escape_json_string("quote\"x", "unquoted") to be "quote\\\"x"
end

test "escape_json_string keeps Unicode text and astral characters intact"
    import data_stable_stringify as stable
    expect stable.escape_json_string("é") to be "\"é\""
    expect stable.escape_json_string("😀") to be "\"😀\""
    expect stable.escape_json_string("𝄞 music") to be "\"𝄞 music\""
end

test "escaped strings and keys round-trip through JSON parsing"
    import data_stable_stringify as stable
    set input to "quote\" backslash\\ newline\n tab\t control" + "\u0001"
    set literal to stable.escape_json_string(input)
    expect json.parse(literal) to be input

    set keyed to collections.namedtuple(["line\nbreak", "quote\"key", "plain"], [1, 2, 3])
    set encoded to stable.stable_stringify(keyed)
    set decoded to json.parse(encoded)
    expect collections.field(decoded, "line\nbreak") to be 1
    expect collections.field(decoded, "quote\"key") to be 2
    expect collections.field(decoded, "plain") to be 3
end

test "sort_keys recursively sorts records but leaves arrays in order"
    import data_stable_stringify as stable
    set original to {b: 2, a: {d: 4, c: 3}}
    set sorted to stable.sort_keys(original)
    expect keys(original) to be ["b", "a"]
    expect keys(sorted) to be ["a", "b"]
    expect keys(sorted.a) to be ["c", "d"]
    expect sorted.a.c to be 3

    set sorted_list to stable.sort_keys([{b: 1, a: 2}, {d: 4, c: 3}])
    expect keys(sorted_list[0]) to be ["a", "b"]
    expect keys(sorted_list[1]) to be ["c", "d"]
    expect sorted_list[0].a to be 2
end

test "canonicalize is the canonical serialization alias"
    import data_stable_stringify as stable
    expect stable.canonicalize({b: 1, a: 2}) to be "{\"a\":2,\"b\":1}"
    expect stable.canonicalize([3, 1, 2]) to be "[3,1,2]"
end

test "stable_stringify refuses values that are not JSON compatible"
    import data_stable_stringify as stable
    set caught to no
    try
        stable.stable_stringify(time.duration(5))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "stable_stringify raises a catchable guard for circular or too deep input"
    import data_stable_stringify as stable
    set deep to []
    set count to 0
    while count is less than 600
        set deep to [deep]
        set count to count + 1
    end
    set caught to no
    try
        stable.stable_stringify(deep)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
