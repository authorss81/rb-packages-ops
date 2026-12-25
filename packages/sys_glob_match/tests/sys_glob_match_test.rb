// Tests for the sys_glob_match package.
test "glob_is_match handles stars, question marks and literals"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("*.rb", "main.rb") to be yes
    expect sys_glob_match.glob_is_match("*.rb", "main.txt") to be no
    expect sys_glob_match.glob_is_match("file?.txt", "file1.txt") to be yes
    expect sys_glob_match.glob_is_match("file?.txt", "file10.txt") to be no
    expect sys_glob_match.glob_is_match("*", "") to be yes
    expect sys_glob_match.glob_is_match("?", "") to be no
    expect sys_glob_match.glob_is_match("literal", "literal") to be yes
    expect sys_glob_match.glob_is_match("literal", "other") to be no
    expect sys_glob_match.glob_is_match("", "") to be yes
    expect sys_glob_match.glob_is_match("", "a") to be no
end
test "glob_is_match uses canonical pattern-first order, never subject-as-pattern"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("main.rb", "*.rb") to be no
    expect sys_glob_match.glob_is_match("main.txt", "*.rb") to be no
    expect sys_glob_match.glob_is_match("*.rb", "main.rb") to be yes
    expect sys_glob_match.glob_is_match("file?.txt", "file7.txt") to be yes
    expect sys_glob_match.glob_is_match("a", "?") to be no
    expect sys_glob_match.glob_is_match("?", "a") to be yes
    expect sys_glob_match.glob_is_match("secret.txt", "*") to be no
    expect sys_glob_match.glob_is_match("*", "secret.txt") to be yes
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape("a"), "?") to be no
end
test "glob_is_match supports character classes, ranges and negation"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[abc]*", "apple") to be yes
    expect sys_glob_match.glob_is_match("[abc]*", "dog") to be no
    expect sys_glob_match.glob_is_match("[!abc]*", "dog") to be yes
    expect sys_glob_match.glob_is_match("[!abc]*", "apple") to be no
    expect sys_glob_match.glob_is_match("[^a-z]", "5") to be yes
    expect sys_glob_match.glob_is_match("[^a-z]", "a") to be no
    expect sys_glob_match.glob_is_match("[a-z][0-9]", "b7") to be yes
    expect sys_glob_match.glob_is_match("[a-z][0-9]", "B7") to be no
    expect sys_glob_match.glob_is_match("data_[0-9].csv", "data_3.csv") to be yes
    expect sys_glob_match.glob_is_match("data_[0-9].csv", "data_x.csv") to be no
end
test "glob_is_match handles bracket literals, escaped members and reversed ranges"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[]a]", "]") to be yes
    expect sys_glob_match.glob_is_match("[]a]", "a") to be yes
    expect sys_glob_match.glob_is_match("[]a]", "b") to be no
    expect sys_glob_match.glob_is_match("[a\\-z]", "-") to be yes
    expect sys_glob_match.glob_is_match("[a\\-z]", "b") to be no
    expect sys_glob_match.glob_is_match("[z-a]", "m") to be no
    expect sys_glob_match.glob_is_match("[z-a]", "z") to be yes
    expect sys_glob_match.glob_is_match("[z-a]", "-") to be yes
    expect sys_glob_match.glob_is_match("[!z-a]", "m") to be yes
    expect sys_glob_match.glob_is_match("[!z-a]", "-") to be no
end
test "glob_is_match is path aware when the pattern contains a slash"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("*.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/*.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/*.rb", "src/lib/main.rb") to be no
    expect sys_glob_match.glob_is_match("src/?ain.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/?ain.rb", "src/plain.rb") to be no
    expect sys_glob_match.glob_is_match("src/?ain.rb", "src//ain.rb") to be no
end
test "glob_is_match supports globstars across directories"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("src/**/*.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/*.rb", "src/lib/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/*.rb", "lib/main.rb") to be no
    expect sys_glob_match.glob_is_match("**/*.rb", "main.rb") to be yes
    expect sys_glob_match.glob_is_match("**/*.rb", "a/b/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**", "src/a/b.txt") to be yes
    expect sys_glob_match.glob_is_match("src/**/main.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/main.rb", "src/lib/main.rb") to be yes
end
test "glob_is_match supports brace alternatives and nesting"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("*.{rb,txt}", "main.rb") to be yes
    expect sys_glob_match.glob_is_match("*.{rb,txt}", "main.txt") to be yes
    expect sys_glob_match.glob_is_match("*.{rb,txt}", "main.md") to be no
    expect sys_glob_match.glob_is_match("a{b,c}d", "abd") to be yes
    expect sys_glob_match.glob_is_match("a{b,c}d", "acd") to be yes
    expect sys_glob_match.glob_is_match("a{b,c}d", "ad") to be no
    expect sys_glob_match.glob_is_match("a{b,{c,d}}e", "ace") to be yes
    expect sys_glob_match.glob_is_match("a{b,{c,d}}e", "ade") to be yes
    expect sys_glob_match.glob_is_match("a{b,{c,d}}e", "abe") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{c,d}{e,f}", "bdf") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{c,d}{e,f}", "bdg") to be no
end
test "glob_is_match treats escaped metacharacters literally"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("\\*.rb", "*.rb") to be yes
    expect sys_glob_match.glob_is_match("\\*.rb", "x.rb") to be no
    expect sys_glob_match.glob_is_match("\\?.txt", "?.txt") to be yes
    expect sys_glob_match.glob_is_match("\\?.txt", "a.txt") to be no
    expect sys_glob_match.glob_is_match("\\[abc\\]", "[abc]") to be yes
    expect sys_glob_match.glob_is_match("\\{a,b\\}", "{a,b}") to be yes
    expect sys_glob_match.glob_is_match("\\a", "a") to be yes
    expect sys_glob_match.glob_is_match("a\\ b", "a b") to be yes
    expect sys_glob_match.glob_is_match("\\/", "/") to be yes
    expect sys_glob_match.glob_is_match("\\a", "b") to be no
