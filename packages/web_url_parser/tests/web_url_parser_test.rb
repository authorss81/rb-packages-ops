// Tests for the web_url_parser package.

test "web_url_parser: parse a full absolute URL"
    import web_url_parser
    set url to web_url_parser.parse("HTTPS://User:pa%20ss@Example.COM:443/a/b?x=1&y=two#frag")
    assert(url.scheme, "https")
    assert(url.username, "User")
    assert(url.password, "pa%20ss")
    assert(url.host, "example.com")
    assert(url.port, 443)
    assert(url.path, "/a/b")
    assert(url.query, "x=1&y=two")
    assert(url.fragment, "frag")
    assert(url.href, "https://User:pa%20ss@example.com:443/a/b?x=1&y=two#frag")
end

test "web_url_parser: parse preserves present-but-empty components"
    import web_url_parser
    set url to web_url_parser.parse("https://example.com/path?#")
    assert(url.scheme, "https")
    assert(url.host, "example.com")
    assert(url.path, "/path")
    assert(url.query, "")
    assert(url.fragment, "")
    assert(url.href, "https://example.com/path?#")
end

test "web_url_parser: parse a relative reference"
    import web_url_parser
    set url to web_url_parser.parse("../images/logo.png?size=2#top")
    assert(url.scheme, nothing)
    assert(url.host, nothing)
    assert(url.port, nothing)
    assert(url.path, "../images/logo.png")
    assert(url.query, "size=2")
    assert(url.fragment, "top")
    assert(url.href, "../images/logo.png?size=2#top")
end

test "web_url_parser: parse a scheme-relative URL"
    import web_url_parser
    set url to web_url_parser.parse("//cdn.example.com/lib.js")
    assert(url.scheme, nothing)
    assert(url.host, "cdn.example.com")
    assert(url.path, "/lib.js")
    assert(url.href, "//cdn.example.com/lib.js")
end

test "web_url_parser: parse an IPv6 authority"
    import web_url_parser
    set url to web_url_parser.parse("http://[2001:DB8::1]:8080/x")
    assert(url.host, "[2001:db8::1]")
    assert(url.port, 8080)
    assert(url.path, "/x")
    assert(url.href, "http://[2001:db8::1]:8080/x")
end

test "web_url_parser: parse an opaque URL"
    import web_url_parser
    set url to web_url_parser.parse("MAILTO:user@example.com?subject=hi")
    assert(url.scheme, "mailto")
    assert(url.host, nothing)
    assert(url.path, "user@example.com")
    assert(url.query, "subject=hi")
    assert(url.href, "mailto:user@example.com?subject=hi")
end

test "web_url_parser: parse an empty host and path"
    import web_url_parser
    set url to web_url_parser.parse("file:///tmp/report.txt")
    assert(url.scheme, "file")
    assert(url.host, "")
    assert(url.path, "/tmp/report.txt")
    assert(url.href, "file:///tmp/report.txt")
end

test "web_url_parser: parse authority with no path"
    import web_url_parser
    set url to web_url_parser.parse("http://example.com")
    assert(url.host, "example.com")
    assert(url.path, "")
    assert(url.href, "http://example.com")
end

test "web_url_parser: parse trims surrounding whitespace"
    import web_url_parser
    set url to web_url_parser.parse("  https://example.com/x  ")
    assert(url.href, "https://example.com/x")
end

test "web_url_parser: parse rejects a non-text input"
    import web_url_parser
    set caught to no
    try
        web_url_parser.parse(42)
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: parse rejects a non-numeric port"
    import web_url_parser
    set caught to no
    try
        set url to web_url_parser.parse("http://example.com:http/")
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: parse rejects an out-of-range port"
    import web_url_parser
    set caught to no
    try
        set url to web_url_parser.parse("http://example.com:65536/")
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: parse rejects an unclosed IPv6 host"
    import web_url_parser
    set caught to no
    try
        set url to web_url_parser.parse("http://[2001:db8::1/")
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: encode_query encodes a record"
    import web_url_parser
    assert(web_url_parser.encode_query({q: "hello world"}), "q=hello+world")
    assert(web_url_parser.encode_query({text: "AZaz09-._~"}), "text=AZaz09-._~")
    assert(web_url_parser.encode_query({word: "café"}), "word=caf%C3%A9")
