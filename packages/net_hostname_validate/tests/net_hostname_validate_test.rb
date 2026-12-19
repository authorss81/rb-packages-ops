test "hostname_is_valid accepts ordinary LDH hostnames"
    import net_hostname_validate
    expect net_hostname_validate.hostname_is_valid("example.com") to be yes
    expect net_hostname_validate.hostname_is_valid("example.com.") to be yes
    expect net_hostname_validate.hostname_is_valid("localhost") to be yes
    expect net_hostname_validate.hostname_is_valid("a") to be yes
    expect net_hostname_validate.hostname_is_valid("a1") to be yes
    expect net_hostname_validate.hostname_is_valid("A1-b2") to be yes
    expect net_hostname_validate.hostname_is_valid("123") to be yes
    expect net_hostname_validate.hostname_is_valid("3com.com") to be yes
    expect net_hostname_validate.hostname_is_valid("a.b.c.d.example") to be yes
end

test "hostname_is_valid accepts Unicode and A-label hostnames"
    import net_hostname_validate
    expect net_hostname_validate.hostname_is_valid("münchen.de") to be yes
    expect net_hostname_validate.hostname_is_valid("bücher.example") to be yes
    expect net_hostname_validate.hostname_is_valid("例え.テスト") to be yes
    expect net_hostname_validate.hostname_is_valid("παράδειγμα.δοκιμή") to be yes
    expect net_hostname_validate.hostname_is_valid("xn--mnchen-3ya.de") to be yes
    expect net_hostname_validate.hostname_is_valid("XN--MNCHEN-3YA.DE") to be yes
    expect net_hostname_validate.hostname_is_valid(".") to be no
end

test "hostname_is_valid rejects malformed hostnames"
    import net_hostname_validate
    expect net_hostname_validate.hostname_is_valid("") to be no
    expect net_hostname_validate.hostname_is_valid(" bad.example") to be no
    expect net_hostname_validate.hostname_is_valid("bad.example ") to be no
    expect net_hostname_validate.hostname_is_valid("bad..example") to be no
    expect net_hostname_validate.hostname_is_valid(".example") to be no
    expect net_hostname_validate.hostname_is_valid("example..") to be no
    expect net_hostname_validate.hostname_is_valid("example.com..") to be no
    expect net_hostname_validate.hostname_is_valid("-bad.example") to be no
    expect net_hostname_validate.hostname_is_valid("bad-.example") to be no
    expect net_hostname_validate.hostname_is_valid("bad label.example") to be no
    expect net_hostname_validate.hostname_is_valid("bad_label.example") to be no
    expect net_hostname_validate.hostname_is_valid("_sip._tcp.example") to be no
    expect net_hostname_validate.hostname_is_valid("bad/example") to be no
    expect net_hostname_validate.hostname_is_valid("xn--") to be no
    expect net_hostname_validate.hostname_is_valid("xn--abc-") to be no
    expect net_hostname_validate.hostname_is_valid(42) to be no
    expect net_hostname_validate.hostname_is_valid(nothing) to be no
end

test "hostname label and total length limits are enforced"
    import net_hostname_validate
    set label63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set label64 to label63 + "a"
    expect length(label63) to be 63
    expect net_hostname_validate.hostname_is_valid(label63) to be yes
    expect net_hostname_validate.hostname_is_valid(label64) to be no
    set label61 to text.slice(label63, 0, 61)
    set fit_name to label63 + "." + label63 + "." + label63 + "." + label61
    set long_name to label63 + "." + label63 + "." + label63 + "." + text.slice(label63, 0, 62)
    expect length(fit_name) to be 253
    expect net_hostname_validate.hostname_is_valid(fit_name) to be yes
    expect length(long_name) to be 254
    expect net_hostname_validate.hostname_is_valid(long_name) to be no
end

test "hostname_to_ascii converts Unicode labels to A-labels"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("münchen.de") to be "xn--mnchen-3ya.de"
    expect net_hostname_validate.hostname_to_ascii("bücher.example") to be "xn--bcher-kva.example"
    expect net_hostname_validate.hostname_to_ascii("mañana.com") to be "xn--maana-pta.com"
    expect net_hostname_validate.hostname_to_ascii("café.fr") to be "xn--caf-dma.fr"
    expect net_hostname_validate.hostname_to_ascii("例え.テスト") to be "xn--r8jz45g.xn--zckzah"
    expect net_hostname_validate.hostname_to_ascii("日本語.jp") to be "xn--wgv71a119e.jp"
    expect net_hostname_validate.hostname_to_ascii("παράδειγμα.δοκιμή") to be "xn--hxajbheg2az3al.xn--jxalpdlp"