end
test "glob_is_match treats malformed syntax as literal text"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[", "[") to be yes
    expect sys_glob_match.glob_is_match("[abc", "[abc") to be yes
    expect sys_glob_match.glob_is_match("[]", "[]") to be yes
    expect sys_glob_match.glob_is_match("a{b", "a{b") to be yes
    expect sys_glob_match.glob_is_match("a}b", "a}b") to be yes
    expect sys_glob_match.glob_is_match("abc\\", "abc\\") to be yes
end
test "glob_compile returns a reusable compiled record"
    import sys_glob_match
    set compiled to sys_glob_match.glob_compile("*.rb")
    expect compiled.pattern to be "*.rb"
    expect compiled.regex to be "\\A[\\s\\S]*\\.rb\\z"
    expect compiled.path_mode to be no
    expect compiled.alternatives to be ["*.rb"]
    expect sys_glob_match.glob_is_match(compiled, "main.rb") to be yes
    expect sys_glob_match.glob_is_match(compiled, "main.txt") to be no
    expect sys_glob_match.glob_to_regex(compiled) to be "\\A[\\s\\S]*\\.rb\\z"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_compile(compiled), "main.rb") to be yes
end
test "glob_compile records brace alternatives and path mode"
    import sys_glob_match
    set compiled to sys_glob_match.glob_compile("src/*.{rb,txt}")
    expect compiled.pattern to be "src/*.{rb,txt}"
    expect compiled.regex to be "\\Asrc/[^/]*\\.(?:rb|txt)\\z"
    expect compiled.path_mode to be yes
    expect compiled.alternatives to be ["src/*.rb", "src/*.txt"]
    expect sys_glob_match.glob_is_match(compiled, "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match(compiled, "src/lib/main.rb") to be no
end
test "glob_to_regex produces anchored regular expressions"
    import sys_glob_match
    expect sys_glob_match.glob_to_regex("*.txt") to be "\\A[\\s\\S]*\\.txt\\z"
    expect sys_glob_match.glob_to_regex("a.b+c") to be "\\Aa\\.b\\+c\\z"
    expect sys_glob_match.glob_to_regex("file?.txt") to be "\\Afile[\\s\\S]\\.txt\\z"
    expect sys_glob_match.glob_to_regex("[!a-z]*.txt") to be "\\A[^a-z][\\s\\S]*\\.txt\\z"
    expect sys_glob_match.glob_to_regex("\\*.txt") to be "\\A\\*\\.txt\\z"
    expect sys_glob_match.glob_to_regex("src/*.rb") to be "\\Asrc/[^/]*\\.rb\\z"
    expect sys_glob_match.glob_to_regex("src/**/*.rb") to be "\\Asrc/(?:[\\s\\S]*/)?[^/]*\\.rb\\z"
    expect sys_glob_match.glob_to_regex("*.{rb,txt}") to be "\\A[\\s\\S]*\\.(?:rb|txt)\\z"
    expect sys_glob_match.glob_to_regex("[z-a]") to be "\\A[z\\-a]\\z"
end
test "glob_match_list filters a list in order"
    import sys_glob_match
    set names to ["main.rb", "main.txt", "lib/util.rb", "lib/util.txt", "README.md"]
    expect sys_glob_match.glob_match_list("*.rb", names) to be ["main.rb", "lib/util.rb"]
    expect sys_glob_match.glob_match_list("*.txt", names) to be ["main.txt", "lib/util.txt"]
    expect sys_glob_match.glob_match_list("lib/*.rb", names) to be ["lib/util.rb"]
    expect sys_glob_match.glob_match_list("*.md", names) to be ["README.md"]
    expect sys_glob_match.glob_match_list("*.{rb,md}", names) to be ["main.rb", "lib/util.rb", "README.md"]
    expect sys_glob_match.glob_match_list("*.c", names) to be []
    expect sys_glob_match.glob_match_list("*.rb", []) to be []
end
test "glob_match_list accepts reversed arguments, pattern lists and compiled patterns"
    import sys_glob_match
    set names to ["a.rb", "b.txt", "c.md", "d.rb"]
    expect sys_glob_match.glob_match_list(names, "*.rb") to be ["a.rb", "d.rb"]
    expect sys_glob_match.glob_match_list(["*.txt", "*.md"], names) to be ["b.txt", "c.md"]
    set compiled to sys_glob_match.glob_compile("*.rb")
    expect sys_glob_match.glob_match_list(compiled, names) to be ["a.rb", "d.rb"]
    expect sys_glob_match.glob_match_list([], names) to be []
    expect sys_glob_match.glob_match_list("*.rb", ["a.rb", "a.rb", "b.txt"]) to be ["a.rb", "a.rb"]
end
test "glob_escape escapes glob metacharacters and round trips"
    import sys_glob_match
    expect sys_glob_match.glob_escape("") to be ""
    expect sys_glob_match.glob_escape("plain/path.txt") to be "plain/path.txt"
    expect sys_glob_match.glob_escape("*.rb") to be "\\*.rb"
    expect sys_glob_match.glob_escape("a?b[cd]{e,f}") to be "a\\?b\\[cd\\]\\{e,f\\}"
    expect sys_glob_match.glob_escape("a\\b") to be "a\\\\b"
    set literal to "some/path?/**file**{}.txt"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(literal), literal) to be yes
    set tricky to "a*b?c[d]{e,f}\\g"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(tricky), tricky) to be yes
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape("*.rb"), "x.rb") to be no
    expect sys_glob_match.glob_match_list(sys_glob_match.glob_escape("*.rb"), ["*.rb", "x.rb"]) to be ["*.rb"]
end
test "glob_is_pattern identifies unescaped glob syntax"
    import sys_glob_match
    expect sys_glob_match.glob_is_pattern("*.rb") to be yes
    expect sys_glob_match.glob_is_pattern("file?.txt") to be yes
    expect sys_glob_match.glob_is_pattern("[abc]") to be yes
    expect sys_glob_match.glob_is_pattern("{a,b}") to be yes
    expect sys_glob_match.glob_is_pattern("plain.txt") to be no
    expect sys_glob_match.glob_is_pattern("") to be no
    expect sys_glob_match.glob_is_pattern("\\*") to be no
    expect sys_glob_match.glob_is_pattern("\\?") to be no
    expect sys_glob_match.glob_is_pattern("\\[abc\\]") to be no
    expect sys_glob_match.glob_is_pattern("a[b") to be no
    expect sys_glob_match.glob_is_pattern(sys_glob_match.glob_compile("*.rb")) to be yes
end
test "public functions reject non-text arguments"
    import sys_glob_match
    set rejected to no
    try
        sys_glob_match.glob_compile(1)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile(nothing)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match(1, "*")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_is_match first argument must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match("*", nothing)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_is_match second argument must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list("*.rb", "not a list")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_match_list items must be a list") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list("*.rb", [1])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_match_list item must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list([1], "*.rb")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_match_list item must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_escape(42)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_escape text must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_to_regex(42)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern(yes)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "public functions reject NUL characters and malformed compiled records"
    import sys_glob_match
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_glob_match.glob_is_match("a" + nul, "a")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_is_match first argument must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match("a", "a" + nul)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_is_match second argument must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_escape("a" + nul)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_escape text must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({foo: "bar"})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match({foo: "bar"}, "a")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "stress: large match lists and long patterns remain stable"
    import sys_glob_match
    set names to []
    for each i from 0 to 599
        set names to push(names, "dir" + to_text(i % 20) + "/file" + to_text(i) + ".rb")
        set names to push(names, "dir" + to_text(i % 20) + "/file" + to_text(i) + ".txt")
    end
    expect length(sys_glob_match.glob_match_list("**/*.rb", names)) to be 600
    expect length(sys_glob_match.glob_match_list("**/*.txt", names)) to be 600
    expect length(sys_glob_match.glob_match_list("**/*.md", names)) to be 0
    set long_name to ""
    for each i from 0 to 199
        set long_name to long_name + "x"
    end
    set long_pattern to ""
    for each i from 0 to 60
        set long_pattern to long_pattern + "*"
    end
    expect sys_glob_match.glob_is_match(long_pattern + ".ruby", long_name + ".ruby") to be yes
    expect sys_glob_match.glob_is_match(long_pattern + ".ruby", long_name + ".python") to be no
end
test "stress: brace expansion and malformed globs terminate"
    import sys_glob_match
    set pattern to "{a,b,c,d,e,f,g,h,i,j}"
    for each i from 0 to 1
        set pattern to pattern + "{a,b,c,d,e,f,g,h,i,j}"
    end
    expect sys_glob_match.glob_is_match(pattern, "abc") to be yes
    expect sys_glob_match.glob_is_match(pattern, "zzz") to be no
    set malformed to "["
    for each i from 0 to 100
        set malformed to malformed + "{[("
    end
    expect sys_glob_match.glob_is_pattern(malformed) to be no
    expect sys_glob_match.glob_is_match(malformed, malformed) to be yes
end
test "glob wildcards and globstars match embedded newlines"
    import sys_glob_match
    set newline to bytes.text([10])
    set embedded to "a" + newline + "b"
    expect sys_glob_match.glob_is_match("*", embedded) to be yes
    expect sys_glob_match.glob_is_match("?", newline) to be yes
    expect sys_glob_match.glob_is_match("a?b", embedded) to be yes
    expect sys_glob_match.glob_is_match("a*b", embedded) to be yes
    expect sys_glob_match.glob_is_match("**", embedded) to be yes
    expect sys_glob_match.glob_is_match("a**b", embedded) to be yes
    expect sys_glob_match.glob_is_match("src/**", "src/a" + newline + "b") to be yes
    expect sys_glob_match.glob_is_match("**/x", "a" + newline + "b/x") to be yes
    expect sys_glob_match.glob_is_match("**/x", "x") to be yes
    expect sys_glob_match.glob_is_match("**/**/x", "a" + newline + "b/c" + newline + "d/x") to be yes
    expect sys_glob_match.glob_is_match("**/*", embedded) to be yes
    expect sys_glob_match.glob_is_match("src/*", "src/a" + newline + "b") to be yes
    expect sys_glob_match.glob_is_match("src/?", "src/" + newline) to be yes
end
test "unbalanced brace groups remain literal text"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("{a,{b,c}", "{a,{b,c}") to be yes
    expect sys_glob_match.glob_is_match("{a,{b,c}", "b") to be no
    expect sys_glob_match.glob_is_match("x{a{b,c}d", "x{a{b,c}d") to be yes
    expect sys_glob_match.glob_is_match("x{a{b,c}d", "xbd") to be no
    set later to "{a,{b,c}x{d,e}"
    expect sys_glob_match.glob_is_match(later, later) to be yes
    expect sys_glob_match.glob_is_match(later, "{axd") to be no
    expect sys_glob_match.glob_is_match(later, "axd") to be no
    set mixed to "a" + "{" + "b}" + "c{d,e"
    expect sys_glob_match.glob_is_match(mixed, mixed) to be yes
    expect sys_glob_match.glob_is_match(mixed, "abc{d,e") to be no
