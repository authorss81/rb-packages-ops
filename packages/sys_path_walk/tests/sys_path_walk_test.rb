test "basename handles ordinary components and trailing separators"
    import sys_path_walk
    expect sys_path_walk.basename("") to be ""
    expect sys_path_walk.basename("a") to be "a"
    expect sys_path_walk.basename("file.txt") to be "file.txt"
    expect sys_path_walk.basename("/a") to be "a"
    expect sys_path_walk.basename("/a/b") to be "b"
    expect sys_path_walk.basename("/a/b/") to be "b"
    expect sys_path_walk.basename("a//b///") to be "b"
    expect sys_path_walk.basename("/a//") to be "a"
    expect sys_path_walk.basename("//a") to be "a"
end
test "basename handles roots and dot components"
    import sys_path_walk
    expect sys_path_walk.basename("/") to be "/"
    expect sys_path_walk.basename("//") to be "/"
    expect sys_path_walk.basename("///") to be "/"
    expect sys_path_walk.basename(".") to be "."
    expect sys_path_walk.basename("./") to be "."
    expect sys_path_walk.basename("..") to be ".."
    expect sys_path_walk.basename("a/..") to be ".."
    expect sys_path_walk.basename("...") to be "..."
end
test "basename rejects malformed arguments"
    import sys_path_walk
    set rejected to no
    try
        sys_path_walk.basename(1)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.basename(nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.basename(["a"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.basename("a" + bytes.text([0]) + "b")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "dirname handles roots, empty text and dot segments"
    import sys_path_walk
    expect sys_path_walk.dirname("") to be "."
    expect sys_path_walk.dirname("a") to be "."
    expect sys_path_walk.dirname("/") to be "/"
    expect sys_path_walk.dirname("/a") to be "/"
    expect sys_path_walk.dirname("/a/b") to be "/a"
    expect sys_path_walk.dirname("/a/b/") to be "/a"
    expect sys_path_walk.dirname("a/b") to be "a"
    expect sys_path_walk.dirname("a//b") to be "a"
    expect sys_path_walk.dirname("./a") to be "."
    expect sys_path_walk.dirname("a/../b") to be "."
    expect sys_path_walk.dirname("../a") to be ".."
    expect sys_path_walk.dirname("/..") to be "/"
end
test "dirname rejects malformed arguments"
    import sys_path_walk
    set rejected to no
    try
        sys_path_walk.dirname(1)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.dirname(nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.dirname(["a"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.dirname("a" + bytes.text([0]) + "b")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "normalize_path collapses redundant segments"
    import sys_path_walk
    expect sys_path_walk.normalize_path("") to be "."
    expect sys_path_walk.normalize_path(".") to be "."
    expect sys_path_walk.normalize_path("./") to be "."
    expect sys_path_walk.normalize_path("a") to be "a"
    expect sys_path_walk.normalize_path("a/./b") to be "a/b"
    expect sys_path_walk.normalize_path("a//b///c") to be "a/b/c"
    expect sys_path_walk.normalize_path("a/b/..") to be "a"
    expect sys_path_walk.normalize_path("a/../b") to be "b"
    expect sys_path_walk.normalize_path("../a") to be "../a"
    expect sys_path_walk.normalize_path("../a/../../b") to be "../../b"
    expect sys_path_walk.normalize_path("/") to be "/"
    expect sys_path_walk.normalize_path("///") to be "/"
    expect sys_path_walk.normalize_path("//a///b/") to be "/a/b"
    expect sys_path_walk.normalize_path("/../a") to be "/a"
    expect sys_path_walk.normalize_path("/a/../../b") to be "/b"
    expect sys_path_walk.normalize_path("-") to be "-"
end
test "normalize_path rejects malformed arguments"
    import sys_path_walk
    set rejected to no
    try
        sys_path_walk.normalize_path(3)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.normalize_path("bad" + bytes.text([0]))
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "relative_to computes descendants, ancestors and siblings"
    import sys_path_walk
    expect sys_path_walk.relative_to("/a/b", "/a") to be "b"
    expect sys_path_walk.relative_to("/a/b/", "/a/") to be "b"
    expect sys_path_walk.relative_to("/a/b/c", "/a") to be "b/c"
    expect sys_path_walk.relative_to("/a/b", "/a/b") to be "."
    expect sys_path_walk.relative_to("/a", "/a/b") to be ".."
    expect sys_path_walk.relative_to("/a", "/b") to be "../a"
    expect sys_path_walk.relative_to("/a/b", "/a/c") to be "../b"
    expect sys_path_walk.relative_to("/", "/a") to be ".."
    expect sys_path_walk.relative_to("/a", "/") to be "a"
end
test "relative_to handles relative paths and empty text"
    import sys_path_walk
    expect sys_path_walk.relative_to("a/b", "a") to be "b"
    expect sys_path_walk.relative_to("a", "a") to be "."
    expect sys_path_walk.relative_to("a/b", "a/c") to be "../b"
    expect sys_path_walk.relative_to("a", "b") to be "../a"
    expect sys_path_walk.relative_to("../a", "..") to be "a"
    expect sys_path_walk.relative_to("", "") to be "."
    expect sys_path_walk.relative_to("a", "") to be "a"
    expect sys_path_walk.relative_to("", "a") to be ".."
    expect sys_path_walk.relative_to("/a/./b", "/a") to be "b"
    expect sys_path_walk.relative_to("/a/b", "/a/b/") to be "."
end
test "relative_to leaves incomparable absolute and relative paths intact"
    import sys_path_walk
    expect sys_path_walk.relative_to("/a", "b") to be "/a"
    expect sys_path_walk.relative_to("a", "/b") to be "a"
end
test "relative_to rejects malformed arguments"
    import sys_path_walk
    set rejected to no
    try
        sys_path_walk.relative_to(1, "/a")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.relative_to("/a", nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.relative_to("/a" + bytes.text([0]), "/a")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "filter_ext matches single extensions without regard to case"
    import sys_path_walk
    set entries to ["a.rb", "b.txt", "c.RB", "d.tar.gz", "e", "f.", ".gitignore"]
    expect sys_path_walk.filter_ext(entries, "rb") to be ["a.rb", "c.RB"]
    expect sys_path_walk.filter_ext(entries, ".txt") to be ["b.txt"]
    expect sys_path_walk.filter_ext(entries, "gz") to be ["d.tar.gz"]
    expect sys_path_walk.filter_ext(entries, "tar.gz") to be ["d.tar.gz"]
    expect sys_path_walk.filter_ext(entries, "*") to be ["a.rb", "b.txt", "c.RB", "d.tar.gz"]
    expect sys_path_walk.filter_ext([], "rb") to be []
end
test "filter_ext accepts lists and comma separated extension text"
    import sys_path_walk
    set entries to ["src/b.rb", "src/a.txt", "src/c.md", "src/d.RB"]
    expect sys_path_walk.filter_ext(entries, ["rb", "txt"]) to be ["src/b.rb", "src/a.txt", "src/d.RB"]
    expect sys_path_walk.filter_ext(entries, "rb, txt") to be ["src/b.rb", "src/a.txt", "src/d.RB"]
    expect sys_path_walk.filter_ext(entries, [" .md "]) to be ["src/c.md"]
    expect sys_path_walk.filter_ext(entries, []) to be []
end
test "filter_ext rejects malformed arguments"
    import sys_path_walk
    set rejected to no
    try
        sys_path_walk.filter_ext("not a list", "rb")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.filter_ext(["a.rb", 2], "rb")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.filter_ext(["a.rb"], "")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.filter_ext(["a.rb"], ".")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.filter_ext(["a.rb"], 5)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.filter_ext(["a.rb"], ["rb", 5])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.filter_ext(["a" + bytes.text([0]) + ".rb"], "rb")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "walk_entries sorts and normalizes a supplied listing"
    import sys_path_walk
    set entries to ["src/b.rb", "src/a.rb", "src/lib/z.rb", "README.md"]
    expect sys_path_walk.walk_entries(entries) to be ["README.md", "src/a.rb", "src/b.rb", "src/lib/z.rb"]
end
test "walk_entries removes duplicates and redundant path segments"
    import sys_path_walk
    set entries to ["./src/a.rb", "src/a.rb", "src//b.rb", "src/./c.rb", "src/../src/d.rb", "", "."]
    expect sys_path_walk.walk_entries(entries) to be ["src/a.rb", "src/b.rb", "src/c.rb", "src/d.rb"]
end
test "walk_entries scopes entries beneath a relative root"
    import sys_path_walk
    set entries to ["src/b.rb", "src/a.rb", "src/lib/z.rb", "src/lib/a.txt", "README.md", "src"]
    expect sys_path_walk.walk_entries(entries, "src") to be ["a.rb", "b.rb", "lib/a.txt", "lib/z.rb"]
    expect sys_path_walk.walk_entries(entries, "src/") to be ["a.rb", "b.rb", "lib/a.txt", "lib/z.rb"]
    expect sys_path_walk.walk_entries(entries, "./src") to be ["a.rb", "b.rb", "lib/a.txt", "lib/z.rb"]
end
test "walk_entries scopes entries beneath an absolute root"
    import sys_path_walk
    set entries to ["/srv/app/a.rb", "/srv/app/sub/b.rb", "/srv/other/c.rb", "/srv/app"]
    expect sys_path_walk.walk_entries(entries, "/srv/app") to be ["a.rb", "sub/b.rb"]
    expect sys_path_walk.walk_entries(["/a", "/b/c", "/"], "/") to be ["a", "b/c"]
end
test "walk_entries applies glob patterns to the walked subject"
    import sys_path_walk
    set entries to ["src/b.rb", "src/a.rb", "src/lib/z.rb", "src/lib/a.txt", "README.md"]
    expect sys_path_walk.walk_entries(entries, "src", "*.rb") to be ["a.rb", "b.rb", "lib/z.rb"]
    expect sys_path_walk.walk_entries(entries, "src", "**/*.rb") to be ["a.rb", "b.rb", "lib/z.rb"]
    expect sys_path_walk.walk_entries(entries, "src", "lib/*.rb") to be ["lib/z.rb"]
    expect sys_path_walk.walk_entries(entries, "src", ["*.txt", "a.rb"]) to be ["a.rb", "lib/a.txt"]
    expect sys_path_walk.walk_entries(entries, "*.txt") to be ["src/lib/a.txt"]
end
test "walk_entries supports recursive, hidden and extension options"
    import sys_path_walk
    set entries to ["src/a.rb", "src/b.txt", "src/lib/c.rb", "src/.hidden.rb", "src/lib/.keep", "README.md"]
    expect sys_path_walk.walk_entries(entries, {root: "src", recursive: no}) to be [".hidden.rb", "a.rb", "b.txt"]
    expect sys_path_walk.walk_entries(entries, {root: "src", include_hidden: no}) to be ["a.rb", "b.txt", "lib/c.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src", extensions: "rb"}) to be [".hidden.rb", "a.rb", "lib/c.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src", extensions: ["rb"], include_hidden: no}) to be ["a.rb", "lib/c.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src", relative: no}) to be ["src/.hidden.rb", "src/a.rb", "src/b.txt", "src/lib/.keep", "src/lib/c.rb"]
end
test "walk_entries supports glob and pattern option aliases"
    import sys_path_walk
    set entries to ["src/a.rb", "src/b.txt", "src/lib/c.rb"]
    expect sys_path_walk.walk_entries(entries, {root: "src", glob: "**/*.rb"}) to be ["a.rb", "lib/c.rb"]
    expect sys_path_walk.walk_entries(entries, "src", {pattern: "*.txt"}) to be ["b.txt"]
end
test "walk_entries treats an explicit options root as a literal prefix"
    import sys_path_walk
    expect sys_path_walk.walk_entries(["[x]/a.rb", "[x]/b.txt"], {root: "[x]"}) to be ["a.rb", "b.txt"]
    expect sys_path_walk.walk_entries(["a*b/c.rb", "zzz/c.rb"], {root: "a*b"}) to be ["c.rb"]
    expect sys_path_walk.walk_entries(["a?b/c.rb", "zzz/c.rb"], {root: "a?b"}) to be ["c.rb"]
end
test "walk_entries keeps the positional root glob shorthand"
    import sys_path_walk
    expect sys_path_walk.walk_entries(["src/a.rb"], "*.rb") to be ["src/a.rb"]
    expect sys_path_walk.walk_entries(["src/a.rb", "src/b.txt"], "*.txt") to be ["src/b.txt"]
end
test "walk_entries handles empty listings and roots"
    import sys_path_walk
    expect sys_path_walk.walk_entries([]) to be []
    expect sys_path_walk.walk_entries([], "src") to be []
    expect sys_path_walk.walk_entries(["a", "b/c"], ".") to be ["a", "b/c"]
end
test "walk_entries rejects malformed arguments"
    import sys_path_walk
    set rejected to no
    try
        sys_path_walk.walk_entries("not a list")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries([1])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries(["a"], 5)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries(["a"], "src", 5)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries([], "src", 5)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries(["a"], {root: 5})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries(["a"], {pattern: 5})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries(["a"], {pattern: ["ok", 5]})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries(["a"], {extensions: ""})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.walk_entries(["a" + bytes.text([0])])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "glob_match handles stars and question marks"
    import sys_path_walk
    expect sys_path_walk.glob_match("*.rb", "main.rb") to be yes
    expect sys_path_walk.glob_match("*.rb", "main.txt") to be no
    expect sys_path_walk.glob_match("file?.txt", "file1.txt") to be yes
    expect sys_path_walk.glob_match("file?.txt", "file10.txt") to be no
    expect sys_path_walk.glob_match("*", "") to be yes
    expect sys_path_walk.glob_match("?", "") to be no
end
test "glob_match accepts the text first when the pattern is unambiguous"
    import sys_path_walk
    expect sys_path_walk.glob_match("main.rb", "*.rb") to be yes
    expect sys_path_walk.glob_match("main.txt", "*.rb") to be no
    expect sys_path_walk.glob_match("file7.txt", "file?.txt") to be yes
end
test "glob_match supports character classes and ranges"
    import sys_path_walk
    expect sys_path_walk.glob_match("[abc]*", "apple") to be yes
    expect sys_path_walk.glob_match("[abc]*", "dog") to be no
    expect sys_path_walk.glob_match("[!abc]*", "dog") to be yes
    expect sys_path_walk.glob_match("[!abc]*", "apple") to be no
    expect sys_path_walk.glob_match("[a-z][0-9]", "b7") to be yes
    expect sys_path_walk.glob_match("[a-z][0-9]", "B7") to be no
    expect sys_path_walk.glob_match("data_[0-9].csv", "data_3.csv") to be yes
    expect sys_path_walk.glob_match("data_[0-9].csv", "data_x.csv") to be no
end
test "glob_to_regex keeps malformed and reversed ranges valid"
    import sys_path_walk
    expect regex.is_match("m", sys_path_walk.glob_to_regex("[z-a]")) to be no
    expect regex.is_match("m", sys_path_walk.glob_to_regex("[9-0]")) to be no
    expect regex.is_match("m", sys_path_walk.glob_to_regex("[b-a]")) to be no
    expect regex.is_match("m", sys_path_walk.glob_to_regex("[!z-a]")) to be yes
    expect regex.is_match("m", sys_path_walk.glob_to_regex("[a-\\]]")) to be no
    expect regex.is_match("m", sys_path_walk.glob_to_regex("[a-\\-]")) to be no
    expect sys_path_walk.glob_to_regex("[z-a]") to be "^[z\\-a]$"
    expect sys_path_walk.glob_to_regex("[!z-a]") to be "^[^z\\-a]$"
    expect sys_path_walk.glob_to_regex("[a-z]") to be "^[a-z]$"
    expect sys_path_walk.glob_to_regex("[a-z0-9]") to be "^[a-z0-9]$"
end
test "glob_match degrades reversed ranges to literals without raising"
    import sys_path_walk
    expect sys_path_walk.glob_match("[z-a]", "m") to be no
    expect sys_path_walk.glob_match("[z-a]", "z") to be yes
    expect sys_path_walk.glob_match("[z-a]", "-") to be yes
    expect sys_path_walk.glob_match("[9-0]", "5") to be no
    expect sys_path_walk.glob_match("[9-0]", "9") to be yes
    expect sys_path_walk.glob_match("[b-a]", "c") to be no
    expect sys_path_walk.glob_match("[!z-a]", "m") to be yes
    expect sys_path_walk.glob_match("[!z-a]", "-") to be no
    expect sys_path_walk.glob_match("[a-\\]]", "a") to be yes
    expect sys_path_walk.glob_match("[a-\\]]", "]") to be yes
    expect sys_path_walk.glob_match("[a-\\]]", "-") to be yes
end
test "glob_match supports bracket literals and escaped class members"
    import sys_path_walk
    expect sys_path_walk.glob_match("[]a]", "]") to be yes
    expect sys_path_walk.glob_match("[]a]", "a") to be yes
    expect sys_path_walk.glob_match("[]a]", "b") to be no
    expect sys_path_walk.glob_match("[a\\-z]", "-") to be yes
    expect sys_path_walk.glob_match("[a\\-z]", "b") to be no
    expect sys_path_walk.glob_match("[^a-z]", "5") to be yes
    expect sys_path_walk.glob_match("[^a-z]", "a") to be no
end
test "glob_match separates path segments for patterns containing a slash"
    import sys_path_walk
    expect sys_path_walk.glob_match("*.rb", "src/main.rb") to be yes
    expect sys_path_walk.glob_match("src/*.rb", "src/main.rb") to be yes
    expect sys_path_walk.glob_match("src/*.rb", "src/lib/main.rb") to be no
    expect sys_path_walk.glob_match("src/?ain.rb", "src/main.rb") to be yes
    expect sys_path_walk.glob_match("src/?ain.rb", "src/plain.rb") to be no
end
test "glob_match supports globstars across directories"
    import sys_path_walk
    expect sys_path_walk.glob_match("src/**/*.rb", "src/main.rb") to be yes
    expect sys_path_walk.glob_match("src/**/*.rb", "src/lib/main.rb") to be yes
    expect sys_path_walk.glob_match("src/**/*.rb", "lib/main.rb") to be no
    expect sys_path_walk.glob_match("**/*.rb", "main.rb") to be yes
    expect sys_path_walk.glob_match("**/*.rb", "a/b/main.rb") to be yes
    expect sys_path_walk.glob_match("src/**", "src/a/b.txt") to be yes
end
test "glob_match supports brace alternatives and nesting"
    import sys_path_walk
    expect sys_path_walk.glob_match("*.{rb,txt}", "main.rb") to be yes
    expect sys_path_walk.glob_match("*.{rb,txt}", "main.txt") to be yes
    expect sys_path_walk.glob_match("*.{rb,txt}", "main.md") to be no
    expect sys_path_walk.glob_match("a{b,c}d", "abd") to be yes
    expect sys_path_walk.glob_match("a{b,c}d", "acd") to be yes
    expect sys_path_walk.glob_match("a{b,c}d", "ad") to be no
    expect sys_path_walk.glob_match("a{b,{c,d}}e", "ace") to be yes
    expect sys_path_walk.glob_match("a{b,{c,d}}e", "ade") to be yes
    expect sys_path_walk.glob_match("a{b,{c,d}}e", "abe") to be yes
    expect sys_path_walk.glob_match("{a,b}{c,d}{e,f}", "bdf") to be yes
    expect sys_path_walk.glob_match("{a,b}{c,d}{e,f}", "bdg") to be no
end
test "glob_match treats escaped metacharacters literally"
    import sys_path_walk
    expect sys_path_walk.glob_match("\\*.rb", "*.rb") to be yes
    expect sys_path_walk.glob_match("\\*.rb", "x.rb") to be no
    expect sys_path_walk.glob_match("\\?.txt", "?.txt") to be yes
    expect sys_path_walk.glob_match("\\?.txt", "a.txt") to be no
    expect sys_path_walk.glob_match("\\[abc\\]", "[abc]") to be yes
    expect sys_path_walk.glob_match("\\{a,b\\}", "{a,b}") to be yes
    expect sys_path_walk.glob_match("\\a", "a") to be yes
    expect sys_path_walk.glob_match("a\\ b", "a b") to be yes
    expect sys_path_walk.glob_match("\\/", "/") to be yes
    expect sys_path_walk.glob_match("\\a", "b") to be no
    expect sys_path_walk.glob_match("a\\ b", "ab") to be no
end
test "glob_match handles literals, empty patterns and malformed syntax"
    import sys_path_walk
    expect sys_path_walk.glob_match("literal", "literal") to be yes
    expect sys_path_walk.glob_match("literal", "other") to be no
    expect sys_path_walk.glob_match("", "") to be yes
    expect sys_path_walk.glob_match("", "a") to be no
    expect sys_path_walk.glob_match("[", "[") to be yes
    expect sys_path_walk.glob_match("[abc", "[abc") to be yes
    expect sys_path_walk.glob_match("[]", "[]") to be yes
    expect sys_path_walk.glob_match("{" + "a}", "{" + "a}") to be yes
    expect sys_path_walk.glob_match("a{b", "a{b") to be yes
    expect sys_path_walk.glob_match("a}b", "a}b") to be yes
end
test "glob_to_regex escapes regular expression metacharacters"
    import sys_path_walk
    expect sys_path_walk.glob_to_regex("*.txt") to be "^.*\\.txt$"
    expect sys_path_walk.glob_to_regex("a.b+c") to be "^a\\.b\\+c$"
    expect sys_path_walk.glob_to_regex("file?.txt") to be "^file.\\.txt$"
    expect sys_path_walk.glob_to_regex("[!a-z]*.txt") to be "^[^a-z].*\\.txt$"
    expect sys_path_walk.glob_to_regex("\\*.txt") to be "^\\*\\.txt$"
end
test "glob_to_regex uses path aware wildcards and brace expansion"
    import sys_path_walk
    expect sys_path_walk.glob_to_regex("src/*.rb") to be "^src/[^/]*\\.rb$"
    expect sys_path_walk.glob_to_regex("src/?ain.rb") to be "^src/[^/]ain\\.rb$"
    expect sys_path_walk.glob_to_regex("src/**/*.rb") to be "^src/(?:.*/)?[^/]*\\.rb$"
    expect sys_path_walk.glob_to_regex("src/[!a]*.rb") to be "^src/[^/a][^/]*\\.rb$"
    expect sys_path_walk.glob_to_regex("*.{rb,txt}") to be "^(?:.*\\.rb|.*\\.txt)$"
    expect sys_path_walk.glob_to_regex("a{b,{c,d}}e") to be "^(?:abe|ace|ade)$"
end
test "glob_to_regex output is accepted by the regex module"
    import sys_path_walk
    expect regex.is_match("main.rb", sys_path_walk.glob_to_regex("*.rb")) to be yes
    expect regex.is_match("main.rb.bak", sys_path_walk.glob_to_regex("*.rb")) to be no
    expect regex.is_match("src/lib/main.rb", sys_path_walk.glob_to_regex("src/**/*.rb")) to be yes
end
test "is_glob_pattern identifies unescaped glob syntax"
    import sys_path_walk
    expect sys_path_walk.is_glob_pattern("*.rb") to be yes
    expect sys_path_walk.is_glob_pattern("file?.txt") to be yes
    expect sys_path_walk.is_glob_pattern("[abc]") to be yes
    expect sys_path_walk.is_glob_pattern("{a,b}") to be yes
    expect sys_path_walk.is_glob_pattern("plain.txt") to be no
    expect sys_path_walk.is_glob_pattern("") to be no
    expect sys_path_walk.is_glob_pattern("\\*") to be no
    expect sys_path_walk.is_glob_pattern("\\?") to be no
    expect sys_path_walk.is_glob_pattern("\\[abc\\]") to be no
    expect sys_path_walk.is_glob_pattern("a[b") to be yes
end
test "glob functions reject non-text arguments"
    import sys_path_walk
    set rejected to no
    try
        sys_path_walk.glob_match(1, "*")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.glob_match("*", nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.glob_to_regex(42)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.is_glob_pattern(yes)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_path_walk.glob_match("a" + bytes.text([0]), "a")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "stress: walk_entries orders a large listing deterministically"
    import sys_path_walk
    set entries to []
    for each i from 0 to 599
        set entry to "src/pkg" + to_text(i % 20) + "/file" + to_text(i) + ".rb"
        set entries to push(entries, entry)
        set entries to push(entries, entry)
    end
    set walked to sys_path_walk.walk_entries(entries, "src")
    expect length(walked) to be 600
    expect walked[0] to be "pkg0/file0.rb"
end
test "stress: filter_ext handles large mixed listings"
    import sys_path_walk
    set entries to []
    for each i from 0 to 399
        set entries to push(entries, "dir/" + to_text(i) + ".rb")
        set entries to push(entries, "dir/" + to_text(i) + ".txt")
    end
    expect length(sys_path_walk.filter_ext(entries, "rb")) to be 400
    expect length(sys_path_walk.filter_ext(entries, ["rb", "txt"])) to be 800
    expect length(sys_path_walk.filter_ext(entries, ".md")) to be 0
end
test "stress: deep paths and long glob patterns remain stable"
    import sys_path_walk
    set deep to "root"
    for each i from 0 to 299
        set deep to deep + "/segment" + to_text(i)
    end
    expect sys_path_walk.basename(deep) to be "segment299"
    expect sys_path_walk.normalize_path(deep) to be deep
    expect sys_path_walk.relative_to(deep, "root") to be text.slice(deep, 5, length(deep) - 5)
    set long_name to ""
    for each i from 0 to 199
        set long_name to long_name + "x"
    end
    set long_pattern to ""
    for each i from 0 to 60
        set long_pattern to long_pattern + "*"
    end
    expect sys_path_walk.glob_match(long_pattern + ".ruby", long_name + ".ruby") to be yes
    expect sys_path_walk.glob_match(long_pattern + ".ruby", long_name + ".python") to be no
end
test "stress: brace expansion and malformed globs terminate"
    import sys_path_walk
    set pattern to "{a,b,c,d,e,f,g,h,i,j}"
    for each i from 0 to 1
        set pattern to pattern + "{a,b,c,d,e,f,g,h,i,j}"
    end
    expect sys_path_walk.glob_match(pattern, "abc") to be yes
    expect sys_path_walk.glob_match(pattern, "zzz") to be no
    set malformed to "["
    for each i from 0 to 100
        set malformed to malformed + "{[("
    end
    expect sys_path_walk.is_glob_pattern(malformed) to be yes
    expect sys_path_walk.glob_match(malformed, malformed) to be yes
end
