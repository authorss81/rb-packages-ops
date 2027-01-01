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
test "basename rejects malformed arguments with stable errors"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.basename(1)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.basename(nothing)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.basename(["a"])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.basename("a" + bytes.text([0]) + "b")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must not contain a NUL character") to be yes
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
test "dirname rejects malformed arguments with stable errors"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.dirname(1)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.dirname(nothing)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.dirname(["a"])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.dirname("a" + bytes.text([0]) + "b")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must not contain a NUL character") to be yes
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
test "normalize_path rejects malformed arguments with stable errors"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.normalize_path(3)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.normalize_path("bad" + bytes.text([0]))
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must not contain a NUL character") to be yes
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
test "relative_to handles leading parent bases deterministically"
    import sys_path_walk
    expect sys_path_walk.relative_to("../a", "..") to be "a"
    expect sys_path_walk.relative_to("../a", "../b") to be "../a"
    expect sys_path_walk.relative_to("../a", "a") to be "../../a"
    expect sys_path_walk.relative_to("../../b", "../a") to be "../../b"
    expect sys_path_walk.relative_to("..", "../a") to be ".."
    set message to ""
    try
        sys_path_walk.relative_to("a", "../a")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: cannot compute a relative path from a base above") to be yes
    set message to ""
    try
        sys_path_walk.relative_to("a/b", "..")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: cannot compute a relative path from a base above") to be yes
    set message to ""
    try
        sys_path_walk.relative_to("a/b", "a/../../c")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: cannot compute a relative path from a base above") to be yes
end
test "relative_to rejects malformed arguments with stable errors"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.relative_to(1, "/a")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must be text") to be yes
    set message to ""
    try
        sys_path_walk.relative_to("/a", nothing)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: base path must be text") to be yes
    set message to ""
    try
        sys_path_walk.relative_to("/a" + bytes.text([0]), "/a")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: path must not contain a NUL character") to be yes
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
    expect sys_path_walk.filter_ext(entries, [".md"]) to be ["src/c.md"]
end
test "filter_ext ignores directory-like entries with trailing slashes"
    import sys_path_walk
    expect sys_path_walk.filter_ext(["dir.rb/", "file.rb", "nested/"], "rb") to be ["file.rb"]
    expect sys_path_walk.filter_ext(["dir.rb/"], "*") to be []
end
test "filter_ext rejects malformed arguments with stable errors"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.filter_ext("not a list", "rb")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entries must be a list") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb", 2], "rb")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path must be text") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], "")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], ".")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], 5)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions must be text or a list") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], ["rb", 5])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension must be text") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext(["a" + bytes.text([0]) + ".rb"], "rb")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path must not contain a NUL character") to be yes
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], [])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions must not be empty") to be yes
end
test "filter_ext caps extension lengths, counts and input size"
    import sys_path_walk
    set dots to ""
    for each i from 0 to 999
        set dots to dots + "."
    end
    expect sys_path_walk.filter_ext(["a.rb", "b.txt"], dots + "rb") to be ["a.rb"]
    set long_ext to ""
    for each i from 0 to 1024
        set long_ext to long_ext + "a"
    end
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], long_ext)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension exceeds the 1024 byte limit") to be yes
    set multibyte_ext to ""
    for each i from 0 to 599
        set multibyte_ext to multibyte_ext + "é"
    end
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], multibyte_ext)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension exceeds the 1024 byte limit") to be yes
    set many to []
    for each i from 0 to 1024
        set many to push(many, "rb")
    end
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], many)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions exceed the 1024 entry limit") to be yes
    set many_text to "rb"
    for each i from 0 to 1023
        set many_text to many_text + ",rb"
    end
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], many_text)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions exceed the 1024 entry limit") to be yes
    set huge_source to "a"
    for each i from 0 to 16
        set huge_source to huge_source + huge_source
    end
    set huge_text to text.slice(huge_source, 0, 65537)
    set message to ""
    try
        sys_path_walk.filter_ext(["a.rb"], huge_text)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions exceed the 65536 byte limit") to be yes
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
    expect sys_path_walk.walk_entries(entries, "", "*.txt") to be ["src/lib/a.txt"]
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
test "walk_entries rejects metacharacter-ambiguous positional roots"
    import sys_path_walk
    for each bad_root in ["*.rb", "[x]", "a?b", "{a,b}", "a\\*b"]
        set message to ""
        try
            sys_path_walk.walk_entries(["src/a.rb"], bad_root)
        catch error of Runtime
            set message to to_text(error)
        end
        expect text.contains(message, "positional walk root must not contain glob metacharacters") to be yes
    end
    expect sys_path_walk.walk_entries(["*.txt/a.rb"], {root: "*.txt"}) to be ["a.rb"]
    expect sys_path_walk.walk_entries(["src/a.rb", "src/b.txt"], "", "*.txt") to be ["src/b.txt"]
end
test "walk_entries handles empty listings and roots"
    import sys_path_walk
    expect sys_path_walk.walk_entries([]) to be []
    expect sys_path_walk.walk_entries([], "src") to be []
    expect sys_path_walk.walk_entries(["a", "b/c"], ".") to be ["a", "b/c"]
