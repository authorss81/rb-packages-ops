test "parse_srt parses a basic two cue document"
    import media_srt_parse to S
    set source to "1\n00:00:01,000 --> 00:00:04,000\nHello world\n\n2\n00:00:05,500 --> 00:00:07,250\nSecond line\nAnother line\n"
    set cues to S.parse_srt(source)
    expect length(cues) to be 2
    expect cues[0].index to be 1
    expect cues[0].start to be 1000
    expect cues[0].start_ms to be 1000
    expect cues[0].end_ms to be 4000
    expect cues[0].duration_ms to be 3000
    expect cues[0].start_time to be "00:00:01,000"
    expect cues[0].end_time to be "00:00:04,000"
    expect cues[0].text to be "Hello world"
    expect cues[0].lines to be ["Hello world"]
    expect cues[0].settings to be ""
    expect cues[1].index to be 2
    expect cues[1].start_ms to be 5500
    expect cues[1].end_ms to be 7250
    expect cues[1].duration_ms to be 1750
    expect cues[1].text to be "Second line\nAnother line"
    expect cues[1].lines to be ["Second line", "Another line"]
end
test "parse_srt strips a BOM and accepts CRLF and dot fractions"
    import media_srt_parse to S
    set source to "﻿1\r\n00:00:01.5 --> 00:00:02.25\r\nHi\r\n"
    set cues to S.parse_srt(source)
    expect length(cues) to be 1
    expect cues[0].start_ms to be 1500
    expect cues[0].end_ms to be 2250
    expect cues[0].text to be "Hi"
    expect cues[0].start_time to be "00:00:01,500"
    expect cues[0].end_time to be "00:00:02,250"
end
test "parse_srt accepts cues without an explicit sequence number"
    import media_srt_parse to S
    set source to "00:00:01,000 --> 00:00:02,000\nNo index\n"
    set cues to S.parse_srt(source)
    expect length(cues) to be 1
    expect cues[0].index to be 1
    expect cues[0].text to be "No index"
end
test "parse_srt preserves trailing cue settings"
    import media_srt_parse to S
    set source to "7\n00:00:01,000 --> 00:00:02,000 X1:100 X2:200 Y1:1 Y2:2\nPositioned\n"
    set cues to S.parse_srt(source)
    expect cues[0].index to be 7
    expect cues[0].settings to be "X1:100 X2:200 Y1:1 Y2:2"
    expect cues[0].text to be "Positioned"
end
test "parse_srt handles empty text and blank separators"
    import media_srt_parse to S
    set source to "\n\n1\n00:00:01,000 --> 00:00:02,000\n\n\n2\n00:00:03,000 --> 00:00:04,000\nTwo\n\n"
    set cues to S.parse_srt(source)
    expect length(cues) to be 2
    expect cues[0].text to be ""
    expect cues[0].lines to be []
    expect cues[1].text to be "Two"
end
test "parse_srt returns an empty list for empty or blank input"
    import media_srt_parse to S
    expect S.parse_srt("") to be []
    expect S.parse_srt(" \n\t\n \n") to be []
end
test "parse_srt accepts hours beyond two digits"
    import media_srt_parse to S
    set cues to S.parse_srt("1\n100:00:00,000 --> 100:00:01,000\nLong\n")
    expect cues[0].start_ms to be 360000000
    expect cues[0].end_ms to be 360001000
    expect S.format_timestamp(cues[0].start_ms) to be "100:00:00,000"
end
test "parse_timestamp reads each supported precision"
    import media_srt_parse to S
    expect S.parse_timestamp("00:00:00,001") to be 1
    expect S.parse_timestamp("00:00:01,5") to be 1500
    expect S.parse_timestamp("00:00:01,05") to be 1050
    expect S.parse_timestamp("00:00:01,050") to be 1050
    expect S.parse_timestamp("01:02:03,004") to be 3723004
    expect S.parse_timestamp("1:2:3,4") to be 3723400
    expect S.parse_timestamp("00:00:01.250") to be 1250
    expect S.parse_timestamp(" 00:00:01,000 ") to be 1000