end

test "web_url_parser: encode_query encodes a list of pairs and records"
    import web_url_parser
    set pairs to [["a", "1 2"], {key: "b", value: "x&y"}]
    assert(web_url_parser.encode_query(pairs), "a=1+2&b=x%26y")
end

test "web_url_parser: encode_query expands list values"
    import web_url_parser
    assert(web_url_parser.encode_query({tag: ["red", "blue"]}), "tag=red&tag=blue")
end

test "web_url_parser: encode_query renders nothing as an empty value"
    import web_url_parser
    assert(web_url_parser.encode_query({flag: nothing}), "flag=")
end

test "web_url_parser: encode_query accepts nothing as an empty query"
    import web_url_parser
    assert(web_url_parser.encode_query(nothing), "")
end

test "web_url_parser: encode_query rejects a non-query value"
    import web_url_parser
    set caught to no
    try
        web_url_parser.encode_query(42)
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: decode_query decodes names and values"
    import web_url_parser
    set query to web_url_parser.decode_query("q=hello+world&name=caf%C3%A9&sym=%2B")
    assert(query.q, "hello world")
    assert(query.name, "café")
    assert(query.sym, "+")
end

test "web_url_parser: decode_query keeps the last duplicate key"
    import web_url_parser
    set query to web_url_parser.decode_query("a=1&a=2&b=3")
    assert(query.a, "2")
    assert(query.b, "3")
end

test "web_url_parser: decode_query treats a bare key as an empty value"
    import web_url_parser
    set query to web_url_parser.decode_query("flag&odd=")
    assert(query.flag, "")
    assert(query.odd, "")
end

test "web_url_parser: decode_query ignores empty separators"
    import web_url_parser
    set query to web_url_parser.decode_query("&&a=1&&")
    assert(query.a, "1")
    assert(length(keys(query)), 1)
end

test "web_url_parser: decode_query handles an empty query"
    import web_url_parser
    set query to web_url_parser.decode_query("")
    assert(length(keys(query)), 0)
end

test "web_url_parser: decode_query rejects invalid percent-encoding"
    import web_url_parser
    set caught to no
    try
        set query to web_url_parser.decode_query("bad=%2")
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: decode_query rejects a bad hex digit"
    import web_url_parser
    set caught to no
    try
        set query to web_url_parser.decode_query("bad=%zz")
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: encode_query and decode_query round trip"
    import web_url_parser
    set encoded to web_url_parser.encode_query([["q", "hello world"], ["tag", "a&b"], ["word", "café"]])
    set decoded to web_url_parser.decode_query(encoded)
    assert(decoded.q, "hello world")
    assert(decoded.tag, "a&b")
    assert(decoded.word, "café")
end

test "web_url_parser: resolve a relative path"
    import web_url_parser
    set base to "http://a/b/c/d;p?q"
    assert(web_url_parser.resolve(base, "g"), "http://a/b/c/g")
    assert(web_url_parser.resolve(base, "./g"), "http://a/b/c/g")
    assert(web_url_parser.resolve(base, "g/"), "http://a/b/c/g/")
    assert(web_url_parser.resolve(base, "/g"), "http://a/g")
    assert(web_url_parser.resolve(base, "../g"), "http://a/b/g")
    assert(web_url_parser.resolve(base, "../../g"), "http://a/g")
end

test "web_url_parser: resolve replaces the authority"
    import web_url_parser
    set base to "http://a/b/c/d;p?q"
    assert(web_url_parser.resolve(base, "//g"), "http://g")
    assert(web_url_parser.resolve(base, "https://other/x"), "https://other/x")
    assert(web_url_parser.resolve("http://a/b/c", "g:h"), "g:h")
