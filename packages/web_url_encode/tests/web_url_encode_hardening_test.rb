// Slice 2 hardening tests for web_url_encode: RFC 3986 byte boundaries,
// malformed escapes, invalid UTF-8, form-urlencoded edge cases, builder
// validation, and round-trip invariants.

test "web_url_encode hardening: RFC 3986 unreserved set is exact"
    import web_url_encode as F
    expect F.url_encode_component("ABCDEFGHIJKLMNOPQRSTUVWXYZ") to be "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    expect F.url_encode_component("abcdefghijklmnopqrstuvwxyz") to be "abcdefghijklmnopqrstuvwxyz"
    expect F.url_encode_component("0123456789") to be "0123456789"
    expect F.url_encode_component("-._~") to be "-._~"
    expect F.url_encode_component(" ") to be "%20"
    expect F.url_encode_component("!\"#$%&'()*+,/:;<=>?@[\\]^`{|}") to be "%21%22%23%24%25%26%27%28%29%2A%2B%2C%2F%3A%3B%3C%3D%3E%3F%40%5B%5C%5D%5E%60%7B%7C%7D"
    expect F.url_encode_component("~!*'()") to be "~%21%2A%27%28%29"
end

test "web_url_encode hardening: control bytes and NUL round trip"
    import web_url_encode as F
    expect F.url_encode_component(bytes.text([0])) to be "%00"
    expect F.url_encode_component(bytes.text([9])) to be "%09"
    expect F.url_encode_component(bytes.text([10])) to be "%0A"
    expect F.url_encode_component(bytes.text([13])) to be "%0D"
    expect F.url_encode_component(bytes.text([31])) to be "%1F"
    expect F.url_encode_component(bytes.text([127])) to be "%7F"
    expect length(F.url_decode_component("%00")) to be 1
    expect F.url_decode_component("%00") to be bytes.text([0])
    expect F.url_decode_component("%09%0A%0D") to be bytes.text([9, 10, 13])
    expect F.form_encode_component(bytes.text([0])) to be "%00"
    expect F.form_decode_component("%00") to be bytes.text([0])
end

test "web_url_encode hardening: multibyte UTF-8 boundaries encode and decode"
    import web_url_encode as F
    expect F.url_encode_component("é") to be "%C3%A9"
    expect F.url_encode_component("€") to be "%E2%82%AC"
    expect F.url_encode_component("😀") to be "%F0%9F%98%80"
    expect F.url_decode_component("%c3%a9") to be "é"
    expect F.url_decode_component("%e2%82%ac") to be "€"
    expect F.url_decode_component("%f0%9f%98%80") to be "😀"
    expect F.url_decode_component("%C2%80") to be bytes.text([194, 128])
    expect F.url_decode_component("%DF%BF") to be bytes.text([223, 191])
    expect F.url_decode_component("%E0%A0%80") to be bytes.text([224, 160, 128])
    expect F.url_decode_component("%ED%9F%BF") to be bytes.text([237, 159, 191])
    expect F.url_decode_component("%EF%BF%BF") to be bytes.text([239, 191, 191])
    expect F.url_decode_component("%F0%90%80%80") to be bytes.text([240, 144, 128, 128])
    expect F.url_decode_component("%F4%8F%BF%BF") to be bytes.text([244, 143, 191, 191])
end

test "web_url_encode hardening: valid lowercase and mixed-case escapes"
    import web_url_encode as F
    expect F.url_decode_component("%7e") to be "~"
    expect F.url_decode_component("%7E") to be "~"
    expect F.url_decode_component("%2b") to be "+"
    expect F.url_decode_component("%2B") to be "+"
    expect F.url_decode_component("%41%42%43") to be "ABC"
    expect F.url_decode_component("100%25") to be "100%"
    expect F.url_decode_component("a+b") to be "a+b"
end

test "web_url_encode hardening: truncated and non-hex escapes are rejected"
    import web_url_encode as F
    to wue_h_reject_decode(value)
        try
            F.url_decode_component(value)
        catch error
            give back yes
        end
        give back no
    end
    set bad to ["%", "%2", "%2G", "%G2", "%zz", "% 0", "%+1", "%%41", "abc%", "abc%2", "abc%2G", "%G", "%0G", "%-1", "%_1"]
    for each item in bad
        expect wue_h_reject_decode(item) to be yes
    end
