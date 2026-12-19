// Tests for the cli_progress_bar package.

test "version reports the package version"
    import cli_progress_bar as P
    expect P.version() to be "0.1.0"
end

test "clamp_ratio clamps values into the 0..1 range"
    import cli_progress_bar as P
    expect P.clamp_ratio(0) to be 0.0
    expect P.clamp_ratio(0.5) to be 0.5
    expect P.clamp_ratio(1) to be 1.0
    expect P.clamp_ratio(-0.25) to be 0.0
    expect P.clamp_ratio(-100) to be 0.0
    expect P.clamp_ratio(1.25) to be 1.0
    expect P.clamp_ratio(99) to be 1.0
end

test "clamp_ratio rejects non-numeric input"
    import cli_progress_bar as P
    set caught to no
    try
        P.clamp_ratio("half")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "format_percent formats ratio and percentage inputs"
    import cli_progress_bar as P
    expect P.format_percent(0.0, {ratio: yes}) to be "0%"
    expect P.format_percent(0.5, {ratio: yes}) to be "50%"
    expect P.format_percent(1.0, {ratio: yes}) to be "100%"
    expect P.format_percent(0.3333, {ratio: yes, decimals: 1}) to be "33.3%"
    expect P.format_percent(0.3333, {ratio: yes, decimals: 2}) to be "33.33%"
    expect P.format_percent(12.5, {ratio: no, decimals: 1}) to be "12.5%"
    expect P.format_percent(99, {}) to be "99%"
end

test "format_percent clamps and rounds when requested"
    import cli_progress_bar as P
    expect P.format_percent(-10, {clamp: yes}) to be "0%"
    expect P.format_percent(150, {clamp: yes}) to be "100%"
    expect P.format_percent(-0.2, {ratio: yes, clamp: yes}) to be "0%"
    expect P.format_percent(1.7, {ratio: yes, clamp: yes}) to be "100%"
    expect P.format_percent(0.999, {ratio: yes, decimals: 1, clamp: yes}) to be "99.9%"
    expect P.format_percent(0.999, {ratio: yes, decimals: 0, clamp: yes}) to be "100%"
end

test "format_percent rejects invalid options"
    import cli_progress_bar as P
    set caught to no
    try
        P.format_percent(1, {decimals: -1})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.format_percent(1, {decimals: 1.5})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.format_percent("x", {})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "option-taking helpers reject non-record options"
    import cli_progress_bar as P
    set cpb_bad_options to ["oops", [], 5]
    for each options in cpb_bad_options
        set cpb_percent_caught to no
        try
            P.format_percent(0.5, options)
        catch cpb_percent_problem
            set cpb_percent_caught to yes
        end
        expect cpb_percent_caught to be yes

        set cpb_bar_caught to no
        try
            P.render_bar(0.5, options)
        catch cpb_bar_problem
            set cpb_bar_caught to yes
        end
        expect cpb_bar_caught to be yes

        set cpb_eta_caught to no
        try
            P.eta_label(5, options)
        catch cpb_eta_problem
            set cpb_eta_caught to yes
        end
        expect cpb_eta_caught to be yes

        set cpb_progress_caught to no
        try
            P.format_progress(1, 2, options)
        catch cpb_progress_problem
            set cpb_progress_caught to yes
        end
        expect cpb_progress_caught to be yes
    end
end

test "render_bar renders deterministic ASCII progress bars"
    import cli_progress_bar as P
    expect P.render_bar(0.0, {width: 10}) to be "[----------]"
    expect P.render_bar(0.5, {width: 10}) to be "[#####-----]"
    expect P.render_bar(1.0, {width: 10}) to be "[##########]"
    expect P.render_bar(0.25, {width: 8}) to be "[##------]"
    expect P.render_bar(0.33, {width: 10}) to be "[###-------]"
end

test "render_bar clamps out-of-range ratios and supports percent mode"
    import cli_progress_bar as P
    expect P.render_bar(-1, {width: 5, ratio: yes}) to be "[-----]"
    expect P.render_bar(2, {width: 5, ratio: yes}) to be "[#####]"
    expect P.render_bar(0, {width: 5, ratio: no}) to be "[-----]"
    expect P.render_bar(50, {width: 10, ratio: no}) to be "[#####-----]"
    expect P.render_bar(150, {width: 10, ratio: no}) to be "[##########]"
