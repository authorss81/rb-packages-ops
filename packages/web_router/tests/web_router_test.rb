// Tests for the web_router package.

test "web_router: new_router starts empty with case sensitive matching"
    import web_router as R
    set router to R.new_router()
    expect R.route_count(router) to be 0
    expect router.case_sensitive to be yes
    expect router.routes to be []
end

test "web_router: new_router accepts options and normalizes booleans"
    import web_router as R
    set insensitive to R.new_router({case_sensitive: no})
    expect insensitive.case_sensitive to be no
    set textual to R.new_router({case_sensitive: "false"})
    expect textual.case_sensitive to be no
    set enabled to R.new_router({case_sensitive: "yes"})
    expect enabled.case_sensitive to be yes
end

test "web_router: new_router rejects malformed options"
    import web_router as R
    set caught to no
    try
        R.new_router("not-a-record")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.new_router({case_sensitive: "maybe"})
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: add_route stores routes and reports the count"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/", "home")
    expect R.route_count(router) to be 1
    expect router.routes[0].pattern to be "/"
    expect router.routes[0].methods to be ["GET"]
    expect router.routes[0].handler to be "home"
end

test "web_router: add_route normalizes methods and leading slash while rejecting repeated or trailing slashes"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "post", "users/:id", "create")
    expect router.routes[0].methods to be ["POST"]
    expect router.routes[0].pattern to be "/users/:id"
    expect router.routes[0].segments[0].value to be "users"
    expect router.routes[0].segments[1].name to be "id"
    for each bad in ["/users//:id", "/users/:id/", "//", "///", "users//:id/"]
        set rejected to no
        try
            R.add_route(router, "GET", bad, "bad")
        catch error of Runtime failure
            set rejected to text.contains(failure.message, "web_router:")
        end
        expect rejected to be yes
    end
    expect R.route_count(router) to be 1
end

test "web_router: add_route accepts a list of methods"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, ["get", "head", "GET"], "/health", "ok")
    expect router.routes[0].methods to be ["GET", "HEAD"]
end

test "web_router: add_route preserves ANY and ALL as ordinary methods"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "any", "/anything", "ok")
    expect router.routes[0].methods to be ["ANY"]
    expect R.match_route(router, "ANY", "/anything").handler to be "ok"
    expect R.match_route(router, "GET", "/anything").status to be 405
    expect R.allowed_methods(router, "/anything") to be ["ANY"]

    set router to R.add_route(router, "ALL", "/all", "all")
    expect router.routes[1].methods to be ["ALL"]
    expect R.match_route(router, "ALL", "/all").handler to be "all"
    expect R.match_route(router, "DELETE", "/all").status to be 405
    expect R.allowed_methods(router, "/all") to be ["ALL"]
end

test "web_router: add_route defaults to GET with the short form"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "/short", "handler")
    expect router.routes[0].methods to be ["GET"]
    expect router.routes[0].pattern to be "/short"
    expect router.routes[0].handler to be "handler"
end

test "web_router: add_route short form accepts path-like handler values"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "/home", "views/home.html")
    set router to R.add_route(router, "/remote", "https://example.com/x")
    set router to R.add_route(router, "/empty", "")
    set router to R.add_route(router, "/query", "a?b")
    set router to R.add_route(router, "/fragment", "a#b")
    set router to R.add_route(router, "/slash", "/")
    set router to R.add_route(router, "/both", "/also/a/path")

    expect router.routes[0].methods to be ["GET"]
    expect router.routes[0].pattern to be "/home"
    expect router.routes[0].handler to be "views/home.html"
    expect R.match_route(router, "GET", "/home").handler to be "views/home.html"

    expect router.routes[1].pattern to be "/remote"
    expect router.routes[1].handler to be "https://example.com/x"
    expect R.match_route(router, "GET", "/remote").handler to be "https://example.com/x"

    expect router.routes[2].pattern to be "/empty"
    expect router.routes[2].handler to be ""
    expect R.match_route(router, "GET", "/empty").handler to be ""

    expect router.routes[3].pattern to be "/query"
    expect router.routes[3].handler to be "a?b"
    expect R.match_route(router, "GET", "/query").handler to be "a?b"

    expect router.routes[4].pattern to be "/fragment"
    expect router.routes[4].handler to be "a#b"
    expect R.match_route(router, "GET", "/fragment").handler to be "a#b"

    expect router.routes[5].pattern to be "/slash"
    expect router.routes[5].handler to be "/"
    expect R.match_route(router, "GET", "/slash").handler to be "/"

    expect router.routes[6].pattern to be "/both"
    expect router.routes[6].handler to be "/also/a/path"
    expect R.match_route(router, "GET", "/both").handler to be "/also/a/path"
