// Tests for the cli_unicode_width package.
test "char_width measures ASCII, CJK and numeric code points"
    import cli_unicode_width to W
    expect W.char_width("a") to be 1
    expect W.char_width("Z") to be 1
    expect W.char_width("~") to be 1
    expect W.char_width("世") to be 2
    expect W.char_width("界") to be 2
    expect W.char_width("あ") to be 2
    expect W.char_width("한") to be 2
    expect W.char_width("Ａ") to be 2
    expect W.char_width(19990) to be 2
    expect W.char_width(65) to be 1
    expect W.char_width("") to be 0
    expect W.char_width("世界") to be 4
    expect W.char_width("👨‍👩‍👧‍👦") to be 2
    expect W.char_width("⌘" + "‍" + "⌘") to be 2
end
test "char_width treats controls, combining marks and joiners as zero width"
    import cli_unicode_width to W
    expect W.char_width("\t") to be 0
    expect W.char_width("\n") to be 0
    expect W.char_width("\r") to be 0
    expect W.char_width(0) to be 0
    expect W.char_width(bytes_text([27])) to be 0
    expect W.char_width(bytes_text([127])) to be 0
    expect W.char_width(bytes_text([194, 155])) to be 0
    expect W.char_width("́") to be 0
    expect W.char_width("⃝") to be 0
    expect W.char_width("​") to be 0
    expect W.char_width("‍") to be 0
    expect W.char_width("؜") to be 0
    expect W.char_width("᠋") to be 0
    expect W.char_width("️") to be 0
    expect W.char_width("­") to be 0
    expect W.char_width("ְ") to be 0
    expect W.char_width("ً") to be 0
    expect W.char_width("҃") to be 0
    expect W.char_width("़") to be 0
    expect W.char_width("ั") to be 0
    expect W.char_width("ᅡ") to be 0
    expect W.char_width("ᆨ") to be 0
end
test "str_width treats script combining marks and Hangul jamo as zero width"
    import cli_unicode_width to W
    expect W.str_width("กั") to be 1
    expect W.str_width("aً") to be 1
    expect W.str_width("אְ") to be 1
    expect W.str_width("А҃") to be 1
    expect W.str_width("क़") to be 1
    expect W.str_width("각") to be 2
end
test "str_width sums narrow and wide scalars by display columns"
    import cli_unicode_width to W
    expect W.str_width("") to be 0
    expect W.str_width("hello") to be 5
    expect W.str_width("世界") to be 4
    expect W.str_width("a世") to be 3
    expect W.str_width("abc世界xyz") to be 10
    expect W.str_width("café") to be 4
    expect W.str_width("a\nb") to be 2
    expect W.str_width("a\tb") to be 2
end
test "str_width keeps combining marks and zero-width joiners at zero"
    import cli_unicode_width to W
    expect W.str_width("é") to be 1
    expect W.str_width("café") to be 4
    expect W.str_width("́̂̃") to be 0
    expect W.str_width("a​b") to be 2
    expect W.str_width("‍") to be 0
    expect W.str_width("a‍b") to be 2
    expect W.str_width("a‍世") to be 3
end
test "str_width measures emoji, keycaps, flags and modifiers as one glyph"
    import cli_unicode_width to W
    expect W.str_width("😀") to be 2
    expect W.str_width("🙂🙂") to be 4
    expect W.str_width("❤") to be 1
    expect W.str_width("❤️") to be 2
    expect W.str_width("1️⃣") to be 2
    expect W.str_width("🇺🇸") to be 2
    expect W.str_width("🇺🇸🇬🇧") to be 4
    expect W.str_width("👍🏽") to be 2
    expect W.str_width("👨‍👩‍👧‍👦") to be 2
end
test "keycaps only widen valid keycap bases"
    import cli_unicode_width to W
    set keycap to "⃣"
    expect W.str_width("1" + keycap) to be 2
    expect W.str_width("#" + keycap) to be 2
    expect W.str_width("*" + keycap) to be 2
    expect W.str_width("1️⃣") to be 2
    expect W.str_width("é" + keycap) to be 1
    expect W.str_width("☺" + keycap) to be 1
    expect W.str_width("a" + keycap) to be 1
    expect W.truncate_width("é" + keycap, 1) to be "é" + keycap
    expect W.truncate_width("☺" + keycap, 1) to be "☺" + keycap
    expect W.str_width(W.truncate_width("é" + keycap, 1)) to be 1