end
test "brace alternatives support empty parts and escaped commas"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("{,x}", "") to be yes
    expect sys_glob_match.glob_is_match("{,x}", "x") to be yes
    expect sys_glob_match.glob_is_match("{,x}", "y") to be no
    expect sys_glob_match.glob_is_match("{x,}", "") to be yes
    expect sys_glob_match.glob_is_match("{x,}", "x") to be yes
    expect sys_glob_match.glob_is_match("{x,}", "y") to be no
    expect sys_glob_match.glob_is_match("{a\\,b,c}", "a,b") to be yes
    expect sys_glob_match.glob_is_match("{a\\,b,c}", "c") to be yes
    expect sys_glob_match.glob_is_match("{a\\,b,c}", "a") to be no
    expect sys_glob_match.glob_to_regex("{,x}") to be "\\A(?:|x)\\z"
    expect sys_glob_match.glob_to_regex("{x,}") to be "\\A(?:x|)\\z"
end
test "balanced single-part braces do not hide later alternatives"
    import sys_glob_match
    set single to "a" + "{" + "b}" + "c{d,e}"
    expect sys_glob_match.glob_is_match(single, "abcd") to be yes
    expect sys_glob_match.glob_is_match(single, "abce") to be yes
    expect sys_glob_match.glob_is_match(single, "a" + "{" + "b}cd") to be no
    expect sys_glob_match.glob_is_match("{" + "b}" + "{c,d}", "bc") to be yes
    expect sys_glob_match.glob_is_match("{" + "b}" + "{c,d}", "bd") to be yes
    expect sys_glob_match.glob_is_match("{" + "b}", "b") to be yes
    expect sys_glob_match.glob_is_match("{a,{" + "b}}" + "{c,d}", "bd") to be yes
    expect sys_glob_match.glob_is_match("{a,{" + "b}}" + "{c,d}", "ad") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{}c{d,e}", "bce") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{}c{d,e}", "ace") to be yes
    expect sys_glob_match.glob_is_pattern(single) to be yes
    expect sys_glob_match.glob_is_pattern("{" + "b}") to be yes
    expect sys_glob_match.glob_is_pattern("{a,b}{}c{d,e}") to be yes
end
test "compiled records require a pattern and reject raw or mismatched regexes"
    import sys_glob_match
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: 123})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: nothing})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: "x" + nul})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern({regex: 123})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern({foo: "bar"})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_to_regex({regex: 123})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match({regex: 123}, "x")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern({regex: "\\Ax\\z"})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: "\\Ax\\z"})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({pattern: "*.rb", regex: ".*"})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "regex does not agree with its pattern") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match({pattern: "*.rb", regex: ".*"}, "evil.rb")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "regex does not agree with its pattern") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({pattern: 123})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    expect sys_glob_match.glob_is_pattern({pattern: "abc"}) to be no
    expect sys_glob_match.glob_is_pattern({pattern: "*.rb"}) to be yes
    expect sys_glob_match.glob_compile({pattern: "abc"}).regex to be "\\Aabc\\z"
    expect sys_glob_match.glob_is_match({pattern: "*.rb"}, "main.rb") to be yes
    set compiled to sys_glob_match.glob_compile("*.rb")
    expect sys_glob_match.glob_compile({pattern: "*.rb", regex: compiled.regex}).regex to be compiled.regex
    expect sys_glob_match.glob_is_match({pattern: "*.rb", regex: compiled.regex}, "main.rb") to be yes
