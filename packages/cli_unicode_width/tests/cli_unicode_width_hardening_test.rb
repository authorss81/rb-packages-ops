// Hardening coverage for cli_unicode_width: multi-scalar char_width, regional
// indicator pairs on both sides of a joiner, non-emoji ZWJ chains, invalid
// keycap bases, malformed CSI handling, dangling joiners, combining-mark
// attachment, and exact padding.
test "char_width measures multi-scalar text and grapheme clusters"
    import cli_unicode_width to W
    expect W.char_width("ab") to be 2
    expect W.char_width("hello") to be 5
    expect W.char_width("é") to be 1
    expect W.char_width("世界") to be 4
    expect W.char_width("👨‍👩‍👧‍👦") to be 2
    expect W.char_width("🇺🇸") to be 2
    expect W.char_width("a" + "‍" + "b") to be 2
end
test "regional-indicator pairs stay atomic on both sides of joiners"
    import cli_unicode_width to W
    set zwj to "‍"
    set man to "👨"
    set woman to "👩"
    set flag to "🇺🇸"
    set gb to "🇬🇧"
    set man_flag to man + zwj + flag
    set flag_man to flag + zwj + man
    set flag_flag to flag + zwj + gb
    set mixed to man + zwj + flag + zwj + woman
    expect W.str_width(man_flag) to be 2
    expect W.str_width(flag_man) to be 2
    expect W.str_width(flag_flag) to be 2
    expect W.str_width(mixed) to be 2
    expect W.truncate_width(man_flag, 1) to be ""
    expect W.truncate_width(man_flag, 2) to be man_flag
    expect W.truncate_width(flag_man, 1) to be ""
    expect W.truncate_width(flag_man, 2) to be flag_man
    expect W.truncate_width(flag_flag, 2) to be flag_flag
    expect W.truncate_width(mixed, 2) to be mixed
    expect W.pad_width(man_flag, 3) to be man_flag + " "
    expect W.pad_width(flag_man, 3) to be flag_man + " "
    expect W.pad_width(mixed, 4) to be mixed + "  "
    expect W.str_width(W.pad_width(mixed, 5)) to be 5
end
test "non-emoji joiner chains stay bounded and drop trailing joiners"
    import cli_unicode_width to W
    set zwj to "‍"
    set symbol to "⌘"
    set pair to symbol + zwj + symbol
    set chain to symbol
    set step to 0
    while step < 1000
        set chain to chain + zwj + symbol
        set step to step + 1
    end
    expect W.str_width(pair) to be 2
    expect W.truncate_width(pair, 1) to be symbol
    expect W.truncate_width(pair, 2) to be pair
    expect W.pad_width(pair, 3) to be pair + " "
    expect W.str_width(chain) to be 1001
    expect W.truncate_width(chain, 1) to be symbol
    expect W.str_width(W.truncate_width(chain, 1)) to be 1
    expect length(bytes.from_text(W.truncate_width(chain, 1))) to be 3
    expect W.pad_width(chain, 1) to be symbol
    expect W.pad_width(chain, 2) to be pair
    expect ends_with(W.truncate_width(chain, 500), zwj) to be no
    expect W.truncate_width(zwj, 1) to be ""
    expect W.pad_width(zwj, 2) to be "  "
end
test "keycaps only widen ASCII digit and hash bases"
    import cli_unicode_width to W
    set keycap to "⃣"
    expect W.str_width("0" + keycap) to be 2
    expect W.str_width("9" + keycap) to be 2
    expect W.str_width("#" + keycap) to be 2
    expect W.str_width("*" + keycap) to be 2
    expect W.str_width("1" + keycap) to be 2
    expect W.str_width("é" + keycap) to be 1
    expect W.str_width("☺" + keycap) to be 1
    expect W.str_width("世" + keycap) to be 2
    expect W.str_width("😀" + keycap) to be 2
    expect W.truncate_width("é" + keycap, 1) to be "é" + keycap
    expect W.truncate_width("世" + keycap, 2) to be "世" + keycap
    expect W.is_wide("1" + keycap) to be yes
    expect W.is_wide("é" + keycap) to be no
    expect W.pad_width("é" + keycap, 2) to be "é" + keycap + " "
end
test "malformed CSI does not swallow visible Unicode text"
    import cli_unicode_width to W
    set esc to bytes_text([27])
    expect W.str_width(esc + "[" + "世") to be 2
    expect W.str_width("a" + esc + "[" + "世") to be 3
    expect W.str_width(esc + "[31" + "世") to be 2
    expect W.str_width(esc + "[" + "世界") to be 4
    expect W.truncate_width(esc + "[" + "世界", 2) to be esc + "[" + "世"
    expect W.pad_width(esc + "[" + "世", 3) to be esc + "[" + "世 "
end
test "combining marks attach to their base when truncating"
    import cli_unicode_width to W
    set samples to ["é", "А҃", "אְ", "aً", "क़", "กั", "a⃝"]
    for each sample in samples
        expect W.str_width(sample) to be 1
        expect W.truncate_width(sample, 1) to be sample
        expect W.truncate_width(sample + "x", 1) to be sample
        expect W.pad_width(sample, 2) to be sample + " "
    end
end
test "truncate_width never leaves dangling joiners or breaks prefixes"
    import cli_unicode_width to W
    set zwj to "‍"
    set samples to ["a" + zwj + "b" + zwj + "c", "👨‍👩‍👧‍👦x", "🇺🇸" + zwj + "👨x", "👨" + zwj + "🇺🇸", "🇺🇸🇬", "éx", "1️⃣1️⃣", "❤️❤️", "⌘" + zwj + "⌘", "☐" + zwj + "☐" + zwj + "☐"]
    for each sample in samples
        set maximum to W.str_width(sample)
        set limit to 0
        while limit <= maximum + 1
            set piece to W.truncate_width(sample, limit)
            expect W.str_width(piece) <= limit to be yes
            expect starts_with(sample, piece) to be yes
            expect ends_with(piece, zwj) to be no
            expect W.truncate_width(piece, limit) to be piece
            expect W.str_width(W.pad_width(sample, limit)) to be limit
            set limit to limit + 1
        end
    end
end
test "validation failures leave the module usable"
    import cli_unicode_width to W
    set caught to no
    try
        W.char_width(nothing)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    expect W.char_width("a") to be 1
    set caught to no
    try
        W.str_width(42)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    expect W.str_width("a") to be 1
    set caught to no
    try
        W.truncate_width("x", -1)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    expect W.truncate_width("x", 1) to be "x"
    set caught to no
    try
        W.pad_width("x", 1000001)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    expect W.pad_width("x", 2) to be "x "
    set caught to no
    try
        W.is_wide(1114112)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    expect W.is_wide("世") to be yes
end
