// Tests for the web_cookie_parse package.

test "web_cookie_parse: parses a request Cookie header"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("Cookie: session=abc123; theme=dark")
    expect cookies.session to be "abc123"
    expect cookies.theme to be "dark"
    expect keys(cookies) to be ["session", "theme"]
end

test "web_cookie_parse: parses a bare header and trims whitespace"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("  a = 1 ; b = two ; c= 3  ")
    expect cookies.a to be "1"
    expect cookies.b to be "two"
    expect cookies.c to be "3"
end

test "web_cookie_parse: unquotes safe quoted values and rejects escaped delimiters"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a=\"two words\"; b=\"say \\\"hi\\\"\"; c=\"back\\\\slash\"")
    expect keys(cookies) to be ["a"]
    expect cookies.a to be "two words"
    expect cookies.b is nothing to be yes
    expect cookies.c is nothing to be yes
end

test "web_cookie_parse: rejects a quoted separator inside a request cookie value"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a=\"one;two\"; b=2")
    expect keys(cookies) to be ["b"]
    expect cookies.a is nothing to be yes
    expect cookies.b to be "2"
    set structured to W.parse_cookie_header([{name: "a", value: "one;two"}])
    expect length(keys(structured)) to be 0
end

test "web_cookie_parse: keeps equals signs inside the value"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("token=abc=def==")
    expect cookies.token to be "abc=def=="
end

test "web_cookie_parse: a later duplicate cookie name wins"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("id=first; id=second; id=third")
    expect cookies.id to be "third"
    expect length(keys(cookies)) to be 1
end

test "web_cookie_parse: skips empty, nameless and reserved entries"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("; noequals; =blank; ok=yes; $Version=1; ;")
    expect keys(cookies) to be ["ok"]
    expect cookies.ok to be "yes"
end

test "web_cookie_parse: rejects malformed cookie names"
    import web_cookie_parse as W
    set spaced to W.parse_cookie_header("bad name=1; ok=2")
    expect keys(spaced) to be ["ok"]
    set colon to W.parse_cookie_header("bad:name=1; ok=2")
    expect keys(colon) to be ["ok"]
    set quoted to W.parse_cookie_header("bad\"name=1; ok=2")
    expect keys(quoted) to be ["ok"]
    set comma to W.parse_cookie_header("bad,name=1; ok=2")
    expect keys(comma) to be ["ok"]
    set slash to W.parse_cookie_header("bad\\name=1; ok=2")
    expect keys(slash) to be ["ok"]
    set unicode_name to W.parse_cookie_header("café=1; ok=2")
    expect keys(unicode_name) to be ["ok"]
    set structured to W.parse_cookie_header([{name: "a b", value: "1"}, {name: "a:b", value: "2"}, {name: "a;b", value: "3"}, {name: "ok", value: "4"}])
    expect keys(structured) to be ["ok"]
    expect structured.ok to be "4"
end

test "web_cookie_parse: rejects labeled Set-Cookie response lines in request parsing"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("Set-Cookie: sid=xyz; Path=/; HttpOnly; Secure")
    expect length(keys(cookies)) to be 0
    set leaked to W.parse_cookie_header("Set-Cookie: sid=1; Path=/admin; Domain=evil; Max-Age=999")
    expect length(keys(leaked)) to be 0
    expect W.get_cookie_value({}, "sid") is nothing to be yes
end

test "web_cookie_parse: joins multiple Cookie header lines"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header(["Cookie: a=1", "Cookie: b=2"])
    expect cookies.a to be "1"
    expect cookies.b to be "2"
end

test "web_cookie_parse: empty and non-text headers are empty records"
    import web_cookie_parse as W
    set empty to W.parse_cookie_header("")
    expect length(keys(empty)) to be 0
    set wrong to W.parse_cookie_header(42)
    expect length(keys(wrong)) to be 0
    set missing to W.parse_cookie_header(nothing)
    expect length(keys(missing)) to be 0
end

