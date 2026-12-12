// Additional hardening coverage for sys_cron_parse.
test "matches_time accepts mixed-case RFC 3339 separators and zones"
    import sys_cron_parse to C
    expect C.matches_time("0 0 * * *", "2024-01-01t00:00:00z") to be yes
    expect C.matches_time("0 0 * * *", "2024-01-01T00:00:00z") to be yes
    expect C.matches_time("0 0 * * *", "2024-01-01t00:00:00Z") to be yes
    expect C.matches_time("0 0 * * *", "2024-01-01T00:00Z") to be yes
    expect C.matches_time("* * * * * *", "2024-01-01t00:00:00.999z") to be yes
    expect C.matches_time("30 18 31 12 *", "2024-12-31t23:30:00+0500") to be yes
    expect C.matches_time("0 0 1 1 *", "2024-01-01t00:00:00+05:30") to be no
    expect C.next_after("0 0 * * *", "2024-01-01t12:00:00z") to be 1704153600
end
test "forged star flags must agree with day restriction flags"
    import sys_cron_parse to C
    set dom_bad to C.parse_cron("* * * * *")
    set dom_bad.dom_star to no
    expect C.validate_cron(dom_bad) to be no
    set dom_caught to no
    try
        C.parse_cron(dom_bad)
    catch problem
        set dom_caught to yes
    end
    expect dom_caught to be yes
    set dow_bad to C.parse_cron("* * * * *")
    set dow_bad.dow_star to no
    expect C.validate_cron(dow_bad) to be no
    set dow_caught to no
    try
        C.parse_cron(dow_bad)
    catch problem
        set dow_caught to yes
    end
    expect dow_caught to be yes
    set typed_bad to C.parse_cron("* * * * *")
    set typed_bad.dom_star to "no"
    expect C.validate_cron(typed_bad) to be no
    set starred_step to C.parse_cron("0 0 */2 * MON")
    expect starred_step.dom_star to be yes
    expect starred_step.dom_restricted to be yes
    expect C.validate_cron(starred_step) to be yes
    set explicit_full to C.parse_cron("0 0 1-31 * MON")
    set explicit_full.dom_star to no
    expect C.validate_cron(explicit_full) to be yes
end
test "offset_minutes aliases utc_offset on times and parsed records"
    import sys_cron_parse to C
    expect C.matches_time("0 9 * * *", {epoch: 1704079800, offset_minutes: 330}) to be yes
    expect C.next_after("0 9 * * *", {epoch: 1704079800, offset_minutes: 330}) to be 1704166200
    set record to C.parse_cron("0 9 * * *")
    set record.offset_minutes to 330
    expect C.matches_time(record, 1704079800) to be yes
    expect C.next_after(record, 1704079800) to be 1704166200
    expect C.matches_time(record, "2024-01-01t09:00:00") to be yes
    expect C.matches_time(record, "2024-01-01T09:00:00Z") to be yes
    set bad to C.parse_cron("0 9 * * *")
    set bad.offset_minutes to 1440
    expect C.validate_cron(bad) to be no
end
test "date-only text and components honour parsed offsets"
    import sys_cron_parse to C
    set record to C.parse_cron("0 0 * * *")
    set record.utc_offset to 330
    expect C.matches_time(record, "2024-01-01") to be yes
    expect C.next_after(record, "2024-01-01") to be 1704133800
    expect C.next_after(record, 1704047400) to be 1704133800
    set nxt to C.next_after_components(record, "2024-01-01")
    expect nxt.year to be 2024
    expect nxt.month to be 1
    expect nxt.day to be 2
    expect nxt.hour to be 0
    expect nxt.minute to be 0
    expect nxt.second to be 0
    expect nxt.utc_offset to be 330
