// Hardening coverage for the documented safety guards: over-limit inputs are
// rejected by catchable package errors instead of reaching the VM step budget,
// and every rejection is paired with a just-inside success. Each rejection
// asserts the package error contract, so an unrelated failure cannot pass as a
// working guard.

test "empty-side inputs above the length cap are rejected catchably"
    import data_levenshtein to D

    to dlh_rep(unit, count)
        set dlh_r to unit
        while length(dlh_r) < count
            set dlh_r to dlh_r + dlh_r
        end
        give back text.slice(dlh_r, 0, count)
    end

    to dlh_expect_runtime_error(action, needle)
        set dlh_guard_caught to no
        set dlh_guard_message to ""
        try
            action()
        catch error of Runtime
            set dlh_guard_caught to yes
            set dlh_guard_message to to_text(error.message)
        end
        expect dlh_guard_caught to be yes
        expect text.contains(dlh_guard_message, "data_levenshtein:") to be yes
        expect text.contains(dlh_guard_message, needle) to be yes
    end

    set dlh_long to dlh_rep("a", 4097)
    set dlh_edge to dlh_rep("a", 4096)
    expect length(dlh_long) to be 4097
    expect length(dlh_edge) to be 4096

    dlh_expect_runtime_error(to ()
        D.levenshtein(dlh_long, "")
    end, "input must be at most 4096 codepoints")
    dlh_expect_runtime_error(to ()
        D.damerau_levenshtein("", dlh_long)
    end, "input must be at most 4096 codepoints")
    dlh_expect_runtime_error(to ()
        D.levenshtein_normalized(dlh_long, "")
    end, "input must be at most 4096 codepoints")

    expect D.levenshtein(dlh_edge, "") to be 4096
    expect D.damerau_levenshtein("", dlh_edge) to be 4096
    expect D.levenshtein_normalized(dlh_edge, "") to be 1
end

test "identical inputs above the length cap are rejected by the absolute hard cap"
    import data_levenshtein to D

    to dlh_ident_rep(unit, count)
        set dlh_ir to unit
        while length(dlh_ir) < count
            set dlh_ir to dlh_ir + dlh_ir
        end
        give back text.slice(dlh_ir, 0, count)
    end

    to dlh_ident_expect_error(action)
        set dlh_ident_caught to no
        set dlh_ident_message to ""
        try
            action()
        catch error of Runtime
            set dlh_ident_caught to yes
            set dlh_ident_message to to_text(error.message)
        end
        expect dlh_ident_caught to be yes
        expect text.contains(dlh_ident_message, "at most 4096 codepoints") to be yes
    end

    set dlh_ident to dlh_ident_rep("a", 5000)
    expect length(dlh_ident) to be 5000
    dlh_ident_expect_error(to ()
        D.levenshtein(dlh_ident, dlh_ident)
    end)
    dlh_ident_expect_error(to ()
        D.damerau_levenshtein(dlh_ident, dlh_ident)
    end)
    dlh_ident_expect_error(to ()
        D.levenshtein_normalized(dlh_ident, dlh_ident)
    end)
    dlh_ident_expect_error(to ()
        D.hamming(dlh_ident, dlh_ident)
    end)
    dlh_ident_expect_error(to ()
        D.levenshtein_within(dlh_ident, dlh_ident, 0)
    end)
    dlh_ident_expect_error(to ()
        D.levenshtein_within(dlh_ident, dlh_ident, -1)
    end)

    set dlh_ident_edge to dlh_ident_rep("a", 4096)
    expect D.hamming(dlh_ident_edge, dlh_ident_edge) to be 0
    expect D.levenshtein_within(dlh_ident_edge, dlh_ident_edge, 0) to be yes
    // Identical inputs inside the absolute length cap take the identity fast
    // path before comparison-cell, retained-matrix, or cache work guards.
    expect D.levenshtein(dlh_ident_edge, dlh_ident_edge) to be 0
    expect D.damerau_levenshtein(dlh_ident_edge, dlh_ident_edge) to be 0
    expect D.levenshtein_normalized(dlh_ident_edge, dlh_ident_edge) to be 0
    set dlh_ident_999 to dlh_ident_rep("a", 999)
    expect length(dlh_ident_999) to be 999
    expect D.damerau_levenshtein(dlh_ident_999, dlh_ident_999) to be 0
    expect D.levenshtein(dlh_ident_999, dlh_ident_999) to be 0
    expect D.levenshtein_normalized(dlh_ident_999, dlh_ident_999) to be 0

    set dlh_ident_mid to dlh_ident_rep("a", 800)
    expect D.levenshtein(dlh_ident_mid, dlh_ident_mid) to be 0
    expect D.damerau_levenshtein(dlh_ident_mid, dlh_ident_mid) to be 0
    expect D.levenshtein_normalized(dlh_ident_mid, dlh_ident_mid) to be 0
    expect D.hamming(dlh_ident_mid, dlh_ident_mid) to be 0
    expect D.levenshtein_within(dlh_ident_mid, dlh_ident_mid, 0) to be yes
