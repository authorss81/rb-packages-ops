test "validate_label accepts ordinary LDH labels"
    import net_dns_name
    expect net_dns_name.validate_label("example") to be yes
    expect net_dns_name.validate_label("a") to be yes
    expect net_dns_name.validate_label("a1") to be yes
    expect net_dns_name.validate_label("A1-b2") to be yes
    expect net_dns_name.validate_label("123") to be yes
    expect net_dns_name.validate_label("localhost") to be yes
end

test "validate_label accepts Unicode and A-labels"
    import net_dns_name
    expect net_dns_name.validate_label("münchen") to be yes
    expect net_dns_name.validate_label("bücher") to be yes
    expect net_dns_name.validate_label("例え") to be yes
    expect net_dns_name.validate_label("παράδειγμα") to be yes
    expect net_dns_name.validate_label("xn--mnchen-3ya") to be yes
    expect net_dns_name.validate_label("XN--MNCHEN-3YA") to be yes
end

test "validate_label rejects malformed labels"
    import net_dns_name
    expect net_dns_name.validate_label("") to be no
    expect net_dns_name.validate_label("-bad") to be no
    expect net_dns_name.validate_label("bad-") to be no
    expect net_dns_name.validate_label("bad label") to be no
    expect net_dns_name.validate_label("bad_label") to be no
    expect net_dns_name.validate_label("bad.example") to be no
    expect net_dns_name.validate_label("bad/example") to be no
    expect net_dns_name.validate_label("xn--") to be no
    expect net_dns_name.validate_label("xn--abc-") to be no
    expect net_dns_name.validate_label(42) to be no
    expect net_dns_name.validate_label(nothing) to be no
end

test "validate_label enforces the 63-octet label limit"
    import net_dns_name
    set label63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set label64 to label63 + "a"
    expect length(label63) to be 63
    expect net_dns_name.validate_label(label63) to be yes
    expect net_dns_name.validate_label(label64) to be no
    expect net_dns_name.validate_label("éééééééééééééééééééééééééééééééééééééééééééééééééééééééééééé") to be no
end

test "to_ascii converts Unicode labels to IDNA A-labels"
    import net_dns_name
    expect net_dns_name.to_ascii("münchen.de") to be "xn--mnchen-3ya.de"
    expect net_dns_name.to_ascii("bücher.example") to be "xn--bcher-kva.example"
    expect net_dns_name.to_ascii("mañana.com") to be "xn--maana-pta.com"
    expect net_dns_name.to_ascii("café.fr") to be "xn--caf-dma.fr"
    expect net_dns_name.to_ascii("ü") to be "xn--tda"
    expect net_dns_name.to_ascii("例え.テスト") to be "xn--r8jz45g.xn--zckzah"
    expect net_dns_name.to_ascii("日本語.jp") to be "xn--wgv71a119e.jp"
    expect net_dns_name.to_ascii("παράδειγμα.δοκιμή") to be "xn--hxajbheg2az3al.xn--jxalpdlp"
end

test "to_ascii lowercases and accepts already-encoded names"
    import net_dns_name
    expect net_dns_name.to_ascii("Example.COM") to be "example.com"
    expect net_dns_name.to_ascii("MÜNCHEN.DE") to be "xn--mnchen-3ya.de"
    expect net_dns_name.to_ascii("XN--MNCHEN-3YA.DE") to be "xn--mnchen-3ya.de"
    expect net_dns_name.to_ascii("xn--bcher-kva.example") to be "xn--bcher-kva.example"
    expect net_dns_name.to_ascii("Example.COM.") to be "example.com."
    expect net_dns_name.to_ascii(".") to be "."
end

test "to_ascii rejects malformed and oversized names"
    import net_dns_name
    expect net_dns_name.to_ascii("") to be nothing
    expect net_dns_name.to_ascii("bad..example") to be nothing
    expect net_dns_name.to_ascii(".example") to be nothing
    expect net_dns_name.to_ascii("example..") to be nothing
    expect net_dns_name.to_ascii("example.com..") to be nothing
    expect net_dns_name.to_ascii("-bad.example") to be nothing
    expect net_dns_name.to_ascii("bad-.example") to be nothing
    expect net_dns_name.to_ascii("bad label.example") to be nothing
    expect net_dns_name.to_ascii("bad_label.example") to be nothing
    expect net_dns_name.to_ascii("xn--.example") to be nothing
    expect net_dns_name.to_ascii("xn--abc-.example") to be nothing
    expect net_dns_name.to_ascii(42) to be nothing
    expect net_dns_name.to_ascii(nothing) to be nothing
end

test "to_ascii enforces total name length limits"
    import net_dns_name
    set label63 to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set long_name to label63 + "." + label63 + "." + label63 + "." + label63
    expect length(long_name) to be 255
    expect net_dns_name.to_ascii(long_name) to be nothing
    set label62 to text.slice(label63, 0, 62)
    set label61 to text.slice(label63, 0, 61)
    set ok_name to label63 + "." + label63 + "." + label63 + "." + label62
    expect length(ok_name) to be 254
    expect net_dns_name.to_ascii(ok_name) to be nothing
    set fit_name to label63 + "." + label63 + "." + label63 + "." + label61
    expect length(fit_name) to be 253
    expect net_dns_name.to_ascii(fit_name) to be fit_name
