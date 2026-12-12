// Tests for the cli_esc_seq package.
test "strip_ansi removes SGR colour and style sequences"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    expect E.strip_ansi(esc + "[31mred" + esc + "[0m") to be "red"
    expect E.strip_ansi(esc + "[1;4;31mbold" + esc + "[0m") to be "bold"
    expect E.strip_ansi(esc + "[38;2;255;128;0mtruecolor" + esc + "[0m") to be "truecolor"
    expect E.strip_ansi(esc + "[48;5;196mblock" + esc + "[m") to be "block"
    expect E.strip_ansi(esc + "[31mred " + esc + "[32mgreen" + esc + "[0m") to be "red green"
end
test "strip_ansi leaves plain, empty and Unicode text unchanged"
    import cli_esc_seq to E
    expect E.strip_ansi("") to be ""
    expect E.strip_ansi("plain text") to be "plain text"
    expect E.strip_ansi("café 世界") to be "café 世界"
    expect E.strip_ansi("line one\nline two\ttabbed") to be "line one\nline two\ttabbed"
end
test "strip_ansi preserves C0 controls and Unicode after a malformed ESC"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set bel to bytes_text([7])
    expect E.strip_ansi("a" + esc + "\n" + "b") to be "a\nb"
    expect E.strip_ansi("a" + esc + "\t" + "b") to be "a\tb"
    expect E.strip_ansi("a" + esc + "\r" + "b") to be "a\rb"
    expect E.strip_ansi("a" + esc + bel + "b") to be "a" + bel + "b"
    expect E.strip_ansi("a" + esc + "é" + "b") to be "aéb"
    expect E.strip_ansi("a" + esc + "世" + "b") to be "a世b"
    expect E.strip_ansi("a" + esc + "(" + "\n" + "b") to be "a\nb"
    expect E.strip_ansi("a" + esc + "(" + "B" + "b") to be "ab"
end
test "split_ansi keeps the character after a malformed ESC as text"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    expect E.split_ansi("a" + esc + "\n" + "b") to be ["a", esc, "\nb"]
    expect E.split_ansi("a" + esc + "(" + "\n" + "b") to be ["a", esc + "(", "\nb"]
end
test "strip_ansi removes CSI cursor and erase commands"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set sample to esc + "[2J" + esc + "[H" + "screen" + esc + "[10;20H" + esc + "[K" + esc + "[?25l"
    expect E.strip_ansi(sample) to be "screen"
    expect E.strip_ansi(esc + "[1Aup" + esc + "[2Bdown") to be "updown"
end
test "strip_ansi removes SS3 sequences from ESC O and C1 U+008F"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set c1_ss3 to bytes_text([194, 143])
    expect E.strip_ansi("x" + esc + "OA" + "y") to be "xy"
    expect E.strip_ansi("x" + esc + "OP" + "y") to be "xy"
    expect E.strip_ansi("x" + c1_ss3 + "Ay") to be "xy"
    expect E.ansi_length("x" + esc + "OA" + "y") to be 2
    expect E.ansi_length("x" + c1_ss3 + "Ay") to be 2
    expect E.has_ansi(c1_ss3 + "A") to be yes
    expect E.strip_ansi("a" + esc + "O" + "\n" + "b") to be "a\nb"
    expect E.strip_ansi("a" + c1_ss3 + "\nb") to be "a\nb"
end
test "strip_ansi removes OSC hyperlinks and titles terminated by ST or BEL"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set bel to bytes_text([7])
    set st_link to esc + "]8;;https://example.com" + esc + "\\" + "link" + esc + "]8;;" + esc + "\\"
    set bel_link to esc + "]0;window title" + bel + "body"
    set osc_title to esc + "]2;terminal" + bel + "after"
    expect E.strip_ansi(st_link) to be "link"
    expect E.strip_ansi(bel_link) to be "body"
    expect E.strip_ansi(osc_title) to be "after"
