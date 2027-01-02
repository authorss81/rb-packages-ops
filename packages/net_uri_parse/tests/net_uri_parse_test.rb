test "net_uri_parse: parse a full absolute URI"
    import net_uri_parse as U
    set uri to U.parse_uri("HTTPS://User:pa%20ss@Example.COM:443/a/b?x=1&y=two#frag")
    expect uri.scheme to be "https"
    expect uri.authority to be "User:pa%20ss@Example.COM:443"
    expect uri.userinfo to be "User:pa%20ss"
    expect uri.username to be "User"
    expect uri.password to be "pa%20ss"
    expect uri.host to be "example.com"
    expect uri.port to be 443
    expect uri.path to be "/a/b"
    expect uri.query to be "x=1&y=two"
    expect uri.fragment to be "frag"
    expect uri.query_params.x to be "1"
    expect uri.query_params.y to be "two"
    expect uri.query_pairs to be [["x", "1"], ["y", "two"]]
    expect uri.href to be "https://User:pa%20ss@example.com:443/a/b?x=1&y=two#frag"
end

test "net_uri_parse: parse preserves present but empty components"
    import net_uri_parse as U
    set uri to U.parse_uri("https://example.com/path?#")
    expect uri.scheme to be "https"
    expect uri.host to be "example.com"
    expect uri.path to be "/path"
    expect uri.query to be ""
    expect uri.fragment to be ""
    expect length(uri.query_pairs) to be 0
    expect length(keys(uri.query_params)) to be 0
    expect uri.href to be "https://example.com/path?#"
end

test "net_uri_parse: parse a relative reference"
    import net_uri_parse as U
    set uri to U.parse_uri("../images/logo.png?size=2#top")
    expect uri.scheme is nothing to be yes
    expect uri.authority is nothing to be yes
    expect uri.host is nothing to be yes
    expect uri.port is nothing to be yes
    expect uri.path to be "../images/logo.png"
    expect uri.query to be "size=2"
    expect uri.fragment to be "top"
    expect uri.href to be "../images/logo.png?size=2#top"
end

test "net_uri_parse: parse a scheme-relative reference"
    import net_uri_parse as U
    set uri to U.parse_uri("//cdn.example.com/lib.js")
    expect uri.scheme is nothing to be yes
    expect uri.authority to be "cdn.example.com"
    expect uri.host to be "cdn.example.com"
    expect uri.path to be "/lib.js"
    expect uri.href to be "//cdn.example.com/lib.js"
end

test "net_uri_parse: parse an IPv6 authority"
    import net_uri_parse as U
    set uri to U.parse_uri("http://[2001:DB8::1]:8080/x")
    expect uri.host to be "[2001:db8::1]"
    expect uri.port to be 8080
    expect uri.path to be "/x"
    expect uri.href to be "http://[2001:db8::1]:8080/x"
end

test "net_uri_parse: parse an opaque URI"
    import net_uri_parse as U
    set uri to U.parse_uri("MAILTO:user@example.com?subject=hi")
    expect uri.scheme to be "mailto"
    expect uri.authority is nothing to be yes
    expect uri.host is nothing to be yes
    expect uri.path to be "user@example.com"
    expect uri.query to be "subject=hi"
    expect uri.href to be "mailto:user@example.com?subject=hi"
end

test "net_uri_parse: parse an empty host with an absolute path"
    import net_uri_parse as U
    set uri to U.parse_uri("file:///tmp/report.txt")
    expect uri.scheme to be "file"
    expect uri.authority to be ""
    expect uri.host to be ""
    expect uri.path to be "/tmp/report.txt"
    expect uri.href to be "file:///tmp/report.txt"
end

test "net_uri_parse: parse an authority with no path"
    import net_uri_parse as U
    set uri to U.parse_uri("http://example.com")
    expect uri.host to be "example.com"
    expect uri.path to be ""
    expect uri.href to be "http://example.com"
end

test "net_uri_parse: parse trims surrounding whitespace"
    import net_uri_parse as U
    set uri to U.parse_uri("  https://example.com/x  ")
    expect uri.href to be "https://example.com/x"
end

test "net_uri_parse: parse user information and empty port"
    import net_uri_parse as U
    set uri to U.parse_uri("http://user:pw@example.com:/x")
    expect uri.userinfo to be "user:pw"
    expect uri.username to be "user"
    expect uri.password to be "pw"
    expect uri.host to be "example.com"
    expect uri.port is nothing to be yes
    expect uri.href to be "http://user:pw@example.com/x"
end

test "net_uri_parse: parse rejects raw and percent-encoded at signs in user information"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://a@b:pw@example.com/x")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set encoded_caught to no
    try
        set uri to U.parse_uri("http://a%40b:pw@example.com/x")
    catch error of Runtime
        set encoded_caught to yes
    end
    expect encoded_caught to be yes

    set uri to U.parse_uri("http://a:pw@example.com/x")
    expect uri.userinfo to be "a:pw"
    expect uri.username to be "a"
    expect uri.password to be "pw"
    expect uri.host to be "example.com"
    expect uri.href to be "http://a:pw@example.com/x"
end

test "net_uri_parse: parse decodes query parameters"
    import net_uri_parse as U
    set uri to U.parse_uri("https://example.com/?a=1&b=two+words&c=%26")
    expect uri.query_params.a to be "1"
    expect uri.query_params.b to be "two words"
    expect uri.query_params.c to be "&"
    expect uri.query_pairs to be [["a", "1"], ["b", "two words"], ["c", "&"]]
end

test "net_uri_parse: parse rejects non-text input"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri(42)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects a non-numeric port"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://example.com:http/")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects an out-of-range port"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://example.com:65536/")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects an unclosed IPv6 host"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://[2001:db8::1/")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects trailing text after an IPv6 host"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://[::1]x/")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: normalize lowercases and removes default ports"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://Example.COM:80/") to be "http://example.com/"
    expect U.normalize_uri("HTTPS://Example.COM:443/x") to be "https://example.com/x"
    expect U.normalize_uri("ftp://Example.COM:21/x") to be "ftp://example.com/x"
    expect U.normalize_uri("ws://Example.COM:80/x") to be "ws://example.com/x"
    expect U.normalize_uri("wss://Example.COM:443/x") to be "wss://example.com/x"
    expect U.normalize_uri("https://Example.COM:8443/x") to be "https://example.com:8443/x"
end

test "net_uri_parse: normalize removes dot segments"
    import net_uri_parse as U
    expect U.normalize_uri("http://example.com/a/./b/../c") to be "http://example.com/a/c"
    expect U.normalize_uri("http://example.com/a/b/../../c") to be "http://example.com/c"
    expect U.normalize_uri("a/./b/../c") to be "a/c"
    expect U.normalize_uri("../a/./b/../c") to be "../a/c"
end

test "net_uri_parse: normalize canonicalizes percent escapes"
    import net_uri_parse as U
    expect U.normalize_uri("http://example.com/%7euser/%2f") to be "http://example.com/~user/%2F"
    expect U.normalize_uri("http://example.com/?q=%41%2f&x=%7e") to be "http://example.com/?q=A%2F&x=~"
    expect U.normalize_uri("http://example.com/#%7e") to be "http://example.com/#~"
end

test "net_uri_parse: normalize combines all syntax normalizations"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://User:pa%20ss@Example.COM:80/a/./b/../c/%7euser?q=%41%2f#%7e") to be "http://User:pa%20ss@example.com/a/c/~user?q=A%2F#~"
end

test "net_uri_parse: normalize accepts a parsed record"
    import net_uri_parse as U
    set parsed to U.parse_uri("HTTP://Example.COM:80/a/./b")
    expect U.normalize_uri(parsed) to be "http://example.com/a/b"
end

test "net_uri_parse: normalize rejects non-text non-record input"
    import net_uri_parse as U
    set caught to no
    try
        U.normalize_uri(42)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: join resolves relative paths"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "g") to be "http://a/b/c/g"
    expect U.join_uri(base, "./g") to be "http://a/b/c/g"
    expect U.join_uri(base, "g/") to be "http://a/b/c/g/"
    expect U.join_uri(base, "../g?x=1") to be "http://a/b/g?x=1"
    expect U.join_uri(base, "../../g") to be "http://a/g"
    expect U.join_uri(base, "/g") to be "http://a/g"
end

test "net_uri_parse: join resolves authorities and empty references"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "//other/x") to be "http://other/x"
    expect U.join_uri(base, "#s") to be "http://a/b/c/d;p?q#s"
    expect U.join_uri(base, "?y=2") to be "http://a/b/c/d;p?y=2"
    expect U.join_uri(base, "") to be "http://a/b/c/d;p?q"
end

test "net_uri_parse: join replaces everything for an absolute reference"
    import net_uri_parse as U
    expect U.join_uri("http://a/b/c/d;p?q", "https://x/y/../z?k=1#f") to be "https://x/z?k=1#f"
end

test "net_uri_parse: join supports relative bases"
    import net_uri_parse as U
    expect U.join_uri("a/b/c", "d") to be "a/b/d"
    expect U.join_uri("a/b/c", "../d") to be "a/d"
end

test "net_uri_parse: join rejects non-text arguments"
    import net_uri_parse as U
    set caught to no
    try
        U.join_uri(42, "b")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.join_uri("http://a/b", 42)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: query_pairs decodes names and values"
    import net_uri_parse as U
    expect U.query_pairs("?tag=red&tag=blue&q=hello+world") to be [["tag", "red"], ["tag", "blue"], ["q", "hello world"]]
    expect U.query_pairs("a=%26&b=caf%C3%A9") to be [["a", "&"], ["b", "café"]]
    expect U.query_pairs("a=1=2") to be [["a", "1=2"]]
end

