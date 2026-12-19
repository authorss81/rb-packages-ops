// Slice 2 hardening tests for the cli_shell_words package.
//
// These tests extend the original suite without changing it. They cover the
// complete escape matrix, whitespace and line-continuation edges, empty and
// adjacent quoted fields, literal metacharacters, malformed input rejection,
// type validation, and quote/unquote/join round trips.

test "split_command handles whitespace and line continuations at the edges"
    import cli_shell_words as W
    expect W.split_command(" \t\n\r ") to be []
    expect W.split_command("\r") to be []
    expect W.split_command("a\rb") to be ["a", "b"]
    expect W.split_command("a\r\nb") to be ["a", "b"]
    expect W.split_command("\\\n") to be []
    expect W.split_command("\\\n\\\n") to be []
    expect W.split_command(" \\\n \n") to be []
    expect W.split_command("\\\n a") to be ["a"]
    expect W.split_command("a\\\nb\\\nc") to be ["abc"]
    expect W.split_command("a\\\n b") to be ["a", "b"]
    expect W.split_command("a \\\n b") to be ["a", "b"]
    expect W.split_command("a\\\r b") to be ["a\r", "b"]
end

test "split_command unescapes every metacharacter outside quotes"
    import cli_shell_words as W
    expect W.split_command("\\|\\&\\;\\<\\>") to be ["|&;<>"]
    expect W.split_command("\\(\\)\\[\\]\\{\\}") to be ["()[]{}"]
    expect W.split_command("\\$\\`\\\"\\'") to be ["$`\"'"]
    expect W.split_command("\\#\\*\\?\\~") to be ["#*?~"]
    expect W.split_command("\\\\") to be ["\\"]
    expect W.split_command("a\\\\b") to be ["a\\b"]
    expect W.split_command("a\\ b\\\tc\\\nd\\\re") to be ["a b\tcd\re"]
    expect W.split_command("a\\ b\\ c") to be ["a b c"]
end

test "split_command preserves single-quoted content literally"
    import cli_shell_words as W
    expect W.split_command("'\\$HOME/*.rb'") to be ["\\$HOME/*.rb"]
    expect W.split_command("'a\"b\\c`d$e'") to be ["a\"b\\c`d$e"]
    expect W.split_command("'line\nbreak\rhere\tend'") to be ["line\nbreak\rhere\tend"]
    expect W.split_command("'#not*comment?'") to be ["#not*comment?"]
    expect W.split_command("'a&&b||c;d'") to be ["a&&b||c;d"]
    expect W.split_command("'~user/$USER/$(id)'") to be ["~user/$USER/$(id)"]
end

test "split_command applies double-quote escapes and keeps other backslashes"
    import cli_shell_words as W
    expect W.split_command("\"a'b#c*d e\"") to be ["a'b#c*d e"]
    expect W.split_command("\"line\nbreak\rhere\tend\"") to be ["line\nbreak\rhere\tend"]
    expect W.split_command("\"\\$\"") to be ["$"]
    expect W.split_command("\"\\`\"") to be ["`"]
    expect W.split_command("\"\\\"\"") to be ["\""]
    expect W.split_command("\"\\\\\"") to be ["\\"]
    expect W.split_command("\"\\q\\z\"") to be ["\\q\\z"]
    expect W.split_command("\"a\\ b\"") to be ["a\\ b"]
    expect W.split_command("\"a\\\rb\"") to be ["a\\\rb"]
    expect W.split_command("\"\\\n\"") to be [""]
    expect W.split_command("\"a\\\nb\"") to be ["ab"]
end

test "split_command concatenates adjacent and empty quoted fields"
    import cli_shell_words as W
    expect W.split_command("a''b\"\"c") to be ["abc"]
    expect W.split_command("''\"\"''") to be [""]
    expect W.split_command("\"\"''a''\"\"") to be ["a"]
    expect W.split_command("'a'\"b\"'c'") to be ["abc"]
    expect W.split_command("pre 'mid' post") to be ["pre", "mid", "post"]
    expect W.split_command("'' ''") to be ["", ""]
    expect W.split_command("\"\" \"\"") to be ["", ""]
    expect W.split_command("'a''b'\"c\"\"d\"") to be ["abcd"]
end

