test "validate_label accepts ordinary LDH labels"
    import net_idna_label
    expect net_idna_label.validate_label("example") to be yes
    expect net_idna_label.validate_label("a") to be yes
    expect net_idna_label.validate_label("a1") to be yes
    expect net_idna_label.validate_label("A1-b2") to be yes
    expect net_idna_label.validate_label("123") to be yes
    expect net_idna_label.validate_label("3com") to be yes
    expect net_idna_label.validate_label("localhost") to be yes
end

test "validate_label accepts Unicode and canonical A-labels"
    import net_idna_label
    expect net_idna_label.validate_label("münchen") to be yes
    expect net_idna_label.validate_label("bücher") to be yes
    expect net_idna_label.validate_label("例え") to be yes
    expect net_idna_label.validate_label("παράδειγμα") to be yes
    expect net_idna_label.validate_label("xn--mnchen-3ya") to be yes
    expect net_idna_label.validate_label("XN--MNCHEN-3YA") to be yes
    expect net_idna_label.validate_label("xn--tda") to be yes
end

test "validate_label rejects malformed labels"
    import net_idna_label
    expect net_idna_label.validate_label("") to be no
    expect net_idna_label.validate_label("-bad") to be no
    expect net_idna_label.validate_label("bad-") to be no
    expect net_idna_label.validate_label("bad label") to be no
    expect net_idna_label.validate_label("bad_label") to be no
    expect net_idna_label.validate_label("bad.example") to be no
    expect net_idna_label.validate_label("bad/example") to be no
    expect net_idna_label.validate_label("bad..example") to be no
    expect net_idna_label.validate_label(".example") to be no
    expect net_idna_label.validate_label("xn--") to be no
    expect net_idna_label.validate_label("xn--abc-") to be no
    expect net_idna_label.validate_label("ab--cd") to be no
    expect net_idna_label.validate_label(42) to be no
    expect net_idna_label.validate_label(nothing) to be no
end

test "validate_label rejects non-canonical and unsafe A-labels"
    import net_idna_label
    expect net_idna_label.validate_label("xn--wca") to be no
    expect net_idna_label.validate_label("xn--7wa") to be no
    expect net_idna_label.validate_label("xn--ls8h") to be no
    expect net_idna_label.validate_label("xn--n3h") to be no
    expect net_idna_label.validate_label("xn--ab---epa") to be no
    expect net_idna_label.validate_label("xn--xn---epa") to be no
    expect net_idna_label.validate_label("xn--mnchen-3ya") to be yes
end

test "validate_label enforces the 63-octet label limit"
    import net_idna_label
    set label63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set label64 to label63 + "a"
    expect length(label63) to be 63
    expect net_idna_label.validate_label(label63) to be yes
    expect net_idna_label.validate_label(label64) to be no
    set e57 to ""
    set e_index to 0
    while e_index < 57
        set e57 to e57 + "é"
        set e_index to e_index + 1
    end
    set e58 to e57 + "é"
    expect length(net_idna_label.to_ascii(e57)) to be 63
    expect net_idna_label.validate_label(e57) to be yes
    expect net_idna_label.validate_label(e58) to be no
end

test "to_ascii converts Unicode labels to IDNA A-labels"
    import net_idna_label
    expect net_idna_label.to_ascii("münchen") to be "xn--mnchen-3ya"
    expect net_idna_label.to_ascii("bücher") to be "xn--bcher-kva"
    expect net_idna_label.to_ascii("mañana") to be "xn--maana-pta"
    expect net_idna_label.to_ascii("café") to be "xn--caf-dma"
    expect net_idna_label.to_ascii("ü") to be "xn--tda"
    expect net_idna_label.to_ascii("例え") to be "xn--r8jz45g"
    expect net_idna_label.to_ascii("日本語") to be "xn--wgv71a119e"
    expect net_idna_label.to_ascii("παράδειγμα") to be "xn--hxajbheg2az3al"
end

test "to_ascii lowercases and canonicalizes existing labels"
    import net_idna_label
    expect net_idna_label.to_ascii("Example") to be "example"
    expect net_idna_label.to_ascii("MÜNCHEN") to be "xn--mnchen-3ya"
    expect net_idna_label.to_ascii("XN--MNCHEN-3YA") to be "xn--mnchen-3ya"
    expect net_idna_label.to_ascii("xn--bcher-kva") to be "xn--bcher-kva"
    expect net_idna_label.to_ascii("XN--BCHER-KVA") to be "xn--bcher-kva"
end

test "to_ascii converts dot-separated names and preserves one trailing dot"
    import net_idna_label
    expect net_idna_label.to_ascii("münchen.de") to be "xn--mnchen-3ya.de"
    expect net_idna_label.to_ascii("bücher.example") to be "xn--bcher-kva.example"
    expect net_idna_label.to_ascii("例え.テスト") to be "xn--r8jz45g.xn--zckzah"
    expect net_idna_label.to_ascii("日本語.jp") to be "xn--wgv71a119e.jp"
    expect net_idna_label.to_ascii("Example.COM") to be "example.com"
    expect net_idna_label.to_ascii("Example.COM.") to be "example.com."
    expect net_idna_label.to_ascii(".") to be "."
end