end

test "web_url_encode hardening: invalid UTF-8 byte sequences are rejected"
    import web_url_encode as F
    to wue_h_reject_decode(value)
        try
            F.url_decode_component(value)
        catch error
            give back yes
        end
        give back no
    end
    set bad to ["%FF", "%80", "%C0%AF", "%C1%BF", "%E0%80%80", "%ED%A0%80", "%ED%BF%BF", "%F5%80%80%80", "%C3", "%E2%82", "%F0%9F%98"]
    for each item in bad
        expect wue_h_reject_decode(item) to be yes
    end
    expect wue_h_reject_decode("%F4%90%80%80") to be yes
end

test "web_url_encode hardening: form component codec edge cases"
    import web_url_encode as F
    expect F.form_encode_component("a b+c%") to be "a+b%2Bc%25"
    expect F.form_decode_component("a+b%2Bc%25") to be "a b+c%"
    expect F.form_decode_component("%20") to be " "
    expect F.form_decode_component("+%2B") to be " +"
    expect F.form_encode_component("-._~*") to be "-._~%2A"
    expect F.form_encode_component("\t\n\r") to be "%09%0A%0D"
    expect F.form_decode_component("%09%0A%0D") to be "\t\n\r"
    expect F.form_decode_component("") to be ""
    expect F.form_encode_component("") to be ""
end

test "web_url_encode hardening: form parse handles empty and encoded keys"
    import web_url_encode as F
    expect F.form_urlencoded_parse_pairs("=x") to be [["", "x"]]
    expect F.form_urlencoded_parse_pairs("=") to be [["", ""]]
    set empty_key to F.form_urlencoded_parse("=x")
    expect collections.field(empty_key, "") to be "x"
    set duplicate to F.form_urlencoded_parse("a=1&%61=2")
    expect duplicate.a to be "2"
    expect length(keys(duplicate)) to be 1
    expect F.form_urlencoded_parse_pairs("a+b=c+d&a%2Bb=c%2Bd") to be [["a b", "c d"], ["a+b", "c+d"]]
    expect F.form_urlencoded_parse_pairs("&&a=1&&") to be [["a", "1"]]
end

test "web_url_encode hardening: form parse keeps literal reserved separators"
    import web_url_encode as F
    set multi_question to F.form_urlencoded_parse("??a=1")
    expect collections.field(multi_question, "?a") to be "1"
    set fragment to F.form_urlencoded_parse("a=1#frag")
    expect fragment.a to be "1#frag"
    set semicolon to F.form_urlencoded_parse("a=1;b=2")
    expect semicolon.a to be "1;b=2"
    set encoded to F.form_urlencoded_parse("a=%26%3D&%26=%3D")
    expect encoded.a to be "&="
    expect collections.field(encoded, "&") to be "="
    set equals to F.form_urlencoded_parse("a==b")
    expect equals.a to be "=b"
end

test "web_url_encode hardening: form parse decodes CRLF and Unicode"
    import web_url_encode as F
    set crlf to F.form_urlencoded_parse("h=%0D%0ASet-Cookie:%20x")
    expect crlf.h to be bytes.text([13, 10]) + "Set-Cookie: x"
    set unicode to F.form_urlencoded_parse("caf%C3%A9=%F0%9F%98%80&%E2%82%AC=%C2%A3")
    expect collections.field(unicode, "café") to be "😀"
    expect collections.field(unicode, "€") to be "£"
    expect F.form_urlencoded_parse_pairs("caf%C3%A9=%F0%9F%98%80") to be [["café", "😀"]]
end