end
test "glob helpers reject NUL in patterns, list candidates and records"
    import sys_glob_match
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_glob_match.glob_to_regex("a" + nul)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern("a" + nul)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list(["*.rb", "a" + nul], ["a.rb"])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list(["a" + nul], [])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list({regex: "a" + nul}, [])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: "a" + nul})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "generated regular expressions are valid for tricky classes and syntax"
    import sys_glob_match
    import regex
    expect regex.is_match("]", sys_glob_match.glob_to_regex("[]a]")) to be yes
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[]a]")) to be yes
    expect regex.is_match("b", sys_glob_match.glob_to_regex("[]a]")) to be no
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[!]]")) to be yes
    expect regex.is_match("]", sys_glob_match.glob_to_regex("[!]]")) to be no
    expect regex.is_match("]", sys_glob_match.glob_to_regex("[\\]-a]")) to be yes
    expect regex.is_match("_", sys_glob_match.glob_to_regex("[\\]-a]")) to be yes
    expect regex.is_match("m", sys_glob_match.glob_to_regex("[\\]-a]")) to be no
    expect regex.is_match("\\", sys_glob_match.glob_to_regex("[\\\\]")) to be yes
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[\\\\]")) to be no
    expect regex.is_match("-", sys_glob_match.glob_to_regex("[a\\-z]")) to be yes
    expect regex.is_match("b", sys_glob_match.glob_to_regex("[a\\-z]")) to be no
    expect regex.is_match("&", sys_glob_match.glob_to_regex("[&~]")) to be yes
    expect regex.is_match("~", sys_glob_match.glob_to_regex("[&~]")) to be yes
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[&~]")) to be no
    expect regex.is_match("z", sys_glob_match.glob_to_regex("[z-a]")) to be yes
    expect regex.is_match("-", sys_glob_match.glob_to_regex("[z-a]")) to be yes
    expect regex.is_match("m", sys_glob_match.glob_to_regex("[z-a]")) to be no
    set newline to bytes.text([10])
    expect regex.is_match("a" + newline + "b", sys_glob_match.glob_to_regex("**")) to be yes
    expect regex.is_match("src/a" + newline + "b", sys_glob_match.glob_to_regex("src/**")) to be yes
    expect regex.is_match("a" + newline + "b/x", sys_glob_match.glob_to_regex("**/x")) to be yes
    expect regex.is_match("ace", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be yes
    expect regex.is_match("ade", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be yes
    expect regex.is_match("abe", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be yes
    expect regex.is_match("afe", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be no
    expect regex.is_match("{a,{b,c}", sys_glob_match.glob_to_regex("{a,{b,c}")) to be yes
    expect regex.is_match("x{a{b,c}d", sys_glob_match.glob_to_regex("x{a{b,c}d")) to be yes
    expect regex.is_match("abc\\", sys_glob_match.glob_to_regex("abc\\")) to be yes
    expect regex.is_match("café", sys_glob_match.glob_to_regex("caf?")) to be yes
    expect regex.is_match("café/über.txt", sys_glob_match.glob_to_regex("caf?/über.txt")) to be yes
    expect regex.is_match("café", sys_glob_match.glob_to_regex("caf*")) to be yes
    expect regex.is_match("src/b", sys_glob_match.glob_to_regex("src/[!a]*")) to be yes
    expect regex.is_match("src/a", sys_glob_match.glob_to_regex("src/[!a]*")) to be no
    expect regex.is_match("src//b", sys_glob_match.glob_to_regex("src/[!a]*")) to be no
end
test "brace expansion accepts bounded patterns and rejects over-limit patterns"
    import sys_glob_match
    set bounded to ""
    for each i from 0 to 9
        set bounded to bounded + "{a,b}"
    end
    expect sys_glob_match.glob_is_match(bounded, "aaaaaaaaaa") to be yes
    expect sys_glob_match.glob_is_match(bounded, "bbbbbbbbbb") to be yes
    expect sys_glob_match.glob_is_match(bounded, "aaaaaaaaac") to be no
    set within to ""
    for each i from 0 to 12
        set within to within + "{a,b}"
    end
    set compiled_within to sys_glob_match.glob_compile(within)
    expect length(compiled_within.alternatives) to be 8192
    expect sys_glob_match.glob_is_match(compiled_within, "aaaaaaaaaaaaa") to be yes
    expect sys_glob_match.glob_is_match(compiled_within, "bbbbbbbbbbbbb") to be yes
    expect sys_glob_match.glob_is_match(compiled_within, "aaaaaaaaaaaac") to be no
    set over to ""
    for each i from 0 to 13
        set over to over + "{a,b}"
    end
    set rejected to no
    try
        sys_glob_match.glob_is_match(over, "aaaaaaaaaaaaaa")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "10000 alternative limit") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile(over)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "10000 alternative limit") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "glob_match_list keeps pattern-first semantics for literal and glob-looking values"
    import sys_glob_match
    expect sys_glob_match.glob_match_list("", ["*", ""]) to be [""]
    expect sys_glob_match.glob_match_list("README.md", ["*.md"]) to be []
    expect sys_glob_match.glob_match_list("abc", ["*", "a?c", "abc", "[abc]"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(["abc"], ["a?c", "abc"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(["abc", "README.md"], ["*", "abc", "a?c", "*.md"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(sys_glob_match.glob_compile("abc"), ["a?c", "abc"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(sys_glob_match.glob_compile("abc"), ["a?c"]) to be []
end
test "glob_match_list rejects over-limit brace patterns even with no items"
    import sys_glob_match
    set within to ""
    for each i from 0 to 12
        set within to within + "{a,b}"
    end
    expect sys_glob_match.glob_match_list(within, []) to be []
    expect length(sys_glob_match.glob_match_list(within, ["aaaaaaaaaaaaa"])) to be 1
    set over to ""
    for each i from 0 to 13
        set over to over + "{a,b}"
    end
    set rejected to no
    try
        sys_glob_match.glob_match_list(over, [])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "10000 alternative limit") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list([within, over], [])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "10000 alternative limit") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "edge cases: empty patterns, invalid record regexes and escaped class brackets"
    import sys_glob_match
    expect sys_glob_match.glob_to_regex("") to be "\\A\\z"
    expect sys_glob_match.glob_compile("").regex to be "\\A\\z"
    expect sys_glob_match.glob_is_match("", "") to be yes
    expect sys_glob_match.glob_match_list("", []) to be []
    expect sys_glob_match.glob_is_match({pattern: "["}, "x") to be no
    expect sys_glob_match.glob_is_match("[a\\]b]", "]") to be yes
    expect sys_glob_match.glob_is_match("[a\\]b]", "a") to be yes
    expect sys_glob_match.glob_is_match("[a\\]b]", "b") to be yes
    expect sys_glob_match.glob_is_match("[a\\]b]", "c") to be no
    expect sys_glob_match.glob_to_regex("[a\\]b]") to be "\\A[a\\]b]\\z"
end
test "POSIX character classes match their named character sets"
    import sys_glob_match
    expect sys_glob_match.glob_to_regex("[[:alpha:]]") to be "\\A[[:alpha:]]\\z"
    expect sys_glob_match.glob_is_match("[[:alpha:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]]", "Z") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]]", "5") to be no
    expect sys_glob_match.glob_is_match("[[:alpha:]]", "_") to be no
    expect sys_glob_match.glob_is_match("[[:alnum:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[[:alnum:]]", "7") to be yes
    expect sys_glob_match.glob_is_match("[[:alnum:]]", "_") to be no
    expect sys_glob_match.glob_is_match("[[:digit:]]", "0") to be yes
    expect sys_glob_match.glob_is_match("[[:digit:]]", "9") to be yes
    expect sys_glob_match.glob_is_match("[[:digit:]]", "a") to be no
    expect sys_glob_match.glob_is_match("[[:lower:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[[:lower:]]", "A") to be no
    expect sys_glob_match.glob_is_match("[[:upper:]]", "A") to be yes
    expect sys_glob_match.glob_is_match("[[:upper:]]", "a") to be no
    expect sys_glob_match.glob_is_match("[[:xdigit:]]", "f") to be yes
    expect sys_glob_match.glob_is_match("[[:xdigit:]]", "F") to be yes
    expect sys_glob_match.glob_is_match("[[:xdigit:]]", "9") to be yes
    expect sys_glob_match.glob_is_match("[[:xdigit:]]", "g") to be no
    expect sys_glob_match.glob_is_match("[[:word:]]", "_") to be yes
    expect sys_glob_match.glob_is_match("[[:word:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[[:word:]]", "-") to be no
    expect sys_glob_match.glob_is_match("[[:ascii:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[[:ascii:]]", "é") to be no
end
test "POSIX whitespace, punctuation and control classes stay precise"
    import sys_glob_match
    set tab to bytes.text([9])
    set newline to bytes.text([10])
    expect sys_glob_match.glob_is_match("[[:space:]]", " ") to be yes
    expect sys_glob_match.glob_is_match("[[:space:]]", tab) to be yes
    expect sys_glob_match.glob_is_match("[[:space:]]", "a") to be no
    expect sys_glob_match.glob_is_match("[[:blank:]]", " ") to be yes
    expect sys_glob_match.glob_is_match("[[:blank:]]", tab) to be yes
    expect sys_glob_match.glob_is_match("[[:blank:]]", newline) to be no
    expect sys_glob_match.glob_is_match("[[:cntrl:]]", newline) to be yes
    expect sys_glob_match.glob_is_match("[[:cntrl:]]", "a") to be no
    expect sys_glob_match.glob_is_match("[[:punct:]]", "!") to be yes
    expect sys_glob_match.glob_is_match("[[:punct:]]", "a") to be no
    expect sys_glob_match.glob_is_match("[[:graph:]]", "!") to be yes
    expect sys_glob_match.glob_is_match("[[:graph:]]", " ") to be no
    expect sys_glob_match.glob_is_match("[[:print:]]", " ") to be yes
    expect sys_glob_match.glob_is_match("[[:print:]]", newline) to be no
end
test "POSIX classes combine with negation, ranges, paths and braces"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[[:alpha:][:digit:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:][:digit:]]", "7") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:][:digit:]]", "_") to be no
    expect sys_glob_match.glob_is_match("[![:digit:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[![:digit:]]", "4") to be no
    expect sys_glob_match.glob_is_match("[^[:digit:]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[^[:digit:]]", "4") to be no
    expect sys_glob_match.glob_is_match("src/[[:lower:]]*.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/[[:lower:]]*.rb", "src/Main.rb") to be no
    expect sys_glob_match.glob_is_match("src/[![:digit:]]*", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/[![:digit:]]*", "src/9main.rb") to be no
    expect sys_glob_match.glob_is_match("src/[![:digit:]]*", "src//main.rb") to be no
    expect sys_glob_match.glob_is_match("[[:alpha:]]{txt,log}", "atxt") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]]{txt,log}", "alog") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]]{txt,log}", "3txt") to be no
    expect sys_glob_match.glob_compile("[[:alpha:]]{a,b}").alternatives to be ["[[:alpha:]]a", "[[:alpha:]]b"]
    expect sys_glob_match.glob_to_regex("[[:alpha:]-z]") to be "\\A[[:alpha:]\\-z]\\z"
    expect sys_glob_match.glob_is_match("[[:alpha:]-z]", "-") to be yes
end
test "unknown POSIX class names degrade to a valid literal-ish class"
    import sys_glob_match
    expect sys_glob_match.glob_is_pattern("[[:bogus:]]") to be yes
    expect sys_glob_match.glob_to_regex("[[:bogus:]]") to be "\\A[\\[:bogus:]\\]\\z"
    expect sys_glob_match.glob_is_match("[[:bogus:]]", "b]") to be yes
    expect sys_glob_match.glob_is_match("[[:bogus:]]", "x]") to be no
    expect sys_glob_match.glob_is_match("[[:bogus:]]", "[[:bogus:]]") to be no
    expect sys_glob_match.glob_is_match("[[:alpha:]", "[[:alpha:]") to be no
end
test "brace alternatives preserve order and per-alternative path semantics"
    import sys_glob_match
    expect sys_glob_match.glob_compile("{a,{b,c}}").alternatives to be ["a", "b", "c"]
    expect sys_glob_match.glob_compile("{a,b}{c,d}").alternatives to be ["ac", "ad", "bc", "bd"]
    expect sys_glob_match.glob_compile("{a,b}{c,d}{e,f}").alternatives to be ["ace", "acf", "ade", "adf", "bce", "bcf", "bde", "bdf"]
    expect sys_glob_match.glob_compile("{,a}{b,}").alternatives to be ["b", "", "ab", "a"]
    expect sys_glob_match.glob_to_regex("{,}") to be "\\A(?:|)\\z"
    expect sys_glob_match.glob_is_match("{,}", "") to be yes
    expect sys_glob_match.glob_is_match("{a/b,c}", "a/b") to be yes
    expect sys_glob_match.glob_is_match("{a/b,c}", "c") to be yes
    expect sys_glob_match.glob_is_match("{a/b,c}", "a") to be no
    expect sys_glob_match.glob_is_match("{a/b,c}", "x/y") to be no
    expect sys_glob_match.glob_to_regex("{a/b,c}") to be "\\A(?:a/b|c)\\z"
end
test "globstar and path edge cases keep segment boundaries"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("a/**/b", "a/b") to be yes
    expect sys_glob_match.glob_is_match("a/**/b", "a/x/b") to be yes
    expect sys_glob_match.glob_is_match("a/**/b", "a/x/y/b") to be yes
    expect sys_glob_match.glob_is_match("a/**/b", "b") to be no
    expect sys_glob_match.glob_is_match("a/*/b", "a/x/b") to be yes
    expect sys_glob_match.glob_is_match("a/*/b", "a/x/y/b") to be no
    expect sys_glob_match.glob_is_match("a/*/b", "a//b") to be yes
    expect sys_glob_match.glob_is_match("a//b", "a//b") to be yes
    expect sys_glob_match.glob_is_match("a//b", "a/b") to be no
    expect sys_glob_match.glob_is_match("**/", "") to be yes
    expect sys_glob_match.glob_is_match("**/", "a/b/") to be yes
    expect sys_glob_match.glob_is_match("**/", "a/b") to be no
    expect sys_glob_match.glob_to_regex("**/") to be "\\A(?:[\\s\\S]*/)?\\z"
    expect sys_glob_match.glob_is_match("/**", "/") to be yes
    expect sys_glob_match.glob_is_match("/**", "/a/b") to be yes
    expect sys_glob_match.glob_is_match("/**", "a/b") to be no
    expect sys_glob_match.glob_is_match("src/**", "src/") to be yes
    expect sys_glob_match.glob_is_match("src/**", "src") to be no
    expect sys_glob_match.glob_is_match("[/]", "/") to be no
    expect sys_glob_match.glob_is_match("[/]", "a") to be no
end
test "escaped brackets, braces and backslashes stay literal"
    import sys_glob_match
    expect sys_glob_match.glob_escape("]") to be "\\]"
    expect sys_glob_match.glob_escape("}") to be "\\}"
    expect sys_glob_match.glob_is_match("\\]", "]") to be yes
    expect sys_glob_match.glob_is_match("\\}", "}") to be yes
    expect sys_glob_match.glob_is_match("\\\\", "\\") to be yes
    expect sys_glob_match.glob_is_match("\\\\", "x") to be no
    expect sys_glob_match.glob_is_match("\\\\*", "\\abc") to be yes
    expect sys_glob_match.glob_is_match("a\\\\b", "a\\b") to be yes
    expect sys_glob_match.glob_is_match("a\\\\b", "ab") to be no
    expect sys_glob_match.glob_escape("]") to be "\\]"
end
test "escaped text round trips across control, slash and Unicode characters"
    import sys_glob_match
    set tab to bytes.text([9])
    set newline to bytes.text([10])
    set carriage to bytes.text([13])
    set literal to "line" + newline + "tab" + tab + "café/[]{}*?"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(literal), literal) to be yes
    set changed to "line" + newline + "tab" + tab + "café/[]{}X?"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(literal), changed) to be no
    set crlf to "a" + carriage + newline + "b"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(crlf), crlf) to be yes
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(crlf), "a" + newline + "b") to be no
    expect sys_glob_match.glob_is_match("a?b", "a" + carriage + "b") to be yes
    expect sys_glob_match.glob_is_match("a[[:space:]]b", "a" + tab + "b") to be yes
