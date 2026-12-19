// Stress coverage for cli_progress_bar: maximum-width rendering, repeated
// percentage/progress formatting, deterministic spinner cycling, large custom
// frame sets and long-range ETA formatting.

test "render_bar repeatedly renders the maximum width"
    import cli_progress_bar as P

    set cpbh_index to 0
    while cpbh_index < 40
        set cpbh_bar to P.render_bar(cpbh_index / 40, {width: 10000})
        set cpbh_filled to math.floor((cpbh_index / 40) * 10000 + 0.000000001)
        expect length(cpbh_bar) to be 10002
        expect text.slice(cpbh_bar, 0, 1) to be "["
        expect text.slice(cpbh_bar, 10001, 1) to be "]"
        if cpbh_filled is 0 then
            expect text.slice(cpbh_bar, 1, 1) to be "-"
        else
            expect text.slice(cpbh_bar, 1, 1) to be "#"
            expect text.slice(cpbh_bar, cpbh_filled, 1) to be "#"
        end
        if cpbh_filled < 10000 then
            expect text.slice(cpbh_bar, cpbh_filled + 1, 1) to be "-"
        end
        set cpbh_index to cpbh_index + 1
    end
end

test "format_percent handles two thousand varied calls"
    import cli_progress_bar as P

    set cpbh_index to 0
    while cpbh_index < 2000
        set cpbh_decimals to cpbh_index % 5
        set cpbh_zeros to ""
        set cpbh_digit to 0
        while cpbh_digit < cpbh_decimals
            set cpbh_zeros to cpbh_zeros + "0"
            set cpbh_digit to cpbh_digit + 1
        end

        set cpbh_value to P.format_percent(cpbh_index / 100, {
            ratio: yes,
            decimals: cpbh_decimals,
            clamp: yes
        })

        set cpbh_expected to to_text(cpbh_index) + "%"
        if cpbh_index >= 100 then
            set cpbh_expected to "100" + "%"
        end
        if cpbh_decimals > 0 then
            set cpbh_expected to text.replace(cpbh_expected, "%", "." + cpbh_zeros + "%")
        end
        expect cpbh_value to be cpbh_expected
        set cpbh_index to cpbh_index + 1
    end
end

test "spinner_frame cycles deterministically across many indexes"
    import cli_progress_bar as P

    set cpbh_classic to ["|", "/", "-", "\\"]
    set cpbh_index to 0
    while cpbh_index < 5000
        expect P.spinner_frame(cpbh_index, "classic") to be cpbh_classic[cpbh_index % 4]
        expect P.spinner_frame(0 - cpbh_index, "classic") to be cpbh_classic[(4 - (cpbh_index % 4)) % 4]
        set cpbh_index to cpbh_index + 1
    end
end

test "format_progress handles thousands of updates"
    import cli_progress_bar as P

    set cpbh_index to 0
    while cpbh_index < 3000
        set cpbh_line to P.format_progress(cpbh_index, 3000, {width: 20, decimals: 1})
        expect contains(cpbh_line, "%") to be yes
        expect text.slice(cpbh_line, length(cpbh_line) - 5, 5) to be "/3000"
        set cpbh_index to cpbh_index + 1
    end

    expect P.format_progress(0, 3000, {width: 20, decimals: 1}) to be "[--------------------] 0.0% 0/3000"
    expect P.format_progress(1500, 3000, {width: 20, decimals: 1}) to be "[##########----------] 50.0% 1500/3000"
    expect P.format_progress(2999, 3000, {width: 20, decimals: 1}) to be "[###################-] 100.0% 2999/3000"
    expect P.format_progress(3000, 3000, {width: 20, decimals: 1}) to be "[####################] 100.0% 3000/3000"
end

test "eta_label formats a wide range of durations"
    import cli_progress_bar as P

    set cpbh_values to [0, 1, 59, 60, 61, 3599, 3600, 86399, 86400, 604800, 31536000]
    for each seconds in cpbh_values
        set cpbh_short to P.eta_label(seconds, {})
        set cpbh_compact to P.eta_label(seconds, {compact: yes})
        set cpbh_long to P.eta_label(seconds, {unit_style: "long"})
        expect length(cpbh_short) > 0 to be yes
        expect contains(cpbh_compact, ":") to be yes
        expect length(cpbh_long) > 0 to be yes
    end

    expect P.eta_label(0, {}) to be "0s"
    expect P.eta_label(59, {}) to be "59s"
    expect P.eta_label(3600, {}) to be "1h 0m 0s"
    expect P.eta_label(86400, {}) to be "24h 0m 0s"
    expect P.eta_label(31536000, {}) to be "8760h 0m 0s"
    expect P.eta_label(60, {compact: yes}) to be "1:00"
    expect P.eta_label(86400, {compact: yes}) to be "24:00:00"
end

test "large custom spinner frame lists are accepted at the cap"
    import cli_progress_bar as P

    set cpbh_frames to []
    set cpbh_index to 0
    while cpbh_index < 10000
        append("cpbh_frames", "f")
        set cpbh_index to cpbh_index + 1
    end
    expect length(cpbh_frames) to be 10000
    expect P.spinner_frame(0, {frames: cpbh_frames}) to be "f"
    expect P.spinner_frame(9999, {frames: cpbh_frames}) to be "f"
    expect P.spinner_frame(10000, {frames: cpbh_frames}) to be "f"
end
