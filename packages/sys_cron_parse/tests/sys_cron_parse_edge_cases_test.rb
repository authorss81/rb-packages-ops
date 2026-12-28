// Additional real-world edge cases for the sys_cron_parse package.
test "parse_cron normalises whitespace and name casing"
    import sys_cron_parse to C
    set parsed to C.parse_cron(" \t0\n 0  *  jan  sun-sat ")
    expect parsed.month to be [1]
    expect parsed.day_of_week to be [0, 1, 2, 3, 4, 5, 6]
    expect C.parse_cron("0 0 * jan-dec *").month to be [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
    expect C.parse_cron("0 0 * * monday-friday").day_of_week to be [1, 2, 3, 4, 5]
end
test "parse_cron deduplicates overlapping lists and oversized steps"
    import sys_cron_parse to C
    expect C.parse_cron("0 0 1-5,3 * *").day_of_month to be [1, 2, 3, 4, 5]
    expect C.parse_cron("0 0 * * SUN,7,0").day_of_week to be [0]
    expect C.parse_cron("*/100 * * * *").minute to be [0]
    expect C.parse_cron("0/20 * * * *").minute to be [0, 20, 40]
    expect C.parse_cron("0 0 * * 1-5/2").day_of_week to be [1, 3, 5]
end
test "parse_cron accepts field boundaries and the Sunday alias"
    import sys_cron_parse to C
    set parsed to C.parse_cron("59 23 31 12 6")
    expect parsed.minute to be [59]
    expect parsed.hour to be [23]
    expect parsed.day_of_month to be [31]
    expect parsed.month to be [12]
    expect parsed.day_of_week to be [6]
    set with_seconds to C.parse_cron("59 59 23 31 12 6")
    expect with_seconds.has_seconds to be yes
    expect with_seconds.second to be [59]
    expect with_seconds.minute to be [59]
    expect with_seconds.hour to be [23]
    expect C.parse_cron("0 0 * * 0-7").day_of_week to be [0, 1, 2, 3, 4, 5, 6]
end
test "matches_time rejects non-canonical ISO offset widths"
    import sys_cron_parse to C
    set bad_offsets to [
        "2024-01-01T00:00:00+5:30",
        "2024-01-01T00:00:00+05:3",
        "2024-01-01T00:00:00+0005:30",
        "2024-01-01T00:00:00+05:030",
        "2024-01-01T00:00:00+5:3",
        "2024-01-01T00:00:00-5:30",
        "2024-01-01T00:00:00+005:030"
    ]
    for each candidate in bad_offsets
        set caught to no
        try
            C.matches_time("* * * * *", candidate)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    expect C.matches_time("* * * * *", "2024-01-01T00:00:00+05:30") to be yes
    expect C.matches_time("* * * * *", "2024-01-01T00:00:00-05:30") to be yes
    expect C.matches_time("* * * * *", "2024-01-01T00:00:00+0530") to be yes
    expect C.matches_time("* * * * *", "2024-01-01T00:00:00+05") to be yes
end
test "numeric epochs must be whole seconds"
    import sys_cron_parse to C
    set bad_epochs to [0.5, 1704067200.25, -0.5, 9000000000000000.9]
    for each candidate in bad_epochs
        set matches_caught to no
        try
            C.matches_time("* * * * *", candidate)
        catch problem
            set matches_caught to yes
        end
        expect matches_caught to be yes
        set next_caught to no
        try
            C.next_after("* * * * *", candidate)
        catch problem
            set next_caught to yes
        end
        expect next_caught to be yes
    end
    expect C.matches_time("0 0 * * *", 0) to be yes
    expect C.next_after("* * * * *", 0) to be 60
end
test "forged parsed records must have consistent day restriction flags"
    import sys_cron_parse to C
    set wildcard to C.parse_cron("* * * * *")
    expect C.validate_cron(wildcard) to be yes
    set explicit_full to C.parse_cron("0 0 1-31 * 0-6")
    expect explicit_full.dom_restricted to be yes
    expect explicit_full.dow_restricted to be yes
    expect C.validate_cron(explicit_full) to be yes
    set bad_dom to C.parse_cron("* * * * *")
    set bad_dom.day_of_month to [1]
    expect C.validate_cron(bad_dom) to be no
    set dom_caught to no
    try
        C.parse_cron(bad_dom)
    catch problem
        set dom_caught to yes
    end
    expect dom_caught to be yes
    set bad_dow to C.parse_cron("* * * * *")
    set bad_dow.day_of_week to [1]
    expect C.validate_cron(bad_dow) to be no
    set dow_caught to no
    try
        C.parse_cron(bad_dow)
    catch problem
        set dow_caught to yes
    end
    expect dow_caught to be yes
end
test "matches_time handles leap days and compact ISO offsets"
    import sys_cron_parse to C
    expect C.matches_time("0 0 29 2 *", 1709164800) to be yes
    expect C.matches_time("0 0 29 2 *", {year: 2024, month: 2, day: 29}) to be yes
    expect C.matches_time("0 0 * * *", "2024-02-29T00:00:00z") to be yes
    expect C.matches_time("30 18 31 12 *", "2024-12-31T23:30:00+0500") to be yes
    expect C.matches_time("0 5 1 1 *", "2024-01-01T00:00:00-05") to be yes
    expect C.matches_time("0 0 29 2 *", "2023-02-28T00:00:00Z") to be no
end
test "next_after respects the Gregorian 400-year leap cycle"
    import sys_cron_parse to C
    expect C.next_after("0 0 29 2 *", 3981312000) to be 4233686400
    expect C.next_after("0 0 * * *", 1740787199) to be 1740787200
    expect C.next_after("0 0 1 1 *", 1735689599) to be 1735689600
end
test "next_after rejects month and day combinations that never occur"
    import sys_cron_parse to C
    set impossible to ["0 0 30 2 *", "0 0 31 2 *", "0 0 31 4 *", "0 0 31 6 *", "0 0 31 9 *", "0 0 31 11 *", "0 0 31 2,4,6,9,11 *"]
    for each candidate in impossible
        set caught to no
        try
            C.next_after(candidate, 1704067200)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        expect C.validate_cron(candidate) to be yes
    end
end
test "star-prefixed day fields use Vixie intersection semantics"
    import sys_cron_parse to C
    set stepped_dom to C.parse_cron("0 0 */2 * MON")
    expect stepped_dom.dom_restricted to be yes
    expect stepped_dom.dom_star to be yes
    expect stepped_dom.dow_star to be no
    expect C.matches_time("0 0 */2 * MON", 1705276800) to be yes
    expect C.matches_time("0 0 */2 * MON", 1704672000) to be no
    expect C.next_after("0 0 */2 * MON", 1704067200) to be 1705276800
    set stepped_dow to C.parse_cron("0 0 15 * */2")
    expect stepped_dow.dom_star to be no
    expect stepped_dow.dow_star to be yes
    expect C.matches_time("0 0 15 * */2", 1707955200) to be yes
    expect C.matches_time("0 0 15 * */2", 1705276800) to be no
    expect C.next_after("0 0 15 * */2", 1704067200) to be 1707955200
    set question_dom to C.parse_cron("0 0 ?/2 * MON")
    expect question_dom.dom_star to be yes
    expect C.matches_time("0 0 ?/2 * MON", 1704672000) to be no
    expect C.next_after("0 0 ?/2 * MON", 1704067200) to be 1705276800
end
test "unstarred day fields keep the Vixie union rule"
    import sys_cron_parse to C
    expect C.matches_time("0 0 15 * MON", 1705276800) to be yes
    expect C.matches_time("0 0 15 * MON", 1707955200) to be yes
    expect C.matches_time("0 0 15 * MON", 1705363200) to be no
    expect C.next_after("0 0 15 * MON", 1705363200) to be 1705881600
    expect C.matches_time("0 0 * * MON", 1705363200) to be no
    expect C.matches_time("0 0 * * MON", 1704672000) to be yes
end
test "day possibility ignores stepped day fields that cannot occur"
    import sys_cron_parse to C
    set caught to no
    set message to ""
    try
        C.next_after("0 0 30 2 */2", 1704067200)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "sys_cron_parse: schedule has no possible calendar date") to be yes