end
test "strip_ansi removes DCS and other string controls"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set dcs to esc + "P1;2|payload" + esc + "\\" + "tail"
    set sos to esc + "Xignored" + esc + "\\" + "after"
    set pm to esc + "^private" + esc + "\\" + "done"
    set apc to esc + "_app" + esc + "\\" + "end"
    expect E.strip_ansi(dcs) to be "tail"
    expect E.strip_ansi(sos) to be "after"
    expect E.strip_ansi(pm) to be "done"
    expect E.strip_ansi(apc) to be "end"
end
test "only OSC string controls may be terminated by BEL"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set bel to bytes_text([7])
    set c1_st to bytes_text([194, 156])
    set st to esc + "\\"
    expect E.strip_ansi(esc + "Ppay" + bel + "LEAK" + st + "z") to be "z"
    expect E.strip_ansi(esc + "Xpay" + bel + "LEAK" + st + "z") to be "z"
    expect E.strip_ansi(esc + "^pay" + bel + "LEAK" + st + "z") to be "z"
    expect E.strip_ansi(esc + "_pay" + bel + "LEAK" + st + "z") to be "z"
    expect E.strip_ansi(bytes_text([194, 144]) + "pay" + bel + "LEAK" + c1_st + "z") to be "z"
    expect E.strip_ansi(bytes_text([194, 152]) + "pay" + bel + "LEAK" + c1_st + "z") to be "z"
    expect E.strip_ansi(bytes_text([194, 158]) + "pay" + bel + "LEAK" + c1_st + "z") to be "z"
    expect E.strip_ansi(bytes_text([194, 159]) + "pay" + bel + "LEAK" + c1_st + "z") to be "z"
    expect E.strip_ansi(esc + "]0;title" + bel + "body") to be "body"
    expect E.strip_ansi(bytes_text([194, 157]) + "title" + bel + "body") to be "body"
end
test "strip_ansi honours C1 escape forms and character-set designations"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set c1_csi to bytes_text([194, 155])
    set c1_st to bytes_text([194, 156])
    expect E.strip_ansi(esc + "(Btext") to be "text"
    expect E.strip_ansi(esc + ")0graphics") to be "graphics"
    expect E.strip_ansi(c1_csi + "31mred" + c1_csi + "0m") to be "red"
    expect E.strip_ansi(bytes_text([194, 157]) + "title" + c1_st + "bottom") to be "bottom"
    expect E.strip_ansi(bytes_text([194, 144]) + "payload" + c1_st + "done") to be "done"
end
test "strip_ansi removes every residual C1 control and has_ansi detects it"
    import cli_esc_seq to E
    set single_control_bytes to [128, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 145, 146, 147, 148, 149, 150, 151, 153, 154, 156]
    for each byte in single_control_bytes
        set control to bytes_text([194, byte])
        expect E.strip_ansi("a" + control + "b") to be "ab"
        expect E.has_ansi("a" + control + "b") to be yes
    end
    set c1_st to bytes_text([194, 156])
    set c1_csi to bytes_text([194, 155])
    expect E.strip_ansi(bytes_text([194, 152]) + "sos" + c1_st + "after") to be "after"
    expect E.strip_ansi(bytes_text([194, 158]) + "pm" + c1_st + "after") to be "after"
    expect E.strip_ansi(bytes_text([194, 159]) + "apc" + c1_st + "after") to be "after"
    expect E.strip_ansi(c1_csi + "31mred" + c1_csi + "0m") to be "red"
    expect E.strip_ansi("a" + c1_st + "b") to be "ab"
    expect E.has_ansi("a" + c1_st + "b") to be yes
end
test "strip_ansi removes private-mode, intermediate and colon-parameter CSI"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    expect E.strip_ansi(esc + "[?1049h" + "alt" + esc + "[?1049l") to be "alt"
    expect E.strip_ansi(esc + "[>0c" + "da") to be "da"
    expect E.strip_ansi(esc + "[1 q" + "cursor") to be "cursor"
    expect E.strip_ansi(esc + "[1;2$p" + "mode") to be "mode"
    expect E.strip_ansi(esc + "[2@" + "insert" + esc + "[1~") to be "insert"
    expect E.strip_ansi(esc + "[38:2::255:0:0mtrue" + esc + "[0m") to be "true"
    expect E.strip_ansi(esc + "[38:5:196mred" + esc + "[0m") to be "red"
    expect E.ansi_length(esc + "[?25l" + "spun" + esc + "[?25h") to be 4
