// Boundary stress coverage for data_levenshtein: non-trimmable inputs near
// each documented work cap exercise the real dynamic-program and cache loops
// and complete within the interpreter step budget.

test "levenshtein and normalized compute non-trimmable work at the cell boundary"
    import data_levenshtein to D

    to dls_lev_rep(unit, count)
        set dls_lr to unit
        while length(dls_lr) < count
            set dls_lr to dls_lr + dls_lr
        end
        give back text.slice(dls_lr, 0, count)
    end

    // Alternating shared alphabets with mismatched first and last characters
    // defeat prefix/suffix trimming and the disjoint-alphabet shortcut. Both
    // directions run the full 1000x1000 dynamic program.
    set dls_lev_a to dls_lev_rep("ab", 1000)
    set dls_lev_b to dls_lev_rep("ba", 1000)
    expect length(dls_lev_a) to be 1000
    expect length(dls_lev_b) to be 1000
    expect length(dls_lev_a) * length(dls_lev_b) to be 1000000
    expect D.levenshtein(dls_lev_a, dls_lev_b) to be 2
    expect D.levenshtein_normalized(dls_lev_a, dls_lev_b) to be (2 / 1000)
end

test "levenshtein_within computes a non-trimmable near-full band"
    import data_levenshtein to D

    to dls_within_rep(unit, count)
        set dls_wr to unit
        while length(dls_wr) < count
            set dls_wr to dls_wr + dls_wr
        end
        give back text.slice(dls_wr, 0, count)
    end

    set dls_within_a to dls_within_rep("ab", 1000)
    set dls_within_b to dls_within_rep("ba", 1000)
    expect length(dls_within_a) to be 1000
    expect length(dls_within_b) to be 1000
    // Band cells are 1000 * (499 * 2 + 1) = 999000, just inside the cap.
    expect D.levenshtein_within(dls_within_a, dls_within_b, 499) to be yes
    expect D.levenshtein_within(dls_within_a, dls_within_b, 0) to be no
    expect D.levenshtein_within(dls_within_b, dls_within_a, 0) to be no
end

test "levenshtein_within band guard accepts the longer-first boundary order"
    import data_levenshtein to D

    to dls_order_long_rep(unit, count)
        set dls_olr to unit
        while length(dls_olr) < count
            set dls_olr to dls_olr + dls_olr
        end
        give back text.slice(dls_olr, 0, count)
    end

    set dls_order_long_a to dls_order_long_rep("a", 4096)
    set dls_order_long_b to dls_order_long_rep("a", 244)
    expect length(dls_order_long_a) to be 4096
    expect length(dls_order_long_b) to be 244
    expect D.levenshtein_within(dls_order_long_a, dls_order_long_b, 3852) to be yes
end

test "levenshtein_within band guard accepts the shorter-first boundary order"
    import data_levenshtein to D

    to dls_order_short_rep(unit, count)
        set dls_osr to unit
        while length(dls_osr) < count
            set dls_osr to dls_osr + dls_osr
        end
        give back text.slice(dls_osr, 0, count)
    end

    set dls_order_short_a to dls_order_short_rep("a", 4096)
    set dls_order_short_b to dls_order_short_rep("a", 244)
    expect length(dls_order_short_a) to be 4096
    expect length(dls_order_short_b) to be 244
    expect D.levenshtein_within(dls_order_short_b, dls_order_short_a, 3852) to be yes
end

test "damerau_levenshtein computes non-trimmable work near the matrix and cell caps"
    import data_levenshtein to D

    to dls_dam_rep(unit, count)
        set dls_dr to unit
        while length(dls_dr) < count
            set dls_dr to dls_dr + dls_dr
        end
        give back text.slice(dls_dr, 0, count)
    end

    // 314x314 keeps the comparison product at 98596 and the retained matrix
    // at 316*316 = 99856, just inside both 100000-cell caps, while the shared
    // alphabet and mismatched boundaries force the full Damerau matrix loop.
    set dls_dam_a to dls_dam_rep("ab", 314)
    set dls_dam_b to dls_dam_rep("ba", 314)
    expect length(dls_dam_a) to be 314
    expect length(dls_dam_b) to be 314
    expect length(dls_dam_a) * length(dls_dam_b) to be 98596
    expect (length(dls_dam_a) + 2) * (length(dls_dam_b) + 2) to be 99856
    expect D.damerau_levenshtein(dls_dam_a, dls_dam_b) to be 2
end

