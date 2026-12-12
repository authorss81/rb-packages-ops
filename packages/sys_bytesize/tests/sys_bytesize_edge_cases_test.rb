test "parse_duration rejects ambiguous digit separators"
    import sys_bytesize
    set rejected_cases to ["1,000s", "1,5h", "1;000s", "1.000,5s", "1,000,000ms"]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.parse_duration(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect sys_bytesize.parse_duration("2 days, 3 hours") to be 183600
    expect sys_bytesize.parse_duration("1 day, 2 hours") to be 93600
end
test "parse_duration validates clock ranges"
    import sys_bytesize
    set rejected_cases to ["1:60", "1:99", "00:60:00", "99:99:99", "1:-30"]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.parse_duration(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect sys_bytesize.parse_duration("59:59") to be 3599
    expect sys_bytesize.parse_duration("23:59:59") to be 86399
    expect sys_bytesize.parse_duration("60:00") to be 3600
end
test "format_size rejects invalid units option"
    import sys_bytesize
    set rejected_cases to [{units: "xyz"}, {units: 123}, {units: ""}]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.format_size(1500, candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect sys_bytesize.format_size(1500, {units: "iec"}) to be "1.46 KiB"
    expect sys_bytesize.format_size(1500, {units: "bits"}) to be "12 Kbit"
    expect sys_bytesize.format_size(1500, {units: "decimal"}) to be "1.5 KB"
    expect sys_bytesize.format_size(1500, {units: "si"}) to be "1.5 KB"
    expect sys_bytesize.format_size(1500, {units: "binary"}) to be "1.46 KiB"
end
test "parse_size only pluralizes known long unit names"
    import sys_bytesize
    set rejected_cases to ["1 ms", "1 Gs", "1 Ks", "1 Ts"]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.parse_size(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect sys_bytesize.parse_size("1 bytes") to be 1
    expect sys_bytesize.parse_size("1 kilobytes") to be 1000
    expect sys_bytesize.parse_size("1 kibibytes") to be 1024
    expect sys_bytesize.parse_size("1 bits") to be 0.125
    expect sys_bytesize.parse_size("1 kilobits") to be 125
end
test "to_bytes and to_bits validate record values with units"
    import sys_bytesize
    set rejected_cases to [{value: "2", unit: "KB"}, {value: yes, unit: "bit"}]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.to_bytes(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            sys_bytesize.to_bits(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect sys_bytesize.to_bytes({value: 2, unit: "KB"}) to be 2000
    expect sys_bytesize.to_bits({value: 2, unit: "KB"}) to be 16000
end
test "parse_duration validates ISO time designators"
    import sys_bytesize
    set rejected_cases to ["P1DT", "PT", "P1D2H", "P1D1Y", "PT1M1H", "P1D1D", "P1M2Y", "PT1S2H", "P1W1D", "P1.5Y2M", "P1WT2H", "P1Y1Y", "PT1H1H", "P1D1M", "P1Y2M3DT4H5M6S7H"]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.parse_duration(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect sys_bytesize.parse_duration("P1D") to be 86400
    expect sys_bytesize.parse_duration("PT1H") to be 3600
    expect sys_bytesize.parse_duration("P1DT2H") to be 93600
end
test "format_size promotes units at SI boundaries"
    import sys_bytesize
    expect sys_bytesize.format_size(999) to be "999 B"
    expect sys_bytesize.format_size(1000) to be "1 KB"
    expect sys_bytesize.format_size(1000000) to be "1 MB"
    expect sys_bytesize.format_size(1000000000) to be "1 GB"
    expect sys_bytesize.format_size(1000000000000) to be "1 TB"
    expect sys_bytesize.format_size(1000000000000000) to be "1 PB"
    expect sys_bytesize.format_size(math.pow(1000, 6)) to be "1 EB"
    expect sys_bytesize.format_size(math.pow(1000, 7)) to be "1 ZB"
    expect sys_bytesize.format_size(math.pow(1000, 8)) to be "1 YB"
end
test "format_size promotes units at IEC boundaries"
    import sys_bytesize
    expect sys_bytesize.format_size(1023, "iec") to be "1023 B"
    expect sys_bytesize.format_size(1024, "iec") to be "1 KiB"
    expect sys_bytesize.format_size(1048576, "iec") to be "1 MiB"
    expect sys_bytesize.format_size(1073741824, "iec") to be "1 GiB"
    expect sys_bytesize.format_size(1099511627776, "iec") to be "1 TiB"
    expect sys_bytesize.format_size(1125899906842624, "iec") to be "1 PiB"
    expect sys_bytesize.format_size(math.pow(1024, 6), "iec") to be "1 EiB"
    expect sys_bytesize.format_size(math.pow(1024, 7), "iec") to be "1 ZiB"
    expect sys_bytesize.format_size(math.pow(1024, 8), "iec") to be "1 YiB"
end
test "format_size supports largest bit units and negative promotion"
    import sys_bytesize
    expect sys_bytesize.format_size(sys_bytesize.parse_size("1 Ybit"), {units: "bits"}) to be "1 Ybit"
    expect sys_bytesize.format_size(sys_bytesize.parse_size("1 Yibit"), {units: "bits", base: 1024}) to be "1 Yibit"
    expect sys_bytesize.format_size(-1000) to be "-1 KB"
    expect sys_bytesize.format_size(-1000000) to be "-1 MB"
    expect sys_bytesize.format_size(-1024, "iec") to be "-1 KiB"
    expect sys_bytesize.format_size(0 - math.pow(1000, 8)) to be "-1 YB"
end
test "format_size clamps precision"
    import sys_bytesize
    expect sys_bytesize.format_size(1234567, {precision: 0}) to be "1 MB"
    expect sys_bytesize.format_size(1234567, {precision: 20}) to be sys_bytesize.format_size(1234567, {precision: 12})
    expect sys_bytesize.format_size(1500, {precision: 20}) to be "1.5 KB"
end
test "format_size supports decimal and iec size modes"
    import sys_bytesize
    expect sys_bytesize.format_size(1500, "decimal") to be "1.5 KB"
    expect sys_bytesize.format_size(1500, "si") to be "1.5 KB"
    expect sys_bytesize.format_size(1500, "iec") to be "1.46 KiB"
    expect sys_bytesize.format_size(1500, "binary") to be "1.46 KiB"
end
test "format_duration handles zero in every mode"
    import sys_bytesize
    expect sys_bytesize.format_duration(0) to be "0s"
    expect sys_bytesize.format_duration(0, "long") to be "0 seconds"
    expect sys_bytesize.format_duration(0, "clock") to be "00:00:00"
    expect sys_bytesize.format_duration(0, "iso") to be "PT0S"
    expect sys_bytesize.format_duration(0, "h") to be "0h"
    expect sys_bytesize.format_duration(0, {mode: "clock"}) to be "00:00:00"
end
test "format_duration uses long singular and plural labels"
    import sys_bytesize
    expect sys_bytesize.format_duration(1, "long") to be "1 second"
    expect sys_bytesize.format_duration(2, "long") to be "2 seconds"
    expect sys_bytesize.format_duration(60, "long") to be "1 minute"
    expect sys_bytesize.format_duration(120, "long") to be "2 minutes"
    expect sys_bytesize.format_duration(3600, "long") to be "1 hour"
    expect sys_bytesize.format_duration(7200, "long") to be "2 hours"
    expect sys_bytesize.format_duration(86400, "long") to be "1 day"
    expect sys_bytesize.format_duration(172800, "long") to be "2 days"
end
test "format_duration honors max_units across modes"
    import sys_bytesize
    expect sys_bytesize.format_duration(90061, {max_units: 0}) to be "1d 1h 1m 1s"
    expect sys_bytesize.format_duration(90061, {max_units: 1}) to be "1d"
    expect sys_bytesize.format_duration(90061, {max_units: 2}) to be "1d 1h"
    expect sys_bytesize.format_duration(90061, {long: yes, max_units: 2}) to be "1 day and 1 hour"
    expect sys_bytesize.format_duration(90061, {clock: yes, max_units: 2}) to be "25:01:01"
    expect sys_bytesize.format_duration(90061, {iso: yes, max_units: 2}) to be "P1DT1H1M1S"
    expect sys_bytesize.format_duration(90061, {maxUnits: 2}) to be "1d 1h"
end
test "format_duration clamps precision"
    import sys_bytesize
    expect sys_bytesize.format_duration(1.2345678901234, {precision: 20}) to be "1.23456789s"
    expect sys_bytesize.format_duration(1.2345678901234, {precision: 9}) to be "1.23456789s"
    expect sys_bytesize.format_duration(1.2345678901234, {iso: yes, precision: 20}) to be "PT1.23456789S"
    expect sys_bytesize.format_duration(1.2345678901234, {iso: yes, precision: 9}) to be "PT1.23456789S"
end
test "format_size rejects invalid options"
    import sys_bytesize
    set rejected_cases to ["xyz", {base: 2048}, {base: 100}, {base: "1024"}, {precision: 1.5}, {precision: "abc"}, {precision: -1}]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.format_size(1500, candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "to_bytes and to_bits reject malformed records"
    import sys_bytesize
    set byte_cases to [{}, {value: "5"}, {bytes: "5"}, {value: 2, unit: 123}]
    for each candidate in byte_cases
        set rejected to no
        try
            sys_bytesize.to_bytes(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set bit_cases to [{}, {value: "5"}, {bits: "5"}, {value: 2, unit: 123}]
    for each candidate in bit_cases
        set rejected to no
        try
            sys_bytesize.to_bits(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "parse_duration rejects signs inside components but keeps a leading sign"
    import sys_bytesize
    set rejected_cases to ["1h-30m", "1h+30m", "1h -30m", "1 day -2 hours", "P1D-2H", "P-1D", "1:+30", "01:30:-05"]
    for each candidate in rejected_cases
        set rejected to no
        try
            sys_bytesize.parse_duration(candidate)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect sys_bytesize.parse_duration("-1h30m") to be -5400
    expect sys_bytesize.parse_duration("+2m") to be 120
    expect sys_bytesize.parse_duration("-P1DT2H") to be -93600
    expect sys_bytesize.parse_duration("+01:30:05") to be 5405
end
test "formatting a negative value that rounds to zero omits the sign"
    import sys_bytesize
    expect sys_bytesize.format_size(-0.004) to be "0 B"
    expect sys_bytesize.format_size(-0.4, {precision: 0}) to be "0 B"
    expect sys_bytesize.format_size(-0.0001, "binary") to be "0 B"
    expect sys_bytesize.format_duration(-0.0004, "clock") to be "00:00:00"
    expect sys_bytesize.format_duration(-0.0004, "iso") to be "PT0S"
    expect sys_bytesize.format_duration(-0.0000000004, {precision: 0}) to be "0ns"
    expect sys_bytesize.format_size(-1500) to be "-1.5 KB"
    expect sys_bytesize.format_duration(-0.5) to be "-500ms"
    expect sys_bytesize.format_duration(-90, "clock") to be "-00:01:30"
end
test "to_bytes and to_bits reject conflicting explicit units"
    import sys_bytesize
    set rejected to no
    try
        sys_bytesize.to_bytes("1 KB", "MB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.to_bits("1 Kbit", "MB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.to_bytes("1 KB", "KiB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_bytesize.to_bits("1 KB", "Kbit")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    expect sys_bytesize.to_bytes("1 KB", "KB") to be 1000
    expect sys_bytesize.to_bytes("1 kilobyte", "KB") to be 1000
    expect sys_bytesize.to_bits("1 Kbit", "Kbit") to be 1000
    expect sys_bytesize.to_bits("1 KB", "kilobyte") to be 8000
end
test "to_bytes converts bit records symmetrically with to_bits"
    import sys_bytesize
    expect sys_bytesize.to_bytes({bits: 100}) to be 12.5
    expect sys_bytesize.to_bytes({bits: 101}) to be 12.625
    expect sys_bytesize.to_bytes({bits: 8}) to be 1
    expect sys_bytesize.to_bytes({bits: 0}) to be 0
    set rejected to no
    try
        sys_bytesize.to_bytes({bits: "100"})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