end
test "strip_ansi removes character-set and two-character escapes"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set sample to esc + "%G" + esc + "#8" + esc + "*0" + esc + "+A"
    set sample to sample + esc + "7" + "a" + esc + "8" + "b" + esc + "=" + "c" + esc + ">" + "d"
    set sample to sample + esc + "D" + "e" + esc + "E" + "f" + esc + "M" + "g" + esc + "c" + "h" + esc + "\\" + "i"
    expect E.strip_ansi(sample) to be "abcdefghi"
    expect E.has_ansi(sample) to be yes
    expect E.ansi_length(sample) to be 9
end
test "strip_ansi distinguishes C1 controls from Latin-1 text"
    import cli_esc_seq to E
    set c1_nel to bytes_text([194, 133])
    expect E.strip_ansi("a" + c1_nel + "b") to be "ab"
    expect E.strip_ansi("a\u00a0b\u00bfc") to be "a\u00a0b\u00bfc"
    expect E.has_ansi("a" + c1_nel + "b") to be yes
    expect E.has_ansi("a\u00a0b\u00bfc") to be no
    expect E.ansi_length("\u00a0\u00bf\u00e9") to be 3
end
test "split_ansi groups adjacent escapes and preserves surrounding Unicode"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set sample to "é" + esc + "[1m" + esc + "[31m" + "世" + esc + "[0m" + "界"
    expect E.split_ansi(sample) to be ["é", esc + "[1m" + esc + "[31m", "世", esc + "[0m", "界"]
    expect E.split_ansi(esc + "[1m" + esc + "[0m") to be ["", esc + "[1m" + esc + "[0m", ""]
    expect text.join(E.split_ansi(sample), "") to be sample
end
test "OSC hyperlinks with parameters are removed in both ST and C1 forms"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set bel to bytes_text([7])
    set c1_osc to bytes_text([194, 157])
    set c1_st to bytes_text([194, 156])
    expect E.strip_ansi(esc + "]8;id=abc;https://example.com" + esc + "\\link" + esc + "]8;;" + esc + "\\") to be "link"
    expect E.strip_ansi(esc + "]8;id=abc;https://example.com" + bel + "link" + esc + "]8;;" + bel) to be "link"
    expect E.strip_ansi(c1_osc + "8;id=abc;https://example.com" + c1_st + "link" + c1_osc + "8;;" + c1_st) to be "link"
    expect E.has_ansi(esc + "]8;;https://example.com" + bel + "x") to be yes
end
test "strip_ansi tolerates malformed and trailing escapes"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    expect E.strip_ansi("before" + esc) to be "before"
    expect E.strip_ansi("before" + esc + "[") to be "before"
    expect E.strip_ansi("before" + esc + "[31") to be "before"
    expect E.strip_ansi(esc + "]unterminated") to be ""
    expect E.strip_ansi("a" + esc + "[;?31m" + "b") to be "ab"
end
test "has_ansi detects escape families without altering text"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set bel to bytes_text([7])
    expect E.has_ansi("") to be no
    expect E.has_ansi("plain text") to be no
    expect E.has_ansi("café 世界") to be no
    expect E.has_ansi(esc + "[31mred" + esc + "[0m") to be yes
    expect E.has_ansi(esc + "]0;title" + bel) to be yes
    expect E.has_ansi(bytes_text([194, 155]) + "31mred") to be yes
    expect E.has_ansi(bytes_text([194, 157]) + "title" + bytes_text([194, 156])) to be yes
    expect E.has_ansi("before" + esc) to be yes
end
test "split_ansi returns a single text token when no escapes are present"
    import cli_esc_seq to E
    expect E.split_ansi("") to be [""]
    expect E.split_ansi("plain text") to be ["plain text"]
    expect E.split_ansi("café 世界") to be ["café 世界"]
