// Hardening coverage for sys_utf8_truncate: complete combining-mark support,
// non-emoji ZWJ handling, flag-plus-ZWJ clusters, odd regional-indicator
// counts, truncation prefix invariants and bounded large-input behavior.

test "non-Latin combining marks are zero width and stay attached"
    import sys_utf8_truncate as T

    set cyrillic to "\u0416\u0483"
    set hebrew to "\u05D0\u05B0"
    set arabic to "\u0628\u064E"
    set devanagari to "\u0915\u093F"
    set thai to "\u0E01\u0E31"
    set enclosing to "a\u20DD"

    expect T.char_width("\u0483") to be 0
    expect T.char_width("\u05B0") to be 0
    expect T.char_width("\u064E") to be 0
    expect T.char_width("\u093F") to be 0
    expect T.char_width("\u0E31") to be 0
    expect T.char_width("\u20DD") to be 0

    expect T.str_width(cyrillic) to be 1
    expect T.str_width(hebrew) to be 1
    expect T.str_width(arabic) to be 1
    expect T.str_width(devanagari) to be 1
    expect T.str_width(thai) to be 1
    expect T.str_width(enclosing) to be 1

    expect T.truncate_width(cyrillic, 1) to be cyrillic
    expect T.truncate_width(cyrillic + "x", 1) to be cyrillic
    expect T.truncate_width(hebrew, 1) to be hebrew
    expect T.truncate_width(arabic, 1) to be arabic
    expect T.truncate_width(devanagari, 1) to be devanagari
    expect T.truncate_width(thai, 1) to be thai
    expect T.truncate_width(enclosing, 1) to be enclosing
end

test "non-emoji ZWJ never swallows the following scalar"
    import sys_utf8_truncate as T

    set zwj to "\u200D"
    set pair to "a" + zwj + "b"
    set chain to "a" + zwj + "b" + zwj + "c"

    expect T.str_width(pair) to be 2
    expect T.str_width(chain) to be 3
    expect T.truncate_width(pair, 1) to be "a"
    expect T.truncate_width(pair, 2) to be pair
    expect T.truncate_width(chain, 1) to be "a"
    expect T.truncate_width(chain, 2) to be "a" + zwj + "b"
    expect T.truncate_width(chain, 3) to be chain
    expect T.truncate_width(zwj, 1) to be ""

    expect T.str_width("a" + zwj + "👨") to be 3
    expect T.truncate_width("a" + zwj + "👨", 1) to be "a"
end

test "flags attach following joiners and odd regional-indicator counts stay bounded"
    import sys_utf8_truncate as T

    set zwj to "\u200D"
    set flag to "🇺🇸"
    set family to flag + zwj + "👨"

    expect T.str_width(flag) to be 2
    expect T.str_width(family) to be 2
    expect T.truncate_width(family, 2) to be family
    expect T.truncate_width(family + "x", 2) to be family
    expect T.truncate_width(family + "x", 3) to be family + "x"

    expect T.str_width(flag + zwj) to be 2
    expect T.truncate_width(flag + zwj, 2) to be flag

    expect T.str_width("🇺") to be 1
    expect T.str_width("🇺🇸🇬") to be 3
    expect T.truncate_width("🇺🇸🇬", 2) to be "🇺🇸"
    expect T.truncate_width("🇺🇸🇬", 3) to be "🇺🇸🇬"
    expect T.str_width("🇺🇸🇬🇧") to be 4
    expect T.truncate_width("🇺🇸🇬🇧", 3) to be "🇺🇸"
end

test "truncate_width never emits dangling joiners and always returns a prefix"
    import sys_utf8_truncate as T

    set samples to [
        "a\u200Db\u200Dc",
        "🇺🇸\u200D👨x",
        "👨‍👩‍👧‍👦x",
        "e\u0301x",
        "\u0416\u0483x",
        "❤️❤️",
        "1️⃣1️⃣",
        "🇺🇸🇬🇧"
    ]

    for each sample in samples
        set full to T.str_width(sample)
        set limit to 0
        while limit <= full + 1
            set part to T.truncate_width(sample, limit)
            expect T.str_width(part) <= limit to be yes
            expect starts_with(sample, part) to be yes
            expect bytes.text(bytes.from_text(part)) to be part
            expect ends_with(part, "\u200D") to be no
            set limit to limit + 1
        end
    end
end

test "large ASCII and combining inputs stay linear and bounded"
    import sys_utf8_truncate as T

    set ascii_parts to []
    set index to 0
    while index < 12800
        set ascii_parts to push(ascii_parts, "abcdefghij")
        set index to index + 1
    end
    set big to text.join(ascii_parts, "")

    set mark_parts to []
    set index to 0
    while index < 10000
        set mark_parts to push(mark_parts, "\u0416\u0483")
        set index to index + 1
    end
    set marked to text.join(mark_parts, "")

    set started to time.now()
    set width to T.str_width(big)
    set first to T.truncate_width(big, 1)
    set almost to T.truncate_width(big, width - 1)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000

    expect T.char_count(big) to be 128000
    expect width to be 128000
    expect first to be "a"
    expect T.char_count(almost) to be 127999
    expect elapsed < 10 to be yes

    expect T.char_count(marked) to be 20000
    expect T.str_width(marked) to be 10000
    expect T.truncate_width(marked, 10000) to be marked
end
