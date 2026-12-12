test "parse_size reads plain, SI, and IEC sizes"
    import sys_bytesize
    expect sys_bytesize.parse_size(0) to be 0
    expect sys_bytesize.parse_size(1536) to be 1536
    expect sys_bytesize.parse_size("0") to be 0
    expect sys_bytesize.parse_size("512 B") to be 512
    expect sys_bytesize.parse_size("512 bytes") to be 512
    expect sys_bytesize.parse_size("1 KB") to be 1000
    expect sys_bytesize.parse_size("1 kB") to be 1000
    expect sys_bytesize.parse_size("1 kilobyte") to be 1000
    expect sys_bytesize.parse_size("1.5 MB") to be 1500000
    expect sys_bytesize.parse_size("2 GB") to be 2000000000
    expect sys_bytesize.parse_size("1e3 KB") to be 1000000
    expect sys_bytesize.parse_size("1 KiB") to be 1024
    expect sys_bytesize.parse_size("1 kibibyte") to be 1024
    expect sys_bytesize.parse_size("1.5 MiB") to be 1572864
    expect sys_bytesize.parse_size("2 GiB") to be 2147483648
    expect sys_bytesize.parse_size("2.5 TiB") to be 2748779069440
    expect sys_bytesize.parse_size(" 1 KiB ") to be 1024
end
test "parse_size reads bit units and signed values"
    import sys_bytesize
    expect sys_bytesize.parse_size("8 bit") to be 1
    expect sys_bytesize.parse_size("1 Kbit") to be 125
    expect sys_bytesize.parse_size("1 megabit") to be 125000
    expect sys_bytesize.parse_size("1 Kibit") to be 128
    expect sys_bytesize.parse_size("1.5 Mibit") to be 196608
    expect sys_bytesize.parse_size("-1 KB") to be -1000
    expect sys_bytesize.parse_size("+2 KB") to be 2000
