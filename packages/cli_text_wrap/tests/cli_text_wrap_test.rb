// Tests for the cli_text_wrap package.

test "wrap_text greedily packs words to the requested width"
    import cli_text_wrap as T
    expect T.wrap_text("The quick brown fox jumps over the lazy dog", 10) to be "The quick\nbrown fox\njumps over\nthe lazy\ndog"
    expect T.wrap_text("one two three", 7) to be "one two\nthree"
    expect T.wrap_text("one two three", 11) to be "one two\nthree"
    expect T.wrap_text("one two three", 13) to be "one two three"
    expect T.wrap_text("one two three", 5) to be "one\ntwo\nthree"
end

test "wrap_text collapses runs of whitespace and trims each logical line"
    import cli_text_wrap as T
    expect T.wrap_text("  hello   world  ", 80) to be "hello world"
    expect T.wrap_text("a\t\tb   c", 5) to be "a b c"
    expect T.wrap_text("   ", 10) to be ""
    expect T.wrap_text("", 10) to be ""
end

test "wrap_text preserves explicit newlines and blank lines"
    import cli_text_wrap as T
    expect T.wrap_text("one two\nthree four", 7) to be "one two\nthree\nfour"
    expect T.wrap_text("a\n\nb", 1) to be "a\n\nb"
    expect T.wrap_text("line\r\nbreak", 20) to be "line\nbreak"
    expect T.wrap_text("line\rbreak", 20) to be "line\nbreak"
    expect T.wrap_text("\n", 10) to be "\n"
end

test "wrap_text breaks words wider than the limit"
    import cli_text_wrap as T
    expect T.wrap_text("supercalifragilistic", 5) to be "super\ncalif\nragil\nistic"
    expect T.wrap_text("abcdef", 4) to be "abcd\nef"
    expect T.wrap_text("abcdefg", 4) to be "abcd\nefg"
    expect T.wrap_text("ab abcdefgh", 4) to be "ab\nabcd\nefgh"
end

test "wrap_text measures East Asian wide and combining characters by display width"
    import cli_text_wrap as T
    expect T.wrap_text("世界世界", 4) to be "世界\n世界"
    expect T.wrap_text("hello 世界", 6) to be "hello\n世界"
    expect T.wrap_text("世界 hello", 6) to be "世界\nhello"
    expect T.wrap_text("cafe\u0301 au lait", 4) to be "cafe\u0301\nau\nlait"
    expect T.wrap_text("🙂🙂", 2) to be "🙂\n🙂"
end

test "wrap_words packs a list of words into rendered lines"
    import cli_text_wrap as T
    expect T.wrap_words(["The", "quick", "brown", "fox"], 10) to be ["The quick", "brown fox"]
    expect T.wrap_words(["one", "two", "three"], 5) to be ["one", "two", "three"]
    expect T.wrap_words(["one", "two"], 20) to be ["one two"]
    expect T.wrap_words(["supercalifragilistic"], 5) to be ["super", "calif", "ragil", "istic"]
    expect T.wrap_words([], 10) to be []
end

test "wrap_words accepts text, splits embedded whitespace and validates items"
    import cli_text_wrap as T
    expect T.wrap_words("one two three", 7) to be ["one two", "three"]
    expect T.wrap_words(["one two", "three"], 7) to be ["one two", "three"]
    expect T.wrap_words("", 10) to be []
    expect T.wrap_words(["世界", "世界"], 4) to be ["世界", "世界"]

    set caught to no
    try
        set lines to T.wrap_words(["ok", 42], 10)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "indent_text prefixes every line with spaces or a literal prefix"
    import cli_text_wrap as T
    expect T.indent_text("a\nb", 2) to be "  a\n  b"
    expect T.indent_text("a\nb", 0) to be "a\nb"
    expect T.indent_text("a\nb", "> ") to be "> a\n> b"
    expect T.indent_text("a\n\nb", "--") to be "--a\n--\n--b"
    expect T.indent_text("", 4) to be ""
    expect T.indent_text("line", {prefix: "| "}) to be "| line"
end

test "indent_text preserves a trailing newline without a phantom indent"
    import cli_text_wrap as T
    expect T.indent_text("a\n", 2) to be "  a\n"
    expect T.indent_text("a\n\n", 2) to be "  a\n  \n"
    expect T.indent_text("a\r\nb", 2) to be "  a\n  b"