test "to_ascii rejects malformed and oversized input"
    import net_idna_label
    expect net_idna_label.to_ascii("") to be nothing
    expect net_idna_label.to_ascii("bad..example") to be nothing
    expect net_idna_label.to_ascii(".example") to be nothing
    expect net_idna_label.to_ascii("example..") to be nothing
    expect net_idna_label.to_ascii("example.com..") to be nothing
    expect net_idna_label.to_ascii("-bad.example") to be nothing
    expect net_idna_label.to_ascii("bad-.example") to be nothing
    expect net_idna_label.to_ascii("bad label.example") to be nothing
    expect net_idna_label.to_ascii("bad_label.example") to be nothing
    expect net_idna_label.to_ascii("ab--cd.example") to be nothing
    expect net_idna_label.to_ascii("xn--.example") to be nothing
    expect net_idna_label.to_ascii("xn--abc-.example") to be nothing
    expect net_idna_label.to_ascii(42) to be nothing
    expect net_idna_label.to_ascii(nothing) to be nothing
end

test "to_ascii enforces name length limits"
    import net_idna_label
    set label63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set label62 to text.slice(label63, 0, 62)
    set label61 to text.slice(label63, 0, 61)
    set long_name to label63 + "." + label63 + "." + label63 + "." + label63
    set over_name to label63 + "." + label63 + "." + label63 + "." + label62
    set fit_name to label63 + "." + label63 + "." + label63 + "." + label61
    expect length(long_name) to be 255
    expect net_idna_label.to_ascii(long_name) to be nothing
    expect length(over_name) to be 254
    expect net_idna_label.to_ascii(over_name) to be nothing
    expect length(fit_name) to be 253
    expect net_idna_label.to_ascii(fit_name) to be fit_name
    expect net_idna_label.to_ascii(fit_name + ".") to be fit_name + "."
end

test "to_unicode decodes A-labels"
    import net_idna_label
    expect net_idna_label.to_unicode("xn--mnchen-3ya") to be "münchen"
    expect net_idna_label.to_unicode("xn--bcher-kva") to be "bücher"
    expect net_idna_label.to_unicode("xn--maana-pta") to be "mañana"
    expect net_idna_label.to_unicode("xn--r8jz45g") to be "例え"
    expect net_idna_label.to_unicode("xn--wgv71a119e") to be "日本語"
    expect net_idna_label.to_unicode("xn--tda") to be "ü"
    expect net_idna_label.to_unicode("XN--MNCHEN-3YA") to be "münchen"
end

test "to_unicode passes through plain labels and normalizes case"
    import net_idna_label
    expect net_idna_label.to_unicode("example") to be "example"
    expect net_idna_label.to_unicode("Example") to be "example"
    expect net_idna_label.to_unicode("MÜNCHEN") to be "münchen"
    expect net_idna_label.to_unicode("münchen") to be "münchen"
    expect net_idna_label.to_unicode("xn--mnchen-3ya.de") to be "münchen.de"
    expect net_idna_label.to_unicode("xn--r8jz45g.xn--zckzah") to be "例え.テスト"
    expect net_idna_label.to_unicode("Example.COM.") to be "example.com."
    expect net_idna_label.to_unicode(".") to be "."
end

test "to_unicode rejects malformed and non-canonical input"
    import net_idna_label
    expect net_idna_label.to_unicode("") to be nothing
    expect net_idna_label.to_unicode("bad..example") to be nothing
    expect net_idna_label.to_unicode("-bad.example") to be nothing
    expect net_idna_label.to_unicode("bad-.example") to be nothing
    expect net_idna_label.to_unicode("example..") to be nothing
    expect net_idna_label.to_unicode("xn--") to be nothing
    expect net_idna_label.to_unicode("xn--abc-") to be nothing
    expect net_idna_label.to_unicode("xn--.example") to be nothing
    expect net_idna_label.to_unicode("xn--wca") to be nothing
    expect net_idna_label.to_unicode("xn--7wa") to be nothing
    expect net_idna_label.to_unicode("xn--ls8h") to be nothing
    expect net_idna_label.to_unicode("xn--n3h") to be nothing
    expect net_idna_label.to_unicode(42) to be nothing
    expect net_idna_label.to_unicode(nothing) to be nothing
end

test "normalize_label produces canonical lowercase ASCII"
    import net_idna_label
    expect net_idna_label.normalize_label("Example") to be "example"
    expect net_idna_label.normalize_label("  Example  ") to be "example"
    expect net_idna_label.normalize_label("MÜNCHEN") to be "xn--mnchen-3ya"
    expect net_idna_label.normalize_label(" münchen ") to be "xn--mnchen-3ya"
    expect net_idna_label.normalize_label("XN--MNCHEN-3YA") to be "xn--mnchen-3ya"
    expect net_idna_label.normalize_label("localhost") to be "localhost"
end

test "normalize_label rejects malformed input"
    import net_idna_label
    expect net_idna_label.normalize_label("") to be nothing
    expect net_idna_label.normalize_label("   ") to be nothing
    expect net_idna_label.normalize_label("bad.label") to be nothing
    expect net_idna_label.normalize_label("bad..label") to be nothing
    expect net_idna_label.normalize_label("-bad") to be nothing
    expect net_idna_label.normalize_label("bad-") to be nothing
    expect net_idna_label.normalize_label("bad_") to be nothing
    expect net_idna_label.normalize_label(42) to be nothing
    expect net_idna_label.normalize_label(nothing) to be nothing
end