test "web_url_encode hardening: form parse rejects bad escapes and bad UTF-8"
    import web_url_encode as F
    to wue_h_reject_parse(value)
        try
            F.form_urlencoded_parse(value)
        catch error
            give back yes
        end
        give back no
    end
    to wue_h_reject_pairs(value)
        try
            F.form_urlencoded_parse_pairs(value)
        catch error
            give back yes
        end
        give back no
    end
    set bad to ["bad=%zz", "bad=%2", "a=%", "a=%FF", "a=%C3", "%E0%80%80=x", "a=%ED%A0%80"]
    for each item in bad
        expect wue_h_reject_parse(item) to be yes
        expect wue_h_reject_pairs(item) to be yes
    end
    expect wue_h_reject_parse(42) to be yes
    expect wue_h_reject_parse(yes) to be yes
    expect wue_h_reject_parse([1, 2]) to be yes
    expect wue_h_reject_pairs(42) to be yes
    expect wue_h_reject_pairs(nothing) to be no
end

test "web_url_encode hardening: builder encodes scalar values and empty keys"
    import web_url_encode as F
    expect F.form_urlencoded_build({b: "2", a: "1"}) to be "b=2&a=1"
    expect F.form_urlencoded_build({a: yes, b: no}) to be "a=yes&b=no"
    expect F.form_urlencoded_build({a: 0, b: 42}) to be "a=0&b=42"
    expect F.form_urlencoded_build({a: "", b: nothing}) to be "a=&b="
    expect F.form_urlencoded_build([["", "x"], ["a", ""]]) to be "=x&a="
    expect F.form_urlencoded_build([[42, 7]]) to be "42=7"
    expect F.form_urlencoded_build([{key: "a"}]) to be "a="
    expect F.form_urlencoded_build([{key: nothing, value: "a"}]) to be "nothing=a"
    expect F.form_urlencoded_build([{key: "tag", value: ["a b", "c+d"]}]) to be "tag=a+b&tag=c%2Bd"
    expect F.form_urlencoded_build({a: []}) to be ""
    expect F.form_urlencoded_build({a: ["x", nothing, ""]}) to be "a=x&a=&a="
    expect F.form_urlencoded_build({tag: ["red", "blue"], q: "a b"}) to be "tag=red&tag=blue&q=a+b"
end

test "web_url_encode hardening: builder rejects malformed containers"
    import web_url_encode as F
    to wue_h_reject_build(value)
        try
            F.form_urlencoded_build(value)
        catch error
            give back yes
        end
        give back no
    end
    expect wue_h_reject_build(42) to be yes
    expect wue_h_reject_build("text") to be yes
    expect wue_h_reject_build(yes) to be yes
    expect wue_h_reject_build([["only-key"]]) to be yes
    expect wue_h_reject_build([["a", "b", "c"]]) to be yes
    expect wue_h_reject_build([[]]) to be yes
    expect wue_h_reject_build([42]) to be yes
    expect wue_h_reject_build([{value: "a"}]) to be yes
    expect wue_h_reject_build([{value: "a"}]) to be yes
    expect wue_h_reject_build({a: {b: 1}}) to be yes
    expect wue_h_reject_build({a: [["b", "c"]]}) to be yes
    expect wue_h_reject_build([[[1], "x"]]) to be yes
    expect wue_h_reject_build([[{a: 1}, "x"]]) to be yes
end

test "web_url_encode hardening: builder and parse pairs round trip with duplicates"
    import web_url_encode as F
    set pairs to [["tag", "red"], ["tag", "blue"], ["q", "hello world"], ["sym", "&="], ["empty", ""]]
    set encoded to F.form_urlencoded_build(pairs)
    expect encoded to be "tag=red&tag=blue&q=hello+world&sym=%26%3D&empty="
    expect F.form_urlencoded_parse_pairs(encoded) to be pairs
    set form to F.form_urlencoded_parse(encoded)
    expect form.tag to be "blue"
    expect form.q to be "hello world"
    expect form.sym to be "&="
    expect form.empty to be ""
end

test "web_url_encode hardening: component and form codecs agree on unreserved bytes"
    import web_url_encode as F
    set unreserved to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    expect F.url_encode_component(unreserved) to be unreserved
    expect F.form_encode_component(unreserved) to be unreserved
    expect F.url_decode_component(unreserved) to be unreserved
    expect F.form_decode_component(unreserved) to be unreserved
end
