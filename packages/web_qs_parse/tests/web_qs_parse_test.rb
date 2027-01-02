// Tests for the web_qs_parse package.

test "web_qs_parse: parse_qs collects single and repeated values"
    import web_qs_parse as Q
    set query to Q.parse_qs("a=1&b=two&a=3")
    expect query.a to be ["1", "3"]
    expect query.b to be ["two"]
end

test "web_qs_parse: parse_qs decodes form escapes and leading question marks"
    import web_qs_parse as Q
    set query to Q.parse_qs("?q=hello+world&word=caf%C3%A9&sym=%26%3D")
    expect query.q to be ["hello world"]
    expect query.word to be ["café"]
    expect query.sym to be ["&="]
end

test "web_qs_parse: parse_qs keeps bare keys and blank values"
    import web_qs_parse as Q
    set query to Q.parse_qs("flag&empty=&x=1&&")
    expect query.flag to be [""]
    expect query.empty to be [""]
    expect query.x to be ["1"]
    expect length(keys(query)) to be 3
end

test "web_qs_parse: parse_qs can drop blank values"
    import web_qs_parse as Q
    set query to Q.parse_qs("a=&b=1&c", {keep_blank_values: no})
    expect length(keys(query)) to be 1
    expect query.b to be ["1"]
end

test "web_qs_parse: parse_qs accepts empty input, nothing, fragments and custom separators"
    import web_qs_parse as Q
    expect length(keys(Q.parse_qs(""))) to be 0
    expect length(keys(Q.parse_qs(nothing))) to be 0
    set with_fragment to Q.parse_qs("?a=1&b=2#section")
    expect with_fragment.a to be ["1"]
    expect with_fragment.b to be ["2"]
    set custom to Q.parse_qs("a=1;b=2;c=3", {separator: ";"})
    expect custom.a to be ["1"]
    expect custom.b to be ["2"]
    expect custom.c to be ["3"]
end