end
test "walk_entries rejects malformed arguments with stable errors"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.walk_entries("not a list")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entries must be a list") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries([1])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], 5)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk root must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], "src", 5)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries([], "src", 5)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {root: 5})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: walk root must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {pattern: 5})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {pattern: ["ok", 5]})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {extensions: ""})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extension must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {extensions: []})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: extensions must not be empty") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a" + bytes.text([0])])
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: entry path must not contain a NUL character") to be yes
end
test "walk_entries enforces strict boolean and key option validation"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {recursive: 5})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: option 'recursive' must be yes or no") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {recursive: "yes"})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: option 'recursive' must be yes or no") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {include_hidden: nothing})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: option 'include_hidden' must be yes or no") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {relative: {}})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: option 'relative' must be yes or no") to be yes
    set message to ""
    try
        sys_path_walk.walk_entries(["a"], {bogus: yes})
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: unknown walk option 'bogus'") to be yes
end
test "walk_entries hidden-root rejection applies to the full path"
    import sys_path_walk
    set entries to [".secret/a.rb", ".secret/.hidden/b.rb", ".secret", "visible/a.rb"]
    expect sys_path_walk.walk_entries(entries, {root: ".secret", include_hidden: no}) to be ["a.rb"]
    expect sys_path_walk.walk_entries(entries, {root: ".secret", include_hidden: yes}) to be [".hidden/b.rb", "a.rb"]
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
test "glob_match is one-way and always treats the first argument as the pattern"
    import sys_path_walk
    expect sys_path_walk.glob_match("*.rb", "main.rb") to be yes
    expect sys_path_walk.glob_match("main.rb", "*.rb") to be no
    expect sys_path_walk.glob_match("*.rb", "main.txt") to be no
    expect sys_path_walk.glob_match("file?.txt", "file7.txt") to be yes
    expect sys_path_walk.glob_match("file7.txt", "file?.txt") to be no
    expect sys_path_walk.glob_match("[abc]", "a") to be yes
    expect sys_path_walk.glob_match("[abc]", "[abc]") to be no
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
    expect sys_path_walk.glob_to_regex("[z-a]") to be "\\A[z\\-a]\\z"
    expect sys_path_walk.glob_to_regex("[!z-a]") to be "\\A[^z\\-a]\\z"
    expect sys_path_walk.glob_to_regex("[a-z]") to be "\\A[a-z]\\z"
    expect sys_path_walk.glob_to_regex("[a-z0-9]") to be "\\A[a-z0-9]\\z"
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
    expect sys_path_walk.glob_match("{a,b", "{a,b") to be yes
    expect sys_path_walk.glob_match("{a,b", "{a") to be no
    expect sys_path_walk.glob_match("*.{rb,txt", "foo.txt") to be no
    expect sys_path_walk.glob_match("*.{rb,txt", "foo.{rb,txt") to be yes
    expect sys_path_walk.glob_to_regex("{a,b") to be "\\A\\{a,b\\z"
    expect sys_path_walk.is_glob_pattern("{a,b") to be no
end
test "glob_to_regex escapes regular expression metacharacters"
    import sys_path_walk
    expect sys_path_walk.glob_to_regex("*.txt") to be "\\A[\\s\\S]*\\.txt\\z"
    expect sys_path_walk.glob_to_regex("a.b+c") to be "\\Aa\\.b\\+c\\z"
    expect sys_path_walk.glob_to_regex("file?.txt") to be "\\Afile[\\s\\S]\\.txt\\z"
    expect sys_path_walk.glob_to_regex("[!a-z]*.txt") to be "\\A[^a-z][\\s\\S]*\\.txt\\z"
    expect sys_path_walk.glob_to_regex("\\*.txt") to be "\\A\\*\\.txt\\z"