test "split_command never expands variables, globs, or treats hash as a comment"
    import cli_shell_words as W
    expect W.split_command("echo $HOME $USER $(id) `id`") to be ["echo", "$HOME", "$USER", "$(id)", "`id`"]
    expect W.split_command("ls *.rb dir/?") to be ["ls", "*.rb", "dir/?"]
    expect W.split_command("a && b || c ; d") to be ["a", "&&", "b", "||", "c", ";", "d"]
    expect W.split_command("# comment") to be ["#", "comment"]
    expect W.split_command("a#b") to be ["a#b"]
    expect W.split_command("'# not' #") to be ["# not", "#"]
end

test "split_command rejects malformed and non-text commands"
    import cli_shell_words as W
    to csw_reject_split(value)
        try
            W.split_command(value)
        catch problem
            give back yes
        end
        give back no
    end
    expect csw_reject_split("'") to be yes
    expect csw_reject_split("\"") to be yes
    expect csw_reject_split("'abc") to be yes
    expect csw_reject_split("\"abc") to be yes
    expect csw_reject_split("a'bc") to be yes
    expect csw_reject_split("a\"bc") to be yes
    expect csw_reject_split("'abc\\") to be yes
    expect csw_reject_split("\"abc\\") to be yes
    expect csw_reject_split("\\") to be yes
    expect csw_reject_split("a\\") to be yes
    expect csw_reject_split(" \\") to be yes
    expect csw_reject_split(nothing) to be yes
    expect csw_reject_split(yes) to be yes
    expect csw_reject_split(no) to be yes
    expect csw_reject_split(0) to be yes
    expect csw_reject_split(1.5) to be yes
    expect csw_reject_split([]) to be yes
    expect csw_reject_split({}) to be yes
    expect csw_reject_split("a\\'") to be no
    expect csw_reject_split("''") to be no
end

test "quote_arg wraps every unsafe character and leaves safe characters alone"
    import cli_shell_words as W
    set safe_characters to "abcXYZ019_@%+=:,./-"
    expect W.quote_arg(safe_characters) to be safe_characters
    set unsafe_characters to [" ", "!", "\"", "#", "$", "&", "(", ")", "*", ";", "<", ">", "?", "[", "\\", "]", "^", "`", "{", "|", "}", "~", "\t", "\n", "\r", "\u00e9", "\u65e5"]
    for each character in unsafe_characters
        expect W.quote_arg(character) to be "'" + character + "'"
        expect W.unquote_arg(W.quote_arg(character)) to be character
    end
    expect W.quote_arg("'") to be "''\\'''"
end

test "quote_arg produces exact expected output for embedded quotes"
    import cli_shell_words as W
    expect W.quote_arg("") to be "''"
    expect W.quote_arg("hello world") to be "'hello world'"
    expect W.quote_arg("a'b") to be "'a'\\''b'"
    expect W.quote_arg("'start") to be "''\\''start'"
    expect W.quote_arg("end'") to be "'end'\\'''"
    expect W.quote_arg("a\nb'c") to be "'a\nb'\\''c'"
    expect W.quote_arg("''") to be "''\\'''\\'''"
end

test "unquote_arg applies the reverse escape rules and keeps plain whitespace"
    import cli_shell_words as W
    expect W.unquote_arg("a b\tc") to be "a b\tc"
    expect W.unquote_arg("\\|\\&") to be "|&"
    expect W.unquote_arg("'a\\b\"c'") to be "a\\b\"c"
    expect W.unquote_arg("\"a\\qb\"") to be "a\\qb"
    expect W.unquote_arg("\"a\\$b\\`c\"") to be "a$b`c"
    expect W.unquote_arg("\\\n") to be ""
    expect W.unquote_arg("\"\\\n\"") to be ""
    expect W.unquote_arg("a\\\rb") to be "a\rb"
    expect W.unquote_arg("''''") to be ""
    expect W.unquote_arg("\"\"\"\"") to be ""
    expect W.unquote_arg("a'#'b") to be "a#b"
    expect W.unquote_arg("a\\ b") to be "a b"
end