test "labels round-trip between Unicode and ASCII"
    import net_idna_label
    set labels to ["münchen", "bücher", "mañana", "café", "例え", "日本語", "παράδειγμα", "ü"]
    for each label in labels
        set ascii to net_idna_label.to_ascii(label)
        expect net_idna_label.to_unicode(ascii) to be label
        expect net_idna_label.normalize_label(label) to be ascii
    end
end

test "Unicode label validation rejects non-IDNA code points"
    import net_idna_label
    expect net_idna_label.to_ascii("☃") to be nothing
    expect net_idna_label.to_ascii("😀") to be nothing
    expect net_idna_label.to_ascii("💩") to be nothing
    expect net_idna_label.to_ascii("a\u00ADb") to be nothing
    expect net_idna_label.to_ascii("a\u200Db") to be nothing
    expect net_idna_label.to_ascii("\uFF21\uFF22\uFF23") to be nothing
    expect net_idna_label.to_ascii("\u212B") to be nothing
    expect net_idna_label.to_ascii("\u2460") to be nothing
    expect net_idna_label.to_ascii("\u2160") to be nothing
    expect net_idna_label.to_ascii("\uFB01") to be nothing
    expect net_idna_label.to_ascii("\u037A") to be nothing
    expect net_idna_label.to_ascii("\u03F5") to be nothing
    expect net_idna_label.to_ascii("a\u05D0") to be nothing
    expect net_idna_label.to_ascii("\u05D0a") to be nothing
    expect net_idna_label.to_ascii("e\u0301") to be nothing
    expect net_idna_label.to_ascii("\u00E9") to be "xn--9ca"
    expect net_idna_label.validate_label("☃") to be no
    expect net_idna_label.validate_label("😀") to be no
    expect net_idna_label.validate_label("a\u00ADb") to be no
    expect net_idna_label.validate_label("\uFF21\uFF22\uFF23") to be no
    expect net_idna_label.validate_label("\u037A") to be no
    expect net_idna_label.validate_label("\u03F5") to be no
    expect net_idna_label.validate_label("e\u0301") to be no
    expect net_idna_label.validate_label("\u00E9") to be yes
end

test "Unicode label validation rejects disallowed mark and modifier ranges"
    import net_idna_label
    set bad_labels to ["\u0640", "\u07FA", "\u3031", "\u3032", "\u3033", "\u3034", "\u3035", "\u303B"]
    for each bad_label in bad_labels
        expect net_idna_label.to_ascii(bad_label) to be nothing
        expect net_idna_label.validate_label(bad_label) to be no
        expect net_idna_label.normalize_label(bad_label) to be nothing
    end
end

test "RTL labels are accepted only with valid numeral and direction rules"
    import net_idna_label
    expect net_idna_label.validate_label("\u05E9\u05DC\u05D5\u05DD") to be yes
    expect net_idna_label.to_ascii("\u0645\u062B\u0627\u0644") to be "xn--mgbh0fb"
    expect net_idna_label.to_unicode("xn--mgbh0fb") to be "\u0645\u062B\u0627\u0644"
    expect net_idna_label.to_ascii("\u0645\u062B\u0627\u0644\u06611") to be nothing
    expect net_idna_label.to_ascii("\u0645\u062B\u0627\u0644\u0031\u0662") to be nothing
    expect net_idna_label.to_ascii("\u0645\u062B\u0627\u0644\u0966") to be nothing
    expect net_idna_label.validate_label("\u0645\u062B\u0627\u0644\u06611") to be no
    expect net_idna_label.validate_label("\u0645\u062B\u0627\u0644\u0031\u0662") to be no
end

test "extended Arabic-Indic digits and Arabic-Indic labels are accepted"
    import net_idna_label
    expect net_idna_label.to_ascii("\u06F3\u06F6\u06F0") to be "xn--dmbfj"
    expect net_idna_label.to_unicode("xn--dmbfj") to be "\u06F3\u06F6\u06F0"
    expect net_idna_label.validate_label("\u06F3\u06F6\u06F0") to be yes
    expect net_idna_label.validate_label("\u06F7") to be yes
end

test "Thai, Lao, and Cherokee labels are canonicalized"
    import net_idna_label
    expect net_idna_label.to_ascii("ทำ") to be "xn--o3c8c0d"
    expect net_idna_label.to_ascii("ກຳ") to be "xn--p6c2h8c"
    expect net_idna_label.to_ascii("กำ") to be "xn--12c2h8c"
    expect net_idna_label.to_ascii("ᏣᎳᎩ") to be "xn--f9dt7l"
    expect net_idna_label.to_ascii("ꮳꮃꭹ") to be "xn--f9dt7l"
    expect net_idna_label.to_ascii("XN--F9DT7L") to be "xn--f9dt7l"
    expect net_idna_label.to_ascii("xn--o3c8c0d") to be "xn--o3c8c0d"
    expect net_idna_label.to_ascii("xn--o3c0d") to be nothing
    expect net_idna_label.to_ascii("\u0E33") to be nothing
    expect net_idna_label.to_ascii("\u0EB3") to be nothing
    expect net_idna_label.to_ascii(net_idna_label.to_unicode("xn--f9dt7l")) to be "xn--f9dt7l"
end

test "overlong A-labels are rejected"
    import net_idna_label
    set long_alabel to "xn--"
    set a_index to 0
    while a_index < 1024
        set long_alabel to long_alabel + "a"
        set a_index to a_index + 1
    end
    expect net_idna_label.to_ascii(long_alabel) to be nothing
    expect net_idna_label.to_unicode(long_alabel) to be nothing
    expect net_idna_label.validate_label(long_alabel) to be no
    expect net_idna_label.normalize_label(long_alabel) to be nothing
