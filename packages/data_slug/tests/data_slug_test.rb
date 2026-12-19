// Tests for the data_slug package.

test "data_slug: slugify_text normalizes words and accents"
    import data_slug as D
    expect D.slugify_text("  Hello, World!  ") to be "hello-world"
    expect D.slugify_text("Café déjà vu") to be "cafe-deja-vu"
    expect D.slugify_text("Crème brûlée") to be "creme-brulee"
    expect D.slugify_text("Über-cool") to be "uber-cool"
    expect D.slugify_text("Straße & Æther") to be "strasse-aether"
    expect D.slugify_text("Łódź -- 2026") to be "lodz-2026"
    expect D.slugify_text("Đorđe") to be "dorde"
end

test "data_slug: slugify_text collapses separators and trims hyphens"
    import data_slug as D
    expect D.slugify_text("foo___bar --- baz") to be "foo-bar-baz"
    expect D.slugify_text("Version 2.0 (final)") to be "version-2-0-final"
    expect D.slugify_text("C++ & C#") to be "c-c"
    expect D.slugify_text("--- Hello ---") to be "hello"
    expect D.slugify_text("multiple     spaces") to be "multiple-spaces"
end

test "data_slug: slugify_text handles empty and non-ASCII input"
    import data_slug as D
    expect D.slugify_text("") to be ""
    expect D.slugify_text("!!!") to be ""
    expect D.slugify_text("   ") to be ""
    expect D.slugify_text("日本語") to be ""
end

test "data_slug: normalize_whitespace trims and collapses runs"
    import data_slug as D
    expect D.normalize_whitespace("  alpha   beta  ") to be "alpha beta"
    expect D.normalize_whitespace("alpha\t\n beta") to be "alpha beta"
    expect D.normalize_whitespace("") to be ""
    expect D.normalize_whitespace("   \t\n  ") to be ""
end

test "data_slug: normalize_whitespace handles Unicode spaces"
    import data_slug as D
    expect D.normalize_whitespace("\u00a0a\u2003b\u3000") to be "a b"
    expect D.normalize_whitespace("\u2028line\u2029break") to be "line break"
end

test "data_slug: normalize_whitespace preserves non-whitespace text"
    import data_slug as D
    expect D.normalize_whitespace("café") to be "café"
    expect D.normalize_whitespace("a-b_c") to be "a-b_c"
    expect D.normalize_whitespace("日本語") to be "日本語"
end

test "data_slug: strip_diacritics maps accented letters to base ASCII"
    import data_slug as D
    expect D.strip_diacritics("Café naïve résumé") to be "Cafe naive resume"
    expect D.strip_diacritics("Crème Brûlée") to be "Creme Brulee"
    expect D.strip_diacritics("ÄÖÜ ß ÆØÅ") to be "AOU ss AEOA"
    expect D.strip_diacritics("ÆØÅ æøå") to be "AEOA aeoa"
end

test "data_slug: strip_diacritics expands ligatures and stroked letters"
    import data_slug as D
    expect D.strip_diacritics("Œuvre Þór ð Łódź Đorđe") to be "OEuvre THor d Lodz Dorde"
    expect D.strip_diacritics("Ĳsselmeer") to be "IJsselmeer"
    expect D.strip_diacritics("Ǆungla") to be "DZungla"
end

test "data_slug: strip_diacritics removes combining marks"
    import data_slug as D
    expect D.strip_diacritics("e\u0301") to be "e"
    expect D.strip_diacritics("a\u0308\u0301") to be "a"
    expect D.strip_diacritics("Cafe\u0301") to be "Cafe"
end

test "data_slug: strip_diacritics leaves plain and non-Latin text intact"
    import data_slug as D
    expect D.strip_diacritics("plain text 123") to be "plain text 123"
    expect D.strip_diacritics("日本語") to be "日本語"
    expect D.strip_diacritics("") to be ""
end

test "data_slug: transformations are idempotent"
    import data_slug as D
    expect D.slugify_text(D.slugify_text("Café déjà vu")) to be "cafe-deja-vu"
    expect D.normalize_whitespace(D.normalize_whitespace(" a  b ")) to be "a b"
    expect D.strip_diacritics(D.strip_diacritics("Café")) to be "Cafe"
end

test "data_slug: slugify_text rejects non-text input"
    import data_slug as D
    set caught to no
    try
        D.slugify_text(42)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "data_slug: normalize_whitespace rejects non-text input"
    import data_slug as D
    set caught to no
    try
        D.normalize_whitespace(nothing)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "data_slug: strip_diacritics rejects non-text input"
    import data_slug as D
    set caught to no
    try
        D.strip_diacritics(["text"])
    catch error
        set caught to yes
    end
    expect caught to be yes
end