end
test "error fragments escape Unicode format and separator code points"
    import sys_cron_parse to C
    set cases to [
        {input: "0 0 * * a\u2028b", escaped: "\\u2028", raw: "\u2028"},
        {input: "0 0 * * a\u2029b", escaped: "\\u2029", raw: "\u2029"},
        {input: "0 0 * * a\u202eb", escaped: "\\u202e", raw: "\u202e"},
        {input: "0 0 * * a\u2066b", escaped: "\\u2066", raw: "\u2066"},
        {input: "0 0 * * a\u2067b", escaped: "\\u2067", raw: "\u2067"},
        {input: "0 0 * * a\u2068b", escaped: "\\u2068", raw: "\u2068"},
        {input: "0 0 * * a\u2069b", escaped: "\\u2069", raw: "\u2069"},
        {input: "0 0 * * a\u200bb", escaped: "\\u200b", raw: "\u200b"},
        {input: "0 0 * * a\ufeffb", escaped: "\\ufeff", raw: "\ufeff"}
    ]
    for each candidate in cases
        set message to ""
        set caught to no
        try
            C.parse_cron(candidate.input)
        catch error of Runtime failure
            set caught to yes
            set message to failure.message
        end
        expect caught to be yes
        expect contains(message, candidate.escaped) to be yes
        expect contains(message, candidate.raw) to be no
    end
    set quote_message to ""
    set quote_caught to no
    try
        C.parse_cron("0 0 * * a\"b")
    catch error of Runtime failure
        set quote_caught to yes
        set quote_message to failure.message
    end
    expect quote_caught to be yes
    expect contains(quote_message, "\\\"") to be yes
    set apostrophe_message to ""
    set apostrophe_caught to no
    try
        C.parse_cron("0 0 * * a'b")
    catch error of Runtime failure
        set apostrophe_caught to yes
        set apostrophe_message to failure.message
    end
    expect apostrophe_caught to be yes
    expect contains(apostrophe_message, "\\'") to be yes
    set slash_message to ""
    set slash_caught to no
    try
        C.parse_cron("0 0 * * a\\b")
    catch error of Runtime failure
        set slash_caught to yes
        set slash_message to failure.message
    end
    expect slash_caught to be yes
    expect contains(slash_message, "\\\\") to be yes