end

test "A-label length boundary is 63 octets for to_unicode as well"
    import net_idna_label
    set u57 to ""
    set u_index to 0
    while u_index < 57
        set u57 to u57 + "ü"
        set u_index to u_index + 1
    end
    set u58 to u57 + "ü"
    set a57 to net_idna_label.to_ascii(u57)
    set a58 to a57 + "a"
    expect length(a57) to be 63
    expect length(a58) to be 64
    expect net_idna_label.to_ascii(u57) to be a57
    expect net_idna_label.to_unicode(a57) to be u57
    expect net_idna_label.to_ascii(net_idna_label.to_unicode(a57)) to be a57
    expect net_idna_label.to_ascii(u58) to be nothing
    expect net_idna_label.to_unicode(a58) to be nothing
    expect net_idna_label.to_ascii(net_idna_label.to_unicode(a58)) to be nothing
    expect net_idna_label.validate_label(a58) to be no
    expect net_idna_label.normalize_label(a58) to be nothing
end

test "non-NFC Unicode labels and A-labels are rejected"
    import net_idna_label
    set non_nfc to ["\u1F71", "\u0958", "\u09DC"]
    for each label in non_nfc
        expect net_idna_label.to_ascii(label) to be nothing
        expect net_idna_label.validate_label(label) to be no
        expect net_idna_label.normalize_label(label) to be nothing
    end
    expect net_idna_label.to_unicode("xn--lqg") to be nothing
    expect net_idna_label.to_unicode("xn--y3b") to be nothing
    expect net_idna_label.to_unicode("xn--q7b") to be nothing
    expect net_idna_label.to_ascii("xn--lqg") to be nothing
    expect net_idna_label.validate_label("xn--lqg") to be no
    expect net_idna_label.to_ascii("\u03AC") to be "xn--hxa"
    expect net_idna_label.to_unicode("xn--hxa") to be "\u03AC"
end

test "NFKC-unstable compatibility code points are rejected"
    import net_idna_label
    set compatibility to ["\u10FC", "\u2C7C", "\u1E9B"]
    for each label in compatibility
        expect net_idna_label.to_ascii(label) to be nothing
        expect net_idna_label.validate_label(label) to be no
        expect net_idna_label.normalize_label(label) to be nothing
    end
    expect net_idna_label.to_unicode("xn--hkg") to be nothing
    expect net_idna_label.to_unicode("xn--upd") to be nothing
    expect net_idna_label.to_unicode("xn--zgj") to be nothing
    expect net_idna_label.validate_label("xn--hkg") to be no
end

test "UTS46 dot-equivalent separators are mapped for hostnames"
    import net_idna_label
    set dots to ["\u3002", "\uFF0E", "\uFF61"]
    for each dot in dots
        expect net_idna_label.to_ascii("例え" + dot + "テスト") to be "xn--r8jz45g.xn--zckzah"
        expect net_idna_label.to_ascii("例え" + dot + "テスト" + dot) to be "xn--r8jz45g.xn--zckzah."
        expect net_idna_label.to_unicode("例え" + dot + "テスト") to be "例え.テスト"
        expect net_idna_label.to_unicode("xn--r8jz45g" + dot + "xn--zckzah") to be "例え.テスト"
        expect net_idna_label.validate_label("例え" + dot + "テスト") to be no
        expect net_idna_label.normalize_label("例え" + dot + "テスト") to be nothing
    end
end

test "scripts requiring combining marks are documented as out of subset"
    import net_idna_label
    expect net_idna_label.to_ascii("उदाहरण.भारत") to be nothing
    expect net_idna_label.validate_label("उदाहरण") to be no
    expect net_idna_label.to_unicode("उदाहरण.भारत") to be nothing
end

test "control characters and path separators are rejected in labels"
    import net_idna_label
    set bad_inputs to ["bad\u0000label", "bad\tlabel", "bad\nlabel", "bad label", "bad/example", "bad\\example", "bad_label", "bad:label"]
    for each bad_input in bad_inputs
        expect net_idna_label.to_ascii(bad_input) to be nothing
        expect net_idna_label.to_unicode(bad_input) to be nothing
        expect net_idna_label.validate_label(bad_input) to be no
        expect net_idna_label.normalize_label(bad_input) to be nothing
    end
end

test "A-labels must not decode to an ASCII-only payload"
    import net_idna_label
    expect net_idna_label.to_ascii("xn--example-") to be nothing
    expect net_idna_label.to_unicode("xn--example-") to be nothing
    expect net_idna_label.validate_label("xn--example-") to be no
    expect net_idna_label.normalize_label("xn--example-") to be nothing
    expect net_idna_label.to_ascii("XN--EXAMPLE-") to be nothing
    expect net_idna_label.to_unicode("XN--EXAMPLE-") to be nothing
end

test "hyphen-only and edge-hyphen labels are rejected"
    import net_idna_label
    set bad_hyphens to ["-", "--", "---", "-a", "a-", "-a-"]
    for each bad_hyphen in bad_hyphens
        expect net_idna_label.to_ascii(bad_hyphen) to be nothing
        expect net_idna_label.to_unicode(bad_hyphen) to be nothing
        expect net_idna_label.validate_label(bad_hyphen) to be no
        expect net_idna_label.normalize_label(bad_hyphen) to be nothing
    end
