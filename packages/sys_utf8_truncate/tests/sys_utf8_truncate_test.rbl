// Tests for the sys_utf8_truncate package.

test "byte_len and char_count measure UTF-8 bytes and code points"
    import sys_utf8_truncate as T
    expect T.byte_len("") to be 0
    expect T.byte_len("abc") to be 3
    expect T.byte_len("é") to be 2
    expect T.byte_len("世界") to be 6
    expect T.byte_len("🙂") to be 4
    expect T.byte_len("e\u0301") to be 3
    expect T.byte_len("👨‍👩‍👧‍👦") to be 25

    expect T.char_count("") to be 0
    expect T.char_count("abc") to be 3
    expect T.char_count("é") to be 1
    expect T.char_count("世界") to be 2
    expect T.char_count("🙂") to be 1
    expect T.char_count("e\u0301") to be 2
    expect T.char_count("👨‍👩‍👧‍👦") to be 7
end

test "char_width reports display columns for single scalars and clusters"
    import sys_utf8_truncate as T
    expect T.char_width("") to be 0
    expect T.char_width("a") to be 1
    expect T.char_width("abc") to be 3
    expect T.char_width("é") to be 1
    expect T.char_width("世") to be 2
    expect T.char_width("🙂") to be 2
    expect T.char_width("\u0301") to be 0
    expect T.char_width("\u200b") to be 0
    expect T.char_width("\n") to be 0
    expect T.char_width("👍🏽") to be 2
    expect T.char_width("❤️") to be 2
    expect T.char_width(65) to be 1
    expect T.char_width(19990) to be 2
    expect T.char_width(128578) to be 2
    expect T.char_width(769) to be 0
end

test "str_width adds combining, wide, emoji and grapheme widths"
    import sys_utf8_truncate as T
    expect T.str_width("") to be 0
    expect T.str_width("hello") to be 5
    expect T.str_width("café") to be 4
    expect T.str_width("cafe\u0301") to be 4
    expect T.str_width("e\u0301") to be 1
    expect T.str_width("a\u0301b") to be 2
    expect T.str_width("世界") to be 4
    expect T.str_width("🙂🙂") to be 4
    expect T.str_width("🇺🇸") to be 2
    expect T.str_width("👨‍👩‍👧‍👦") to be 2
    expect T.str_width("👍🏽") to be 2
    expect T.str_width("❤️❤️") to be 4
    expect T.str_width("1️⃣") to be 2
end

test "truncate_bytes cuts on code point boundaries for every limit"
    import sys_utf8_truncate as T
    set sample to "aé世🙂"
    expect T.truncate_bytes(sample, 0) to be ""
    expect T.truncate_bytes(sample, 1) to be "a"
    expect T.truncate_bytes(sample, 2) to be "a"
    expect T.truncate_bytes(sample, 3) to be "aé"
    expect T.truncate_bytes(sample, 4) to be "aé"
    expect T.truncate_bytes(sample, 5) to be "aé"
    expect T.truncate_bytes(sample, 6) to be "aé世"
    expect T.truncate_bytes(sample, 7) to be "aé世"
    expect T.truncate_bytes(sample, 8) to be "aé世"
    expect T.truncate_bytes(sample, 9) to be "aé世"
    expect T.truncate_bytes(sample, 10) to be "aé世🙂"
    expect T.truncate_bytes(sample, 11) to be "aé世🙂"

    expect T.truncate_bytes("世界", 0) to be ""
    expect T.truncate_bytes("世界", 1) to be ""
    expect T.truncate_bytes("世界", 2) to be ""
    expect T.truncate_bytes("世界", 3) to be "世"
    expect T.truncate_bytes("世界", 4) to be "世"
    expect T.truncate_bytes("世界", 5) to be "世"
    expect T.truncate_bytes("世界", 6) to be "世界"
    expect T.truncate_bytes("abc", 999) to be "abc"

    set limit to 0
    while limit <= 10
        set part to T.truncate_bytes(sample, limit)
        expect bytes.text(bytes.from_text(part)) to be part
        expect T.byte_len(part) <= limit to be yes
        expect starts_with(sample, part) to be yes
        set limit to limit + 1
    end
end

test "truncate_bytes stays valid across every index of complex strings"
    import sys_utf8_truncate as T
    for each complex in ["e\u0301世界", "👨‍👩‍👧‍👦", "🇺🇸👍🏽", "aé世🙂e\u0301"]
        set limit to 0
        set total to T.byte_len(complex)
        while limit <= total
            set part to T.truncate_bytes(complex, limit)
            expect bytes.text(bytes.from_text(part)) to be part
            expect T.byte_len(part) <= limit to be yes
            expect starts_with(complex, part) to be yes
            set limit to limit + 1
        end
    end