end

test "to_unicode decodes A-labels"
    import net_dns_name
    expect net_dns_name.to_unicode("xn--mnchen-3ya.de") to be "münchen.de"
    expect net_dns_name.to_unicode("xn--bcher-kva.example") to be "bücher.example"
    expect net_dns_name.to_unicode("xn--maana-pta.com") to be "mañana.com"
    expect net_dns_name.to_unicode("xn--r8jz45g.xn--zckzah") to be "例え.テスト"
    expect net_dns_name.to_unicode("xn--wgv71a119e.jp") to be "日本語.jp"
    expect net_dns_name.to_unicode("XN--MNCHEN-3YA.DE") to be "münchen.de"
end

test "to_unicode passes through plain names and normalizes case"
    import net_dns_name
    expect net_dns_name.to_unicode("example.com") to be "example.com"
    expect net_dns_name.to_unicode("Example.COM") to be "example.com"
    expect net_dns_name.to_unicode("MÜNCHEN.DE") to be "münchen.de"
    expect net_dns_name.to_unicode("Example.COM.") to be "example.com."
    expect net_dns_name.to_unicode(".") to be "."
end

test "to_unicode rejects malformed names"
    import net_dns_name
    expect net_dns_name.to_unicode("") to be nothing
    expect net_dns_name.to_unicode("bad..example") to be nothing
    expect net_dns_name.to_unicode("-bad.example") to be nothing
    expect net_dns_name.to_unicode("bad-.example") to be nothing
    expect net_dns_name.to_unicode("example..") to be nothing
    expect net_dns_name.to_unicode("xn--.example") to be nothing
    expect net_dns_name.to_unicode("xn--abc-.example") to be nothing
    expect net_dns_name.to_unicode(42) to be nothing
end

test "to_ascii and to_unicode round-trip Unicode names"
    import net_dns_name
    set names to ["münchen.de", "bücher.example", "mañana.com", "café.fr", "例え.テスト", "日本語.jp", "παράδειγμα.δοκιμή"]
    for each name in names
        expect net_dns_name.to_unicode(net_dns_name.to_ascii(name)) to be name
        expect net_dns_name.to_ascii(net_dns_name.to_unicode(name)) to be net_dns_name.to_ascii(name)
    end
end

test "normalize_name produces canonical lowercase ASCII"
    import net_dns_name
    expect net_dns_name.normalize_name("Example.COM.") to be "example.com"
    expect net_dns_name.normalize_name("  Example.COM  ") to be "example.com"
    expect net_dns_name.normalize_name("MÜNCHEN.DE") to be "xn--mnchen-3ya.de"
    expect net_dns_name.normalize_name(" münchen.de ") to be "xn--mnchen-3ya.de"
    expect net_dns_name.normalize_name("XN--MNCHEN-3YA.DE") to be "xn--mnchen-3ya.de"
    expect net_dns_name.normalize_name("localhost") to be "localhost"
    expect net_dns_name.normalize_name(".") to be "."
end

test "normalize_name rejects malformed input"
    import net_dns_name
    expect net_dns_name.normalize_name("") to be nothing
    expect net_dns_name.normalize_name("   ") to be nothing
    expect net_dns_name.normalize_name("bad..example") to be nothing
    expect net_dns_name.normalize_name("-bad.example") to be nothing
    expect net_dns_name.normalize_name("bad_.example") to be nothing
    expect net_dns_name.normalize_name(42) to be nothing
    expect net_dns_name.normalize_name(nothing) to be nothing
end

test "is_valid_name accepts valid DNS and IDNA names"
    import net_dns_name
    expect net_dns_name.is_valid_name("example.com") to be yes
    expect net_dns_name.is_valid_name("example.com.") to be yes
    expect net_dns_name.is_valid_name("localhost") to be yes
    expect net_dns_name.is_valid_name("_sip._tcp.example.com") to be no
    expect net_dns_name.is_valid_name("münchen.de") to be yes
    expect net_dns_name.is_valid_name("xn--mnchen-3ya.de") to be yes
    expect net_dns_name.is_valid_name("例え.テスト") to be yes
    expect net_dns_name.is_valid_name(".") to be yes
end

test "is_valid_name rejects invalid names"
    import net_dns_name
    expect net_dns_name.is_valid_name("") to be no
    expect net_dns_name.is_valid_name(" bad.example") to be no
    expect net_dns_name.is_valid_name("bad.example ") to be no
    expect net_dns_name.is_valid_name("bad..example") to be no
    expect net_dns_name.is_valid_name("-bad.example") to be no
    expect net_dns_name.is_valid_name("bad-.example") to be no
    expect net_dns_name.is_valid_name("bad label.example") to be no
    expect net_dns_name.is_valid_name("xn--.example") to be no
    expect net_dns_name.is_valid_name(42) to be no
    expect net_dns_name.is_valid_name(nothing) to be no
end