end
test "str_width ignores ANSI escape sequences"
    import cli_unicode_width to W
    set esc to bytes_text([27])
    expect W.str_width(esc + "[31mred" + esc + "[0m") to be 3
    expect W.str_width(esc + "[1;32m世界" + esc + "[0m") to be 4
    expect W.str_width(esc + "]8;;https://example.com" + esc + "\\link" + esc + "]8;;" + esc + "\\") to be 4
end
test "unterminated ANSI control strings are dropped instead of consuming the remainder"
    import cli_unicode_width to W
    set esc to bytes_text([27])
    expect W.str_width(esc + "]0;secret") to be 0
    expect W.str_width("a" + esc + "]0;secret") to be 1
    expect W.str_width(esc + "[31") to be 0
    expect W.str_width(esc) to be 0
    expect W.truncate_width(esc + "]0;secretplaintext", 1) to be ""
    expect W.truncate_width("a" + esc + "]0;secret", 1) to be "a"
    expect W.truncate_width(esc + "[31", 4) to be ""
    expect W.pad_width(esc + "]0;secret", 3) to be "   "
end
test "is_wide reports wide scalars, emoji and wide strings"
    import cli_unicode_width to W
    expect W.is_wide("世") to be yes
    expect W.is_wide("あ") to be yes
    expect W.is_wide("😀") to be yes
    expect W.is_wide("❤️") to be yes
    expect W.is_wide(19990) to be yes
    expect W.is_wide(128512) to be yes
    expect W.is_wide("a") to be no
    expect W.is_wide("abc") to be no
    expect W.is_wide("\t") to be no
    expect W.is_wide("́") to be no
    expect W.is_wide("") to be no
    expect W.is_wide("a‍世") to be yes
    expect W.is_wide("a‍b") to be no
    expect W.is_wide("世‍界") to be yes
end
test "truncate_width never exceeds the requested columns"
    import cli_unicode_width to W
    expect W.truncate_width("hello world", 5) to be "hello"
    expect W.truncate_width("hello", 5) to be "hello"
    expect W.truncate_width("hello", 9) to be "hello"
    expect W.truncate_width("hello", 0) to be ""
    expect W.truncate_width("", 5) to be ""
    expect W.truncate_width("​", 0) to be "​"
    expect W.str_width(W.truncate_width("hello world", 7)) to be 7
end
test "truncate_width stops before a wide glyph at the boundary"
    import cli_unicode_width to W
    expect W.truncate_width("世界", 1) to be ""
    expect W.truncate_width("世界", 2) to be "世"
    expect W.truncate_width("世界", 3) to be "世"
    expect W.truncate_width("世界", 4) to be "世界"
    expect W.truncate_width("世界", 5) to be "世界"
    expect W.truncate_width("a世界b", 4) to be "a世"
    expect W.str_width(W.truncate_width("世界世界", 5)) to be 4
end
test "truncate_width never splits grapheme clusters"
    import cli_unicode_width to W
    expect W.truncate_width("éx", 1) to be "é"
    expect W.truncate_width("👨‍👩‍👧‍👦xx", 3) to be "👨‍👩‍👧‍👦x"
    expect W.truncate_width("👍🏽👍🏽", 3) to be "👍🏽"
    expect W.truncate_width("🇺🇸🇬🇧", 2) to be "🇺🇸"
    expect W.truncate_width("1️⃣1️⃣", 3) to be "1️⃣"
    expect W.truncate_width("❤️❤️", 3) to be "❤️"
    expect W.truncate_width("a​b", 1) to be "a​"
    expect W.truncate_width("a‍b", 1) to be "a"
    expect W.truncate_width("a‍世", 2) to be "a"
    expect W.truncate_width("世‍界", 2) to be "世"
