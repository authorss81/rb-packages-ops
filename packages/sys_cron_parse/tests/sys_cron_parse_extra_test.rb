// Additional edge-case coverage for sys_cron_parse.
test "six-field expressions accept space-separated ISO input with offsets"
    import sys_cron_parse to C
    expect C.matches_time("30 30 18 31 12 *", "2024-01-01 00:00:30+05:30") to be yes
    expect C.matches_time("30 30 18 31 12 *", "2024-01-01T00:00:30+05:30") to be yes
    expect C.next_after("* * * * * *", "2024-01-01 00:00:30+05:30") to be 1704047431
    expect C.next_after("* * * * * *", "2024-01-01T00:00:30+05:30") to be 1704047431
end
test "record offsets carry next_after across year boundaries"
    import sys_cron_parse to C
    set record to C.parse_cron("0 0 1 1 *")
    set record.utc_offset to -300
    expect C.next_after(record, 1735621200) to be 1735707600
    set nxt to C.next_after_components(record, 1735621200)
    expect nxt.year to be 2025
    expect nxt.month to be 1
    expect nxt.day to be 1
    expect nxt.hour to be 0
    expect nxt.minute to be 0
    expect nxt.second to be 0
    expect nxt.utc_offset to be -300
end
test "next_after_components reports six-field second precision"
    import sys_cron_parse to C
    set nxt to C.next_after_components("*/10 * * * * *", {epoch: 0})
    expect nxt.epoch to be 10
    expect nxt.year to be 1970
    expect nxt.month to be 1
    expect nxt.day to be 1
    expect nxt.hour to be 0
    expect nxt.minute to be 0
    expect nxt.second to be 10
end
test "empty list items are rejected in every position"
    import sys_cron_parse to C
    set malformed to ["1, * * * *", ",1 * * * *", "* * * * 1,", "* * * *,", "1,,2 * * * *", "0 0 * * ,"]
    for each candidate in malformed
        expect C.validate_cron(candidate) to be no
        set caught to no
        try
            C.parse_cron(candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "Sunday alias collapses in single-value and range forms"
    import sys_cron_parse to C
    expect C.parse_cron("0 0 * * SUN-SUN").day_of_week to be [0]
    expect C.parse_cron("0 0 * * 7-7").day_of_week to be [0]
    expect C.parse_cron("0 0 * * 0-0").day_of_week to be [0]
    expect C.parse_cron("0 0 * * SAT-SAT").day_of_week to be [6]
    expect C.parse_cron("0 0 * * 0-7/3").day_of_week to be [0, 3, 6]
end
test "single-value steps run from their base through the field maximum"
    import sys_cron_parse to C
    expect C.parse_cron("5/10 * * * *").minute to be [5, 15, 25, 35, 45, 55]
    expect C.parse_cron("59/10 * * * *").minute to be [59]
    expect C.parse_cron("0 1/100 * * *").hour to be [1]
    expect C.parse_cron("0 0 * * 6/2").day_of_week to be [6]
    expect C.parse_cron("0 0 * * */100").day_of_week to be [0]
end
test "leap-day search skips the non-leap century 2100"
    import sys_cron_parse to C
    expect C.next_after("0 0 29 2 *", "2096-02-29T00:00:00Z") to be 4233686400
    expect C.matches_time("0 0 29 2 *", "2100-02-28T00:00:00Z") to be no
    expect C.matches_time("0 0 29 2 *", "2104-02-29T00:00:00Z") to be yes
end
test "extreme negative offsets keep epoch matching strict"
    import sys_cron_parse to C
    expect C.matches_time("* * * * *", {epoch: 0, utc_offset: -1439}) to be yes
    expect C.next_after("* * * * *", {epoch: 0, utc_offset: -1439}) to be 60
    expect C.matches_time("0 0 * * *", {epoch: 0, utc_offset: -1439}) to be no
end