end
test "format_timestamp zero pads every field"
    import media_srt_parse to S
    expect S.format_timestamp(0) to be "00:00:00,000"
    expect S.format_timestamp(1) to be "00:00:00,001"
    expect S.format_timestamp(3723004) to be "01:02:03,004"
    expect S.format_timestamp(360000000) to be "100:00:00,000"
    expect S.format_timestamp(1500.6) to be "00:00:01,501"
end
test "format_srt round trips a parsed document"
    import media_srt_parse to S
    set source to "1\n00:00:01,000 --> 00:00:04,000\nHello\n\n2\n00:00:05,500 --> 00:00:07,250\nSecond\n"
    set cues to S.parse_srt(source)
    expect S.format_srt(cues) to be source
end
test "format_srt writes settings and supports CRLF line endings"
    import media_srt_parse to S
    set cues to [{start_ms: 0, end_ms: 1500, text: "Hi", settings: "X1:1"}]
    expect S.format_srt(cues) to be "1\n00:00:00,000 --> 00:00:01,500 X1:1\nHi\n"
    expect S.format_srt(cues, {line_ending: "\r\n"}) to be "1\r\n00:00:00,000 --> 00:00:01,500 X1:1\r\nHi\r\n"
end
test "format_srt renumbers cues and accepts lines instead of text"
    import media_srt_parse to S
    set cues to [{index: 42, start: 0, end_ms: 1000, lines: ["a", "b"]}, {index: 7, start: 2000, end_ms: 3000, text: "c"}]
    set output to S.format_srt(cues)
    expect output to be "1\n00:00:00,000 --> 00:00:01,000\na\nb\n\n2\n00:00:02,000 --> 00:00:03,000\nc\n"
end
test "format_srt returns an empty string for no cues"
    import media_srt_parse to S
    expect S.format_srt([]) to be ""
end
test "format_srt rejects blank cue-text lines that could inject cue separators"
    import media_srt_parse to S
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, text: "a\n\nb"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, text: "a\n\n00:00:05,000 --> 00:00:06,000\nPWN"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, lines: ["a", "", "b"]}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, text: "a\n   \nb"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "format_srt round trips ordinary multiline cue text as one cue"
    import media_srt_parse to S
    set source to "1\n00:00:01,000 --> 00:00:02,000\nfirst\nsecond\n"
    set output to S.format_srt(S.parse_srt(source))
    expect output to be source
    expect length(S.parse_srt(output)) to be 1
end
test "shift_timing moves cues forward by milliseconds"
    import media_srt_parse to S
    set cues to S.parse_srt("1\n00:00:01,000 --> 00:00:04,000\nA\n")
    set shifted to S.shift_timing(cues, 1500)
    expect shifted[0].start_ms to be 2500
    expect shifted[0].end_ms to be 5500
    expect shifted[0].start_time to be "00:00:02,500"
    expect shifted[0].text to be "A"
end
test "shift_timing clamps negative times at zero"
    import media_srt_parse to S
    set cues to S.parse_srt("1\n00:00:01,000 --> 00:00:04,000\nA\n")
    set shifted to S.shift_timing(cues, -2000)
    expect shifted[0].start_ms to be 0
    expect shifted[0].end_ms to be 2000
    expect shifted[0].start_time to be "00:00:00,000"
end
test "shift_timing accepts a timestamp or offset record"
    import media_srt_parse to S
    set cues to S.parse_srt("1\n00:00:01,000 --> 00:00:02,000\nA\n")
    set from_text to S.shift_timing(cues, "00:00:02,000")
    expect from_text[0].start_ms to be 3000
    expect from_text[0].end_ms to be 4000
    set from_seconds to S.shift_timing(cues, {seconds: 2})
    expect from_seconds[0].start_ms to be 3000
    expect from_seconds[0].end_ms to be 4000
    set from_millis to S.shift_timing(cues, {milliseconds: 250})
    expect from_millis[0].start_ms to be 1250
    expect from_millis[0].end_ms to be 2250
    set from_fraction to S.shift_timing(cues, {seconds: 1.5})
    expect from_fraction[0].start_ms to be 2500
    expect from_fraction[0].end_ms to be 3500
