// Slice 2 stress tests for the cli_shell_words package.
//
// These tests exercise large word counts, long multi-kilobyte tokens, repeated
// quoting/unquoting, and repeated malformed inputs. They are intentionally
// bounded so they run quickly under the Redblue step budget.

test "stress split and join two thousand mixed words"
    import cli_shell_words as W
    set words to []
    set command_parts to []
    set i to 0
    while i < 2000
        if i % 3 is 0 then
            set word to "plain" + to_text(i)
        else
            if i % 3 is 1 then
                set word to "value " + to_text(i)
            else
                set word to "quote'and\"mark " + to_text(i)
            end
        end
        set words to push(words, word)
        set command_parts to push(command_parts, W.quote_arg(word))
        set i to i + 1
    end
    set command to text.join(command_parts, " ")
    set parsed to W.split_command(command)
    expect length(parsed) to be 2000
    expect parsed[0] to be words[0]
    expect parsed[1] to be words[1]
    expect parsed[2] to be words[2]
    expect parsed[1000] to be words[1000]
    expect parsed[1999] to be words[1999]
    expect parsed to be words
    expect W.split_command(W.join_command(words)) to be words
end

test "stress a long unquoted token"
    import cli_shell_words as W
    set token to "x"
    set i to 0
    while i < 17
        set token to token + token
        set i to i + 1
    end
    expect length(token) to be 131072
    set parsed to W.split_command(token)
    expect length(parsed) to be 1
    expect length(parsed[0]) to be 131072
    expect parsed[0] to be token
    expect W.unquote_arg(W.quote_arg(token)) to be token
end

test "stress a long multi-byte token"
    import cli_shell_words as W
    set token to "日"
    while length(bytes.from_text(token)) < 65536
        set token to token + token
    end
    set parsed to W.split_command(token)
    expect length(parsed) to be 1
    expect parsed[0] to be token
    expect W.unquote_arg(W.quote_arg(token)) to be token
end

test "stress a long single-quoted token with literal metacharacters"
    import cli_shell_words as W
    set body to "ab c\t*$?\\\r\n~#;|"
    set i to 0
    while i < 11
        set body to body + body
        set i to i + 1
    end
    set command to "'" + body + "'"
    set parsed to W.split_command(command)
    expect length(parsed) to be 1
    expect parsed[0] to be body
    expect W.unquote_arg(command) to be body
    expect length(W.quote_arg(body)) to be length(body) + 2
end

test "stress a long double-quoted token with literal metacharacters"
    import cli_shell_words as W
    set body to "ab c\t$*?~#;|`'\r\n"
    set i to 0
    while i < 11
        set body to body + body
        set i to i + 1
    end
    set command to "\"" + body + "\""
    set parsed to W.split_command(command)
    expect length(parsed) to be 1
    expect parsed[0] to be body
    expect W.unquote_arg(command) to be body
end

test "stress repeated quote and unquote on varied hostile samples"
    import cli_shell_words as W
    set pieces to ["", " ", "'", "\"", "\\", "a", "b", "\t", "\n", "\r", "$", "`", "*", "#", ";", "|", "日本語"]
    set count to length(pieces)
    set i to 0
    while i < 800
        set a to pieces[i % count]
        set b to pieces[(i * 7 + 3) % count]
        set c to pieces[(i * 13 + 5) % count]
        set d to pieces[(i * 17 + 11) % count]
        set sample to a + b + c + d
        set quoted to W.quote_arg(sample)
        expect W.unquote_arg(quoted) to be sample
        set parsed to W.split_command(quoted)
        expect length(parsed) to be 1
        expect parsed[0] to be sample
        set i to i + 1
    end
end

test "stress join and split one thousand tricky words"
    import cli_shell_words as W
    set words to []
    set i to 0
    while i < 1000
        set words to push(words, "w" + to_text(i) + " 'x\" y\tz\nq\\r$s`t")
        set i to i + 1
    end
    expect W.split_command(W.join_command(words)) to be words
end

test "stress repeated malformed commands fail cleanly"
    import cli_shell_words as W
    set i to 0
    set caught to 0
    while i < 300
        try
            W.split_command("'unterminated" + to_text(i))
        catch problem
            set caught to caught + 1
        end
        try
            W.split_command("\"unterminated" + to_text(i))
        catch problem
            set caught to caught + 1
        end
        try
            W.split_command("trailing" + to_text(i) + "\\")
        catch problem
            set caught to caught + 1
        end
        try
            W.split_command("\"open" + to_text(i) + "\\")
        catch problem
            set caught to caught + 1
        end
        set i to i + 1
    end
    expect caught to be 1200
end
