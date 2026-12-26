// Edge-case hardening for review findings on sys_path_walk.
test "walk_entries rejects explicit null scope and filter options"
    import sys_path_walk
    set cases to [
        [{root: nothing}, "walk root must be text"],
        [{pattern: nothing}, "glob pattern must be text"],
        [{glob: nothing}, "glob pattern must be text"],
        [{extensions: nothing}, "extensions must be text or a list"],
        [{pattern: "*.rb", glob: nothing}, "glob pattern must be text"],
        [{pattern: "*.rb", glob: 5}, "glob pattern must be text"],
        [{glob: "*.rb", pattern: 5}, "glob pattern must be text"],
        [{pattern: "*.rb", glob: ["ok", 5]}, "glob pattern must be text"],
        [{pattern: "*.rb", glob: []}, "walk patterns must not be empty"],
        [{pattern: "*.rb", extensions: 5}, "extensions must be text or a list"]
    ]
    for each item in cases
        set message to ""
        try
            sys_path_walk.walk_entries(["src/a.rb"], item[0])
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "sys_path_walk: " + item[1]) to be yes
    end
end
test "brace expansion rejects expanded byte amplification"
    import sys_path_walk
    set literal to ""
    for each i from 0 to 119
        set literal to literal + "x"
    end
    set pattern to "{0,1,2,3,4,5,6,7,8,9}"
    for each i from 0 to 2
        set pattern to pattern + "{0,1,2,3,4,5,6,7,8,9}"
    end
    set pattern to pattern + literal
    set message to ""
    try
        sys_path_walk.glob_to_regex(pattern)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: brace expansion exceeds the") to be yes
    expect text.contains(message, "byte budget") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {root: "src", pattern: pattern})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "byte budget") to be yes
end
test "glob pattern length is bounded across all entry points"
    import sys_path_walk
    set long_pattern to ""
    for each i from 0 to 9000
        set long_pattern to long_pattern + "a"
    end
    set message to ""
    try
        sys_path_walk.glob_to_regex(long_pattern)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern exceeds the") to be yes
    set message to ""
    try
        sys_path_walk.glob_match(long_pattern, "a")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "byte limit") to be yes
    set message to ""
    try
        sys_path_walk.is_glob_pattern(long_pattern)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "byte limit") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {pattern: long_pattern})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "byte limit") to be yes
end
test "malformed classes and unclosed braces parse linearly"
    import sys_path_walk
    set brackets to ""
    for each i from 0 to 1999
        set brackets to brackets + "["
    end
    expect sys_path_walk.is_glob_pattern(brackets) to be yes
    expect sys_path_walk.glob_match(brackets, brackets) to be yes
    expect sys_path_walk.walk_entries([brackets], {pattern: brackets}) to be [brackets]
    set braces to "a"
    for each i from 0 to 499
        set braces to braces + "{"
    end
    expect sys_path_walk.is_glob_pattern(braces) to be no
    expect sys_path_walk.glob_match(braces, braces) to be yes
    expect sys_path_walk.walk_entries([braces], {pattern: braces}) to be [braces]
end
test "normalize_path handles deep canceling stacks without quadratic copying"
    import sys_path_walk
    set deep to "root"
    for each i from 0 to 1999
        set deep to deep + "/segment" + to_text(i)
    end
    set canceled to deep
    for each i from 0 to 1999
        set canceled to canceled + "/.."
    end
    expect sys_path_walk.normalize_path(canceled) to be "root"
    set upward to ""
    for each i from 0 to 1999
        set upward to upward + "../"
    end
    expect sys_path_walk.normalize_path(upward + "leaf") to be upward + "leaf"
    expect sys_path_walk.relative_to(canceled, "root") to be "."
end
test "walk_entries compiles brace patterns once and preserves glob semantics"
    import sys_path_walk
    set entries to []
    for each i from 0 to 199
        set entries to push(entries, "src/dir" + to_text(i % 10) + "/file" + to_text(i) + ".rb")
        set entries to push(entries, "src/dir" + to_text(i % 10) + "/file" + to_text(i) + ".txt")
        set entries to push(entries, "lib/dir" + to_text(i % 10) + "/file" + to_text(i) + ".rb")
    end
    set walked to sys_path_walk.walk_entries(entries, {pattern: "{src,lib}/**/file*.{rb,txt}", recursive: yes})
    expect length(walked) to be 600
    expect sys_path_walk.walk_entries(["src/a.rb", "src/b.txt", "src/lib/c.rb", "src/lib/d.md"], {root: "src", pattern: "**/[!d]*.[rt]*"}) to be ["a.rb", "b.txt", "lib/c.rb"]
    expect sys_path_walk.walk_entries(["src/a.rb", "src/b.txt"], {root: "src", pattern: "*.{rb,txt}"}) to be ["a.rb", "b.txt"]
end
test "walk_entries precompiled matcher handles escaped and malformed patterns"
    import sys_path_walk
    expect sys_path_walk.walk_entries(["src/[id].rb", "src/i.rb"], {root: "src", pattern: "\\[id\\].rb"}) to be ["[id].rb"]
    expect sys_path_walk.walk_entries(["src/[id].rb", "src/i.rb"], {root: "src", pattern: "[id].rb"}) to be ["i.rb"]
    expect sys_path_walk.walk_entries(["[abc"], {pattern: "[abc"}) to be ["[abc"]
    expect sys_path_walk.walk_entries(["a/b", "a/c"], {pattern: "a/?", recursive: yes}) to be ["a/b", "a/c"]
    expect sys_path_walk.walk_entries(["a/b/c", "ab/c"], {pattern: "a/*/c"}) to be ["a/b/c"]
end
test "walk_entries options-overload honors root option and precedence"
    import sys_path_walk
    set entries to ["src/a.rb", "other/b.rb", "src/sub/c.txt"]
    expect sys_path_walk.walk_entries(entries, "", {root: "src"}) to be ["a.rb", "sub/c.txt"]
    expect sys_path_walk.walk_entries(entries, "", {root: "src", pattern: "*.txt"}) to be ["sub/c.txt"]
    expect sys_path_walk.walk_entries(entries, "", {root: "src", glob: "*.rb"}) to be ["a.rb"]
    expect sys_path_walk.walk_entries(entries, nothing, {root: "src"}) to be ["a.rb", "sub/c.txt"]
    expect sys_path_walk.walk_entries(entries, "other", {root: "src"}) to be ["b.rb"]
