// Slice 2 hardening tests for the cli_ansi_color package.
//
// These tests extend the original suite without changing it. They cover the
// complete named-colour table, separator normalisation, composite colour
// records, hexadecimal forms, ANSI escape families, chunk-boundary scanning,
// colour-support precedence and additional failure paths.

test "every named colour and alias maps to its SGR code"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    set cases to [
        ["black", 30],
        ["red", 31],
        ["green", 32],
        ["yellow", 33],
        ["blue", 34],
        ["magenta", 35],
        ["purple", 35],
        ["cyan", 36],
        ["aqua", 36],
        ["white", 37],
        ["default", 39],
        ["gray", 90],
        ["grey", 90],
        ["bright_black", 90],
        ["bright_red", 91],
        ["bright_green", 92],
        ["bright_yellow", 93],
        ["bright_blue", 94],
        ["bright_magenta", 95],
        ["bright_purple", 95],
        ["bright_cyan", 96],
        ["bright_white", 97],
        ["light_black", 90],
        ["light_red", 91],
        ["light_green", 92],
        ["light_yellow", 93],
        ["light_blue", 94],
        ["light_magenta", 95],
        ["light_purple", 95],
        ["light_cyan", 96],
        ["light_white", 97],
        ["dark_gray", 90],
        ["dark_grey", 90]
    ]
    for each entry in cases
        set expected to esc + "[" + to_text(entry[1]) + "mx" + reset
        expect A.colorize("x", entry[0]) to be expected
    end
end

test "named colours collapse repeated mixed separators"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", "  bright   red  ") to be esc + "[91mx" + reset
    expect A.colorize("x", "bright---red") to be esc + "[91mx" + reset
    expect A.colorize("x", "bright_-_red") to be esc + "[91mx" + reset
    expect A.colorize("x", "LIGHT___GREEN") to be esc + "[92mx" + reset
    expect A.colorize("x", "dark----grey") to be esc + "[90mx" + reset
    expect A.colorize("x", "bright \t\t red") to be esc + "[91mx" + reset
end

test "composite colour records accept extra fields and whole-number channels"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", {r: 0, g: 0, b: 0, alpha: 255}) to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", {red: 255, green: 128, blue: 64, name: "warm"}) to be esc + "[38;2;255;128;64mx" + reset
    expect A.colorize("x", {hex: "#0f0", label: "green"}) to be esc + "[38;2;0;255;0mx" + reset
    expect A.colorize("x", {hex: "0X010203", fallback: "red"}) to be esc + "[38;2;1;2;3mx" + reset
    expect A.colorize("x", [0.0, 127.0, 255.0]) to be esc + "[38;2;0;127;255mx" + reset
    expect A.colorize("x", 255.0) to be esc + "[38;5;255mx" + reset
    expect A.colorize("x", 0.0) to be esc + "[38;5;0mx" + reset
end

test "hexadecimal colours accept every case and prefix combination"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", "#000") to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", "#FFF") to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", "#abcdef") to be esc + "[38;2;171;205;239mx" + reset
    expect A.colorize("x", "#ABCDEF") to be esc + "[38;2;171;205;239mx" + reset
    expect A.hex_to_ansi("abcdef") to be esc + "[38;2;171;205;239m"
    expect A.colorize("x", "0xabc") to be esc + "[38;2;170;187;204mx" + reset
    expect A.colorize("x", "0XABC") to be esc + "[38;2;170;187;204mx" + reset
    expect A.colorize("x", "0x000000") to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", "0xFFFFFF") to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", " #AbCdEf ") to be esc + "[38;2;171;205;239mx" + reset
    expect A.colorize("x", "\t#0a0B0c\n") to be esc + "[38;2;10;11;12mx" + reset
end

