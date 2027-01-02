// Hardening coverage for cli_fuzzy_match: linear-time preparation, empty
// pattern short-circuiting, input and work budgets, the greedy fallback branch,
// malformed limit records and additional Unicode full-fold expansions.

test "large candidates stay linear and empty patterns short-circuit"
    import cli_fuzzy_match to M

    to cfm_h_repeat(chunk, count)
        set cfm_h_parts to []
        set cfm_h_remaining to count
        while cfm_h_remaining > 0
            if cfm_h_remaining >= length(chunk) then
                append("cfm_h_parts", chunk)
                set cfm_h_remaining to cfm_h_remaining - length(chunk)
            else
                append("cfm_h_parts", text.slice(chunk, 0, cfm_h_remaining))
                set cfm_h_remaining to 0
            end
        end
        give back text.join(cfm_h_parts, "")
    end

    set candidate to cfm_h_repeat("a", 16000)
    set result to M.fuzzy_match("z", candidate)
    expect result.matched to be no
    expect result.score to be 0
    expect result.positions to be []

    set empty to M.fuzzy_match("", candidate)
    expect empty.matched to be yes
    expect empty.score to be 0
    expect empty.positions to be []
    expect M.fuzzy_score("", candidate) to be 0
end

test "oversized inputs raise while empty patterns still return zero"
    import cli_fuzzy_match to M

    to cfm_h_build(count)
        set cfm_h_chunk to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        set cfm_h_parts to []
        set cfm_h_remaining to count
        while cfm_h_remaining > 0
            if cfm_h_remaining >= 100 then
                append("cfm_h_parts", cfm_h_chunk)
                set cfm_h_remaining to cfm_h_remaining - 100
            else
                append("cfm_h_parts", text.slice(cfm_h_chunk, 0, cfm_h_remaining))
                set cfm_h_remaining to 0
            end
        end
        give back text.join(cfm_h_parts, "")
    end

    set oversized to cfm_h_build(500001)
    set caught to no
    try
        M.fuzzy_match("z", oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set empty to M.fuzzy_match("", oversized)
    expect empty.matched to be yes
    expect empty.score to be 0
end

test "excessive folded work raises before preparation"
    import cli_fuzzy_match to M

    to cfm_h_build_side(count)
        set cfm_h_chunk to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        set cfm_h_parts to []
        set cfm_h_remaining to count
        while cfm_h_remaining > 0
            if cfm_h_remaining >= 100 then
                append("cfm_h_parts", cfm_h_chunk)
                set cfm_h_remaining to cfm_h_remaining - 100
            else
                append("cfm_h_parts", text.slice(cfm_h_chunk, 0, cfm_h_remaining))
                set cfm_h_remaining to 0
            end
        end
        give back text.join(cfm_h_parts, "")
    end

    set side to cfm_h_build_side(5000)
    set message to ""
    try
        M.fuzzy_match(side, side)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "work budget") to be yes
end

test "greedy fallback handles more than two million cells deterministically"
    import cli_fuzzy_match to M

    to cfm_h_repeat(chunk, count)
        set cfm_h_parts to []
        set cfm_h_remaining to count
        while cfm_h_remaining > 0
            if cfm_h_remaining >= length(chunk) then
                append("cfm_h_parts", chunk)
                set cfm_h_remaining to cfm_h_remaining - length(chunk)
            else
                append("cfm_h_parts", text.slice(chunk, 0, cfm_h_remaining))
                set cfm_h_remaining to 0
            end
        end
        give back text.join(cfm_h_parts, "")
    end

    set candidate to cfm_h_repeat("aaaaaaaaaa", 99980) + "z" + cfm_h_repeat("b", 20)
    set pattern to "z" + cfm_h_repeat("b", 20)
    set first to M.fuzzy_match(pattern, candidate)
    set second to M.fuzzy_match(pattern, candidate)
    expect first.matched to be yes
    expect length(first.positions) to be 21
    expect first.positions[0] to be 99980
    expect first.positions[20] to be 100000
    expect first.char_positions[20] to be 100000
    expect first.match_length to be 21
    expect first.score > 0 to be yes
    expect second.score to be first.score
    expect second.positions to be first.positions
    expect second.char_positions to be first.char_positions
end