end

test "render_bar supports custom glyphs and head marker"
    import cli_progress_bar as P
    expect P.render_bar(0.5, {width: 10, fill: "=", empty: ".", left: "<", right: ">"}) to be "<=====.....>"
    expect P.render_bar(0.3, {width: 10, fill: "=", empty: " ", head: ">", left: "|", right: "|"}) to be "|==>       |"
    expect P.render_bar(1.0, {width: 10, fill: "=", empty: " ", head: ">", left: "|", right: "|"}) to be "|==========|"
    expect P.render_bar(0.0, {width: 10, fill: "=", empty: " ", head: ">", left: "|", right: "|"}) to be "|          |"
end

test "render_bar handles small widths and empty delimiters"
    import cli_progress_bar as P
    expect P.render_bar(0.0, {width: 1}) to be "[-]"
    expect P.render_bar(1.0, {width: 1}) to be "[#]"
    expect P.render_bar(0.5, {width: 1, head: ">"}) to be "[>]"
    expect P.render_bar(0.5, {width: 4, left: "", right: ""}) to be "##--"
    expect P.render_bar(1.0, {width: 3, fill: "█", empty: "░", left: "", right: ""}) to be "███"
end

test "render_bar rejects invalid width or glyph options"
    import cli_progress_bar as P
    set caught to no
    try
        P.render_bar(0.5, {width: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.render_bar(0.5, {width: 2.5})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.render_bar(0.5, {fill: "##"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.render_bar(0.5, {empty: ""})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.render_bar(0.5, {head: ">>"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "format_percent and render_bar reject oversized decimals and widths"
    import cli_progress_bar as P
    set cpb_big_decimals to [21, 308]
    for each decimals in cpb_big_decimals
        set cpb_percent_caught to no
        try
            P.format_percent(0.5, {ratio: yes, decimals: decimals})
        catch cpb_percent_problem
            set cpb_percent_caught to yes
        end
        expect cpb_percent_caught to be yes
    end

    set cpb_width_caught to no
    try
        P.render_bar(0.5, {width: 10001})
    catch cpb_width_problem
        set cpb_width_caught to yes
    end
    expect cpb_width_caught to be yes

    set cpb_progress_decimals_caught to no
    try
        P.format_progress(1, 2, {decimals: 21})
    catch cpb_progress_decimals_problem
        set cpb_progress_decimals_caught to yes
    end
    expect cpb_progress_decimals_caught to be yes

    set cpb_progress_width_caught to no
    try
        P.format_progress(1, 2, {width: 10001})
    catch cpb_progress_width_problem
        set cpb_progress_width_caught to yes
    end
    expect cpb_progress_width_caught to be yes
end

test "spinner_frame cycles through the classic spinner deterministically"
    import cli_progress_bar as P
    expect P.spinner_frame(0, "classic") to be "|"
    expect P.spinner_frame(1, "classic") to be "/"
    expect P.spinner_frame(2, "classic") to be "-"
    expect P.spinner_frame(3, "classic") to be "\\"
    expect P.spinner_frame(4, "classic") to be "|"
    expect P.spinner_frame(5, "classic") to be "/"
end

test "spinner_frame supports named styles and custom frames"
    import cli_progress_bar as P
    expect P.spinner_frame(0, "dots") to be "⠋"
    expect P.spinner_frame(1, "dots") to be "⠙"
    expect P.spinner_frame(10, "dots") to be "⠋"
    expect P.spinner_frame(0, "arrows") to be "←"
    expect P.spinner_frame(4, "arrows") to be "→"
    expect P.spinner_frame(0, {frames: ["a", "b", "c"]}) to be "a"
    expect P.spinner_frame(2, {frames: ["a", "b", "c"]}) to be "c"
    expect P.spinner_frame(3, {frames: ["a", "b", "c"]}) to be "a"
end

test "spinner_frame supports line, slash alias and bounce styles"
    import cli_progress_bar as P
    expect P.spinner_frame(0, "line") to be "-"
    expect P.spinner_frame(1, "line") to be "\\"
    expect P.spinner_frame(2, "line") to be "|"
    expect P.spinner_frame(3, "line") to be "/"
    expect P.spinner_frame(-1, "line") to be "/"
    expect P.spinner_frame(-2, "line") to be "|"
    expect P.spinner_frame(-4, "line") to be "-"
    expect P.spinner_frame(0, "slash") to be "-"
    expect P.spinner_frame(1, "slash") to be "\\"
    expect P.spinner_frame(3, "slash") to be "/"
    expect P.spinner_frame(-1, "slash") to be "/"
    expect P.spinner_frame(0, "bounce") to be ".   "
    expect P.spinner_frame(1, "bounce") to be " .  "
    expect P.spinner_frame(2, "bounce") to be "  . "
    expect P.spinner_frame(3, "bounce") to be "   ."
    expect P.spinner_frame(4, "bounce") to be "  . "
    expect P.spinner_frame(5, "bounce") to be " .  "
    expect P.spinner_frame(6, "bounce") to be ".   "
    expect P.spinner_frame(-1, "bounce") to be " .  "
    expect P.spinner_frame(-3, "bounce") to be "   ."
end

test "spinner_frame handles negative indexes and default options"
    import cli_progress_bar as P
    expect P.spinner_frame(-1, "classic") to be "\\"
    expect P.spinner_frame(-2, "classic") to be "-"
    expect P.spinner_frame(-4, "classic") to be "|"
    expect P.spinner_frame(-5, "classic") to be "\\"
    expect P.spinner_frame(0, nothing) to be "|"
    expect P.spinner_frame(1, {}) to be "/"
end

test "spinner_frame rejects unknown style"
    import cli_progress_bar as P
    set cpb_bad_style_caught to no
    try
        P.spinner_frame(0, "unknown")
    catch cpb_bad_style_problem
        set cpb_bad_style_caught to yes
    end
    expect cpb_bad_style_caught to be yes
end

test "spinner_frame rejects invalid custom frame values"
    import cli_progress_bar as P
    set cpb_bad_frame_type_caught to no
    try
        P.spinner_frame(0, {frames: ["ok", 1]})
    catch cpb_bad_frame_type_problem
        set cpb_bad_frame_type_caught to yes
    end
    expect cpb_bad_frame_type_caught to be yes
end

test "spinner_frame rejects empty custom frame list"
    import cli_progress_bar as P
    set cpb_empty_frames_caught to no
    try
        P.spinner_frame(0, {frames: []})
    catch cpb_empty_frames_problem
        set cpb_empty_frames_caught to yes
    end
    expect cpb_empty_frames_caught to be yes
end

test "spinner_frame rejects non-integer index"
    import cli_progress_bar as P
    set cpb_bad_index_caught to no
    try
        P.spinner_frame(1.2, "classic")
    catch cpb_bad_index_problem
        set cpb_bad_index_caught to yes
    end
    expect cpb_bad_index_caught to be yes
end

test "eta_label formats short human durations"
    import cli_progress_bar as P
    expect P.eta_label(0, {}) to be "0s"
    expect P.eta_label(5, {}) to be "5s"
    expect P.eta_label(59, {}) to be "59s"
    expect P.eta_label(60, {}) to be "1m 0s"
    expect P.eta_label(61, {}) to be "1m 1s"
    expect P.eta_label(3599, {}) to be "59m 59s"
    expect P.eta_label(3600, {}) to be "1h 0m 0s"
    expect P.eta_label(3661, {}) to be "1h 1m 1s"
end

test "eta_label supports compact and long unit styles"
    import cli_progress_bar as P
    expect P.eta_label(5, {compact: yes}) to be "0:05"
    expect P.eta_label(65, {compact: yes}) to be "1:05"
    expect P.eta_label(3661, {compact: yes}) to be "1:01:01"
    expect P.eta_label(0, {unit_style: "long"}) to be "0 seconds"
    expect P.eta_label(1, {unit_style: "long"}) to be "1 second"
    expect P.eta_label(61, {unit_style: "long"}) to be "1 minute 1 second"
    expect P.eta_label(3661, {unit_style: "long"}) to be "1 hour 1 minute 1 second"
    expect P.eta_label(7322, {unit_style: "long"}) to be "2 hours 2 minutes 2 seconds"
end

test "eta_label rounds fractional seconds and rejects invalid input"
    import cli_progress_bar as P
    expect P.eta_label(1.2, {}) to be "1s"
    expect P.eta_label(1.8, {}) to be "2s"
    expect P.eta_label(59.6, {}) to be "1m 0s"

    set caught to no
    try
        P.eta_label(-1, {})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.eta_label("soon", {})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.eta_label(5, {unit_style: "weird"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "format_progress composes bar, percent and counts"
    import cli_progress_bar as P
    expect P.format_progress(0, 10, {width: 10}) to be "[----------] 0% 0/10"
    expect P.format_progress(5, 10, {width: 10}) to be "[#####-----] 50% 5/10"
    expect P.format_progress(10, 10, {width: 10}) to be "[##########] 100% 10/10"
    expect P.format_progress(3, 8, {width: 8, decimals: 1}) to be "[###-----] 37.5% 3/8"
end

test "format_progress supports labels and toggling parts"
    import cli_progress_bar as P
    expect P.format_progress(2, 4, {width: 4, label: "Download"}) to be "Download [##--] 50% 2/4"
    expect P.format_progress(2, 4, {width: 4, show_counts: no}) to be "[##--] 50%"
    expect P.format_progress(2, 4, {width: 4, show_percent: no}) to be "[##--] 2/4"
    expect P.format_progress(2, 4, {width: 4, show_percent: no, show_counts: no, label: "Sync"}) to be "Sync [##--]"
end

test "format_progress applies custom bar glyphs"
    import cli_progress_bar as P
    expect P.format_progress(5, 10, {width: 10, fill: "=", empty: ".", left: "<", right: ">"}) to be "<=====.....> 50% 5/10"
    expect P.format_progress(3, 10, {width: 10, fill: "=", empty: " ", head: ">", left: "|", right: "|"}) to be "|==>       | 30% 3/10"
    expect P.format_progress(2, 4, {width: 4, fill: "#", empty: ".", left: "(", right: ")", label: "Job"}) to be "Job (##..) 50% 2/4"
end

test "format_progress rejects invalid custom bar glyphs"
    import cli_progress_bar as P
    set cpb_bad_glyphs to [
        {fill: "##"},
        {empty: ""},
        {head: ">>"},
        {left: 5},
        {right: []}
    ]
    for each options in cpb_bad_glyphs
        set cpb_glyph_caught to no
        try
            P.format_progress(1, 2, options)
        catch cpb_glyph_problem
            set cpb_glyph_caught to yes
        end
        expect cpb_glyph_caught to be yes
    end
end

test "format_progress validates decimals even when percent is hidden"
    import cli_progress_bar as P
    set cpb_hidden_decimals_caught to no
    try
        P.format_progress(1, 2, {show_percent: no, decimals: -5})
    catch cpb_hidden_decimals_problem
        set cpb_hidden_decimals_caught to yes
    end
    expect cpb_hidden_decimals_caught to be yes
end

test "format_progress rejects fractional totals and current values"
    import cli_progress_bar as P
    set cpb_bad_totals to [0.5, 1.5, 0.999]
    for each total in cpb_bad_totals
        set cpb_total_caught to no
        try
            P.format_progress(1, total, {width: 4})
        catch cpb_total_problem
            set cpb_total_caught to yes
        end
        expect cpb_total_caught to be yes
    end

    set cpb_current_caught to no
    try
        P.format_progress(1.9, 2, {width: 4})
    catch cpb_current_problem
        set cpb_current_caught to yes
    end
    expect cpb_current_caught to be yes
end

test "format_progress clamps overrun counts and rejects negative currents and invalid totals"
    import cli_progress_bar as P
    set cpb_neg_caught to no
    try
        P.format_progress(-1, 4, {width: 4})
    catch cpb_neg_problem
        set cpb_neg_caught to yes
    end
    expect cpb_neg_caught to be yes
    expect P.format_progress(9, 4, {width: 4}) to be "[####] 100% 4/4"

    set caught to no
    try
        P.format_progress(1, 0, {width: 4})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        P.format_progress(1, -2, {width: 4})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