test "quote_arg, unquote_arg and join_command reject malformed input"
    import cli_shell_words as W
    to csw_reject_quote(value)
        try
            W.quote_arg(value)
        catch problem
            give back yes
        end
        give back no
    end
    to csw_reject_unquote(value)
        try
            W.unquote_arg(value)
        catch problem
            give back yes
        end
        give back no
    end
    to csw_reject_join(value)
        try
            W.join_command(value)
        catch problem
            give back yes
        end
        give back no
    end
    expect csw_reject_quote(nothing) to be yes
    expect csw_reject_quote(yes) to be yes
    expect csw_reject_quote(0) to be yes
    expect csw_reject_quote([]) to be yes
    expect csw_reject_quote({}) to be yes
    expect csw_reject_unquote("'") to be yes
    expect csw_reject_unquote("\"") to be yes
    expect csw_reject_unquote("a'") to be yes
    expect csw_reject_unquote("a\"") to be yes
    expect csw_reject_unquote("\\") to be yes
    expect csw_reject_unquote("a\\") to be yes
    expect csw_reject_unquote(nothing) to be yes
    expect csw_reject_unquote(42) to be yes
    expect csw_reject_unquote([]) to be yes
    expect csw_reject_unquote({}) to be yes
    expect csw_reject_join("not a list") to be yes
    expect csw_reject_join(nothing) to be yes
    expect csw_reject_join(42) to be yes
    expect csw_reject_join({}) to be yes
    expect csw_reject_join(["ok", 42]) to be yes
    expect csw_reject_join(["ok", nothing]) to be yes
    expect csw_reject_join(["ok", ["nested"]]) to be yes
    expect csw_reject_join([yes]) to be yes
    expect csw_reject_join([{}]) to be yes
end

test "quote_arg and unquote_arg round trip hostile arguments"
    import cli_shell_words as W
    set samples to ["", " ", "  ", "\t", "\n", "\r", "\r\n", "'", "\"", "\\", "\\'", "a b", "a\tb", "a\nb", "a\rb", "it's", "say \"hi\"", "$HOME", "$USER", "$(id)", "`id`", "*.rb", "a;b|c", "a&&b", "~user", "#hash", "日本語", "\u00e9", "line\\nnotnewline", "back\\\\slash"]
    for each sample in samples
        expect W.unquote_arg(W.quote_arg(sample)) to be sample
    end
end

test "join_command and split_command round trip hostile word lists"
    import cli_shell_words as W
    set words to ["echo", "", " ", "a b", "it's", "\"quoted\"", "back\\slash", "line\nbreak", "tab\there", "$HOME", "*.rb", "a;b|c", "日本語", "\r"]
    expect W.split_command(W.join_command(words)) to be words
    expect W.join_command(["a", "b c", "", "d'e", "line\nbreak"]) to be "a 'b c' '' 'd'\\''e' 'line\nbreak'"
end

test "public functions reject NUL bytes instead of certifying them as safe"
    import cli_shell_words as W
    set nul to "\u0000"
    to csw_reject_nul(kind, value)
        try
            if kind is "split" then
                W.split_command(value)
            else if kind is "quote" then
                W.quote_arg(value)
            else if kind is "unquote" then
                W.unquote_arg(value)
            else
                W.join_command(value)
            end
        catch problem
            give back yes
        end
        give back no
    end
    expect csw_reject_nul("split", "a" + nul + "b") to be yes
    expect csw_reject_nul("split", "'" + nul + "'") to be yes
    expect csw_reject_nul("quote", "a" + nul + "b") to be yes
    expect csw_reject_nul("unquote", "'a" + nul + "b'") to be yes
    expect csw_reject_nul("join", ["ok", "a" + nul + "b"]) to be yes
    expect csw_reject_nul("split", "safe") to be no
    expect csw_reject_nul("join", ["safe", "words"]) to be no
end

test "commands and arguments beyond the maximum length are rejected"
    import cli_shell_words as W
    set over_cap to "x"
    while length(bytes.from_text(over_cap)) <= 1048576
        set over_cap to over_cap + over_cap
    end
    set split_caught to no
    try
        W.split_command(over_cap)
    catch problem
        set split_caught to yes
    end
    expect split_caught to be yes

    set quote_caught to no
    try
        W.quote_arg(over_cap)
    catch problem
        set quote_caught to yes
    end
    expect quote_caught to be yes

    set unquote_caught to no
    try
        W.unquote_arg(over_cap)
    catch problem
        set unquote_caught to yes
    end
    expect unquote_caught to be yes
end

test "version and character sets remain available"
    import cli_shell_words as W
    expect W.version() to be "0.1.0"
    set sets to W.character_sets()
    expect sets.whitespace to be " \t\n\r"
    expect sets.safe to be "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-"
end