test "web_cookie_parse: get_cookie_value reads raw and parsed forms"
    import web_cookie_parse as W
    expect W.get_cookie_value("a=1; b=2", "b") to be "2"
    set cookies to W.parse_cookie_header("Cookie: a=1; b=2")
    expect W.get_cookie_value(cookies, "a") to be "1"
    expect W.get_cookie_value(cookies, "missing") is nothing to be yes
    expect W.get_cookie_value("a=1", 42) is nothing to be yes
end

test "web_cookie_parse: serializes a minimal cookie"
    import web_cookie_parse as W
    expect W.serialize_cookie("session", "abc", {}) to be "session=abc"
    expect W.serialize_cookie("session", "abc", nothing) to be "session=abc"
    expect W.serialize_cookie("cleared", "", {}) to be "cleared="
end

test "web_cookie_parse: serializes every standard attribute in order"
    import web_cookie_parse as W
    set header to W.serialize_cookie("session", "abc", {path: "/app", domain: "example.com", expires: "Wed, 21 Oct 2015 07:28:00 GMT", max_age: 3600, same_site: "lax", secure: yes, http_only: yes, partitioned: yes, priority: "high"})
    expect header to be "session=abc; Path=/app; Domain=example.com; Expires=Wed, 21 Oct 2015 07:28:00 GMT; Max-Age=3600; SameSite=Lax; Secure; HttpOnly; Partitioned; Priority=High"
end

test "web_cookie_parse: serializes aliases and text booleans"
    import web_cookie_parse as W
    set header to W.serialize_cookie("a", "b", {maxAge: 60, sameSite: "STRICT", secure: "true", httponly: "on", partitioned: 1})
    expect header to be "a=b; Max-Age=60; SameSite=Strict; Secure; HttpOnly; Partitioned"
end

test "web_cookie_parse: omits disabled and empty attributes"
    import web_cookie_parse as W
    set header to W.serialize_cookie("a", "b", {path: "", domain: nothing, max_age: nothing, same_site: no, secure: no, http_only: no, partitioned: no, priority: ""})
    expect header to be "a=b"
end

test "web_cookie_parse: quotes values that need quoting"
    import web_cookie_parse as W
    expect W.serialize_cookie("greeting", "hello world", {}) to be "greeting=\"hello world\""
    expect W.serialize_cookie("token", "a;b", {}) to be "token=a%3Bb"
    expect W.serialize_cookie("raw", "hello world", {raw: yes}) to be "raw=hello%20world"
end

test "web_cookie_parse: appends explicit attribute text and records"
    import web_cookie_parse as W
    set header to W.serialize_cookie("a", "b", {path: "/", attributes: ["X-Trace=1", "SameSite=None", ""]})
    expect header to be "a=b; Path=/; X-Trace=1; SameSite=None; Secure"
    set record_header to W.serialize_cookie("a", "b", {attributes: {SameSite: "None", Secure: yes}})
    expect record_header to be "a=b; SameSite=None; Secure"
end

test "web_cookie_parse: serializes a cookie record"
    import web_cookie_parse as W
    set header to W.serialize_cookie({name: "sid", value: "xyz", path: "/", secure: yes, http_only: yes})
    expect header to be "sid=xyz; Path=/; Secure; HttpOnly"
end

test "web_cookie_parse: format_set_cookie matches serialize_cookie"
    import web_cookie_parse as W
    expect W.format_set_cookie("sid", "xyz", {path: "/", secure: yes}) to be W.serialize_cookie("sid", "xyz", {path: "/", secure: yes})
end

test "web_cookie_parse: parses a Set-Cookie value and its attributes"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("Set-Cookie: sid=xyz; Path=/app; Domain=example.com; Max-Age=3600; SameSite=Lax; Secure; HttpOnly; Partitioned; Priority=High")
    expect cookie.name to be "sid"
    expect cookie.value to be "xyz"
    expect cookie.path to be "/app"
    expect cookie.domain to be "example.com"
    expect cookie.max_age to be "3600"
    expect cookie.same_site to be "Lax"
    expect cookie.secure to be yes
    expect cookie.http_only to be yes
    expect cookie.partitioned to be yes
    expect cookie.priority to be "High"
    expect cookie.attributes.path to be "/app"
    expect cookie.attributes.secure to be yes
end