end
test "hardening: canonical pattern-first order wins when both sides look like globs"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("a*", "*") to be no
    expect sys_glob_match.glob_is_match("*", "a*") to be yes
    expect sys_glob_match.glob_is_match("*.rb", "*.txt") to be no
    expect sys_glob_match.glob_is_match("[ab]", "a") to be yes
    expect sys_glob_match.glob_is_match("a", "[ab]") to be no
    expect sys_glob_match.glob_is_match("a", "[bc]") to be no
    expect sys_glob_match.glob_is_match("{a,b}", "a") to be yes
    expect sys_glob_match.glob_is_match("a", "{a,b}") to be no
end
test "hardening: compiled records work in either argument position"
    import sys_glob_match
    set compiled to sys_glob_match.glob_compile("*.rb")
    expect sys_glob_match.glob_is_match("main.rb", compiled) to be yes
    expect sys_glob_match.glob_is_match("main.txt", compiled) to be no
    expect sys_glob_match.glob_is_match(compiled, "lib/main.rb") to be yes
    expect sys_glob_match.glob_is_match("lib/main.txt", compiled) to be no
    set names to ["main.rb", "main.txt", "lib/util.rb"]
    expect sys_glob_match.glob_match_list(names, compiled) to be ["main.rb", "lib/util.rb"]
    expect sys_glob_match.glob_match_list(compiled, names) to be ["main.rb", "lib/util.rb"]
    set empty_record to sys_glob_match.glob_compile("")
    expect sys_glob_match.glob_is_match(empty_record, "") to be yes
    expect sys_glob_match.glob_is_match(empty_record, "a") to be no
    expect sys_glob_match.glob_to_regex(compiled) to be "\\A[\\s\\S]*\\.rb\\z"
    expect sys_glob_match.glob_compile(compiled).regex to be compiled.regex
    expect sys_glob_match.glob_is_pattern(sys_glob_match.glob_compile("abc")) to be no
end
test "hardening: every public entry point rejects non-text values"
    import sys_glob_match
    set rejected to no
    try
        sys_glob_match.glob_compile([])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_to_regex(nothing)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern(nothing)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match([], "x")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_is_match first argument must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match("x", [])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_is_match second argument must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list(nothing, [])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list([], nothing)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list([1], [])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob pattern must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list([], [1])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_match_list item must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_escape(nothing)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_escape text must be text") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "hardening: NUL characters are rejected in list items and records"
    import sys_glob_match
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_glob_match.glob_match_list("*.rb", ["ok", "a" + nul])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_match_list item must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list(["*.rb"], ["a" + nul])
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_match_list item must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: "x", pattern: "p" + nul})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob_compile record pattern must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_to_regex({regex: "x", pattern: "p" + nul})
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob pattern must not contain a NUL character") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "stress: deeply nested braces and long character classes terminate"
    import sys_glob_match
    set nested to "a,b"
    for each i from 0 to 49
        set nested to "{" + nested + "}"
    end
    expect sys_glob_match.glob_compile(nested).alternatives to be ["a", "b"]
    expect sys_glob_match.glob_is_match(nested, "a") to be yes
    expect sys_glob_match.glob_is_match(nested, "b") to be yes
    expect sys_glob_match.glob_is_match(nested, "c") to be no
    set class_body to ""
    for each i from 0 to 999
        set class_body to class_body + to_text(i % 10)
    end
    set long_class to "[" + class_body + "]"
    expect sys_glob_match.glob_is_match(long_class, "7") to be yes
    expect sys_glob_match.glob_is_match(long_class, "x") to be no
    set posix_body to ""
    for each i from 0 to 99
        set posix_body to posix_body + "[:alpha:]"
    end
    set long_posix to "[" + posix_body + "]"
    expect sys_glob_match.glob_to_regex(long_posix) to be "\\A[" + posix_body + "]\\z"
    expect sys_glob_match.glob_is_match(long_posix, "a") to be yes
    expect sys_glob_match.glob_is_match(long_posix, "1") to be no
end
test "stress: large lists with POSIX and globstar patterns remain stable"
    import sys_glob_match
    set names to []
    for each i from 0 to 299
        set names to push(names, "dir" + to_text(i % 10) + "/file" + to_text(i) + ".rb")
        set names to push(names, "dir" + to_text(i % 10) + "/file" + to_text(i) + ".txt")
    end
    expect length(sys_glob_match.glob_match_list("**/file[[:digit:]]*.rb", names)) to be 300
    expect length(sys_glob_match.glob_match_list("**/file[[:digit:]]*.txt", names)) to be 300
    expect length(sys_glob_match.glob_match_list(["**/*.rb", "**/*.log"], names)) to be 300
    expect length(sys_glob_match.glob_match_list("dir[[:digit:]]/file?*.rb", names)) to be 300
    expect length(sys_glob_match.glob_match_list("**/*.md", names)) to be 0
end
test "stress: long question runs and malformed fragments remain bounded"
    import sys_glob_match
    set questions to ""
    for each i from 0 to 499
        set questions to questions + "?"
    end
    set subject to ""
    for each i from 0 to 499
        set subject to subject + "x"
    end
    expect sys_glob_match.glob_is_match(questions, subject) to be yes
    expect sys_glob_match.glob_is_match(questions, subject + "x") to be no
    set shorter to ""
    for each i from 0 to 498
        set shorter to shorter + "x"
    end
    expect sys_glob_match.glob_is_match(questions, shorter) to be no
    set malformed to ""
    for each i from 0 to 299
        set malformed to malformed + "{[("
    end
    expect sys_glob_match.glob_is_pattern(malformed) to be no
    expect sys_glob_match.glob_is_match(malformed, malformed) to be yes
    expect sys_glob_match.glob_is_match(malformed, "no-match") to be no
    set literal to sys_glob_match.glob_escape(malformed)
    expect sys_glob_match.glob_is_match(literal, malformed) to be yes