test "net_uri_parse: query_pairs handles bare names and empty separators"
    import net_uri_parse as U
    expect U.query_pairs("&&flag&odd=&&") to be [["flag", ""], ["odd", ""]]
end

test "net_uri_parse: query_pairs handles empty and nothing input"
    import net_uri_parse as U
    expect U.query_pairs("") to be []
    expect U.query_pairs("?") to be []
    expect U.query_pairs(nothing) to be []
end

test "net_uri_parse: query_pairs rejects non-text and invalid escapes"
    import net_uri_parse as U
    set caught to no
    try
        U.query_pairs(42)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.query_pairs("a=%zz")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.query_pairs("a=%2")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: format_uri round trips a parsed record"
    import net_uri_parse as U
    set uri to U.parse_uri("HTTP://User:Pw@Example.COM:8080/a/./b/../c?x=1#f")
    expect U.format_uri(uri) to be uri.href
end

test "net_uri_parse: format_uri_strict output is accepted unchanged by parse_uri_strict"
    import net_uri_parse as U
    set record to {scheme: "HTTP", host: "Example.COM", path: "/a/../b"}
    set formatted to U.format_uri_strict(record)
    expect formatted to be "http://example.com/b"
    set reparsed to U.parse_uri_strict(formatted)
    expect reparsed.href to be formatted
    expect U.format_uri_strict(reparsed) to be formatted
end

test "net_uri_parse: format_uri rejects a non-record"
    import net_uri_parse as U
    set caught to no
    try
        U.format_uri("https://example.com")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: normalize keeps unresolved relative dot segments"
    import net_uri_parse as U
    expect U.normalize_uri(".") to be ""
    expect U.normalize_uri("..") to be ".."
    expect U.normalize_uri("../..") to be "../.."
    expect U.normalize_uri("../../") to be "../../"
    expect U.normalize_uri("a/../..") to be ".."
    expect U.normalize_uri("a/../../b") to be "../b"
    expect U.normalize_uri("a/b/../../../c") to be "../c"
end

test "net_uri_parse: normalize is idempotent"
    import net_uri_parse as U
    set cases to ["", ".", "..", "../..", "../../", "../", "./", "a/.", "a/..", "a//..", "a//../b", "a//b", "/a/.", "/a/..", "/a//../b", "a/./", "a/../..", "a/../../b", "../a/./b/../c", "a/b/../../c", "a/b/../../../c", "HTTP://Ex%41mple.COM:80/a/./b/../c?q=%41#%7e", "http://[2001:DB8::1]:80/x", "mailto:%7e@example.com"]
    for each c in cases
        set once to U.normalize_uri(c)
        expect U.normalize_uri(once) to be once
    end
end

test "net_uri_parse: normalize decodes host percent escapes"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://Ex%41mple.COM:80/x") to be "http://example.com/x"
    expect U.normalize_uri("http://ex%7eample.com/x") to be "http://ex~ample.com/x"
    expect U.normalize_uri("http://EX%41MPLE.com/x") to be "http://example.com/x"
    expect U.normalize_uri("http://%45XAMPLE.com/x") to be "http://example.com/x"
    set caught to no
    try
        U.normalize_uri("http://ex%2Fample.com/x")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: normalize handles IPv6 and opaque hosts"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://[2001:DB8::1]:80/x") to be "http://[2001:db8::1]/x"
    expect U.normalize_uri("MAILTO:user@example.com?subject=%7e") to be "mailto:user@example.com?subject=~"
    expect U.normalize_uri("URN:example:%7e?q=%41#%7e") to be "urn:example:~?q=A#~"
end

test "net_uri_parse: parse empty and component-only references"
    import net_uri_parse as U
    set empty to U.parse_uri("")
    expect empty.scheme is nothing to be yes
    expect empty.authority is nothing to be yes
    expect empty.path to be ""
    expect empty.query is nothing to be yes
    expect empty.fragment is nothing to be yes
    expect empty.href to be ""

    set query_only to U.parse_uri("?q=1")
    expect query_only.path to be ""
    expect query_only.query to be "q=1"
    expect query_only.href to be "?q=1"

    set fragment_only to U.parse_uri("#f")
    expect fragment_only.path to be ""
    expect fragment_only.fragment to be "f"
    expect fragment_only.href to be "#f"
end

test "net_uri_parse: parse keeps all duplicate query keys and last value"
    import net_uri_parse as U
    set uri to U.parse_uri("/x?a=1&a=2&b=3")
    expect uri.query_params.a to be "2"
    expect uri.query_params.b to be "3"
    expect uri.query_pairs to be [["a", "1"], ["a", "2"], ["b", "3"]]
end

test "net_uri_parse: parse rejects an invalid query escape"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("/x?a=%zz")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse accepts an empty IPv6 port"
    import net_uri_parse as U
    set uri to U.parse_uri("http://[::1]:/x")
    expect uri.host to be "[::1]"
    expect uri.port is nothing to be yes
    expect uri.href to be "http://[::1]/x"
end

test "net_uri_parse: parse rejects malformed authorities and hosts"
    import net_uri_parse as U
    set bads to ["http://example.com:80:90/x", "http://[]/x", "http://[ ]/x", "http://exa mple.com/x", "http://exa\tmple.com/x", "http://ho]st/x", "http://ex%zzample.com/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: join resolves RFC 3986 normal reference examples"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "g:h") to be "g:h"
    expect U.join_uri(base, "g") to be "http://a/b/c/g"
    expect U.join_uri(base, "./g") to be "http://a/b/c/g"
    expect U.join_uri(base, "g/") to be "http://a/b/c/g/"
    expect U.join_uri(base, "/g") to be "http://a/g"
    expect U.join_uri(base, "//g") to be "http://g"
    expect U.join_uri(base, "?y") to be "http://a/b/c/d;p?y"
    expect U.join_uri(base, "g?y") to be "http://a/b/c/g?y"
    expect U.join_uri(base, "#s") to be "http://a/b/c/d;p?q#s"
    expect U.join_uri(base, "g#s") to be "http://a/b/c/g#s"
    expect U.join_uri(base, "g?y#s") to be "http://a/b/c/g?y#s"
    expect U.join_uri(base, ";x") to be "http://a/b/c/;x"
    expect U.join_uri(base, "g;x") to be "http://a/b/c/g;x"
    expect U.join_uri(base, "g;x?y#s") to be "http://a/b/c/g;x?y#s"
    expect U.join_uri(base, "") to be "http://a/b/c/d;p?q"
    expect U.join_uri(base, ".") to be "http://a/b/c/"
    expect U.join_uri(base, "./") to be "http://a/b/c/"
    expect U.join_uri(base, "..") to be "http://a/b/"
    expect U.join_uri(base, "../") to be "http://a/b/"
    expect U.join_uri(base, "../g") to be "http://a/b/g"
    expect U.join_uri(base, "../..") to be "http://a/"
    expect U.join_uri(base, "../../") to be "http://a/"
    expect U.join_uri(base, "../../g") to be "http://a/g"
end

test "net_uri_parse: join resolves RFC 3986 abnormal reference examples"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "../../../g") to be "http://a/g"
    expect U.join_uri(base, "../../../../g") to be "http://a/g"
    expect U.join_uri(base, "/./g") to be "http://a/g"
    expect U.join_uri(base, "/../g") to be "http://a/g"
    expect U.join_uri(base, "g.") to be "http://a/b/c/g."
    expect U.join_uri(base, ".g") to be "http://a/b/c/.g"
    expect U.join_uri(base, "g..") to be "http://a/b/c/g.."
    expect U.join_uri(base, "..g") to be "http://a/b/c/..g"
    expect U.join_uri(base, "./../g") to be "http://a/b/g"
    expect U.join_uri(base, "./g/.") to be "http://a/b/c/g/"
    expect U.join_uri(base, "g/./h") to be "http://a/b/c/g/h"
    expect U.join_uri(base, "g/../h") to be "http://a/b/c/h"
    expect U.join_uri(base, "g;x=1/./y") to be "http://a/b/c/g;x=1/y"
    expect U.join_uri(base, "g;x=1/../y") to be "http://a/b/c/y"
    expect U.join_uri(base, "g?y/./x") to be "http://a/b/c/g?y/./x"
    expect U.join_uri(base, "g?y/../x") to be "http://a/b/c/g?y/../x"
    expect U.join_uri(base, "g#s/./x") to be "http://a/b/c/g#s/./x"
    expect U.join_uri(base, "g#s/../x") to be "http://a/b/c/g#s/../x"
    expect U.join_uri(base, "urn:g") to be "urn:g"
end

test "net_uri_parse: join clamps excess parent segments for relative bases"
    import net_uri_parse as U
    expect U.join_uri("a/b/c", "..") to be "a/"
    expect U.join_uri("a/b/c", "../..") to be "/"
    expect U.join_uri("a/b/c", "../../..") to be "/"
    expect U.join_uri("a/b/c", "../../g") to be "g"
    expect U.join_uri("a/b/c", ".") to be "a/b/"
    expect U.join_uri("a/b/c", "./") to be "a/b/"
    expect U.join_uri("a/b", "..") to be "/"
    expect U.join_uri("a/b", "../..") to be "/"
    expect U.join_uri("a", "..") to be "/"
    expect U.join_uri("a/b/c", "../../../g") to be "g"
    expect U.join_uri("a/b/c", "../d") to be "a/d"
    expect U.join_uri("a/b/c", "g/..") to be "a/b/"
end

