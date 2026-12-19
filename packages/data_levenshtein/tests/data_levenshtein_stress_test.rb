// Boundary stress coverage for data_levenshtein: inputs exactly at the
// documented work caps complete within the interpreter step budget.

test "levenshtein computes at the comparison-cell boundary"
    import data_levenshtein to D

    to dls_lev_rep(unit, count)
        set dls_lr to unit
        while length(dls_lr) < count
            set dls_lr to dls_lr + dls_lr
        end
        give back text.slice(dls_lr, 0, count)
    end

    set dls_lev_a to dls_lev_rep("a", 1000)
    set dls_lev_b to text.slice(dls_lev_a, 0, 999) + "b"
    expect length(dls_lev_a) * length(dls_lev_b) to be 1000000
    expect D.levenshtein(dls_lev_a, dls_lev_b) to be 1
end

test "levenshtein_within computes just inside the band-cell boundary"
    import data_levenshtein to D

    to dls_within_rep(unit, count)
        set dls_wr to unit
        while length(dls_wr) < count
            set dls_wr to dls_wr + dls_wr
        end
        give back text.slice(dls_wr, 0, count)
    end

    set dls_within_a to dls_within_rep("a", 1000)
    set dls_within_b to text.slice(dls_within_a, 0, 999) + "b"
    expect length(dls_within_a) to be 1000
    expect D.levenshtein_within(dls_within_a, dls_within_b, 499) to be yes
    expect D.levenshtein_within(dls_within_a, dls_within_b, 0) to be no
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

    // 706 disjoint codepoints per side give union 1412 and 1412 * (706 + 2)
    // = 999696 cached cells, just inside the 1000000-cell cap.
    set dls_distinct_a to dls_distinct_text(256, 706)
    set dls_distinct_b to dls_distinct_text(1056, 706)
    expect length(dls_distinct_a) to be 706
    expect length(dls_distinct_b) to be 706
    expect (length(dls_distinct_a) + length(dls_distinct_b)) * (length(dls_distinct_b) + 2) to be 999696
    expect D.damerau_levenshtein(dls_distinct_a, dls_distinct_b) to be 706

    // 707 disjoint codepoints per side give union 1414 and 1414 * (707 + 2)
    // = 1002526 cached cells, just over the cap, so the union guard must fail.
    set dls_distinct_over_a to dls_distinct_text(256, 707)
    set dls_distinct_over_b to dls_distinct_text(1056, 707)
    expect length(dls_distinct_over_a) to be 707
    expect length(dls_distinct_over_b) to be 707
    expect (length(dls_distinct_over_a) + length(dls_distinct_over_b)) * (length(dls_distinct_over_b) + 2) to be 1002526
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