end

test "hamming rejects over-limit equal-length inputs and works at the cap"
    import data_levenshtein to D

    to dlh_ham_rep(unit, count)
        set dlh_hr to unit
        while length(dlh_hr) < count
            set dlh_hr to dlh_hr + dlh_hr
        end
        give back text.slice(dlh_hr, 0, count)
    end

    to dlh_ham_expect_error(action, needle)
        set dlh_ham_caught to no
        set dlh_ham_message to ""
        try
            action()
        catch error of Runtime
            set dlh_ham_caught to yes
            set dlh_ham_message to to_text(error.message)
        end
        expect dlh_ham_caught to be yes
        expect text.contains(dlh_ham_message, "data_levenshtein:") to be yes
        expect text.contains(dlh_ham_message, needle) to be yes
    end

    set dlh_ham_edge to dlh_ham_rep("a", 4096)
    set dlh_ham_edge_b to text.slice(dlh_ham_edge, 0, 4095) + "b"
    expect D.hamming(dlh_ham_edge, dlh_ham_edge_b) to be 1

    set dlh_ham_long to dlh_ham_rep("a", 4097)
    set dlh_ham_long_b to text.slice(dlh_ham_long, 0, 4096) + "b"
    dlh_ham_expect_error(to ()
        D.hamming(dlh_ham_long, dlh_ham_long_b)
    end, "hamming input must be at most 4096 codepoints")
end

test "levenshtein and damerau reject pairs above the comparison-cell cap"
    import data_levenshtein to D

    to dlh_cell_rep(unit, count)
        set dlh_cr to unit
        while length(dlh_cr) < count
            set dlh_cr to dlh_cr + dlh_cr
        end
        give back text.slice(dlh_cr, 0, count)
    end

    to dlh_cell_expect_error(action, needle)
        set dlh_cell_caught to no
        set dlh_cell_message to ""
        try
            action()
        catch error of Runtime
            set dlh_cell_caught to yes
            set dlh_cell_message to to_text(error.message)
        end
        expect dlh_cell_caught to be yes
        expect text.contains(dlh_cell_message, "data_levenshtein:") to be yes
        expect text.contains(dlh_cell_message, needle) to be yes
    end

    set dlh_cell_a to dlh_cell_rep("a", 1001)
    set dlh_cell_b to dlh_cell_rep("a", 1000)
    expect length(dlh_cell_a) * length(dlh_cell_b) to be 1001000
    dlh_cell_expect_error(to ()
        D.levenshtein(dlh_cell_a, dlh_cell_b)
    end, "requires more than 1000000 comparison cells")
    dlh_cell_expect_error(to ()
        D.damerau_levenshtein(dlh_cell_a, dlh_cell_b)
    end, "requires more than 100000 comparison cells")
    dlh_cell_expect_error(to ()
        D.levenshtein_normalized(dlh_cell_a, dlh_cell_b)
    end, "requires more than 1000000 comparison cells")

    // 1000 * 999 comparison cells stay just inside the Levenshtein cap.
    // (The shared prefix trims to a one-cell edit; the stress suite covers
    // non-trimmable full-matrix work near the cap.)
    set dlh_cell_edge_a to dlh_cell_rep("a", 1000)
    set dlh_cell_edge_b to text.slice(dlh_cell_edge_a, 0, 998) + "b"
    expect length(dlh_cell_edge_a) * length(dlh_cell_edge_b) to be 999000
    expect D.levenshtein(dlh_cell_edge_a, dlh_cell_edge_b) to be 2
    expect D.levenshtein_normalized(dlh_cell_edge_a, dlh_cell_edge_b) to be (2 / 1000)
end