test "net_uri_parse: join resolves relative bases with absolute references"
    import net_uri_parse as U
    expect U.join_uri("a/b/c", "/./g") to be "/g"
    expect U.join_uri("a/b/c", "/../g") to be "/g"
    expect U.join_uri("a/b/", "../c") to be "a/c"
    expect U.join_uri("a//b/c", "../d") to be "a/d"
    expect U.join_uri("a/b/c", "../../g?x=1#f") to be "g?x=1#f"
    expect U.join_uri("", "..") to be "/"
    expect U.join_uri("", "a/../b") to be "b"
    set caught to no
    try
        U.join_uri("", "http://x/a b")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        U.join_uri("", "http://x/a" + bytes.text([0]) + "b")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    expect U.join_uri("", "http://EXAMPLE.COM:80/a/../b") to be "http://example.com:80/b"
end

test "net_uri_parse: parse accepts valid IP literals"
    import net_uri_parse as U
    set goods to ["http://[2001:DB8::1]/x", "http://[::1]/x", "http://[::]/x", "http://[1:2:3:4:5:6:7:8]/x", "http://[::ffff:192.168.1.1]/x", "http://[2001:db8::192.0.2.1]/x", "http://[1:2:3:4:5:6:192.0.2.1]/x", "http://[fe80::1]/x"]
    for each good in goods
        set uri to U.parse_uri(good)
        expect uri.host is nothing to be no
    end
    expect U.parse_uri("http://[v1.a]/x").host to be "[v1.a]"
    expect U.parse_uri("http://[vF.foo:bar]/x").host to be "[vf.foo:bar]"
    expect U.parse_uri("http://[fe80::1]/x").host to be "[fe80::1]"
end