end
test "walk_entries explicit dot root confines relative descendants"
    import sys_path_walk
    set entries to ["/etc/passwd", "../secret", "..", ".hidden/x", "ok.rb", "sub/nested.rb", "./also.rb"]
    expect sys_path_walk.walk_entries(entries, ".") to be [".hidden/x", "also.rb", "ok.rb", "sub/nested.rb"]
    expect sys_path_walk.walk_entries(entries, "./") to be [".hidden/x", "also.rb", "ok.rb", "sub/nested.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "."}) to be [".hidden/x", "also.rb", "ok.rb", "sub/nested.rb"]
    expect sys_path_walk.walk_entries(entries, "", {root: "."}) to be [".hidden/x", "also.rb", "ok.rb", "sub/nested.rb"]
    expect sys_path_walk.walk_entries(entries, {root: ".", include_hidden: no}) to be ["also.rb", "ok.rb", "sub/nested.rb"]
end
test "walk_entries adversarial wildcard patterns stay bounded"
    import sys_path_walk
    set pattern to ""
    for each i from 0 to 3999
        set pattern to pattern + "*a"
    end
    set a_run to ""
    for each i from 0 to 1999
        set a_run to a_run + "a"
    end
    expect sys_path_walk.walk_entries([a_run], {pattern: pattern}) to be []
    expect sys_path_walk.walk_entries([a_run], {pattern: pattern + "b"}) to be []
    set mixed to "**/"
    for each i from 0 to 99
        set mixed to mixed + "*a"
    end
    set subject to "x/"
    for each i from 0 to 119
        set subject to subject + "a"
    end
    expect sys_path_walk.walk_entries([subject], {pattern: mixed}) to be [subject]
    expect sys_path_walk.walk_entries(["x/a"], {pattern: mixed}) to be []
end
test "glob_match rejects reverse-order pattern matching and preserves role safety"
    import sys_path_walk
    expect sys_path_walk.glob_match("*.rb", "main.rb") to be yes
    expect sys_path_walk.glob_match("main.rb", "*.rb") to be no
    expect sys_path_walk.glob_match("a?", "ab") to be yes
    expect sys_path_walk.glob_match("ab", "a?") to be no
    expect sys_path_walk.glob_match("{a,b}", "a") to be yes
    expect sys_path_walk.glob_match("a", "{a,b}") to be no
end
test "walk_entries rejects all metacharacter-ambiguous positional roots"
    import sys_path_walk
    for each bad_root in ["*.rb", "a*b", "a?b", "[x]", "a{b,c}", "a\\[b"]
        set message to ""
        try
            sys_path_walk.walk_entries(["src/a.rb"], bad_root)
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "positional walk root must not contain glob metacharacters") to be yes
    end
    expect sys_path_walk.walk_entries(["a*b/c.rb", "zzz/c.rb"], {root: "a*b"}) to be ["c.rb"]
    expect sys_path_walk.walk_entries(["src/a.rb", "src/b.txt"], "src", "*.txt") to be ["b.txt"]
end
test "slash-only path classes compile to a never-matching regex"
    import sys_path_walk
    import regex
    expect sys_path_walk.glob_to_regex("[/]") to be "^[^\\s\\S]$"
    expect sys_path_walk.glob_to_regex("[//]") to be "^[^\\s\\S]$"
    expect sys_path_walk.glob_to_regex("[/-/]") to be "^[^\\s\\S]$"
    expect text.contains(sys_path_walk.glob_to_regex("[/]"), "--/") to be no
    expect regex.is_match("/", sys_path_walk.glob_to_regex("[/]")) to be no
    expect regex.is_match("a", sys_path_walk.glob_to_regex("[/]")) to be no
    expect sys_path_walk.glob_match("[/]", "/") to be no
    expect sys_path_walk.glob_match("[//]", "/") to be no
    expect sys_path_walk.glob_match("[/-/]", "/") to be no
    expect sys_path_walk.glob_to_regex("src/[a/]b") to be "^src/[a/--/]b$"
    expect regex.is_match("src/ab", sys_path_walk.glob_to_regex("src/[a/]b")) to be yes
    expect regex.is_match("src//b", sys_path_walk.glob_to_regex("src/[a/]b")) to be no
end
test "globstar directory boundaries hold in greedy and mixed NFA paths"
    import sys_path_walk
    expect sys_path_walk.glob_match("**/foo", "foo") to be yes
    expect sys_path_walk.glob_match("**/foo", "a/foo") to be yes
    expect sys_path_walk.glob_match("**/foo", "a/b/foo") to be yes
    expect sys_path_walk.glob_match("**/foo", "aXfoo") to be no
    expect sys_path_walk.glob_match("**/foo", "prefixfoo") to be no
    expect sys_path_walk.glob_match("**/f*o", "a/fXo") to be yes
    expect sys_path_walk.glob_match("**/f*o", "aXfoo") to be no
    expect sys_path_walk.glob_match("a/**/", "a/") to be yes
    expect sys_path_walk.glob_match("a/**/", "a/x/") to be yes
    expect sys_path_walk.glob_match("a/**/", "a/x") to be no
    expect sys_path_walk.glob_match("a/**/b", "a/b") to be yes
    expect sys_path_walk.glob_match("a/**/b", "a/x/y/b") to be yes
    expect sys_path_walk.glob_match("a/**/b", "aXb") to be no
    expect sys_path_walk.walk_entries(["aXfoo", "a/foo", "a/b/foo"], {pattern: "**/foo"}) to be ["a/b/foo", "a/foo"]
    expect sys_path_walk.walk_entries(["aXfoo", "a/foo"], {pattern: "**/f*o"}) to be ["a/foo"]
    expect sys_path_walk.walk_entries(["a/x", "a/b", "a"], {pattern: "a/**/"}) to be []
    expect sys_path_walk.walk_entries(["a/x", "a/b", "a"], {pattern: "a/**/*"}) to be ["a/b", "a/x"]
end
test "hostile glob_to_regex output stays linear in the regex consumer"
    import sys_path_walk
    import regex
    set pattern to ""
    for each i from 0 to 39
        set pattern to pattern + "*a"
    end
    set pattern to pattern + "b"
    set subject to ""
    for each i from 0 to 1999
        set subject to subject + "a"
    end
    set expression to sys_path_walk.glob_to_regex(pattern)
    expect regex.is_match(subject, expression) to be no
    expect regex.is_match(subject + "b", expression) to be yes
    expect sys_path_walk.glob_match(pattern, subject) to be no
    expect sys_path_walk.glob_match(pattern, subject + "b") to be yes
    set path_pattern to ""
    for each i from 0 to 99
        set path_pattern to path_pattern + "**/*a"
    end
    set path_subject to "x"
    for each i from 0 to 199
        set path_subject to path_subject + "/" + "a"
    end
    set path_subject to path_subject + "/z"
    set path_expression to sys_path_walk.glob_to_regex(path_pattern)
    expect regex.is_match(path_subject, path_expression) to be no
    expect sys_path_walk.glob_match(path_pattern, path_subject) to be no
end
test "walk_entries leading parent roots cannot escape by parent segments"
    import sys_path_walk
    set entries to ["../x", "../../etc", "../..", "..", "../foo/bar", "../a/../b"]
    expect sys_path_walk.walk_entries(entries, {root: ".."}) to be ["b", "foo/bar", "x"]
    expect sys_path_walk.walk_entries(entries, {root: "../."}) to be ["b", "foo/bar", "x"]
    expect sys_path_walk.walk_entries(entries, "..") to be ["b", "foo/bar", "x"]
    set deeper to ["../../x", "../../..", "../../../etc", "../../sub/y", "../.."]
    expect sys_path_walk.walk_entries(deeper, {root: "../.."}) to be ["sub/y", "x"]
    expect sys_path_walk.walk_entries(deeper, {root: "../../."}) to be ["sub/y", "x"]
    set under_parent to ["../a/b.rb", "../../a/c.rb", "../a2/d.rb", "../a"]
    expect sys_path_walk.walk_entries(under_parent, {root: "../a"}) to be ["b.rb"]
