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

test "web_router stress: snapshot registry survives thousands of create and release cycles"
    import web_router as R
    set round to 0
    while round < 4125
        set temp to R.new_router()
        R.release_router(temp)
        set round to round + 1
    end
    set fresh to R.new_router()
    set fresh to R.add_route(fresh, "GET", "/fresh", "fresh")
    expect R.match_route(fresh, "GET", "/fresh").handler to be "fresh"
    expect R.route_count(fresh) to be 1
    R.release_router(fresh)
end

test "web_router stress: repeated released-handle mutation stays bounded"
    import web_router as R
    set base to R.new_router()
    set base to R.add_route(base, "GET", "/base/:id", "base")
    set released to R.release_router(base)
    set round to 0
    set latest to released
    while round < 600
        set latest to R.add_route(released, "GET", "/extra-" + to_text(round), "extra")
        expect latest.route_count to be 2
        set round to round + 1
    end
    expect R.match_route(latest, "GET", "/extra-599").handler to be "extra"
    expect R.match_route(latest, "GET", "/base/1").handler to be "base"
    expect R.route_count(released) to be 1
    set cleared to R.clear_routes(released)
    expect cleared.route_count to be 0
    expect R.match_route(cleared, "GET", "/base/1").status to be 404
    set fresh to R.new_router()
    expect R.match_route(fresh, "GET", "/nothing").status to be 404
end

test "web_router stress: deep mutable handlers and names stay isolated per handle"
    import web_router as R
    set handler to {kind: "orig", nested: {value: 1}, items: [1, 2]}
    set route_name to {tag: "meta", parts: ["a"]}
    set router to R.new_router()
    set router to R.add_route(router, {method: "GET", path: "/iso/:id", handler: handler, name: route_name})
    set handler.kind to "caller-mutated"
    set route_name.tag to "caller-mutated"

    expect router.routes[0].handler.kind to be "orig"
    expect router.routes[0].name.tag to be "meta"
    expect R.match_route(router, "GET", "/iso/1").handler.kind to be "orig"

    set exposed to router.routes[0]
    set exposed_handler to exposed.handler
    set exposed_handler.kind to "exposed-mutated"
    set exposed_nested to exposed_handler.nested
    set exposed_nested.value to 99
    set exposed_handler.nested to exposed_nested
    set exposed.handler to exposed_handler
    set exposed_name to exposed.name
    set exposed_name.tag to "exposed-mutated"
    set exposed.name to exposed_name
    expect router.routes[0].handler.kind to be "orig"
    expect router.routes[0].handler.nested.value to be 1
    expect router.routes[0].name.tag to be "meta"

    set result to R.match_route(router, "GET", "/iso/1")
    set result_handler to result.handler
    set result_handler.kind to "result-mutated"
    set result_nested to result_handler.nested
    set result_nested.value to 77
    set result_handler.nested to result_nested
    set result_handler.items to [99, 2]
    set result.handler to result_handler
    expect R.match_route(router, "GET", "/iso/1").handler.kind to be "orig"
    expect R.match_route(router, "GET", "/iso/1").handler.nested.value to be 1
    expect R.match_route(router, "GET", "/iso/1").handler.items[0] to be 1

    set released to R.release_router(router)
    set released_route to released.routes[0]
    set released_handler to released_route.handler
    set released_handler.kind to "released-mutated"
    set released_nested to released_handler.nested
    set released_nested.value to 55
    set released_handler.nested to released_nested
    set released_route.handler to released_handler
    expect R.match_route(released, "GET", "/iso/1").handler.kind to be "orig"
    expect R.match_route(released, "GET", "/iso/1").handler.nested.value to be 1

    set tampered to released
    set tampered_route to tampered.routes[0]
    set tampered_handler to tampered_route.handler
    set tampered_handler.kind to "tampered"
    set tampered_route.handler to tampered_handler
    set tampered.routes to [tampered_route]
    set tamper_message to ""
    try
        R.match_route(tampered, "GET", "/iso/1")
    catch error of Runtime failure
        set tamper_message to failure.message
    end
    expect text.contains(tamper_message, "routes were modified") to be yes
    expect R.match_route(released, "GET", "/iso/1").handler.kind to be "orig"
