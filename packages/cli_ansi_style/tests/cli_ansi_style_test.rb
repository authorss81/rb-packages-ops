// Tests for the cli_ansi_style package.

test "bold wraps text in SGR code 1 and resets"
    import cli_ansi_style as A
    set esc to "\u001b"
    expect A.bold("hello") to be esc + "[1mhello" + esc + "[0m"
    expect A.bold("") to be esc + "[1m" + esc + "[0m"
end

test "dim wraps text in SGR code 2 and resets"
    import cli_ansi_style as A
    set esc to "\u001b"
    expect A.dim("quiet") to be esc + "[2mquiet" + esc + "[0m"
    expect A.dim("") to be esc + "[2m" + esc + "[0m"
end

test "reset returns the standard SGR reset sequence"
    import cli_ansi_style as A
    expect A.reset() to be "\u001b[0m"
end

test "colorize applies the basic named foreground colors"
    import cli_ansi_style as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", "black") to be esc + "[30mx" + reset
    expect A.colorize("x", "red") to be esc + "[31mx" + reset
    expect A.colorize("x", "green") to be esc + "[32mx" + reset
    expect A.colorize("x", "yellow") to be esc + "[33mx" + reset
    expect A.colorize("x", "blue") to be esc + "[34mx" + reset
    expect A.colorize("x", "magenta") to be esc + "[35mx" + reset
    expect A.colorize("x", "cyan") to be esc + "[36mx" + reset
    expect A.colorize("x", "white") to be esc + "[37mx" + reset
    expect A.colorize("x", "default") to be esc + "[39mx" + reset
end

test "colorize normalises case, spaces, hyphens and aliases"
    import cli_ansi_style as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", " BRIGHT-RED ") to be esc + "[91mx" + reset
    expect A.colorize("x", "bright_red") to be esc + "[91mx" + reset
    expect A.colorize("x", "Bright Green") to be esc + "[92mx" + reset
    expect A.colorize("x", "grey") to be esc + "[90mx" + reset
    expect A.colorize("x", "gray") to be esc + "[90mx" + reset
    expect A.colorize("x", "purple") to be esc + "[35mx" + reset
    expect A.colorize("x", "aqua") to be esc + "[36mx" + reset
end

test "colorize accepts 256-color indexes and truecolor values"
    import cli_ansi_style as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", 0) to be esc + "[38;5;0mx" + reset
    expect A.colorize("x", 196) to be esc + "[38;5;196mx" + reset
    expect A.colorize("x", 255) to be esc + "[38;5;255mx" + reset
    expect A.colorize("x", "#f00") to be esc + "[38;2;255;0;0mx" + reset
    expect A.colorize("x", "#00ff80") to be esc + "[38;2;0;255;128mx" + reset
    expect A.colorize("x", [1, 2, 3]) to be esc + "[38;2;1;2;3mx" + reset
    expect A.colorize("x", {r: 4, g: 5, b: 6}) to be esc + "[38;2;4;5;6mx" + reset
    expect A.colorize("x", {red: 7, green: 8, blue: 9}) to be esc + "[38;2;7;8;9mx" + reset
    expect A.colorize("x", {hex: "#0a0b0c"}) to be esc + "[38;2;10;11;12mx" + reset
end

test "fg_rgb renders 24-bit foreground colors"
    import cli_ansi_style as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.fg_rgb("x", 255, 128, 0) to be esc + "[38;2;255;128;0mx" + reset
    expect A.fg_rgb("hello", 0, 0, 0) to be esc + "[38;2;0;0;0mhello" + reset
    expect A.fg_rgb("x", [1, 2, 3]) to be esc + "[38;2;1;2;3mx" + reset
    expect A.fg_rgb("x", {r: 9, g: 8, b: 7}) to be esc + "[38;2;9;8;7mx" + reset
    expect A.fg_rgb("x", {red: 6, green: 5, blue: 4}) to be esc + "[38;2;6;5;4mx" + reset
    expect A.fg_rgb("x", "#010203") to be esc + "[38;2;1;2;3mx" + reset
end

test "strip_ansi removes SGR sequences"
    import cli_ansi_style as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "[31mred" + esc + "[0m") to be "red"
    expect A.strip_ansi(esc + "[1;4;31mbold" + esc + "[0m") to be "bold"
    expect A.strip_ansi(A.bold(A.colorize("nested", "blue"))) to be "nested"
end

test "strip_ansi leaves plain text unchanged"
    import cli_ansi_style as A
    expect A.strip_ansi("") to be ""
    expect A.strip_ansi("plain text") to be "plain text"
    expect A.strip_ansi("café 世界") to be "café 世界"
end

test "strip_ansi removes CSI cursor and erase sequences"
    import cli_ansi_style as A
    set esc to "\u001b"
    set text to esc + "[2J" + esc + "[H" + "screen" + esc + "[10;20H" + esc + "[K"
    expect A.strip_ansi(text) to be "screen"
end

test "strip_ansi removes OSC hyperlinks terminated by ST or BEL"
    import cli_ansi_style as A
    set esc to "\u001b"
    set bel to "\u0007"
    set st_link to esc + "]8;;https://example.com" + esc + "\\" + "link" + esc + "]8;;" + esc + "\\"
    set bel_link to esc + "]0;window title" + bel + "body"
    expect A.strip_ansi(st_link) to be "link"
    expect A.strip_ansi(bel_link) to be "body"
end

test "strip_ansi removes character-set and C1 escape sequences"
    import cli_ansi_style as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "(Btext") to be "text"
    expect A.strip_ansi("\u009b31mred\u009b0m") to be "red"
    expect A.strip_ansi("\u009dtitle\u009cbottom") to be "bottom"
end

test "strip_ansi tolerates malformed and trailing escapes"
    import cli_ansi_style as A
    set esc to "\u001b"
    expect A.strip_ansi("before" + esc) to be "before"
    expect A.strip_ansi("before" + esc + "[") to be "before"
    expect A.strip_ansi("before" + esc + "[31") to be "before"
    expect A.strip_ansi(esc + "]unterminated") to be ""
end

test "visible_len counts characters rather than escape bytes"
    import cli_ansi_style as A
    set esc to "\u001b"
    expect A.visible_len("hello") to be 5
    expect A.visible_len(esc + "[31mhello" + esc + "[0m") to be 5
    expect A.visible_len("café") to be 4
    expect A.visible_len(A.bold("世界")) to be 2
    expect A.visible_len(A.colorize("", "red")) to be 0
end

test "visible_len matches plain length when no escapes are present"
    import cli_ansi_style as A
    set sample to "The quick brown fox"
    expect A.visible_len(sample) to be length(sample)
end

test "bold and colorize reject non-text input"
    import cli_ansi_style as A
    set caught to no
    try
A.bold(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.dim(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize(["x"], "red")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize rejects unknown, empty and out-of-range colors"
    import cli_ansi_style as A
    set caught to no
    try
A.colorize("x", "chartreuse")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", "")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", 256)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", 1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {r: 1, g: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize rejects malformed hexadecimal colors"
    import cli_ansi_style as A
    set caught to no
    try
A.colorize("x", "#12")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", "#gggggg")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "fg_rgb rejects missing, fractional and out-of-range channels"
    import cli_ansi_style as A
    set caught to no
    try
A.fg_rgb("x", 1, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", -1, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0, 0, 256)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0.5, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb(12, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "strip_ansi and visible_len reject non-text input"
    import cli_ansi_style as A
    set caught to no
    try
A.strip_ansi(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.visible_len(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