end

test "mixed-case Unicode and A-label hostnames normalize consistently"
    import net_idna_label
    expect net_idna_label.to_ascii("BÜCHER.Example.") to be "xn--bcher-kva.example."
    expect net_idna_label.to_unicode("XN--BCHER-KVA.EXAMPLE.") to be "bücher.example."
    expect net_idna_label.to_unicode("XN--R8JZ45G.XN--ZCKZAH") to be "例え.テスト"
    expect net_idna_label.normalize_label("  BÜCHER  ") to be "xn--bcher-kva"
end

test "UTS46 case folding canonicalizes Cyrillic Extended-C and Greek iota-subscript forms"
    import net_idna_label
    expect net_idna_label.to_ascii("\u1C80") to be "xn--b1a"
    expect net_idna_label.to_unicode("xn--b1a") to be "\u0432"
    expect net_idna_label.to_ascii("\u1C81") to be "xn--d1a"
    expect net_idna_label.to_ascii("\u1C88") to be "xn--xw8a"
    expect net_idna_label.to_ascii("a\u1F91") to be "xn--a-gmb161s"
    expect net_idna_label.to_unicode("xn--a-gmb161s") to be "a\u1F21\u03B9"
    expect net_idna_label.validate_label("\u1C80") to be yes
    expect net_idna_label.validate_label("a\u1F91") to be yes
    expect net_idna_label.validate_label("xn--b1a") to be yes
    expect net_idna_label.validate_label("xn--a-gmb161s") to be yes
end

test "non-canonical case-folding A-labels are rejected"
    import net_idna_label
    expect net_idna_label.to_ascii("xn--23f") to be nothing
    expect net_idna_label.to_unicode("xn--23f") to be nothing
    expect net_idna_label.validate_label("xn--23f") to be no
    expect net_idna_label.normalize_label("xn--23f") to be nothing
    expect net_idna_label.to_ascii("xn--a-r8m") to be nothing
    expect net_idna_label.to_unicode("xn--a-r8m") to be nothing
    expect net_idna_label.validate_label("xn--a-r8m") to be no
    expect net_idna_label.normalize_label("xn--a-r8m") to be nothing
end

test "Greek sigma mapping does not conflate capital and final sigma"
    import net_idna_label
    expect net_idna_label.to_ascii("a\u03A3") to be "xn--a-0mb"
    expect net_idna_label.to_ascii("a\u03C2") to be "xn--a-ymb"
    expect net_idna_label.to_unicode("xn--a-0mb") to be "a\u03C3"
    expect net_idna_label.to_unicode("xn--a-ymb") to be "a\u03C2"
    expect net_idna_label.validate_label("xn--a-0mb") to be yes
    expect net_idna_label.validate_label("xn--a-ymb") to be yes
    expect net_idna_label.to_ascii("\u03A3") to be "xn--4xa"
    expect net_idna_label.to_unicode("xn--4xa") to be "\u03C3"
    expect net_idna_label.to_ascii("\u039F\u03A3") to be "xn--0xai"
end

test "all Greek ypogegrammeni forms are canonicalized"
    import net_idna_label
    set g_inputs to ["\u1FB2", "\u1FB3", "\u1FB4", "\u1FB7", "\u1FBC", "\u1FC2", "\u1FC3", "\u1FC4", "\u1FC7", "\u1FCC", "\u1FF2", "\u1FF3", "\u1FF4", "\u1FF7", "\u1FFC"]
    set g_asciis to ["xn--uxa303l", "xn--mxaq", "xn--hxa0a", "xn--uxa344l", "xn--mxaq", "xn--uxa113l", "xn--sxae", "xn--jxaw", "xn--uxa574l", "xn--sxae", "xn--uxa723l", "xn--uxa5a", "xn--uxa5b", "xn--uxa175l", "xn--uxa5a"]
    set g_unicodes to ["\u1F70\u03B9", "\u03B1\u03B9", "\u03AC\u03B9", "\u1FB6\u03B9", "\u03B1\u03B9", "\u1F74\u03B9", "\u03B7\u03B9", "\u03AE\u03B9", "\u1FC6\u03B9", "\u03B7\u03B9", "\u1F7C\u03B9", "\u03C9\u03B9", "\u03CE\u03B9", "\u1FF6\u03B9", "\u03C9\u03B9"]
    set g_index to 0
    while g_index < 15
        expect net_idna_label.to_ascii(g_inputs[g_index]) to be g_asciis[g_index]
        expect net_idna_label.to_unicode(g_asciis[g_index]) to be g_unicodes[g_index]
        expect net_idna_label.to_unicode(g_inputs[g_index]) to be g_unicodes[g_index]
        expect net_idna_label.validate_label(g_inputs[g_index]) to be yes
        expect net_idna_label.normalize_label(g_inputs[g_index]) to be g_asciis[g_index]
        set g_index to g_index + 1
    end
end

test "to_unicode rejects non-NFC compatibility symbols instead of transliterating them"
    import net_idna_label
    expect net_idna_label.to_unicode("\u2126") to be nothing
    expect net_idna_label.to_unicode("\u212A") to be nothing
    expect net_idna_label.to_unicode("\u212B") to be nothing
    expect net_idna_label.to_unicode("\u2126.example") to be nothing
    expect net_idna_label.to_unicode("\u212A.example") to be nothing
    expect net_idna_label.to_unicode("\u212B.example") to be nothing
end