end
test "regional-indicator pairs stay atomic after a zero-width joiner"
    import cli_unicode_width to W
    set zwj to "‍"
    set man to "👨"
    set woman to "👩"
    set flag to "🇺🇸"
    set man_flag to man + zwj + flag
    expect W.str_width(man_flag) to be 2
    expect W.truncate_width(man_flag, 0) to be ""
    expect W.truncate_width(man_flag, 1) to be ""
    expect W.truncate_width(man_flag, 2) to be man_flag
    expect W.truncate_width(man_flag, 3) to be man_flag
    expect W.pad_width(man_flag, 2) to be man_flag
    expect W.pad_width(man_flag, 3) to be man_flag + " "
    expect W.pad_width(man_flag, 4) to be man_flag + "  "
    expect W.str_width(W.pad_width(man_flag, 3)) to be 3
    set flag_man to flag + zwj + man
    expect W.str_width(flag_man) to be 2
    expect W.truncate_width(flag_man, 1) to be ""
    expect W.truncate_width(flag_man, 2) to be flag_man
    expect W.pad_width(flag_man, 3) to be flag_man + " "
    expect W.str_width(man + zwj + flag + zwj + woman) to be 2
    set odd to man + zwj + flag + "🇬"
    expect W.str_width(odd) to be 3
    expect W.truncate_width(odd, 2) to be man_flag
    expect W.truncate_width(odd, 3) to be odd
    expect W.str_width("🇺🇸🇬") to be 3
    expect W.truncate_width("🇺🇸🇬", 2) to be flag
end
test "non-emoji zero-width joiners do not hide display width"
    import cli_unicode_width to W
    set zwj to "‍"
    set command to "⌘"
    set box to "☐"
    set check to "✓"
    expect W.str_width(command + zwj + command) to be 2
    expect W.str_width(box + zwj + box) to be 2
    expect W.str_width(check + zwj + check) to be 2
    expect W.truncate_width(command + zwj + command, 1) to be command
    expect W.truncate_width(box + zwj + box, 1) to be box
    expect W.truncate_width(check + zwj + check, 1) to be check
    expect W.pad_width(command + zwj + command, 1) to be command
    expect W.pad_width(command + zwj + command, 2) to be command + zwj + command
    expect W.pad_width(command + zwj + command, 3) to be command + zwj + command + " "
    set chain to command
    set step to 0
    while step < 1000
        set chain to chain + zwj + command
        set step to step + 1
    end
    expect W.str_width(chain) to be 1001
    expect W.truncate_width(chain, 1) to be command
    expect W.str_width(W.truncate_width(chain, 1)) to be 1
    expect length(bytes.from_text(W.truncate_width(chain, 1))) to be 3
    set box_chain to box
    set step to 0
    while step < 5
        set box_chain to box_chain + zwj + box
        set step to step + 1
    end
    expect W.str_width(box_chain) to be 6
    expect W.truncate_width(box_chain, 3) to be box + zwj + box + zwj + box
end
test "truncate_width preserves leading ANSI state and never cuts escapes"
    import cli_unicode_width to W
    set esc to bytes_text([27])
    expect W.truncate_width(esc + "[31mhello" + esc + "[0m", 3) to be esc + "[31mhel"
    expect W.str_width(W.truncate_width(esc + "[31mhello" + esc + "[0m", 3)) to be 3
    expect W.truncate_width(esc + "[31m世" + esc + "[0m", 1) to be esc + "[31m"
    expect W.truncate_width(esc + "[31m", 0) to be esc + "[31m"
end
test "truncate_width keeps UTF-8 text valid on every boundary"
    import cli_unicode_width to W
    set esc to bytes_text([27])
    set samples to ["café世界🙂", esc + "[31m世界🙂" + esc + "[0m", "👨‍👩‍👧‍👦1️⃣🇺🇸é", "a‍世‍b", "👨‍🇺🇸", "🇺🇸‍👨", "👨‍🇺🇸🇬"]
    for each sample in samples
        set maximum to W.str_width(sample)
        set limit to 0
        while limit <= maximum
            set piece to W.truncate_width(sample, limit)
            expect W.str_width(piece) <= limit to be yes
            expect starts_with(sample, piece) to be yes
            set replacement to bytes_text([239, 191, 189])
            expect contains(piece, replacement) to be no
            expect W.truncate_width(piece, limit) to be piece
            set limit to limit + 1
        end
    end