test "web_cookie_parse: parses a bare Set-Cookie value with an expires comma"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("sid=abc; Expires=Wed, 21 Oct 2015 07:28:00 GMT; HttpOnly")
    expect cookie.name to be "sid"
    expect cookie.value to be "abc"
    expect cookie.expires to be "Wed, 21 Oct 2015 07:28:00 GMT"
    expect cookie.http_only to be yes
end

test "web_cookie_parse: parses quoted and attribute-only Set-Cookie values"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("greeting=\"hello world\"; Path=/; X-Flavor=vanilla")
    expect cookie.value to be "hello world"
    expect cookie.path to be "/"
    expect cookie.attributes.x_flavor to be "vanilla"
    set empty to W.parse_set_cookie("")
    expect empty.name to be ""
    expect empty.value to be ""
    expect length(keys(empty.attributes)) to be 0
end

test "web_cookie_parse: parses a list of Set-Cookie values"
    import web_cookie_parse as W
    set cookies to W.parse_set_cookie(["a=1; Path=/", "b=2; Secure"])
    expect length(cookies) to be 2
    expect cookies[0].name to be "a"
    expect cookies[0].path to be "/"
    expect cookies[1].name to be "b"
    expect cookies[1].secure to be yes
end

test "web_cookie_parse: cookie_attributes reads raw headers"
    import web_cookie_parse as W
    set attrs to W.cookie_attributes("Set-Cookie: sid=xyz; Path=/app; HttpOnly; Secure; Max-Age=60")
    expect attrs.path to be "/app"
    expect attrs.http_only to be yes
    expect attrs.secure to be yes
    expect attrs.max_age to be "60"
    expect length(keys(attrs)) to be 4
end

test "web_cookie_parse: cookie_attributes reads labeled attribute-only text"
    import web_cookie_parse as W
    set attrs to W.cookie_attributes("Set-Cookie: sid=xyz; Path=/; Domain=example.com; SameSite=None; Secure")
    expect attrs.path to be "/"
    expect attrs.domain to be "example.com"
    expect attrs.same_site to be "None"
    expect attrs.secure to be yes
end

test "web_cookie_parse: cookie_attributes accepts parsed and record forms"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("sid=xyz; Path=/; Secure")
    set attrs to W.cookie_attributes(cookie)
    expect attrs.path to be "/"
    expect attrs.secure to be yes
    set direct to W.cookie_attributes({path: "/x", http_only: yes})
    expect direct.path to be "/x"
    expect direct.http_only to be yes
end

test "web_cookie_parse: cookie_attributes accepts pair lists"
    import web_cookie_parse as W
    set attrs to W.cookie_attributes([["Path", "/"], {name: "HttpOnly", value: yes}, "Secure"])
    expect attrs.path to be "/"
    expect attrs.http_only to be yes
    expect attrs.secure to be yes
end

test "web_cookie_parse: serialized cookies round trip through parsing"
    import web_cookie_parse as W
    set header to W.serialize_cookie("greeting", "hello world", {path: "/", http_only: yes})
    set parsed to W.parse_set_cookie(header)
    expect parsed.name to be "greeting"
    expect parsed.value to be "hello world"
    expect parsed.path to be "/"
    expect parsed.http_only to be yes
    set rebuilt to W.serialize_cookie(parsed)
    expect rebuilt to be "greeting=\"hello world\"; Path=/; HttpOnly"
end

test "web_cookie_parse: serializer neutralizes control characters in the value"
    import web_cookie_parse as W
    set header to W.serialize_cookie("sid", "ok\r\nSet-Cookie: admin=1", {})
    expect contains(header, "\r") to be no
    expect contains(header, "\n") to be no
    expect contains(header, "; admin") to be no
    set raw_header to W.serialize_cookie("sid", "ok\r\nadmin=1; Secure", {raw: yes})
    expect contains(raw_header, "\r") to be no
    expect contains(raw_header, "\n") to be no
    expect contains(raw_header, "; Secure") to be no
end

test "web_cookie_parse: serializer keeps cookie names as RFC 6265 tokens"
    import web_cookie_parse as W
    set header to W.serialize_cookie("bad;name\r\nX", "v", {})
    expect header to be "bad%3Bname%0D%0AX=v"
    expect contains(header, "\r") to be no
    expect contains(header, "\n") to be no
    expect contains(header, ";") to be no