test "oversized Unicode labels are rejected before mapping work"
    import net_idna_label
    set big64 to ""
    set big_index to 0
    while big_index < 64
        set big64 to big64 + "ü"
        set big_index to big_index + 1
    end
    expect net_idna_label.to_ascii(big64) to be nothing
    expect net_idna_label.to_unicode(big64) to be nothing
    expect net_idna_label.validate_label(big64) to be no
    expect net_idna_label.normalize_label(big64) to be nothing
    set huge to ""
    set huge_index to 0
    while huge_index < 512
        set huge to huge + "ü"
        set huge_index to huge_index + 1
    end
    expect net_idna_label.to_ascii(huge) to be nothing
    expect net_idna_label.to_unicode(huge) to be nothing
    expect net_idna_label.validate_label(huge) to be no
    expect net_idna_label.normalize_label(huge) to be nothing
end

test "oversized hostname input is rejected before per-label conversion"
    import net_idna_label
    set host to ""
    set host_index to 0
    while host_index < 512
        set host to host + "ü."
        set host_index to host_index + 1
    end
    expect net_idna_label.to_ascii(host) to be nothing
    expect net_idna_label.to_unicode(host) to be nothing
end

test "control characters and whitespace are rejected everywhere"
    import net_idna_label
    expect net_idna_label.validate_label("a\u0000b") to be no
    expect net_idna_label.validate_label("a\u001Fb") to be no
    expect net_idna_label.validate_label("a\u007Fb") to be no
    expect net_idna_label.validate_label("a\u0080b") to be no
    expect net_idna_label.validate_label("a\u009Fb") to be no
    expect net_idna_label.validate_label("a b") to be no
    expect net_idna_label.validate_label("a\tb") to be no
    expect net_idna_label.validate_label("a\nb") to be no
    expect net_idna_label.validate_label("a\rb") to be no
    expect net_idna_label.validate_label("a\u00A0b") to be no
    expect net_idna_label.validate_label("a\u2003b") to be no
    expect net_idna_label.validate_label("a\u3000b") to be no
    expect net_idna_label.to_ascii("a\u0000b") to be nothing
    expect net_idna_label.to_ascii("a\u007Fb") to be nothing
    expect net_idna_label.to_ascii("a\u0085b") to be nothing
    expect net_idna_label.to_ascii("a b") to be nothing
    expect net_idna_label.to_ascii("a\tb") to be nothing
    expect net_idna_label.to_ascii("a\nb") to be nothing
    expect net_idna_label.to_ascii("a\rb") to be nothing
    expect net_idna_label.to_unicode("a\u0000b") to be nothing
    expect net_idna_label.to_unicode("a b") to be nothing
    expect net_idna_label.normalize_label("a\u0000b") to be nothing
    expect net_idna_label.normalize_label("a b") to be nothing
end

test "noncharacter and invisible separator code points are rejected"
    import net_idna_label
    expect net_idna_label.validate_label("a\uFDD0b") to be no
    expect net_idna_label.validate_label("a\uFDEFb") to be no
    expect net_idna_label.validate_label("a\uFFFEb") to be no
    expect net_idna_label.validate_label("a\uFFFFb") to be no
    expect net_idna_label.validate_label("a\u200Bb") to be no
    expect net_idna_label.validate_label("a\u200Cb") to be no
    expect net_idna_label.validate_label("a\u200Db") to be no
    expect net_idna_label.validate_label("a\u2060b") to be no
    expect net_idna_label.validate_label("a\uFEFFb") to be no
    expect net_idna_label.to_ascii("a\uFDD0b") to be nothing
    expect net_idna_label.to_ascii("a\uFFFEb") to be nothing
    expect net_idna_label.to_ascii("a\u200Bb") to be nothing
    expect net_idna_label.to_ascii("a\u2060b") to be nothing
    expect net_idna_label.to_unicode("a\uFEFFb") to be nothing
end

test "hyphen placement and reserved prefix rules are enforced"
    import net_idna_label
    expect net_idna_label.validate_label("-") to be no
    expect net_idna_label.validate_label("--") to be no
    expect net_idna_label.validate_label("a-") to be no
    expect net_idna_label.validate_label("-a") to be no
    expect net_idna_label.validate_label("a--") to be no
    expect net_idna_label.validate_label("--a") to be no
    expect net_idna_label.validate_label("ab--") to be no
    expect net_idna_label.validate_label("ab--cd") to be no
    expect net_idna_label.validate_label("xy--zz") to be no
    expect net_idna_label.validate_label("a--b") to be yes
    expect net_idna_label.validate_label("a-b-c") to be yes
    expect net_idna_label.validate_label("0--0") to be yes
    expect net_idna_label.to_ascii("-") to be nothing
    expect net_idna_label.to_ascii("--") to be nothing
    expect net_idna_label.to_ascii("a--b") to be "a--b"
    expect net_idna_label.to_ascii("ab--cd") to be nothing
    expect net_idna_label.to_ascii("ab--") to be nothing
    expect net_idna_label.to_ascii("--ab") to be nothing
    expect net_idna_label.to_unicode("a--b") to be "a--b"
    expect net_idna_label.normalize_label("a--b") to be "a--b"
    expect net_idna_label.normalize_label("ab--cd") to be nothing
end