test "hex_to_ansi accepts every background option spelling"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.hex_to_ansi("#102030", yes) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "yes") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "TRUE") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "on") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "1") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", " BG ") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "back") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: "on"}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: "true"}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", no) to be esc + "[38;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "false") to be esc + "[38;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "off") to be esc + "[38;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: "foreground"}) to be esc + "[38;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {}) to be esc + "[38;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {other: yes}) to be esc + "[38;2;16;32;48m"
end

test "fg_rgb accepts all documented channel forms"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.fg_rgb("x", 0, 0, 0) to be esc + "[38;2;0;0;0mx" + reset
    expect A.fg_rgb("x", 255, 255, 255) to be esc + "[38;2;255;255;255mx" + reset
    expect A.fg_rgb("x", "#abc") to be esc + "[38;2;170;187;204mx" + reset
    expect A.fg_rgb("x", "0xAbC") to be esc + "[38;2;170;187;204mx" + reset
    expect A.fg_rgb("x", "abcdef") to be esc + "[38;2;171;205;239mx" + reset
    expect A.fg_rgb("x", {hex: "#010203"}) to be esc + "[38;2;1;2;3mx" + reset
    expect A.fg_rgb("x", {r: 1, g: 2, b: 3, extra: 4}) to be esc + "[38;2;1;2;3mx" + reset
    expect A.fg_rgb("x", {red: 1, green: 2, blue: 3}) to be esc + "[38;2;1;2;3mx" + reset
    expect A.fg_rgb("x", [0.0, 128.0, 255.0]) to be esc + "[38;2;0;128;255mx" + reset
end

test "palette styling emits correct SGR for every index"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    set index to 0
    while index < 256
        set expected to esc + "[38;5;" + to_text(index) + "mx" + reset
        expect A.colorize("x", index) to be expected
        set index to index + 1
    end
end

test "styling helper surfaces reject non-text payloads"
    import cli_ansi_color as A
    set caught to no
    try
        A.colorize(1, "red")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize(nothing, "red")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.bold(["x"])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.dim({text: "x"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb(42, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.hex_to_ansi(["#fff"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colour specification rejects tricky malformed values"
    import cli_ansi_color as A
    set caught to no
    try
        A.colorize("x", {red: "bad", green: 2, blue: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", {r: 1, g: 2, b: 3.5})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", {r: -1, g: 2, b: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", {hex: "#ffffff", r: "1", g: 2, b: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", [1, 2, "3"])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", [1, 2, 300])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", [1, 2, -3])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", "RED_BLUE")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", "0x12")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.colorize("x", "0X")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "fg_rgb rejects malformed hex and composite forms"
    import cli_ansi_color as A
    set caught to no
    try
        A.fg_rgb("x", "#12")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb("x", "#ggg")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb("x", "#ffff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb("x", [1.5, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb("x", {r: 1, g: 2, b: 3.25})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb("x", {r: 1, g: 2, b: 999})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb("x", yes, 2, 3)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.fg_rgb("x", {red: 1, green: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "strip_ansi and visible_len reject non-text input"
    import cli_ansi_color as A
    set caught to no
    try
        A.strip_ansi(["text"])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.strip_ansi(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.visible_len({text: "x"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.visible_len(yes)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "strip_ansi strips unsafe standalone C0 controls and preserves TAB LF"
    import cli_ansi_color as A
    set bel to "\u0007"
    set bs to "\u0008"
    set vtab to "\u000b"
    set formfeed to "\u000c"
    set nul to "\u0000"
    expect A.strip_ansi("a" + bel + "b") to be "ab"
    expect A.strip_ansi("a" + bs + "b") to be "ab"
    expect A.strip_ansi("a" + vtab + "b") to be "ab"
    expect A.strip_ansi("a" + formfeed + "b") to be "ab"
    expect A.strip_ansi("a" + nul + "b") to be "ab"
    expect A.strip_ansi("a\r\nb\tc") to be "a\nb\tc"
end

test "strip_ansi removes every single-character escape final"
    import cli_ansi_color as A
    set esc to "\u001b"
    set code to 48
    while code <= 126
        set character to bytes_text([code])
        expect A.strip_ansi(esc + character) to be ""
        set code to code + 1
    end
end

test "strip_ansi removes escapes with intermediate bytes"
    import cli_ansi_color as A
    set esc to "\u001b"
    set code to 32
    while code <= 47
        set intermediate to bytes_text([code])
        expect A.strip_ansi(esc + intermediate + "B") to be ""
        expect A.strip_ansi("before" + esc + intermediate + "B" + "after") to be "beforeafter"
        set code to code + 1
    end
end

test "strip_ansi removes private and parameterised CSI variants"
    import cli_ansi_color as A
    set esc to "\u001b"
    set samples to [
        esc + "[1;2;3m",
        esc + "[?1049h",
        esc + "[?25l",
        esc + "[>0c",
        esc + "[=1c",
        esc + "[38:2::255:0:0m",
        esc + "[48;5;196m",
        esc + "[1 q",
        esc + "[!p",
        esc + "[0;0;0;0;0;0;0;0m",
        esc + "[200~",
        esc + "[201~",
        esc + "[<0;1;2M",
        esc + "[M",
        esc + "[2J",
        esc + "[H",
        esc + "[10;20H",
        esc + "[K",
        esc + "[1A"
    ]
    set joined to text.join(samples, "")
    expect A.strip_ansi(joined) to be ""
    expect A.strip_ansi("a" + joined + "b") to be "ab"
    expect A.visible_len(joined) to be 0
end

test "strip_ansi removes every string-control family and terminator"
    import cli_ansi_color as A
    set esc to "\u001b"
    set st to esc + "\\"
    set bel to "\u0007"
    set samples to [
        esc + "Ppayload" + st,
        esc + "Xpayload" + st,
        esc + "^payload" + st,
        esc + "_payload" + st,
        esc + "]0;title" + bel,
        esc + "]8;;https://example.com" + st,
        "\u0090payload\u009c",
        "\u0098payload\u009c",
        "\u009epayload\u009c",
        "\u009fpayload\u009c",
        "\u009dtitle\u009c"
    ]
    set joined to text.join(samples, "")
    expect A.strip_ansi(joined + "visible") to be "visible"
    expect A.strip_ansi("before" + joined + "after") to be "beforeafter"
    expect A.visible_len(joined) to be 0
end

test "strip_ansi carries scanner state across chunk boundaries"
    import cli_ansi_color as A
    set esc to "\u001b"
    set chunk to 250000
    set block to ""
    set index to 0
    while index < 1000
        set block to block + "a"
        set index to index + 1
    end
    set blocks to []
    set index to 0
    while index < 250
        set blocks to push(blocks, block)
        set index to index + 1
    end
    set head to text.slice(text.join(blocks, ""), 0, chunk - 1)
    expect length(head) to be chunk - 1

    set csi to head + esc + "[31m" + "tail"
    expect A.strip_ansi(csi) to be head + "tail"

    set osc to head + esc + "]0;title" + esc + "\\" + "tail"
    expect A.strip_ansi(osc) to be head + "tail"

    set ss3 to head + esc + "OP" + "tail"
    expect A.strip_ansi(ss3) to be head + "tail"

    set c1 to head + "\u009d" + "title" + "\u009c" + "tail"
    expect A.strip_ansi(c1) to be head + "tail"

    set plain to head + "tail"
    expect A.strip_ansi(plain) to be plain
end

test "strip_ansi bounds string controls longer than one scan chunk and resumes"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    set target to 250000 + 100000
    set block to ""
    set index to 0
    while index < 1000
        set block to block + "x"
        set index to index + 1
    end
    set blocks to []
    set index to 0
    while index < 350
        set blocks to push(blocks, block)
        set index to index + 1
    end
    set payload to text.join(blocks, "")
    expect length(payload) to be target
    set sample to esc + "]" + payload + bel + "visible"
    set bounded_tail to text.slice(payload, 4096, length(payload) - 4096) + "visible"
    expect A.strip_ansi(sample) to be bounded_tail
    expect A.visible_len(sample) to be length(bounded_tail)
end

test "strip_ansi is idempotent across all escape families"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    set samples to [
        esc + "[31mred" + esc + "[0m",
        esc + "OPtext",
        esc + "]8;;https://example.com" + esc + "\\link" + esc + "]8;;" + esc + "\\",
        esc + "]0;title" + bel + "body",
        esc + "Ppayload" + esc + "\\" + "visible",
        "\u009b31mred\u009b0m",
        "\u009dtitle\u009cbottom",
        "a" + esc + "[12\nb",
        "plain café 世界"
    ]
    for each sample in samples
        set once to A.strip_ansi(sample)
        expect A.strip_ansi(once) to be once
        expect A.codepoint_len(sample) to be length(once)
    end
end

test "supports_color applies force and disable precedence exhaustively"
    import cli_ansi_color as A
    expect A.supports_color({env: {FORCE_COLOR: "2"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "3"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "true"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "on"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "yes"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "off"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "no"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "FALSE"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: 0}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: 2}, is_tty: yes}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: "1", TERM: "dumb"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {CLICOLOR: "0", TERM: "xterm"}}) to be no
    expect A.supports_color({env: {CLICOLOR: "false"}, is_tty: yes}) to be no
    expect A.supports_color({env: {NO_COLOR: "1", CLICOLOR_FORCE: "1"}}) to be no
    expect A.supports_color({env: {NO_COLOR: "", CLICOLOR_FORCE: "1"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {COLORTERM: "truecolor"}, is_tty: no}) to be no
    expect A.supports_color({env: {TERM_PROGRAM: "iTerm.app"}, is_tty: no}) to be no
    expect A.supports_color({env: {TERM: "dumb"}, is_tty: yes}) to be no
    expect A.supports_color({env: {TERM: "DUMB"}}) to be no
    expect A.supports_color({env: {CLICOLOR: "1", TERM: "xterm"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {CLICOLOR: "1"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {NO_COLOR: "\t"}, is_tty: yes}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "\t", TERM: "xterm"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "\n", NO_COLOR: "1"}}) to be no
    expect A.supports_color({env: {TERM: " xterm "}, is_tty: yes}) to be yes
    expect A.supports_color({env: {COLORTERM: " "}, is_tty: no}) to be no
end

test "supports_color handles numeric and non-text switches"
    import cli_ansi_color as A
    expect A.supports_color({env: {FORCE_COLOR: yes}, is_tty: yes}) to be yes
    expect A.supports_color({env: {NO_COLOR: yes}}) to be no
    expect A.supports_color({env: {NO_COLOR: no}}) to be no
    expect A.supports_color({env: {NO_COLOR: 0}}) to be no
    expect A.supports_color({env: {TERM: 42}, is_tty: yes}) to be yes
    expect A.supports_color({env: {CLICOLOR: 0}}) to be no
    expect A.supports_color({env: {CLICOLOR: 1, TERM: "xterm"}, is_tty: yes}) to be yes
    expect A.supports_color({env: {}, is_tty: "yes"}) to be yes
    expect A.supports_color({env: {}, is_tty: "on"}) to be yes
    expect A.supports_color({env: {}, is_tty: "0"}) to be no
    expect A.supports_color({env: {}, is_tty: 0}) to be no
    expect A.supports_color({env: {}, is_tty: 2}) to be no
end

test "supports_color skips malformed environment list entries"
    import cli_ansi_color as A
    expect A.supports_color({env: ["NO_COLOR", "TERM=xterm"], is_tty: yes}) to be yes
    expect A.supports_color({env: ["=1", "TERM=xterm"], is_tty: yes}) to be yes
    expect A.supports_color({env: [{value: "1"}, "TERM=xterm"], is_tty: yes}) to be yes
    expect A.supports_color({env: [{name: 42, value: "1"}, "TERM=xterm"], is_tty: yes}) to be yes
    expect A.supports_color({env: [{name: "NO_COLOR", value: "1"}, "FORCE_COLOR=1"], is_tty: yes}) to be yes
    expect A.supports_color({env: [{name: "NO_COLOR"}, "TERM=xterm"], is_tty: yes}) to be yes
    expect A.supports_color({env: [{name: "FORCE_COLOR"}, "NO_COLOR=1"], is_tty: yes}) to be yes
    expect A.supports_color({env: [{name: "TERM", value: "dumb"}, "COLORTERM=truecolor"]}) to be no
    expect A.supports_color({env: ["TERM=dumb", "FORCE_COLOR=1"], is_tty: yes}) to be yes
    expect A.supports_color({env: ["FORCE_COLOR=0", "NO_COLOR=1"]}) to be no
    expect A.supports_color({env: ["TERM=xterm=extra"], is_tty: no}) to be no
    expect A.supports_color({env: ["TERM=xterm=extra"], is_tty: yes}) to be yes
end

test "supports_color rejects invalid option containers"
    import cli_ansi_color as A
    set caught to no
    try
        A.supports_color([])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.supports_color(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.supports_color({env: "TERM=xterm", is_tty: yes})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        A.supports_color({env: no, is_tty: yes})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "supports_color with no arguments returns a boolean"
    import cli_ansi_color as A
    set result to A.supports_color()
    set valid to no
    if result is yes then
        set valid to yes
    end
    if result is no then
        set valid to yes
    end
    expect valid to be yes
end

test "mixed real-world terminal output strips to visible text"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    set sample to esc + "[?25l" + esc + "[2J" + esc + "[H" + esc + "[1;32mOK" + esc + "[0m" + esc + "[K" + "\n" + esc + "]0;title" + bel + esc + "]8;;https://example.com" + esc + "\\" + "link" + esc + "]8;;" + esc + "\\" + "\u009b?25h" + " done"
    expect A.strip_ansi(sample) to be "OK\nlink done"
    expect A.visible_len(sample) to be 11
end

test "styled output always ends with a reset and strips cleanly"
    import cli_ansi_color as A
    set reset to "\u001b[0m"
    set samples to ["", "a", "café", "世界", "🙂", "line\nbreak", "\u001b[31minside\u001b[0m"]
    for each sample in samples
        set painted to A.colorize(sample, "bright-blue")
        expect A.strip_ansi(painted) to be A.strip_ansi(sample)
        set length_ok to no
        if length(painted) >= 4 then
            if text.slice(painted, length(painted) - 4, 4) is reset then
                set length_ok to yes
            end
        end
        expect length_ok to be yes
    end
end