end
test "merge_cues joins overlapping cues by default"
    import media_srt_parse to S
    set cues to [{start_ms: 0, end_ms: 2000, text: "A"}, {start_ms: 1000, end_ms: 3000, text: "B"}]
    set merged to S.merge_cues(cues)
    expect length(merged) to be 1
    expect merged[0].index to be 1
    expect merged[0].start_ms to be 0
    expect merged[0].end_ms to be 3000
    expect merged[0].text to be "A\nB"
end
test "merge_cues uses a gap threshold and sorts by start"
    import media_srt_parse to S
    set source to "1\n00:00:01,000 --> 00:00:02,000\nA\n\n2\n00:00:02,500 --> 00:00:03,000\nB\n\n3\n00:00:10,000 --> 00:00:11,000\nC\n"
    set cues to S.parse_srt(source)
    set tight to S.merge_cues(cues)
    expect length(tight) to be 3
    set loose to S.merge_cues(cues, 1000)
    expect length(loose) to be 2
    expect loose[0].start_ms to be 1000
    expect loose[0].end_ms to be 3000
    expect loose[0].text to be "A\nB"
    expect loose[1].text to be "C"
    set reversed to S.merge_cues([cues[2], cues[0], cues[1]], 1000)
    expect length(reversed) to be 2
    expect reversed[0].start_ms to be 1000
    expect reversed[1].start_ms to be 10000
end
test "merge_cues does not duplicate identical adjacent text"
    import media_srt_parse to S
    set cues to [{start_ms: 0, end_ms: 1000, text: "A"}, {start_ms: 1000, end_ms: 2000, text: "A"}]
    set merged to S.merge_cues(cues)
    expect length(merged) to be 1
    expect merged[0].text to be "A"
    expect merged[0].end_ms to be 2000
end
test "merge_cues flattens nested tracks"
    import media_srt_parse to S
    set first to S.parse_srt("1\n00:00:01,000 --> 00:00:02,000\nOne\n")
    set second to S.parse_srt("1\n00:00:03,000 --> 00:00:04,000\nTwo\n")
    set merged to S.merge_cues([first, second])
    expect length(merged) to be 2
    expect merged[0].text to be "One"
    expect merged[1].text to be "Two"
end
test "merge_cues handles large overlapping and disjoint inputs"
    import media_srt_parse to S
    set overlapping to []
    set index to 0
    while index < 2000
        append("overlapping", {start_ms: index, end_ms: index + 1000, text: "line" + to_text(index)})
        set index to index + 1
    end
    set merged to S.merge_cues(overlapping)
    expect length(merged) to be 1
    expect merged[0].start_ms to be 0
    expect merged[0].end_ms to be 2999
    set disjoint to []
    set index to 0
    while index < 2000
        append("disjoint", {start_ms: index * 2000, end_ms: index * 2000 + 1000, text: "line" + to_text(index)})
        set index to index + 1
    end
    set merged_disjoint to S.merge_cues(disjoint)
    expect length(merged_disjoint) to be 2000
    expect merged_disjoint[0].start_ms to be 0
    expect merged_disjoint[1999].start_ms to be 3998000
end
test "parse_srt handles a large document without structural drift"
    import media_srt_parse to S
    set lines to []
    set index to 0
    while index < 1000
        append("lines", to_text(index + 1))
        append("lines", "00:00:00,000 --> 00:00:01,000")
        append("lines", "Line " + to_text(index))
        append("lines", "")
        set index to index + 1
    end
    set source to text.join(lines, "\n")
    set cues to S.parse_srt(source)
    expect length(cues) to be 1000
    expect cues[0].start_ms to be 0
    expect cues[999].text to be "Line 999"