test "damerau_levenshtein handles many distinct characters near the cache boundary"
    import data_levenshtein to D

    to dls_distinct_text(start, count)
        set dls_dt_bytes to []
        set dls_dt_i to 0
        while dls_dt_i < count
            set dls_dt_value to start + dls_dt_i
            append("dls_dt_bytes", 192 + math.floor(dls_dt_value / 64))
            append("dls_dt_bytes", 128 + dls_dt_value % 64)
            set dls_dt_i to dls_dt_i + 1
        end
        give back bytes.text(dls_dt_bytes)
    end

    // 222 disjoint codepoints per side give union 444 and 444 * (222 + 2)
    // = 99456 cached cells, just inside the 100000-cell cap.
    set dls_distinct_a to dls_distinct_text(256, 222)
    set dls_distinct_b to dls_distinct_text(1056, 222)
    expect length(dls_distinct_a) to be 222
    expect length(dls_distinct_b) to be 222
    expect (length(dls_distinct_a) + length(dls_distinct_b)) * (length(dls_distinct_b) + 2) to be 99456
    expect D.damerau_levenshtein(dls_distinct_a, dls_distinct_b) to be 222

    // 223 disjoint codepoints per side give union 446 and 446 * (223 + 2)
    // = 100350 cached cells, just over the cap, so the union guard must fail.
    set dls_distinct_over_a to dls_distinct_text(256, 223)
    set dls_distinct_over_b to dls_distinct_text(1056, 223)
    expect length(dls_distinct_over_a) to be 223
    expect length(dls_distinct_over_b) to be 223
    expect (length(dls_distinct_over_a) + length(dls_distinct_over_b)) * (length(dls_distinct_over_b) + 2) to be 100350
    set dls_distinct_caught to no
    set dls_distinct_message to ""
    try
        D.damerau_levenshtein(dls_distinct_over_a, dls_distinct_over_b)
    catch error of Runtime
        set dls_distinct_caught to yes
        set dls_distinct_message to to_text(error.message)
    end
    expect dls_distinct_caught to be yes
    expect text.contains(dls_distinct_message, "data_levenshtein:") to be yes
    expect text.contains(dls_distinct_message, "cached comparison cells") to be yes
end

test "damerau_levenshtein computes non-trimmable cache-heavy work near the cache cap"
    import data_levenshtein to D

    to dls_cache_distinct(start, count)
        set dls_cd_bytes to []
        set dls_cd_i to 0
        while dls_cd_i < count
            set dls_cd_value to start + dls_cd_i
            append("dls_cd_bytes", 192 + math.floor(dls_cd_value / 64))
            append("dls_cd_bytes", 128 + dls_cd_value % 64)
            set dls_cd_i to dls_cd_i + 1
        end
        give back bytes.text(dls_cd_bytes)
    end

    // A has 223 unique codepoints. B shares two internal codepoints with A
    // and has 221 new ones, so the union is 444 and the cache estimate is
    // 444 * (223 + 2) = 99900, just inside the cap. Different first and last
    // codepoints prevent trimming and the two shared codepoints prevent the
    // disjoint-alphabet shortcut, so the full cache and matrix loops run.
    set dls_cache_a to dls_cache_distinct(256, 223)
    set dls_cache_b_bytes to []
    set dls_cache_first to 900
    append("dls_cache_b_bytes", 192 + math.floor(dls_cache_first / 64))
    append("dls_cache_b_bytes", 128 + dls_cache_first % 64)
    set dls_cache_shared to [257, 258]
    set dls_cache_shared_i to 0
    while dls_cache_shared_i < length(dls_cache_shared)
        set dls_cache_shared_value to dls_cache_shared[dls_cache_shared_i]
        append("dls_cache_b_bytes", 192 + math.floor(dls_cache_shared_value / 64))
        append("dls_cache_b_bytes", 128 + dls_cache_shared_value % 64)
        set dls_cache_shared_i to dls_cache_shared_i + 1
    end
    set dls_cache_new_i to 0
    while dls_cache_new_i < 220
        set dls_cache_new_value to 1000 + dls_cache_new_i
        append("dls_cache_b_bytes", 192 + math.floor(dls_cache_new_value / 64))
        append("dls_cache_b_bytes", 128 + dls_cache_new_value % 64)
        set dls_cache_new_i to dls_cache_new_i + 1
    end
    set dls_cache_b to bytes.text(dls_cache_b_bytes)
    expect length(dls_cache_a) to be 223
    expect length(dls_cache_b) to be 223
    expect 444 * (length(dls_cache_b) + 2) to be 99900
    expect D.damerau_levenshtein(dls_cache_a, dls_cache_b) to be 221
end