end
test "walk_entries validates positional roots even with a third argument"
    import sys_path_walk
    for each bad_root in ["*.rb", "a*b", "a?b", "[x]", "a{b,c}", "a\\[b"]
        set message to ""
        try
            sys_path_walk.walk_entries(["src/a.rb"], bad_root, {pattern: "*.rb"})
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "positional walk root must not contain glob metacharacters") to be yes
        set message to ""
        try
            sys_path_walk.walk_entries(["src/a.rb"], bad_root, {root: "src"})
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "positional walk root must not contain glob metacharacters") to be yes
    end
    expect sys_path_walk.walk_entries(["src/a.rb", "src/b.txt"], "src", {pattern: "*.txt"}) to be ["b.txt"]
end
test "walk_entries rejects an empty pattern list"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {pattern: []})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], "", [])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns must not be empty") to be yes
end
test "glob_match and walk_entries cap hostile subject and entry sizes"
    import sys_path_walk
    set big to "a"
    for each i from 0 to 16
        set big to big + big
    end
    set message to ""
    try
        sys_path_walk.glob_match("*", big)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match second argument exceeds the 65536 byte limit") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["ok.rb", big], {pattern: "*"})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path exceeds the 65536 byte limit") to be yes
    set at_limit to text.slice(big, 0, 65536)
    expect sys_path_walk.glob_match("*", at_limit) to be yes
end
test "glob_match and walk_entries enforce the match work budget"
    import sys_path_walk
    set slow_pattern to "**/"
    for each i from 0 to 999
        set slow_pattern to slow_pattern + "*a"
    end
    set a_run to "a"
    for each i from 0 to 12
        set a_run to a_run + a_run
    end
    set slow_subject to "x/" + text.slice(a_run, 0, 5000)
    set message to ""
    try
        sys_path_walk.glob_match(slow_pattern, slow_subject)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries([slow_subject], {pattern: slow_pattern})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "walk_entries leading dotdot roots never escape scope"
    import sys_path_walk
    expect sys_path_walk.walk_entries(["../.."], {root: ".."}) to be []
    expect sys_path_walk.walk_entries(["../../etc"], {root: ".."}) to be []
    expect sys_path_walk.walk_entries(["../../.."], {root: "../.."}) to be []
    expect sys_path_walk.walk_entries(["../.."], {root: "../."}) to be []
    expect sys_path_walk.walk_entries(["../foo"], {root: ".."}) to be ["foo"]
    expect sys_path_walk.walk_entries(["../foo/bar"], {root: ".."}) to be ["foo/bar"]
    expect sys_path_walk.walk_entries(["..", "../.", "../foo"], {root: "..", include_hidden: yes}) to be ["foo"]
end
test "walk_entries leading dotdot roots confine to descendants only"
    import sys_path_walk
    expect sys_path_walk.walk_entries(["../..", "../../..", "../../../etc", "../ok", "../ok/sub"], {root: ".."}) to be ["ok", "ok/sub"]
    expect sys_path_walk.walk_entries(["../../..", "../../../etc", "../../ok", "../../ok/sub"], {root: "../.."}) to be ["ok", "ok/sub"]
    expect sys_path_walk.walk_entries(["../..", "../../x", "../ok"], {root: "../."}) to be ["ok"]
    expect sys_path_walk.walk_entries(["../.."], "..") to be []
    expect sys_path_walk.walk_entries(["../../etc"], "..") to be []
    expect sys_path_walk.walk_entries(["../.."], {root: "..", relative: no}) to be []
    expect sys_path_walk.walk_entries(["../foo"], {root: "..", relative: no}) to be ["../foo"]
    expect sys_path_walk.walk_entries(["../../etc"], "../..") to be ["etc"]
end
test "walk_entries leading dotdot roots honor every option and segment boundary"
    import sys_path_walk
    set entries to ["../ab/x", "../a/y", "../a", "../a/../ab/z", "../../a/q", "../a/.hidden", "../a/sub/deep.rb", "/a/y", "a/y"]
    expect sys_path_walk.walk_entries(entries, {root: "../a"}) to be [".hidden", "sub/deep.rb", "y"]
    expect sys_path_walk.walk_entries(entries, {root: "../a/."}) to be [".hidden", "sub/deep.rb", "y"]
    expect sys_path_walk.walk_entries(entries, "", {root: "../a"}) to be [".hidden", "sub/deep.rb", "y"]
    expect sys_path_walk.walk_entries(entries, {root: "../a", include_hidden: no}) to be ["sub/deep.rb", "y"]
    expect sys_path_walk.walk_entries(entries, {root: "../a", recursive: no}) to be [".hidden", "y"]
    expect sys_path_walk.walk_entries(entries, {root: "../a", pattern: "*.rb"}) to be ["sub/deep.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "../a", extensions: "rb"}) to be ["sub/deep.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "../a", relative: no}) to be ["../a/.hidden", "../a/sub/deep.rb", "../a/y"]
    expect sys_path_walk.walk_entries(entries, "../a", "sub/*.rb") to be ["sub/deep.rb"]
end
test "walk_entries deeper leading dotdot roots reject parent climbs"
    import sys_path_walk
    set entries to ["../../x", "../../../etc", "../../../..", "../../ab/y", "../../a/../../etc", "../../a/b.rb", "../../../a/z", "../../../..//etc"]
    expect sys_path_walk.walk_entries(entries, {root: "../.."}) to be ["a/b.rb", "ab/y", "x"]
    expect sys_path_walk.walk_entries(entries, {root: "../../."}) to be ["a/b.rb", "ab/y", "x"]
    expect sys_path_walk.walk_entries(entries, "../..", {pattern: "*.rb"}) to be ["a/b.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "../..", relative: no}) to be ["../../a/b.rb", "../../ab/y", "../../x"]
    set scoped to ["../..", "../../..", "../../../etc", "../../ok", "../../ok/sub", "../../.hidden"]
    expect sys_path_walk.walk_entries(scoped, {root: "../..", include_hidden: no}) to be ["ok", "ok/sub"]
end
test "walk_entries rejects metacharacter positional roots in all overloads"
    import sys_path_walk
    for each bad_root in ["*.rb", "a*b", "a?b", "[x]", "a{b,c}"]
        set message to ""
        try
            sys_path_walk.walk_entries(["src/a.rb"], bad_root, "*.rb")
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "positional walk root must not contain glob metacharacters") to be yes
        set message to ""
        try
            sys_path_walk.walk_entries(["src/a.rb"], bad_root, {glob: "*.rb"})
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "positional walk root must not contain glob metacharacters") to be yes
    end
    expect sys_path_walk.walk_entries(["src/a.rb", "src/b.txt"], "src", {glob: "*.txt"}) to be ["b.txt"]
end
test "walk_entries rejects empty pattern lists across option aliases"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {glob: []})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], nothing, [])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], "src", [])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns must not be empty") to be yes
end
test "entry byte cap boundary admits the exact limit and rejects one byte more"
    import sys_path_walk
    set filler to "a"
    for each i from 0 to 16
        set filler to filler + filler
    end
    set at_limit to text.slice(filler, 0, 65536)
    expect sys_path_walk.walk_entries([at_limit], {pattern: "*"}) to be [at_limit]
    set too_long to at_limit + "a"
    set message to ""
    try
        sys_path_walk.walk_entries(["ok.rb", too_long], {pattern: "*.rb"})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path exceeds the 65536 byte limit") to be yes
    set message to ""
    try
        sys_path_walk.glob_match("*", too_long)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match second argument exceeds the 65536 byte limit") to be yes
