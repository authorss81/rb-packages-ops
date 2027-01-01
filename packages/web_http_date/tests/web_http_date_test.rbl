// Tests for the web_http_date package.

test "format_http_date renders exact IMF-fixdate in GMT"
    import web_http_date to H
    expect H.format_http_date(784111777) to be "Sun, 06 Nov 1994 08:49:37 GMT"
    expect H.format_http_date(0) to be "Thu, 01 Jan 1970 00:00:00 GMT"
    expect H.format_http_date(-1) to be "Wed, 31 Dec 1969 23:59:59 GMT"
    expect H.format_http_date(86400) to be "Fri, 02 Jan 1970 00:00:00 GMT"
    expect H.format_http_date(951782400) to be "Tue, 29 Feb 2000 00:00:00 GMT"
end

test "parse_http_date accepts IMF-fixdate RFC 850 and asctime"
    import web_http_date to H
    expect H.parse_http_date("Sun, 06 Nov 1994 08:49:37 GMT") to be 784111777
    expect H.parse_http_date("Sunday, 06-Nov-94 08:49:37 GMT") to be 784111777
    expect H.parse_http_date("Sun Nov  6 08:49:37 1994") to be 784111777
    expect H.parse_imf_fixdate("Sun, 06 Nov 1994 08:49:37 GMT") to be 784111777
    expect H.parse_rfc850("Sunday, 06-Nov-94 08:49:37 GMT") to be 784111777
    expect H.parse_asctime("Sun Nov  6 08:49:37 1994") to be 784111777
end

test "parse_http_date matches weekday month and zone tokens case-insensitively"
    import web_http_date to H
    expect H.parse_http_date("sUn, 06 nOv 1994 08:49:37 gMt") to be 784111777
    expect H.parse_http_date("sunday, 06-NOV-94 08:49:37 gmt") to be 784111777
    expect H.parse_http_date("sun nov  6 08:49:37 1994") to be 784111777
end

test "parse_asctime accepts zero-padded and single-digit days"
    import web_http_date to H
    expect H.parse_asctime("Sun Nov  6 08:49:37 1994") to be 784111777
    expect H.parse_asctime("Sun Nov 06 08:49:37 1994") to be 784111777
    expect H.parse_asctime("Wed Nov 16 08:49:37 1994") to be 784975777
end

test "legacy timezone offsets are converted to UTC"
    import web_http_date to H
    expect H.parse_http_date("Sun, 06 Nov 1994 08:49:37 +0100") to be 784108177
    expect H.parse_http_date("Sun, 06 Nov 1994 08:49:37 -05:00") to be 784129777
    expect H.parse_http_date("Sunday, 06-Nov-94 08:49:37 EST") to be 784129777
    expect H.parse_http_date("Sun Nov  6 08:49:37 1994 +0100") to be 784108177
    expect H.parse_http_date("Sun Nov  6 08:49:37 1994 GMT") to be 784111777
end

test "RFC 850 two-digit years use the 69 and 68 pivot"
    import web_http_date to H
    expect H.parse_rfc850("Thursday, 01-Jan-70 00:00:00 GMT") to be 0
    expect H.parse_rfc850("Wednesday, 31-Dec-69 23:59:59 GMT") to be -1
    expect H.parse_rfc850("Saturday, 01-Jan-00 00:00:00 GMT") to be 946684800
    expect H.parse_rfc850("Sunday, 01-Jan-68 00:00:00 GMT") to be 3092601600
end

test "invalid weekday names are rejected"
    import web_http_date to H
    set caught to no
    try
        H.parse_http_date("Funday, 06 Nov 1994 08:49:37 GMT")
    catch error of Runtime failure
        set caught to yes
    end
    expect caught to be yes
end

test "weekdays that disagree with the date are rejected"
    import web_http_date to H
    set caught to no
    try
        H.parse_http_date("Mon, 06 Nov 1994 08:49:37 GMT")
    catch error of Runtime failure
        set caught to yes
    end
    expect caught to be yes
    set rfc_caught to no
    try
        H.parse_rfc850("Monday, 06-Nov-94 08:49:37 GMT")
    catch error of Runtime failure
        set rfc_caught to yes
    end
    expect rfc_caught to be yes
    set asc_caught to no
    try
        H.parse_asctime("Mon Nov  6 08:49:37 1994")
    catch error of Runtime failure
        set asc_caught to yes
    end
    expect asc_caught to be yes
end