end
test "parse_size rejects malformed input"
    import sys_bytesize
    set rejected to no
    try
        sys_bytesize.parse_size("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_size("abc")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_size("1 XB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_size("1.2.3 KB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_size(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "format_size renders decimal, binary, and bit sizes"
    import sys_bytesize
    expect sys_bytesize.format_size(0) to be "0 B"
    expect sys_bytesize.format_size(1) to be "1 B"
    expect sys_bytesize.format_size(999) to be "999 B"
    expect sys_bytesize.format_size(1000) to be "1 KB"
    expect sys_bytesize.format_size(1500) to be "1.5 KB"
    expect sys_bytesize.format_size(1536) to be "1.54 KB"
    expect sys_bytesize.format_size(1000000) to be "1 MB"
    expect sys_bytesize.format_size(999999) to be "1 MB"
    expect sys_bytesize.format_size(-1500) to be "-1.5 KB"
    expect sys_bytesize.format_size(1024, "binary") to be "1 KiB"
    expect sys_bytesize.format_size(1536, "binary") to be "1.5 KiB"
    expect sys_bytesize.format_size(1500, {binary: yes}) to be "1.46 KiB"
    expect sys_bytesize.format_size(1000, "bits") to be "8 Kbit"
    expect sys_bytesize.format_size(1024, {bits: yes, binary: yes}) to be "8 Kibit"
end
test "format_size supports precision, spacing, and explicit units"
    import sys_bytesize
    expect sys_bytesize.format_size(1500, {precision: 0}) to be "2 KB"
    expect sys_bytesize.format_size(1500, {precision: 3}) to be "1.5 KB"
    expect sys_bytesize.format_size(1500, {space: no}) to be "1.5KB"
    expect sys_bytesize.format_size(1500, "KB") to be "1.5 KB"
    expect sys_bytesize.format_size(1536, {unit: "KiB"}) to be "1.5 KiB"
    expect sys_bytesize.format_size(1500, {unit: "B"}) to be "1500 B"
    expect sys_bytesize.format_size(1000, {unit: "bit"}) to be "8000 bit"
    expect sys_bytesize.format_size(1000, "bit") to be "8000 bit"
end
test "size conversion and comparison helpers"
    import sys_bytesize
    expect sys_bytesize.to_bytes(2) to be 2
    expect sys_bytesize.to_bytes(1, "KB") to be 1000
    expect sys_bytesize.to_bytes(1, "KiB") to be 1024
    expect sys_bytesize.to_bytes("1.5", "MiB") to be 1572864
    expect sys_bytesize.to_bytes("1 KB") to be 1000
    expect sys_bytesize.to_bytes("1 Kbit") to be 125
    expect sys_bytesize.to_bytes({bytes: 42}) to be 42
    expect sys_bytesize.to_bytes({value: 2, unit: "KB"}) to be 2000
    expect sys_bytesize.to_bits(1) to be 8
    expect sys_bytesize.to_bits(1, "KB") to be 8000
    expect sys_bytesize.to_bits("1 Kbit") to be 1000
    expect sys_bytesize.to_bits("1 Kibit") to be 1024
    expect sys_bytesize.to_bits({bits: 100}) to be 100
    expect sys_bytesize.compare_sizes("1 KB", "1000 B") to be 0
    expect sys_bytesize.compare_sizes("1 KiB", "1 KB") to be 1
    expect sys_bytesize.compare_sizes("512 B", "1 KB") to be -1
    expect sys_bytesize.compare_sizes("1 Kbit", "125 B") to be 0
end
test "parse_duration reads compact and worded durations"
    import sys_bytesize
    expect sys_bytesize.parse_duration(90) to be 90
    expect sys_bytesize.parse_duration("90") to be 90
    expect sys_bytesize.parse_duration("90s") to be 90
    expect sys_bytesize.parse_duration("1h30m") to be 5400
    expect sys_bytesize.parse_duration("1h 30m") to be 5400
    expect sys_bytesize.parse_duration("2d3h4m5s") to be 183845
    expect sys_bytesize.parse_duration("2 days 3 hours 4 minutes 5 seconds") to be 183845
    expect sys_bytesize.parse_duration("1 day and 2 hours") to be 93600
    expect sys_bytesize.parse_duration("1.5h") to be 5400
    expect sys_bytesize.parse_duration("1 week") to be 604800
    expect sys_bytesize.parse_duration("1 month") to be 2592000
    expect sys_bytesize.parse_duration("1 year") to be 31536000
end
test "parse_duration supports subsecond units and signs"
    import sys_bytesize
    expect sys_bytesize.parse_duration("500ms") to be 0.5
    expect sys_bytesize.parse_duration("1us") to be 0.000001
    expect sys_bytesize.parse_duration("1µs") to be 0.000001
    expect sys_bytesize.parse_duration("1μs") to be 0.000001
    expect sys_bytesize.parse_duration("1500ms") to be 1.5
    expect math.round(sys_bytesize.parse_duration("250ns") * 1000000000) to be 250
    expect sys_bytesize.parse_duration("-1h30m") to be -5400
    expect sys_bytesize.parse_duration("+2m") to be 120
end
test "parse_duration accepts ISO 8601 and clock notation"
    import sys_bytesize
    expect sys_bytesize.parse_duration("P1DT2H3M4S") to be 93784
    expect sys_bytesize.parse_duration("PT0.5S") to be 0.5
    expect sys_bytesize.parse_duration("P2W") to be 1209600
    expect sys_bytesize.parse_duration("P1Y2M3DT4H5M6S") to be 36993906
    expect sys_bytesize.parse_duration("1:30") to be 90
    expect sys_bytesize.parse_duration("01:30:05") to be 5405
    expect sys_bytesize.parse_duration("-01:30:05") to be -5405
end
test "parse_duration accepts units, records, and rejects bad input"
    import sys_bytesize
    expect sys_bytesize.parse_duration(2, "h") to be 7200
    expect sys_bytesize.parse_duration("1.5", "h") to be 5400
    expect sys_bytesize.parse_duration({minutes: 2, seconds: 30}) to be 150
    expect sys_bytesize.parse_duration({value: 1.5, unit: "h"}) to be 5400
    set rejected to no
    try
        sys_bytesize.parse_duration("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_duration("abc")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_duration("1 xyz")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_duration("P1X")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.parse_duration(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "format_duration renders compact durations by default"
    import sys_bytesize
    expect sys_bytesize.format_duration(0) to be "0s"
    expect sys_bytesize.format_duration(1) to be "1s"
    expect sys_bytesize.format_duration(59) to be "59s"
    expect sys_bytesize.format_duration(60) to be "1m"
    expect sys_bytesize.format_duration(90) to be "1m 30s"
    expect sys_bytesize.format_duration(3661) to be "1h 1m 1s"
    expect sys_bytesize.format_duration(90061) to be "1d 1h 1m 1s"
    expect sys_bytesize.format_duration(-90) to be "-1m 30s"
    expect sys_bytesize.format_duration(1.5) to be "1.5s"
    expect sys_bytesize.format_duration(59.9996) to be "1m"
    expect sys_bytesize.format_duration(3599.9996) to be "1h"
end
test "format_duration renders subsecond durations adaptively"
    import sys_bytesize
    expect sys_bytesize.format_duration(0.5) to be "500ms"
    expect sys_bytesize.format_duration(0.0015) to be "1.5ms"
    expect sys_bytesize.format_duration(0.0000015) to be "1.5us"
    expect sys_bytesize.format_duration(0.0000005) to be "500ns"
    expect sys_bytesize.format_duration(0.9999999) to be "1s"
end
test "format_duration supports long, clock, and ISO modes"
    import sys_bytesize
    expect sys_bytesize.format_duration(90, "long") to be "1 minute and 30 seconds"
    expect sys_bytesize.format_duration(90061, "long") to be "1 day, 1 hour, 1 minute and 1 second"
    expect sys_bytesize.format_duration(90, "clock") to be "00:01:30"
    expect sys_bytesize.format_duration(3661, "clock") to be "01:01:01"
    expect sys_bytesize.format_duration(-90, "clock") to be "-00:01:30"
    expect sys_bytesize.format_duration(90, "iso") to be "PT1M30S"
    expect sys_bytesize.format_duration(90061, "iso") to be "P1DT1H1M1S"
    expect sys_bytesize.format_duration(0, "iso") to be "PT0S"
    expect sys_bytesize.format_duration(0.5, "iso") to be "PT0.5S"
end
test "format_duration supports options, units, and rejects bad input"
    import sys_bytesize
    expect sys_bytesize.format_duration(90, {precision: 0}) to be "1m 30s"
    expect sys_bytesize.format_duration(90, {max_units: 1}) to be "1m"
    expect sys_bytesize.format_duration(90061, {max_units: 2}) to be "1d 1h"
    expect sys_bytesize.format_duration(90, "m") to be "1.5m"
    expect sys_bytesize.format_duration(5400, {unit: "h", space: yes}) to be "1.5 h"
    expect sys_bytesize.format_duration(1500, {unit: "ms"}) to be "1500000ms"
    expect sys_bytesize.format_duration(1, {long: yes}) to be "1 second"
    expect sys_bytesize.format_duration(1, {clock: yes}) to be "00:00:01"
    expect sys_bytesize.format_duration(1, {iso: yes}) to be "PT1S"
    set rejected to no
    try
        sys_bytesize.format_duration("abc")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.format_duration(1, "xyz")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.format_duration(1, {precision: -1})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.format_duration(1, {max_units: -1})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.format_duration(1, yes)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