end
test "walk_entries enforces the match work budget across all entries"
    import sys_path_walk
    set pattern to "**/"
    for each i from 0 to 99
        set pattern to pattern + "*a"
    end
    set a_run to "a"
    for each i from 0 to 11
        set a_run to a_run + a_run
    end
    // Each entry alone is below the budget, but accumulated call work is bounded.
    set subject to "x/" + text.slice(a_run, 0, 3000)
    set message to ""
    try
        sys_path_walk.walk_entries([subject, subject, subject], {pattern: pattern})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: ") to be yes
    expect text.contains(message, "1000000 work budget") to be yes
end
test "walk_entries validates shadowed alias and option values independently"
    import sys_path_walk
    expect sys_path_walk.walk_entries(["src/a.rb"], {pattern: "*.rb", glob: "*.txt"}) to be ["src/a.rb"]
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {pattern: "*.rb", glob: 5})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {glob: "*.rb", pattern: ["ok", 5]})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {pattern: "*.rb", glob: ["*.rb", 5]})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {pattern: "*.rb", glob: []})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a.rb"], {pattern: "*.rb", extensions: 5})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions must be text or a list") to be yes
end
test "oversized multibyte inputs are rejected without unbounded preallocation"
    import sys_path_walk
    set multibyte to "é"
    for each i from 0 to 14
        set multibyte to multibyte + multibyte
    end
    set multibyte to multibyte + "é"
    set message to ""
    try
        sys_path_walk.glob_match("*", multibyte)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match second argument exceeds the 65536 byte limit") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["ok.rb", multibyte], {pattern: "*.rb"})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path exceeds the 65536 byte limit") to be yes
    set multibyte_pattern to "é"
    for each i from 0 to 11
        set multibyte_pattern to multibyte_pattern + multibyte_pattern
    end
    set multibyte_pattern to multibyte_pattern + "é"
    set message to ""
    try
        sys_path_walk.glob_match(multibyte_pattern, "x")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match first argument exceeds the 8192 byte limit") to be yes
    set message to ""
    try
        sys_path_walk.glob_to_regex(multibyte_pattern)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern exceeds the 8192 byte limit") to be yes
    set huge_source to "a"
    for each i from 0 to 16
        set huge_source to huge_source + huge_source
    end
    set huge to text.slice(huge_source, 0, 65537)
    set message to ""
    try
        sys_path_walk.glob_match("*", huge)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match second argument exceeds the 65536 byte limit") to be yes
end
test "walk_entries enforces entry count and cumulative byte budgets"
    import sys_path_walk
    set entries to []
    for each i from 0 to 4095
        set entries to push(entries, "a.rb")
    end
    expect sys_path_walk.walk_entries(entries, {root: "."}) to be ["a.rb"]
    set entries to push(entries, "b.rb")
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {root: "."})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk entries exceed the 4096 entry limit") to be yes
    set big to "a"
    for each i from 0 to 16
        set big to big + big
    end
    set at_limit to text.slice(big, 0, 65536)
    set sixteen to []
    for each i from 0 to 15
        set sixteen to push(sixteen, at_limit)
    end
    expect sys_path_walk.walk_entries(sixteen) to be [at_limit]
    set seventeen to push(sixteen, at_limit)
    set message to ""
    try
        sys_path_walk.walk_entries(seventeen)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk entries exceed the 1048576 cumulative byte limit") to be yes
end
test "character class matching charges the work budget"
    import sys_path_walk
    set class_source to "z"
    for each i from 0 to 12
        set class_source to class_source + class_source
    end
    set class_body to text.slice(class_source, 0, 8178)
    set pattern to "*[" + class_body + "]"
    set subject to ""
    for each i from 0 to 299
        set subject to subject + "a"
    end
    set message to ""
    try
        sys_path_walk.glob_match(pattern, subject)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "glob_to_regex anchors strictly at both ends"
    import sys_path_walk
    import regex
    set expression to sys_path_walk.glob_to_regex("*.rb")
    expect regex.is_match("main.rb", expression) to be yes
    expect regex.is_match("xmain.rb", expression) to be yes
    expect regex.is_match("main.rb.bak", expression) to be no
    expect regex.is_match("main.rb" + "\n", expression) to be no
    set literal_expression to sys_path_walk.glob_to_regex("main.rb")
    expect regex.is_match("main.rb", literal_expression) to be yes
    expect regex.is_match("xmain.rb", literal_expression) to be no
    expect regex.is_match("main.rb.bak", literal_expression) to be no
    expect regex.is_match("\n" + "main.rb", literal_expression) to be no
    expect regex.is_match("main.rb" + "\n", literal_expression) to be no
    expect regex.is_match("main.r", literal_expression) to be no
end
test "walk_entries enforces aggregate expanded-byte budget across patterns"
    import sys_path_walk
    set class_chunk to ""
    for each i from 0 to 13
        set class_chunk to class_chunk + "[a-z]"
    end
    set unit to "{" + class_chunk + "," + class_chunk + "}"
    set pattern to ""
    for each i from 0 to 7
        set pattern to pattern + unit
    end
    expect sys_path_walk.walk_entries(["src/a"], {pattern: [pattern]}) to be []
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a"], {pattern: [pattern, pattern, pattern, pattern]})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns exceed the 524288 expanded byte limit") to be yes
end
test "walk_entries enforces aggregate token budget across patterns"
    import sys_path_walk
    set chunk to ""
    for each i from 0 to 99
        set chunk to chunk + "x"
    end
    set unit to "{" + chunk + "," + chunk + "}"
    set pattern to ""
    for each i from 0 to 7
        set pattern to pattern + unit
    end
    expect sys_path_walk.walk_entries(["src/a"], {pattern: [pattern]}) to be []
    set message to ""
    try
        sys_path_walk.walk_entries(["src/a"], {pattern: [pattern, pattern]})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk patterns exceed the 262144 token limit") to be yes
end
test "walk_entries without a root rejects absolute and escaping paths"
    import sys_path_walk
    expect sys_path_walk.walk_entries(["/etc/passwd", "../secret", "ok.rb"]) to be ["ok.rb"]
    expect sys_path_walk.walk_entries(["a/../../b", "..", ".", "sub/c.rb"], {pattern: "*"}) to be ["sub/c.rb"]
    expect sys_path_walk.walk_entries(["../a", "/b", "a/../c"], {pattern: "*.rb"}) to be []
end
test "positional roots are validated without the glob-pattern size cap"
    import sys_path_walk
    set long_root to ""
    for each i from 0 to 8999
        set long_root to long_root + "a"
    end
    set long_root to long_root + "/sub"
    expect sys_path_walk.walk_entries([long_root + "/file.rb"], long_root) to be ["file.rb"]
    set boundary_root to "a"
    for each i from 0 to 15
        set boundary_root to boundary_root + boundary_root
    end
    expect length(boundary_root) to be 65536
    expect sys_path_walk.walk_entries([boundary_root], boundary_root) to be []
    set over_root to boundary_root + "a"
    set message to ""
    try
        sys_path_walk.walk_entries(["file.rb"], over_root)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk root exceeds the 65536 byte limit") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["file.rb"], long_root + "*")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "positional walk root must not contain glob metacharacters") to be yes