test "impossible calendar dates are rejected"
    import web_http_date to H
    set cases to [
        "Sun, 31 Feb 1994 08:49:37 GMT",
        "Sun, 30 Feb 1994 08:49:37 GMT",
        "Sun, 00 Nov 1994 08:49:37 GMT",
        "Sun, 31 Apr 1994 08:49:37 GMT",
        "Thu, 29 Feb 1900 08:49:37 GMT",
        "Sun, 06 Nov 1994 24:00:00 GMT",
        "Sun, 06 Nov 1994 08:60:37 GMT",
        "Sun, 06 Nov 1994 08:49:60 GMT",
        "Sun, 06 Nov 1994 08:49:61 GMT"
    ]
    for each candidate in cases
        set caught to no
        try
            H.parse_http_date(candidate)
        catch error of Runtime failure
            set caught to yes
        end
        expect caught to be yes
    end
end

test "trailing garbage and malformed field counts are rejected"
    import web_http_date to H
    set cases to [
        "Sun, 06 Nov 1994 08:49:37 GMT extra",
        "Sun, 06 Nov 1994 08:49:37 GMTx",
        "Sun, 06 Nov 1994 08:49:37",
        "Sun Nov  6 08:49:37 1994 junk",
        "Sun, 06 Nov 1994 08:49:37 GMT,",
        "Sun, 06 Nov 1994 08:49 GMT",
        "Sun, 06 Nov 1994 08:49:37.5 GMT"
    ]
    for each candidate in cases
        set caught to no
        try
            H.parse_http_date(candidate)
        catch error of Runtime failure
            set caught to yes
        end
        expect caught to be yes
    end
end

test "parse_http_date rejects non-text input"
    import web_http_date to H
    set caught to no
    try
        H.parse_http_date(nothing)
    catch error of Runtime failure
        set caught to yes
    end
    expect caught to be yes
    set number_caught to no
    try
        H.parse_http_date(784111777)
    catch error of Runtime failure
        set number_caught to yes
    end
    expect number_caught to be yes
end

test "leap-day dates round trip through parse and format"
    import web_http_date to H
    set dates to [
        "Tue, 29 Feb 2000 00:00:00 GMT",
        "Sat, 29 Feb 2020 23:59:59 GMT",
        "Thu, 29 Feb 2024 12:34:56 GMT"
    ]
    for each candidate in dates
        set epoch to H.parse_http_date(candidate)
        expect H.format_http_date(epoch) to be candidate
        expect H.parse_http_date(H.format_http_date(epoch)) to be epoch
    end
end

test "epoch boundaries and supported year boundaries round trip"
    import web_http_date to H
    set epochs to [-62167219200, -1, 0, 1, 86399, 86400, 253402300799]
    for each epoch in epochs
        set rendered to H.format_http_date(epoch)
        expect H.parse_http_date(rendered) to be epoch
        expect H.format_http_date(H.parse_http_date(rendered)) to be rendered
    end
    expect H.format_http_date(-62167219200) to be "Sat, 01 Jan 0000 00:00:00 GMT"
    expect H.format_http_date(253402300799) to be "Fri, 31 Dec 9999 23:59:59 GMT"
end

test "format_http_date rejects unsupported values"
    import web_http_date to H
    set caught to no
    try
        H.format_http_date("784111777")
    catch error of Runtime failure
        set caught to yes
    end
    expect caught to be yes
    set high_caught to no
    try
        H.format_http_date(253402300800)
    catch error of Runtime failure
        set high_caught to yes
    end
    expect high_caught to be yes
    set low_caught to no
    try
        H.format_http_date(-62167219201)
    catch error of Runtime failure
        set low_caught to yes
    end
    expect low_caught to be yes
end

test "RFC 850 and asctime parsers reject the other format"
    import web_http_date to H
    set rfc_caught to no
    try
        H.parse_rfc850("Sun, 06 Nov 1994 08:49:37 GMT")
    catch error of Runtime failure
        set rfc_caught to yes
    end
    expect rfc_caught to be yes
    set asc_caught to no
    try
        H.parse_asctime("Sun, 06 Nov 1994 08:49:37 GMT")
    catch error of Runtime failure
        set asc_caught to yes
    end
    expect asc_caught to be yes
    set imf_caught to no
    try
        H.parse_imf_fixdate("Sun Nov  6 08:49:37 1994")
    catch error of Runtime failure
        set imf_caught to yes
    end
    expect imf_caught to be yes
end