end
test "brace alternatives share path mode from the whole pattern"
    import sys_glob_match
    expect sys_glob_match.glob_compile("{a/b,c*}").path_mode to be yes
    expect sys_glob_match.glob_to_regex("{a/b,c*}") to be "\\A(?:a/b|c[^/]*)\\z"
    expect sys_glob_match.glob_is_match("{a/b,c*}", "a/b") to be yes
    expect sys_glob_match.glob_is_match("{a/b,c*}", "cfile") to be yes
    expect sys_glob_match.glob_is_match("{a/b,c*}", "c/d") to be no
    expect sys_glob_match.glob_is_match("{a/b,c*}", "c/../../etc/passwd") to be no
    expect sys_glob_match.glob_compile("{a*,b/c}").path_mode to be yes
    expect sys_glob_match.glob_to_regex("{a*,b/c}") to be "\\A(?:a[^/]*|b/c)\\z"
    expect sys_glob_match.glob_is_match("{a*,b/c}", "abc") to be yes
    expect sys_glob_match.glob_is_match("{a*,b/c}", "a/x") to be no
    expect sys_glob_match.glob_is_match("{a*,b/c}", "a/x/y") to be no
    expect sys_glob_match.glob_is_match("{a*,b/c}", "b/c") to be yes
    expect sys_glob_match.glob_compile("{a*,c}").path_mode to be no
    expect sys_glob_match.glob_is_match("{a*,c}", "a/x/y") to be yes
end
test "path-aware matching is a matcher, not a traversal guard"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("src/*", "src/..") to be yes
    expect sys_glob_match.glob_is_match("src/*", "src/../secret") to be no
    expect sys_glob_match.glob_is_match("src/**", "src/../../etc/passwd") to be yes
    expect sys_glob_match.glob_is_match("*", "../../etc/passwd") to be yes
    expect sys_glob_match.glob_is_match("/etc/**", "/etc/passwd") to be yes
end
test "hardening: raw regex records cannot bypass glob anchoring"
    import sys_glob_match
    set rejected to no
    try
        sys_glob_match.glob_is_match({regex: ".*"}, "anything")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match({regex: "rb"}, "main.rb")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "compiled glob must contain a pattern field") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set compiled to sys_glob_match.glob_compile("*.rb")
    expect sys_glob_match.glob_to_regex(compiled) to be "\\A[\\s\\S]*\\.rb\\z"
    expect sys_glob_match.glob_is_match(compiled, "main.rb") to be yes
    expect sys_glob_match.glob_is_match(compiled, "evil.rb.txt") to be no
end
test "hardening: brace expansion enforces amplification and byte budgets"
    import sys_glob_match
    set prefix_parts to []
    for each i from 0 to 1999
        append("prefix_parts", "p")
    end
    set prefix to text.join(prefix_parts, "")
    set groups to ""
    for each i from 0 to 8
        set groups to groups + "{a,b}"
    end
    set amplified to prefix + groups
    set compiled to sys_glob_match.glob_compile(amplified)
    expect length(compiled.alternatives) to be 512
    expect sys_glob_match.glob_is_match(compiled, prefix + "aaaaaaaaa") to be yes
    expect sys_glob_match.glob_is_match(compiled, prefix + "aaaaaaaac") to be no
    set choices to []
    for each i from 0 to 8999
        append("choices", "a")
    end
    set wide to prefix + "{" + text.join(choices, ",") + "}"
    set rejected to no
    try
        sys_glob_match.glob_compile(wide)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "byte budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "hardening: brace expansion enforces the step budget before materialising"
    import sys_glob_match
    set steps to ""
    for each i from 0 to 3
        set steps to steps + "{a,b,c,d,e,f,g,h,i,j}"
    end
    for each i from 0 to 5
        set steps to steps + "{" + "x" + "}"
    end
    set rejected to no
    try
        sys_glob_match.glob_compile(steps)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "step budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "review: deeply nested braces and large malformed delimiters stay linear"
    import sys_glob_match
    set nested to "a,b"
    for each i from 0 to 1999
        set nested to "{" + nested + "}"
    end
    expect sys_glob_match.glob_compile(nested).alternatives to be ["a", "b"]
    expect sys_glob_match.glob_is_match(nested, "a") to be yes
    expect sys_glob_match.glob_is_match(nested, "b") to be yes
    expect sys_glob_match.glob_is_match(nested, "c") to be no
    set brace_parts to []
    for each i from 0 to 2999
        append("brace_parts", "{")
    end
    set braces to text.join(brace_parts, "")
    expect sys_glob_match.glob_is_pattern(braces) to be no
    expect sys_glob_match.glob_is_match(braces, braces) to be yes
    set bracket_parts to []
    for each i from 0 to 2999
        append("bracket_parts", "[")
    end
    set brackets to text.join(bracket_parts, "")
    expect sys_glob_match.glob_is_pattern(brackets) to be no
    expect sys_glob_match.glob_is_match(brackets, brackets) to be yes
end
test "review: nested fallback brace expansion enforces all budgets"
    import sys_glob_match
    set valid to "{" + "{a,b}{c,d}" + "}"
    expect sys_glob_match.glob_compile(valid).alternatives to be ["ac", "ad", "bc", "bd"]
    set wide_inner to ""
    for each i from 0 to 4
        set wide_inner to wide_inner + "{a,b,c,d,e,f,g,h,i,j}"
    end
    set wide to "{" + wide_inner + "}"
    set rejected to no
    try
        sys_glob_match.glob_compile(wide)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "10000 alternative limit") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set step_inner to ""
    for each i from 0 to 3
        set step_inner to step_inner + "{a,b,c,d,e,f,g,h,i,j}"
    end
    for each i from 0 to 5
        set step_inner to step_inner + "{" + "x" + "}"
    end
    set steps to "{" + step_inner + "}"
    set rejected to no
    try
        sys_glob_match.glob_compile(steps)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "step budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set prefix_parts to []
    for each i from 0 to 1999
        append("prefix_parts", "p")
    end
    set prefix to text.join(prefix_parts, "")
    set choices to []
    for each i from 0 to 8999
        append("choices", "a")
    end
    set bytes_pattern to "{" + prefix + "{" + text.join(choices, ",") + "}" + "}"
    set rejected to no
    try
        sys_glob_match.glob_compile(bytes_pattern)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "byte budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "review: bracket expressions keep brace syntax as literal class members"
    import sys_glob_match
    set spanning to sys_glob_match.glob_compile("[a{b,c}]")
    expect spanning.alternatives to be ["[a{b,c}]"]
    expect spanning.regex to be "\\A[a{b,c}]\\z"
    expect sys_glob_match.glob_is_match("[a{b,c}]", "a") to be yes
    expect sys_glob_match.glob_is_match("[a{b,c}]", "b") to be yes
    expect sys_glob_match.glob_is_match("[a{b,c}]", "c") to be yes
    expect sys_glob_match.glob_is_match("[a{b,c}]", "{") to be yes
    expect sys_glob_match.glob_is_match("[a{b,c}]", "}") to be yes
    expect sys_glob_match.glob_is_match("[a{b,c}]", ",") to be yes
    expect sys_glob_match.glob_is_match("[a{b,c}]", "d") to be no
    expect sys_glob_match.glob_is_match("[a{b,c}]", "[ab]") to be no
    set negated to sys_glob_match.glob_compile("[!{a,b}]")
    expect negated.alternatives to be ["[!{a,b}]"]
    expect negated.regex to be "\\A[^{a,b}]\\z"
    expect sys_glob_match.glob_is_match("[!{a,b}]", "z") to be yes
    expect sys_glob_match.glob_is_match("[!{a,b}]", "a") to be no
    expect sys_glob_match.glob_is_match("[!{a,b}]", ",") to be no
    expect sys_glob_match.glob_is_match("[!{a,b}]", "{") to be no
    set posix_spanning to sys_glob_match.glob_compile("[[:alpha:]{a,b}]")
    expect posix_spanning.alternatives to be ["[[:alpha:]{a,b}]"]
    expect posix_spanning.regex to be "\\A[[:alpha:]{a,b}]\\z"
    expect sys_glob_match.glob_is_match("[[:alpha:]{a,b}]", "z") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]{a,b}]", "{") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]{a,b}]", ",") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]{a,b}]", "1") to be no
end
test "review: brace pattern detection understands nested alternatives"
    import sys_glob_match
    set nested to "{" + "{a,b}" + "}"
    expect sys_glob_match.glob_is_pattern(nested) to be yes
    expect sys_glob_match.glob_is_match(nested, "a") to be yes
    expect sys_glob_match.glob_is_match(nested, "b") to be yes
    expect sys_glob_match.glob_is_pattern("{" + "a" + "}") to be yes
    expect sys_glob_match.glob_is_pattern("{" + "{" + "a" + "}" + "}") to be yes