test "punycode and A-label malformed inputs are rejected"
    import net_idna_label
    expect net_idna_label.to_ascii("xn--") to be nothing
    expect net_idna_label.to_ascii("XN--") to be nothing
    expect net_idna_label.to_ascii("xn---") to be nothing
    expect net_idna_label.to_ascii("xn--a-") to be nothing
    expect net_idna_label.to_ascii("xn--a--") to be nothing
    expect net_idna_label.to_ascii("xn--*") to be nothing
    expect net_idna_label.to_ascii("xn--ä") to be nothing
    expect net_idna_label.to_unicode("xn--") to be nothing
    expect net_idna_label.to_unicode("XN--") to be nothing
    expect net_idna_label.to_unicode("xn---") to be nothing
    expect net_idna_label.to_unicode("xn--a-") to be nothing
    expect net_idna_label.to_unicode("xn--*") to be nothing
    expect net_idna_label.validate_label("xn--") to be no
    expect net_idna_label.validate_label("xn---") to be no
    expect net_idna_label.validate_label("xn--*") to be no
    expect net_idna_label.normalize_label("xn--") to be nothing
    expect net_idna_label.normalize_label("xn--*") to be nothing
end

test "dot-equivalent separators are hostname delimiters but invalid as labels"
    import net_idna_label
    expect net_idna_label.to_ascii("。") to be "."
    expect net_idna_label.to_ascii("．") to be "."
    expect net_idna_label.to_ascii("｡") to be "."
    expect net_idna_label.to_ascii("a。b") to be "a.b"
    expect net_idna_label.to_ascii("a．b") to be "a.b"
    expect net_idna_label.to_ascii("a｡b") to be "a.b"
    expect net_idna_label.to_ascii("a。b。") to be "a.b."
    expect net_idna_label.to_unicode("a。b。") to be "a.b."
    expect net_idna_label.validate_label("。") to be no
    expect net_idna_label.validate_label("．") to be no
    expect net_idna_label.validate_label("｡") to be no
    expect net_idna_label.validate_label("a。b") to be no
    expect net_idna_label.normalize_label("。") to be nothing
    expect net_idna_label.normalize_label("a。b") to be nothing
end

test "hostname and label structural edge cases are rejected"
    import net_idna_label
    expect net_idna_label.to_ascii(".") to be "."
    expect net_idna_label.to_unicode(".") to be "."
    expect net_idna_label.to_ascii("..") to be nothing
    expect net_idna_label.to_unicode("..") to be nothing
    expect net_idna_label.to_ascii("a..b") to be nothing
    expect net_idna_label.to_unicode("a..b") to be nothing
    expect net_idna_label.to_ascii(".a") to be nothing
    expect net_idna_label.to_unicode(".a") to be nothing
    expect net_idna_label.to_ascii("a.") to be "a."
    expect net_idna_label.to_unicode("a.") to be "a."
    expect net_idna_label.to_ascii("a.b..") to be nothing
    expect net_idna_label.to_unicode("a.b..") to be nothing
    expect net_idna_label.to_ascii("a.b.c") to be "a.b.c"
    expect net_idna_label.to_unicode("a.b.c") to be "a.b.c"
    expect net_idna_label.to_ascii("A.B.C") to be "a.b.c"
    expect net_idna_label.to_unicode("A.B.C") to be "a.b.c"
    expect net_idna_label.validate_label("a.b") to be no
    expect net_idna_label.normalize_label("a.b") to be nothing
end

test "ASCII case mapping and trimming boundaries"
    import net_idna_label
    expect net_idna_label.to_ascii("LOCALHOST") to be "localhost"
    expect net_idna_label.to_ascii("MiXeD123") to be "mixed123"
    expect net_idna_label.to_unicode("LOCALHOST") to be "localhost"
    expect net_idna_label.normalize_label("LOCALHOST") to be "localhost"
    expect net_idna_label.normalize_label("\tLOCALHOST\n") to be "localhost"
    expect net_idna_label.normalize_label("  münchen  ") to be "xn--mnchen-3ya"
    expect net_idna_label.normalize_label("   ") to be nothing
    expect net_idna_label.to_ascii(" leading") to be nothing
    expect net_idna_label.to_ascii("trailing ") to be nothing
    expect net_idna_label.to_unicode(" leading") to be nothing
    expect net_idna_label.validate_label(" leading") to be no
end

test "numeric and alphanumeric label boundaries"
    import net_idna_label
    expect net_idna_label.validate_label("0") to be yes
    expect net_idna_label.validate_label("9") to be yes
    expect net_idna_label.validate_label("0-9") to be yes
    expect net_idna_label.validate_label("123456") to be yes
    expect net_idna_label.validate_label("000") to be yes
    expect net_idna_label.to_ascii("0") to be "0"
    expect net_idna_label.to_ascii("123-456") to be "123-456"
    expect net_idna_label.to_unicode("123-456") to be "123-456"
    expect net_idna_label.normalize_label("123-456") to be "123-456"
    expect net_idna_label.validate_label("63octetlabel012345678901234567890123456789012345678901234567") to be yes
end

test "unicode casefold and canonicalization edge cases"
    import net_idna_label
    expect net_idna_label.to_ascii("ß") to be "xn--zca"
    expect net_idna_label.to_unicode("xn--zca") to be "ß"
    expect net_idna_label.to_ascii("ẞ") to be "xn--zca"
    expect net_idna_label.to_ascii("ς") to be "xn--3xa"
    expect net_idna_label.to_ascii("Σ") to be "xn--4xa"
    expect net_idna_label.to_ascii("σ") to be "xn--4xa"
    expect net_idna_label.to_unicode("xn--3xa") to be "ς"
    expect net_idna_label.to_unicode("xn--4xa") to be "σ"
    expect net_idna_label.validate_label("ß") to be yes
    expect net_idna_label.validate_label("ẞ") to be yes
    expect net_idna_label.validate_label("ς") to be yes
    expect net_idna_label.normalize_label("ẞ") to be "xn--zca"
    expect net_idna_label.normalize_label("ß") to be "xn--zca"