test "malformed limit records raise before candidates are scored"
    import cli_fuzzy_match to M

    to cfm_h_rejects_limit(options)
        try
            M.fuzzy_filter("x", ["x", "y"], options)
        catch problem
            give back yes
        end
        give back no
    end

    expect cfm_h_rejects_limit({}) to be yes
    expect cfm_h_rejects_limit({limit: nothing}) to be yes
    expect cfm_h_rejects_limit({limt: 1}) to be yes
    expect cfm_h_rejects_limit({limit: "2"}) to be yes
    expect cfm_h_rejects_limit({limit: 1.5}) to be yes
    expect cfm_h_rejects_limit({limit: no}) to be yes
    expect cfm_h_rejects_limit({limit: [1]}) to be yes
    expect cfm_h_rejects_limit({limit: -1}) to be yes
    expect cfm_h_rejects_limit([]) to be yes

    set message to ""
    try
        M.fuzzy_filter("x", [1], {limit: "bad"})
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "limit") to be yes

    set valid to M.fuzzy_filter("x", ["ax", "bx"], {limit: 1, extra: yes})
    expect length(valid) to be 1
end

test "additional Unicode full-fold expansions keep original positions"
    import cli_fuzzy_match to M

    expect M.fuzzy_match("ﬓ", "մն").matched to be yes
    expect M.fuzzy_match("ﬔ", "մե").matched to be yes
    expect M.fuzzy_match("ﬕ", "մի").matched to be yes
    expect M.fuzzy_match("ﬖ", "վն").matched to be yes
    expect M.fuzzy_match("ﬗ", "մխ").matched to be yes
    expect M.fuzzy_match("և", "եւ").matched to be yes
    expect M.fuzzy_match("ŉ", "ʼn").matched to be yes
    expect M.fuzzy_match("ǰ", "ǰ").matched to be yes
    expect M.fuzzy_match("ΐ", "ΐ").matched to be yes
    expect M.fuzzy_match("ΰ", "ΰ").matched to be yes
    expect M.fuzzy_match("ᾈ", "ᾀ").matched to be yes

    expect M.match_positions("ﬓ", "aﬓ") to be [1]
    expect M.match_positions("և", "xև") to be [1]
    expect M.match_positions("ŉ", "xŉ") to be [1]

    expect M.fuzzy_match("B", "éB").boundary_bonus to be 3
end

test "byte offsets accumulate across multi-byte and astral prefixes"
    import cli_fuzzy_match to M

    expect M.match_positions("b", "é😀b") to be [6]
    expect M.match_positions("😀b", "a😀b") to be [1, 5]
    expect M.match_positions("é", "😀é") to be [4]
    expect M.match_positions("z", "日本語z") to be [9]
    expect M.fuzzy_match("b", "é😀b").char_positions to be [2]
end

test "camelCase and separator boundaries earn boundary bonuses"
    import cli_fuzzy_match to M

    set camel to M.fuzzy_match("fb", "fooBar")
    expect camel.matched to be yes
    expect camel.positions to be [0, 3]
    expect camel.boundary_bonus to be 3

    expect M.fuzzy_match("b", "a.b").boundary_bonus to be 3
    expect M.fuzzy_match("b", "a b").boundary_bonus to be 3
    expect M.fuzzy_match("b", "a_b").boundary_bonus to be 3
    expect M.fuzzy_match("b", "a/b").boundary_bonus to be 3
    expect M.fuzzy_match("b", "ab").boundary_bonus to be 0
end

test "case-fold expansions work in both pattern and candidate"
    import cli_fuzzy_match to M

    expect M.fuzzy_match("ss", "ß").matched to be yes
    expect M.match_positions("ss", "ß") to be [0]
    expect M.fuzzy_match("ſ", "S").matched to be yes
    expect M.fuzzy_match("ς", "Σ").matched to be yes
    expect M.fuzzy_match("STRASSE", "straße").boundary_bonus >= 0 to be yes

    set ranked to M.fuzzy_filter("x", [{text: "ax"}, {text: "bx"}, {text: "cx"}], {limit: 2})
    expect length(ranked) to be 2
    expect ranked[0].index to be 0
    expect ranked[1].index to be 1
    expect ranked[0].value.text to be "ax"
end
