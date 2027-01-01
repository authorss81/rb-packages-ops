// Slice 3 hardening tests for web_router. These extend the nominal, edge,
// stress and hardening suites with numeric option handling, encoded control
// bytes in static routes, malformed escape runs, case-insensitive encoded
// indexing, idempotent release and bounded malformed-input checks. Existing
// behaviour is preserved; only documented inputs are exercised.

test "web_router slice3: numeric case_sensitive options and invalid values"
    import web_router as R
    expect R.new_router({case_sensitive: 1}).case_sensitive to be yes
    expect R.new_router({case_sensitive: 0}).case_sensitive to be no
    expect R.new_router({case_sensitive: 1.0}).case_sensitive to be yes

    to wr_s3_reject_option(value)
        try
            R.new_router({case_sensitive: value})
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_s3_reject_option(2) to be yes
    expect wr_s3_reject_option(-1) to be yes
    expect wr_s3_reject_option(nothing) to be yes
    expect wr_s3_reject_option("maybe") to be yes
end

test "web_router slice3: whitespace-only patterns trim to root while raw space and relative targets reject"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "   ", "root")
    expect router.routes[0].pattern to be "/"
    expect R.match_route(router, "GET", "/").handler to be "root"
    expect R.match_route(router, "GET", "/?#frag").handler to be "root"

    for each raw in ["   ", " / ", "", "?#frag"]
        set message to ""
        try
            R.match_route(router, "GET", raw)
        catch error of Runtime failure
            set message to failure.message
        end
        expect text.contains(message, "web_router:") to be yes
    end
end