end

test "web_router stress: near-limit non-ASCII traversal scan stays bounded"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/:value", "capture")
    set chunk to bytes.text([226, 128, 160])
    set chunks to []
    set index to 0
    while index < 8000
        set chunks to push(chunks, chunk)
        set index to index + 1
    end
    set evil to text.join(chunks, "")
    set result to R.match_route(router, "GET", "/" + evil)
    expect result.matched to be yes
    expect result.handler to be "capture"
    expect length(result.params.value) to be length(evil)

    set mixed_chunks to []
    set index to 0
    while index < 4000
        set mixed_chunks to push(mixed_chunks, "%25")
        set index to index + 1
    end
    set mixed to text.join(mixed_chunks, "")
    expect R.match_route(router, "GET", "/" + mixed).matched to be yes
end

test "web_router stress: salted route index handles adversarial key sets"
    import web_router as R
    set router to R.new_router()
    // Every key below collides in the legacy unkeyed djb2 index.
    set keys to [
        "col0-8-1qr", "col1-33-llg", "col2-8-sou", "col3-11-wqe",
        "col4-15-Aqs", "col5-6-aV_", "col6-17-A2s", "col7-1-b_k",
        "col8-23--0o", "col9-12-1dn", "col10-18-0El", "col11-20-QdZ",
        "col12-42-xdo", "col13-22-OgZ", "col14-1-0qh", "col15-24-MjZ",
        "col16-1-rok", "col17-4-_Lj", "col18-7-Jki", "col19-28-IpZ",
        "col20-9-bac", "col21-1-wlp", "col22-4-cjo", "col23-7-Ohn",
        "col24-33-07Z", "col25-2-Pqz", "col26-16-zrp", "col27-24-2mz",
        "col28-13-8a7", "col29-8-jlZ", "col30-28-lmu", "col31-17-ra2",
        "col32-10-emo", "col33-0-Bvi", "col34-3-02h", "col35-49-O_Q",
        "col36-3-prk", "col37-27-Zcp", "col38-9-Hni", "col39-1-_7v",
        "col40-26-Snt", "col41-3-uop", "col42-6-amo", "col43-9-Mkn",
        "col44-1-bwZ", "col45-4-Ntz", "col46-12-Htn", "col47-25-Ado",
        "col48-14-Fwn", "col49-31--bk", "col50-33-i_f", "col51-13-AAQ",
        "col52-11-tdd", "col53-2-AXi", "col54-5--Vh", "col55-26-jxe",
        "col56-5-nuk", "col57-8-Zsj", "col58-0-p_5", "col59-10-bZ_",
        "col60-18-3uv", "col61-5-srp", "col62-8-a0-", "col63-18-fZh",
        "col64-3-aYZ", "col65-6-Lwz", "col66-9-8uy", "col67-1-NaD",
        "col68-15-Unc", "col69-28-N_C", "col70-25-Ifh", "col71-14-Nyg",
        "col72-27-Gih", "col73-44--ue", "col74-29-Elh", "col75-18-K_F",
        "col76-2--At", "col77-29-wrZ", "col78-2-naV", "col79-5-Z_U",
        "col80-19-Blk", "col81-2-1a7", "col82-71-lcl", "col83-23-blz",
        "col84-12-h_X", "col85-8-Jzz", "col86-0-aDf", "col87-3-Lce",
        "col88-6-8ad", "col89-33-Jpv", "col90-30-Exz", "col91-0-ebk",
        "col92-3-QaI", "col93-21-Imy", "col94-10-Oa6", "col95-23-Gpy"
    ]
    for each key in keys
        set router to R.add_route(router, "GET", "/index/" + key, key)
    end
    for each key in keys
        set result to R.match_route(router, "GET", "/index/" + key)
        expect result.matched to be yes
        expect result.handler to be key
    end
    expect R.match_route(router, "GET", "/index/missing").status to be 404
end