end
test "walk_entries normalizes trailing-slash directory entries and skips them for extensions"
    import sys_path_walk
    set entries to ["src/dir.rb/", "src/dir.rb", "src/file.rb", "src/sub/", "src/nested/a.txt"]
    expect sys_path_walk.walk_entries(entries, "src") to be ["dir.rb", "file.rb", "nested/a.txt", "sub"]
    expect sys_path_walk.walk_entries(entries, {root: "src", extensions: "rb"}) to be ["dir.rb", "file.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src", extensions: "txt"}) to be ["nested/a.txt"]
    expect sys_path_walk.walk_entries(["src/sub/"], {root: "src", recursive: no}) to be ["sub"]
    expect sys_path_walk.walk_entries(["src/dir.rb/"], "src") to be ["dir.rb"]
end
test "path helpers and filter_ext enforce input budgets"
    import sys_path_walk
    set at_limit to "a"
    for each i from 0 to 15
        set at_limit to at_limit + at_limit
    end
    set over_limit to at_limit + "a"
    for each item in ["normalize_path", "basename", "dirname"]
        set message to ""
        try
            if item is "normalize_path" then
                sys_path_walk.normalize_path(over_limit)
            else if item is "basename" then
                sys_path_walk.basename(over_limit)
            else
                sys_path_walk.dirname(over_limit)
            end
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "sys_path_walk: path exceeds the 65536 byte limit") to be yes
    end
    expect sys_path_walk.normalize_path(at_limit) to be at_limit
    set message to ""
    try
        sys_path_walk.relative_to(over_limit, "/a")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path exceeds the 65536 byte limit") to be yes
    set message to ""
    try
        sys_path_walk.relative_to("/a", over_limit)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: base path exceeds the 65536 byte limit") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext([over_limit], "rb")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path exceeds the 65536 byte limit") to be yes
    set many_entries to []
    for each i from 0 to 4096
        set many_entries to push(many_entries, "a.rb")
    end
    set message to ""
    try
        sys_path_walk.filter_ext(many_entries, "rb")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entries exceed the 4096 entry limit") to be yes
    set sixteen to []
    for each i from 0 to 15
        set sixteen to push(sixteen, at_limit)
    end
    set seventeen to push(sixteen, at_limit)
    set message to ""
    try
        sys_path_walk.filter_ext(seventeen, "rb")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entries exceed the 1048576 cumulative byte limit") to be yes
    set extension_chunk to ""
    for each i from 0 to 1023
        set extension_chunk to extension_chunk + "a"
    end
    set extension_list to []
    for each i from 0 to 64
        set extension_list to push(extension_list, extension_chunk)
    end
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], extension_list)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions exceed the 65536 byte limit") to be yes
end
test "glob_to_regex caps pathological output and stays linear for wildcard chains"
    import sys_path_walk
    import regex
    set dot_chunk_a to "..."
    set dot_chunk_a to dot_chunk_a + "...."
    set dot_chunk_b to "..."
    set dot_chunk_b to dot_chunk_b + "..."
    set group_a to "{" + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "," + dot_chunk_a + "}"
    set group_b to "{" + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "," + dot_chunk_b + "}"
    set hostile_output to group_a + group_a + group_b + group_b
    set message to ""
    try
        sys_path_walk.glob_to_regex(hostile_output)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: compiled glob regex exceeds the 524288 byte limit") to be yes
    set chain to ""
    for each i from 0 to 999
        set chain to chain + "*a"
    end
    set expression to sys_path_walk.glob_to_regex(chain + "b")
    expect length(expression) < 20000 to be yes
    set subject to ""
    for each i from 0 to 1499
        set subject to subject + "a"
    end
    expect regex.is_match(subject + "b", expression) to be yes
    expect regex.is_match(subject, expression) to be no
    expect sys_path_walk.glob_match(chain + "b", subject + "b") to be yes
    expect sys_path_walk.glob_match(chain + "b", subject) to be no
end
test "walk path scoping pre-splits roots and budgets containment work"
    import sys_path_walk
    set root_pad to "a"
    for each i from 0 to 15
        set root_pad to root_pad + root_pad
    end
    set root to text.slice(root_pad, 0, 50000)
    set short_entries to []
    for each i from 0 to 4095
        set short_entries to push(short_entries, "x.rb")
    end
    expect sys_path_walk.walk_entries(short_entries, {root: root}) to be []
    set entry to root + "/x"
    set many_entries to []
    for each i from 0 to 19
        set many_entries to push(many_entries, entry)
    end
    set message to ""
    try
        sys_path_walk.walk_entries(many_entries, {root: root})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
end
test "filter_ext and walk_entries budget extension matching work"
    import sys_path_walk
    set extension_chunk to ""
    for each i from 0 to 1023
        set extension_chunk to extension_chunk + "a"
    end
    set extension_list to []
    for each i from 0 to 63
        set extension_list to push(extension_list, extension_chunk)
    end
    set entries to []
    for each i from 0 to 69
        set entries to push(entries, "a.rb")
    end
    set message to ""
    try
        sys_path_walk.filter_ext(entries, extension_list)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {root: ".", extensions: extension_list})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
end
test "empty brace alternatives charge match work in walks"
    import sys_path_walk
    set commas to ","
    for each i from 0 to 12
        set commas to commas + commas
    end
    set commas to text.slice(commas, 0, 1022)
    set pattern to "{" + commas + "}"
    set entries to ["a", "a"]
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {pattern: pattern})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "empty walk pattern lists charge per-matcher work"
    import sys_path_walk
    set patterns to []
    for each i from 0 to 1023
        set patterns to push(patterns, "")
    end
    set entries to ["a", "a", "a", "a"]
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {pattern: patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "empty alternatives remain semantically correct when within budget"
    import sys_path_walk
    expect sys_path_walk.glob_match("", "") to be yes
    expect sys_path_walk.glob_match("", "a") to be no
    expect sys_path_walk.glob_match("{,}", "") to be yes
    expect sys_path_walk.glob_match("{,}", "a") to be no
    expect sys_path_walk.glob_match("{,a}", "") to be yes
    expect sys_path_walk.glob_match("{,a}", "a") to be yes
    expect sys_path_walk.glob_match("{,a}", "b") to be no
    expect sys_path_walk.walk_entries(["", "a", "b"], {pattern: ""}) to be []
    expect sys_path_walk.walk_entries(["a", "b"], {pattern: ["", "a"]}) to be ["a"]
end
test "extension matching preserves results while using precomputed metadata"
    import sys_path_walk
    expect sys_path_walk.filter_ext(["A.RB", "b.TXT", "c.tar.gz", "d/", ".hidden.rb"], ["rb", "TAR.GZ", ".txt"]) to be ["A.RB", "b.TXT", "c.tar.gz", ".hidden.rb"]
    expect sys_path_walk.walk_entries(["src/A.RB", "src/b.TXT", "src/c.tar.gz", "src/dir/"], {root: "src", extensions: ["rb", "tar.gz"]}) to be ["A.RB", "c.tar.gz"]
end
test "glob_match directly budgets empty brace alternatives"
    import sys_path_walk
    set commas to ","
    for each i from 0 to 12
        set commas to commas + commas
    end
    set commas to text.slice(commas, 0, 1022)
    set pattern to "{" + commas + "}"
    set message to ""
    try
        sys_path_walk.glob_match(pattern, "a")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "walk path scoping preserves normalized entry semantics across roots"
    import sys_path_walk
    set entries to ["src/./a.rb", "src/sub/../b.rb", "src/.hidden/c.rb", "other/d.rb", "src/../escape.rb", "/src/abs.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src"}) to be [".hidden/c.rb", "a.rb", "b.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src", include_hidden: no}) to be ["a.rb", "b.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src/./sub/.."}) to be [".hidden/c.rb", "a.rb", "b.rb"]
    expect sys_path_walk.walk_entries(["/src/a.rb", "/src/sub/b.rb", "/other/c.rb"], {root: "/"}) to be ["other/c.rb", "src/a.rb", "src/sub/b.rb"]
    expect sys_path_walk.walk_entries(["src/a.rb", "src/sub/b.rb"], {root: "/"}) to be []