test "damerau rejects over-cap retained matrices and union caches catchably"
    import data_levenshtein to D

    to dlh_matrix_rep(unit, count)
        set dlh_mr to unit
        while length(dlh_mr) < count
            set dlh_mr to dlh_mr + dlh_mr
        end
        give back text.slice(dlh_mr, 0, count)
    end

    to dlh_matrix_unique(start, count)
        set dlh_mu_bytes to []
        set dlh_mu_index to 0
        while dlh_mu_index < count
            set dlh_mu_value to start + dlh_mu_index
            append("dlh_mu_bytes", 192 + math.floor(dlh_mu_value / 64))
            append("dlh_mu_bytes", 128 + dlh_mu_value % 64)
            set dlh_mu_index to dlh_mu_index + 1
        end
        give back bytes.text(dlh_mu_bytes)
    end

    to dlh_matrix_expect_error(action, needle)
        set dlh_matrix_caught to no
        set dlh_matrix_message to ""
        try
            action()
        catch error of Runtime
            set dlh_matrix_caught to yes
            set dlh_matrix_message to to_text(error.message)
        end
        expect dlh_matrix_caught to be yes
        expect text.contains(dlh_matrix_message, "data_levenshtein:") to be yes
        expect text.contains(dlh_matrix_message, needle) to be yes
    end

    // 315x315 passes the comparison-cell guard (99225 <= 100000) but retains
    // 317 * 317 = 100489 matrix cells, above the 100000-cell cap.
    set dlh_matrix_a to dlh_matrix_rep("a", 315)
    set dlh_matrix_b to text.slice(dlh_matrix_rep("a", 316), 0, 314) + "b"
    expect length(dlh_matrix_a) to be 315
    expect length(dlh_matrix_b) to be 315
    expect length(dlh_matrix_a) * length(dlh_matrix_b) to be 99225
    dlh_matrix_expect_error(to ()
        D.damerau_levenshtein(dlh_matrix_a, dlh_matrix_b)
    end, "needs more than 100000 retained matrix cells")
    dlh_matrix_expect_error(to ()
        D.damerau_levenshtein(dlh_matrix_b, dlh_matrix_a)
    end, "needs more than 100000 retained matrix cells")

    // 4096x23 also passes the comparison-cell guard (94208 <= 100000) but
    // retains 25 * 4098 = 102450 matrix cells.
    set dlh_matrix_long to dlh_matrix_rep("a", 4096)
    set dlh_matrix_short to dlh_matrix_rep("b", 23)
    expect length(dlh_matrix_long) * length(dlh_matrix_short) to be 94208
    dlh_matrix_expect_error(to ()
        D.damerau_levenshtein(dlh_matrix_long, dlh_matrix_short)
    end, "needs more than 100000 retained matrix cells")
    dlh_matrix_expect_error(to ()
        D.damerau_levenshtein(dlh_matrix_short, dlh_matrix_long)
    end, "needs more than 100000 retained matrix cells")

    // 314x314 retains 316 * 316 = 99856 cells, so it succeeds. The shared
    // prefix trims to one cell; the stress suite covers non-trimmable work.
    set dlh_matrix_edge_a to dlh_matrix_rep("a", 314)
    set dlh_matrix_edge_b to text.slice(dlh_matrix_rep("a", 315), 0, 313) + "b"
    expect (length(dlh_matrix_edge_a) + 2) * (length(dlh_matrix_edge_b) + 2) to be 99856
    expect D.damerau_levenshtein(dlh_matrix_edge_a, dlh_matrix_edge_b) to be 1
end