end
test "parse_srt rejects malformed input"
    import media_srt_parse to S
    set rejected to no
    try
        S.parse_srt(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_srt("1\nnot a timing line\nHello\n")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_srt("1\n00:00:02,000 --> 00:00:01,000\nBackwards\n")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_srt("1\n00:00:01,000 --> 00:00:02,000\nText\n\n2\norphan block\n")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse_timestamp rejects malformed timestamps"
    import media_srt_parse to S
    set rejected to no
    try
        S.parse_timestamp(123)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("1:2")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("00:60:00,000")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("00:00:60,000")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("00:00:01")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("00:00:01,0000")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("aa:bb:cc,ddd")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "format_timestamp rejects invalid values"
    import media_srt_parse to S
    set rejected to no
    try
        S.format_timestamp(-1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_timestamp("00:00:01,000")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "timestamps are capped at the safe integer range"
    import media_srt_parse to S
    set maximum to 9007199254740991
    set maximum_text to "2501999792:59:00,991"
    expect S.format_timestamp(maximum) to be maximum_text
    expect S.parse_timestamp(maximum_text) to be maximum
    set rejected to no
    try
        S.parse_timestamp("9007199254740993:00:00,000")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.parse_timestamp("2501999793:00:00,000")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_timestamp(maximum + 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_timestamp(9007199254740992)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "format_srt rejects malformed cues and options"
    import media_srt_parse to S
    set rejected to no
    try
        S.format_srt("not cues")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{end_ms: 1000, text: "missing start"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 1000, text: "missing end"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 2000, end_ms: 1000, text: "backwards"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, text: 7}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, text: "ok", settings: 7}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([], {line_ending: ""})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([], {line_ending: 5})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "format_srt rejects non-record options and unsupported line endings"
    import media_srt_parse to S
    set rejected to no
    try
        S.format_srt([], "garbage")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([], 5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([], ["\n"])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([], {line_ending: "x"})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([], {line_ending: "\n\n"})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([], {line_ending: "\r"})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    expect S.format_srt([], {line_ending: "\n"}) to be ""
    expect S.format_srt([], {line_ending: "\r\n"}) to be ""
end
test "shift_timing rejects malformed input"
    import media_srt_parse to S
    set rejected to no
    try
        S.shift_timing("not cues", 1000)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.shift_timing([], "not a timestamp")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.shift_timing([], {days: 1})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.shift_timing([{start_ms: 0}], 1000)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "merge_cues rejects malformed input"
    import media_srt_parse to S
    set rejected to no
    try
        S.merge_cues("not cues")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.merge_cues([], -1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.merge_cues([], "not a gap")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.merge_cues([[{start_ms: 0, end_ms: 1000, text: "ok"}], "not a track"])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.merge_cues([{start_ms: 2000, end_ms: 1000, text: "backwards"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "format_srt rejects line breaks in cue settings to prevent injection"
    import media_srt_parse to S
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, text: "A", settings: "X1:1\n2\n00:00:05,000 --> 00:00:06,000\nPWN"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.format_srt([{start_ms: 0, end_ms: 1000, text: "A", settings: "X1:1\r\nX2:2"}])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    expect S.format_srt([{start_ms: 0, end_ms: 1000, text: "A", settings: "  "}]) to be "1\n00:00:00,000 --> 00:00:01,000\nA\n"
end
test "parse_srt handles CR-only line endings, tabs around the arrow, and blank padding"
    import media_srt_parse to S
    set source to "\n\n3\r00:00:01,000\t-->\t00:00:02,500\tX1:10\rCR segment\r\r"
    set cues to S.parse_srt(source)
    expect length(cues) to be 1
    expect cues[0].index to be 3
    expect cues[0].start_ms to be 1000
    expect cues[0].end_ms to be 2500
    expect cues[0].settings to be "X1:10"
    expect cues[0].lines to be ["CR segment"]
end
test "shift_timing by zero and merge of touching cues are stable"
    import media_srt_parse to S
    set source to "1\n00:00:01,000 --> 00:00:02,000\nA\n\n2\n00:00:02,000 --> 00:00:03,000\nB\n"
    set cues to S.parse_srt(source)
    set same to S.shift_timing(cues, 0)
    expect S.format_srt(same) to be source
    set merged to S.merge_cues(cues)
    expect length(merged) to be 1
    expect merged[0].start_ms to be 1000
    expect merged[0].end_ms to be 3000
    expect merged[0].text to be "A\nB"
end