test "net_uri_parse: parse rejects malformed IP literals"
    import net_uri_parse as U
    set bads to ["http://[not-an-ipv6]/x", "http://[gggg::zzzz]/x", "http://[1:2:3:4:5:6:7:8:9]/x", "http://[::1::]/x", "http://[1:::2]/x", "http://[12345::]/x", "http://[::ffff:192.168.1.256]/x", "http://[::ffff:01.2.3.4]/x", "http://[v1.]/x", "http://[v.a]/x", "http://[::1%25]/x", "http://[::1%eth%zz]/x", "http://[::1%eth0<]/x", "http://[::1%eth0\"]/x", "http://[::1%eth:0]/x", "http://[::1%eth0]/x", "http://[::1%]/x", "http://[::1%25eth%zz]/x", "http://[::1%25eth0%4]/x", "http://[fe80::1%25eth0]/x", "http://[FE80::1%25ETH0]/x", "http://[::1%25en-0]/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse rejects invalid percent escapes in path fragment and userinfo"
    import net_uri_parse as U
    set bads to ["http://example.com/%zz", "http://example.com/%4", "http://example.com/%", "http://example.com/#%zz", "http://example.com/#%4", "http://example.com/#%", "http://us%zzer@example.com/x", "http://us%4@example.com/x", "http://us%@example.com/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize rejects invalid percent escapes in path fragment and userinfo"
    import net_uri_parse as U
    set bads to ["http://example.com/%zz", "http://example.com/%4", "http://example.com/%", "http://example.com/#%zz", "http://example.com/#%4", "http://example.com/#%", "http://us%zzer@example.com/x", "http://us%4@example.com/x", "http://us%@example.com/x"]
    for each bad in bads
        set caught to no
        try
            U.normalize_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize preserves trailing separators after dot segments"
    import net_uri_parse as U
    expect U.normalize_uri("a//..") to be "a/"
    expect U.normalize_uri("a/b//..") to be "a/b/"
    expect U.normalize_uri("a///..") to be "a//"
    expect U.normalize_uri("a//../b") to be "a/b"
end

test "net_uri_parse: parse accepts port boundaries"
    import net_uri_parse as U
    expect U.parse_uri("http://example.com:0/x").port to be 0
    expect U.parse_uri("http://example.com:65535/x").port to be 65535
    expect U.parse_uri("http://[::1]:0/x").port to be 0
    expect U.parse_uri("http://[::1]:65535/x").port to be 65535
end

test "net_uri_parse: parse rejects out-of-range and negative ports"
    import net_uri_parse as U
    set bads to ["http://example.com:65536/x", "http://example.com:-1/x", "http://example.com:999999999999999999999/x", "http://[::1]:65536/x", "http://[::1]:-1/x", "http://[::1]:999999999999999999999/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse accepts IPv4-in-IPv6 boundary octets"
    import net_uri_parse as U
    set goods to ["http://[::ffff:0.0.0.0]/x", "http://[::ffff:255.255.255.255]/x", "http://[2001:db8::0.0.0.0]/x", "http://[2001:db8::255.255.255.255]/x"]
    for each good in goods
        set uri to U.parse_uri(good)
        expect uri.host is nothing to be no
    end
end

test "net_uri_parse: parse rejects IPv4-in-IPv6 octets above the boundary"
    import net_uri_parse as U
    set bads to ["http://[::ffff:256.0.0.0]/x", "http://[::ffff:255.255.255.256]/x", "http://[::ffff:999.1.1.1]/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse rejects raw whitespace control and unsafe characters"
    import net_uri_parse as U
    set backtick to bytes.text([96])
    set open_brace to bytes.text([123])
    set close_brace to bytes.text([125])
    set backslash to bytes.text([92])
    set quote to bytes.text([34])
    set bads to [
        "http://example.com/a b",
        "http://example.com/a\tb",
        "http://example.com/a\nb",
        "http://example.com/?a b",
        "http://example.com/?a\tb",
        "http://example.com/?a\nb",
        "http://example.com/#a b",
        "http://example.com/#a\tb",
        "http://us er@example.com/",
        "http://us\ter@example.com/",
        "http://example.com/<x>",
        "http://example.com/>x<",
        "http://example.com/a|b",
        "http://example.com/a^b",
        "http://example.com/a" + backtick + "b",
        "http://example.com/a" + open_brace + "b" + close_brace,
        "http://example.com/a" + backslash + "b",
        "http://example.com/a" + quote + "b",
        "http://example.com/?q=" + backslash,
        "http://example.com/#" + open_brace,
        "http://us" + backslash + "er@example.com/"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize rejects raw whitespace and unsafe characters"
    import net_uri_parse as U
    set bads to [
        "http://example.com/a b",
        "http://example.com/?a b",
        "http://example.com/#a b",
        "http://us er@example.com/",
        "http://example.com/a" + bytes.text([92]) + "b",
        "http://example.com/a" + bytes.text([124]) + "b"
    ]
    for each bad in bads
        set caught to no
        try
            U.normalize_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse rejects invalid percent escapes across every component"
    import net_uri_parse as U
    set bads to [
        "http://example.com/%G0",
        "http://example.com/%0G",
        "http://example.com/?a=%G0",
        "http://example.com/?a=%0G",
        "http://example.com/#%G0",
        "http://example.com/#%0G",
        "http://us%G0er@example.com/",
        "http://us%0Ger@example.com/",
        "http://ex%G0ample.com/",
        "http://ex%0Gample.com/",
        "http://[::1%25eth%G0]/x",
        "http://[::1%25eth%0G]/x"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse round trips edge-case references and components"
    import net_uri_parse as U
    set cases to [
        "http://example.com",
        "http://example.com/",
        "http://example.com:0/",
        "http://example.com:65535/x",
        "file:///tmp/a%20b",
        "//cdn.example.com/x",
        "../a/./b",
        "mailto:user@example.com?subject=hi#f",
        "urn:example:a%2Fb?q=%7e#%2f",
        "http://user:@example.com/",
        "http://:pw@example.com/",
        "http://a:pw@example.com/",
        "http://example.com/?#",
        "http://[::1]:8080/x",
        "http://[fe80::1]:80/x",
        "http://[v1.a]/x",
        "http://example.com/a!$&'()*+,;=:@~",
        "http://example.com/?a=1&b=two+words",
        "http://example.com/#frag?x/y",
        "http://example.com/café?q=é#é"
    ]
    for each c in cases
        set parsed to U.parse_uri(c)
        expect U.format_uri(parsed) to be parsed.href
        set reparsed to U.parse_uri(parsed.href)
        expect reparsed.href to be parsed.href
    end
end

test "net_uri_parse: parse accepts valid IP literals and IPvFuture while rejecting zones"
    import net_uri_parse as U
    set goods to [
        "http://[::ffff:192.168.1.1]/x",
        "http://[fe80::1]/x",
        "http://[1:2:3:4:5:6:7::]/x",
        "http://[::1:2:3:4:5:6:7]/x",
        "http://[v1.!$&'()*+,;=:]/x"
    ]
    for each good in goods
        set uri to U.parse_uri(good)
        expect uri.host is nothing to be no
    end
    expect U.parse_uri("http://[FE80::1]/x").host to be "[fe80::1]"
    expect U.parse_uri("http://[vF.Foo:Bar]/x").host to be "[vf.foo:bar]"

    set bads to [
        "http://[::ffff:192.168.1.1%25eth0]/x",
        "http://[fe80::1%25en-0]/x",
        "http://[FE80::1%25ETH0]/x",
        "http://[::1%25en-0_1.~]/x",
        "http://[::1%eth0]/x"
    ]
    for each bad in bads
        set caught to no
        set message to ""
        try
            U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
            set message to error.message
        end
        expect caught to be yes
        expect text.contains(message, "net_uri_parse: ") to be yes
    end
end

test "net_uri_parse: parse rejects additional malformed IP literals and zones"
    import net_uri_parse as U
    set bads to [
        "http://[1:2:3]/x",
        "http://[:1:2:3:4:5:6:7]/x",
        "http://[1:2:3:4:5:6:7:]/x",
        "http://[::ffff:1.2.3]/x",
        "http://[::ffff:1.2.3.4.5]/x",
        "http://[::ffff:1.2.3.4x]/x",
        "http://[1.2.3.4]/x",
        "http://[vG.a]/x",
        "http://[v1.a%20]/x",
        "http://[v1.a/b]/x",
        "http://[v1]/x",
        "http://[fe80::1%25eth0!]/x",
        "http://[fe80::1%25eth0%2]/x",
        "http://[fe80::1%25eth0%zz]/x",
        "http://[fe80::1%25%00]/x",
        "http://[fe80::1%25eth%2F0]/x",
        "http://[fe80::1%25en%2D0]/x",
        "http://[fe80::1%25en%30]/x",
        "http://[fe80::1%25]/x",
        "http://[fe80::1%25eth0]/x",
        "http://[::ffff:192.168.1.1%25eth0]/x",
        "http://[fe80::1%25en-0]/x"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse rejects additional malformed ports"
    import net_uri_parse as U
    set bads to [
        "http://example.com:+80/x",
        "http://example.com: 80/x",
        "http://example.com:80 /x",
        "http://example.com:8,0/x",
        "http://example.com:8.0/x",
        "http://example.com:0x50/x",
        "http://example.com:8_0/x",
        "http://example.com:80a/x",
        "http://example.com:8[0]/x",
        "http://[::1]:+80/x",
        "http://[::1]:80a/x"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: query_pairs handles plus equals and empty-name edges"
    import net_uri_parse as U
    expect U.query_pairs("+") to be [[" ", ""]]
    expect U.query_pairs("+=+") to be [[" ", " "]]
    expect U.query_pairs("a=%2B") to be [["a", "+"]]
    expect U.query_pairs("a=+") to be [["a", " "]]
    expect U.query_pairs("a=%20") to be [["a", " "]]
    expect U.query_pairs("=") to be [["", ""]]
    expect U.query_pairs("=&=") to be [["", ""], ["", ""]]
    expect U.query_pairs("a==b") to be [["a", "=b"]]
    expect U.query_pairs("a=b=c") to be [["a", "b=c"]]
    expect U.query_pairs("a=1&a=2") to be [["a", "1"], ["a", "2"]]
    expect U.query_pairs("café=é") to be [["café", "é"]]
    expect U.query_pairs("a=%00") to be [["a", bytes.text([0])]]
end

test "net_uri_parse: parse records decoded query names that are not identifiers"
    import net_uri_parse as U
    set uri to U.parse_uri("https://example.com/?1=one&%20=space&a-b=dash&a.b=dot&caf%C3%A9=ok")
    expect length(uri.query_pairs) to be 5
    expect keys(uri.query_params) to be ["1", "%20", "a%2Db", "a%2Eb", "caf%C3%A9"]
    expect uri.query_pairs[0] to be ["1", "one"]
    expect uri.query_pairs[4] to be ["café", "ok"]
end

test "net_uri_parse: normalize handles additional syntax boundaries"
    import net_uri_parse as U
    expect U.normalize_uri("http://example.com/a%20b") to be "http://example.com/a%20b"
    expect U.normalize_uri("http://example.com/a%2Db") to be "http://example.com/a-b"
    expect U.normalize_uri("http://example.com/%41%42%43") to be "http://example.com/ABC"
    for each bad_encoded_dot in ["http://example.com/%2E%2E/a", "http://example.com/a/%2E%2E/b"]
        set caught to no
        try
            U.normalize_uri(bad_encoded_dot)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    expect U.normalize_uri("http://example.com/?q=a+b") to be "http://example.com/?q=a+b"
    expect U.normalize_uri("http://example.com/?q=%C3%A9") to be "http://example.com/?q=%C3%A9"
    expect U.normalize_uri("http://example.com/café") to be "http://example.com/café"
    set trailing_dot_caught to no
    try
        U.normalize_uri("HTTP://EXAMPLE.COM.:80/")
    catch error of Runtime
        set trailing_dot_caught to yes
    end
    expect trailing_dot_caught to be yes
    expect U.normalize_uri("HTTP://Example.COM:00080/x") to be "http://example.com/x"
    expect U.normalize_uri("git://Example.COM:9418/x") to be "git://example.com:9418/x"
    expect U.normalize_uri("HTTP://[FE80::1]:80/x") to be "http://[fe80::1]/x"
    expect U.normalize_uri("HTTP://[vF.Foo:Bar]/x") to be "http://[vf.foo:bar]/x"
    expect U.normalize_uri("http://example.com:0/x") to be "http://example.com:0/x"
end

test "net_uri_parse: normalize stays idempotent on extended corpus"
    import net_uri_parse as U
    set cases to [
        "http://example.com/a%20b",
        "http://example.com/%41%42%43",
        "http://example.com/a/./b/../c",
        "http://example.com/?q=a+b",
        "http://example.com/?q=%C3%A9",
        "http://example.com/café",
        "git://Example.COM:9418/x",
        "HTTP://[FE80::1]:80/x",
        "HTTP://[vF.Foo:Bar]/x",
        "http://user:@example.com/",
        "http://a:pw@example.com/",
        "urn:example:a%2Fb?q=%7e#%2f",
        "file:///tmp/a%20b"
    ]
    for each c in cases
        set once to U.normalize_uri(c)
        expect U.normalize_uri(once) to be once
    end
end

test "net_uri_parse: normalize collapses a long mixed dot-segment path"
    import net_uri_parse as U
    set parts to []
    set expected_parts to []
    set index to 0
    while index < 400
        set parts to push(parts, "seg" + to_text(index))
        set parts to push(parts, ".")
        set parts to push(parts, "..")
        set parts to push(parts, "keep" + to_text(index))
        set expected_parts to push(expected_parts, "keep" + to_text(index))
        set index to index + 1
    end
    set path to "/" + text.join(parts, "/")
    set expected to "/" + text.join(expected_parts, "/")
    set normalized to U.normalize_uri("http://example.com" + path)
    expect normalized to be "http://example.com" + expected
    expect U.normalize_uri(normalized) to be normalized
end

test "net_uri_parse: join clamps hundreds of parent and current segments"
    import net_uri_parse as U
    set parents to []
    set index to 0
    while index < 500
        set parents to push(parents, "../")
        set index to index + 1
    end
    expect U.join_uri("http://a/b/c/d;p?q", text.join(parents, "") + "g") to be "http://a/g"

    set currents to []
    set index to 0
    while index < 500
        set currents to push(currents, "./")
        set index to index + 1
    end
    expect U.join_uri("http://a/b/c/d;p?q", text.join(currents, "") + "g") to be "http://a/b/c/g"
end

test "net_uri_parse: query parsing handles hundreds of pairs and duplicates"
    import net_uri_parse as U
    set parts to []
    set index to 0
    while index < 500
        set parts to push(parts, "k" + to_text(index) + "=v" + to_text(index))
        set index to index + 1
    end
    set parts to push(parts, "dup=first")
    set parts to push(parts, "dup=second")
    set query to text.join(parts, "&")

    set pairs to U.query_pairs("?" + query)
    expect length(pairs) to be 502
    expect pairs[0] to be ["k0", "v0"]
    expect pairs[499] to be ["k499", "v499"]
    expect pairs[501] to be ["dup", "second"]

    set uri to U.parse_uri("https://example.com/p?" + query)
    expect length(uri.query_pairs) to be 502
    expect length(keys(uri.query_params)) to be 501
    expect uri.query_params.dup to be "second"
end

test "net_uri_parse: normalize handles hundreds of percent escapes"
    import net_uri_parse as U
    set encoded_parts to []
    set expected_parts to []
    set index to 0
    while index < 300
        set encoded_parts to push(encoded_parts, "%7e")
        set expected_parts to push(expected_parts, "~")
        set index to index + 1
    end
    set path to "/" + text.join(encoded_parts, "/")
    set expected to "/" + text.join(expected_parts, "/")
    expect U.normalize_uri("http://example.com" + path) to be "http://example.com" + expected

    set escape_parts to []
    set slash_expected_parts to []
    set index to 0
    while index < 300
        set escape_parts to push(escape_parts, "%2f")
        set slash_expected_parts to push(slash_expected_parts, "%2F")
        set index to index + 1
    end
    set escaped_path to "/" + text.join(escape_parts, "/")
    set escaped_expected to "/" + text.join(slash_expected_parts, "/")
    expect U.normalize_uri("http://example.com" + escaped_path) to be "http://example.com" + escaped_expected
end

test "net_uri_parse: parse and normalize agree on percent-encoded hosts"
    import net_uri_parse as U
    set cases to [
        ["http://ex%41mple.com/x", "example.com"],
        ["http://%6cocalhost/", "localhost"],
        ["http://127%2e0%2e0%2e1/", "127.0.0.1"],
        ["http://ex%7eample.com/", "ex~ample.com"]
    ]
    for each c in cases
        set parsed to U.parse_uri(c[0])
        expect parsed.host to be c[1]
        set normalized to U.parse_uri(U.normalize_uri(c[0]))
        expect normalized.host to be parsed.host
    end
    expect U.normalize_uri("http://ex%41mple.com/x") to be "http://example.com/x"

    set caught to no
    try
        U.parse_uri("http://ex%2Fample.com/x")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects C1 and Unicode format controls"
    import net_uri_parse as U
    set bads to [
        "http://x/a" + bytes.text([0]) + "b",
        "http://x/a" + bytes.text([194, 128]) + "b",
        "http://x/a" + bytes.text([194, 133]) + "b",
        "http://x/a" + bytes.text([194, 173]) + "b",
        "http://x/a" + bytes.text([216, 156]) + "b",
        "http://x/a" + bytes.text([226, 128, 139]) + "b",
        "http://x/a" + bytes.text([226, 128, 143]) + "b",
        "http://x/a" + bytes.text([226, 128, 168]) + "b",
        "http://x/a" + bytes.text([226, 128, 169]) + "b",
        "http://x/a" + bytes.text([226, 128, 174]) + "b",
        "http://x/a" + bytes.text([239, 187, 191]) + "b",
        "http://x/?a=" + bytes.text([194, 128]),
        "http://x/#" + bytes.text([194, 128]),
        "http://a" + bytes.text([194, 128]) + "@x/"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    expect U.parse_uri("http://x/café").path to be "/café"
end

test "net_uri_parse: parse rejects raw URI delimiters in wrong components"
    import net_uri_parse as U
    set fragment_caught to no
    try
        U.parse_uri("http://x/#a#b")
    catch error of Runtime
        set fragment_caught to yes
    end
    expect fragment_caught to be yes
    expect U.parse_uri("http://x/#a%23b").fragment to be "a%23b"
    expect U.parse_uri("http://x/a[b]c").path to be "/a[b]c"
    expect U.parse_uri("http://x/a]b").path to be "/a]b"
    expect U.parse_uri("http://x/?a[b]").query to be "a[b]"
    expect U.parse_uri("http://x/?a]b").query to be "a]b"
    expect U.parse_uri("http://x/#a[b]").fragment to be "a[b]"

    set bads to [
        "http://u[b]@x/",
        "http://a@b:pw@example.com/x"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set encoded_at_caught to no
    try
        U.parse_uri("http://a%40b:pw@example.com/x")
    catch error of Runtime
        set encoded_at_caught to yes
    end
    expect encoded_at_caught to be yes
end

test "net_uri_parse: query decoding rejects malformed UTF-8 fail-closed"
    import net_uri_parse as U
    set bads to ["a=%FF", "a=%FE", "a=%C3", "a=%ED%A0%80", "a=%C0%80", "a=%F4%90%80%80", "?%FF=one&%25FF=two"]
    for each bad in bads
        set caught to no
        try
            U.query_pairs(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        U.parse_uri("/?a=%FF")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    expect U.query_pairs("a=%25FF") to be [["a", "%FF"]]
    expect U.query_pairs("a=%25FE") to be [["a", "%FE"]]
end

test "net_uri_parse: query parsing handles thousands of unique keys and last value wins"
    import net_uri_parse as U
    set parts to []
    set index to 0
    while index < 6000
        append("parts", "k" + to_text(index) + "=v" + to_text(index))
        set index to index + 1
    end
    append("parts", "k0=last")
    set uri to U.parse_uri("https://example.com/p?" + join(parts, "&"))
    expect length(uri.query_pairs) to be 6001
    expect length(keys(uri.query_params)) to be 6000
    expect keys(uri.query_params)[0] to be "k0"
    expect keys(uri.query_params)[5999] to be "k5999"
    expect uri.query_params.k0 to be "last"
    expect uri.query_params.k5999 to be "v5999"
end

test "net_uri_parse: normalize handles large percent and dot-segment inputs"
    import net_uri_parse as U
    set dots to []
    set index to 0
    while index < 20000
        append("dots", "./")
        set index to index + 1
    end
    expect U.normalize_uri("http://example.com/" + join(dots, "") + "b") to be "http://example.com/b"

    set parents to []
    set index to 0
    while index < 10000
        append("parents", "a/../")
        set index to index + 1
    end
    expect U.normalize_uri("http://example.com/" + join(parents, "") + "b") to be "http://example.com/b"

    set escapes to []
    set index to 0
    while index < 50000
        append("escapes", "%41")
        set index to index + 1
    end
    set escaped to U.normalize_uri("http://example.com/" + join(escapes, ""))
    expect length(escaped) to be length("http://example.com/") + 50000
end

test "net_uri_parse: parse rejects huge ports and trims long leading zeros"
    import net_uri_parse as U
    set nines to []
    set index to 0
    while index < 100000
        append("nines", "9")
        set index to index + 1
    end
    set caught to no
    try
        set bad to U.parse_uri("http://example.com:" + join(nines, "") + "/")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set zeros to []
    set index to 0
    while index < 20000
        append("zeros", "0")
        set index to index + 1
    end
    expect U.parse_uri("http://example.com:" + join(zeros, "") + "80/").port to be 80
    expect U.parse_uri("http://example.com:" + join(zeros, "") + "/").port to be 0
end

test "net_uri_parse: format_uri honors raw authority when component fields are absent"
    import net_uri_parse as U
    set rec to {scheme: "http", authority: "user:pw@example.com:8080", userinfo: nothing, username: nothing, password: nothing, host: nothing, port: nothing, path: "/x", query: nothing, fragment: nothing}
    expect U.format_uri(rec) to be "http://user:pw@example.com:8080/x"
end

test "net_uri_parse: parse honors the RFC 3986 scheme grammar and case folding"
    import net_uri_parse as U
    expect U.parse_uri("hTtP://Example.COM/x").scheme to be "http"
    expect U.parse_uri("x:y").scheme to be "x"
    expect U.parse_uri("x:y").path to be "y"
    expect U.parse_uri("a+b-c.d:opaque").scheme to be "a+b-c.d"
    expect U.parse_uri("A1+-.:x").scheme to be "a1+-."
    set scheme_caught to no
    try
        U.parse_uri("http:")
    catch error of Runtime
        set scheme_caught to yes
    end
    expect scheme_caught to be yes
    expect U.parse_uri("1http://example.com/x").scheme is nothing to be yes
    expect U.parse_uri("1http://example.com/x").path to be "1http://example.com/x"
    expect U.parse_uri("ht_tp:x").scheme is nothing to be yes
    expect U.parse_uri("ht_tp:x").path to be "ht_tp:x"
end

test "net_uri_parse: parse splits user information at the first colon"
    import net_uri_parse as U
    set uri to U.parse_uri("http://user:pa:ss:word@example.com/x")
    expect uri.userinfo to be "user:pa:ss:word"
    expect uri.username to be "user"
    expect uri.password to be "pa:ss:word"
    expect uri.host to be "example.com"
    expect uri.href to be "http://user:pa:ss:word@example.com/x"

    set empty_both to U.parse_uri("http://:@example.com/")
    expect empty_both.userinfo to be ":"
    expect empty_both.username to be ""
    expect empty_both.password to be ""
    expect empty_both.href to be "http://:@example.com/"

    set empty_user to U.parse_uri("http://@example.com/")
    expect empty_user.userinfo to be ""
    expect empty_user.username to be ""
    expect empty_user.password is nothing to be yes
    expect empty_user.href to be "http://@example.com/"

    set empty_name to U.parse_uri("http://:pw@example.com/")
    expect empty_name.userinfo to be ":pw"
    expect empty_name.username to be ""
    expect empty_name.password to be "pw"
    expect empty_name.href to be "http://:pw@example.com/"
end

test "net_uri_parse: parse handles empty authorities ports and IPv6 network references"
    import net_uri_parse as U
    set bare to U.parse_uri("//")
    expect bare.authority to be ""
    expect bare.host to be ""
    expect bare.path to be ""
    expect bare.href to be "//"

    set root to U.parse_uri("///")
    expect root.authority to be ""
    expect root.path to be "/"
    expect root.href to be "///"

    set double_root_caught to no
    try
        U.parse_uri("////")
    catch error of Runtime
        set double_root_caught to yes
    end
    expect double_root_caught to be yes

    set ipv6 to U.parse_uri("//[::1]:8080/x")
    expect ipv6.scheme is nothing to be yes
    expect ipv6.host to be "[::1]"
    expect ipv6.port to be 8080
    expect ipv6.href to be "//[::1]:8080/x"

    for each bad_authority in ["//:8080", "http://user@/x", "http://user:pw@/x", "http://:/x", "http://:80/x", "http://@", "http://:@"]
        set caught to no
        try
            U.parse_uri(bad_authority)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    for each bad_format in [
        {username: "u", path: "/"},
        {userinfo: "u:p", path: "/"},
        {port: 80, path: "/"},
        {scheme: "http", username: "u", path: "/"},
        {scheme: "http", port: 80, path: "/"}
    ]
        set caught to no
        try
            U.format_uri(bad_format)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse canonicalizes reg-name hosts consistently"
    import net_uri_parse as U
    expect U.parse_uri("http://example.com/x").host to be "example.com"
    expect U.parse_uri("http://ex%7eample.com/x").host to be "ex~ample.com"
    expect U.parse_uri("http://%45XAMPLE.com/x").host to be "example.com"
    expect U.normalize_uri("HTTP://Ex%41mple.COM/x") to be "http://example.com/x"
    set trailing_dot_caught to no
    try
        U.parse_uri("http://Ex%41mple.COM./x")
    catch error of Runtime
        set trailing_dot_caught to yes
    end
    expect trailing_dot_caught to be yes
    for each bad in ["http://ex%2fample.com/x", "http://ex%3Aample.com/x"]
        set caught to no
        try
            U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse accepts IPv6 group count boundaries"
    import net_uri_parse as U
    set goods to [
        "http://[1:2:3:4:5:6:7:8]/",
        "http://[::1:2:3:4:5:6:7]/",
        "http://[1:2:3:4:5:6:7::]/",
        "http://[1:2:3:4:5:6::8]/",
        "http://[::]/",
        "http://[::1]/",
        "http://[1::]/",
        "http://[::ffff:192.0.2.1]/",
        "http://[1:2:3:4:5:6:192.0.2.1]/",
        "http://[1:2:3:4:5::192.0.2.1]/"
    ]
    for each good in goods
        set uri to U.parse_uri(good)
        expect uri.host is nothing to be no
    end
end

test "net_uri_parse: parse rejects IPv6 group count overflows and stray compression"
    import net_uri_parse as U
    set bads to [
        "http://[1:2:3:4:5:6:7]/",
        "http://[1:2:3:4:5:6:7:8:9]/",
        "http://[1:2:3:4:5:6:7:8::]/",
        "http://[::1:2:3:4:5:6:7:8]/",
        "http://[::1::2]/",
        "http://[:::1]/",
        "http://[1:2:3:4:5:6:7:8:]/",
        "http://[1:2:3:4:5:6:7::8]/",
        "http://[1:2:3:4:5:6:7:8::9]/"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse enforces embedded IPv4 octet placement and boundaries"
    import net_uri_parse as U
    set goods to [
        "http://[::0.0.0.0]/",
        "http://[::255.255.255.255]/",
        "http://[0:0:0:0:0:0:1.2.3.4]/",
        "http://[1:2:3:4:5:6:0.0.0.0]/",
        "http://[::ffff:1.2.3.4]/"
    ]
    for each good in goods
        set uri to U.parse_uri(good)
        expect uri.host is nothing to be no
    end

    set bads to [
        "http://[1:2:3:4:5:6:7:0.0.0.0]/",
        "http://[1:2:3:4:5:0.0.0.0]/",
        "http://[::ffff:1.2.3.04]/",
        "http://[::ffff:1.2.3.-1]/",
        "http://[::ffff:1.2.3.]/",
        "http://[::ffff:1.2.3]/",
        "http://[::ffff:1.2.3.4.5]/",
        "http://[::ffff:1.2.3.4:5]/",
        "http://[::ffff:1.2.3.4%25eth0]/"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse accepts IPvFuture versions and addresses"
    import net_uri_parse as U
    expect U.parse_uri("http://[v1.a.b]/").host to be "[v1.a.b]"
    expect U.parse_uri("http://[vABC.~]/").host to be "[vabc.~]"
    expect U.parse_uri("http://[vF.!$&'()*+,;=:]/").host to be "[vf.!$&'()*+,;=:]"
    expect U.parse_uri("http://[v0.a]/").host to be "[v0.a]"
    expect U.parse_uri("http://[vdead.beef]/").host to be "[vdead.beef]"
    expect U.parse_uri("http://[v1..a]/").host to be "[v1..a]"
    expect U.parse_uri("http://[v1.a:b]/").host to be "[v1.a:b]"
end

test "net_uri_parse: parse rejects malformed IPvFuture literals"
    import net_uri_parse as U
    set bads to [
        "http://[v1.]/",
        "http://[v.a]/",
        "http://[vG.a]/",
        "http://[v1]/",
        "http://[v1.a%20]/",
        "http://[v1.a/b]/",
        "http://[v1.a[b]]/",
        "http://[v1.a b]/",
        "http://[v1.a@]/",
        "http://[v1.a?b]/"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse rejects IPv6 zone identifiers and malformed literal escapes comprehensively"
    import net_uri_parse as U

    set bads to [
        "http://[fe80::1%25eth0]/",
        "http://[fe80::1%25en-0_1.~]/",
        "http://[FE80::1%25ETH0]/",
        "http://[fe80::1%25]/",
        "http://[fe80::1%25en%2]/",
        "http://[fe80::1%25en%zz]/",
        "http://[fe80::1%25en%20]/",
        "http://[fe80::1%25en%2F]/",
        "http://[fe80::1%25eth%2F0]/",
        "http://[fe80::1%25%00]/",
        "http://[fe80::1%25en+]/",
        "http://[fe80::1%25en:]/",
        "http://[fe80::1%25en@]/",
        "http://[fe80::1%eth0]/",
        "http://[fe80::1%]/",
        "http://[fe80::1%2]/"
    ]
    for each bad in bads
        set caught to no
        set message to ""
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
            set message to error.message
        end
        expect caught to be yes
        expect text.contains(message, "net_uri_parse: ") to be yes
        expect text.contains(message, "invalid character in ") to be yes
    end
end

test "net_uri_parse: parse accepts port boundaries and leading zero runs"
    import net_uri_parse as U
    expect U.parse_uri("http://example.com:00080/x").port to be 80
    expect U.parse_uri("http://example.com:00000/x").port to be 0
    expect U.parse_uri("http://[::1]:00065535/x").port to be 65535
    expect U.parse_uri("http://example.com:/x").port is nothing to be yes
    expect U.parse_uri("http://example.com:000000000000000000000000/").port to be 0
end

test "net_uri_parse: parse rejects malformed port spellings"
    import net_uri_parse as U
    set bads to [
        "http://example.com:00065536/",
        "http://example.com:1_000/",
        "http://example.com:1.2/",
        "http://example.com:\t80/",
        "http://example.com:\n80/",
        "http://example.com:８０/",
        "http://example.com:٨٠/",
        "http://[::1]:00065536/"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize canonicalizes every percent escape class"
    import net_uri_parse as U
    expect U.normalize_uri("http://example.com/%7E%2D%2E%5F%41%2f%3a%25") to be "http://example.com/~-%2E_A%2F%3A%25"
    expect U.normalize_uri("http://example.com/?q=%7E%2D%2E%5F%41%2f%3a%25") to be "http://example.com/?q=~-._A%2F%3A%25"
    expect U.normalize_uri("http://example.com/#%7E%2D%2E%5F%41%2f%3a%25") to be "http://example.com/#~-._A%2F%3A%25"
    expect U.normalize_uri("http://us%65r:pa%3Ass@example.com/") to be "http://user:pa%3Ass@example.com/"
    expect U.normalize_uri("http://ex%41mple%2ecom/") to be "http://example.com/"
    expect U.normalize_uri("http://example.com/%2541") to be "http://example.com/%2541"
end

test "net_uri_parse: normalize rejects malformed escapes in hosts and zones"
    import net_uri_parse as U
    set bads to [
        "http://ex%zzample.com/",
        "http://ex%4.com/",
        "http://ex%ample.com/",
        "http://ex%G0ample.com/",
        "http://ex%0Gample.com/",
        "http://[::1%25eth%zz]/",
        "http://[::1%25eth%2]/",
        "http://[::1%25eth%]/",
        "http://[::1%25%00]/",
        "http://[::1%25eth%2F0]/",
        "http://[::1%25eth0]/",
        "HTTP://[FE80::1%25ETH0]:80/x"
    ]
    for each bad in bads
        set caught to no
        try
            U.normalize_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse and normalize reject forbidden host and userinfo bytes"
    import net_uri_parse as U
    set backtick to bytes.text([96])
    set open_brace to bytes.text([123])
    set close_brace to bytes.text([125])
    set backslash to bytes.text([92])
    set quote to bytes.text([34])
    set caret to bytes.text([94])
    set pipe to bytes.text([124])
    set del to bytes.text([127])
    set c1 to bytes.text([194, 128])
    set bads to [
        "http://exa mple.com/",
        "http://exa\tmple.com/",
        "http://exa\nmple.com/",
        "http://exa" + quote + "mple.com/",
        "http://exa<ample.com/",
        "http://exa>ample.com/",
        "http://exa" + backslash + "mple.com/",
        "http://exa" + caret + "mple.com/",
        "http://exa" + pipe + "mple.com/",
        "http://exa" + backtick + "mple.com/",
        "http://exa" + open_brace + "mple.com" + close_brace + "/",
        "http://exa" + del + "mple.com/",
        "http://exa" + c1 + "mple.com/",
        "http://café.example/",
        "http://us er@example.com/",
        "http://us\tter@example.com/",
        "http://us" + quote + "er@example.com/",
        "http://us<er@example.com/",
        "http://us>er@example.com/",
        "http://us" + backslash + "er@example.com/",
        "http://us" + caret + "er@example.com/",
        "http://us" + pipe + "er@example.com/",
        "http://us" + backtick + "er@example.com/",
        "http://us" + open_brace + "er@example.com/",
        "http://us" + close_brace + "er@example.com/",
        "http://us[er@example.com/",
        "http://us]er@example.com/"
    ]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize applies RFC 3986 dot-segment removal corpus"
    import net_uri_parse as U
    set cases to [
        ["http://example.com/a/b/c/./../../g", "http://example.com/a/g"],
        ["http://example.com/mid/content=5/../6", "http://example.com/mid/6"],
        ["/a/b/c/./../../g", "/a/g"],
        ["mid/content=5/../6", "mid/6"],
        ["http://example.com/a/./b/./c", "http://example.com/a/b/c"],
        ["http://example.com/a/b/..", "http://example.com/a/"],
        ["http://example.com/a/b/.", "http://example.com/a/b/"],
        ["http://example.com/./..", "http://example.com/"],
        ["http://example.com/a/./b/../c", "http://example.com/a/c"],
        ["http://example.com/a//../b", "http://example.com/a/b"],
        ["http://example.com/a//..", "http://example.com/a/"],
        ["http://example.com/a///..", "http://example.com/a//"]
    ]
    for each c in cases
        expect U.normalize_uri(c[0]) to be c[1]
        expect U.normalize_uri(U.normalize_uri(c[0])) to be c[1]
    end
    for each bad_encoded_dot in ["http://example.com/%2E%2E/%2E/a", "http://example.com/a/%2E%2E/b"]
        set caught to no
        try
            U.normalize_uri(bad_encoded_dot)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: join preserves the root for rooted relative bases"
    import net_uri_parse as U
    expect U.join_uri("/a", "../d") to be "/d"
    expect U.join_uri("/a", "../../d") to be "/d"
    expect U.join_uri("/a/b", "../../d") to be "/d"
    expect U.join_uri("/a/b", "../../../d") to be "/d"
    expect U.join_uri("/", "../d") to be "/d"
    expect U.join_uri("/a/b", "/../d") to be "/d"
    expect U.join_uri("/a/b/c", "../../../g") to be "/g"
    expect U.join_uri("/a/b/", "../../d") to be "/d"
    expect U.join_uri("a/b/c", "/../g") to be "/g"
    expect U.join_uri("a/b/c", "../../g") to be "g"
end

test "net_uri_parse: join handles authorities queries and fragments precisely"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "//[2001:db8::1]:8080/x") to be "http://[2001:db8::1]:8080/x"
    expect U.join_uri(base, "HTTPS://EXAMPLE.COM:443/x") to be "https://example.com:443/x"
    expect U.join_uri(base, "http://u:p@x:80/y?z#f") to be "http://u:p@x:80/y?z#f"
    expect U.join_uri(base, "//u:p@x:8080") to be "http://u:p@x:8080"
    set join_root_caught to no
    try
        U.join_uri(base, "//")
    catch error of Runtime
        set join_root_caught to yes
    end
    expect join_root_caught to be yes
    set join_at_caught to no
    try
        U.join_uri(base, "//@")
    catch error of Runtime
        set join_at_caught to yes
    end
    expect join_at_caught to be yes
    expect U.join_uri("http://a/b", "http://x/y/../z?") to be "http://x/z?"
    expect U.join_uri("http://a/b", "?") to be "http://a/b?"
    expect U.join_uri("http://a/b?old", "#") to be "http://a/b?old#"
    expect U.join_uri("http://a/b?old", "") to be "http://a/b?old"
end

test "net_uri_parse: join rejects malformed bases and references"
    import net_uri_parse as U
    set bads to [
        ["http://[::1", "x"],
        ["http://x/%zz", "y"],
        ["http://x:70000/", "y"],
        ["http://ex ample/", "y"],
        ["http://x/a", "http://[::1"],
        ["http://x/a", "//ex%zzample/"],
        ["http://x/a", "https://y:99999/"],
        ["http://x/a", "a b"]
    ]
    for each bad in bads
        set caught to no
        try
            U.join_uri(bad[0], bad[1])
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: query_pairs decodes valid byte escapes and rejects invalid UTF-8"
    import net_uri_parse as U
    set escapes to [
        "%00", "%01", "%09", "%0A", "%0D", "%1F", "%20", "%21", "%23",
        "%25", "%26", "%2B", "%2F", "%3B", "%3D", "%3F", "%40", "%5B",
        "%5D", "%5E", "%60", "%7B", "%7D", "%7E", "%7F",
        "%C2%A0", "%C3%A9", "%E2%82%AC", "%F0%9F%98%80"
    ]
    for each escape in escapes
        set pairs to U.query_pairs("b=" + escape)
        expect length(pairs) to be 1
        expect pairs[0][0] to be "b"
    end
    set bad_escapes to ["%80", "%9F", "%A0", "%F0%9F%98", "%C0%AF", "%ED%A0%80", "%FF"]
    for each escape in bad_escapes
        set caught to no
        try
            U.query_pairs("b=" + escape)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    expect U.query_pairs("b=%2B%26%3D") to be [["b", "+&="]]
    expect U.query_pairs("b=+%2B") to be [["b", " +"]]
    expect U.query_pairs("%41=%42") to be [["A", "B"]]
    expect U.query_pairs("a=%2541") to be [["a", "%41"]]
    expect U.query_pairs("a=%2525") to be [["a", "%25"]]
    expect U.query_pairs("a=%25%25") to be [["a", "%%"]]
end

test "net_uri_parse: query_pairs rejects malformed escapes after valid prefixes"
    import net_uri_parse as U
    set bads to ["a=%", "a=%0", "a=%G", "a=%0G", "a=%G0", "a=%41%", "a=%41%0", "a=ok&b=%zz", "a=%zz%41"]
    for each bad in bads
        set caught to no
        try
            U.query_pairs(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: query records merge percent-decoded duplicate keys"
    import net_uri_parse as U
    set uri to U.parse_uri("/?a=1&%61=2&b=3&a=4")
    expect uri.query_pairs to be [["a", "1"], ["a", "2"], ["b", "3"], ["a", "4"]]
    expect keys(uri.query_params) to be ["a", "b"]
    expect uri.query_params.a to be "4"
    expect uri.query_params.b to be "3"
end

test "net_uri_parse: format_uri gives component fields precedence over raw authority"
    import net_uri_parse as U
    set rec to {scheme: "HTTP", authority: "u:p@example.com:8080", userinfo: "u:p", username: "u", password: "p", host: "EXAMPLE.COM", port: 8080, path: "/x", query: "q=1", fragment: "f"}
    expect U.format_uri(rec) to be "http://u:p@example.com:8080/x?q=1#f"

    set raw to {scheme: "http", authority: "u:p@EXAMPLE.COM:9999", userinfo: nothing, username: nothing, password: nothing, host: nothing, port: nothing, path: "", query: nothing, fragment: nothing}
    expect U.format_uri(raw) to be "http://u:p@example.com:9999"

    set conflict to no
    try
        U.format_uri({scheme: "http", authority: "evil", host: "example.com", port: 8080, path: "/"})
    catch error of Runtime
        set conflict to yes
    end
    expect conflict to be yes

    set no_scheme to {scheme: "", authority: nothing, userinfo: nothing, username: nothing, password: nothing, host: nothing, port: nothing, path: "/x", query: "", fragment: ""}
    expect U.format_uri(no_scheme) to be "/x?#"
end

test "net_uri_parse: format_uri rejects non-record inputs"
    import net_uri_parse as U
    set bads to ["https://example.com", 42, yes, no, []]
    for each bad in bads
        set caught to no
        try
            U.format_uri(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize accepts records and normalizes their components"
    import net_uri_parse as U
    set parsed to U.parse_uri("HTTP://Ex%41mple.COM:80/a/./b?q=%7e#%41")
    expect U.normalize_uri(parsed) to be "http://example.com/a/b?q=~#A"

    set rec to {scheme: "HTTPS", authority: nothing, userinfo: nothing, username: nothing, password: nothing, host: "EXAMPLE.COM", port: 443, path: "/x/../y", query: "a=%41", fragment: "%7e"}
    expect U.normalize_uri(rec) to be "https://example.com/y?a=A#~"
end

test "net_uri_parse: parse and normalize round trip a generated URI matrix"
    import net_uri_parse as U
    set schemes to ["http", "HTTPS", "git"]
    set hosts to ["example.com", "ex%41mple.com", "127.0.0.1", "[::1]", "[fe80::1]", "[v1.a]"]
    set paths to ["", "/", "/a/./b", "/a/../b", "/%7euser/%2f", "/caf%C3%A9", "/a//b"]
    set queries to [nothing, "", "a=1&b=two+words", "a=%C3%A9"]
    set fragments to [nothing, "", "f?x/y", "%7e"]
    for each scheme in schemes
        for each host in hosts
            for each path in paths
                for each query in queries
                    for each fragment in fragments
                        set raw to scheme + "://" + host + path
                        if query is not nothing then
                            set raw to raw + "?" + query
                        end
                        if fragment is not nothing then
                            set raw to raw + "#" + fragment
                        end
                        set parsed to U.parse_uri(raw)
                        expect U.format_uri(parsed) to be parsed.href
                        set reparsed to U.parse_uri(parsed.href)
                        expect reparsed.href to be parsed.href
                        set once to U.normalize_uri(raw)
                        expect U.normalize_uri(once) to be once
                    end
                end
            end
        end
    end
end

test "net_uri_parse: query records handle thousands of duplicate keys"
    import net_uri_parse as U
    set parts to []
    set index to 0
    while index < 3000
        append("parts", "dup=v" + to_text(index))
        set index to index + 1
    end
    append("parts", "other=x")
    set uri to U.parse_uri("/?" + join(parts, "&"))
    expect length(uri.query_pairs) to be 3001
    expect length(keys(uri.query_params)) to be 2
    expect keys(uri.query_params) to be ["dup", "other"]
    expect uri.query_params.dup to be "v2999"
    expect uri.query_params.other to be "x"
end

test "net_uri_parse: enforce DNS host and label length limits"
    import net_uri_parse as U
    set labels to []
    set index to 0
    while index < 4
        set letters to []
        set letter_index to 0
        while letter_index < 63
            append("letters", "a")
            set letter_index to letter_index + 1
        end
        append("labels", join(letters, ""))
        set index to index + 1
    end
    // Four 63-byte labels plus three dots exceeds the 253-byte host cap.
    set too_long_host to join(labels, ".")
    expect length(too_long_host) to be 255
    set host_caught to no
    try
        U.parse_uri("HTTP://" + too_long_host + ":80/x")
    catch error of Runtime
        set host_caught to yes
    end
    expect host_caught to be yes

    // 253-byte host and 63-byte labels remain valid; 64-byte label and 254-byte host fail.
    set valid_labels to [labels[0], labels[1], labels[2], text.slice(labels[3], 0, 61)]
    set valid_host to join(valid_labels, ".")
    expect length(valid_host) to be 253
    expect U.parse_uri("HTTP://" + valid_host + ":80/x").host to be valid_host
    expect U.normalize_uri("HTTP://" + valid_host + ":80/x") to be "http://" + valid_host + "/x"

    set long_label to join(labels, "") + "a"
    expect length(long_label) to be 253
    set label_caught to no
    try
        U.parse_uri("http://" + long_label + ".com/")
    catch error of Runtime
        set label_caught to yes
    end
    expect label_caught to be yes
    set format_caught to no
    try
        U.format_uri({scheme: "http", host: long_label + ".com", path: "/"})
    catch error of Runtime
        set format_caught to yes
    end
    expect format_caught to be yes
end

test "net_uri_parse: normalize rejects authority-less paths that normalize to double slashes"
    import net_uri_parse as U
    expect U.normalize_uri("urn:a//..//b") to be "urn:a//b"
    expect U.normalize_uri("urn:/a//..//b") to be "urn:/a//b"
    expect U.normalize_uri("http://example.com//evil") to be "http://example.com//evil"

    for each unsafe in ["/.//evil", "/..//evil", "/a/..//evil", "a/../../..//evil", "urn:/.//evil", "urn:/..//evil", "urn:/a/..//evil", "x:/.//y"]
        set caught to no
        try
            U.normalize_uri(unsafe)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: nested invalid UTF-8 and traversal fail closed across decode layers"
    import net_uri_parse as U

    set payloads to ["%25FF", "%25C0%25AF", "%252E%252E", "%25%30%30", "%2525FF", "%25252E%25252E"]

    for each payload in payloads
        set uri_cases to [
            "http://x/a/" + payload,
            "http://x/a/" + payload + "/b",
            "http://x/?a=" + payload,
            "http://x/?a=" + payload + "&b=1",
            "http://u" + payload + "@x/",
            "http://u:p" + payload + "@x/"
        ]
        for each bad in uri_cases
            set parse_caught to no
            try
                U.parse_uri(bad)
            catch error of Runtime
                set parse_caught to yes
            end
            expect parse_caught to be yes

            set normalize_caught to no
            try
                U.normalize_uri(bad)
            catch error of Runtime
                set normalize_caught to yes
            end
            expect normalize_caught to be yes
        end

        set record_cases to [
            {scheme: "http", host: "x", path: "/a/" + payload},
            {scheme: "http", host: "x", path: "/", query: "a=" + payload},
            {scheme: "http", username: "u" + payload, host: "x", path: "/"},
            {scheme: "http", username: "u", password: "p" + payload, host: "x", path: "/"}
        ]
        for each rec in record_cases
            set format_caught to no
            try
                U.format_uri(rec)
            catch error of Runtime
                set format_caught to yes
            end
            expect format_caught to be yes
        end
    end

    // Percent-encoded traversal hidden behind extra encoding layers also fails
    // closed at structural path/userinfo boundaries.
    set traversal_payloads to ["%252E%252E", "%252e%252e%252f", "%25252E%25252E%25252F"]
    for each payload in traversal_payloads
        set traversal_cases to [
            "http://x/" + payload + "/secret",
            "http://x/" + payload,
            "http://u" + payload + "@x/"
        ]
        for each bad in traversal_cases
            set caught to no
            try
                U.parse_uri(bad)
            catch error of Runtime
                set caught to yes
            end
            expect caught to be yes
        end
        set format_caught to no
        try
            U.format_uri({scheme: "http", host: "x", path: "/" + payload + "/secret"})
        catch error of Runtime
            set format_caught to yes
        end
        expect format_caught to be yes
    end
end

test "net_uri_parse: strict query validation fails closed on nested invalid UTF-8"
    import net_uri_parse as U

    set nested_invalid to ["%25FF", "%25FE", "%25C0%25AF", "%25ED%25A0%2580", "%25%30%30", "%2525FF", "%252525C0%252525AF"]
    for each payload in nested_invalid
        set strict_caught to no
        try
            U.query_pairs_strict("a=" + payload)
        catch error of Runtime
            set strict_caught to yes
        end
        expect strict_caught to be yes

        set key_caught to no
        try
            U.query_pairs_strict(payload + "=a")
        catch error of Runtime
            set key_caught to yes
        end
        expect key_caught to be yes

        set parse_caught to no
        try
            U.parse_uri("/?a=" + payload)
        catch error of Runtime
            set parse_caught to yes
        end
        expect parse_caught to be yes

        set format_caught to no
        try
            U.format_uri({scheme: "http", host: "x", path: "/", query: "a=" + payload})
        catch error of Runtime
            set format_caught to yes
        end
        expect format_caught to be yes
    end

    set decoded_bads to ["%FF", "%C0%AF", "%25FF", "%25C0%25AF", "%25%30%30", "%2525FF"]
    for each bad in decoded_bads
        set caught to no
        try
            U.validate_decoded_query_component(bad, "query value")
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end

    expect U.validate_decoded_query_component("safe % value", "query value") to be "safe % value"
    expect U.validate_decoded_query_component("café €", "query value") to be "café €"
    expect U.query_pairs_strict("a=%2541&b=%2525") to be [["a", "%41"], ["b", "%25"]]
end

test "net_uri_parse: join rejects reference paths that normalize to an authority or scheme"
    import net_uri_parse as U
    for each unsafe_ref in ["/.//evil", "/a/..//evil", "/..//evil", "x/../../..//evil"]
        set caught to no
        try
            U.join_uri("a/b", unsafe_ref)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    for each unsafe_urn_ref in ["/.//evil", "/..//evil"]
        set caught to no
        try
            U.join_uri("urn:a", unsafe_urn_ref)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set x_guard_caught to no
    try
        U.join_uri("urn:a", "x/../../..//evil")
    catch error of Runtime
        set x_guard_caught to yes
    end
    expect x_guard_caught to be yes
    expect U.join_uri("urn:a/b", "../../..//evil") to be "urn:/evil"
    expect U.join_uri("http://a/b", "//evil") to be "http://evil"
    expect U.join_uri("urn:a", "//evil") to be "urn://evil"
    expect U.parse_uri(U.join_uri("urn:a", "//evil")).host to be "evil"
end

test "net_uri_parse: format_uri rejects authority-free paths starting with double slashes"
    import net_uri_parse as U
    set rec to {scheme: "urn", authority: nothing, userinfo: nothing, username: nothing, password: nothing, host: nothing, port: nothing, path: "//evil", query: nothing, fragment: nothing}
    set caught to no
    try
        U.format_uri(rec)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set relative to {scheme: nothing, authority: nothing, userinfo: nothing, username: nothing, password: nothing, host: nothing, port: nothing, path: "//evil", query: nothing, fragment: nothing}
    set rel_caught to no
    try
        U.format_uri(relative)
    catch error of Runtime
        set rel_caught to yes
    end
    expect rel_caught to be yes
    set with_authority to {scheme: "http", authority: "a", userinfo: nothing, username: nothing, password: nothing, host: "a", port: nothing, path: "//evil", query: nothing, fragment: nothing}
    expect U.format_uri(with_authority) to be "http://a//evil"
end

test "net_uri_parse: normalize_host enforces IPvFuture grammar directly and via normalize_uri"
    import net_uri_parse as U
    expect U.normalize_host("[vF.Foo:Bar]") to be "[vf.foo:bar]"
    expect U.normalize_host("[v1.!$&'()*+,;=:]") to be "[v1.!$&'()*+,;=:]"
    set bads to ["[v1.a/b]", "[v1.<x>]", "[v1.\"]", "[v1.a@]", "[v1.a?b]", "[v1.]", "[v.a]", "[vG.a]"]
    for each bad in bads
        set direct_caught to no
        try
            set normalized to U.normalize_host(bad)
        catch error of Runtime
            set direct_caught to yes
        end
        expect direct_caught to be yes
        set uri_caught to no
        try
            set normalized_uri to U.normalize_uri("http://" + bad + "/x")
        catch error of Runtime
            set uri_caught to yes
        end
        expect uri_caught to be yes
    end
end

test "net_uri_parse: SAFE_BOUNDARY rejects interior single-dot path segments"
    import net_uri_parse as U
    for each bad in ["a/./b", "a/b/./c", "a/./b/./c", "a/%2E/b"]
        set caught to no
        try
            set validated to U.validate_decoded_boundary_component(bad, "value")
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    expect U.validate_decoded_boundary_component("a.hidden.b", "value") to be "a.hidden.b"
    expect U.validate_decoded_boundary_component("b..c", "value") to be "b..c"
    set query_caught to no
    try
        set safe_pairs to U.query_pairs_safe("k=a/./b")
    catch error of Runtime
        set query_caught to yes
    end
    expect query_caught to be yes

    set chunky to "b"
    while length(chunky) < 500
        set chunky to chunky + chunky
    end
    set long_segment to text.slice(chunky, 0, 400)
    set large_caught to no
    try
        set large_validated to U.validate_decoded_boundary_component(long_segment + "/./c", "value")
    catch error of Runtime
        set large_caught to yes
    end
    expect large_caught to be yes
    expect U.validate_decoded_boundary_component(long_segment + ".hidden.c", "value") to be long_segment + ".hidden.c"
end

test "net_uri_parse: large punctuation query keys are bounded and exactly escaped"
    import net_uri_parse as U
    import regex
    set chunk to "a"
    while length(chunk) < 1048560
        set chunk to chunk + chunk
    end
    set prefix to text.slice(chunk, 0, 1048560)
    set key to prefix + ".=v"
    expect U.sanitize_query_record_key(key) to be prefix + "%2E%3Dv"
    set mixed_key to "a" + text.slice(chunk, 0, 300) + "_A.b"
    set mixed_escaped to U.sanitize_query_record_key(mixed_key)
    expect length(mixed_escaped) is greater than 300 to be yes
    expect regex.is_match(mixed_escaped, "\\A[A-Za-z0-9%]+\\z") to be yes
end

test "net_uri_parse: large invalid UTF-8 payloads fail closed without byte-loop fallback"
    import net_uri_parse as U
    set chunk to "%41"
    while length(chunk) < 1048575
        set chunk to chunk + chunk
    end
    set prefix to text.slice(chunk, 0, 1048563)
    set payload to prefix + "%FF"
    set path_caught to no
    try
        set parsed to U.parse_uri("http://a/" + payload)
    catch error of Runtime
        set path_caught to yes
    end
    expect path_caught to be yes

    set boundary_caught to no
    try
        set validated to U.validate_decoded_boundary_component(payload, "value")
    catch error of Runtime
        set boundary_caught to yes
    end
    expect boundary_caught to be yes

    set delim_prefix to text.slice(chunk, 0, 1048554)
    set delim_caught to no
    try
        set parsed_delim to U.parse_uri("http://a/" + delim_prefix + "%23%FF")
    catch error of Runtime
        set delim_caught to yes
    end
    expect delim_caught to be yes

    set cred_caught to no
    try
        set parsed_cred to U.parse_uri("http://" + payload + "@a/")
    catch error of Runtime
        set cred_caught to yes
    end
    expect cred_caught to be yes
end