test "damerau rejects over-cap union caches with just-inside success"
    import data_levenshtein to D

    to dlh_cache_unique(start, count)
        set dlh_cu_bytes to []
        set dlh_cu_index to 0
        while dlh_cu_index < count
            set dlh_cu_value to start + dlh_cu_index
            append("dlh_cu_bytes", 192 + math.floor(dlh_cu_value / 64))
            append("dlh_cu_bytes", 128 + dlh_cu_value % 64)
            set dlh_cu_index to dlh_cu_index + 1
        end
        give back bytes.text(dlh_cu_bytes)
    end

    to dlh_cache_expect_error(action, needle)
        set dlh_cache_caught to no
        set dlh_cache_message to ""
        try
            action()
        catch error of Runtime
            set dlh_cache_caught to yes
            set dlh_cache_message to to_text(error.message)
        end
        expect dlh_cache_caught to be yes
        expect text.contains(dlh_cache_message, "data_levenshtein:") to be yes
        expect text.contains(dlh_cache_message, needle) to be yes
    end

    // A large union alphabet is rejected by the rolling-cache guard even when
    // the retained matrix stays under its own cap.
    set dlh_cache_a to dlh_cache_unique(256, 223)
    set dlh_cache_b to dlh_cache_unique(1255, 223)
    expect length(dlh_cache_a) to be 223
    expect length(dlh_cache_b) to be 223
    expect (length(dlh_cache_a) + length(dlh_cache_b)) * (length(dlh_cache_b) + 2) to be 100350
    dlh_cache_expect_error(to ()
        D.damerau_levenshtein(dlh_cache_a, dlh_cache_b)
    end, "needs more than 100000 cached comparison cells")

    // 222 disjoint code points per side stay just inside the cache cap.
    set dlh_cache_edge_a to dlh_cache_unique(256, 222)
    set dlh_cache_edge_b to dlh_cache_unique(1255, 222)
    expect (length(dlh_cache_edge_a) + length(dlh_cache_edge_b)) * (length(dlh_cache_edge_b) + 2) to be 99456
    expect D.damerau_levenshtein(dlh_cache_edge_a, dlh_cache_edge_b) to be 222
end

test "levenshtein_within rejects over-length and over-wide bands catchably"
    import data_levenshtein to D

    to dlh_within_rep(unit, count)
        set dlh_wr to unit
        while length(dlh_wr) < count
            set dlh_wr to dlh_wr + dlh_wr
        end
        give back text.slice(dlh_wr, 0, count)
    end

    to dlh_within_expect_error(action, needle)
        set dlh_within_caught to no
        set dlh_within_message to ""
        try
            action()
        catch error of Runtime
            set dlh_within_caught to yes
            set dlh_within_message to to_text(error.message)
        end
        expect dlh_within_caught to be yes
        expect text.contains(dlh_within_message, "data_levenshtein:") to be yes
        expect text.contains(dlh_within_message, needle) to be yes
    end

    set dlh_within_long to dlh_within_rep("a", 4097)
    set dlh_within_long_b to text.slice(dlh_within_long, 0, 4096) + "b"
    dlh_within_expect_error(to ()
        D.levenshtein_within(dlh_within_long, dlh_within_long_b, 1)
    end, "input must be at most 4096 codepoints")

    set dlh_within_edge to dlh_within_rep("a", 4096)
    set dlh_within_edge_b to text.slice(dlh_within_edge, 0, 4095) + "b"
    expect D.levenshtein_within(dlh_within_edge, dlh_within_edge_b, 1) to be yes

    set dlh_within_a to dlh_within_rep("a", 1400)
    set dlh_within_b to text.slice(dlh_within_a, 0, 1399) + "b"
    dlh_within_expect_error(to ()
        D.levenshtein_within(dlh_within_a, dlh_within_b, 1300)
    end, "requires more than 1000000 comparison cells")

    set dlh_within_band_edge_a to dlh_within_rep("a", 800)
    set dlh_within_band_edge_b to text.slice(dlh_within_band_edge_a, 0, 799) + "b"
    expect D.levenshtein_within(dlh_within_band_edge_a, dlh_within_band_edge_b, 400) to be yes

    // Over-cap non-identical inputs must fail even when the limit hits the
    // length-difference shortcut, the limit >= longer shortcut, or is negative.
    set dlh_within_cap_a to dlh_within_rep("a", 5000)
    set dlh_within_cap_b to dlh_within_rep("a", 5001)
    dlh_within_expect_error(to ()
        D.levenshtein_within(dlh_within_cap_a, dlh_within_cap_b, 0)
    end, "input must be at most 4096 codepoints")
    dlh_within_expect_error(to ()
        D.levenshtein_within(dlh_within_cap_a, dlh_within_cap_b, 6000)
    end, "input must be at most 4096 codepoints")
    dlh_within_expect_error(to ()
        D.levenshtein_within(dlh_within_cap_a, dlh_within_cap_b, -1)
    end, "input must be at most 4096 codepoints")

    // Identical over-cap inputs are rejected by the absolute length cap.
    dlh_within_expect_error(to ()
        D.levenshtein_within(dlh_within_cap_a, dlh_within_cap_a, 0)
    end, "input must be at most 4096 codepoints")
    dlh_within_expect_error(to ()
        D.levenshtein_within(dlh_within_cap_a, dlh_within_cap_a, -1)
    end, "input must be at most 4096 codepoints")
end
