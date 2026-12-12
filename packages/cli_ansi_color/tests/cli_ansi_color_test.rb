// Tests for the cli_ansi_color package.

test "colorize applies basic named foreground colours"
    import cli_ansi_color as A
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
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", " BRIGHT-RED ") to be esc + "[91mx" + reset
    expect A.colorize("x", "bright_red") to be esc + "[91mx" + reset
    expect A.colorize("x", "Bright Green") to be esc + "[92mx" + reset
    expect A.colorize("x", "grey") to be esc + "[90mx" + reset
    expect A.colorize("x", "gray") to be esc + "[90mx" + reset
    expect A.colorize("x", "purple") to be esc + "[35mx" + reset
    expect A.colorize("x", "aqua") to be esc + "[36mx" + reset
    expect A.colorize("x", "bright-white") to be esc + "[97mx" + reset
end

test "colorize accepts 256-colour indexes and truecolor values"
    import cli_ansi_color as A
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

test "colorize preserves empty and Unicode text"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("", "red") to be esc + "[31m" + reset
    expect A.colorize("café 世界", "cyan") to be esc + "[36mcafé 世界" + reset
end

test "style_bold wraps text in SGR code 1 and resets"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.style_bold("hello") to be esc + "[1mhello" + esc + "[0m"
    expect A.style_bold("") to be esc + "[1m" + esc + "[0m"
    expect A.bold("alias") to be A.style_bold("alias")
end

test "dim, reset and fg_rgb provide the companion styling surface"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.dim("quiet") to be esc + "[2mquiet" + reset
    expect A.reset() to be reset
    expect A.fg_rgb("x", 255, 128, 0) to be esc + "[38;2;255;128;0mx" + reset
    expect A.fg_rgb("x", [1, 2, 3]) to be esc + "[38;2;1;2;3mx" + reset
    expect A.fg_rgb("x", {r: 9, g: 8, b: 7}) to be esc + "[38;2;9;8;7mx" + reset
    expect A.fg_rgb("x", {red: 6, green: 5, blue: 4}) to be esc + "[38;2;6;5;4mx" + reset
    expect A.fg_rgb("x", "#010203") to be esc + "[38;2;1;2;3mx" + reset
end

test "hex_to_ansi converts shorthand and full hexadecimal colours"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.hex_to_ansi("#f00") to be esc + "[38;2;255;0;0m"
    expect A.hex_to_ansi("f00") to be esc + "[38;2;255;0;0m"
    expect A.hex_to_ansi("#00FF80") to be esc + "[38;2;0;255;128m"
    expect A.hex_to_ansi("0x0a0b0c") to be esc + "[38;2;10;11;12m"
    expect A.hex_to_ansi("#ffffff") to be esc + "[38;2;255;255;255m"
end

test "hex_to_ansi can emit a background SGR prefix"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.hex_to_ansi("#102030", yes) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "bg") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "background") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: yes}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: no}) to be esc + "[38;2;16;32;48m"
end

test "hex_to_ansi composes with reset and strip_ansi"
    import cli_ansi_color as A
    set reset to "\u001b[0m"
    set coloured to A.hex_to_ansi("#123456") + "body" + reset
    expect A.strip_ansi(coloured) to be "body"
end