end

test "truncate_width keeps wide and emoji clusters intact"
    import sys_utf8_truncate as T
    expect T.truncate_width("", 5) to be ""
    expect T.truncate_width("hello", 0) to be ""
    expect T.truncate_width("hello", 3) to be "hel"
    expect T.truncate_width("hello", 5) to be "hello"
    expect T.truncate_width("hello", 99) to be "hello"

    expect T.truncate_width("世界", 0) to be ""
    expect T.truncate_width("世界", 1) to be ""
    expect T.truncate_width("世界", 2) to be "世"
    expect T.truncate_width("世界", 3) to be "世"
    expect T.truncate_width("世界", 4) to be "世界"

    expect T.truncate_width("🙂🙂", 1) to be ""
    expect T.truncate_width("🙂🙂", 2) to be "🙂"
    expect T.truncate_width("🙂🙂", 3) to be "🙂"
    expect T.truncate_width("🙂🙂", 4) to be "🙂🙂"

    expect T.truncate_width("👨‍👩‍👧‍👦x", 2) to be "👨‍👩‍👧‍👦"
    expect T.truncate_width("👨‍👩‍👧‍👦x", 3) to be "👨‍👩‍👧‍👦x"
    expect T.truncate_width("🇺🇸🇬🇧", 2) to be "🇺🇸"
    expect T.truncate_width("🇺🇸🇬🇧", 3) to be "🇺🇸"
    expect T.truncate_width("🇺🇸🇬🇧", 4) to be "🇺🇸🇬🇧"
    expect T.truncate_width("👍🏽👍🏽", 2) to be "👍🏽"
    expect T.truncate_width("❤️❤️", 3) to be "❤️"
    expect T.truncate_width("1️⃣1️⃣", 3) to be "1️⃣"
end

test "truncate_width preserves combining sequences and zero-width marks"
    import sys_utf8_truncate as T
    expect T.truncate_width("e\u0301x", 0) to be ""
    expect T.truncate_width("e\u0301x", 1) to be "e\u0301"
    expect T.truncate_width("e\u0301x", 2) to be "e\u0301x"
    expect T.truncate_width("a\u0301b", 1) to be "a\u0301"
    expect T.truncate_width("a\u0301b", 2) to be "a\u0301b"
    expect T.truncate_width("e\u0301", 1) to be "e\u0301"
    expect T.truncate_width("e\u0301", 2) to be "e\u0301"
end

test "functions reject malformed text and invalid limits with specific messages"
    import sys_utf8_truncate as T

    set message to ""
    try
        T.byte_len(42)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: value must be text") to be yes

    set message to ""
    try
        T.char_count(nothing)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: value must be text") to be yes

    set message to ""
    try
        T.str_width(no)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: value must be text") to be yes

    set message to ""
    try
        T.char_width(nothing)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: character must be text") to be yes

    set message to ""
    try
        T.char_width(-1)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: code point must be at least 0") to be yes

    set message to ""
    try
        T.char_width(1.5)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: code point must be a whole number") to be yes

    set message to ""
    try
        T.char_width(1114112)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: code point must not exceed 1114111") to be yes

    set message to ""
    try
        T.char_width(55296)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: code point must not be a UTF-16 surrogate") to be yes
end

test "truncation rejects negative and fractional limits with specific messages"
    import sys_utf8_truncate as T

    set message to ""
    try
        T.truncate_bytes("abc", -1)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: byte limit must be at least 0") to be yes

    set message to ""
    try
        T.truncate_bytes("abc", 1.5)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: byte limit must be a whole number") to be yes

    set message to ""
    try
        T.truncate_bytes("abc", "2")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: byte limit must be a whole number") to be yes

    set message to ""
    try
        T.truncate_bytes(42, 0)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: value must be text") to be yes

    set message to ""
    try
        T.truncate_width("abc", -1)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: width limit must be at least 0") to be yes

    set message to ""
    try
        T.truncate_width("abc", 2.5)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: width limit must be a whole number") to be yes

    set message to ""
    try
        T.truncate_width(nothing, 2)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "sys_utf8_truncate: value must be text") to be yes

    expect T.truncate_bytes("", 0) to be ""
    expect T.truncate_width("", 0) to be ""
end