end
test "weekday and weekend macros expand to Vixie schedules"
    import sys_cron_parse to C
    set weekdays to C.parse_cron("@weekdays")
    expect weekdays.macro to be "@weekdays"
    expect weekdays.expression to be "0 0 * * 1-5"
    expect weekdays.day_of_week to be [1, 2, 3, 4, 5]
    set weekends to C.parse_cron("@WEEKENDS")
    expect weekends.macro to be "@weekends"
    expect weekends.expression to be "0 0 * * 0,6"
    expect weekends.day_of_week to be [0, 6]
    expect C.validate_cron("@weekdays") to be yes
    expect C.validate_cron("@weekends") to be yes
end
test "four-letter weekday abbreviations and lowercase ISO separators"
    import sys_cron_parse to C
    expect C.parse_cron("0 0 * * WEDS").day_of_week to be [3]
    expect C.parse_cron("0 0 * * THURS").day_of_week to be [4]
    expect C.matches_time("0 0 * * *", "1970-01-01t00:00:00Z") to be yes
    expect C.matches_time("0 0 * * *", "1970-01-01t00:00:00z") to be yes
    expect C.next_after("0 0 * * *", "1970-01-01t12:00:00Z") to be 86400
end
test "forged star flags must agree with day restriction flags"
    import sys_cron_parse to C
    set base to C.parse_cron("0 0 * * *")
    expect base.dom_star to be yes
    expect base.dow_star to be yes
    set bad_dom to C.parse_cron("0 0 * * *")
    set bad_dom.dom_star to no
    expect C.validate_cron(bad_dom) to be no
    set dom_caught to no
    try
        C.parse_cron(bad_dom)
    catch problem
        set dom_caught to yes
    end
    expect dom_caught to be yes
    set bad_dow to C.parse_cron("0 0 * * *")
    set bad_dow.dow_star to no
    expect C.validate_cron(bad_dow) to be no
    set dow_caught to no
    try
        C.parse_cron(bad_dow)
    catch problem
        set dow_caught to yes
    end
    expect dow_caught to be yes
    set restricted_dom to C.parse_cron("0 0 1-31 * *")
    expect restricted_dom.dom_star to be no
    expect restricted_dom.dom_restricted to be yes
    expect C.validate_cron(restricted_dom) to be yes
end