end

test "invalid compatibility and punctuation-like code points are rejected"
    import net_idna_label
    expect net_idna_label.to_ascii("ﬁ") to be nothing
    expect net_idna_label.to_ascii("ﬀ") to be nothing
    expect net_idna_label.to_ascii("Ⅰ") to be nothing
    expect net_idna_label.to_ascii("ⓐ") to be nothing
    expect net_idna_label.to_ascii("⒈") to be nothing
    expect net_idna_label.to_ascii("。label") to be nothing
    expect net_idna_label.to_ascii("label。") to be "label."
    expect net_idna_label.validate_label("ﬁ") to be no
    expect net_idna_label.validate_label("Ⅰ") to be no
    expect net_idna_label.validate_label("ⓐ") to be no
    expect net_idna_label.normalize_label("ﬁ") to be nothing
end

test "type and empty-input error paths"
    import net_idna_label
    expect net_idna_label.validate_label("") to be no
    expect net_idna_label.validate_label(nothing) to be no
    expect net_idna_label.validate_label(0) to be no
    expect net_idna_label.validate_label(yes) to be no
    expect net_idna_label.to_ascii("") to be nothing
    expect net_idna_label.to_ascii(nothing) to be nothing
    expect net_idna_label.to_ascii(0) to be nothing
    expect net_idna_label.to_ascii(no) to be nothing
    expect net_idna_label.to_unicode("") to be nothing
    expect net_idna_label.to_unicode(nothing) to be nothing
    expect net_idna_label.to_unicode(1) to be nothing
    expect net_idna_label.to_unicode(yes) to be nothing
    expect net_idna_label.normalize_label("") to be nothing
    expect net_idna_label.normalize_label(nothing) to be nothing
    expect net_idna_label.normalize_label(1) to be nothing
    expect net_idna_label.normalize_label(no) to be nothing
end

test "hostname length boundaries around 253 ASCII octets"
    import net_idna_label
    set h63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set h62 to text.slice(h63, 0, 62)
    set h61 to text.slice(h63, 0, 61)
    set name253 to h63 + "." + h63 + "." + h63 + "." + h61
    set name254 to h63 + "." + h63 + "." + h63 + "." + h62
    set name255 to h63 + "." + h63 + "." + h63 + "." + h63
    expect length(name253) to be 253
    expect length(name254) to be 254
    expect length(name255) to be 255
    expect net_idna_label.to_ascii(name253) to be name253
    expect net_idna_label.to_ascii(name253 + ".") to be name253 + "."
    expect net_idna_label.to_unicode(name253) to be name253
    expect net_idna_label.to_unicode(name253 + ".") to be name253 + "."
    expect net_idna_label.to_ascii(name254) to be nothing
    expect net_idna_label.to_unicode(name254) to be nothing
    expect net_idna_label.to_ascii(name255) to be nothing
    expect net_idna_label.to_unicode(name255) to be nothing
end

test "unicode hostnames enforce ASCII length after IDNA encoding"
    import net_idna_label
    set u_label to "bücher"
    set u_name to u_label + "." + u_label + "." + u_label + "." + u_label
    set u_ascii to net_idna_label.to_ascii(u_name)
    expect u_ascii to be "xn--bcher-kva.xn--bcher-kva.xn--bcher-kva.xn--bcher-kva"
    expect net_idna_label.to_unicode(u_ascii) to be "bücher.bücher.bücher.bücher"
    set long63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set long61 to text.slice(long63, 0, 61)
    set unicode_tail to "münchen"
    set unicode_name_253 to long63 + "." + long63 + "." + long63 + "." + long61
    expect net_idna_label.to_ascii(unicode_name_253) to be unicode_name_253
    set encoded_tail to net_idna_label.to_ascii(unicode_tail)
    set unicode_name_ascii to long63 + "." + long63 + "." + long63 + "." + encoded_tail
    expect net_idna_label.to_ascii(long63 + "." + long63 + "." + long63 + "." + unicode_tail) to be unicode_name_ascii
    expect length(unicode_name_ascii) < 253 to be yes
    expect net_idna_label.to_unicode(unicode_name_ascii) to be long63 + "." + long63 + "." + long63 + "." + unicode_tail
end

test "mixed-script and symbol labels are rejected"
    import net_idna_label
    expect net_idna_label.validate_label("latin\u05D0") to be no
    expect net_idna_label.validate_label("hello\u30FC") to be yes
    expect net_idna_label.to_ascii("hello\u30FC") to be "xn--hello-614d"
    expect net_idna_label.validate_label("1\u0661") to be no
    expect net_idna_label.validate_label("\u2603") to be no
    expect net_idna_label.validate_label("\u2764") to be no
    expect net_idna_label.to_ascii("latin\u05D0") to be nothing
    expect net_idna_label.to_ascii("1\u0661") to be nothing
    expect net_idna_label.to_unicode("latin\u05D0") to be nothing
    expect net_idna_label.normalize_label("latin\u05D0") to be nothing
end