end

test "long root with many unrelated short entries stays within path scope budget"
    import sys_path_walk
    set root_pad to "a"
    for each i from 0 to 15
        set root_pad to root_pad + root_pad
    end
    set root to text.slice(root_pad, 0, 50000)
    set entries to []
    for each i from 0 to 4095
        set entries to push(entries, "x" + to_text(i) + ".rb")
    end
    expect sys_path_walk.walk_entries(entries, {root: root}) to be []
    expect sys_path_walk.walk_entries(entries, {root: root, pattern: "*.rb"}) to be []
end
test "empty token alternatives in mixed patterns charge work per invocation"
    import sys_path_walk
    set patterns to []
    for each i from 0 to 511
        set patterns to push(patterns, "")
        set patterns to push(patterns, "nomatch")
    end
    set entries to []
    for each i from 0 to 7
        set entries to push(entries, "a")
    end
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {pattern: patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: ") to be yes
    expect text.contains(message, "1000000 work budget") to be yes
end
test "single empty pattern does not bypass walk work budget across many entries"
    import sys_path_walk
    set entries to []
    for each i from 0 to 4095
        set entries to push(entries, "a")
    end
    // 4096 entries * (1 per matcher + zero-token invocation charges) exceeds 1M budget.
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {pattern: ""})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end

test "path scoping charges work and rejects hostile root-entry comparisons"
    import sys_path_walk
    set root_pad to "a"
    for each i from 0 to 15
        set root_pad to root_pad + root_pad
    end
    set root to text.slice(root_pad, 0, 60000)
    // Many short unrelated entries should be rejected cheaply (length/prefix) without splitting root per entry.
    set short_entries to []
    for each i from 0 to 4095
        set short_entries to push(short_entries, "f" + to_text(i))
    end
    expect sys_path_walk.walk_entries(short_entries, {root: root}) to be []
    // Entries that share prefix force bounded comparison work and must trip scope budget.
    set prefixed to []
    for each i from 0 to 63
        set prefixed to push(prefixed, root + "/x" + to_text(i))
    end
    set message to ""
    try
        sys_path_walk.walk_entries(prefixed, {root: root})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
end
test "extension matching budgets repeated extension checks per entry"
    import sys_path_walk
    set extensions to []
    for each i from 0 to 1023
        set extensions to push(extensions, "nope" + to_text(i))
    end
    // 1024 entries * 1024 extensions * per-check cost exceeds extension work budget.
    set entries to []
    for each i from 0 to 1023
        set entries to push(entries, "dir/file" + to_text(i) + ".rb")
    end
    set message to ""
    try
        sys_path_walk.filter_ext(entries, extensions)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {root: ".", extensions: extensions})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