end

test "hostname_to_ascii lowercases and preserves one trailing dot"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("Example.COM") to be "example.com"
    expect net_hostname_validate.hostname_to_ascii("Example.COM.") to be "example.com."
    expect net_hostname_validate.hostname_to_ascii("MÜNCHEN.DE") to be "xn--mnchen-3ya.de"
    expect net_hostname_validate.hostname_to_ascii("XN--MNCHEN-3YA.DE") to be "xn--mnchen-3ya.de"
    expect net_hostname_validate.hostname_to_ascii("xn--bcher-kva.example") to be "xn--bcher-kva.example"
    expect net_hostname_validate.hostname_to_ascii(".") to be nothing
end

test "hostname_to_ascii rejects malformed and oversized names"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("") to be nothing
    expect net_hostname_validate.hostname_to_ascii("bad..example") to be nothing
    expect net_hostname_validate.hostname_to_ascii(".example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("example..") to be nothing
    expect net_hostname_validate.hostname_to_ascii("example.com..") to be nothing
    expect net_hostname_validate.hostname_to_ascii("-bad.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("bad-.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("bad label.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("bad_label.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--abc-.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii(42) to be nothing
    expect net_hostname_validate.hostname_to_ascii(nothing) to be nothing
end

test "hostname_split_labels returns normalized ASCII labels"
    import net_hostname_validate
    expect net_hostname_validate.hostname_split_labels("WWW.Example.COM.") to be ["www", "example", "com"]
    expect net_hostname_validate.hostname_split_labels("example.com") to be ["example", "com"]
    expect net_hostname_validate.hostname_split_labels("localhost") to be ["localhost"]
    expect net_hostname_validate.hostname_split_labels("münchen.de") to be ["xn--mnchen-3ya", "de"]
    expect net_hostname_validate.hostname_split_labels("XN--MNCHEN-3YA.DE") to be ["xn--mnchen-3ya", "de"]
    expect net_hostname_validate.hostname_split_labels(".") to be nothing
end

test "hostname_split_labels rejects invalid names"
    import net_hostname_validate
    expect net_hostname_validate.hostname_split_labels("") to be nothing
    expect net_hostname_validate.hostname_split_labels("bad..example") to be nothing
    expect net_hostname_validate.hostname_split_labels(".example") to be nothing
    expect net_hostname_validate.hostname_split_labels("-bad.example") to be nothing
    expect net_hostname_validate.hostname_split_labels("bad-.example") to be nothing
    expect net_hostname_validate.hostname_split_labels("bad_label.example") to be nothing
    expect net_hostname_validate.hostname_split_labels(42) to be nothing
    expect net_hostname_validate.hostname_split_labels(nothing) to be nothing
end

test "hostname_normalize produces canonical lowercase ASCII"
    import net_hostname_validate
    expect net_hostname_validate.hostname_normalize("Example.COM.") to be "example.com"
    expect net_hostname_validate.hostname_normalize("  Example.COM  ") to be "example.com"
    expect net_hostname_validate.hostname_normalize("MÜNCHEN.DE") to be "xn--mnchen-3ya.de"
    expect net_hostname_validate.hostname_normalize(" münchen.de ") to be "xn--mnchen-3ya.de"
    expect net_hostname_validate.hostname_normalize("XN--MNCHEN-3YA.DE") to be "xn--mnchen-3ya.de"
    expect net_hostname_validate.hostname_normalize("localhost") to be "localhost"
    expect net_hostname_validate.hostname_normalize(".") to be nothing
end

test "hostname_normalize rejects malformed input"
    import net_hostname_validate
    expect net_hostname_validate.hostname_normalize("") to be nothing
    expect net_hostname_validate.hostname_normalize("   ") to be nothing
    expect net_hostname_validate.hostname_normalize("bad..example") to be nothing
    expect net_hostname_validate.hostname_normalize("-bad.example") to be nothing
    expect net_hostname_validate.hostname_normalize("bad_.example") to be nothing
    expect net_hostname_validate.hostname_normalize(42) to be nothing
    expect net_hostname_validate.hostname_normalize(nothing) to be nothing
end

test "hostname round-trips between Unicode and ASCII"
    import net_hostname_validate
    set names to ["münchen.de", "bücher.example", "mañana.com", "café.fr", "例え.テスト", "日本語.jp"]
    for each name in names
        set ascii to net_hostname_validate.hostname_to_ascii(name)
        expect net_hostname_validate.hostname_normalize(ascii) to be ascii
        expect net_hostname_validate.hostname_split_labels(name) to be split(ascii, ".")
    end
end

test "hostname_to_ascii rejects non-canonical and unsafe A-labels"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("xn--wca.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--7wa.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--ls8h.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--n3h.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("ab--cd.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--ab---epa.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--xn---epa.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("xn--tda.example") to be "xn--tda.example"
    expect net_hostname_validate.hostname_to_ascii("xn--mnchen-3ya.example") to be "xn--mnchen-3ya.example"
    expect net_hostname_validate.hostname_is_valid("xn--wca") to be no
    expect net_hostname_validate.hostname_is_valid("xn--7wa") to be no
    expect net_hostname_validate.hostname_is_valid("xn--ls8h") to be no
    expect net_hostname_validate.hostname_is_valid("xn--n3h") to be no
    expect net_hostname_validate.hostname_is_valid("ab--cd.example") to be no
    expect net_hostname_validate.hostname_is_valid("xn--ab---epa") to be no
    expect net_hostname_validate.hostname_is_valid("xn--xn---epa") to be no
    expect net_hostname_validate.hostname_split_labels("xn--ls8h") to be nothing
    expect net_hostname_validate.hostname_split_labels("xn--ab---epa") to be nothing
    expect net_hostname_validate.hostname_split_labels("xn--xn---epa") to be nothing
end

test "hostname_to_ascii accepts extended Arabic-Indic decimal digits"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("\u06F3\u06F6\u06F0") to be "xn--dmbfj"
    expect net_hostname_validate.hostname_to_ascii("\u06F7") to be "xn--kmb"
    expect net_hostname_validate.hostname_is_valid("\u06F3\u06F6\u06F0") to be yes
    expect net_hostname_validate.hostname_is_valid("\u06F7") to be yes
    expect net_hostname_validate.hostname_split_labels("\u06F3\u06F6\u06F0") to be ["xn--dmbfj"]
end

test "hostname validation rejects invalid RTL numeral combinations"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("\u0645\u062B\u0627\u0644\u06611") to be nothing
    expect net_hostname_validate.hostname_to_ascii("\u0645\u062B\u0627\u0644\u0031\u0662") to be nothing
    expect net_hostname_validate.hostname_to_ascii("\u0645\u062B\u0627\u0644\u0966") to be nothing
    expect net_hostname_validate.hostname_is_valid("\u0645\u062B\u0627\u0644\u06611") to be no
    expect net_hostname_validate.hostname_is_valid("\u0645\u062B\u0627\u0644\u0031\u0662") to be no
    expect net_hostname_validate.hostname_is_valid("\u0645\u062B\u0627\u0644\u0966") to be no
    expect net_hostname_validate.hostname_split_labels("\u0645\u062B\u0627\u0644\u06611") to be nothing
    expect net_hostname_validate.hostname_split_labels("\u0645\u062B\u0627\u0644\u0031\u0662") to be nothing
    expect net_hostname_validate.hostname_split_labels("\u0645\u062B\u0627\u0644\u0966") to be nothing
end

test "hostname_to_ascii applies UTS46 mapping and IDNA2008 validation"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("☃.net") to be nothing
    expect net_hostname_validate.hostname_to_ascii("😀.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("💩.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("a\u00ADb.example") to be "ab.example"
    expect net_hostname_validate.hostname_to_ascii("a\u200Db.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("\uFF21\uFF22\uFF23.example") to be "abc.example"
    expect net_hostname_validate.hostname_to_ascii("\u212B.example") to be "xn--5ca.example"
    expect net_hostname_validate.hostname_to_ascii("\u2460.example") to be "1.example"
    expect net_hostname_validate.hostname_to_ascii("\u2160.example") to be "i.example"
    expect net_hostname_validate.hostname_to_ascii("\uFB01.example") to be "fi.example"
    expect net_hostname_validate.hostname_to_ascii("\u037A.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("\u03F5.example") to be "xn--qxa.example"
    expect net_hostname_validate.hostname_to_ascii("a\u05D0.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("\u05D0a.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("e\u0301.example") to be "xn--9ca.example"
    expect net_hostname_validate.hostname_to_ascii("\u00E9.example") to be "xn--9ca.example"
    expect net_hostname_validate.hostname_is_valid("☃.net") to be no
    expect net_hostname_validate.hostname_is_valid("😀.example") to be no
    expect net_hostname_validate.hostname_is_valid("a\u00ADb.example") to be yes
    expect net_hostname_validate.hostname_is_valid("a\u200Db.example") to be no
    expect net_hostname_validate.hostname_is_valid("\uFF21\uFF22\uFF23.example") to be yes
    expect net_hostname_validate.hostname_is_valid("\u037A.example") to be no
    expect net_hostname_validate.hostname_is_valid("\u03F5.example") to be yes
    expect net_hostname_validate.hostname_is_valid("e\u0301.example") to be yes
    expect net_hostname_validate.hostname_is_valid("\u00E9.example") to be yes
    expect net_hostname_validate.hostname_is_valid("\u05E9\u05DC\u05D5\u05DD.example") to be yes
    expect net_hostname_validate.hostname_split_labels("e\u0301.example") to be ["xn--9ca", "example"]
    expect net_hostname_validate.hostname_split_labels("\uFF21\uFF22\uFF23.example") to be ["abc", "example"]
    expect net_hostname_validate.hostname_split_labels("\u037A.example") to be nothing
    expect net_hostname_validate.hostname_split_labels("\u03F5.example") to be ["xn--qxa", "example"]
end

test "hostname_split_labels enforces the total 253-octet limit"
    import net_hostname_validate
    set label63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set label61 to text.slice(label63, 0, 61)
    set fit_name to label63 + "." + label63 + "." + label63 + "." + label61
    set long_name to label63 + "." + label63 + "." + label63 + "." + text.slice(label63, 0, 62)
    set max_name to label63 + "." + label63 + "." + label63 + "." + label63
    expect length(fit_name) to be 253
    expect net_hostname_validate.hostname_split_labels(fit_name) to be split(fit_name, ".")
    expect net_hostname_validate.hostname_split_labels(fit_name + ".") to be split(fit_name, ".")
    expect length(long_name) to be 254
    expect net_hostname_validate.hostname_split_labels(long_name) to be nothing
    expect net_hostname_validate.hostname_split_labels(long_name + ".") to be nothing
    expect length(max_name) to be 255
    expect net_hostname_validate.hostname_split_labels(max_name) to be nothing
end

test "hostname_split_labels enforces total length after Unicode encoding"
    import net_hostname_validate
    set e57 to ""
    set e_index to 0
    while e_index < 57
        set e57 to e57 + "é"
        set e_index to e_index + 1
    end
    set e56 to text.slice(e57, 0, 56)
    set e55 to text.slice(e57, 0, 55)
    set fit_name to e57 + "." + e57 + "." + e57 + "." + e55
    set long_name to e57 + "." + e57 + "." + e57 + "." + e56
    expect length(net_hostname_validate.hostname_to_ascii(e57)) to be 63
    expect net_hostname_validate.hostname_is_valid(e57) to be yes
    expect net_hostname_validate.hostname_is_valid(e56) to be yes
    expect length(net_hostname_validate.hostname_to_ascii(fit_name)) to be 253
    expect net_hostname_validate.hostname_split_labels(fit_name) to be ["xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"]
    expect net_hostname_validate.hostname_split_labels(fit_name + ".") to be ["xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "xn--9caaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"]
    expect net_hostname_validate.hostname_is_valid(long_name) to be no
    expect net_hostname_validate.hostname_split_labels(long_name) to be nothing
    expect net_hostname_validate.hostname_split_labels(long_name + ".") to be nothing
end

test "encoded label length limits reject oversized Unicode and A-labels"
    import net_hostname_validate
    set e57 to ""
    set e_index to 0
    while e_index < 57
        set e57 to e57 + "é"
        set e_index to e_index + 1
    end
    set e58 to e57 + "é"
    set e60 to e57 + "ééé"
    expect net_hostname_validate.hostname_is_valid(e57) to be yes
    expect net_hostname_validate.hostname_is_valid(e58) to be no
    expect net_hostname_validate.hostname_is_valid(e60) to be no
    expect net_hostname_validate.hostname_to_ascii(e58) to be nothing
    expect net_hostname_validate.hostname_to_ascii(e60) to be nothing
    set long_alabel to "xn--"
    set a_index to 0
    while a_index < 1024
        set long_alabel to long_alabel + "a"
        set a_index to a_index + 1
    end
    expect net_hostname_validate.hostname_to_ascii(long_alabel) to be nothing
    expect net_hostname_validate.hostname_is_valid(long_alabel) to be no
    expect net_hostname_validate.hostname_split_labels(long_alabel) to be nothing
end

test "hostname validation rejects IDNA-disallowed modifier and repeat marks"
    import net_hostname_validate
    set bad_names to ["\u0640.example", "\u07FA.example", "\u3031.example", "\u3032.example", "\u3033.example", "\u3034.example", "\u3035.example", "\u303B.example"]
    for each bad_name in bad_names
        expect net_hostname_validate.hostname_to_ascii(bad_name) to be nothing
        expect net_hostname_validate.hostname_is_valid(bad_name) to be no
        expect net_hostname_validate.hostname_split_labels(bad_name) to be nothing
    end
end

test "hostname_to_ascii decomposes Thai and Lao AM compatibility forms"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("ทำ.example") to be "xn--o3c8c0d.example"
    expect net_hostname_validate.hostname_is_valid("ทำ.example") to be yes
    expect net_hostname_validate.hostname_split_labels("ทำ.example") to be ["xn--o3c8c0d", "example"]
    expect net_hostname_validate.hostname_normalize("ทำ.example") to be "xn--o3c8c0d.example"
    expect net_hostname_validate.hostname_to_ascii("ກຳ.example") to be "xn--p6c2h8c.example"
    expect net_hostname_validate.hostname_is_valid("ກຳ.example") to be yes
    expect net_hostname_validate.hostname_to_ascii("กำ.example") to be "xn--12c2h8c.example"
    expect net_hostname_validate.hostname_to_ascii("กํา.example") to be "xn--12c2h8c.example"
    expect net_hostname_validate.hostname_to_ascii("xn--o3c8c0d.example") to be "xn--o3c8c0d.example"
    expect net_hostname_validate.hostname_to_ascii("XN--O3C8C0D.EXAMPLE") to be "xn--o3c8c0d.example"
    expect net_hostname_validate.hostname_to_ascii("xn--o3c0d.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("\u0E33.example") to be nothing
    expect net_hostname_validate.hostname_is_valid("\u0E33.example") to be no
    expect net_hostname_validate.hostname_split_labels("\u0E33.example") to be nothing
    expect net_hostname_validate.hostname_to_ascii("\u0EB3.example") to be nothing
    expect net_hostname_validate.hostname_is_valid("\u0EB3.example") to be no
    expect net_hostname_validate.hostname_split_labels("\u0EB3.example") to be nothing
end

test "hostname_to_ascii canonicalizes Cherokee case mappings"
    import net_hostname_validate
    expect net_hostname_validate.hostname_to_ascii("ᏣᎳᎩ.example") to be "xn--f9dt7l.example"
    expect net_hostname_validate.hostname_to_ascii("ꮳꮃꭹ.example") to be "xn--f9dt7l.example"
    expect net_hostname_validate.hostname_to_ascii("Ᏸ.example") to be "xn--gce.example"
    expect net_hostname_validate.hostname_to_ascii("ᏸ.example") to be "xn--gce.example"
    expect net_hostname_validate.hostname_to_ascii("XN--F9DT7L.EXAMPLE") to be "xn--f9dt7l.example"
    expect net_hostname_validate.hostname_to_ascii("xn--f9dt7l.example") to be "xn--f9dt7l.example"
    expect net_hostname_validate.hostname_to_ascii("xn--tz9ata7l.example") to be nothing
    expect net_hostname_validate.hostname_is_valid("ᏣᎳᎩ.example") to be yes
    expect net_hostname_validate.hostname_is_valid("ꮳꮃꭹ.example") to be yes
    expect net_hostname_validate.hostname_is_valid("xn--f9dt7l.example") to be yes
    expect net_hostname_validate.hostname_is_valid("xn--tz9ata7l.example") to be no
    expect net_hostname_validate.hostname_split_labels("ꮳꮃꭹ.example") to be ["xn--f9dt7l", "example"]
    expect net_hostname_validate.hostname_split_labels("xn--f9dt7l.example") to be ["xn--f9dt7l", "example"]
    expect net_hostname_validate.hostname_split_labels("xn--tz9ata7l.example") to be nothing
end
