// Hardening coverage for the documented safety guards: over-limit inputs are
// rejected by catchable package errors instead of reaching the VM step budget,
// and the empty-side shortcuts cannot bypass the 4096-code-point cap.

test "empty-side inputs above the length cap are rejected catchably"
    import data_levenshtein to D

    to dlh_rep(unit, count)
        set dlh_r to unit
        while length(dlh_r) < count
            set dlh_r to dlh_r + dlh_r
        end
        give back text.slice(dlh_r, 0, count)
    end

    set dlh_long to dlh_rep("a", 4097)
    set dlh_edge to dlh_rep("a", 4096)
    expect length(dlh_long) to be 4097
    expect length(dlh_edge) to be 4096

    set dlh_lev_caught to no
    set dlh_dam_caught to no
    set dlh_nrm_caught to no
    try
        D.levenshtein(dlh_long, "")
    catch problem
        set dlh_lev_caught to yes
    end
    try
        D.damerau_levenshtein("", dlh_long)
    catch problem
        set dlh_dam_caught to yes
    end
    try
        D.levenshtein_normalized(dlh_long, "")
    catch problem
        set dlh_nrm_caught to yes
    end
    expect dlh_lev_caught to be yes
    expect dlh_dam_caught to be yes
    expect dlh_nrm_caught to be yes

    expect D.levenshtein(dlh_edge, "") to be 4096
    expect D.damerau_levenshtein("", dlh_edge) to be 4096
    expect D.levenshtein_normalized(dlh_edge, "") to be 1
end

test "identical inputs above the length cap keep the documented exemption"
    import data_levenshtein to D

    to dlh_ident_rep(unit, count)
        set dlh_ir to unit
        while length(dlh_ir) < count
            set dlh_ir to dlh_ir + dlh_ir
        end
        give back text.slice(dlh_ir, 0, count)
    end

    set dlh_ident to dlh_ident_rep("a", 5000)
    expect length(dlh_ident) to be 5000
    expect D.levenshtein(dlh_ident, dlh_ident) to be 0
    expect D.damerau_levenshtein(dlh_ident, dlh_ident) to be 0
    expect D.levenshtein_normalized(dlh_ident, dlh_ident) to be 0
    expect D.hamming(dlh_ident, dlh_ident) to be 0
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

    set dlh_ham_edge to dlh_ham_rep("a", 4096)
    set dlh_ham_edge_b to text.slice(dlh_ham_edge, 0, 4095) + "b"
    expect D.hamming(dlh_ham_edge, dlh_ham_edge_b) to be 1

    set dlh_ham_long to dlh_ham_rep("a", 4097)
    set dlh_ham_long_b to text.slice(dlh_ham_long, 0, 4096) + "b"
    set dlh_ham_caught to no
    try
        D.hamming(dlh_ham_long, dlh_ham_long_b)
    catch problem
        set dlh_ham_caught to yes
    end
    expect dlh_ham_caught to be yes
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

    set dlh_cell_a to dlh_cell_rep("a", 1001)
    set dlh_cell_b to dlh_cell_rep("a", 1000)
    expect length(dlh_cell_a) * length(dlh_cell_b) to be 1001000
    set dlh_cell_lev_caught to no
    set dlh_cell_dam_caught to no
    set dlh_cell_nrm_caught to no
    try
        D.levenshtein(dlh_cell_a, dlh_cell_b)
    catch problem
        set dlh_cell_lev_caught to yes
    end
    try
        D.damerau_levenshtein(dlh_cell_a, dlh_cell_b)
    catch problem
        set dlh_cell_dam_caught to yes
    end
    try
        D.levenshtein_normalized(dlh_cell_a, dlh_cell_b)
    catch problem
        set dlh_cell_nrm_caught to yes
    end
    expect dlh_cell_lev_caught to be yes
    expect dlh_cell_dam_caught to be yes
    expect dlh_cell_nrm_caught to be yes
end

test "damerau_levenshtein rejects an over-limit rolling cache catchably"
    import data_levenshtein to D

    to dlh_cache_rep(unit, count)
        set dlh_cp_r to unit
        while length(dlh_cp_r) < count
            set dlh_cp_r to dlh_cp_r + dlh_cp_r
        end
        give back text.slice(dlh_cp_r, 0, count)
    end

    to dlh_cache_unique(count)
        set dlh_cp_bytes to []
        set dlh_cp_i to 0
        while dlh_cp_i < count
            set dlh_cp_value to 256 + dlh_cp_i
            append("dlh_cp_bytes", 192 + math.floor(dlh_cp_value / 64))
            append("dlh_cp_bytes", 128 + dlh_cp_value % 64)
            set dlh_cp_i to dlh_cp_i + 1
        end
        give back bytes.text(dlh_cp_bytes)
    end

    set dlh_cache_a to dlh_cache_unique(1000)
    set dlh_cache_b to dlh_cache_rep("a", 1000)
    expect length(dlh_cache_a) to be 1000
    expect length(dlh_cache_b) to be 1000
    set dlh_cache_caught to no
    try
        D.damerau_levenshtein(dlh_cache_a, dlh_cache_b)
    catch problem
        set dlh_cache_caught to yes
    end
    expect dlh_cache_caught to be yes

    set dlh_cache_rev_caught to no
    try
        D.damerau_levenshtein(dlh_cache_b, dlh_cache_a)
    catch problem
        set dlh_cache_rev_caught to yes
    end
    expect dlh_cache_rev_caught to be yes

    set dlh_cache_short to dlh_cache_rep("a", 999)
    expect length(dlh_cache_short) to be 999
    set dlh_cache_asym_caught to no
    try
        D.damerau_levenshtein(dlh_cache_a, dlh_cache_short)
    catch problem
        set dlh_cache_asym_caught to yes
    end
    expect dlh_cache_asym_caught to be yes

    set dlh_cache_asym_rev_caught to no
    try
        D.damerau_levenshtein(dlh_cache_short, dlh_cache_a)
    catch problem
        set dlh_cache_asym_rev_caught to yes
    end
    expect dlh_cache_asym_rev_caught to be yes
    expect D.levenshtein("kitten", "sitting") to be 3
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

    set dlh_within_long to dlh_within_rep("a", 4097)
    set dlh_within_long_b to text.slice(dlh_within_long, 0, 4096) + "b"
    set dlh_within_len_caught to no
    try
        D.levenshtein_within(dlh_within_long, dlh_within_long_b, 1)
    catch problem
        set dlh_within_len_caught to yes
    end
    expect dlh_within_len_caught to be yes

    set dlh_within_a to dlh_within_rep("a", 1400)
    set dlh_within_b to text.slice(dlh_within_a, 0, 1399) + "b"
    set dlh_within_band_caught to no
    try
        D.levenshtein_within(dlh_within_a, dlh_within_b, 1300)
    catch problem
        set dlh_within_band_caught to yes
    end
    expect dlh_within_band_caught to be yes
end