test "strip_ansi removes SGR sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "[31mred" + esc + "[0m") to be "red"
    expect A.strip_ansi(esc + "[1;4;31mbold" + esc + "[0m") to be "bold"
    expect A.strip_ansi(A.style_bold(A.colorize("nested", "blue"))) to be "nested"
end

test "strip_ansi leaves plain text unchanged"
    import cli_ansi_color as A
    expect A.strip_ansi("") to be ""
    expect A.strip_ansi("plain text") to be "plain text"
    expect A.strip_ansi("café 世界") to be "café 世界"
    expect A.strip_ansi("tab\tnewline\n") to be "tab\tnewline\n"
end

test "strip_ansi removes CSI cursor and erase sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    set text to esc + "[2J" + esc + "[H" + "screen" + esc + "[10;20H" + esc + "[K"
    expect A.strip_ansi(text) to be "screen"
end

test "strip_ansi removes OSC hyperlinks terminated by ST or BEL"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    set st_link to esc + "]8;;https://example.com" + esc + "\\" + "link" + esc + "]8;;" + esc + "\\"
    set bel_link to esc + "]0;window title" + bel + "body"
    expect A.strip_ansi(st_link) to be "link"
    expect A.strip_ansi(bel_link) to be "body"
    expect A.strip_ansi("\u009dtitle" + bel + "body") to be "body"
end

test "strip_ansi removes SS3 escape sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "OPtext") to be "text"
    expect A.strip_ansi(esc + "OAtext") to be "text"
    expect A.strip_ansi("before" + esc + "O") to be "before"
    expect A.strip_ansi("\u008fPtext") to be "text"
    expect A.visible_len(esc + "OPtext") to be 4
end

test "strip_ansi ends non-OSC string controls only on ST"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    set st to esc + "\\"
    expect A.strip_ansi(esc + "Ppayload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi(esc + "Xpayload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi(esc + "^payload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi(esc + "_payload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi("\u0090payload" + bel + "leak\u009cvisible") to be "visible"
    expect A.strip_ansi("\u0098payload" + bel + "leak\u009cvisible") to be "visible"
    expect A.strip_ansi("\u009epayload" + bel + "leak\u009cvisible") to be "visible"
    expect A.strip_ansi("\u009fpayload" + bel + "leak\u009cvisible") to be "visible"
end

test "strip_ansi removes character-set and C1 escape sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "(Btext") to be "text"
    expect A.strip_ansi("\u009b31mred\u009b0m") to be "red"
    expect A.strip_ansi("\u009dtitle\u009cbottom") to be "bottom"
end

test "strip_ansi tolerates malformed and trailing escapes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi("before" + esc) to be "before"
    expect A.strip_ansi("before" + esc + "[") to be "before"
    expect A.strip_ansi("before" + esc + "[31") to be "before"
    expect A.strip_ansi(esc + "]unterminated") to be ""
end

test "visible_len counts characters rather than escape bytes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.visible_len("hello") to be 5
    expect A.visible_len(esc + "[31mhello" + esc + "[0m") to be 5
    expect A.visible_len("café") to be 4
    expect A.visible_len(A.style_bold("世界")) to be 2
    expect A.visible_len(A.colorize("", "red")) to be 0
end

test "supports_color honours FORCE_COLOR and NO_COLOR precedence"
    import cli_ansi_color as A
    expect A.supports_color({env: {FORCE_COLOR: "1"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: ""}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "0"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "false"}}) to be no
    expect A.supports_color({env: {NO_COLOR: "1"}}) to be no
    expect A.supports_color({env: {NO_COLOR: "anything"}}) to be no
    expect A.supports_color({env: {NO_COLOR: ""}}) to be no
    expect A.supports_color({env: {NO_COLOR: ""}, is_tty: yes}) to be yes
    expect A.supports_color({env: {NO_COLOR: "", TERM: "xterm-256color"}}) to be yes
    expect A.supports_color({env: {NO_COLOR: "0"}, is_tty: yes}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "1", NO_COLOR: "1"}}) to be yes
end

test "supports_color honours terminal environment hints"
    import cli_ansi_color as A
    expect A.supports_color({env: {TERM: "xterm-256color"}}) to be yes
    expect A.supports_color({env: {TERM: "screen"}}) to be yes
    expect A.supports_color({env: {TERM: "dumb"}}) to be no
    expect A.supports_color({env: {COLORTERM: "truecolor"}}) to be yes
    expect A.supports_color({env: {TERM_PROGRAM: "iTerm.app"}}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: "1"}}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: "0"}}) to be no
    expect A.supports_color({env: {CLICOLOR: "0"}}) to be no
end

test "supports_color honours explicit tty state and environment lists"
    import cli_ansi_color as A
    expect A.supports_color({env: {}, is_tty: no}) to be no
    expect A.supports_color({env: {}, is_tty: yes}) to be yes
    expect A.supports_color({env: {}, is_tty: "no"}) to be no
    expect A.supports_color({env: [{name: "TERM", value: "xterm"}], is_tty: no}) to be no
    expect A.supports_color({env: ["TERM=xterm"], is_tty: no}) to be no
    expect A.supports_color({env: {NO_COLOR: "1"}, is_tty: yes}) to be no
    expect A.supports_color({env: {TERM: "xterm"}, is_tty: yes}) to be yes
end

test "styling rejects non-text input"
    import cli_ansi_color as A
    set caught to no
    try
A.style_bold(42)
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

    set caught to no
    try
A.strip_ansi(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.visible_len(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize rejects unknown, empty and out-of-range colours"
    import cli_ansi_color as A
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

test "colorize and hex_to_ansi reject malformed hexadecimal colours"
    import cli_ansi_color as A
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

    set caught to no
    try
A.hex_to_ansi("#12345")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(123)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "hexadecimal colours reject combined # and 0x prefixes"
    import cli_ansi_color as A
    set caught to no
    try
A.hex_to_ansi("#0x123")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#0x123456")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", "#0x123")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", "#0x123")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "fg_rgb rejects missing, fractional and out-of-range channels"
    import cli_ansi_color as A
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

test "supports_color rejects invalid option types"
    import cli_ansi_color as A
    set caught to no
    try
A.supports_color("yes")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.supports_color({env: 42})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize supports 0x hexadecimal text and extended aliases"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", "0xabc") to be esc + "[38;2;170;187;204mx" + reset
    expect A.colorize("x", "0XFF8000") to be esc + "[38;2;255;128;0mx" + reset
    expect A.colorize("x", " light-red ") to be esc + "[91mx" + reset
    expect A.colorize("x", "LIGHT GREEN") to be esc + "[92mx" + reset
    expect A.colorize("x", "light_black") to be esc + "[90mx" + reset
    expect A.colorize("x", "light-cyan") to be esc + "[96mx" + reset
    expect A.colorize("x", "dark-grey") to be esc + "[90mx" + reset
end

test "colorize accepts palette and truecolor boundary values"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", 0) to be esc + "[38;5;0mx" + reset
    expect A.colorize("x", 255) to be esc + "[38;5;255mx" + reset
    expect A.colorize("x", [0, 0, 0]) to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", [255, 255, 255]) to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", {r: 0, g: 0, b: 0}) to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", {red: 255, green: 255, blue: 255}) to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", {hex: "#AbCdEf"}) to be esc + "[38;2;171;205;239mx" + reset
end

test "hex_to_ansi normalises prefixes whitespace and background options"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.hex_to_ansi("#AbC") to be esc + "[38;2;170;187;204m"
    expect A.hex_to_ansi("0XFF8000") to be esc + "[38;2;255;128;0m"
    expect A.hex_to_ansi(" #0a0B0c ") to be esc + "[38;2;10;11;12m"
    expect A.hex_to_ansi("#102030", " BACK ") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: "bg"}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: 1}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: 0}) to be esc + "[38;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: "no"}) to be esc + "[38;2;16;32;48m"
end

test "hex_to_ansi rejects a wide range of malformed values"
    import cli_ansi_color as A
    set caught to no
    try
A.hex_to_ansi("")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("0x")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("ff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#ffff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#ggg")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("##fff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(" 0x12345 ")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("-fff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("+fff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("0x12.3")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("0xABCG")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(12.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(yes)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize rejects malformed composite colour values"
    import cli_ansi_color as A
    set caught to no
    try
A.colorize("x", [1, 2, 3, 4])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", [])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {r: "1", g: 2, b: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {red: 1, green: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {hex: "#ggg"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {hex: 42})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", 1.2)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", yes)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "fg_rgb rejects malformed channel and record forms"
    import cli_ansi_color as A
    set caught to no
    try
A.fg_rgb("x", [0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", [0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", {r: 1, g: 2})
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

    set caught to no
    try
A.fg_rgb("x", {hex: "nope"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0, 0, 255.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "strip_ansi removes adjacent nested and repeated escapes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "[1m" + esc + "[31m" + esc + "[4mx" + esc + "[0m") to be "x"
    expect A.strip_ansi(esc + "[31m" + esc + "[0m") to be ""
    expect A.strip_ansi("a" + esc + "[31m" + esc + "[0m" + "b") to be "ab"
    expect A.strip_ansi("a" + esc + esc + "[31mb") to be "ab"
    expect A.strip_ansi(esc + "[31m" + A.style_bold("x") + esc + "[0m") to be "x"
end

test "strip_ansi aborts malformed CSI at control bytes and keeps text"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi("a" + esc + "[\u0001b") to be "a\u0001b"
    expect A.strip_ansi("a" + esc + "[12\nb") to be "a\nb"
    expect A.strip_ansi("a" + esc + "[31;") to be "a"
    expect A.strip_ansi("a" + esc + "[!p" + "b") to be "ab"
    expect A.strip_ansi("a" + esc + "O\u0001b") to be "a\u0001b"
end

test "strip_ansi removes C1 controls and standalone terminators"
    import cli_ansi_color as A
    expect A.strip_ansi("a\u009cb") to be "ab"
    expect A.strip_ansi("a\u0085b") to be "ab"
    expect A.strip_ansi("a\u0080b") to be "ab"
    expect A.strip_ansi("a\u008eb") to be "ab"
    expect A.strip_ansi("\u008fPtext") to be "text"
    expect A.strip_ansi("a\u009b1mred\u009b0m\u009cb") to be "aredb"
    expect A.strip_ansi("\u009dtitle\u009cbody") to be "body"
    expect A.strip_ansi("\u0090payload\u009cbody") to be "body"
end

test "strip_ansi removes every residual C1 control"
    import cli_ansi_color as A
    set c1_codes to [128, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 145, 146, 147, 148, 149, 150, 151, 153, 154, 156]
    for each code in c1_codes
        set control to bytes_text([194, code])
        expect A.strip_ansi("a" + control + "b") to be "ab"
        expect A.visible_len("a" + control + "b") to be 2
    end
end

test "strip_ansi removes every CSI final byte form"
    import cli_ansi_color as A
    set esc to "\u001b"
    set finals to "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
    set combined to ""
    set index to 0
    while index < length(finals)
        set combined to combined + esc + "[0" + text.slice(finals, index, 1)
        set index to index + 1
    end
    expect A.strip_ansi(combined) to be ""
    expect A.visible_len(combined) to be 0
end

test "strip_ansi removes legacy Linux-console double-bracket CSI forms"
    import cli_ansi_color as A
    expect A.strip_ansi("\u001b[[A") to be ""
    expect A.strip_ansi("\u001b[[E") to be ""
    expect A.strip_ansi("\u001b[[K") to be ""
    expect A.visible_len("\u001b[[A") to be 0
    expect A.strip_ansi("before\u001b[[Abetween\u001b[[Eafter") to be "beforebetweenafter"
    expect A.strip_ansi("\u009b[A") to be ""
    expect A.visible_len("\u009b[A") to be 0
    expect A.strip_ansi("before\u009b[Kafter") to be "beforeafter"
end

test "strip_ansi preserves controls unicode and is idempotent"
    import cli_ansi_color as A
    set esc to "\u001b"
    set sample to "line\ttab\r\nnul\u0000café 世界🙂"
    expect A.strip_ansi(sample) to be sample
    set decorated to A.style_bold(A.colorize("café 世界🙂", "bright-cyan"))
    set stripped to A.strip_ansi(decorated)
    expect stripped to be "café 世界🙂"
    expect A.strip_ansi(stripped) to be stripped
    expect A.visible_len(decorated) to be A.visible_len(stripped)
    set link to esc + "]8;;https://例え.example/路径" + esc + "\\" + "链接" + esc + "]8;;" + esc + "\\"
    expect A.strip_ansi(link) to be "链接"
end

test "visible_len counts code points and ignores only escape bytes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.visible_len("") to be 0
    expect A.visible_len("\n\t") to be 2
    expect A.visible_len("e\u0301") to be 2
    expect A.visible_len("🙂🙂") to be 2
    expect A.visible_len(esc + "[31m🙂" + esc + "[0m") to be 1
end

test "supports_color normalises whitespace and safe force switches"
    import cli_ansi_color as A
    expect A.supports_color({env: {TERM: " DUMB "}}) to be no
    expect A.supports_color({env: {TERM: " xterm-256color "}}) to be yes
    expect A.supports_color({env: {COLORTERM: " "}}) to be no
    expect A.supports_color({env: {TERM_PROGRAM: " "}}) to be no
    expect A.supports_color({env: {CLICOLOR_FORCE: " false "}}) to be no
    expect A.supports_color({env: {CLICOLOR_FORCE: " true "}}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: " no "}}) to be no
    expect A.supports_color({env: {CLICOLOR: " 0 "}}) to be no
    expect A.supports_color({env: {CLICOLOR: " false "}}) to be no
    expect A.supports_color({env: {CLICOLOR: " yes ", TERM: "xterm"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: " "}, is_tty: no}) to be no
    expect A.supports_color({env: {NO_COLOR: " "}, is_tty: yes}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: " "}, is_tty: no}) to be no
    expect A.supports_color({env: {FORCE_COLOR: " ", NO_COLOR: "1"}, is_tty: yes}) to be no
end

test "supports_color accepts numeric switches and environment forms"
    import cli_ansi_color as A
    expect A.supports_color({env: {FORCE_COLOR: 1}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: 0}}) to be no
    expect A.supports_color({env: {}, is_tty: 1}) to be yes
    expect A.supports_color({env: {}, is_tty: 0}) to be no
    expect A.supports_color({env: [{name: "FORCE_COLOR", value: "1"}, {name: "NO_COLOR", value: "1"}]}) to be yes
    expect A.supports_color({env: ["NO_COLOR=1", "FORCE_COLOR=1"]}) to be yes
    expect A.supports_color({env: [{name: "TERM", value: "dumb"}], is_tty: yes}) to be no
    expect A.supports_color({env: ["=bad", "TERM=xterm"]}) to be yes
    expect A.supports_color({env: [42, "TERM=xterm"]}) to be yes
end

test "styling round-trips through strip_ansi for varied inputs"
    import cli_ansi_color as A
    set samples to ["", "plain", "café", "世界", "🙂", "line\nbreak", "\u001b[31minside\u001b[0m"]
    for each sample in samples
        set decorated to A.colorize(sample, "bright-magenta")
        expect A.strip_ansi(decorated) to be A.strip_ansi(sample)
    end
end

test "palette styling stress round-trips all indexes"
    import cli_ansi_color as A
    set all_ok to yes
    set index to 0
    while index < 256
        set decorated to A.colorize("x", index)
        if A.strip_ansi(decorated) is not "x" then
            set all_ok to no
        end
        set index to index + 1
    end
    expect all_ok to be yes
end

test "megabyte inputs strip in linear time without quadratic blowup"
    import cli_ansi_color as A
    set esc to "\u001b"
    set unit to "The quick brown fox jumps over the lazy dog. "
    set parts to []
    set index to 0
    while index < 24000
        set parts to push(parts, unit)
        set index to index + 1
    end
    set big to text.join(parts, "")
    set started to time.now()
    set stripped to A.strip_ansi(big)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect length(big) >= 1000000 to be yes
    expect stripped to be big
    expect A.visible_len(big) to be length(big)
    expect elapsed < 15 to be yes

    set osc_parts to []
    set index to 0
    while index < 24000
        set osc_parts to push(osc_parts, unit)
        set index to index + 1
    end
    set unterminated to esc + "]" + text.join(osc_parts, "")
    set started to time.now()
    set removed to A.strip_ansi(unterminated)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect removed to be ""
    expect elapsed < 15 to be yes
end

test "large repeated styled and malformed inputs strip cleanly"
    import cli_ansi_color as A
    set esc to "\u001b"
    set piece to A.colorize("世界", "bright-green") + " "
    set expected to "世界 "
    set big to ""
    set expected_big to ""
    set index to 0
    while index < 300
        set big to big + piece
        set expected_big to expected_big + expected
        set index to index + 1
    end
    expect A.strip_ansi(big) to be expected_big
    expect A.visible_len(big) to be length(expected_big)

    set junk to ""
    set index to 0
    while index < 200
        set junk to junk + esc + "[" + to_text(index) + "m" + esc + "[?25l" + esc + "]8;;https://example.com" + esc + "\\"
        set index to index + 1
    end
    set junk to junk + A.style_bold("done")
    expect A.strip_ansi(junk) to be "done"
end

test "every named colour and separator alias emits the documented SGR code"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    set expected to {
        black: 30, red: 31, green: 32, yellow: 33, blue: 34,
        magenta: 35, purple: 35, cyan: 36, aqua: 36, white: 37,
        default: 39, gray: 90, grey: 90, dark_gray: 90, dark_grey: 90,
        bright_black: 90, bright_red: 91, bright_green: 92,
        bright_yellow: 93, bright_blue: 94, bright_magenta: 95,
        bright_purple: 95, bright_cyan: 96, bright_white: 97,
        light_black: 90, light_red: 91, light_green: 92,
        light_yellow: 93, light_blue: 94, light_magenta: 95,
        light_purple: 95, light_cyan: 96, light_white: 97
    }
    for each name in keys(expected)
        set code to collections.field(expected, name)
        set want to esc + "[" + to_text(code) + "mx" + reset
        expect A.colorize("x", name) to be want
        expect A.colorize("x", " " + text.uppercase(name) + " ") to be want
        set dashed to text.replace(name, "_", "-")
        if dashed is not name then
            expect A.colorize("x", dashed) to be want
        end
        expect A.strip_ansi(A.colorize("body", name)) to be "body"
    end
end

test "hexadecimal parsing accepts every canonical, prefixed and cased form"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", "#000") to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", "#fff") to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", "#FFF") to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", "0x000") to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", "0XfFf") to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", "  #AbCdEf  ") to be esc + "[38;2;171;205;239mx" + reset
    expect A.hex_to_ansi("abcdef") to be esc + "[38;2;171;205;239m"
    expect A.hex_to_ansi("ABCDEF") to be esc + "[38;2;171;205;239m"
    expect A.hex_to_ansi(" #0A0b0C ") to be esc + "[38;2;10;11;12m"
    expect A.hex_to_ansi("#AbCdEf") to be esc + "[38;2;171;205;239m"
end

test "hexadecimal parsing rejects structurally invalid forms without crashing"
    import cli_ansi_color as A
    set bads to ["#ab", "#abcd", "#abcde", "#abcdef0", "#abcdef00", "#1234567", "0x1234567", "0x0", "0x", "##abc", "0x0xabc", "0x#abc", "# 123", "#1 23", "0x1 23", "0x_123", "#\tfff", "0x\nfff", "#-abc", "#+abc", "0x-abc", "0x+abc", "#１２３", "0x１２３"]
    for each bad in bads
        set caught to no
        try
            A.hex_to_ansi(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end

test "colorize rejects every malformed composite colour value"
    import cli_ansi_color as A
    set bads to [nothing, yes, no, [], {}, [1, 2], [1, 2, 3, 4], [1, 2, "3"], ["1", 2, 3], [1.5, 2, 3], [-1, 0, 0], [0, 0, 256], {r: 1, g: 2}, {red: 1, green: 2}, {r: "1", g: 2, b: 3}, {r: 1.5, g: 2, b: 3}, {r: 256, g: 0, b: 0}, {hex: ""}, {hex: "#ffff"}, {hex: "#ggg"}, {hex: yes}, 1.2, -1, 256, 1000]
    for each bad in bads
        set caught to no
        try
            A.colorize("x", bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end

test "colorize gives RGB record fields precedence and accepts hex records"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", {r: 1, g: 2, b: 3, hex: "#fff"}) to be esc + "[38;2;1;2;3mx" + reset
    expect A.colorize("x", {red: 4, green: 5, blue: 6, hex: "#fff"}) to be esc + "[38;2;4;5;6mx" + reset
    expect A.colorize("x", {hex: " 0XAbC "}) to be esc + "[38;2;170;187;204mx" + reset
    expect A.colorize("x", {r: 0.0, g: 1.0, b: 2.0}) to be esc + "[38;2;0;1;2mx" + reset
end

test "fg_rgb accepts boundaries and all documented input forms"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.fg_rgb("x", 0, 0, 0) to be esc + "[38;2;0;0;0mx" + reset
    expect A.fg_rgb("x", 255, 255, 255) to be esc + "[38;2;255;255;255mx" + reset
    expect A.fg_rgb("x", [0, 128, 255]) to be esc + "[38;2;0;128;255mx" + reset
    expect A.fg_rgb("x", {r: 10, g: 20, b: 30}) to be esc + "[38;2;10;20;30mx" + reset
    expect A.fg_rgb("x", {red: 3, green: 2, blue: 1}) to be esc + "[38;2;3;2;1mx" + reset
    expect A.fg_rgb("x", {hex: "#0A141E"}) to be esc + "[38;2;10;20;30mx" + reset
    expect A.fg_rgb("x", "000") to be esc + "[38;2;0;0;0mx" + reset
    expect A.fg_rgb("x", "#FFFFFF") to be esc + "[38;2;255;255;255mx" + reset
    expect A.fg_rgb("x", 0.0, 1.0, 2.0) to be esc + "[38;2;0;1;2mx" + reset
end

test "fg_rgb rejects malformed channels in every position and form"
    import cli_ansi_color as A
    set bads to [yes, no, nothing, "1", "0x12345", "", [], [0], [0, 0, 256], [0, 0, -1], [0, 0, 1.5], [0, 0, "3"], [0, 0, nothing], {r: 0, g: 0, b: 256}, {r: 0, g: 0, b: 1.5}, {r: 0, g: 0, b: "3"}, {r: 0, g: 0}, {red: 0, green: 0}, {hex: ""}, {hex: "#fff0"}, {hex: 42}]
    for each bad in bads
        set caught to no
        try
            A.fg_rgb("x", bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end

test "hex_to_ansi accepts explicit foreground and background switches"
    import cli_ansi_color as A
    set esc to "\u001b"
    set fg to esc + "[38;2;16;32;48m"
    set bg to esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "fg") to be fg
    expect A.hex_to_ansi("#102030", "foreground") to be fg
    expect A.hex_to_ansi("#102030", "front") to be fg
    expect A.hex_to_ansi("#102030", "no") to be fg
    expect A.hex_to_ansi("#102030", "false") to be fg
    expect A.hex_to_ansi("#102030", "0") to be fg
    expect A.hex_to_ansi("#102030", "off") to be fg
    expect A.hex_to_ansi("#102030", no) to be fg
    expect A.hex_to_ansi("#102030", 0) to be fg
    expect A.hex_to_ansi("#102030", "yes") to be bg
    expect A.hex_to_ansi("#102030", "true") to be bg
    expect A.hex_to_ansi("#102030", "on") to be bg
    expect A.hex_to_ansi("#102030", "1") to be bg
    expect A.hex_to_ansi("#102030", yes) to be bg
    expect A.hex_to_ansi("#102030", 1) to be bg
    expect A.hex_to_ansi("#102030", {background: "true"}) to be bg
    expect A.hex_to_ansi("#102030", {background: {background: "bg"}}) to be bg
end

test "hex_to_ansi rejects malformed background options"
    import cli_ansi_color as A
    set bads to ["", " ", "sideways", [], [yes], 2, -1, 0.5, {background: ""}, {background: " "}, {background: "maybe"}, {background: []}, {background: 2}, {background: 0.5}]
    for each bad in bads
        set caught to no
        try
            A.hex_to_ansi("#102030", bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end

test "strip_ansi removes every CSI parameter and intermediate byte combination"
    import cli_ansi_color as A
    set esc to "\u001b"
    set parameter_sequences to ""
    set code to 48
    while code <= 63
        set parameter_sequences to parameter_sequences + esc + "[" + bytes_text([code]) + "m"
        set code to code + 1
    end
    set intermediate_sequences to ""
    set code to 32
    while code <= 47
        set intermediate_sequences to intermediate_sequences + esc + "[" + bytes_text([code]) + "m"
        set code to code + 1
    end
    expect A.strip_ansi("A" + parameter_sequences + "B") to be "AB"
    expect A.strip_ansi("A" + intermediate_sequences + "B") to be "AB"
    expect A.visible_len("A" + parameter_sequences + intermediate_sequences + "B") to be 2
end

test "strip_ansi removes every two-character ESC final byte"
    import cli_ansi_color as A
    set esc to "\u001b"
    set code to 48
    while code <= 126
        expect A.strip_ansi(esc + bytes_text([code])) to be ""
        expect A.strip_ansi("A" + esc + bytes_text([code])) to be "A"
        set code to code + 1
    end
end

test "strip_ansi cancels control strings at CAN and SUB and resumes text"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi("a\u0018b\u001ab") to be "a\u0018b\u001ab"
    expect A.strip_ansi("a" + esc + "]title" + "\u0018" + "body") to be "a\u0018body"
    expect A.strip_ansi("a" + esc + "Ppayload" + "\u001a" + "body") to be "a\u001abody"
    expect A.strip_ansi("a" + esc + "]title" + "\u0018" + esc + "[31mred" + esc + "[0m") to be "a\u0018red"
    expect A.strip_ansi("a" + esc + "[31" + "\u0018" + "mb") to be "a\u0018mb"
    expect A.strip_ansi("a" + esc + "[31" + "\u001a" + "mb") to be "a\u001amb"
    expect A.strip_ansi("a" + esc + "O" + "\u0018" + "b") to be "a\u0018b"
end

test "strip_ansi keeps non-ST escapes inside control strings opaque"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi("a" + esc + "]title" + esc + "Qmore" + esc + "\\" + "b") to be "ab"
    expect A.strip_ansi("a" + esc + "Ppayload" + esc + "Qmore" + esc + "\\" + "b") to be "ab"
    expect A.strip_ansi("a" + esc + "]title" + esc) to be "a"
end

test "visible_len counts code points across combining marks and emoji"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    expect A.visible_len(esc + "[31me\u0301" + esc + "[0m") to be 2
    expect A.visible_len("👨‍👩‍👧‍👦") to be 7
    expect A.visible_len("🇺🇸") to be 2
    expect A.visible_len("👍🏽") to be 2
    expect A.visible_len(esc + "]0;title" + bel) to be 0
    expect A.visible_len(esc + "Ppayload" + esc + "\\") to be 0
end

test "strip_ansi keeps plain CAN SUB and NUL controls intact"
    import cli_ansi_color as A
    set sample to "a\u0000b\u0018c\u001ad\u007fe"
    expect A.strip_ansi(sample) to be sample
    expect A.visible_len(sample) to be length(sample)
end

test "strip_ansi crosses chunk boundaries without losing or duplicating bytes"
    import cli_ansi_color as A
    set esc to "\u001b"
    set unit_parts to []
    set unit_index to 0
    while unit_index < 1000
        set unit_parts to push(unit_parts, "a")
        set unit_index to unit_index + 1
    end
    set unit to text.join(unit_parts, "")
    set chunks to []
    set index to 0
    while index < 249
        set chunks to push(chunks, unit)
        set index to index + 1
    end
    set prefix to text.join(chunks, "") + text.slice(unit, 0, 999)
    set exact to text.join(chunks, "") + unit
    expect length(prefix) to be 249999
    expect length(exact) to be 250000
    expect A.strip_ansi(exact) to be exact
    expect A.strip_ansi(exact + "a") to be exact + "a"
    expect A.strip_ansi(prefix + esc + "[31m" + "b") to be prefix + "b"
    expect A.strip_ansi(prefix + esc + "]0;t" + esc + "\\" + "b") to be prefix + "b"
    expect A.strip_ansi(prefix + "\u009b31m" + "b") to be prefix + "b"
    expect A.strip_ansi(prefix + esc + "[31") to be prefix
    expect A.strip_ansi(prefix + esc + "]x") to be prefix
    expect A.strip_ansi(prefix + esc + "Ppayload") to be prefix
    expect A.strip_ansi(exact + esc + "[31mb" + esc + "[0m") to be exact + "b"
    expect A.visible_len(prefix + esc + "[31m" + "b" + esc + "[0m") to be length(prefix) + 1
end

test "strip_ansi handles large mixed styled malformed and truncated inputs"
    import cli_ansi_color as A
    set esc to "\u001b"
    set styled_parts to []
    set junk_parts to []
    set expected_parts to []
    set index to 0
    while index < 5000
        set styled_parts to push(styled_parts, A.colorize("世界", "bright-green") + " ")
        set junk_parts to push(junk_parts, esc + "[38;5;196m" + esc + "[?25l" + esc + "]8;;https://example.com" + esc + "\\")
        set expected_parts to push(expected_parts, "世界 ")
        set index to index + 1
    end
    set big to text.join(styled_parts, "") + text.join(junk_parts, "") + A.style_bold("done")
    set expected to text.join(expected_parts, "") + "done"
    set started to time.now()
    set stripped to A.strip_ansi(big)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect length(big) > 250000 to be yes
    expect stripped to be expected
    expect A.visible_len(big) to be length(expected)
    expect A.strip_ansi(stripped) to be expected
    expect elapsed < 20 to be yes
end

test "supports_color resolves environment variable names case-insensitively"
    import cli_ansi_color as A
    expect A.supports_color({env: {term: "xterm"}}) to be yes
    expect A.supports_color({env: {Term: "dumb"}}) to be no
    expect A.supports_color({env: {tErM: "screen"}}) to be yes
    expect A.supports_color({env: {no_color: "1", term: "xterm"}}) to be no
    expect A.supports_color({env: {force_color: "1", no_color: "1"}}) to be yes
    expect A.supports_color({env: {clicolor_force: "1", term: "dumb"}}) to be yes
    expect A.supports_color({env: {clicolor: "0", term: "xterm"}}) to be no
    expect A.supports_color({env: {colorterm: "truecolor"}}) to be yes
    expect A.supports_color({env: {term_program: "iTerm.app"}}) to be yes
    expect A.supports_color({env: ["term=xterm"]}) to be yes
    expect A.supports_color({env: ["No_Color=1", "term=xterm"]}) to be no
    expect A.supports_color({env: ["FORCE_color=1", "NO_color=1"]}) to be yes
    expect A.supports_color({env: [{name: "term", value: "xterm"}]}) to be yes
    expect A.supports_color({env: [{name: "Force_Color", value: "1"}]}) to be yes
end

test "supports_color applies documented switch precedence"
    import cli_ansi_color as A
    expect A.supports_color({env: {FORCE_COLOR: "1", NO_COLOR: "1", CLICOLOR: "0", TERM: "dumb"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "0", NO_COLOR: "", TERM: "xterm"}}) to be no
    expect A.supports_color({env: {NO_COLOR: "1", CLICOLOR_FORCE: "1"}}) to be no
    expect A.supports_color({env: {CLICOLOR_FORCE: "1", TERM: "dumb"}}) to be yes
    expect A.supports_color({env: {TERM: "dumb", COLORTERM: "truecolor"}}) to be no
    expect A.supports_color({env: {COLORTERM: "truecolor"}, is_tty: no}) to be no
    expect A.supports_color({env: {CLICOLOR: "0", TERM: "xterm"}}) to be no
    expect A.supports_color({env: {CLICOLOR: "yes", TERM: "dumb"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "2"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "3"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "on"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "off"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "FALSE"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: " TRUE "}}) to be yes
end

test "supports_color handles equals signs and missing values in env lists"
    import cli_ansi_color as A
    expect A.supports_color({env: ["TERM=xterm=256"]}) to be yes
    expect A.supports_color({env: ["NO_COLOR=a=b"]}) to be no
    expect A.supports_color({env: ["TERM="], is_tty: no}) to be no
    expect A.supports_color({env: ["TERM="], is_tty: yes}) to be yes
    expect A.supports_color({env: ["=bad", "TERM=xterm"]}) to be yes
    expect A.supports_color({env: [{name: "NO_COLOR"}, {name: "TERM", value: "xterm"}]}) to be yes
    expect A.supports_color({env: [{value: "ignored"}, "TERM=xterm"]}) to be yes
    expect A.supports_color({env: [42, yes, {name: "TERM", value: "xterm"}]}) to be yes
end

test "supports_color rejects malformed option containers"
    import cli_ansi_color as A
    set bad_configs to [1, 1.5, yes, no, "TERM=xterm", []]
    for each bad in bad_configs
        set caught to no
        try
            A.supports_color(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_envs to [nothing, 1, 1.5, yes, no, "TERM=xterm"]
    for each bad in bad_envs
        set caught to no
        try
            A.supports_color({env: bad})
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end

test "styling stripping and measuring reject non-text values across the surface"
    import cli_ansi_color as A
    set bad_values to [nothing, yes, no, 1, 1.5, [], {}, ["x"], {a: 1}]
    for each bad in bad_values
        set caught to no
        try
            A.style_bold(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes

        set caught to no
        try
            A.bold(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes

        set caught to no
        try
            A.dim(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes

        set caught to no
        try
            A.colorize(bad, "red")
        catch problem
            set caught to yes
        end
        expect caught to be yes

        set caught to no
        try
            A.strip_ansi(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes

        set caught to no
        try
            A.visible_len(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end

test "complex nesting is stripped once and remains idempotent"
    import cli_ansi_color as A
    set esc to "\u001b"
    set complex to esc + "[1;4;38;5;196m" + "A" + esc + "[0m" + esc + "]8;;https://example.com" + esc + "\\" + "link" + esc + "]8;;" + esc + "\\" + esc + "Pdata" + esc + "\\"
    expect A.strip_ansi(complex) to be "Alink"
    expect A.strip_ansi(A.strip_ansi(complex)) to be "Alink"
    expect A.visible_len(complex) to be 5
end

test "reset and prefixes compose without leaking style state"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.reset() to be reset
    expect A.hex_to_ansi("#010203") + "body" + A.reset() to be esc + "[38;2;1;2;3m" + "body" + reset
    expect A.hex_to_ansi("#010203", yes) + "body" + A.reset() to be esc + "[48;2;1;2;3m" + "body" + reset
    expect A.strip_ansi(A.hex_to_ansi("#010203", yes) + A.colorize("body", "red") + A.reset()) to be "body"
end

