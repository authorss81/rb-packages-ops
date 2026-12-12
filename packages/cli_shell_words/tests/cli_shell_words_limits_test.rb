// Boundary and limit tests for the cli_shell_words package.
//
// These tests target the documented 1,048,576-byte and 100,000-word limits.
// They keep the large cases bounded, but exercise the exact boundaries that the
// original stress suite skipped so regressions in the caps or the runtime step
// budget are caught.

test "input byte cap is usable at exactly 1048576 and rejects one more byte"
    import cli_shell_words as W
    to make_char(character, count)
        set piece to character
        while length(piece) < count
            set piece to piece + piece
        end
        give back text.slice(piece, 0, count)
    end
    set largest to make_char("x", 1048576)
    set words to W.split_command(largest)
    expect length(words) to be 1
    expect length(words[0]) to be 1048576
    expect W.quote_arg(largest) to be largest
    expect W.unquote_arg(largest) to be largest

    set oversized to largest + "x"
    set split_caught to no
    try
        W.split_command(oversized)
    catch problem
        set split_caught to yes
    end
    expect split_caught to be yes

    set quote_caught to no
    try
        W.quote_arg(oversized)
    catch problem
        set quote_caught to yes
    end
    expect quote_caught to be yes

    set unquote_caught to no
    try
        W.unquote_arg(oversized)
    catch problem
        set unquote_caught to yes
    end
    expect unquote_caught to be yes
end

test "quote_arg caps quote expansion at the documented output limit"
    import cli_shell_words as W
    to make_char(character, count)
        set piece to character
        while length(piece) < count
            set piece to piece + piece
        end
        give back text.slice(piece, 0, count)
    end
    set quote_heavy to make_char("'", 262143)
    set quoted to W.quote_arg(quote_heavy)
    expect length(bytes.from_text(quoted)) to be 1048574
    expect W.unquote_arg(quoted) to be quote_heavy
    set parsed to W.split_command(quoted)
    expect length(parsed) to be 1
    expect parsed[0] to be quote_heavy

    set exact_body to quote_heavy + "  "
    set exact_quoted to W.quote_arg(exact_body)
    expect length(bytes.from_text(exact_quoted)) to be 1048576
    expect W.unquote_arg(exact_quoted) to be exact_body

    set over_quote to quote_heavy + "'"
    set quote_caught to no
    try
        W.quote_arg(over_quote)
    catch problem
        set quote_caught to yes
    end
    expect quote_caught to be yes
end

test "join_command accepts exactly 1048576 output bytes and rejects one more"
    import cli_shell_words as W
    to make_char(character, count)
        set piece to character
        while length(piece) < count
            set piece to piece + piece
        end
        give back text.slice(piece, 0, count)
    end
    set first to make_char("x", 1000000)
    set second to make_char("y", 48575)
    set joined to W.join_command([first, second])
    expect length(bytes.from_text(joined)) to be 1048576
    expect W.split_command(joined) to be [first, second]

    set over_second to second + "y"
    set join_caught to no
    try
        W.join_command([first, over_second])
    catch problem
        set join_caught to yes
    end
    expect join_caught to be yes
end

test "stress one hundred thousand words stays linear and caps the word count"
    import cli_shell_words as W
    set words to []
    set i to 0
    while i < 100000
        append("words", "word" + to_text(i))
        set i to i + 1
    end
    set started to time.now()
    set command to W.join_command(words)
    set parsed to W.split_command(command)
    set finished to time.now()
    expect length(parsed) to be 100000
    expect parsed[0] to be words[0]
    expect parsed[99999] to be words[99999]
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect elapsed < 60 to be yes

    set too_many to words
    append("too_many", "extra")
    set join_caught to no
    try
        W.join_command(too_many)
    catch problem
        set join_caught to yes
    end
    expect join_caught to be yes

    set over_tokens to "x "
    while length(over_tokens) < 200000
        set over_tokens to over_tokens + over_tokens
    end
    set over_command to text.slice(over_tokens, 0, 200000) + "x"
    set split_caught to no
    try
        W.split_command(over_command)
    catch problem
        set split_caught to yes
    end
    expect split_caught to be yes
end

test "input just over the runtime iteration limit scans in chunks"
    import cli_shell_words as W
    to make_char(character, count)
        set piece to character
        while length(piece) < count
            set piece to piece + piece
        end
        give back text.slice(piece, 0, count)
    end
    set long_input to make_char("x", 1000001)
    set words to W.split_command(long_input)
    expect length(words) to be 1
    expect length(words[0]) to be 1000001
    expect words[0] to be long_input
end

test "chunked scans handle escapes and malformed endings across boundaries"
    import cli_shell_words as W
    to make_char(character, count)
        set piece to character
        while length(piece) < count
            set piece to piece + piece
        end
        give back text.slice(piece, 0, count)
    end
    set escaped to make_char("\\x", 600000)
    set parsed to W.split_command(escaped)
    expect length(parsed) to be 1
    expect length(parsed[0]) to be 300000

    set dangling to make_char("x", 599999) + "\\"
    set dangling_caught to no
    try
        W.split_command(dangling)
    catch problem
        set dangling_caught to yes
    end
    expect dangling_caught to be yes
end

test "split_command caps the word count at exactly one hundred thousand"
    import cli_shell_words as W
    to make_char(character, count)
        set piece to character
        while length(piece) < count
            set piece to piece + piece
        end
        give back text.slice(piece, 0, count)
    end
    set exact_command to make_char("x ", 200000)
    set exact_words to W.split_command(exact_command)
    expect length(exact_words) to be 100000

    set over_command to make_char("x ", 200002)
    set over_caught to no
    try
        W.split_command(over_command)
    catch problem
        set over_caught to yes
    end
    expect over_caught to be yes
end

test "the input cap is measured in UTF-8 bytes, not characters"
    import cli_shell_words as W
    to make_char(character, count)
        set piece to character
        while length(piece) < count
            set piece to piece + piece
        end
        give back text.slice(piece, 0, count)
    end
    set wide_over to make_char("日", 349526)
    expect length(wide_over) to be 349526
    expect length(bytes.from_text(wide_over)) to be 1048578
    set wide_caught to no
    try
        W.split_command(wide_over)
    catch problem
        set wide_caught to yes
    end
    expect wide_caught to be yes
end