end

test "truncate_text shortens text to a display width with an ellipsis"
    import cli_text_wrap as T
    expect T.truncate_text("hello", 5) to be "hello"
    expect T.truncate_text("hello world", 20) to be "hello world"
    expect T.truncate_text("hello world", 8) to be "hello w…"
    expect T.truncate_text("hello world", 1) to be "…"
    expect T.truncate_text("hello world", 0) to be ""
    expect T.truncate_text("", 4) to be ""
end

test "truncate_text handles wide characters, custom suffixes and ANSI text"
    import cli_text_wrap as T
    expect T.truncate_text("世界世界", 5) to be "世界…"
    expect T.truncate_text("世界世界", 4) to be "世…"
    expect T.truncate_text("hello world", {width: 8, ellipsis: "..."}) to be "hello..."
    expect T.truncate_text("hello world", {width: 8, suffix: "~"}) to be "hello w~"
    set colored to "\u001b[31mhello world\u001b[0m"
    expect T.truncate_text(colored, 8) to be "\u001b[31mhello w…\u001b[0m"
    expect T.truncate_text(colored, 40) to be colored
end

test "truncate_text closes extended 256-color and truecolor SGR state"
    import cli_text_wrap as T
    expect T.truncate_text("\u001b[38;5;0mhello world\u001b[0m", 8) to be "\u001b[38;5;0mhello w…\u001b[0m"
    expect T.truncate_text("\u001b[48;5;0mhello world\u001b[0m", 8) to be "\u001b[48;5;0mhello w…\u001b[0m"
    expect T.truncate_text("\u001b[58;5;0mhello world\u001b[0m", 8) to be "\u001b[58;5;0mhello w…\u001b[0m"
    expect T.truncate_text("\u001b[38;2;255;0;0mhello world\u001b[0m", 8) to be "\u001b[38;2;255;0;0mhello w…\u001b[0m"
    expect T.truncate_text("\u001b[48;2;0;0;0mhello world\u001b[0m", 8) to be "\u001b[48;2;0;0;0mhello w…\u001b[0m"
    expect T.truncate_text("\u001b[38;2;0;0;0mhello world\u001b[0m", 8) to be "\u001b[38;2;0;0;0mhello w…\u001b[0m"
    expect T.truncate_text("\u001b[38:5:0mhello world\u001b[0m", 8) to be "\u001b[38:5:0mhello w…\u001b[0m"
    expect T.truncate_text("\u001b[38:2::255:0:0mhello world\u001b[0m", 8) to be "\u001b[38:2::255:0:0mhello w…\u001b[0m"
end

test "truncate_text only treats standalone SGR zero as a reset"
    import cli_text_wrap as T
    expect T.truncate_text("\u001b[1;0mhello world\u001b[0m", 8) to be "\u001b[1;0mhello w…"
    expect T.truncate_text("\u001b[31;0mhello world\u001b[0m", 8) to be "\u001b[31;0mhello w…"
    expect T.truncate_text("\u001b[0;31mhello world\u001b[0m", 8) to be "\u001b[0;31mhello w…\u001b[0m"
end

test "wrap_text and truncate_text treat added wide symbols as two columns"
    import cli_text_wrap as T
    expect T.wrap_text("❓x", 2) to be "❓\nx"
    expect T.wrap_text("❗x", 2) to be "❗\nx"
    expect T.wrap_text("䷀x", 2) to be "䷀\nx"
    expect T.wrap_text("ꥠx", 2) to be "ꥠ\nx"
    expect T.wrap_text("︐x", 2) to be "︐\nx"
    expect T.wrap_text("﹐x", 2) to be "﹐\nx"
    expect T.wrap_text("𝌀x", 2) to be "𝌀\nx"
    expect T.wrap_text("𖿤x", 2) to be "𖿤\nx"
    expect T.wrap_text("𖿰x", 2) to be "𖿰\nx"
    expect T.truncate_text("🌡x", 2) to be "🌡x"
    expect T.truncate_text("❓❓", 3) to be "❓…"
    expect T.truncate_text("❗❗", 3) to be "❗…"
    expect T.truncate_text("䷀䷀", 3) to be "䷀…"
    expect T.truncate_text("𝌀𝌀", 3) to be "𝌀…"
