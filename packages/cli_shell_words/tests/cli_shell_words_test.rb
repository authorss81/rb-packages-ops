// Tests for the cli_shell_words package.

test "split_command separates words on runs of whitespace"
    import cli_shell_words as W
    expect W.split_command("echo hello world") to be ["echo", "hello", "world"]
    expect W.split_command("  echo   hello\tworld\n") to be ["echo", "hello", "world"]
    expect W.split_command("one\r\ntwo  three") to be ["one", "two", "three"]
    expect W.split_command("") to be []
    expect W.split_command("   \t\n  ") to be []
end

test "split_command honours single and double quotes"
    import cli_shell_words as W
    expect W.split_command("echo 'hello world'") to be ["echo", "hello world"]
    expect W.split_command("echo \"hello world\"") to be ["echo", "hello world"]
    expect W.split_command("echo 'a  b' \"c\td\"") to be ["echo", "a  b", "c\td"]
    expect W.split_command("a'b'c") to be ["abc"]
    expect W.split_command("pre\"mid\"post") to be ["premidpost"]
    expect W.split_command("'' \"\"") to be ["", ""]
    expect W.split_command("\"a'b\" 'a\"b'") to be ["a'b", "a\"b"]
end

test "split_command keeps quoted metacharacters literal"
    import cli_shell_words as W
    expect W.split_command("'*.rb' \"$HOME\" 'a;b|c'") to be ["*.rb", "$HOME", "a;b|c"]
    expect W.split_command("'back\\slash'") to be ["back\\slash"]
    expect W.split_command("$HOME/*.rb") to be ["$HOME/*.rb"]
    expect W.split_command("a#b") to be ["a#b"]
    expect W.split_command("# not a comment") to be ["#", "not", "a", "comment"]
end

test "split_command applies backslash escapes outside quotes"
    import cli_shell_words as W
    expect W.split_command("echo a\\ b") to be ["echo", "a b"]
    expect W.split_command("echo \\\"quoted\\\"") to be ["echo", "\"quoted\""]
    expect W.split_command("a\\'b") to be ["a'b"]
    expect W.split_command("a\\#b") to be ["a#b"]
    expect W.split_command("\\$HOME") to be ["$HOME"]
end

test "split_command applies the POSIX escape rules inside double quotes"
    import cli_shell_words as W
    expect W.split_command("echo \"a\\\"b\"") to be ["echo", "a\"b"]
    expect W.split_command("echo \"a\\\\b\"") to be ["echo", "a\\b"]
    expect W.split_command("echo \"a\\$b\"") to be ["echo", "a$b"]
    expect W.split_command("echo \"a\\`b\"") to be ["echo", "a`b"]
    expect W.split_command("echo \"a\\qb\"") to be ["echo", "a\\qb"]
end

test "split_command removes escaped line continuations"
    import cli_shell_words as W
    expect W.split_command("echo foo\\\nbar") to be ["echo", "foobar"]
    expect W.split_command("echo a\\\n b") to be ["echo", "a", "b"]
    expect W.split_command("echo \"a\\\nb\"") to be ["echo", "ab"]
end

test "quote_arg leaves safe arguments untouched"
    import cli_shell_words as W
    expect W.quote_arg("hello") to be "hello"
    expect W.quote_arg("file.txt") to be "file.txt"
    expect W.quote_arg("/usr/local/bin") to be "/usr/local/bin"
    expect W.quote_arg("a_b-c:d,e%f+g=h@i") to be "a_b-c:d,e%f+g=h@i"
    expect W.quote_arg("v1.2.3") to be "v1.2.3"
end

test "quote_arg wraps empty and special arguments in single quotes"
    import cli_shell_words as W
    expect W.quote_arg("") to be "''"
    expect W.quote_arg("hello world") to be "'hello world'"
    expect W.quote_arg("$HOME") to be "'$HOME'"
    expect W.quote_arg("*.rb") to be "'*.rb'"
    expect W.quote_arg("a;b|c") to be "'a;b|c'"
    expect W.quote_arg("line\nbreak") to be "'line\nbreak'"
    expect W.quote_arg("it's") to be "'it'\\''s'"
    expect W.quote_arg("''") to be "''\\'''\\'''"
end

test "join_command renders words as a safely quoted command line"
    import cli_shell_words as W
    expect W.join_command([]) to be ""
    expect W.join_command(["echo", "hello"]) to be "echo hello"
    expect W.join_command(["echo", "hello world"]) to be "echo 'hello world'"
    expect W.join_command(["cmd", "", "a b"]) to be "cmd '' 'a b'"
    expect W.join_command(["a", "b'c"]) to be "a 'b'\\''c'"
end

test "unquote_arg removes shell quoting from a single argument"
    import cli_shell_words as W
    expect W.unquote_arg("") to be ""
    expect W.unquote_arg("hello") to be "hello"
    expect W.unquote_arg("'hello world'") to be "hello world"
    expect W.unquote_arg("\"hello world\"") to be "hello world"
    expect W.unquote_arg("'it'\\''s'") to be "it's"
    expect W.unquote_arg("a'b'c") to be "abc"
    expect W.unquote_arg("a\\ b") to be "a b"
    expect W.unquote_arg("\"a\\\"b\"") to be "a\"b"
    expect W.unquote_arg("a b") to be "a b"
end

test "quote_arg and unquote_arg round trip real-world arguments"
    import cli_shell_words as W
    set samples to ["", "simple", "with space", "it's", "double\"quote", "back\\slash", "tab\there", "$var", "*glob*", "a;b|c", "日本語", "line\nbreak"]
    for each sample in samples
        expect W.unquote_arg(W.quote_arg(sample)) to be sample
    end
end

test "join_command and split_command round trip word lists"
    import cli_shell_words as W
    set words to ["echo", "hello world", "it's", "", "a\tb", "$HOME", "*.rb", "a;b|c"]
    expect W.split_command(W.join_command(words)) to be words
    set quoted_words to ["sh", "-c", "printf '%s\\n' \"$1\"", "arg with spaces"]
    expect W.split_command(W.join_command(quoted_words)) to be quoted_words
end

test "split_command rejects malformed commands"
    import cli_shell_words as W
    set caught to no
    try
        set words to W.split_command("'unterminated")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set words to W.split_command("\"unterminated")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set words to W.split_command("trailing\\")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set words to W.split_command(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "quote_arg, unquote_arg and join_command reject malformed input"
    import cli_shell_words as W
    set caught to no
    try
        set quoted to W.quote_arg(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set text to W.unquote_arg("'unterminated")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set text to W.unquote_arg("trailing\\")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set command to W.join_command("not a list")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set command to W.join_command(["ok", 42])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