end

test "web_cookie_parse: serializer neutralizes attribute injection"
    import web_cookie_parse as W
    set path_header to W.serialize_cookie("a", "b", {path: "/ok\r\nX-Injected: 1; Secure"})
    expect contains(path_header, "\r") to be no
    expect contains(path_header, "\n") to be no
    expect contains(path_header, "; Secure") to be no
    set domain_header to W.serialize_cookie("a", "b", {domain: "e.com; HttpOnly"})
    expect contains(domain_header, "; HttpOnly") to be no
    set expires_header to W.serialize_cookie("a", "b", {expires: "Wed, 21 Oct 2015 07:28:00 GMT\r\nX: 1"})
    expect contains(expires_header, "\r") to be no
    expect contains(expires_header, "\n") to be no
    set max_age_header to W.serialize_cookie("a", "b", {max_age: "60; Secure"})
    expect contains(max_age_header, "; Secure") to be no
    expect contains(max_age_header, "Max-Age") to be no
    set same_site_header to W.serialize_cookie("a", "b", {same_site: "Lax; Secure"})
    expect contains(same_site_header, "; Secure") to be no
    expect contains(same_site_header, "SameSite") to be no
    set priority_header to W.serialize_cookie("a", "b", {priority: "High; HttpOnly"})
    expect contains(priority_header, "; HttpOnly") to be no
    expect contains(priority_header, "Priority") to be no
    set extra_header to W.serialize_cookie("a", "b", {attributes: ["X=1\r\nY: 2", "Z=1; Secure"]})
    expect contains(extra_header, "\r") to be no
    expect contains(extra_header, "\n") to be no
    expect contains(extra_header, "; Secure") to be no
end

test "web_cookie_parse: serializer percent-encodes non-ASCII value bytes"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "café", {}) to be "a=caf%C3%A9"
    set parsed to W.parse_set_cookie(W.serialize_cookie("a", "café", {}))
    expect parsed.value to be "caf%C3%A9"
end

test "web_cookie_parse: rejects an unterminated quoted value and recovers later cookies"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a=\"open; b=2; c=3")
    expect keys(cookies) to be ["b", "c"]
    expect cookies.a is nothing to be yes
    expect cookies.b to be "2"
    expect cookies.c to be "3"
end

test "web_cookie_parse: rejects malformed Set-Cookie with an unterminated quote"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("a=\"open; Path=/x; b=2")
    expect cookie.name to be ""
    expect cookie.value to be ""
    expect length(keys(cookie.attributes)) to be 0
end

test "web_cookie_parse: rejects a stray quote in a request cookie value"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a=foo\"bar; b=2")
    expect keys(cookies) to be ["b"]
    expect cookies.a is nothing to be yes
    expect cookies.b to be "2"
end

test "web_cookie_parse: duplicate Set-Cookie attributes keep the first value"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("sid=abc; Path=/one; PATH=/two; Secure; Secure")
    expect cookie.path to be "/one"
    expect cookie.secure to be yes
end

test "web_cookie_parse: Set-Cookie attribute names are case-insensitive"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("sid=abc; HTTPONLY; MAX-AGE=60; SAMEsite=Lax; SECURE; PRIORITY=High")
    expect cookie.http_only to be yes
    expect cookie.max_age to be "60"
    expect cookie.same_site to be "Lax"
    expect cookie.secure to be yes
    expect cookie.priority to be "High"
end

test "web_cookie_parse: cookie_attributes handles nothing"
    import web_cookie_parse as W
    set attrs to W.cookie_attributes(nothing)
    expect length(keys(attrs)) to be 0
end

test "web_cookie_parse: get_cookie_value reads nested cookies and pairs"
    import web_cookie_parse as W
    expect W.get_cookie_value({cookies: {a: "1"}}, "a") to be "1"
    expect W.get_cookie_value({pairs: [["b", "2"]]}, "b") to be "2"
    expect W.get_cookie_value({pairs: [{name: "c", value: "3"}]}, "c") to be "3"
    expect W.get_cookie_value({pairs: [["b", "2"]]}, "missing") is nothing to be yes