test "web_router slice3: encoded controls are rejected in patterns and targets"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/safe/:id", "safe")

    to wr_s3_reject_add(method, pattern)
        try
            R.add_route(router, method, pattern, "bad")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
        end
        give back no
    end
    to wr_s3_reject_match(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
        end
        give back no
    end
    expect wr_s3_reject_add("GET", "/%09") to be yes
    expect wr_s3_reject_add("GET", "/a%00b") to be yes
    expect wr_s3_reject_add("GET", "/c1/%C2%85") to be yes
    expect wr_s3_reject_add("GET", "/sep/%E2%80%A8") to be yes
    expect wr_s3_reject_add("GET", "/bidi/%E2%80%AE") to be yes
    expect wr_s3_reject_add("GET", "/%C2%85/:id") to be yes
    expect wr_s3_reject_match("/safe/%09") to be yes
    expect wr_s3_reject_match("/safe/%C2%85") to be yes
    expect R.route_count(router) to be 1
    expect R.match_route(router, "GET", "/safe/ok").handler to be "safe"

    to wr_s3_reject_raw(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_s3_reject_raw("/" + bytes.text([9])) to be yes
    expect wr_s3_reject_raw("/a" + bytes.text([0]) + "b") to be yes
    expect wr_s3_reject_raw("/p/" + bytes.text([194, 133])) to be yes
    expect wr_s3_reject_raw("/p/" + bytes.text([226, 128, 168])) to be yes
    expect wr_s3_reject_raw("/p/" + bytes.text([226, 128, 174])) to be yes
end

test "web_router slice3: encoded separators stay within optional and catch-all captures"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/o/:v?", "opt")
    set router to R.add_route(router, "GET", "/w/*rest", "wild")

    expect R.match_route(router, "GET", "/o/a%2Fb").params.v to be "a%2Fb"
    expect R.match_route(router, "GET", "/o/a/b").matched to be no
    expect R.match_route(router, "GET", "/w/a%2Fb/c%2Fd").params.rest to be "a%2Fb/c%2Fd"
    expect R.match_route(router, "GET", "/w/a%2Fb/c%2Fd").raw_params.rest to be "a%2Fb/c%2Fd"
    expect R.match_route(router, "GET", "/w/a/b/c/d").params.rest to be "a/b/c/d"
end

test "web_router slice3: malformed escape runs reject while valid boundaries decode"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    for each malformed in ["%41%ZZ%42", "%41%4%42", "%41%42%", "%2%65%2%65"]
        set escape_message to ""
        try
            R.match_route(router, "GET", "/f/" + malformed)
        catch error of Runtime failure
            set escape_message to failure.message
        end
        expect text.contains(escape_message, "web_router:") to be yes
        expect text.contains(escape_message, "malformed percent-encoding") to be yes
    end
    expect R.match_route(router, "GET", "/f/%41%42").params.v to be "AB"
    expect R.match_route(router, "GET", "/f/%25%34%31").params.v to be "%41"
    set malformed_rejected to no
    try
        R.match_route(router, "GET", "/f/%41%C3")
    catch error of Runtime failure
        set malformed_rejected to text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded UTF-8")
    end
    expect malformed_rejected to be yes
    set nul_rejected to no
    try
        R.match_route(router, "GET", "/f/%00%41")
    catch error of Runtime failure
        set nul_rejected to text.contains(failure.message, "web_router:")
    end
    expect nul_rejected to be yes
end

test "web_router slice3: encoded slash route does not match root or split path"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/%2F", "slash")

    expect R.match_route(router, "GET", "/%2F").handler to be "slash"
    expect R.match_route(router, "GET", "/%2f").handler to be "slash"
    expect R.match_route(router, "GET", "/").status to be 404
    set repeated_rejected to no
    try
        R.match_route(router, "GET", "//")
    catch error of Runtime failure
        set repeated_rejected to text.contains(failure.message, "web_router:")
    end
    expect repeated_rejected to be yes
end

test "web_router slice3: unknown custom methods report 405 with sorted allowed methods"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/r", "get")
    set router to R.add_route(router, "POST", "/r", "post")
    set router to R.add_route(router, "x-put", "/r", "custom")

    set blocked to R.match_route(router, "BREW", "/r?x=1")
    expect blocked.status to be 405
    expect blocked.method_allowed to be no
    expect blocked.allowed_methods to be ["GET", "HEAD", "POST", "X-PUT"]
    expect R.method_allowed(router, "BREW", "/r?x=1") to be no
    expect R.allowed_methods(router, "/r?x=1") to be ["GET", "HEAD", "POST", "X-PUT"]

    set wild to R.new_router()
    set wild to R.add_route(wild, "*", "/any", "any")
    set allowed to R.match_route(wild, "BREW", "/any")
    expect allowed.matched to be yes
    expect allowed.route_method to be "BREW"
end

test "web_router slice3: route records prefer empty path and ignore extra fields"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, {method: "GET", path: "", pattern: "/ignored", handler: "home", name: "meta", extra: 42})

    expect router.routes[0].pattern to be "/"
    expect router.routes[0].name to be "meta"
    expect R.match_route(router, "GET", "/").handler to be "home"
    expect R.match_route(router, "GET", "/ignored").status to be 404
end

test "web_router slice3: case-insensitive encoded first segments index correctly"
    import web_router as R
    set router to R.new_router({case_sensitive: no})
    set router to R.add_route(router, "GET", "/A%2Fb/:id", "encoded")
    set router to R.add_route(router, "GET", "/a/b/:id", "split")
    set router to R.add_route(router, "GET", "/a/b/c/:id", "deeper")

    expect R.match_route(router, "GET", "/a%2fb/x").handler to be "encoded"
    expect R.match_route(router, "GET", "/A/B/x").handler to be "split"
    expect R.match_route(router, "GET", "/A/B/C/x").handler to be "deeper"
    expect R.match_route(router, "GET", "/a%2fb/c/x").matched to be no
end

test "web_router slice3: repeated release is idempotent and detached from reused ids"
    import web_router as R
    set old to R.new_router()
    set old to R.add_route(old, "GET", "/old", "old")
    R.release_router(old)
    R.release_router(old)

    set fresh to R.new_router()
    set fresh to R.add_route(fresh, "GET", "/fresh", "fresh")
    set old to R.add_route(old, "GET", "/late", "late")

    expect R.route_count(old) to be 2
    expect R.match_route(old, "GET", "/late").handler to be "late"
    expect R.match_route(old, "GET", "/fresh").matched to be no
    expect R.match_route(fresh, "GET", "/fresh").handler to be "fresh"
    expect R.match_route(fresh, "GET", "/late").matched to be no
end

test "web_router slice3: malformed arguments are rejected consistently"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "x")

    set caught to no
    try
        R.match_route(router, 42, "/x")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.allowed_methods(router, 42)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.method_allowed(router, "GET", 42)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.split_segments(42)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.new_router(42)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router slice3: long mixed malformed escapes reject boundedly"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    set bad to ""
    set index to 0
    while index < 1024
        set bad to bad + "%ZZ"
        set index to index + 1
    end
    set bad_message to ""
    try
        R.match_route(router, "GET", "/f/" + bad)
    catch error of Runtime failure
        set bad_message to failure.message
    end
    expect text.contains(bad_message, "web_router:") to be yes
    expect text.contains(bad_message, "malformed percent-encoding") to be yes

    set encoded to ""
    set index to 0
    while index < 1024
        set encoded to encoded + "%41"
        set index to index + 1
    end
    set decoded to R.match_route(router, "GET", "/f/" + encoded)
    expect length(decoded.params.v) to be 1024
end