end

test "emoji grapheme clusters stay intact and count as two columns"
    import cli_text_wrap as T
    expect T.wrap_text("🇺🇸", 2) to be "🇺🇸"
    expect T.wrap_text("🇺🇸🇬🇧", 2) to be "🇺🇸\n🇬🇧"
    expect T.wrap_text("👨‍👩‍👧‍👦", 2) to be "👨‍👩‍👧‍👦"
    expect T.wrap_text("👍🏽", 2) to be "👍🏽"
    expect T.truncate_text("❤️❤️", 3) to be "❤️…"
    expect T.truncate_text("1️⃣1️⃣", 3) to be "1️⃣…"
    expect T.truncate_text("👍🏽👍🏽", 3) to be "👍🏽…"
    expect T.truncate_text("👨‍👩‍👧‍👦xx", 3) to be "👨‍👩‍👧‍👦…"
end

test "truncate_text closes ANSI and OSC state and ignores string escapes"
    import cli_text_wrap as T
    set link to "\u001b]8;;https://example.com\u001b\\hello world\u001b]8;;\u001b\\"
    expect T.truncate_text(link, 8) to be "\u001b]8;;https://example.com\u001b\\hello w…\u001b]8;;\u001b\\"
    expect T.truncate_text("\u001bPpayload\u001b\\abc", 2) to be "\u001bPpayload\u001b\\a…"
    expect T.truncate_text("\u001bXpayload\u001b\\abc", 2) to be "\u001bXpayload\u001b\\a…"
    expect T.truncate_text("\u001b^payload\u001b\\abc", 2) to be "\u001b^payload\u001b\\a…"
    expect T.truncate_text("\u001b_payload\u001b\\abc", 2) to be "\u001b_payload\u001b\\a…"
    expect T.truncate_text("\u001b]title\u009cabc", 2) to be "\u001b]title\u009ca…"
    expect T.truncate_text("\u0090payload\u009cabc", 2) to be "\u0090payload\u009ca…"
    expect T.wrap_text("\u001bPpayload\u001b\\one two", 3) to be "\u001bPpayload\u001b\\one\ntwo"
    expect T.wrap_text("\u001b]title\u009cone two", 3) to be "\u001b]title\u009cone\ntwo"
end

test "width records and default widths are accepted"
    import cli_text_wrap as T
    expect T.wrap_text("one two three", {width: 7}) to be "one two\nthree"
    expect T.wrap_words(["one", "two", "three"], {columns: 7}) to be ["one two", "three"]
    expect T.wrap_text("one two three", nothing) to be "one two three"
    expect T.truncate_text("hello world", {width: 7}) to be "hello …"
    expect T.indent_text("a\nb", {indent: 1}) to be " a\n b"
end