end
test "hardening: empty and single-part brace groups normalize"
    import sys_glob_match
    set empty_group to "{" + "}"
    set comma_group to "{" + "," + "}"
    set single_group to "{" + "a" + "}"
    set mixed_empty to "{" + "a,,b" + "}"
    expect sys_glob_match.glob_to_regex(empty_group) to be "\\A(?:)\\z"
    expect sys_glob_match.glob_is_match(empty_group, "") to be yes
    expect sys_glob_match.glob_is_match(empty_group, "x") to be no
    expect length(sys_glob_match.glob_compile(empty_group).alternatives) to be 1
    expect sys_glob_match.glob_to_regex(comma_group) to be "\\A(?:|)\\z"
    expect length(sys_glob_match.glob_compile(comma_group).alternatives) to be 2
    expect sys_glob_match.glob_is_match(comma_group, "") to be yes
    expect sys_glob_match.glob_to_regex(single_group) to be "\\A(?:a)\\z"
    expect sys_glob_match.glob_compile(single_group).alternatives to be ["a"]
    expect sys_glob_match.glob_is_match(single_group, "a") to be yes
    expect sys_glob_match.glob_is_match(single_group, "{" + "a" + "}") to be no
    expect sys_glob_match.glob_to_regex(mixed_empty) to be "\\A(?:a||b)\\z"
    expect sys_glob_match.glob_compile(mixed_empty).alternatives to be ["a", "", "b"]
    expect sys_glob_match.glob_is_match(mixed_empty, "") to be yes
    expect sys_glob_match.glob_is_match(mixed_empty, "a") to be yes
    expect sys_glob_match.glob_is_match(mixed_empty, "b") to be yes
    expect sys_glob_match.glob_is_match(mixed_empty, "c") to be no
end
test "hardening: nested brace sequences keep expansion order"
    import sys_glob_match
    set sequence to "{" + "a,{" + "b,c" + "}{" + "d,e" + "}" + "}"
    expect sys_glob_match.glob_compile(sequence).alternatives to be ["a", "bd", "be", "cd", "ce"]
    expect sys_glob_match.glob_is_match(sequence, "a") to be yes
    expect sys_glob_match.glob_is_match(sequence, "bd") to be yes
    expect sys_glob_match.glob_is_match(sequence, "ce") to be yes
    expect sys_glob_match.glob_is_match(sequence, "bc") to be no
    expect sys_glob_match.glob_is_match(sequence, "ad") to be no
    set crossed to "{" + "{" + "a,b" + "},{" + "c,d" + "}" + "}"
    expect sys_glob_match.glob_compile(crossed).alternatives to be ["a", "b", "c", "d"]
    expect sys_glob_match.glob_is_match(crossed, "a") to be yes
    expect sys_glob_match.glob_is_match(crossed, "c") to be yes
    expect sys_glob_match.glob_is_match(crossed, "ac") to be no
    expect sys_glob_match.glob_is_match(crossed, "bd") to be no
    set escaped to "{" + "a," + "\\" + "{" + "b,c" + "\\" + "}" + "}"
    expect sys_glob_match.glob_is_match(escaped, "a") to be yes
    expect sys_glob_match.glob_is_match(escaped, "{" + "b") to be yes
    expect sys_glob_match.glob_is_match(escaped, "c" + "}") to be yes
    expect sys_glob_match.glob_is_match(escaped, "b") to be no
    expect sys_glob_match.glob_is_match(escaped, "{" + "b,c" + "}") to be no
end
test "hardening: bracket edge cases follow POSIX-style literal rules"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[]]", "]") to be yes
    expect sys_glob_match.glob_is_match("[]]", "a") to be no
    expect sys_glob_match.glob_is_match("[!]]", "]") to be no
    expect sys_glob_match.glob_is_match("[!]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[-]", "-") to be yes
    expect sys_glob_match.glob_is_match("[-]", "a") to be no
    expect sys_glob_match.glob_is_match("[a-]", "a") to be yes
    expect sys_glob_match.glob_is_match("[a-]", "-") to be yes
    expect sys_glob_match.glob_is_match("[a-]", "b") to be no
    expect sys_glob_match.glob_is_match("[-a]", "-") to be yes
    expect sys_glob_match.glob_is_match("[-a]", "a") to be yes
    expect sys_glob_match.glob_is_match("[a-b-c]", "a") to be yes
    expect sys_glob_match.glob_is_match("[a-b-c]", "b") to be yes
    expect sys_glob_match.glob_is_match("[a-b-c]", "c") to be yes
    expect sys_glob_match.glob_is_match("[a-b-c]", "-") to be yes
    expect sys_glob_match.glob_is_match("[a-b-c]", "d") to be no
    expect sys_glob_match.glob_is_match("[!a-b-c]", "d") to be yes
    expect sys_glob_match.glob_is_match("[!a-b-c]", "a") to be no
    expect sys_glob_match.glob_is_match("[!a-b-c]", "-") to be no
    expect sys_glob_match.glob_is_match("[^]]", "]") to be no
    expect sys_glob_match.glob_is_match("[^]]", "a") to be yes
    expect sys_glob_match.glob_is_match("[!]", "[!]") to be yes
    expect sys_glob_match.glob_is_match("[^]", "[^]") to be yes
    expect sys_glob_match.glob_is_match("[a-", "[a-") to be yes
    expect sys_glob_match.glob_is_match("[a-", "a") to be no
end
test "hardening: POSIX classes compose with ranges and negation"
    import sys_glob_match
    expect sys_glob_match.glob_to_regex("[[:digit:]a-z]") to be "\\A[[:digit:]a-z]\\z"
    expect sys_glob_match.glob_is_match("[[:digit:]a-z]", "7") to be yes
    expect sys_glob_match.glob_is_match("[[:digit:]a-z]", "g") to be yes
    expect sys_glob_match.glob_is_match("[[:digit:]a-z]", "-") to be no
    expect sys_glob_match.glob_to_regex("[[:alpha:]-]") to be "\\A[[:alpha:]\\-]\\z"
    expect sys_glob_match.glob_is_match("[[:alpha:]-]", "-") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]-]", "q") to be yes
    expect sys_glob_match.glob_is_match("[[:alpha:]-]", "5") to be no
    expect sys_glob_match.glob_to_regex("[-[:alpha:]]") to be "\\A[\\-[:alpha:]]\\z"
    expect sys_glob_match.glob_is_match("[-[:alpha:]]", "-") to be yes
    expect sys_glob_match.glob_to_regex("[![:alpha:][:digit:]]") to be "\\A[^[:alpha:][:digit:]]\\z"
    expect sys_glob_match.glob_is_match("[![:alpha:][:digit:]]", "_") to be yes
    expect sys_glob_match.glob_is_match("[![:alpha:][:digit:]]", "a") to be no
    expect sys_glob_match.glob_is_match("[![:alpha:][:digit:]]", "1") to be no
    expect sys_glob_match.glob_is_match("[[:space:][:punct:]]", " ") to be yes
    expect sys_glob_match.glob_is_match("[[:space:][:punct:]]", "!") to be yes
    expect sys_glob_match.glob_is_match("[[:space:][:punct:]]", "a") to be no
    set upper to "[[:ALPHA:]]"
    expect sys_glob_match.glob_is_pattern(upper) to be yes
    expect sys_glob_match.glob_is_match(upper, "A") to be no
    expect sys_glob_match.glob_is_match(upper, "a") to be no
    set long_name to "[[:alphanumeric:]]"
    expect sys_glob_match.glob_is_pattern(long_name) to be yes
    expect sys_glob_match.glob_is_match(long_name, "a") to be no
end
test "hardening: Unicode characters count as single characters"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("?", "é") to be yes
    expect sys_glob_match.glob_is_match("?", "éü") to be no
    expect sys_glob_match.glob_is_match("??", "éü") to be yes
    expect sys_glob_match.glob_is_match("*", "café") to be yes
    expect sys_glob_match.glob_is_match("[é-ë]", "ê") to be yes
    expect sys_glob_match.glob_is_match("[é-ë]", "ë") to be yes
    expect sys_glob_match.glob_is_match("[é-ë]", "e") to be no
    expect sys_glob_match.glob_is_match("src/?/main.rb", "src/é/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/?/main.rb", "src/éé/main.rb") to be no
    set literal to "café/" + "{" + "x" + "}" + ",*.?"
    set escaped to sys_glob_match.glob_escape(literal)
    expect sys_glob_match.glob_is_match(escaped, literal) to be yes
    expect sys_glob_match.glob_is_match(escaped, literal + "x") to be no
    expect sys_glob_match.glob_is_pattern(escaped) to be no
    set names to ["café.txt", "cafe.txt", "caf.txt", "café.rb"]
    expect sys_glob_match.glob_match_list("caf?.txt", names) to be ["café.txt", "cafe.txt"]
    expect sys_glob_match.glob_match_list("café.*", names) to be ["café.txt", "café.rb"]
