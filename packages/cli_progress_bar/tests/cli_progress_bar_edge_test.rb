// Additional edge coverage for cli_progress_bar: control-character classes in
// composed progress lines, ANSI pass-through in bar decorations, option
// containers for spinners, empty options, raw count preservation and ETA
// fractional boundaries.

test "format_progress rejects control characters in bar decorations"
    import cli_progress_bar as P

    set cpb_edge_bar_cases to [
        {left: "\n"},
        {right: "\t"},
        {empty: "\u0001"},
        {head: "\r"},
        {fill: "\u000b"}
    ]
    for each options in cpb_edge_bar_cases
        set cpb_edge_caught to no
        try
            P.format_progress(1, 2, options)
        catch cpb_edge_problem
            set cpb_edge_caught to yes
        end
        expect cpb_edge_caught to be yes
    end
end

test "control detection covers C1, DEL, form feed and non-breaking space"
    import cli_progress_bar as P

    set cpb_edge_bad_glyphs to ["\u000b", "\u000c", "\u007f", "\u0085", "\u009f"]
    for each glyph in cpb_edge_bad_glyphs
        set cpb_edge_caught to no
        try
            P.render_bar(0.5, {width: 4, fill: glyph})
        catch cpb_edge_problem
            set cpb_edge_caught to yes
        end
        expect cpb_edge_caught to be yes
    end

    expect P.render_bar(0.5, {width: 4, fill: "\u00a0", empty: ".", left: "", right: ""}) to be "\u00a0\u00a0.."
end

test "format_progress keeps ANSI only in explicit bar decorations"
    import cli_progress_bar as P

    expect P.format_progress(1, 2, {width: 4, left: "\u001b[32m", right: "\u001b[0m"}) to be "\u001b[32m##--\u001b[0m 50% 1/2"

    set cpb_edge_label_ansi_caught to no
    try
        P.format_progress(1, 2, {width: 4, label: "\u001b[1mJob\u001b[0m"})
    catch cpb_edge_label_problem
        set cpb_edge_label_ansi_caught to yes
    end
    expect cpb_edge_label_ansi_caught to be yes
end

test "format_progress accepts nothing options, rejects negatives and clamps overrun counts"
    import cli_progress_bar as P

    expect P.format_progress(1, 2, nothing) to be "[##########----------] 50% 1/2"
    set cpb_edge_neg_caught to no
    try
        P.format_progress(0 - 5, 10, {width: 4})
    catch cpb_edge_neg_problem
        set cpb_edge_neg_caught to yes
    end
    expect cpb_edge_neg_caught to be yes
    expect P.format_progress(20, 10, {width: 4}) to be "[####] 100% 10/10"
end

test "spinner_frame rejects malformed option containers"
    import cli_progress_bar as P

    set cpb_edge_spinner_cases to [
        5,
        yes,
        no,
        [],
        {frames: "ab"},
        {frames: []},
        {style: 5},
        {frames: [1]}
    ]
    for each options in cpb_edge_spinner_cases
        set cpb_edge_caught to no
        try
            P.spinner_frame(0, options)
        catch cpb_edge_problem
            set cpb_edge_caught to yes
        end
        expect cpb_edge_caught to be yes
    end
end

test "eta_label handles negative zero and fractional boundaries"
    import cli_progress_bar as P

    expect P.eta_label(0 - 0.0, {}) to be "0s"
    expect P.eta_label(0.4, {}) to be "0s"
    expect P.eta_label(0.5, {}) to be "1s"
    expect P.eta_label(1.49, {}) to be "1s"
    expect P.eta_label(1.5, {}) to be "2s"
    expect P.eta_label(3599.4, {}) to be "59m 59s"
    expect P.eta_label(0 - 0.0, {compact: yes}) to be "0:00"
end