test "functions reject malformed text, widths and prefixes"
    import cli_text_wrap as T
    set caught to no
    try
        set result to T.wrap_text(42, 10)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.wrap_text("hello", 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.wrap_text("hello", 2.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.wrap_words(42, 10)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.indent_text("hello", -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.indent_text("hello", nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.truncate_text(nothing, 5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.truncate_text("hello", -5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "functions reject malformed width and option records"
    import cli_text_wrap as T
    set caught to no
    try
        set result to T.wrap_words(["a"], {})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.wrap_words(["a"], 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.wrap_words(["a"], 2.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.truncate_text("a", {ellipsis: "~"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.truncate_text("abcdef", {width: 3, ellipsis: 5})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.indent_text("a", {})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to T.wrap_text("a", {})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "wrap, indent and truncate handle empty and width boundary cases"
    import cli_text_wrap as T
    expect T.wrap_text("a\n", 10) to be "a\n"
    expect T.wrap_words("   ", 5) to be []
    expect T.wrap_words(["", "a", ""], 5) to be ["a"]
    expect T.indent_text("\n", 2) to be "  \n"
    expect T.truncate_text("abc", {width: 0}) to be ""
    expect T.truncate_text("abc", {width: 1}) to be "…"
    expect T.wrap_text("世界", 1) to be "世\n界"
    expect T.wrap_text("\u001b[31mhello world\u001b[0m", 6) to be "\u001b[31mhello\nworld\u001b[0m"
end

test "real-world paragraphs wrap and round trip through indent membership"
    import cli_text_wrap as T
    set paragraph to "Redblue packages are written in a small, readable language. They run without host FFI and ship with tests."
    set wrapped to T.wrap_text(paragraph, 32)
    for each line in text.split(wrapped, "\n")
        expect T.wrap_words(line, 32) to be [line]
    end
    set indented to T.indent_text(wrapped, "  ")
    expect T.wrap_words(indented, 32) to be text.split(wrapped, "\n")
end

test "wrap_words preserves hard line breaks and blank lines"
    import cli_text_wrap as T
    expect T.wrap_words("one\ntwo", 20) to be ["one", "two"]
    expect T.wrap_words("a\n\nb", 20) to be ["a", "", "b"]
    expect T.wrap_words("one\r\ntwo", 20) to be ["one", "two"]
    expect T.wrap_words("one\rtwo", 20) to be ["one", "two"]
    expect T.wrap_words("a\r\n\r\nb", 20) to be ["a", "", "b"]
    expect T.wrap_words("one two\nthree four", 7) to be ["one two", "three", "four"]
    expect T.wrap_words(["one\ntwo", "three"], 20) to be ["one", "two three"]
    expect T.wrap_words(["a\n\nb"], 20) to be ["a", "", "b"]
end

test "wrap_text and wrap_words keep whitespace inside string escapes"
    import cli_text_wrap as T
    set osc to "\u001b]0;alpha beta gamma\u0007x"
    expect T.wrap_text(osc, 3) to be osc
    expect T.wrap_words(osc, 3) to be [osc]

    set title to "\u001b]0;my title\u0007hello world"
    expect T.wrap_text(title, 11) to be title
    expect T.wrap_words(title, 11) to be [title]

    set st_title to "\u001b]0;my title\u001b\\hello world"
    expect T.wrap_text(st_title, 11) to be st_title
    expect T.wrap_words(st_title, 11) to be [st_title]

    set dcs to "\u001bPalpha beta gamma\u001b\\x"
    expect T.wrap_text(dcs, 3) to be dcs
    expect T.wrap_words(dcs, 3) to be [dcs]

    set apc to "\u001b_alpha beta\u001b\\x"
    expect T.wrap_text(apc, 3) to be apc
    expect T.wrap_words(apc, 3) to be [apc]

    set c1osc to "\u009d0;alpha beta\u009cx"
    expect T.wrap_text(c1osc, 3) to be c1osc
    expect T.wrap_words(c1osc, 3) to be [c1osc]

    set c1dcs to "\u0090alpha beta\u009cx"
    expect T.wrap_text(c1dcs, 3) to be c1dcs
end

test "wrapping around escapes keeps sequences atomic across BEL and ST"
    import cli_text_wrap as T
    expect T.wrap_text("\u001b]0;title with spaces\u0007hello world", 6) to be "\u001b]0;title with spaces\u0007hello\nworld"
    expect T.wrap_words("\u001b]0;title with spaces\u0007hello world", 6) to be ["\u001b]0;title with spaces\u0007hello", "world"]
    expect T.wrap_text("\u001bPalpha beta\u001b\\hello world", 6) to be "\u001bPalpha beta\u001b\\hello\nworld"
    expect T.wrap_text("\u009d0;alpha beta\u009chello world", 6) to be "\u009d0;alpha beta\u009chello\nworld"
end

test "wrap_text and wrap_words leave newlines inside string escapes untouched"
    import cli_text_wrap as T
    set lf to "\u001b]0;alpha\nbeta\u0007x"
    expect T.wrap_text(lf, 80) to be lf
    expect T.wrap_words(lf, 80) to be [lf]

    set crlf to "\u001b]0;alpha\r\nbeta\u0007x"
    expect T.wrap_text(crlf, 80) to be crlf
    expect T.wrap_words(crlf, 80) to be [crlf]

    set cr to "\u001bPalpha\rbeta\u001b\\x"
    expect T.wrap_text(cr, 80) to be cr

    set c1 to "\u009d0;alpha\nbeta\u009cx"
    expect T.wrap_text(c1, 80) to be c1
end