end
test "pad_width pads with spaces to an exact display width"
    import cli_unicode_width to W
    expect W.pad_width("hi", 5) to be "hi   "
    expect W.pad_width("hi", 2) to be "hi"
    expect W.pad_width("", 3) to be "   "
    expect W.pad_width("", 0) to be ""
    expect W.str_width(W.pad_width("hello", 9)) to be 9
end
test "pad_width pads wide and combining text by columns not bytes"
    import cli_unicode_width to W
    expect W.pad_width("世", 4) to be "世  "
    expect W.pad_width("世界", 3) to be "世 "
    expect W.pad_width("😀", 3) to be "😀 "
    expect W.pad_width("é", 2) to be "é "
    expect W.pad_width("กั", 3) to be "กั  "
    expect W.str_width(W.pad_width("世界", 7)) to be 7
    expect W.str_width(W.pad_width("👨‍👩‍👧‍👦", 6)) to be 6
end
test "pad_width truncates overlong input to the exact target"
    import cli_unicode_width to W
    expect W.pad_width("abcdef", 3) to be "abc"
    expect W.pad_width("世界世界", 5) to be "世界 "
    expect W.pad_width("hello", 0) to be ""
    expect W.str_width(W.pad_width("世界", 1)) to be 1
end
test "functions reject non-text, bad widths and invalid code points"
    import cli_unicode_width to W
    set caught to no
    try
        W.char_width(nothing)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.char_width([1])
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.char_width(-1)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.char_width(1114112)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.char_width(1.5)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.char_width(55296)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.str_width(42)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.is_wide(nothing)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.is_wide([1])
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
end
test "truncate_width and pad_width validate text and widths"
    import cli_unicode_width to W
    set caught to no
    try
        W.truncate_width(42, 5)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.truncate_width("hello", -1)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.truncate_width("hello", 2.5)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.pad_width(nothing, 5)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.pad_width("hello", -5)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.pad_width("hello", 3.5)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
end
test "truncate_width and pad_width reject widths above the documented maximum"
    import cli_unicode_width to W
    set caught to no
    try
        W.truncate_width("x", 1000001)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
    set caught to no
    try
        W.pad_width("x", 9007199254740992)
    catch problem
        set caught to yes
        expect to_text(problem) to be "error"
    end
    expect caught to be yes
end
test "str_width and truncate_width handle long ASCII input"
    import cli_unicode_width to W
    set text to "x"
    set step to 0
    while step < 16
        set text to text + text
        set step to step + 1
    end
    expect W.str_width(text) to be 65536
    expect W.truncate_width(text, 7) to be "xxxxxxx"
end
test "emoji presentation selectors switch between narrow and wide"
    import cli_unicode_width to W
    expect W.str_width("☺") to be 1
    expect W.str_width("☺️") to be 2
    expect W.str_width("❤") to be 1
    expect W.str_width("❤️") to be 2
    expect W.str_width("❤︎") to be 1
    expect W.str_width("✈") to be 1
    expect W.str_width("✈️") to be 2
    expect W.is_wide("❤︎") to be no
    expect W.is_wide("❤️") to be yes
end
test "truncate_width handles tabs, controls and mid-character boundaries"
    import cli_unicode_width to W
    expect W.truncate_width("a\tb", 1) to be "a\t"
    expect W.str_width(W.truncate_width("a\tb", 1)) to be 1
    expect W.truncate_width("🙂abc", 2) to be "🙂"
    expect W.truncate_width("🙂abc", 3) to be "🙂a"
    expect W.truncate_width("世́x", 2) to be "世́"
    expect W.str_width(W.truncate_width("世́x", 2)) to be 2
    expect W.truncate_width("́a", 0) to be "́"
    expect W.str_width(W.truncate_width("́a", 0)) to be 0
end
test "pad_width keeps control characters and reaches exact columns"
    import cli_unicode_width to W
    expect W.pad_width("\t", 3) to be "\t   "
    expect W.str_width(W.pad_width("\t", 3)) to be 3
    expect W.pad_width("a\tb", 5) to be "a\tb   "
    expect W.str_width(W.pad_width("a\tb", 5)) to be 5
    expect W.pad_width("世́", 3) to be "世́ "
    expect W.str_width(W.pad_width("世́", 3)) to be 3
end