end

test "web_cookie_parse: parse_set_cookie list keeps existing records"
    import web_cookie_parse as W
    set cookies to W.parse_set_cookie(["a=1; Path=/", {name: "b", value: "2", path: "/two"}])
    expect cookies[0].path to be "/"
    expect cookies[1].name to be "b"
    expect cookies[1].value to be "2"
    expect cookies[1].path to be "/two"
end

test "web_cookie_parse: value semicolons cannot inject Set-Cookie attributes"
    import web_cookie_parse as W
    set header to W.serialize_cookie("sid", "x; Domain=evil.example; Secure", {})
    expect contains(header, "; Domain") to be no
    expect contains(header, "; Secure") to be no
    set parsed to W.parse_set_cookie(header)
    expect parsed.name to be "sid"
    expect parsed.domain is nothing to be yes
    expect parsed.secure to be no
    expect length(keys(parsed.attributes)) to be 0
end

test "web_cookie_parse: serializer percent-encodes quotes backslashes and commas"
    import web_cookie_parse as W
    expect W.serialize_cookie("q", "a\"b\\c", {}) to be "q=a%22b%5Cc"
    expect W.serialize_cookie("q", "a,b", {}) to be "q=a%2Cb"
end

test "web_cookie_parse: rejects empty and missing Set-Cookie names"
    import web_cookie_parse as W
    set empty_name to W.parse_set_cookie("=value; Path=/")
    expect empty_name.name to be ""
    expect empty_name.value to be ""
    expect empty_name.path is nothing to be yes
    expect length(keys(empty_name.attributes)) to be 0
    set missing_equals to W.parse_set_cookie("justname")
    expect missing_equals.name to be ""
    expect missing_equals.value to be ""
    expect length(keys(missing_equals.attributes)) to be 0
end

test "web_cookie_parse: serializer rejects empty and nil names in both call forms"
    import web_cookie_parse as W
    expect W.serialize_cookie("", "v", {}) to be ""
    expect W.serialize_cookie(nothing, "v", {}) to be ""
    expect W.serialize_cookie({name: "", value: "v"}) to be ""
    expect W.serialize_cookie({value: "v"}) to be ""
end

test "web_cookie_parse: cookie_attributes handles lists of labeled header strings"
    import web_cookie_parse as W
    set attrs to W.cookie_attributes(["Set-Cookie: sid=xyz; Path=/app; Secure; HttpOnly"])
    expect attrs.path to be "/app"
    expect attrs.secure to be yes
    expect attrs.http_only to be yes
    expect length(keys(attrs)) to be 3
    set request_only to W.cookie_attributes(["Cookie: a=1"])
    expect length(keys(request_only)) to be 0
    set bare to W.cookie_attributes(["sid=xyz; Domain=example.com; SameSite=None"])
    expect length(keys(bare)) to be 0
end

test "web_cookie_parse: extra attribute pair lists preserve custom name casing"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {attributes: [["X-Trace", "1"]]}) to be "a=b; X-Trace=1"
    expect W.serialize_cookie("a", "b", {attributes: [{name: "X-Trace", value: "1"}]}) to be "a=b; X-Trace=1"
end

test "web_cookie_parse: invalid Max-Age values fail closed"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {max_age: "abc"}) to be ""
    expect W.serialize_cookie("a", "b", {max_age: "-"}) to be ""
    expect W.serialize_cookie("a", "b", {max_age: "1.5"}) to be ""
    expect W.serialize_cookie("a", "b", {max_age: "+60"}) to be ""
end

test "web_cookie_parse: flag presence enables the flag regardless of value"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("a=b; Secure=0; HttpOnly=false; Partitioned=off")
    expect cookie.secure to be yes
    expect cookie.http_only to be yes
    expect cookie.partitioned to be yes
    set explicit_off to W.parse_set_cookie("a=b; Secure=no; HttpOnly=; Partitioned=false")
    expect explicit_off.secure to be yes
    expect explicit_off.http_only to be yes
    expect explicit_off.partitioned to be yes
    set rebuilt to W.serialize_cookie(cookie)
    expect contains(rebuilt, "Secure") to be yes
    expect contains(rebuilt, "HttpOnly") to be yes
    expect contains(rebuilt, "Partitioned") to be yes
