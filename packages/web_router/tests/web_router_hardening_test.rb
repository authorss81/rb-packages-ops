// Slice 3 hardening tests for web_router: request-target normalization,
// malformed input, percent decoding, route precedence, method negotiation,
// registry lifecycle and the static-segment index.

test "web_router hardening: origin-form fragment-only request targets reach root"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/", "home")

    set fragment to R.match_route(router, "GET", "/#top")
    expect fragment.matched to be yes
    expect fragment.status to be 200
    expect fragment.path to be "/"
    expect fragment.handler to be "home"

    set mixed to R.match_route(router, "GET", "/#frag?query=1")
    expect mixed.matched to be yes
    expect mixed.path to be "/"

    expect R.match_route(router, "GET", "/#").matched to be yes
    expect R.match_route(router, "GET", "/?#frag").path to be "/"

    for each bad in ["#top", "#frag?query=1", "#", "?#frag"]
        set rejected to no
        try
            R.match_route(router, "GET", bad)
        catch error of Runtime failure
            set rejected to text.contains(failure.message, "web_router:")
        end
        expect rejected to be yes
    end
end

test "web_router hardening: query and fragment are cut at the earliest marker"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a", "a")
    set router to R.add_route(router, "GET", "/a%3Fb", "question")
    set router to R.add_route(router, "GET", "/a%23b", "hash")

    expect R.match_route(router, "GET", "/a#frag").path to be "/a"
    expect R.match_route(router, "GET", "/a?x=1#frag").path to be "/a"
    expect R.match_route(router, "GET", "/a#frag?x=1").path to be "/a"
    expect R.match_route(router, "GET", "/a%3Fb?x#y").handler to be "question"
    expect R.match_route(router, "GET", "/a%23b#y").handler to be "hash"
end

test "web_router hardening: percent escapes decode with any hex case"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    expect R.match_route(router, "GET", "/f/%c3%a9").params.v to be "é"
    expect R.match_route(router, "GET", "/f/%C3%A9").params.v to be "é"
    expect R.match_route(router, "GET", "/f/%e2%82%ac").params.v to be "€"
    expect R.match_route(router, "GET", "/f/%F0%9F%98%80").params.v to be "😀"
    expect R.match_route(router, "GET", "/f/%2b").params.v to be "+"
    expect R.match_route(router, "GET", "/f/%2B").params.v to be "+"
    expect R.match_route(router, "GET", "/f/%25").params.v to be "%"
    expect R.match_route(router, "GET", "/f/a+b").params.v to be "a+b"
end

test "web_router hardening: malformed partial escapes reject while valid runs decode"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    for each malformed in ["%41%ZZ", "%41%", "a%2", "a%", "%%41", "%2%65"]
        set message to ""
        try
            R.match_route(router, "GET", "/f/" + malformed)
        catch error of Runtime failure
            set message to failure.message
        end
        expect text.contains(message, "web_router:") to be yes
        expect text.contains(message, "malformed percent-encoding") to be yes
    end
    expect R.match_route(router, "GET", "/f/%41%42").params.v to be "AB"
    expect R.match_route(router, "GET", "/f/%25%34%31").params.v to be "%41"
    for each malformed in ["%C3%41", "%FF%41", "%41%FF%42", "%41%C3", "%C3%FF%41", "%E2%82"]
        set message to ""
        try
            R.match_route(router, "GET", "/f/" + malformed)
        catch error of Runtime failure
            set message to failure.message
        end
        expect text.contains(message, "web_router:") to be yes
        expect text.contains(message, "percent-encoded UTF-8") to be yes
    end
end

test "web_router hardening: static patterns are decoded while matching"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/caf%C3%A9/:id", "cafe")
    set router to R.add_route(router, "GET", "/a%20b/:id", "space")
    set router to R.add_route(router, "GET", "/a%2Fb/:id", "slash")

    expect R.match_route(router, "GET", "/café/1").params.id to be "1"
    expect R.match_route(router, "GET", "/caf%C3%A9/2").handler to be "cafe"
    expect R.match_route(router, "GET", "/a%20b/3").handler to be "space"
    expect R.match_route(router, "GET", "/a%2Fb/4").handler to be "slash"
    expect R.match_route(router, "GET", "/a/b/4").matched to be no
end

test "web_router hardening: encoded first segments do not collide in the index"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a%2Fb/:id", "encoded")
    set router to R.add_route(router, "GET", "/a/b/:id", "split")
    set router to R.add_route(router, "GET", "/a/b/c/:id", "deeper")

    expect R.match_route(router, "GET", "/a%2Fb/x").handler to be "encoded"
    expect R.match_route(router, "GET", "/a/b/x").handler to be "split"
    expect R.match_route(router, "GET", "/a/b/c/x").handler to be "deeper"
    expect R.match_route(router, "GET", "/a%2Fb/c/x").matched to be no