end
test "time offsets accept the full supported range and reject overflow"
    import sys_cron_parse to C
    expect C.matches_time("1 0 31 12 *", "2024-01-01T00:00:00+23:59") to be yes
    expect C.matches_time("59 23 1 1 *", "2024-01-01T00:00:00-23:59") to be yes
    expect C.matches_time("* * * * *", {epoch: 0, utc_offset: 1439}) to be yes
    expect C.matches_time("* * * * *", {epoch: 0, utc_offset: -1439}) to be yes
    expect C.next_after("* * * * *", {epoch: 0, utc_offset: 1439}) to be 60
    set bad_offsets to ["+24:00", "+23:60", "-24:00", "-23:60", "+99:99"]
    for each suffix in bad_offsets
        set caught to no
        try
            C.matches_time("* * * * *", "2024-01-01T00:00:00" + suffix)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_records to [1440, -1440, 0.5, -0.5]
    for each offset in bad_records
        set caught to no
        try
            C.matches_time("* * * * *", {epoch: 0, utc_offset: offset})
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "negative epochs and six-field boundaries stay strict"
    import sys_cron_parse to C
    expect C.matches_time("* * * * * *", -1) to be yes
    expect C.next_after("* * * * * *", -1) to be 0
    expect C.next_after("0 0 * * *", -1) to be 0
    expect C.next_after("0 0 * * *", 0) to be 86400
    expect C.matches_time("* * * * *", 0) to be yes
    expect C.matches_time("* * * * *", 30) to be no
    expect C.matches_time("* * * * * *", 30) to be yes
    expect C.next_after("* * * * * *", 30) to be 31
    expect C.next_after("30 * * * * *", 30) to be 90
    expect C.next_after("*/30 * * * * *", 30) to be 60
    expect C.next_after("0 0 * * *", -86400) to be 0
    expect C.next_after("0 0 * * *", -86401) to be -86400
end
test "question-mark stars keep Vixie intersection semantics"
    import sys_cron_parse to C
    set parsed to C.parse_cron("0 0 ? * */2")
    expect parsed.dom_star to be yes
    expect parsed.dom_restricted to be no
    expect parsed.dow_star to be yes
    expect parsed.dow_restricted to be yes
    expect C.matches_time("0 0 ? * */2", 1704067200) to be no
    expect C.matches_time("0 0 ? * */2", 1704153600) to be yes
    expect C.next_after("0 0 ? * */2", 1704067200) to be 1704153600
end
test "Sunday alias ranges and steps remain normalised"
    import sys_cron_parse to C
    expect C.parse_cron("0 0 * * 7-7/1").day_of_week to be [0]
    expect C.parse_cron("0 0 * * 6-7/1").day_of_week to be [0, 6]
    expect C.parse_cron("0 0 * * 0/2").day_of_week to be [0, 2, 4, 6]
    expect C.parse_cron("0 0 * * MON-FRI/2").day_of_week to be [1, 3, 5]
    expect C.matches_time("0 0 * * 7-7/1", 1704585600) to be yes
    expect C.matches_time("0 0 * * 7-7/1", 1704672000) to be no
end
test "conflicting record aliases are rejected instead of silently ignored"
    import sys_cron_parse to C
    expect C.matches_time("0 9 * * *", {epoch: 1704079800, utc_offset: 330, offset_minutes: 330}) to be yes
    set conflicting_offsets to [{epoch: 0, utc_offset: 330, offset_minutes: 0}, {epoch: 0, utc_offset: 0, offset_minutes: 330}, {epoch: 0, utc_offset: 0, offset_minutes: 1440}]
    for each candidate in conflicting_offsets
        set caught to no
        try
            C.matches_time("* * * * *", candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set conflicting_epochs to [{epoch: 0, timestamp: 60}, {epoch: 0, timestamp: -60}]
    for each candidate in conflicting_epochs
        set caught to no
        try
            C.matches_time("* * * * *", candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    expect C.matches_time("* * * * *", {epoch: 0, timestamp: 0}) to be yes
    set parsed to C.parse_cron("0 9 * * *")
    set parsed.utc_offset to 330
    set parsed.offset_minutes to 0
    expect C.validate_cron(parsed) to be no
    set parse_caught to no
    try
        C.parse_cron(parsed)
    catch problem
        set parse_caught to yes
    end
    expect parse_caught to be yes
    set consistent to C.parse_cron("0 9 * * *")
    set consistent.utc_offset to 330
    set consistent.offset_minutes to 330
    expect C.validate_cron(consistent) to be yes
    expect C.matches_time(consistent, 1704079800) to be yes
end