end

test "web_router: add_route short form requires a handler"
    import web_router as R
    set router to R.new_router()
    set caught to no
    try
        R.add_route(router, "/missing-handler")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
    expect R.route_count(router) to be 0
end

test "web_router: add_route accepts a route record"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, {method: "GET", path: "/record", handler: "h", name: "record"})
    expect router.routes[0].pattern to be "/record"
    expect router.routes[0].handler to be "h"
    expect router.routes[0].name to be "record"
end

test "web_router: add_route accepts the pattern field in a route record"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, {method: "PUT", pattern: "/pattern", handler: "h"})
    expect router.routes[0].pattern to be "/pattern"
end

test "web_router: add_route rejects malformed methods"
    import web_router as R
    set router to R.new_router()
    set caught to no
    try
        R.add_route(router, "", "/x", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, 42, "/x", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, [], "/x", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GE T", "/x", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: add_route rejects malformed patterns"
    import web_router as R
    set router to R.new_router()

    set caught to no
    try
        R.add_route(router, "GET", 42, "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GET", "/x?y=1", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GET", "/x#frag", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GET", "/x" + bytes.text([0]), "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: add_route rejects malformed parameter names"
    import web_router as R
    set router to R.new_router()

    set caught to no
    try
        R.add_route(router, "GET", "/users/:", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GET", "/users/:1id", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GET", "/users/:id/:id", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: add_route rejects misplaced optional and catch-all segments"
    import web_router as R
    set router to R.new_router()

    set caught to no
    try
        R.add_route(router, "GET", "/:id?/edit", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GET", "/*rest/edit", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, "GET", "/:a/*rest/:b", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: add_route rejects malformed routers"
    import web_router as R
    set caught to no
    try
        R.add_route("not-a-router", "GET", "/", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route({routes: "not-a-list"}, "GET", "/", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: split_segments requires strict origin-form paths"
    import web_router as R
    expect R.split_segments("/") to be []
    expect R.split_segments("/a") to be ["a"]
    expect R.split_segments("/a/b") to be ["a", "b"]

    to wr_split_rejected(value)
        try
            R.split_segments(value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_split_rejected("") to be yes
    expect wr_split_rejected("///") to be yes
    expect wr_split_rejected("a") to be yes
    expect wr_split_rejected("a/b") to be yes
    expect wr_split_rejected("/a/") to be yes
    expect wr_split_rejected("//a") to be yes
    expect wr_split_rejected("/a//b") to be yes
end

test "web_router: split_segments rejects dot segments and preserves encoded text"
    import web_router as R
    expect R.split_segments("/a%2Fb/c") to be ["a%2Fb", "c"]
    expect R.split_segments("/a%5Cb/c") to be ["a%5Cb", "c"]

    to wr_split_dot_rejected(value)
        try
            R.split_segments(value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_split_dot_rejected("/a/./b/../c") to be yes
    expect wr_split_dot_rejected("/a/%2E%2E/b") to be yes
    expect wr_split_dot_rejected("/a/%252E%252E/b") to be yes
    expect wr_split_dot_rejected("/a b/c") to be yes
    expect wr_split_dot_rejected("/a\\b/c") to be yes
end

test "web_router: split_segments rejects malformed paths"
    import web_router as R
    set caught to no
    try
        R.split_segments(nothing)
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
        R.split_segments("a" + bytes.text([0]) + "b")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: match_route matches the root route"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/", "home")
    set result to R.match_route(router, "GET", "/")
    expect result.matched to be yes
    expect result.status to be 200
    expect result.handler to be "home"
    expect length(keys(result.params)) to be 0
end

test "web_router: match_route matches static paths"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/users/list", "list")
    set result to R.match_route(router, "GET", "/users/list")
    expect result.matched to be yes
    expect result.handler to be "list"
    expect result.route.pattern to be "/users/list"
end

test "web_router: match_route captures named parameters"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/users/:id/posts/:post", "show")
    set result to R.match_route(router, "GET", "/users/42/posts/hello")
    expect result.matched to be yes
    expect result.params.id to be "42"
    expect result.params.post to be "hello"
end

test "web_router: match_route percent-decodes captured parameters"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/files/:name", "file")
    set result to R.match_route(router, "GET", "/files/caf%C3%A9%20menu")
    expect result.params.name to be "café menu"
end

test "web_router: match_route rejects malformed percent escapes"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/files/:name", "file")
    to wr_reject_malformed_percent(path)
        try
            R.match_route(router, "GET", path)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "malformed percent-encoding")
        end
        give back no
    end
    expect wr_reject_malformed_percent("/files/bad%zz") to be yes
    expect wr_reject_malformed_percent("/files/bad%2") to be yes
    expect wr_reject_malformed_percent("/files/bad%") to be yes
    expect wr_reject_malformed_percent("/files/bad%2%65") to be yes
    expect R.match_route(router, "GET", "/files/good%41").params.name to be "goodA"
end

test "web_router: match_route captures a catch-all"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/files/*path", "file")
    set result to R.match_route(router, "GET", "/files/a/b/c.txt")
    expect result.matched to be yes
    expect result.params.path to be "a/b/c.txt"
end

test "web_router: match_route allows an empty catch-all"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/files/*path", "file")
    set result to R.match_route(router, "GET", "/files")
    expect result.matched to be yes
    expect result.params.path to be ""
end

test "web_router: match_route decodes each catch-all segment safely"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/files/*path", "file")
    set result to R.match_route(router, "GET", "/files/a%2Fb/c%20d")
    expect result.params.path to be "a%2Fb/c d"
    expect result.raw_params.path to be "a%2Fb/c%20d"
end

test "web_router: match_route handles optional trailing parameters"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/users/:id?", "show")
    set present to R.match_route(router, "GET", "/users/7")
    expect present.matched to be yes
    expect present.params.id to be "7"
    set missing to R.match_route(router, "GET", "/users")
    expect missing.matched to be yes
    expect missing.params.id is nothing to be yes
end

test "web_router: match_route rejects trailing duplicate and relative targets"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a/b", "ab")
    expect R.match_route(router, "GET", "/a/b").matched to be yes

    to wr_match_rejected(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_match_rejected("/a/b/") to be yes
    expect wr_match_rejected("//a//b//") to be yes
    expect wr_match_rejected("/a//b") to be yes
    expect wr_match_rejected("a/b") to be yes
    expect wr_match_rejected("") to be yes
end

test "web_router: match_route ignores query strings and fragments"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/search", "search")
    set result to R.match_route(router, "GET", "/search?q=red#top")
    expect result.matched to be yes
    expect result.path to be "/search"
end

test "web_router: match_route is case sensitive by default"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/Users", "users")
    expect R.match_route(router, "GET", "/Users").matched to be yes
    expect R.match_route(router, "GET", "/users").matched to be no
end

test "web_router: match_route can be case insensitive"
    import web_router as R
    set router to R.new_router({case_sensitive: no})
    set router to R.add_route(router, "GET", "/Users/:id", "users")
    set result to R.match_route(router, "GET", "/users/ABC")
    expect result.matched to be yes
    expect result.params.id to be "ABC"
end

test "web_router: a static route beats a parameter route"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/users/:id", "param")
    set router to R.add_route(router, "GET", "/users/me", "static")
    expect R.match_route(router, "GET", "/users/me").handler to be "static"
    expect R.match_route(router, "GET", "/users/7").handler to be "param"
end

test "web_router: a parameter route beats a catch-all route"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/files/*path", "wild")
    set router to R.add_route(router, "GET", "/files/:name", "named")
    expect R.match_route(router, "GET", "/files/a").handler to be "named"
    expect R.match_route(router, "GET", "/files/a/b").handler to be "wild"
end

test "web_router: a longer static prefix wins"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/:section/:id", "generic")
    set router to R.add_route(router, "GET", "/users/:id", "users")
    expect R.match_route(router, "GET", "/users/9").handler to be "users"
end

test "web_router: match_route returns 404 for an unknown path"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/known", "known")
    set result to R.match_route(router, "GET", "/missing")
    expect result.matched to be no
    expect result.status to be 404
    expect result.handler is nothing to be yes
    expect result.allowed_methods to be []
end

test "web_router: match_route returns 405 and allowed methods"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/items", "list")
    set router to R.add_route(router, "POST", "/items", "create")
    set router to R.add_route(router, "DELETE", "/items", "remove")
    set result to R.match_route(router, "PUT", "/items")
    expect result.matched to be no
    expect result.status to be 405
    expect result.method_allowed to be no
    expect result.allowed_methods to be ["DELETE", "GET", "HEAD", "POST"]
end

test "web_router: HEAD falls back to a GET route"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/page", "page")
    set result to R.match_route(router, "HEAD", "/page")
    expect result.matched to be yes
    expect result.route_method to be "GET"
    expect result.head_fallback to be yes
    expect result.handler to be "page"
end

test "web_router: an explicit HEAD route wins over the GET fallback"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/page", "get")
    set router to R.add_route(router, "HEAD", "/page", "head")
    set result to R.match_route(router, "HEAD", "/page")
    expect result.route_method to be "HEAD"
    expect result.head_fallback to be no
    expect result.handler to be "head"
end

test "web_router: a wildcard method route matches every method"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "*", "/any", "any")
    expect R.match_route(router, "GET", "/any").matched to be yes
    expect R.match_route(router, "PATCH", "/any").matched to be yes
    expect R.match_route(router, "GET", "/any").allowed_methods to be ["*"]
end

test "web_router: method_allowed uses positional arguments and path-only shorthand"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/items", "list")
    set router to R.add_route(router, "POST", "/items", "create")
    expect R.method_allowed(router, "GET", "/items") to be yes
    expect R.method_allowed(router, "/items") to be yes
    expect R.method_allowed(router, "HEAD", "/items") to be yes
    expect R.method_allowed(router, "PUT", "/items") to be no
    expect R.method_allowed(router, "GET", "/missing") to be no

    set swapped_message to ""
    try
        R.method_allowed(router, "/items", "GET")
    catch error of Runtime failure
        set swapped_message to failure.message
    end
    expect text.contains(swapped_message, "web_router:") to be yes
end

test "web_router: method_allowed defaults to GET and the root path"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/", "home")
    expect R.method_allowed(router, "/") to be yes
    expect R.method_allowed(router, "GET") to be yes
end

test "web_router: allowed_methods lists every method for a path"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "get")
    set router to R.add_route(router, "PATCH", "/x", "patch")
    expect R.allowed_methods(router, "/x") to be ["GET", "HEAD", "PATCH"]
    expect R.allowed_methods(router, "/missing") to be []
end

test "web_router: match_route accepts path-only form and rejects swapped forms"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/only", "only")
    expect R.match_route(router, "/only").handler to be "only"

    set swap_message to ""
    try
        R.match_route(router, "/only", "GET")
    catch error of Runtime failure
        set swap_message to failure.message
    end
    expect text.contains(swap_message, "web_router:") to be yes
end

test "web_router: custom methods are not promoted by method-looking paths"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/BREW", "get-brew")
    set router to R.add_route(router, "BREW", "/GET", "brew-get")

    set positional to R.match_route(router, "BREW", "/GET")
    expect positional.matched to be yes
    expect positional.handler to be "brew-get"
    expect positional.method to be "BREW"
    expect positional.path to be "/GET"
    expect positional.route_method to be "BREW"

    set relative_message to ""
    try
        R.match_route(router, "BREW", "GET")
    catch error of Runtime failure
        set relative_message to failure.message
    end
    expect text.contains(relative_message, "web_router:") to be yes

    set swap_message to ""
    try
        R.match_route(router, "/BREW", "GET")
    catch error of Runtime failure
        set swap_message to failure.message
    end
    expect text.contains(swap_message, "web_router:") to be yes

    expect R.match_route(router, "GET", "/BREW").handler to be "get-brew"
    expect R.method_allowed(router, "BREW", "/GET") to be yes
end

test "web_router: a custom method token cannot borrow a GET route"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/BREW", "get-brew")

    set result to R.match_route(router, "BREW", "/GET")
    expect result.matched to be no
    expect result.status to be 404
    set relative_rejected to no
    try
        R.match_route(router, "BREW", "GET")
    catch error of Runtime failure
        set relative_rejected to text.contains(failure.message, "web_router:")
    end
    expect relative_rejected to be yes
    expect R.method_allowed(router, "BREW", "/GET") to be no
    expect R.method_allowed(router, "GET", "/BREW") to be yes
end

test "web_router: match_route rejects malformed arguments"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "x")

    set caught to no
    try
        R.match_route(router, "GET", 42)
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.match_route(router, 42, "/x")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.match_route("not-a-router", "GET", "/x")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: add_route updates a router even when the result is ignored"
    import web_router as R
    set router to R.new_router()
    R.add_route(router, "GET", "/ignored", "ignored")
    expect R.route_count(router) to be 1
    expect R.match_route(router, "GET", "/ignored").matched to be yes
end

test "web_router: routers keep independent route tables"
    import web_router as R
    set first to R.new_router()
    set second to R.new_router()
    set first to R.add_route(first, "GET", "/a", "a")
    set second to R.add_route(second, "GET", "/b", "b")
    expect R.route_count(first) to be 1
    expect R.route_count(second) to be 1
    expect R.match_route(first, "GET", "/b").matched to be no
    expect R.match_route(second, "GET", "/a").matched to be no
end

test "web_router: clear_routes empties the router"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a", "a")
    set router to R.add_route(router, "GET", "/b", "b")
    set router to R.clear_routes(router)
    expect R.route_count(router) to be 0
    expect R.match_route(router, "GET", "/a").status to be 404
end

test "web_router: route_count rejects malformed routers"
    import web_router as R
    set caught to no
    try
        R.route_count("not-a-router")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: duplicate routes keep insertion order"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/dup", "first")
    set router to R.add_route(router, "GET", "/dup", "second")
    expect R.route_count(router) to be 2
    expect R.match_route(router, "GET", "/dup").handler to be "first"
end

test "web_router: method names may contain hyphens and underscores"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "x-custom_method", "/custom", "custom")
    expect router.routes[0].methods to be ["X-CUSTOM_METHOD"]
    expect R.match_route(router, "x-custom_method", "/custom").matched to be yes
end

test "web_router: method names accept the full RFC 9110 token set"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "x+json", "/plus", "plus")
    set router to R.add_route(router, "x.y", "/dot", "dot")
    set router to R.add_route(router, "x!y", "/bang", "bang")
    expect router.routes[0].methods to be ["X+JSON"]
    expect router.routes[1].methods to be ["X.Y"]
    expect router.routes[2].methods to be ["X!Y"]
    expect R.match_route(router, "x+json", "/plus").handler to be "plus"
    expect R.match_route(router, "X.Y", "/dot").handler to be "dot"
    expect R.match_route(router, "x!y", "/bang").handler to be "bang"
end

test "web_router: parameters are captured from unicode segments"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/café/:item", "item")
    set result to R.match_route(router, "GET", "/café/thé")
    expect result.matched to be yes
    expect result.params.item to be "thé"
end

test "web_router: stress many routes and repeated matches"
    import web_router as R
    set router to R.new_router()
    set index to 0
    while index < 300
        set router to R.add_route(router, "GET", "/r" + to_text(index) + "/:id", "handler-" + to_text(index))
        set index to index + 1
    end
    expect R.route_count(router) to be 300
    set check to 0
    while check < 300
        set result to R.match_route(router, "GET", "/r" + to_text(check) + "/value")
        expect result.matched to be yes
        expect result.handler to be "handler-" + to_text(check)
        expect result.params.id to be "value"
        set check to check + 1
    end
end

test "web_router: stress a wide method table on one path"
    import web_router as R
    set router to R.new_router()
    set methods to ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS", "TRACE"]
    for each method in methods
        set router to R.add_route(router, method, "/wide", method)
    end
    for each method in methods
        expect R.match_route(router, method, "/wide").handler to be method
    end
    set blocked to R.match_route(router, "CONNECT", "/wide")
    expect blocked.status to be 405
    expect blocked.allowed_methods to be ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT", "TRACE"]
end

test "web_router: match_route does not mutate the route table"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/stable/:id", "stable")
    set before to R.route_count(router)
    set result to R.match_route(router, "GET", "/stable/1")
    expect result.matched to be yes
    expect R.route_count(router) to be before
    expect router.routes[0].pattern to be "/stable/:id"
end

test "web_router: a bare catch-all uses the default wildcard name"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/static/*", "static")
    set result to R.match_route(router, "GET", "/static/css/app.css")
    expect result.matched to be yes
    expect result.params.wildcard to be "css/app.css"
end

test "web_router: add_route rejects a catch-all that reuses a parameter name"
    import web_router as R
    set router to R.new_router()
    set caught to no
    try
        R.add_route(router, "GET", "/:rest/*rest", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: wildcard method routes allow arbitrary methods"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "*", "/open", "open")
    expect R.method_allowed(router, "BREW", "/open") to be yes
    expect R.allowed_methods(router, "/open") to be ["*"]
end

test "web_router: an origin-form query-only request path matches the root route"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/", "home")
    set result to R.match_route(router, "GET", "/?page=2")
    expect result.matched to be yes
    expect result.path to be "/"
    set rejected to no
    try
        R.match_route(router, "GET", "?page=2")
    catch error of Runtime failure
        set rejected to text.contains(failure.message, "web_router:")
    end
    expect rejected to be yes
end

test "web_router: split_segments strips query strings and fragments like match_route"
    import web_router as R
    expect R.split_segments("/a?x=1") to be ["a"]
    expect R.split_segments("/a/b?x=1#frag") to be ["a", "b"]
end

test "web_router: invalid percent-encoded UTF-8 is rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:value", "f")
    for each malformed in ["%FF", "%C3", "%80", "%C3%28", "%FE", "%F8%80%80%80"]
        set message to ""
        try
            R.match_route(router, "GET", "/f/" + malformed)
        catch error of Runtime failure
            set message to failure.message
        end
        expect text.contains(message, "web_router:") to be yes
        expect text.contains(message, "percent-encoded UTF-8") to be yes
    end
    expect R.match_route(router, "GET", "/f/%F0%9F%92%A9").params.value to be "💩"
end

test "web_router: percent-encoded NUL is rejected in every capture kind"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/p/:value", "p")
    set router to R.add_route(router, "GET", "/o/:value?", "o")
    set router to R.add_route(router, "GET", "/c/*rest", "c")

    to wr_nul_rejected(target)
        try
            R.match_route(router, "GET", target)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
        end
        give back no
    end
    expect wr_nul_rejected("/p/a%00b") to be yes
    expect wr_nul_rejected("/o/%00") to be yes
    expect wr_nul_rejected("/c/a%00b/c%00") to be yes
end

test "web_router: an exact route beats a zero-length catch-all in either order"
    import web_router as R
    set wild_first to R.new_router()
    set wild_first to R.add_route(wild_first, "GET", "/a/*rest", "wild")
    set wild_first to R.add_route(wild_first, "GET", "/a", "static")
    expect R.match_route(wild_first, "GET", "/a").handler to be "static"

    set exact_first to R.new_router()
    set exact_first to R.add_route(exact_first, "GET", "/a", "static")
    set exact_first to R.add_route(exact_first, "GET", "/a/*rest", "wild")
    expect R.match_route(exact_first, "GET", "/a").handler to be "static"
end

test "web_router: the root route beats a zero-length root catch-all in either order"
    import web_router as R
    set wild_first to R.new_router()
    set wild_first to R.add_route(wild_first, "GET", "/*path", "wild")
    set wild_first to R.add_route(wild_first, "GET", "/", "static")
    expect R.match_route(wild_first, "GET", "/").handler to be "static"

    set exact_first to R.new_router()
    set exact_first to R.add_route(exact_first, "GET", "/", "static")
    set exact_first to R.add_route(exact_first, "GET", "/*path", "wild")
    expect R.match_route(exact_first, "GET", "/").handler to be "static"
end

test "web_router: an exact route beats a zero-length optional in either order"
    import web_router as R
    set optional_first to R.new_router()
    set optional_first to R.add_route(optional_first, "GET", "/a/:id?", "optional")
    set optional_first to R.add_route(optional_first, "GET", "/a", "static")
    expect R.match_route(optional_first, "GET", "/a").handler to be "static"

    set exact_first to R.new_router()
    set exact_first to R.add_route(exact_first, "GET", "/a", "static")
    set exact_first to R.add_route(exact_first, "GET", "/a/:id?", "optional")
    expect R.match_route(exact_first, "GET", "/a").handler to be "static"
end

test "web_router: static segments match percent-encoded request targets"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/café", "cafe")
    set router to R.add_route(router, "GET", "/a%20b", "space")
    set router to R.add_route(router, "GET", "/a/b", "split")
    expect R.match_route(router, "GET", "/caf%C3%A9").handler to be "cafe"
    expect R.match_route(router, "GET", "/a%20b").handler to be "space"
    expect R.match_route(router, "GET", "/a%2Fb").matched to be no
    expect R.match_route(router, "GET", "/a/b").handler to be "split"

    set raw_rejected to no
    try
        R.add_route(R.new_router(), "GET", "/a b", "raw")
    catch error of Runtime failure
        set raw_rejected to text.contains(failure.message, "web_router:")
    end
    expect raw_rejected to be yes
end

test "web_router: static pattern segments are percent-decoded for matching"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a%3Fb", "question")
    set router to R.add_route(router, "GET", "/a%23b", "hash")
    set router to R.add_route(router, "GET", "/a%2Fb", "slash")
    set router to R.add_route(router, "GET", "/a/b", "split")
    set router to R.add_route(router, "GET", "/a%20b", "space")

    expect router.routes[0].pattern to be "/a%3Fb"
    expect router.routes[1].pattern to be "/a%23b"
    expect router.routes[2].pattern to be "/a%2Fb"
    expect router.routes[4].pattern to be "/a%20b"

    expect R.match_route(router, "GET", "/a%3Fb").handler to be "question"
    expect R.match_route(router, "GET", "/a%23b").handler to be "hash"
    expect R.match_route(router, "GET", "/a%2Fb").handler to be "slash"
    expect R.match_route(router, "GET", "/a/b").handler to be "split"
    expect R.match_route(router, "GET", "/a/b").route.pattern to be "/a/b"
    expect R.match_route(router, "GET", "/a%20b").handler to be "space"
end

test "web_router: an encoded slash route does not match an unencoded split path"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a%2Fb", "slash")
    expect R.match_route(router, "GET", "/a/b").matched to be no
    expect R.match_route(router, "GET", "/a%2Fb").handler to be "slash"
end

test "web_router: captured parameters are decoded exactly once"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/once/:value", "once")
    set result to R.match_route(router, "GET", "/once/a%2520b")
    expect result.params.value to be "a%20b"
end

test "web_router: released ids may be reused without reviving old handles"
    import web_router as R
    set first to R.new_router()
    set first to R.add_route(first, "GET", "/old", "old")
    R.release_router(first)

    set fresh to R.new_router()
    expect fresh.id to be first.id
    set fresh to R.add_route(fresh, "GET", "/new", "new")

    set stale to R.add_route(first, "GET", "/stale", "stale")
    expect R.route_count(first) to be 1
    expect R.route_count(stale) to be 2
    expect R.route_count(fresh) to be 1
    expect R.match_route(first, "GET", "/new").matched to be no
    expect R.match_route(fresh, "GET", "/old").matched to be no
    expect R.match_route(fresh, "GET", "/stale").matched to be no
    expect R.match_route(stale, "GET", "/stale").matched to be yes
end

test "web_router: release_router detaches a handle from the live registry"
    import web_router as R
    set first to R.new_router()
    set first to R.add_route(first, "GET", "/a", "a")
    set released to R.release_router(first)
    set extended to R.add_route(released, "GET", "/b", "b")
    expect R.route_count(first) to be 1
    expect R.route_count(released) to be 1
    expect R.route_count(extended) to be 2
    expect R.match_route(first, "GET", "/b").matched to be no
    expect R.match_route(extended, "GET", "/b").matched to be yes
end

test "web_router: forget_router is an alias for release_router"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "x")
    set forgotten to R.forget_router(router)
    set forgotten to R.add_route(forgotten, "GET", "/y", "y")
    expect R.route_count(router) to be 1
    expect R.route_count(forgotten) to be 2
    expect R.match_route(router, "GET", "/y").matched to be no
end

test "web_router: release_router rejects malformed routers"
    import web_router as R
    set caught to no
    try
        R.release_router("not-a-router")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.release_router({routes: "not-a-list"})
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: match_route handles empty routers and rejects empty paths"
    import web_router as R
    set router to R.new_router()
    set empty_rejected to no
    try
        R.match_route(router, "GET", "")
    catch error of Runtime failure
        set empty_rejected to text.contains(failure.message, "web_router:")
    end
    expect empty_rejected to be yes
    set root to R.match_route(router, "GET", "/")
    expect root.matched to be no
    expect root.status to be 404
end

test "web_router: repeated slash patterns reject while root pattern matches"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/", "root")
    expect router.routes[0].pattern to be "/"
    expect R.match_route(router, "GET", "/").handler to be "root"
    for each bad_pattern in ["///", "//", "/a//b", "/a/"]
        set pattern_rejected to no
        try
            R.add_route(router, "GET", bad_pattern, "bad")
        catch error of Runtime failure
            set pattern_rejected to text.contains(failure.message, "web_router:")
        end
        expect pattern_rejected to be yes
    end
    for each bad in ["", "///", "//"]
        set bad_rejected to no
        try
            R.match_route(router, "GET", bad)
        catch error of Runtime failure
            set bad_rejected to text.contains(failure.message, "web_router:")
        end
        expect bad_rejected to be yes
    end
end

test "web_router: add_route rejects route records missing method or path"
    import web_router as R
    set router to R.new_router()

    set caught to no
    try
        R.add_route(router, {path: "/x", handler: "h"})
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.add_route(router, {method: "GET", handler: "h"})
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: add_route rejects a method list containing non-text entries"
    import web_router as R
    set router to R.new_router()
    set caught to no
    try
        R.add_route(router, ["GET", 42], "/x", "h")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

test "web_router: clear_routes rejects malformed routers"
    import web_router as R
    set caught to no
    try
        R.clear_routes("not-a-router")
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes

    set caught to no
    try
        R.clear_routes({routes: "not-a-list"})
    catch error of Runtime failure
        set caught to text.contains(failure.message, "web_router:")
    end
    expect caught to be yes
end

