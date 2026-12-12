// Tests for the sys_cron_parse package.
test "parse_cron reads the classic five fields"
    import sys_cron_parse to C
    set parsed to C.parse_cron("*/15 9-17 * * MON-FRI")
    expect parsed.kind to be "cron"
    expect parsed.has_seconds to be no
    expect parsed.minute to be [0, 15, 30, 45]
    expect parsed.hour to be [9, 10, 11, 12, 13, 14, 15, 16, 17]
    expect parsed.day_of_month to be [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]
    expect parsed.month to be [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
    expect parsed.day_of_week to be [1, 2, 3, 4, 5]
    expect parsed.dom_restricted to be no
    expect parsed.dow_restricted to be yes
    expect parsed.minutes to be parsed.minute
    expect parsed.hours to be parsed.hour
    expect parsed.days_of_month to be parsed.day_of_month
    expect parsed.months to be parsed.month
    expect parsed.days_of_week to be parsed.day_of_week
end
test "parse_cron reads lists, ranges, steps, and names"
    import sys_cron_parse to C
    set parsed to C.parse_cron("5/15 8-10/2 1,15 JAN-MAR MON-FRI")
    expect parsed.minute to be [5, 20, 35, 50]
    expect parsed.hour to be [8, 10]
    expect parsed.day_of_month to be [1, 15]
    expect parsed.month to be [1, 2, 3]
    expect parsed.day_of_week to be [1, 2, 3, 4, 5]
    expect C.parse_cron("0 0 * JAN,JUL *").month to be [1, 7]
    expect C.parse_cron("0 0 * * SUN,TUE,THU").day_of_week to be [0, 2, 4]
    expect C.parse_cron("0 0 * * 5-7").day_of_week to be [0, 5, 6]
    expect C.parse_cron("0 0 * * 0-7").day_of_week to be [0, 1, 2, 3, 4, 5, 6]
    expect C.parse_cron("0 0 * * 7").day_of_week to be [0]
    expect C.parse_cron("0 0 * * saturday").day_of_week to be [6]
    expect C.parse_cron("0 0 * * */2").day_of_week to be [0, 2, 4, 6]
end
test "parse_cron accepts six fields with leading seconds"
    import sys_cron_parse to C
    set parsed to C.parse_cron("*/10 0 12 * * MON")
    expect parsed.has_seconds to be yes
    expect parsed.second to be [0, 10, 20, 30, 40, 50]
    expect parsed.minute to be [0]
    expect parsed.hour to be [12]
    expect parsed.day_of_week to be [1]
    expect C.parse_cron("30 15 10 * * *").second to be [30]
    expect C.parse_cron("30 15 10 * * *").minute to be [15]
    expect C.parse_cron("30 15 10 * * *").hour to be [10]
end
test "parse_cron expands the common macros"
    import sys_cron_parse to C
    set daily to C.parse_cron("@daily")
    expect daily.macro to be "@daily"
    expect daily.text to be "@daily"
    expect daily.expression to be "0 0 * * *"
    expect daily.has_seconds to be no
    expect daily.minute to be [0]
    expect daily.hour to be [0]
    expect C.parse_cron("@midnight").expression to be "0 0 * * *"
    expect C.parse_cron("@hourly").expression to be "0 * * * *"
    expect C.parse_cron("@weekly").expression to be "0 0 * * 0"
    expect C.parse_cron("@monthly").expression to be "0 0 1 * *"
    expect C.parse_cron("@yearly").expression to be "0 0 1 1 *"
    expect C.parse_cron("@annually").expression to be "0 0 1 1 *"
    expect C.parse_cron("@minutely").expression to be "* * * * *"
    expect C.parse_cron("@secondly").has_seconds to be yes
    expect C.parse_cron("@secondly").expression to be "* * * * * *"
end
test "parse_cron exposes field records and accepts parsed records"
    import sys_cron_parse to C
    set parsed to C.parse_cron("*/15 * * * *")
    expect parsed.minute_field.name to be "minute"
    expect parsed.minute_field.values to be [0, 15, 30, 45]
    expect parsed.minute_field.wildcard to be no
    expect parsed.hour_field.wildcard to be yes
    set again to C.parse_cron(parsed)
    expect again.minute to be parsed.minute
    expect again.source to be parsed.source
end
test "question marks act as day-field wildcards"
    import sys_cron_parse to C
    set parsed to C.parse_cron("0 0 ? * MON")
    expect parsed.dom_restricted to be no
    expect parsed.dow_restricted to be yes
    expect C.matches_time("0 0 ? * MON", 1704672000) to be yes
    expect C.matches_time("0 0 ? * MON", 1704067200) to be yes
    expect C.matches_time("0 0 ? * MON", 1704153600) to be no
end
test "validate_cron accepts valid expressions"
    import sys_cron_parse to C
    expect C.validate_cron("* * * * *") to be yes
    expect C.validate_cron("0 0 1 1 *") to be yes
    expect C.validate_cron("0 0 * * 0") to be yes
    expect C.validate_cron("0 0 * * 7") to be yes
    expect C.validate_cron("*/5 1-23/2 1,15 JAN-DEC MON-FRI") to be yes
    expect C.validate_cron("0 0 0 1 1 *") to be yes
    expect C.validate_cron("@hourly") to be yes
    expect C.validate_cron(C.parse_cron("@weekly")) to be yes
end
test "validate_cron rejects malformed expressions without throwing"
    import sys_cron_parse to C
    set invalid_cases to ["", "   ", "* * * *", "* * * * * * *", "60 * * * *", "* 24 * * *", "* * 0 * *", "* * 32 * *", "* * * 0 *", "* * * 13 *", "* * * * 8", "*/0 * * * *", "*/x * * * *", "1,,2 * * * *", "5-1 * * * *", "0 0 * * FOO", "@nope", "1- * * * *", "-5 * * * *", "1/ * * * *", "1--5 * * * *", "0 0 * * 5-1", "0 0 * * SAT-SUN", "0 0 * * 7/2"]
    for each candidate in invalid_cases
        set caught to no
        try
            C.parse_cron(candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        expect C.validate_cron(candidate) to be no
    end
end
test "validate_cron rejects non-text inputs without throwing"
    import sys_cron_parse to C
    expect C.validate_cron(nothing) to be no
    expect C.validate_cron(123) to be no
    expect C.validate_cron({foo: 1}) to be no
    expect C.validate_cron(["*", "*", "*", "*", "*"]) to be no
    set caught to no
    try
        C.parse_cron(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "matches_time checks every field at second resolution"
    import sys_cron_parse to C
    expect C.matches_time("* * * * *", 0) to be yes
    expect C.matches_time("* * * * *", 30) to be no
    expect C.matches_time("0 0 * * *", 0) to be yes
    expect C.matches_time("0 0 * * *", 60) to be no
    expect C.matches_time("0 0 * * *", 86400) to be yes
    expect C.matches_time("30 15 10 * * *", 1704104130) to be yes
    expect C.matches_time("30 15 10 * * *", 1704104100) to be no
end
test "matches_time honours weekday names and business hours"
    import sys_cron_parse to C
    expect C.matches_time("*/15 9-17 * * MON-FRI", 1704101400) to be yes
    expect C.matches_time("*/15 9-17 * * MON-FRI", 1704101460) to be no
    expect C.matches_time("*/15 9-17 * * MON-FRI", 1704099600) to be yes
    expect C.matches_time("*/15 9-17 * * MON-FRI", 1704499200) to be no
    expect C.matches_time("0 0 * * 7", 1704585600) to be yes
    expect C.matches_time("0 0 * * SUN", 1704585600) to be yes
end
test "matches_time applies the Vixie day union rule"
    import sys_cron_parse to C
    expect C.matches_time("0 0 1 * 1", 1704067200) to be yes
    expect C.matches_time("0 0 1 * 1", 1704672000) to be yes
    expect C.matches_time("0 0 1 * 1", 1706745600) to be yes
    expect C.matches_time("0 0 1 * 1", 1704153600) to be no
    expect C.matches_time("0 0 1 * *", 1704067200) to be yes
    expect C.matches_time("0 0 1 * *", 1704672000) to be no
    expect C.matches_time("0 0 * * 1", 1704067200) to be yes
    expect C.matches_time("0 0 * * 1", 1704672000) to be yes
    expect C.matches_time("0 0 * * 1", 1704153600) to be no
end
test "matches_time accepts epoch seconds, ISO text, and records"
    import sys_cron_parse to C
    expect C.matches_time("0 0 * * *", 0) to be yes
    expect C.matches_time("0 0 * * *", "1970-01-01T00:00:00Z") to be yes
    expect C.matches_time("0 0 * * *", "1970-01-01 00:00:00") to be yes
    expect C.matches_time("0 0 * * *", {year: 1970, month: 1, day: 1, hour: 0, minute: 0}) to be yes
    expect C.matches_time("0 0 * * *", {epoch: 0}) to be yes
    expect C.matches_time("0 0 * * *", {timestamp: 0}) to be yes
    expect C.matches_time("0 0 * * *", "1970-01-01T00:00:01Z") to be no
end
test "matches_time normalises explicit ISO offsets to UTC"
    import sys_cron_parse to C
    expect C.matches_time("30 18 31 12 *", "2024-01-01T00:00:00+05:30") to be yes
    expect C.matches_time("0 0 1 1 *", "2024-01-01T00:00:00+05:30") to be no
    expect C.matches_time("0 0 1 1 *", "2024-01-01T00:00:00-05:00") to be no
    expect C.matches_time("0 5 1 1 *", "2024-01-01T00:00:00-05:00") to be yes
end
test "matches_time evaluates record offsets as local wall time"
    import sys_cron_parse to C
    expect C.matches_time("0 9 * * *", {year: 2024, month: 1, day: 1, hour: 9, minute: 0, utc_offset: 330}) to be yes
    expect C.matches_time("0 9 * * *", {epoch: 1704079800, utc_offset: 330}) to be yes
    expect C.matches_time("0 9 * * *", 1704079800) to be no
end
test "parsed offsets apply to zone-less ISO text like numeric epochs"
    import sys_cron_parse to C
    set record to C.parse_cron("0 9 * * *")
    set record.utc_offset to 330
    expect C.matches_time(record, 1704079800) to be yes
    expect C.matches_time(record, "2024-01-01T09:00:00") to be yes
    expect C.matches_time(record, "2024-01-01T09:00:00Z") to be yes
    expect C.matches_time(record, "2024-01-01T09:00:00+05:30") to be no
    expect C.next_after(record, 1704079800) to be 1704166200
    expect C.next_after(record, "2024-01-01T09:00:00") to be 1704166200
end
test "next_after is strictly after the supplied instant"
    import sys_cron_parse to C
    expect C.next_after("* * * * *", 0) to be 60
    expect C.next_after("* * * * *", 59) to be 60
    expect C.next_after("* * * * *", 60) to be 120
    expect C.next_after("*/15 * * * *", 0) to be 900
    expect C.next_after("*/15 * * * *", 900) to be 1800
    expect C.next_after("*/30 * * * * *", 0) to be 30
    expect C.next_after("*/30 * * * * *", 30) to be 60
end
test "next_after crosses days, months, and years"
    import sys_cron_parse to C
    expect C.next_after("0 0 * * *", 0) to be 86400
    expect C.next_after("@daily", 1704067200) to be 1704153600
    expect C.next_after("0 0 1 1 *", 1704067200) to be 1735689600
    expect C.next_after("0 0 1 * *", 1704067200) to be 1706745600
    expect C.next_after("0 0 31 * *", 1704067200) to be 1706659200
    expect C.next_after("0 0 29 2 *", 1704067200) to be 1709164800
    expect C.next_after("0 0 29 2 *", 1709164800) to be 1835395200
end
test "next_after handles weekdays and business schedules"
    import sys_cron_parse to C
    expect C.next_after("0 0 * * MON", 1704067200) to be 1704672000
    expect C.next_after("0 0 * * SUN", 1704067200) to be 1704585600
    expect C.next_after("0 0 * * 7", 1704067200) to be 1704585600
    expect C.next_after("0 9 * * 1-5", 1704067200) to be 1704099600
    expect C.next_after("0 9 * * 1-5", 1704448800) to be 1704704400
    expect C.next_after("*/15 9-17 * * MON-FRI", 1704099600) to be 1704100500
end
test "next_after follows the Vixie day union rule"
    import sys_cron_parse to C
    expect C.next_after("0 0 1 * 1", 1704067200) to be 1704672000
    expect C.next_after("0 0 1 * *", 1704067200) to be 1706745600
    expect C.next_after("0 0 * * 1", 1704067200) to be 1704672000
end
test "next_after accepts ISO text and record time inputs"
    import sys_cron_parse to C
    expect C.next_after("0 0 29 2 *", "2024-01-01T00:00:00Z") to be 1709164800
    expect C.next_after("0 0 * * *", {year: 2024, month: 1, day: 1, hour: 12, minute: 0}) to be 1704153600
    expect C.next_after("0 0 * * *", {epoch: 0, utc_offset: 330}) to be 66600
    expect C.next_after("0 9 * * *", {year: 2024, month: 1, day: 1, hour: 8, minute: 0, utc_offset: 330}) to be 1704079800
end
test "next_after_components returns the matching calendar record"
    import sys_cron_parse to C
    set next to C.next_after_components("0 0 * * *", 0)
    expect next.year to be 1970
    expect next.month to be 1
    expect next.day to be 2
    expect next.hour to be 0
    expect next.minute to be 0
    expect next.second to be 0
    expect next.epoch to be 86400
end
test "next_after refuses results beyond the supported epoch range"
    import sys_cron_parse to C
    set message to ""
    set caught to no
    try
        C.next_after("* * * * *", 9000000000000000)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "sys_cron_parse: next occurrence is outside the supported epoch range") to be yes
    set leap_caught to no
    try
        C.next_after("0 0 29 2 *", 9000000000000000)
    catch problem
        set leap_caught to yes
    end
    expect leap_caught to be yes
    set components_caught to no
    try
        C.next_after_components("* * * * *", 9000000000000000)
    catch problem
        set components_caught to yes
    end
    expect components_caught to be yes
end
test "next_after accepts the largest supported epoch boundary"
    import sys_cron_parse to C
    expect C.next_after("* * * * *", 8999999999999940) to be 9000000000000000
    expect C.matches_time("* * * * *", 9000000000000000) to be yes
    set calendar_caught to no
    try
        C.next_after_components("* * * * *", 8999999999999940)
    catch problem
        set calendar_caught to yes
    end
    expect calendar_caught to be yes
end
test "next_after rejects impossible schedules and invalid inputs"
    import sys_cron_parse to C
    set caught to no
    try
        C.next_after("0 0 31 2 *", 1704067200)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set bad_time to no
    try
        C.next_after("0 0 * * *", {foo: 1})
    catch problem
        set bad_time to yes
    end
    expect bad_time to be yes
    set bad_text to no
    try
        C.matches_time("0 0 * * *", "not a date")
    catch problem
        set bad_text to yes
    end
    expect bad_text to be yes
    set bad_offset to no
    try
        C.matches_time("0 0 * * *", "2024-01-01T00:00:00+99:99")
    catch problem
        set bad_offset to yes
    end
    expect bad_offset to be yes
    set bad_record to no
    try
        C.matches_time("0 0 * * *", {year: 2024, month: 2, day: 31})
    catch problem
        set bad_record to yes
    end
    expect bad_record to be yes
end
test "parse_cron rejects invalid calendar ranges and bad offsets"
    import sys_cron_parse to C
    set bad_dates to ["2024-13-01T00:00:00Z", "2024-01-32T00:00:00Z", "2024-02-31T00:00:00Z", "2023-02-29T00:00:00Z", "2024-01-01T24:00:00Z", "2024-01-01T00:60:00Z", "2024-01-01T00:00:60Z"]
    for each candidate in bad_dates
        set caught to no
        try
            C.matches_time("* * * * *", candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "matches_time and next_after work before the Unix epoch"
    import sys_cron_parse to C
    expect C.matches_time("0 0 * * *", -86400) to be yes
    expect C.next_after("0 0 * * *", -86400) to be 0
    expect C.next_after("0 0 * * *", -172800) to be -86400
end
test "aliases parse and validate mirror the primary API"
    import sys_cron_parse to C
    expect C.parse("0 0 * * *").minute to be [0]
    expect C.validate("0 0 * * *") to be yes
    expect C.validate("bad") to be no
    expect C.matches_cron("0 0 * * *", 0) to be yes
end
test "validate_cron rejects forged parsed cron records"
    import sys_cron_parse to C
    set empty_record to {kind: "cron"}
    expect C.validate_cron(empty_record) to be no
    set caught to no
    try
        C.parse_cron(empty_record)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set matches_caught to no
    try
        C.matches_time(empty_record, 0)
    catch problem
        set matches_caught to yes
    end
    expect matches_caught to be yes
    set base to {kind: "cron", has_seconds: no, second: [0], minute: [0], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: yes, dow_restricted: yes}
    expect C.validate_cron(base) to be yes
    set forged to [
        {kind: "cron", has_seconds: no, second: [0], minute: [60], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [5, 1], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [1.5], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: "0", hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [30], minute: [0], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [0], hour: [24], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [0], hour: [0], day_of_month: [0], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [0], hour: [0], day_of_month: [1], month: [13], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [0], hour: [0], day_of_month: [1], month: [1], day_of_week: [7], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: "no", second: [0], minute: [0], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no},
        {kind: "cron", has_seconds: no, second: [0], minute: [0], hour: [0], day_of_month: [1], month: [1], day_of_week: [0], dom_restricted: no, dow_restricted: no, utc_offset: 100000}
    ]
    for each candidate in forged
        expect C.validate_cron(candidate) to be no
        set parse_caught to no
        try
            C.parse_cron(candidate)
        catch problem
            set parse_caught to yes
        end
        expect parse_caught to be yes
    end
end
test "matches_time rejects malformed ISO clock and zone designators"
    import sys_cron_parse to C
    set bad_times to ["2024-01-01T1.5:00:00Z", "2024-01-01T01:2.5:00Z", "2024-01-01T01:02:3.5Z", "2024-01-01T12:30:00.abcZ", "2024-01-01T12:30:00.Z", "2024-01-01T1e1:00:00Z", "2024-01-01T12:3:00Z", "2024-01-01T12:30:0Z", "2024-01-01T12:30:00+05:30Z", "2024-01-01T12:30:00Z+05:30", "2024-01-01T12:30:00+05:30-02:00", "2024-01-01T12:30:00+05:30+01:00", "2024-01-01T12:30:00abc", "2024-1-01T12:30:00Z", "2024-01-1T12:30:00Z"]
    for each candidate in bad_times
        set caught to no
        try
            C.matches_time("* * * * *", candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    expect C.matches_time("0 0 * * *", "1970-01-01T00:00:00.5Z") to be yes
    expect C.matches_time("0 0 * * *", "1970-01-01T00:00:00.123456Z") to be yes
end
test "matches_time and next_after reject invalid record fields and offsets"
    import sys_cron_parse to C
    set bad_times to [
        {year: 2024, month: 1, day: 1, hour: 1.5},
        {year: 2024, month: 1, day: 1, minute: 1.5},
        {year: 2024, month: 1, day: 1, second: 1.5},
        {year: 2024.5, month: 1, day: 1},
        {year: 2024, month: 1.5, day: 1},
        {year: 2024, month: 1, day: 1.5},
        {year: 2024, month: 1, day: 1, hour: 24},
        {year: 2024, month: 1, day: 1, minute: 60},
        {year: 2024, month: 1, day: 1, second: 60},
        {year: 1000000000, month: 1, day: 1},
        {epoch: 0, utc_offset: 0.001},
        {epoch: 0, utc_offset: 1440},
        {epoch: 0, utc_offset: 100000},
        {epoch: 0, offset_minutes: 0.5},
        {epoch: 1e308},
        {timestamp: 1e308},
        {year: 1e308, month: 1, day: 1}
    ]
    for each candidate in bad_times
        set caught to no
        try
            C.matches_time("* * * * *", candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught_offset to no
    try
        C.next_after("0 0 * * *", {epoch: 0, utc_offset: 0.001})
    catch problem
        set caught_offset to yes
    end
    expect caught_offset to be yes
    set caught_big_offset to no
    try
        C.next_after("0 0 * * *", {epoch: 0, utc_offset: 100000})
    catch problem
        set caught_big_offset to yes
    end
    expect caught_big_offset to be yes
end
test "parse_cron and validate_cron reject oversized inputs"
    import sys_cron_parse to C
    set huge_expression to ""
    set index to 0
    while index < 4200
        set huge_expression to huge_expression + "1"
        set index to index + 1
    end
    set caught to no
    try
        C.parse_cron(huge_expression)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.validate_cron(huge_expression) to be no
    set huge_field to ""
    set index to 0
    while index < 1100
        set huge_field to huge_field + "1"
        set index to index + 1
    end
    set field_caught to no
    try
        C.parse_cron(huge_field + " 0 * * *")
    catch problem
        set field_caught to yes
    end
    expect field_caught to be yes
    set list_expression to "0 0 * * "
    set index to 0
    while index < 300
        set list_expression to list_expression + "1,"
        set index to index + 1
    end
    set list_expression to list_expression + "1"
    set list_caught to no
    try
        C.parse_cron(list_expression)
    catch problem
        set list_caught to yes
    end
    expect list_caught to be yes
end
test "matches_time rejects oversized raw time text before trimming"
    import sys_cron_parse to C
    set padded to ""
    set index to 0
    while index < 300
        set padded to padded + " "
        set index to index + 1
    end
    set padded to padded + "1970-01-01T00:00:00Z"
    set message to ""
    set caught to no
    try
        C.matches_time("* * * * *", padded)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "sys_cron_parse: time text is too long") to be yes
    set next_caught to no
    try
        C.next_after("* * * * *", padded)
    catch problem
        set next_caught to yes
    end
    expect next_caught to be yes
    set short_padded to ""
    set index to 0
    while index < 100
        set short_padded to short_padded + " "
        set index to index + 1
    end
    set short_padded to short_padded + "1970-01-01T00:00:00Z"
    expect C.matches_time("0 0 * * *", short_padded) to be yes
end
test "parse_cron rejects numeric field and step overflow as validation errors"
    import sys_cron_parse to C
    set huge_digits to ""
    set index to 0
    while index < 400
        set huge_digits to huge_digits + "9"
        set index to index + 1
    end
    set field_message to ""
    set field_caught to no
    try
        C.parse_cron(huge_digits + " 0 * * *")
    catch error of Runtime failure
        set field_caught to yes
        set field_message to failure.message
    end
    expect field_caught to be yes
    expect contains(field_message, "sys_cron_parse: minute value is too large") to be yes
    expect C.validate_cron(huge_digits + " 0 * * *") to be no
    set step_message to ""
    set step_caught to no
    try
        C.parse_cron("0/" + huge_digits + " * * * *")
    catch error of Runtime failure
        set step_caught to yes
        set step_message to failure.message
    end
    expect step_caught to be yes
    expect contains(step_message, "sys_cron_parse: minute step is too large") to be yes
    expect C.validate_cron("0/" + huge_digits + " * * * *") to be no
    expect C.parse_cron("0000000000000000000000000000000000000005 * * * *").minute to be [5]
end
test "parse errors escape control characters in raw fragments"
    import sys_cron_parse to C
    set message to ""
    set caught to no
    try
        C.parse_cron("0 0 * * no\u001b[31m")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "sys_cron_parse: day_of_week value 'no") to be yes
    expect contains(message, "\\x1b") to be yes
    expect contains(message, "\u001b") to be no
    set macro_message to ""
    set macro_caught to no
    try
        C.parse_cron("@bad\u001b[31m")
    catch error of Runtime failure
        set macro_caught to yes
        set macro_message to failure.message
    end
    expect macro_caught to be yes
    expect contains(macro_message, "sys_cron_parse: unknown cron macro") to be yes
    expect contains(macro_message, "\\x1b") to be yes
    expect contains(macro_message, "\u001b") to be no
    set c1_message to ""
    set c1_caught to no
    try
        C.parse_cron("0 0 * * no\u009b31m")
    catch error of Runtime failure
        set c1_caught to yes
        set c1_message to failure.message
    end
    expect c1_caught to be yes
    expect contains(c1_message, "\\u009b") to be yes
    expect contains(c1_message, "\u009b") to be no
end