end
test "split_ansi alternates text and escape tokens"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set sample to esc + "[31mred" + esc + "[0m"
    expect E.split_ansi(sample) to be ["", esc + "[31m", "red", esc + "[0m", ""]
    set mixed to "before " + esc + "[1mbold" + esc + "[0m after"
    expect E.split_ansi(mixed) to be ["before ", esc + "[1m", "bold", esc + "[0m", " after"]
end
test "split_ansi supplies empty leading and trailing text tokens"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    expect E.split_ansi(esc + "[31mred") to be ["", esc + "[31m", "red"]
    expect E.split_ansi("red" + esc + "[0m") to be ["red", esc + "[0m", ""]
    expect E.split_ansi(esc + "[31m") to be ["", esc + "[31m", ""]
end
test "split_ansi groups consecutive escape sequences into one token"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set sample to esc + "[1m" + esc + "[31mred" + esc + "[0m"
    expect E.split_ansi(sample) to be ["", esc + "[1m" + esc + "[31m", "red", esc + "[0m", ""]
end
test "split_ansi round-trips text and handles OSC and C1 sequences"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set bel to bytes_text([7])
    set link to esc + "]8;;https://example.com" + esc + "\\" + "link" + esc + "]8;;" + esc + "\\"
    set c1 to bytes_text([194, 155]) + "31mred" + bytes_text([194, 155]) + "0m"
    expect text.join(E.split_ansi(link), "") to be link
    expect text.join(E.split_ansi(c1), "") to be c1
    expect E.split_ansi(esc + "]0;title" + bel + "body") to be ["", esc + "]0;title" + bel, "body"]
end
test "ansi_length counts visible characters rather than escape bytes"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    expect E.ansi_length("") to be 0
    expect E.ansi_length("hello") to be 5
    expect E.ansi_length(esc + "[31mhello" + esc + "[0m") to be 5
    expect E.ansi_length("café") to be 4
    expect E.ansi_length(esc + "[1m世界" + esc + "[0m") to be 2
    expect E.ansi_length(esc + "[31m" + esc + "[0m") to be 0
end
test "ansi_length counts Redblue characters, not graphemes or terminal columns"
    import cli_esc_seq to E
    expect E.ansi_length("e" + bytes_text([204, 129])) to be 2
    expect E.ansi_length("😀") to be 1
    expect E.ansi_length("👨‍👩‍👧") to be 5
    expect E.ansi_length("世界") to be 2
end
test "large plain and unterminated inputs are processed without quadratic work"
    import cli_esc_seq to E
    set esc to bytes_text([27])
    set plain_bytes to []
    set payload_bytes to []
    set index to 0
    while index < 100000
        append("plain_bytes", 97)
        append("payload_bytes", 97)
        set index to index + 1
    end
    set plain to bytes_text(plain_bytes)
    set unterminated to esc + "]0;" + bytes_text(payload_bytes)
    expect E.ansi_length(plain) to be 100000
    expect E.has_ansi(plain) to be no
    expect E.strip_ansi(plain) to be plain
    expect E.strip_ansi(unterminated) to be ""
    expect E.split_ansi(unterminated) to be ["", unterminated, ""]
end
test "strip_ansi rejects non-text input with the validation message"
    import cli_esc_seq to E
    set message to ""
    try
        E.strip_ansi(42)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
    set message to ""
    try
        E.strip_ansi(nothing)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
    set message to ""
    try
        E.strip_ansi(["text"])
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
end
test "has_ansi rejects non-text input with the validation message"
    import cli_esc_seq to E
    set message to ""
    try
        E.has_ansi(42)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
    set message to ""
    try
        E.has_ansi({value: "text"})
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
end
test "split_ansi rejects non-text input with the validation message"
    import cli_esc_seq to E
    set message to ""
    try
        E.split_ansi(42)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
    set message to ""
    try
        E.split_ansi(nothing)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
end
test "ansi_length rejects non-text input with the validation message"
    import cli_esc_seq to E
    set message to ""
    try
        E.ansi_length(42)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
    set message to ""
    try
        E.ansi_length(["text"])
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "cli_esc_seq: text must be text") to be yes
end
