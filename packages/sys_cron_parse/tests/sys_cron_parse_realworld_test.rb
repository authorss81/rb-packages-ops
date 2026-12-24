// Additional real-world edge cases for the sys_cron_parse package.
test "matches_time accepts lowercase RFC 3339 t and z designators"
    import sys_cron_parse to C
    expect C.matches_time("0 0 * * *", "2024-01-01t00:00:00z") to be yes
    expect C.matches_time("30 18 31 12 *", "2024-12-31t23:30:00+0500") to be yes
    expect C.matches_time("0 0 29 2 *", "2024-02-29t00:00:00Z") to be yes
    expect C.next_after("0 0 * * *", "2024-01-01t12:00:00z") to be 1704153600
end
test "macros are case-insensitive and tolerate surrounding whitespace"
    import sys_cron_parse to C
    set daily to C.parse_cron("  @DAILY  ")
    expect daily.macro to be "@daily"
    expect daily.text to be "@DAILY"
    expect daily.expression to be "0 0 * * *"
    expect C.validate_cron("\t@AnNuAlLy\n") to be yes
    expect C.parse_cron("\t@AnNuAlLy\n").expression to be "0 0 1 1 *"
end
test "leap-day handling honours century rules"
    import sys_cron_parse to C
    expect C.matches_time("0 0 29 2 *", "2000-02-29T00:00:00Z") to be yes
    expect C.matches_time("0 0 29 2 *", "2100-02-28T00:00:00Z") to be no
    expect C.next_after("0 0 29 2 *", 951782400) to be 1078012800
    expect C.next_after("0 0 29 2 *", 4102444800) to be 4233686400
end
test "the Sunday alias works in ranges, lists, and steps"
    import sys_cron_parse to C
    expect C.parse_cron("0 0 * * 6-7").day_of_week to be [0, 6]
    expect C.parse_cron("0 0 * * 7,0,7").day_of_week to be [0]
    expect C.parse_cron("0 0 * * 0/2").day_of_week to be [0, 2, 4, 6]
    expect C.parse_cron("0 0 * * MON-FRI/2").day_of_week to be [1, 3, 5]
    expect C.matches_time("0 0 * * 6-7", 1704585600) to be yes
    expect C.matches_time("0 0 * * 6-7", 1704672000) to be no
end
test "date-only input and offsets that cross month boundaries"
    import sys_cron_parse to C
    expect C.matches_time("0 0 * * *", "2024-03-01") to be yes
    expect C.next_after("0 0 * * *", "2024-03-01") to be 1709337600
    expect C.matches_time("30 4 1 3 *", "2024-02-29T23:30:00-05:00") to be yes
    expect C.matches_time("30 18 31 12 *", "2025-01-01T00:00:00+05:30") to be yes
end
test "record offsets roll next_after across UTC midnight"
    import sys_cron_parse to C
    expect C.next_after("0 0 * * *", {year: 2024, month: 1, day: 1, hour: 0, minute: 0, utc_offset: 330}) to be 1704133800
    expect C.matches_time("0 0 * * *", {epoch: 1704047400, utc_offset: 330}) to be yes
end