end

test "web_router hardening: case-insensitive matching indexes both spellings"
    import web_router as R
    set router to R.new_router({case_sensitive: no})
    set router to R.add_route(router, "GET", "/Users/:id", "users")
    set router to R.add_route(router, "GET", "/Files/*rest", "files")

    expect R.match_route(router, "GET", "/users/ABC").params.id to be "ABC"
    expect R.match_route(router, "GET", "/USERS/abc").params.id to be "abc"
    expect R.match_route(router, "GET", "/files/a/b").params.rest to be "a/b"
    expect R.match_route(router, "GET", "/FILES/A/B").params.rest to be "A/B"
end

test "web_router hardening: clear_routes resets the static index"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/one", "one")
    set router to R.add_route(router, "GET", "/two", "two")
    set router to R.clear_routes(router)
    expect R.route_count(router) to be 0
    expect R.match_route(router, "GET", "/one").status to be 404

    set router to R.add_route(router, "GET", "/three", "three")
    expect R.route_count(router) to be 1
    expect R.match_route(router, "GET", "/three").handler to be "three"
    expect R.match_route(router, "GET", "/one").status to be 404
end

test "web_router hardening: route records prefer path and still validate fields"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, {method: ["get", "head"], path: "/preferred", pattern: "/ignored", handler: {ok: yes}})
    expect router.routes[0].pattern to be "/preferred"
    expect router.routes[0].methods to be ["GET", "HEAD"]
    expect R.match_route(router, "HEAD", "/preferred").handler.ok to be yes

    to wr_h_reject(spec)
        try
            R.add_route(router, spec)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_h_reject({method: "GET", handler: "h"}) to be yes
    expect wr_h_reject({path: "/x", handler: "h"}) to be yes
    expect wr_h_reject({method: "GET", path: 42, handler: "h"}) to be yes
    expect wr_h_reject({method: ["GET", 42], path: "/x", handler: "h"}) to be yes
end

test "web_router hardening: methods accept only RFC 9110 token characters"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "!#$%&'*+-.^_`|~", "/symbols", "symbols")
    expect router.routes[0].methods to be ["!#$%&'*+-.^_`|~"]
    expect R.match_route(router, "!#$%&'*+-.^_`|~", "/symbols").matched to be yes

    to wr_h_reject_method(value)
        try
            R.add_route(router, value, "/bad", "bad")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_h_reject_method("GE T") to be yes
    expect wr_h_reject_method("GET/") to be yes
    expect wr_h_reject_method("GET()") to be yes
    expect wr_h_reject_method("GÉT") to be yes
    expect wr_h_reject_method("GET" + bytes.text([0])) to be yes
    expect wr_h_reject_method(["GET", ""]) to be yes
    expect wr_h_reject_method([["GET"]]) to be yes
    expect wr_h_reject_method("poſt") to be yes
    expect wr_h_reject_method("OPTIONſ") to be yes
    expect wr_h_reject_method("ſ") to be yes
    expect wr_h_reject_method("ﬀ") to be yes
    expect wr_h_reject_method("ı") to be yes

    to wr_h_reject_request_method(value)
        try
            R.match_route(router, value, "/symbols")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_h_reject_request_method("poſt") to be yes
    expect wr_h_reject_request_method("OPTIONſ") to be yes
    expect wr_h_reject_request_method("ſ") to be yes
    expect wr_h_reject_request_method("ﬀ") to be yes
    expect wr_h_reject_request_method("ı") to be yes
end

test "web_router hardening: wildcard methods absorb duplicate method lists"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, ["get", "POST", "*", "GET"], "/any", "any")
    expect router.routes[0].methods to be ["*"]
    expect R.match_route(router, "BREW", "/any").method_allowed to be yes
    expect R.allowed_methods(router, "/any") to be ["*"]
end

test "web_router hardening: a wildcard route collapses allowed methods to just the sentinel"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/both", "get")
    set router to R.add_route(router, "POST", "/both", "post")
    set router to R.add_route(router, "*", "/both", "any")

    expect R.allowed_methods(router, "/both") to be ["*"]
    set blocked to R.match_route(router, "BREW", "/both")
    expect blocked.allowed_methods to be ["*"]

    set reversed to R.new_router()
    set reversed to R.add_route(reversed, "*", "/both", "any")
    set reversed to R.add_route(reversed, "GET", "/both", "get")
    expect R.allowed_methods(reversed, "/both") to be ["*"]

    set wild_only to R.new_router()
    set wild_only to R.add_route(wild_only, "*", "/only", "any")
    expect R.allowed_methods(wild_only, "/only") to be ["*"]
end