end
test "empty alternative tokens cannot bypass match work accounting"
    import sys_path_walk
    // Many empty alternatives in one pattern: each alternative must be charged.
    set alts to []
    for each i from 0 to 4095
        set alts to push(alts, "")
    end
    // Build brace pattern with many empty alternatives: {,,,,...}
    set commas to ""
    for each i from 0 to 2047
        set commas to commas + ","
    end
    set pattern to "{" + commas + "}"
    set message to ""
    try
        sys_path_walk.glob_match(pattern, "subject")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
    // Walk pattern list of empty patterns also charged per matcher invocation.
    set patterns to []
    for each i from 0 to 1023
        set patterns to push(patterns, "")
    end
    set message to ""
    try
        sys_path_walk.walk_entries(["a", "b", "c", "d", "e"], {pattern: patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "path scoping charges work and rejects hostile repeated root scans"
    import sys_path_walk
    // Build a deep root and many entries that force prefix/segment scoping work.
    set seg to "abcdefghij"
    set root to "r"
    for each i from 0 to 199
        set root to root + "/" + seg + to_text(i)
    end
    set entries to []
    for each i from 0 to 4095
        set entries to push(entries, root + "/file" + to_text(i) + ".rb")
    end
    // This should either succeed within budget or fail with path scoping budget;
    // it must NOT silently do unbounded work. We assert it completes (pass or scoped budget).
    set message to ""
    set ok to no
    try
        set out to sys_path_walk.walk_entries(entries, {root: root, pattern: "*.rb"})
        // if it succeeds, result should be the relative basenames
        expect length(out) to be 4096
        set ok to yes
    catch error of Runtime
        set message to to_text(error)
        expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
        set ok to yes
    end
    expect ok to be yes
end
test "path scoping rejects unrelated short entries under huge root without quadratic work"
    import sys_path_walk
    set seg to "abcdefghij"
    set root to "r"
    for each i from 0 to 199
        set root to root + "/" + seg + to_text(i)
    end
    // Many short unrelated entries should be rejected cheaply (length/prefix guard), not budget-exhausted.
    set entries to []
    for each i from 0 to 4095
        set entries to push(entries, "x/file" + to_text(i) + ".rb")
    end
    set out to sys_path_walk.walk_entries(entries, {root: root, pattern: "*.rb"})
    expect length(out) to be 0
end
test "glob_match charges work for empty alternatives and rejects hostile empty-alternative floods"
    import sys_path_walk
    set pieces to []
    for each i from 0 to 600
        set pieces to push(pieces, "")
    end
    set pattern to "{" + join(pieces, ",") + "}"
    set message to ""
    try
        sys_path_walk.glob_match(pattern, "subject")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
    expect sys_path_walk.glob_match("", "") to be yes
    expect sys_path_walk.glob_match("", "a") to be no
end
test "walk_entries charges work for empty pattern alternatives and empty pattern lists"
    import sys_path_walk
    set pieces to []
    for each i from 0 to 600
        set pieces to push(pieces, "")
    end
    set pattern to "{" + join(pieces, ",") + "}"
    set message to ""
    try
        sys_path_walk.walk_entries(["a/b.txt"], {root: "a", pattern: pattern})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes

    set patterns to []
    for each i from 0 to 1023
        set patterns to push(patterns, "")
    end
    set message to ""
    try
        sys_path_walk.walk_entries(["a/b.txt"], {root: "a", pattern: patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "walk_entries budgets path scoping work for hostile long roots"
    import sys_path_walk
    set root to ""
    for each i from 0 to 5000
        set root to root + "a"
    end
    set root_prefix to root + "/"
    set entries to []
    for each i from 0 to 260
        set entries to push(entries, root_prefix + "f" + to_text(i) + ".rb")
    end
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {root: root, pattern: "*.rb"})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
end
test "filter_ext and walk_entries budget hostile extension matching work"
    import sys_path_walk
    set extensions to []
    for each i from 0 to 1023
        set extensions to push(extensions, "zzzz" + to_text(i))
    end
    set entries to []
    for each i from 0 to 4095
        set entries to push(entries, "dir/longfilename_longfilename_longfilename_" + to_text(i) + ".txt")
    end
    set message to ""
    try
        sys_path_walk.filter_ext(entries, extensions)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes

    set message to ""
    try
        sys_path_walk.walk_entries(entries, {root: "dir", extensions: extensions})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
end
test "path scoping budgets special slash and dot roots"
    import sys_path_walk
    set chunk to "a"
    for each i from 0 to 15
        set chunk to chunk + chunk
    end
    set entry_base to text.slice(chunk, 0, 40000)
    set dot_entries to []
    set slash_entries to []
    for each i from 0 to 25
        set dot_entries to push(dot_entries, entry_base)
        set slash_entries to push(slash_entries, "/" + entry_base)
    end
    set message to ""
    try
        sys_path_walk.walk_entries(dot_entries, {root: "."})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(slash_entries, {root: "/"})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
end
test "empty-token alternatives charge long subjects before length shortcut"
    import sys_path_walk
    set subject to text.slice("bbbb", 0, 1)
    for each i from 0 to 15
        set subject to subject + subject
    end
    set subject to text.slice(subject, 0, 60000)
    set alts to []
    for each i from 0 to 11
        set alts to push(alts, "")
    end
    set pattern to "{" + join(alts, ",") + "}"
    set message to ""
    try
        sys_path_walk.glob_match(pattern, subject)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end
test "extension matching precomputes metadata and bounds suffix work"
    import sys_path_walk
    set extensions to []
    for each i from 0 to 63
        set extensions to push(extensions, "tar.gz")
        set extensions to push(extensions, "rb")
    end
    set entries to []
    for each i from 0 to 511
        set entries to push(entries, "dir/sub/file" + to_text(i) + ".tar.gz")
    end
    set matched to sys_path_walk.filter_ext(entries, extensions)
    expect length(matched) to be 512
    expect sys_path_walk.filter_ext(["dir/", "dir/.hidden", "dir/a.", "dir/b.rb"], ["rb", "*"]) to be ["dir/b.rb"]
    set message to ""
    try
        set entries to []
        set extensions to []
        for each i from 0 to 1023
            set extensions to push(extensions, "longextension" + to_text(i))
        end
        for each i from 0 to 511
            set entries to push(entries, "dir/" + to_text(i) + ".rb")
        end
        sys_path_walk.filter_ext(entries, extensions)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
end

test "adversarial extension CPU amplification is budgeted"
    import sys_path_walk
    set extensions to []
    for each i from 0 to 1023
        set extensions to push(extensions, "zzzz" + to_text(i))
    end
    set entries to []
    for each i from 0 to 4095
        set entries to push(entries, "dir/subdir/longfilename_" + to_text(i) + ".tar.gz")
    end
    set message to ""
    try
        sys_path_walk.filter_ext(entries, extensions)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(entries, {root: "dir", extensions: extensions})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension matching exceeds the 4194304 work budget") to be yes
end

test "zero-token empty alternatives cannot bypass walk match accounting"
    import sys_path_walk
    set commas to ""
    for each i from 0 to 1999
        set commas to commas + ","
    end
    set pattern to "{" + commas + "}"
    set message to ""
    try
        sys_path_walk.walk_entries(["a.txt", "b.txt", "c.txt"], {pattern: pattern})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
    set patterns to []
    for each i from 0 to 1023
        set patterns to push(patterns, "")
    end
    set message to ""
    try
        sys_path_walk.walk_entries(["a.txt", "b.txt", "c.txt"], {pattern: patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end

test "equal-length hostile root entries reject without path scoping blowup"
    import sys_path_walk
    set root_pad to "a"
    for each i from 0 to 15
        set root_pad to root_pad + root_pad
    end
    set root to text.slice(root_pad, 0, 50000)
    set entries to []
    for each i from 0 to 19
        set entries to push(entries, text.slice(root_pad, 0, 49998) + to_text(i % 10) + "z")
    end
    expect sys_path_walk.walk_entries(entries, {root: root}) to be []
    expect sys_path_walk.walk_entries(entries, {root: root, pattern: "*.rb"}) to be []
end
test "extension matching computes metadata once for long directory paths"
    import sys_path_walk
    set dir to ""
    for each i from 0 to 1999
        set dir to dir + "d"
    end
    set entries to []
    for each i from 0 to 511
        set entries to push(entries, dir + "/f" + to_text(i) + ".RB")
    end
    set extensions to []
    for each i from 0 to 63
        set extensions to push(extensions, "zz" + to_text(i))
    end
    set extensions to push(extensions, "rb")
    set matched to sys_path_walk.filter_ext(entries, extensions)
    expect length(matched) to be 512
    set message to ""
    try
        sys_path_walk.filter_ext(entries, extensions)
    catch error of Runtime
        set message to to_text(error)
    end
    expect message to be ""
end
test "empty alternatives and empty matcher lists charge fixed work boundaries"
    import sys_path_walk
    expect sys_path_walk.glob_match("{,,,}", "") to be yes
    expect sys_path_walk.glob_match("{,,,}", "x") to be no
    expect sys_path_walk.walk_entries(["", "x"], {pattern: ["", "", "*"]}) to be ["x"]
    set message to ""
    try
        set patterns to []
        for each i from 0 to 1023
            set patterns to push(patterns, "")
        end
        set entries to []
        for each i from 0 to 15
            set entries to push(entries, "a")
        end
        sys_path_walk.walk_entries(entries, {pattern: patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end

test "UTF-8 byte-aware path scoping budgets containment work and rejects short entries cheaply"
    import sys_path_walk
    set root to ""
    for each i from 0 to 9999
        set root to root + "é"
    end
    // Short unrelated entries are rejected by the precomputed byte prefix length.
    set short_entries to []
    for each i from 0 to 4095
        set short_entries to push(short_entries, "x" + to_text(i))
    end
    expect sys_path_walk.walk_entries(short_entries, {root: root}) to be []
    // Equal-byte-length hostile entries cannot match a strict descendant prefix.
    set equal_length to "é"
    for each i from 0 to 9997
        set equal_length to equal_length + "é"
    end
    set equal_length to equal_length + "zz"
    expect sys_path_walk.walk_entries([equal_length], {root: root}) to be []
    // A single valid descendant stays within budget and keeps its relative subject.
    expect sys_path_walk.walk_entries([root + "/ok.rb"], {root: root, pattern: "*.rb"}) to be ["ok.rb"]
    // Descendants sharing the multibyte root force byte-proportional containment work.
    set descendants to []
    for each i from 0 to 19
        set descendants to push(descendants, root + "/f" + to_text(i))
    end
    set message to ""
    try
        sys_path_walk.walk_entries(descendants, {root: root})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
end

test "UTF-8 byte-aware extension matching and special roots charge byte scans"
    import sys_path_walk
    set dir to ""
    for each i from 0 to 999
        set dir to dir + "é"
    end
    set entries to []
    for each i from 0 to 199
        set entries to push(entries, dir + "/f" + to_text(i) + ".RB")
    end
    expect length(sys_path_walk.filter_ext(entries, ["rb", "nope"])) to be 200
    expect length(sys_path_walk.walk_entries(entries, {root: ".", extensions: ["rb"]})) to be 200
    // Special roots inspect the entire entry text, so charge its UTF-8 bytes.
    set long_entry to ""
    for each i from 0 to 19899
        set long_entry to long_entry + "é"
    end
    set dot_entries to []
    for each i from 0 to 49
        set dot_entries to push(dot_entries, long_entry)
    end
    set message to ""
    try
        sys_path_walk.walk_entries(dot_entries, {root: "."})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path scoping exceeds the 1000000 work budget") to be yes
end

test "zero-token alternatives charge fixed work for empty subjects and long subjects"
    import sys_path_walk
    set commas to ""
    for each i from 0 to 1021
        set commas to commas + ","
    end
    set pattern to "{" + commas + "}"
    // An empty subject matches the first empty alternative, so work stays small.
    expect sys_path_walk.glob_match(pattern, "") to be yes
    // A nonempty subject must charge every empty alternative before failing.
    set message to ""
    try
        sys_path_walk.glob_match(pattern, "x")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
    set empty_patterns to []
    for each i from 0 to 1023
        set empty_patterns to push(empty_patterns, "")
    end
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {pattern: empty_patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
    set subject to "b"
    for each i from 0 to 15
        set subject to subject + subject
    end
    set subject to text.slice(subject, 0, 60000)
    expect sys_path_walk.glob_match("", subject) to be no
    set long_empty_patterns to []
    for each i from 0 to 63
        set long_empty_patterns to push(long_empty_patterns, "")
    end
    set message to ""
    try
        sys_path_walk.walk_entries([subject], {pattern: long_empty_patterns})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob matching exceeds the 1000000 work budget") to be yes
end

test "path-mode non-directory globstar cannot cross slash boundaries"
    import sys_path_walk
    import regex
    expect sys_path_walk.glob_to_regex("src/**a") to be "^src/[^/]*a$"
    expect sys_path_walk.glob_match("src/**a", "src/x/ya") to be no
    expect sys_path_walk.glob_match("src/**a", "src/ya") to be yes
    expect regex.is_match("src/x/ya", sys_path_walk.glob_to_regex("src/**a")) to be no
    expect regex.is_match("src/ya", sys_path_walk.glob_to_regex("src/**a")) to be yes
    expect sys_path_walk.glob_to_regex("a/**b") to be "^a/[^/]*b$"
    expect sys_path_walk.glob_match("a/**b", "a/x/b") to be no
    expect sys_path_walk.glob_match("a/**b", "a/xb") to be yes
    // Without a slash in the pattern, path_mode stays off and ** may cross "/".
    expect sys_path_walk.glob_match("**a", "x/ya") to be yes
    expect sys_path_walk.walk_entries(["src/x/ya", "src/ya"], {pattern: "src/**a"}) to be ["src/ya"]
end

test "path-mode glob_match, glob_to_regex, and walk_entries agree differentially"
    import sys_path_walk
    import regex
    set path_tokens to ["a", "/", "*", "**", "?", "[ab]", "[!a]"]
    set subjects to ["", "a", "b", "/", "a/", "/a", "a/b", "a/a/b", "aa/ab", "x/ya", "a/b/c", "a//b", "ab", "ba", "aXa", "src/x/ya", "src/ya", "src/xa", "a/.b", ".a/b"]
    // Exhaustively cover every path pattern up to length 3 over a representative
    // path alphabet, plus targeted 4-token patterns with adjacent/mixed globstars.
    set patterns to []
    for each t1 in path_tokens
        set patterns to push(patterns, t1)
        for each t2 in path_tokens
            set patterns to push(patterns, t1 + t2)
            for each t3 in path_tokens
                set patterns to push(patterns, t1 + t2 + t3)
            end
        end
    end
    for each extra in ["a/**b", "**/a", "**a/b", "a/**/b", "a/**", "*/*", "**/**", "a/***/b", "**/*a", "a/*/**", "*/**/a", "src/**a", "src/**/a", "a*b/c", "a?b/c", "[ab]/**", "**/[ab]", "a/**/b*c", "a/*b/c", "a/**b/c"]
        set patterns to push(patterns, extra)
    end
    for each pattern in patterns
        set expression to sys_path_walk.glob_to_regex(pattern)
        for each subject in subjects
            set gm to sys_path_walk.glob_match(pattern, subject)
            set rm to regex.is_match(subject, expression)
            expect gm to be rm
        end
    end
    // walk_entries must use the same matcher for path-scoped patterns, including
    // mixed star/star_path (sim path) and embedded globstar (star_path fast path).
    set entries to ["a", "a/b", "a/x/y", "x/ya", "x/a", "aa", "ab/a", "b/a", "src/x/ya", "src/ya", "src/xa", "a/bb/c", "a/b/c"]
    for each pattern in ["**/a", "a/**b", "a/**/b", "*/*", "a/*", "**a", "a/*/**", "src/**a", "a/**/b*c", "*/**/a"]
        set expected to []
        for each entry in entries
            if sys_path_walk.glob_match(pattern, entry) then
                set expected to push(expected, entry)
            end
        end
        expect sys_path_walk.walk_entries(entries, {pattern: pattern}) to be sort(expected)
    end
end

test "exhaustive four-token path-mode differential covers star_path fast paths and NFA"
    import sys_path_walk
    import regex
    set path_tokens to ["a", "/", "*", "**", "?"]
    set subjects to ["", "a", "b", "/", "a/", "/a", "a/b", "a/a/b", "aa/ab", "a/b/c", "a//b", "ab"]
    // walk_entries normalizes paths before matching, so the cross-check uses
    // already-normalized relative entries only.
    set entries to ["a", "a/b", "a/a/b", "aa/ab", "a/b/c", "ab", "b"]
    set checked to 0
    for each t1 in path_tokens
        for each t2 in path_tokens
            for each t3 in path_tokens
                for each t4 in path_tokens
                    set pattern to t1 + t2 + t3 + t4
                    set expression to sys_path_walk.glob_to_regex(pattern)
                    for each subject in subjects
                        expect sys_path_walk.glob_match(pattern, subject) to be regex.is_match(subject, expression)
                        set checked to checked + 1
                    end
                    if checked % 25 is 0 then
                        set expected to []
                        for each entry in entries
                            if sys_path_walk.glob_match(pattern, entry) then
                                set expected to push(expected, entry)
                            end
                        end
                        expect sys_path_walk.walk_entries(entries, {pattern: pattern}) to be sort(expected)
                    end
                end
            end
        end
    end
    expect checked to be 7500
end