end
test "hardening: compiled records normalize stale metadata fields"
    import sys_glob_match
    set reference to sys_glob_match.glob_compile("*.rb")
    set raw to {pattern: "*.rb", regex: reference.regex, path_mode: yes, alternatives: ["junk"], note: "ignored"}
    set normalized to sys_glob_match.glob_compile(raw)
    expect normalized.pattern to be "*.rb"
    expect normalized.regex to be reference.regex
    expect normalized.path_mode to be no
    expect normalized.alternatives to be ["*.rb"]
    expect sys_glob_match.glob_to_regex(raw) to be reference.regex
    expect sys_glob_match.glob_is_match(raw, "main.rb") to be yes
    expect sys_glob_match.glob_is_match(raw, "main.txt") to be no
    expect sys_glob_match.glob_is_pattern(raw) to be yes
    set bare to {pattern: "src/*.rb", note: "extra"}
    expect sys_glob_match.glob_compile(bare).regex to be sys_glob_match.glob_to_regex("src/*.rb")
    expect sys_glob_match.glob_compile(bare).path_mode to be yes
end
test "stress: escaped metacharacter soup round trips"
    import sys_glob_match
    set chunk to "a*b?c[d]" + "{" + "e,f" + "}" + "\\g|$^().+"
    set literal to ""
    for each i from 0 to 199
        set literal to literal + chunk
    end
    set escaped to sys_glob_match.glob_escape(literal)
    expect sys_glob_match.glob_is_match(escaped, literal) to be yes
    expect sys_glob_match.glob_is_match(escaped, literal + "x") to be no
    expect sys_glob_match.glob_is_pattern(escaped) to be no
    expect sys_glob_match.glob_is_match(escaped, literal + "?") to be no
end
test "hardening: malformed delimiter combinations are literal and consistent"
    import sys_glob_match
    set patterns to ["[!", "[^]", "[[:", "{" + "[(", "]}", "\\", "[a-", "[]", "[!]"]
    for each pattern in patterns
        set compiled to sys_glob_match.glob_compile(pattern)
        expect is_text(compiled.regex) to be yes
        expect compiled.regex to be sys_glob_match.glob_to_regex(pattern)
        expect sys_glob_match.glob_is_match(pattern, pattern) to be yes
    end
end
test "hardening: pattern detection agrees with matcher brace semantics"
    import sys_glob_match
    set single_literal to "a" + "{" + "b}" + "c"
    expect sys_glob_match.glob_is_pattern(single_literal) to be yes
    expect sys_glob_match.glob_is_match(single_literal, "abc") to be yes
    expect sys_glob_match.glob_is_match(single_literal, single_literal) to be no
    set single_group to "{" + "b" + "}"
    expect sys_glob_match.glob_is_pattern(single_group) to be yes
    expect sys_glob_match.glob_is_match(single_group, "b") to be yes
    expect sys_glob_match.glob_is_match(single_group, single_group) to be no
    set empty_group to "{" + "}"
    expect sys_glob_match.glob_is_pattern(empty_group) to be yes
    expect sys_glob_match.glob_is_match(empty_group, "") to be yes
    expect sys_glob_match.glob_is_match(empty_group, empty_group) to be no
    set escaped_comma to "{" + "a\\,b" + "}"
    expect sys_glob_match.glob_is_pattern(escaped_comma) to be yes
    expect sys_glob_match.glob_is_match(escaped_comma, "a,b") to be yes
    expect sys_glob_match.glob_is_match(escaped_comma, "a") to be no
    set wrapped_single to "{" + "{" + "a" + "}" + "}"
    expect sys_glob_match.glob_is_pattern(wrapped_single) to be yes
    expect sys_glob_match.glob_is_match(wrapped_single, "a") to be yes
    set trailing_unclosed to "{" + "a,b" + "}d" + "{" + "e"
    expect sys_glob_match.glob_is_pattern(trailing_unclosed) to be no
    expect sys_glob_match.glob_is_match(trailing_unclosed, trailing_unclosed) to be yes
    set wildcard_unclosed to "*" + "{" + "e"
    expect sys_glob_match.glob_is_pattern(wildcard_unclosed) to be yes
    expect sys_glob_match.glob_is_match(wildcard_unclosed, "xxx" + "{" + "e") to be yes
    set literal_closing to "a" + "}" + "b" + "{" + "c" + "}"
    expect sys_glob_match.glob_is_pattern(literal_closing) to be yes
    expect sys_glob_match.glob_is_match(literal_closing, "a}bc") to be yes
    set escaped_braces to "\\{" + "a,b\\}"
    expect sys_glob_match.glob_is_pattern(escaped_braces) to be no
    expect sys_glob_match.glob_is_match(escaped_braces, "{" + "a,b" + "}") to be yes
end
test "hardening: direct brace alternatives stay bounded by expansion work"
    import sys_glob_match
    set small to ""
    for each i from 0 to 255
        set small to small + "{" + "a" + "}"
    end
    set small_compiled to sys_glob_match.glob_compile(small)
    expect length(small_compiled.alternatives) to be 1
    expect length(small_compiled.alternatives[0]) to be 256
    expect sys_glob_match.glob_is_match(small_compiled, small_compiled.alternatives[0]) to be yes
    expect sys_glob_match.glob_is_match(small, small_compiled.alternatives[0] + "b") to be no
    set adversarial to ""
    for each i from 0 to 3999
        set adversarial to adversarial + "{" + "a" + "}"
    end
    set rejected to no
    try
        sys_glob_match.glob_compile(adversarial)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "work budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set wrapped to "{" + adversarial + "}"
    set rejected to no
    try
        sys_glob_match.glob_compile(wrapped)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "work budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set fallback_adversarial to ""
    for each i from 0 to 3999
        set fallback_adversarial to fallback_adversarial + "{" + "*" + "}"
    end
    set rejected to no
    try
        sys_glob_match.glob_is_match(fallback_adversarial, "x")
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "work budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set empty_adversarial to ""
    for each i from 0 to 3999
        set empty_adversarial to empty_adversarial + "{" + "}"
    end
    set rejected to no
    try
        sys_glob_match.glob_compile(empty_adversarial)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "work budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
test "hardening: dotfiles follow pure wildcard semantics"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("*.rb", ".hidden.rb") to be yes
    expect sys_glob_match.glob_is_match("?", ".") to be yes
    expect sys_glob_match.glob_is_match("src/*", "src/.env") to be yes
    expect sys_glob_match.glob_is_match("src/**", "src/.config/settings") to be yes
end
test "hardening: ambiguous list shapes keep documented reversal semantics"
    import sys_glob_match
    expect sys_glob_match.glob_match_list(["a.rb"], "*.rb") to be ["a.rb"]
    expect sys_glob_match.glob_match_list(["*.rb", "*.txt"], "a.rb") to be []
end

test "long subjects keep common multi-wildcard patterns within budget"
    import sys_glob_match
    set segment to ""
    for each i from 0 to 79
        set segment to segment + "a"
    end
    set deep_path to "dir/" + segment + "/main.rb"
    expect length(deep_path) > 64 to be yes
    expect sys_glob_match.glob_is_match("**/*.rb", deep_path) to be yes
    expect sys_glob_match.glob_is_match("**/*.rb", deep_path + ".txt") to be no
    expect sys_glob_match.glob_is_match("src/**/*.rb", "src/" + segment + "/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/*.rb", "src/lib/" + segment + "/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/*.rb", "other/" + segment + "/main.rb") to be no
    expect sys_glob_match.glob_is_match_path("**/*.rb", deep_path) to be yes
    expect sys_glob_match.glob_is_match_path("src/**/*.rb", "src/lib/" + segment + "/main.rb") to be yes
    set long_name to ""
    for each i from 0 to 95
        set long_name to long_name + "x"
    end
    set long_a_b to long_name + "a" + segment + "b"
    set long_b_a to long_name + "b" + segment + "a"
    expect length(long_a_b) > 64 to be yes
    expect sys_glob_match.glob_is_match("*a*b*", long_a_b) to be yes
    expect sys_glob_match.glob_is_match("*a*b*", long_b_a) to be no
    expect sys_glob_match.glob_match_list("*a*b*", [long_b_a, long_a_b]) to be [long_a_b]
end
test "adversarial long literals reject under match work budget"
    import sys_glob_match
    set literal_parts to []
    for each i from 0 to 4094
        append("literal_parts", "a")
    end
    set long_literal to text.join(literal_parts, "")
    set near_match to text.slice(long_literal, 0, 4094) + "z"
    set rejected to no
    try
        sys_glob_match.glob_is_match("a*" + long_literal, near_match)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob match exceeds the work budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match(long_literal + "*{x,y}", near_match)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob match exceeds the work budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match("*" + long_literal + "b", near_match)
    catch error of Runtime failure
        if contains(failure.message, "sys_glob_match: ") is yes and contains(failure.message, "glob match exceeds the work budget") is yes then
            set rejected to yes
        end
    end
    expect rejected to be yes
end