test "web_qs_parse: parse_qs rejects invalid percent escapes and non-text input"
    import web_qs_parse as Q
    set caught to no
    try
        set query to Q.parse_qs("bad=%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set query to Q.parse_qs("bad=%2")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set query to Q.parse_qs(42)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_qs_parse: parse_qs matches form-urlencoded edge cases"
    import web_qs_parse as Q
    set escaped_plus to Q.parse_qs("x=%2B+y")
    expect escaped_plus.x to be ["+ y"]
    set literal_plus to Q.parse_qs("x=a+b")
    expect literal_plus.x to be ["a b"]

    set hash_pair to Q.parse_qs("%23=%23")
    expect collections.field(hash_pair, "#") to be ["#"]

    set first_equals to Q.parse_qs("a=b=c")
    expect first_equals.a to be ["b=c"]

    set empty_key to Q.parse_qs("=x")
    expect length(keys(empty_key)) to be 1
    expect collections.field(empty_key, "") to be ["x"]
end

test "web_qs_parse: parse_qs rejects incomplete and non-hex percent escapes"
    import web_qs_parse as Q
    set caught to no
    try
        Q.parse_qs("a=%")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.parse_qs("a=%2G")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_qs_parse: stringify_qs encodes records and expands list values"
    import web_qs_parse as Q
    expect Q.stringify_qs({a: "1", b: "two words"}) to be "a=1&b=two+words"
    expect Q.stringify_qs({tag: ["red", "blue"]}) to be "tag=red&tag=blue"
    expect Q.stringify_qs({q: "a&b=c", n: 42}) to be "q=a%26b%3Dc&n=42"
    expect Q.stringify_qs({flag: nothing}) to be "flag="
end

test "web_qs_parse: stringify_qs encodes pair lists and record items"
    import web_qs_parse as Q
    set pairs to [["a", "1 2"], {key: "b", value: ["x", "y"]}]
    expect Q.stringify_qs(pairs) to be "a=1+2&b=x&b=y"
end

test "web_qs_parse: stringify_qs builds nested bracket notation"
    import web_qs_parse as Q
    expect Q.stringify_qs({user: {name: "Ada Lovelace", city: "Paris"}}) to be "user%5Bname%5D=Ada+Lovelace&user%5Bcity%5D=Paris"
    expect Q.stringify_qs({items: [{id: "a"}, {id: "b"}]}) to be "items%5B0%5D%5Bid%5D=a&items%5B1%5D%5Bid%5D=b"
end

test "web_qs_parse: stringify_qs preserves nested arrays of scalars"
    import web_qs_parse as Q
    set data to {a: [["x", "y"], ["z"]]}
    set encoded to Q.stringify_qs(data)
    expect encoded to be "a%5B0%5D%5B0%5D=x&a%5B0%5D%5B1%5D=y&a%5B1%5D%5B0%5D=z"
    expect Q.stringify_qs(Q.parse_nested(encoded)) to be encoded
end

test "web_qs_parse: stringify_qs round trips nested bracket arrays"
    import web_qs_parse as Q
    expect Q.stringify_qs(Q.parse_nested("a[][]=x")) to be "a%5B0%5D%5B0%5D=x"
    expect Q.stringify_qs(Q.parse_nested("a[][][]=x")) to be "a%5B0%5D%5B0%5D%5B0%5D=x"
    expect Q.stringify_qs(Q.parse_nested("a[b][][]=x")) to be "a%5Bb%5D%5B0%5D%5B0%5D=x"

    set data to {rows: [{id: "a", tags: [["x", "y"]]}, {id: "b", tags: [["z"]]}]}
    set encoded to Q.stringify_qs(data)
    expect encoded to be "rows%5B0%5D%5Bid%5D=a&rows%5B0%5D%5Btags%5D%5B0%5D%5B0%5D=x&rows%5B0%5D%5Btags%5D%5B0%5D%5B1%5D=y&rows%5B1%5D%5Bid%5D=b&rows%5B1%5D%5Btags%5D%5B0%5D%5B0%5D=z"
    set decoded to Q.parse_nested(encoded)
    expect decoded.rows[0].id to be "a"
    expect decoded.rows[0].tags[0] to be ["x", "y"]
    expect decoded.rows[1].id to be "b"
    expect decoded.rows[1].tags[0] to be ["z"]
    expect Q.stringify_qs(decoded) to be encoded
end

test "web_qs_parse: stringify_qs and merge_params normalize non-text pair keys"
    import web_qs_parse as Q
    expect Q.stringify_qs([[42, "x"]]) to be "42=x"
    expect Q.stringify_qs([[42, {b: "x"}]]) to be "42%5Bb%5D=x"
    expect Q.stringify_qs([[nothing, "x"]]) to be "=x"

    set from_number to Q.merge_params([[42, "x"]], {})
    expect Q.stringify_qs(from_number) to be "42=x"
    set nested_number to Q.merge_params([[42, {b: "x"}]], {})
    expect Q.stringify_qs(nested_number) to be "42%5Bb%5D=x"
    set from_nothing to Q.merge_params([[nothing, "x"]], {})
    expect Q.stringify_qs(from_nothing) to be "=x"
end

test "web_qs_parse: stringify_qs accepts query strings and sorts when asked"
    import web_qs_parse as Q
    expect Q.stringify_qs("b=2&a=1") to be "b=2&a=1"
    expect Q.stringify_qs("b=2&a=1", {sort: yes}) to be "a=1&b=2"
    expect Q.stringify_qs({b: "2", a: "1"}, {sort: yes}) to be "a=1&b=2"
    expect Q.stringify_qs(nothing) to be ""
    expect Q.stringify_qs({}) to be ""
    expect Q.stringify_qs([]) to be ""
end

test "web_qs_parse: stringify_qs and parse_qs round trip"
    import web_qs_parse as Q
    set encoded to Q.stringify_qs({q: "hello world", tag: ["a&b", "café"], n: 42})
    expect encoded to be "q=hello+world&tag=a%26b&tag=caf%C3%A9&n=42"
    set decoded to Q.parse_qs(encoded)
    expect decoded.q to be ["hello world"]
    expect decoded.tag to be ["a&b", "café"]
    expect decoded.n to be ["42"]
end

test "web_qs_parse: stringify_qs rejects malformed input"
    import web_qs_parse as Q
    set caught to no
    try
        Q.stringify_qs(42)
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.stringify_qs([["only-key"]])
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.stringify_qs([42])
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_qs_parse: parse_nested builds nested records and arrays"
    import web_qs_parse as Q
    set query to Q.parse_nested("a=1&b[c]=2&b[d]=3")
    expect query.a to be "1"
    expect query.b.c to be "2"
    expect query.b.d to be "3"

    set tags to Q.parse_nested("tag[]=red&tag[]=blue")
    expect tags.tag to be ["red", "blue"]

    set items to Q.parse_nested("item[0]=zero&item[1]=one&item[3]=three")
    expect items.item[0] to be "zero"
    expect items.item[1] to be "one"
    expect items.item[2] to be nothing
    expect items.item[3] to be "three"
end

test "web_qs_parse: parse_nested handles deep bracket paths and encoded names"
    import web_qs_parse as Q
    set query to Q.parse_nested("?user%5Bname%5D=Ada+Lovelace&user[address][city]=Paris")
    expect query.user.name to be "Ada Lovelace"
    expect query.user.address.city to be "Paris"

    set appended to Q.parse_nested("rows[][id]=a&rows[][id]=b")
    expect appended.rows[0].id to be "a"
    expect appended.rows[1].id to be "b"
end

test "web_qs_parse: parse_nested combines repeated leaf values"
    import web_qs_parse as Q
    set flat to Q.parse_nested("a=1&a=2&a=3")
    expect flat.a to be ["1", "2", "3"]
    set nested to Q.parse_nested("a[b]=1&a[b]=2")
    expect nested.a.b to be ["1", "2"]
end

test "web_qs_parse: parse_nested handles empty input and rejects bad escapes"
    import web_qs_parse as Q
    expect length(keys(Q.parse_nested(""))) to be 0
    expect length(keys(Q.parse_nested(nothing))) to be 0

    set caught to no
    try
        set query to Q.parse_nested("bad=%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_qs_parse: merge_params overlays records and keeps key order"
    import web_qs_parse as Q
    set merged to Q.merge_params({a: "1", b: "2"}, {b: "20", c: "3"})
    expect merged.a to be "1"
    expect merged.b to be "20"
    expect merged.c to be "3"
    set names to keys(merged)
    expect names[0] to be "a"
    expect names[1] to be "b"
    expect names[2] to be "c"
end

test "web_qs_parse: merge_params deeply merges nested records"
    import web_qs_parse as Q
    set base to {user: {name: "Ada", role: "admin"}}
    set overlay to {user: {role: "user", city: "London"}}
    set merged to Q.merge_params(base, overlay)
    expect merged.user.name to be "Ada"
    expect merged.user.role to be "user"
    expect merged.user.city to be "London"
end

test "web_qs_parse: merge_params accepts query strings and pair lists"
    import web_qs_parse as Q
    set from_text to Q.merge_params("a=1&b=2", "?b=20&c=3")
    expect Q.stringify_qs(from_text) to be "a=1&b=20&c=3"
    set from_pairs to Q.merge_params([["a", "1"], ["b", "2"]], [["b", "20"]])
    expect from_pairs.a to be "1"
    expect from_pairs.b to be "20"
end

test "web_qs_parse: merge_params folds a list of collections and handles nothing"
    import web_qs_parse as Q
    set merged to Q.merge_params([{a: "1", b: "2"}, {b: "20"}, "?c=3&a=9"])
    expect merged.a to be "9"
    expect merged.b to be "20"
    expect merged.c to be "3"

    set only_overlay to Q.merge_params(nothing, {a: "1"})
    expect only_overlay.a to be "1"
    set only_base to Q.merge_params({a: "1"}, nothing)
    expect only_base.a to be "1"
end

test "web_qs_parse: merge_params lets overlay lists replace base lists"
    import web_qs_parse as Q
    set merged to Q.merge_params({tag: ["red"]}, {tag: ["blue", "green"]})
    expect merged.tag to be ["blue", "green"]
end

test "web_qs_parse: merge_params rejects malformed collections"
    import web_qs_parse as Q
    set caught to no
    try
        set merged to Q.merge_params(42, {a: "1"})
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set merged to Q.merge_params([["only-key"]], {a: "1"})
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_qs_parse: parse_nested and stringify_qs round trip nested data"
    import web_qs_parse as Q
    set original to Q.parse_nested("user[name]=Ada&user[address][city]=Paris&tag[]=red&tag[]=blue")
    set encoded to Q.stringify_qs(original)
    set decoded to Q.parse_nested(encoded)
    expect decoded.user.name to be "Ada"
    expect decoded.user.address.city to be "Paris"
    expect decoded.tag to be ["red", "blue"]
end

test "web_qs_parse: merge_params reads bracket notation from query strings"
    import web_qs_parse as Q
    set merged to Q.merge_params({user: {name: "Ada", role: "admin"}}, "?user[role]=user&user[city]=London")
    expect merged.user.name to be "Ada"
    expect merged.user.role to be "user"
    expect merged.user.city to be "London"

    set from_query to Q.merge_params("user[name]=Ada", "user[role]=user")
    expect from_query.user.name to be "Ada"
    expect from_query.user.role to be "user"
end

test "web_qs_parse: merge_params reads bracket notation from pair lists"
    import web_qs_parse as Q
    set merged to Q.merge_params({user: {name: "Ada"}}, [["user[role]", "user"], ["user[city]", "London"]])
    expect merged.user.name to be "Ada"
    expect merged.user.role to be "user"
    expect merged.user.city to be "London"
end

test "web_qs_parse: merge_params combines repeated keys within a collection"
    import web_qs_parse as Q
    set from_text to Q.merge_params("a=1&a=2", {})
    expect from_text.a to be ["1", "2"]

    set from_pairs to Q.merge_params([["a", "1"], ["a", "2"]], {})
    expect from_pairs.a to be ["1", "2"]

    set across_collections to Q.merge_params("a=1", "a=2")
    expect across_collections.a to be "2"
end

test "web_qs_parse: parse_nested promotes lists to records for named children"
    import web_qs_parse as Q
    set mixed to Q.parse_nested("a[]=1&a[b]=2")
    expect length(keys(mixed.a)) to be 2
    expect collections.field(mixed.a, "0") to be "1"
    expect mixed.a.b to be "2"

    set multiple to Q.parse_nested("a[]=1&a[]=2&a[b]=3")
    expect length(keys(multiple.a)) to be 3
    expect collections.field(multiple.a, "1") to be "2"
    expect multiple.a.b to be "3"
end

test "web_qs_parse: parse_nested preserves zero-padded bracket keys"
    import web_qs_parse as Q
    set parsed to Q.parse_nested("a[01]=x&a[1]=y")
    expect length(keys(parsed.a)) to be 2
    expect collections.field(parsed.a, "01") to be "x"
    expect collections.field(parsed.a, "1") to be "y"
    expect Q.stringify_qs(parsed) to be "a%5B01%5D=x&a%5B1%5D=y"
end

test "web_qs_parse: parse_nested appends empty brackets after named keys"
    import web_qs_parse as Q
    set after_named to Q.parse_nested("a[b]=1&a[]=2")
    expect after_named.a.b to be "1"
    expect collections.field(after_named.a, "0") to be "2"
    expect length(keys(after_named.a)) to be 2
    expect Q.stringify_qs(after_named) to be "a%5Bb%5D=1&a%5B0%5D=2"

    set interleaved to Q.parse_nested("a[]=1&a[b]=2&a[]=3")
    expect collections.field(interleaved.a, "0") to be "1"
    expect interleaved.a.b to be "2"
    expect collections.field(interleaved.a, "1") to be "3"
    expect length(keys(interleaved.a)) to be 3
    expect Q.stringify_qs(interleaved) to be "a%5B0%5D=1&a%5Bb%5D=2&a%5B1%5D=3"

    set root_empty to Q.parse_nested("=x")
    expect length(keys(root_empty)) to be 1
    expect collections.field(root_empty, "") to be "x"
    expect Q.stringify_qs(root_empty) to be "=x"
end

test "web_qs_parse: parse_nested rejects oversized array indices quickly"
    import web_qs_parse as Q
    set caught to no
    try
        set query to Q.parse_nested("a[2000000]=x")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set query to Q.parse_nested("a[11]=x", {max_array_index: 10})
    catch error
        set caught to yes
    end
    expect caught to be yes

    set allowed to Q.parse_nested("a[10]=x", {max_array_index: 10})
    expect length(allowed.a) to be 11

    set caught to no
    try
        set query to Q.merge_params("a[2000000]=x", {})
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_qs_parse: merge_params validates max_array_index"
    import web_qs_parse as Q
    set caught to no
    try
        Q.merge_params("a[1]=x", {}, {max_array_index: -1})
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.merge_params("a[1]=x", {}, {max_array_index: "many"})
    catch error
        set caught to yes
    end
    expect caught to be yes

    set numeric_text to Q.merge_params("a[1]=x", {}, {max_array_index: "10"})
    expect numeric_text.a[1] to be "x"

    set zero_padded to Q.merge_params("a[01]=x&a[1]=y", {})
    expect length(keys(zero_padded.a)) to be 2
    expect collections.field(zero_padded.a, "01") to be "x"
    expect collections.field(zero_padded.a, "1") to be "y"
end

test "web_qs_parse: parse_nested treats unclosed brackets literally"
    import web_qs_parse as Q
    set malformed to Q.parse_nested("a[b=1")
    expect length(keys(malformed)) to be 1
    expect keys(malformed)[0] to be "a[b"
    expect collections.field(malformed, "a[b") to be "1"
end

test "web_qs_parse: parse_nested honors separator and keep_blank_values"
    import web_qs_parse as Q
    set custom to Q.parse_nested("a=1;b=2;c=3", {separator: ";"})
    expect custom.a to be "1"
    expect custom.b to be "2"
    expect custom.c to be "3"

    set trimmed to Q.parse_nested("a=&b=1", {keep_blank_values: no})
    expect length(keys(trimmed)) to be 1
    expect trimmed.b to be "1"
end

test "web_qs_parse: stringify_qs honors indices and text-input separator"
    import web_qs_parse as Q
    expect Q.stringify_qs({tag: ["red", "blue"]}, {indices: yes}) to be "tag%5B0%5D=red&tag%5B1%5D=blue"
    expect Q.stringify_qs({tag: ["red", "blue"]}) to be "tag=red&tag=blue"
    expect Q.stringify_qs("a=1;b=2", {separator: ";"}) to be "a=1&b=2"
end

test "web_qs_parse: invalid UTF-8 percent sequences raise catchable errors"
    import web_qs_parse as Q
    set caught to no
    try
        set query to Q.parse_qs("a=%FF")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set query to Q.parse_nested("a=%FF")
    catch error
        set caught to yes
    end
    expect caught to be yes
end