test "web_router hardening: optional segments accept zero or exactly one segment"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/items/:id?", "item")

    set missing to R.match_route(router, "GET", "/items")
    expect missing.matched to be yes
    expect missing.params.id is nothing to be yes
    set trailing_rejected to no
    try
        R.match_route(router, "GET", "/items/")
    catch error of Runtime failure
        set trailing_rejected to text.contains(failure.message, "web_router:")
    end
    expect trailing_rejected to be yes
    expect R.match_route(router, "GET", "/items/7").params.id to be "7"
    expect R.match_route(router, "GET", "/items/7/8").matched to be no
end

test "web_router hardening: catch-all captures zero or many decoded segments"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/files/*path", "files")
    set router to R.add_route(router, "GET", "/*rest", "root-rest")

    expect R.match_route(router, "GET", "/files").params.path to be ""
    expect R.match_route(router, "GET", "/files/a").params.path to be "a"
    set encoded to R.match_route(router, "GET", "/files/a%2Fb/c%20d")
    expect encoded.params.path to be "a%2Fb/c d"
    expect encoded.raw_params.path to be "a%2Fb/c%20d"
    for each bad in ["/files/", "/files/a//b///c", "//files/a"]
        set rejected to no
        try
            R.match_route(router, "GET", bad)
        catch error of Runtime failure
            set rejected to text.contains(failure.message, "web_router:")
        end
        expect rejected to be yes
    end
    expect R.match_route(router, "GET", "/").params.rest to be ""
end

test "web_router hardening: repeated catch-all stars use the default name"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/many/**", "many")
    expect R.match_route(router, "GET", "/many/a/b").params.wildcard to be "a/b"
end

test "web_router hardening: static, parameter and wildcard precedence is stable"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x/*rest", "wild")
    set router to R.add_route(router, "GET", "/x/:id", "param")
    set router to R.add_route(router, "GET", "/x/static", "static")
    set router to R.add_route(router, "GET", "/:section/:id", "generic")

    expect R.match_route(router, "GET", "/x/static").handler to be "static"
    expect R.match_route(router, "GET", "/x/other").handler to be "param"
    expect R.match_route(router, "GET", "/x/a/b").handler to be "wild"
    expect R.match_route(router, "GET", "/y/other").handler to be "generic"
end

test "web_router hardening: method_allowed rejects ambiguous one-argument tokens"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/users", "users")
    set router to R.add_route(router, "BREW", "/", "brew-root")

    expect R.method_allowed(router, "/users") to be yes
    expect R.method_allowed(router, "GET") to be no
    expect R.method_allowed(router, "/missing") to be no
    expect R.method_allowed(router, "BREW", "/") to be yes

    set users_message to ""
    try
        R.method_allowed(router, "users")
    catch error of Runtime failure
        set users_message to failure.message
    end
    expect text.contains(users_message, "web_router:") to be yes

    set brew_message to ""
    try
        R.method_allowed(router, "BREW")
    catch error of Runtime failure
        set brew_message to failure.message
    end
    expect text.contains(brew_message, "web_router:") to be yes
end

test "web_router hardening: swapped argument forms are rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/GET", "get-get")
    set router to R.add_route(router, "BREW", "/GET", "brew-get")

    expect R.method_allowed(router, "BREW", "/GET") to be yes
    expect R.method_allowed(router, "GET", "/GET") to be yes
    expect R.method_allowed(router, "GET", "/BREW") to be no
    expect R.match_route(router, "BREW", "/GET").handler to be "brew-get"

    set swapped_match to ""
    try
        R.match_route(router, "/GET", "BREW")
    catch error of Runtime failure
        set swapped_match to failure.message
    end
    expect text.contains(swapped_match, "web_router:") to be yes

    set swapped_allowed to ""
    try
        R.method_allowed(router, "/GET", "BREW")
    catch error of Runtime failure
        set swapped_allowed to failure.message
    end
    expect text.contains(swapped_allowed, "web_router:") to be yes

    set empty_method to ""
    try
        R.match_route(router, "", "GET")
    catch error of Runtime failure
        set empty_method to failure.message
    end
    expect text.contains(empty_method, "web_router:") to be yes
end

test "web_router hardening: 405 reports sorted custom and standard methods"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/r", "get")
    set router to R.add_route(router, "PROPFIND", "/r", "propfind")
    set router to R.add_route(router, "x-custom", "/r", "custom")

    set result to R.match_route(router, "POST", "/r")
    expect result.status to be 405
    expect result.route_method is nothing to be yes
    expect result.handler is nothing to be yes
    expect result.allowed_methods to be ["GET", "HEAD", "PROPFIND", "X-CUSTOM"]
end

test "web_router hardening: malformed paths and routers are rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "x")

    to wr_h_reject_match(method, path)
        try
            R.match_route(router, method, path)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and R.route_count(router) is 1
        end
        give back no
    end
    expect wr_h_reject_match("GET", "x" + bytes.text([0])) to be yes
    expect wr_h_reject_match("GET" + bytes.text([0]), "/x") to be yes
    expect wr_h_reject_match("GET", {a: 1}) to be yes
    expect wr_h_reject_match(["GET"], "/x") to be yes

    to wr_h_reject_router(value)
        try
            R.match_route(value, "GET", "/x")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and R.route_count(router) is 1
        end
        give back no
    end
    expect wr_h_reject_router("not-a-router") to be yes
    expect wr_h_reject_router([]) to be yes
    expect wr_h_reject_router({routes: "not-a-list"}) to be yes
end

test "web_router hardening: request targets reject alias-prone separators"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/admin/secret", "secret")
    set router to R.add_route(router, "GET", "/a/:x/b", "dotted")

    set canonical to R.match_route(router, "GET", "/admin/secret?x=1")
    expect canonical.matched to be yes
    expect canonical.path to be "/admin/secret"
    expect canonical.raw_path to be "/admin/secret"

    to wr_h_reject_alias(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_h_reject_alias("//admin///secret/?x=1") to be yes
    expect wr_h_reject_alias("/admin/secret/") to be yes
    expect wr_h_reject_alias("/admin//secret") to be yes
    expect wr_h_reject_alias("admin/secret") to be yes
    expect wr_h_reject_alias("a//b/") to be yes
    expect wr_h_reject_alias("///") to be yes

    to wr_h_reject_dotted(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_h_reject_dotted("/a/../b") to be yes
    expect wr_h_reject_dotted("/a/%2E%2E/b") to be yes
    expect wr_h_reject_dotted("/a/./b") to be yes
    expect wr_h_reject_dotted("/a b") to be yes
    expect wr_h_reject_dotted("/a\\b") to be yes
end

test "web_router hardening: explicit nil paths are rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/GET", "get-get")
    set router to R.add_route(router, "POST", "/GET", "post-get")

    set caught to no
    try
        R.match_route(router, "GET", nothing)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.allowed_methods(router, nothing)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.match_route(router, nothing, nothing)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.method_allowed(router, nothing, nothing)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    expect R.match_route(router, "GET", "/GET").handler to be "get-get"
    expect R.allowed_methods(router, "/GET") to be ["GET", "HEAD", "POST"]
end

test "web_router hardening: malformed patterns are rejected without side effects"
    import web_router as R
    set router to R.new_router()

    to wr_h_reject_pattern(value)
        try
            R.add_route(router, "GET", value, "h")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and R.route_count(router) is 0
        end
        give back no
    end
    expect wr_h_reject_pattern("/x?y=1") to be yes
    expect wr_h_reject_pattern("/x#frag") to be yes
    expect wr_h_reject_pattern("/x" + bytes.text([0])) to be yes
    expect wr_h_reject_pattern("/:") to be yes
    expect wr_h_reject_pattern("/:1id") to be yes
    expect wr_h_reject_pattern("/:id/:id") to be yes
    expect wr_h_reject_pattern("/:id?/edit") to be yes
    expect wr_h_reject_pattern("/*rest/edit") to be yes
    expect wr_h_reject_pattern("/:rest/*rest") to be yes
    expect wr_h_reject_pattern("/*one/*two") to be yes
    expect R.route_count(router) to be 0
end

test "web_router hardening: releasing a fake router does not disturb the registry"
    import web_router as R
    set router to R.new_router()
    R.add_route(router, "GET", "/kept", "kept")
    expect R.route_count(router) to be 1

    to wr_h_reject_release(value)
        try
            R.release_router(value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and R.route_count(router) is 1
        end
        give back no
    end
    expect wr_h_reject_release({routes: []}) to be yes
    expect wr_h_reject_release({id: 999999, generation: 1, routes: []}) to be yes
    expect wr_h_reject_release({routes: "not-a-list"}) to be yes
    expect wr_h_reject_release({id: router.id, generation: router.generation, routes: []}) to be yes
    expect wr_h_reject_release({id: router.id, generation: router.generation, routes: [], capability: "wr1|1|1|1|deadbeef"}) to be yes

    expect R.route_count(router) to be 1
    expect R.match_route(router, "GET", "/kept").matched to be yes
end

test "web_router hardening: release returns the latest unassigned router state"
    import web_router as R
    set router to R.new_router()
    R.add_route(router, "GET", "/late", "late")
    set released to R.release_router(router)
    expect R.route_count(released) to be 1
    expect R.match_route(released, "GET", "/late").handler to be "late"
end

test "web_router hardening: boolean options accept yes/no words and numbers"
    import web_router as R
    expect R.new_router({case_sensitive: 1}).case_sensitive to be yes
    expect R.new_router({case_sensitive: 0}).case_sensitive to be no
    expect R.new_router({case_sensitive: " OFF "}).case_sensitive to be no
    expect R.new_router({case_sensitive: " TRUE "}).case_sensitive to be yes
end
