// Bounded stress tests for web_router. These stay well inside the Redblue VM
// step budget while exercising the static index, dynamic fallback, method
// negotiation, registry reuse and repeated matching.

test "web_router stress: one thousand indexed routes and matches"
    import web_router as R
    set router to R.new_router()
    set index to 0
    while index < 1000
        set router to R.add_route(router, "GET", "/route-" + to_text(index) + "/:id", "handler-" + to_text(index))
        set index to index + 1
    end
    expect R.route_count(router) to be 1000

    set check to 0
    while check < 1000
        set result to R.match_route(router, "GET", "/route-" + to_text(check) + "/value-" + to_text(check))
        expect result.matched to be yes
        expect result.handler to be "handler-" + to_text(check)
        expect result.params.id to be "value-" + to_text(check)
        set check to check + 1
    end
end

test "web_router stress: dynamic first-segment fallback stays correct"
    import web_router as R
    set router to R.new_router()
    set index to 0
    while index < 300
        set router to R.add_route(router, "GET", "/:section/item-" + to_text(index), "dynamic-" + to_text(index))
        set index to index + 1
    end

    set check to 0
    while check < 300
        set result to R.match_route(router, "GET", "/group/item-" + to_text(check))
        expect result.matched to be yes
        expect result.handler to be "dynamic-" + to_text(check)
        expect result.params.section to be "group"
        set check to check + 1
    end
    expect R.match_route(router, "GET", "/group/missing").matched to be no
end

test "web_router stress: many methods negotiate one path"
    import web_router as R
    set router to R.new_router()
    set methods to []
    set index to 0
    while index < 120
        set method to "X-METHOD-" + to_text(index)
        set methods to push(methods, method)
        set router to R.add_route(router, method, "/many", method)
        set index to index + 1
    end
    set router to R.add_route(router, "GET", "/many", "GET")

    for each method in methods
        expect R.match_route(router, method, "/many").handler to be method
    end
    set blocked to R.match_route(router, "POST", "/many")
    expect blocked.status to be 405
    expect length(blocked.allowed_methods) to be 122
    expect blocked.allowed_methods[0] to be "GET"
    expect blocked.allowed_methods[1] to be "HEAD"
    expect blocked.allowed_methods[121] to be "X-METHOD-99"
end

test "web_router stress: clear and rebuild keeps the index consistent"
    import web_router as R
    set router to R.new_router()
    set round to 0
    while round < 5
        set index to 0
        while index < 200
            set router to R.add_route(router, "GET", "/r" + to_text(round) + "/item-" + to_text(index), "h" + to_text(round) + "-" + to_text(index))
            set index to index + 1
        end
        expect R.route_count(router) to be 200
        expect R.match_route(router, "GET", "/r" + to_text(round) + "/item-199").matched to be yes
        set router to R.clear_routes(router)
        expect R.route_count(router) to be 0
        expect R.match_route(router, "GET", "/r" + to_text(round) + "/item-199").status to be 404
        set round to round + 1
    end
end

test "web_router stress: router registry reuse does not revive old handles"
    import web_router as R
    set kept to R.new_router()
    set kept to R.add_route(kept, "GET", "/kept", "kept")
    set round to 0
    while round < 200
        set temp to R.new_router()
        set temp to R.add_route(temp, "GET", "/temp-" + to_text(round), "temp")
        R.release_router(temp)
        set fresh to R.new_router()
        set fresh to R.add_route(fresh, "GET", "/fresh-" + to_text(round), "fresh")
        expect R.match_route(temp, "GET", "/fresh-" + to_text(round)).matched to be no
        R.release_router(fresh)
        set round to round + 1
    end
    expect R.match_route(kept, "GET", "/kept").handler to be "kept"
    expect R.route_count(kept) to be 1
end

test "web_router stress: repeated matching does not mutate route state"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/stable/:id", "stable")
    set router to R.add_route(router, "POST", "/stable/:id", "create")
    set before to R.route_count(router)
    set index to 0
    while index < 2000
        set result to R.match_route(router, "GET", "/stable/" + to_text(index))
        expect result.matched to be yes
        expect result.params.id to be to_text(index)
        set index to index + 1
    end
    expect R.route_count(router) to be before
    expect router.routes[0].pattern to be "/stable/:id"
    expect router.routes[1].pattern to be "/stable/:id"
end