end

test "web_url_parser: resolve query and fragment references"
    import web_url_parser
    set base to "http://a/b/c/d;p?q"
    assert(web_url_parser.resolve(base, "?y"), "http://a/b/c/d;p?y")
    assert(web_url_parser.resolve(base, "#s"), "http://a/b/c/d;p?q#s")
    assert(web_url_parser.resolve(base, "g?y#s"), "http://a/b/c/g?y#s")
    assert(web_url_parser.resolve(base, ""), "http://a/b/c/d;p?q")
end

test "web_url_parser: resolve removes dot segments"
    import web_url_parser
    set base to "http://a/b/c/d;p?q"
    assert(web_url_parser.resolve(base, "."), "http://a/b/c/")
    assert(web_url_parser.resolve(base, ".."), "http://a/b/")
    assert(web_url_parser.resolve(base, "../.."), "http://a/")
    assert(web_url_parser.resolve(base, "../../../g"), "http://a/g")
    assert(web_url_parser.resolve(base, "g/./h"), "http://a/b/c/g/h")
    assert(web_url_parser.resolve(base, "g/../h"), "http://a/b/c/h")
    assert(web_url_parser.resolve(base, "./../g"), "http://a/b/g")
    assert(web_url_parser.resolve(base, "g;x=1/./y"), "http://a/b/c/g;x=1/y")
    assert(web_url_parser.resolve(base, "g;x=1/../y"), "http://a/b/c/y")
end

test "web_url_parser: resolve keeps dot segments in query and fragment"
    import web_url_parser
    set base to "http://a/b/c/d;p?q"
    assert(web_url_parser.resolve(base, "g?y/./x"), "http://a/b/c/g?y/./x")
    assert(web_url_parser.resolve(base, "g#s/../x"), "http://a/b/c/g#s/../x")
end

test "web_url_parser: resolve rejects a relative base"
    import web_url_parser
    set caught to no
    try
        web_url_parser.resolve("../a", "b")
    catch error
        set caught to yes
    end
    assert(caught, yes)
end

test "web_url_parser: format a complete URL record"
    import web_url_parser
    set url to {
        scheme: "https",
        username: "user",
        password: "pw",
        host: "example.com",
        port: 8443,
        path: "/a/b",
        query: "x=1",
        fragment: "frag"
    }
    assert(web_url_parser.format(url), "https://user:pw@example.com:8443/a/b?x=1#frag")
end

test "web_url_parser: format a minimal authority URL"
    import web_url_parser
    assert(web_url_parser.format({scheme: "http", host: "example.com"}), "http://example.com")
    assert(web_url_parser.format({host: "example.com", path: "/x"}), "//example.com/x")
end

test "web_url_parser: format an opaque URL"
    import web_url_parser
    assert(web_url_parser.format({scheme: "mailto", path: "user@example.com"}), "mailto:user@example.com")
end

test "web_url_parser: format encodes a query record"
    import web_url_parser
    set url to {scheme: "https", host: "example.com", path: "/search", query: {q: "a b"}}
    assert(web_url_parser.format(url), "https://example.com/search?q=a+b")
end

test "web_url_parser: format preserves empty query and fragment"
    import web_url_parser
    set url to {scheme: "https", host: "example.com", path: "/x", query: "", fragment: ""}
    assert(web_url_parser.format(url), "https://example.com/x?#")
end

test "web_url_parser: format round trips parse"
    import web_url_parser
    set original to "HTTP://User:Pw@Example.COM:8080/a/./b/../c?x=1#f"
    set parsed to web_url_parser.parse(original)
    assert(web_url_parser.format(parsed), parsed.href)
end

test "web_url_parser: format rejects a non-record"
    import web_url_parser
    set caught to no
    try
        web_url_parser.format("https://example.com")
    catch error
        set caught to yes
    end
    assert(caught, yes)
end