end

test "web_cookie_parse: structured record flags still honour explicit booleans"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie({secure: no, http_only: yes, partitioned: no})
    expect cookie.secure to be no
    expect cookie.http_only to be yes
    expect cookie.partitioned to be no
end

test "web_cookie_parse: serializer percent-encodes control and DEL bytes"
    import web_cookie_parse as W
    set header to W.serialize_cookie("sid", "a\u0000b\u001fc\u007fd", {})
    expect header to be "sid=a%00b%1Fc%7Fd"
    expect contains(header, "\u0000") to be no
    expect contains(header, "\u001f") to be no
    expect contains(header, "\u007f") to be no
end

test "web_cookie_parse: whitespace-only and attribute-only Set-Cookie strings are empty cookies"
    import web_cookie_parse as W
    set blank to W.parse_set_cookie("   ")
    expect blank.name to be ""
    expect blank.value to be ""
    expect length(keys(blank.attributes)) to be 0
    set attr_only to W.parse_set_cookie("Secure; HttpOnly; Path=/")
    expect attr_only.name to be ""
    expect attr_only.value to be ""
    expect attr_only.secure to be no
    expect attr_only.http_only to be no
    expect attr_only.path is nothing to be yes
    expect length(keys(attr_only.attributes)) to be 0
    set leading_empty to W.parse_set_cookie("; Path=/; Secure")
    expect leading_empty.name to be ""
    expect length(keys(leading_empty.attributes)) to be 0
end

test "web_cookie_parse: attribute quotes and backslashes are encoded so flags survive"
    import web_cookie_parse as W
    set header to W.serialize_cookie("a", "b", {path: "p\"q\\r", domain: "d\"x", expires: "E\"x\\y", secure: yes, http_only: yes, attributes: [["X-Raw", "v\"w\\z"]]})
    expect header to be "a=b; Path=p%22q%5Cr; Domain=d%22x; Expires=E%22x%5Cy; Secure; HttpOnly; X-Raw=v%22w%5Cz"
    set parsed to W.parse_set_cookie(header)
    expect parsed.secure to be yes
    expect parsed.http_only to be yes
    expect parsed.path to be "p%22q%5Cr"
    expect parsed.domain to be "d%22x"
    expect parsed.expires to be "E%22x%5Cy"
    expect parsed.attributes.x_raw to be "v%22w%5Cz"
end

test "web_cookie_parse: Cookie request headers never contribute attributes"
    import web_cookie_parse as W
    set multi to W.cookie_attributes(["Cookie: a=1; b=2"])
    expect length(keys(multi)) to be 0
    set named to W.cookie_attributes("Cookie: Path=/home; Secure=yes")
    expect length(keys(named)) to be 0
    set list_named to W.cookie_attributes(["Cookie: Path=/home; Secure=yes", "Cookie: HttpOnly; Domain=example.com"])
    expect length(keys(list_named)) to be 0
    set mixed to W.cookie_attributes(["Cookie: a=1; b=2", "Set-Cookie: sid=xyz; Path=/app; Secure"])
    expect mixed.path to be "/app"
    expect mixed.secure to be yes
    expect length(keys(mixed)) to be 2
end

test "web_cookie_parse: empty extra attribute names are omitted in every form"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {attributes: [["", "x"]]}) to be "a=b"
    expect W.serialize_cookie("a", "b", {attributes: [{name: "", value: "x"}]}) to be "a=b"
    expect W.serialize_cookie("a", "b", {attributes: collections.namedtuple([""], ["x"])}) to be "a=b"
    expect W.serialize_cookie("a", "b", {attributes: [[" ", "x"], ["X-Ok", "1"]]}) to be "a=b; X-Ok=1"
    expect W.serialize_cookie("a", "b", {attributes: ["=x", "X-Ok=1"]}) to be "a=b; X-Ok=1"
    set attrs to W.cookie_attributes([["", "x"], {name: "", value: "y"}, ["X-Ok", "1"]])
    expect length(keys(attrs)) to be 1
    expect attrs.x_ok to be "1"
end