end
test "glob_to_regex uses path aware wildcards and brace expansion"
    import sys_path_walk
    expect sys_path_walk.glob_to_regex("src/*.rb") to be "\\Asrc/[^/]*\\.rb\\z"
    expect sys_path_walk.glob_to_regex("src/?ain.rb") to be "\\Asrc/[^/]ain\\.rb\\z"
    expect sys_path_walk.glob_to_regex("src/**/*.rb") to be "\\Asrc/(?:[\\s\\S]*/)?[^/]*\\.rb\\z"
    expect sys_path_walk.glob_to_regex("src/[!a]*.rb") to be "\\Asrc/[^/a][^/]*\\.rb\\z"
    expect sys_path_walk.glob_to_regex("*.{rb,txt}") to be "\\A(?:[\\s\\S]*\\.rb|[\\s\\S]*\\.txt)\\z"
    expect sys_path_walk.glob_to_regex("a{b,{c,d}}e") to be "\\A(?:abe|ace|ade)\\z"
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
test "glob functions reject non-text arguments with stable errors"
    import sys_path_walk
    set message to ""
    try
        sys_path_walk.glob_match(1, "*")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match first argument must be text") to be yes
    set message to ""
    try
        sys_path_walk.glob_match("*", nothing)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match second argument must be text") to be yes
    set message to ""
    try
        sys_path_walk.glob_to_regex(42)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.is_glob_pattern(yes)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob pattern must be text") to be yes
    set message to ""
    try
        sys_path_walk.glob_match("a" + bytes.text([0]), "a")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match first argument must not contain a NUL character") to be yes
    set message to ""
    try
        sys_path_walk.glob_match("a*", "a" + bytes.text([0]))
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: glob_match second argument must not contain a NUL character") to be yes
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
test "glob_match defines newline and Unicode wildcard semantics"
    import sys_path_walk
    expect sys_path_walk.glob_match("a*b", "a" + "\n" + "b") to be yes
    expect sys_path_walk.glob_match("a?b", "a" + "\n" + "b") to be yes
    expect sys_path_walk.glob_match("**", "a" + "\n" + "b") to be yes
    expect sys_path_walk.glob_match("src/*", "src/a" + "\n" + "b") to be yes
    expect sys_path_walk.glob_match("?", "é") to be yes
    expect sys_path_walk.glob_match("??", "é") to be no
    expect sys_path_walk.glob_match("?", "😀") to be yes
    expect sys_path_walk.glob_match("[é]", "é") to be yes
    expect sys_path_walk.glob_match("é*", "éé") to be yes
    expect sys_path_walk.glob_match("[a-z]", "é") to be no
end
test "glob_match path classes never cross slashes"
    import sys_path_walk
    expect sys_path_walk.glob_match("src/[a/]b", "src/ab") to be yes
    expect sys_path_walk.glob_match("src/[a/]b", "src//b") to be no
    expect sys_path_walk.glob_match("src/[!/]b", "src/ab") to be yes
    expect sys_path_walk.glob_match("src/[!/]b", "src//b") to be no
    expect sys_path_walk.glob_match("src/[.-0]b", "src//b") to be no
    expect sys_path_walk.glob_match("src/[.-0]b", "src/.b") to be yes
    expect sys_path_walk.glob_match("src/[.-0]b", "src/0b") to be yes
    expect sys_path_walk.glob_match("[/]", "/") to be no
    expect sys_path_walk.glob_match("[/]", "a") to be no
    expect sys_path_walk.glob_to_regex("src/[a/]b") to be "\\Asrc/[a]b\\z"
end
test "glob_match brace branches share path mode from the original pattern"
    import sys_path_walk
    expect sys_path_walk.glob_match("{src/*.rb,*}", "src/a.rb") to be yes
    expect sys_path_walk.glob_match("{src/*.rb,*}", "a/b") to be no
    expect sys_path_walk.glob_match("{a/b,c?d}", "a/b") to be yes
    expect sys_path_walk.glob_match("{a/b,c?d}", "c/d") to be no
    expect sys_path_walk.glob_to_regex("{src/*.rb,*}") to be "\\A(?:src/[^/]*\\.rb|[^/]*)\\z"
end
test "glob_match handles literal metacharacter paths explicitly"
    import sys_path_walk
    expect sys_path_walk.glob_match("[abc]", "[abc]") to be no
    expect sys_path_walk.glob_match("\\[abc\\]", "[abc]") to be yes
    expect sys_path_walk.glob_match("\\[id\\].rb", "[id].rb") to be yes
    expect sys_path_walk.glob_match("\\[id\\].rb", "id.rb") to be no
    expect sys_path_walk.glob_match("[id].rb", "i.rb") to be yes
    expect sys_path_walk.glob_match("[id].rb", "id.rb") to be no
    expect sys_path_walk.glob_match("[id].rb", "x.rb") to be no
    expect sys_path_walk.glob_match("docs/\\[id\\].rb", "docs/[id].rb") to be yes
end
test "stress: ReDoS-style wildcard patterns terminate linearly"
    import sys_path_walk
    set pattern to ""
    for each i from 0 to 39
        set pattern to pattern + "*a"
    end
    set pattern to pattern + "b"
    set subject to ""
    for each i from 0 to 1999
        set subject to subject + "a"
    end
    expect sys_path_walk.glob_match(pattern, subject) to be no
    expect sys_path_walk.glob_match("*.rb", subject + ".rb") to be yes
end
test "stress: brace expansion guard boundary and overflow"
    import sys_path_walk
    set boundary to ""
    for each i from 0 to 3
        set boundary to boundary + "{0,1,2,3,4,5,6,7,8,9}"
    end
    set boundary_regex to sys_path_walk.glob_to_regex(boundary)
    expect text.contains(boundary_regex, "|") to be yes
    set overflow to boundary + "{a,b}"
    set message to ""
    try
        sys_path_walk.glob_to_regex(overflow)
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: brace expansion exceeds 10000 alternatives") to be yes
    set message to ""
    try
        sys_path_walk.glob_match(overflow, "0")
    catch error of Runtime
        set message to to_text(error)
    end
    expect text.contains(message, "sys_path_walk: brace expansion exceeds 10000 alternatives") to be yes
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
