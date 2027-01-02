// Tests for the sys_which package.
test "is_executable reads octal, numeric and fail-closed default permission information"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/a", kind: "file", mode: "755"}, {path: "/bin/b", kind: "file", mode: "644"}, {path: "/bin/c", kind: "file", mode: "100"}, {path: "/bin/d", kind: "file", mode: "010"}, {path: "/bin/e", kind: "file", mode: "001"}, {path: "/bin/f", kind: "file", mode: "0o700"}, {path: "/bin/g", kind: "file", mode: 493}, {path: "/bin/h", kind: "file", mode: 420}, {path: "/bin/i", kind: "file", executable: yes}, {path: "/bin/j", kind: "file", executable: no}, {path: "/bin/k", kind: "file"}, {path: "/bin/l", kind: "regular", mode: " 0755 "}, {path: "/bin/m", kind: "file", mode: "7777"}, {path: "/bin/n", kind: "file", mode: "0000"}]
    expect sys_which.is_executable("/bin/a", files) to be yes
    expect sys_which.is_executable("/bin/b", files) to be no
    expect sys_which.is_executable("/bin/c", files) to be no
    expect sys_which.is_executable("/bin/d", files) to be no
    expect sys_which.is_executable("/bin/e", files) to be yes
    expect sys_which.is_executable("/bin/f", files) to be no
    expect sys_which.is_executable("/bin/g", files) to be yes
    expect sys_which.is_executable("/bin/h", files) to be no
    expect sys_which.is_executable("/bin/i", files) to be yes
    expect sys_which.is_executable("/bin/j", files) to be no
    expect sys_which.is_executable("/bin/k", files) to be no
    expect sys_which.is_executable("/bin/l", files) to be yes
    expect sys_which.is_executable("/bin/m", files) to be yes
    expect sys_which.is_executable("/bin/n", files) to be no
end
test "missing execute metadata fails closed for records and text entries"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/untrusted", kind: "file"}, {path: "/bin/explicit", kind: "file", executable: yes}, {path: "/bin/mode", kind: "file", mode: "755"}]
    expect sys_which.is_executable("/bin/untrusted", files) to be no
    expect sys_which.find_in_path("untrusted", ["/bin"], files) to be nothing
    expect sys_which.which("untrusted", {PATH: "/bin"}, files) to be nothing
    expect sys_which.find_in_path("/bin/untrusted", [], files) to be nothing
    expect sys_which.is_executable("/bin/explicit", files) to be yes
    expect sys_which.is_executable("/bin/mode", files) to be yes
    set text_entries to ["/bin/untrusted", "/bin/explicit"]
    expect sys_which.is_executable("/bin/untrusted", text_entries) to be no
    expect sys_which.find_in_path("untrusted", ["/bin"], text_entries) to be nothing
    set empty_meta to collections.namedtuple(["/", "/bin", "/bin/empty"], [{kind: "directory", mode: "755"}, {kind: "directory", mode: "755"}, {}])
    expect sys_which.is_executable("/bin/empty", empty_meta) to be no
end
test "directories without search permission deny traversal"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/locked", kind: "directory", mode: "000"}, {path: "/locked/tool", kind: "file", mode: "755"}, {path: "/noexec", kind: "directory", executable: no}, {path: "/noexec/tool", kind: "file", mode: "755"}, {path: "/nowrite", kind: "directory", mode: "644"}, {path: "/nowrite/tool", kind: "file", mode: "755"}, {path: "/missingmeta", kind: "directory"}, {path: "/missingmeta/tool", kind: "file", mode: "755"}, {path: "/search", kind: "directory", mode: "705"}, {path: "/search/tool", kind: "file", mode: "755"}, {path: "/deep", kind: "directory", mode: "000"}, {path: "/deep/sub", kind: "directory", mode: "755"}, {path: "/deep/sub/tool", kind: "file", mode: "755"}]
    set denied_dirs to ["/locked", "/noexec", "/nowrite", "/missingmeta"]
    for each denied_dir in denied_dirs
        expect sys_which.is_executable(denied_dir + "/tool", files) to be no
        expect sys_which.find_in_path("tool", [denied_dir], files) to be nothing
        expect sys_which.which("tool", {PATH: denied_dir}, files) to be nothing
        expect sys_which.find_in_path(denied_dir + "/tool", [], files) to be nothing
    end
    expect sys_which.is_executable("/search/tool", files) to be yes
    expect sys_which.find_in_path("tool", ["/search"], files) to be "/search/tool"
    expect sys_which.which("tool", {PATH: "/search"}, files) to be "/search/tool"
    expect sys_which.is_executable("/deep/sub/tool", files) to be no
    expect sys_which.find_in_path("tool", ["/deep/sub"], files) to be nothing
end
test "is_executable rejects missing entries, directories and special files"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/dir", kind: "directory", mode: "755"}, {path: "/bin/fifo", kind: "fifo", executable: yes}, {path: "/bin/socket", kind: "socket", mode: "777"}, {path: "/bin/gone", kind: "file", executable: yes, exists: no}, {path: "/bin/zero", kind: "file", mode: 0}]
    expect sys_which.is_executable("/bin/dir", files) to be no
    expect sys_which.is_executable("/bin/fifo", files) to be no
    expect sys_which.is_executable("/bin/socket", files) to be no
    expect sys_which.is_executable("/bin/gone", files) to be no
    expect sys_which.is_executable("/bin/zero", files) to be no
    expect sys_which.is_executable("/bin/missing", files) to be no
    expect sys_which.is_executable("", files) to be no
end
test "non-directory intermediate components are not traversed"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/file", kind: "file", mode: "755"}, {path: "/file/child", kind: "file", mode: "755"}, {path: "/file/tool", kind: "file", mode: "755"}, {path: "/file/link", kind: "symlink", target: "/dir/tool"}, {path: "/dir", kind: "directory", mode: "755"}, {path: "/dir/tool", kind: "file", mode: "755"}, {path: "/link-file", kind: "symlink", target: "/file"}, {path: "/link-file/child", kind: "file", mode: "755"}]
    expect sys_which.is_executable("/file/child", files) to be no
    expect sys_which.find_in_path("/file/child", [], files) to be nothing
    expect sys_which.find_in_path("child", ["/file"], files) to be nothing
    expect sys_which.which("child", {PATH: "/file"}, files) to be nothing
    expect sys_which.find_in_path("tool", ["/file"], files) to be nothing
    expect sys_which.is_executable("/link-file/child", files) to be no
    expect sys_which.find_in_path("child", ["/link-file"], files) to be nothing
    expect sys_which.which("child", {PATH: "/link-file"}, files) to be nothing
    expect sys_which.find_in_path("/file/../dir/tool", [], files) to be nothing
    expect sys_which.is_executable("/file/../dir/tool", files) to be no
    expect sys_which.is_executable("/file/link", files) to be no
    expect sys_which.is_executable("/dir/tool", files) to be yes
end
test "is_executable follows absolute, relative and chained symbolic links"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/usr", kind: "directory", mode: "755"}, {path: "/usr/bin", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/real", kind: "file", mode: "755"}, {path: "/bin/noexec", kind: "file", mode: "644"}, {path: "/bin/tool", kind: "symlink", target: "real"}, {path: "/bin/noexec_link", kind: "symlink", target: "noexec"}, {path: "/usr/bin/relative", kind: "symlink", target: "../../bin/real"}, {path: "/bin/chain1", kind: "symlink", target: "chain2"}, {path: "/bin/chain2", kind: "symlink", target: "real"}, {path: "/bin/dangling", kind: "symlink", target: "missing"}, {path: "/bin/dirlink", kind: "symlink", target: "/bin"}, {path: "/bin/loop1", kind: "symlink", target: "loop2"}, {path: "/bin/loop2", kind: "symlink", target: "loop1"}, {path: "/bin/self", kind: "symlink", target: "self"}]
    expect sys_which.is_executable("/bin/tool", files) to be yes
    expect sys_which.is_executable("/bin/noexec_link", files) to be no
    expect sys_which.is_executable("/usr/bin/relative", files) to be yes
    expect sys_which.is_executable("/bin/chain1", files) to be yes
    expect sys_which.is_executable("/bin/dangling", files) to be no
    expect sys_which.is_executable("/bin/dirlink", files) to be no
    expect sys_which.is_executable("/bin/loop1", files) to be no
    expect sys_which.is_executable("/bin/self", files) to be no
end
test "is_executable and path search resolve symbolic links in intermediate directories"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/usr", kind: "directory", mode: "755"}, {path: "/bin", kind: "symlink", target: "/usr/bin"}, {path: "/usr/bin", kind: "directory", mode: "755"}, {path: "/usr/bin/tool", kind: "file", mode: "755"}, {path: "/usr/bin/noexec", kind: "file", mode: "644"}, {path: "/usr/bin/rel", kind: "symlink", target: "tool"}, {path: "/usr/bin/chain", kind: "symlink", target: "rel"}, {path: "/usr/bin/dirlink", kind: "symlink", target: "/usr/bin"}, {path: "/usr/bin/loop-a", kind: "symlink", target: "loop-b"}, {path: "/usr/bin/loop-b", kind: "symlink", target: "loop-a"}]
    expect sys_which.is_executable("/bin/tool", files) to be yes
    expect sys_which.is_executable("/bin/rel", files) to be yes
    expect sys_which.is_executable("/bin/chain", files) to be yes
    expect sys_which.is_executable("/bin/noexec", files) to be no
    expect sys_which.is_executable("/bin/dirlink", files) to be no
    expect sys_which.is_executable("/bin/loop-a", files) to be no
    expect sys_which.find_in_path("tool", ["/bin"], files) to be "/bin/tool"
    expect sys_which.which("tool", {PATH: "/bin"}, files) to be "/bin/tool"
    expect sys_which.find_in_path("/bin/tool", [], files) to be "/bin/tool"
    expect sys_which.find_in_path("tool", ["/bin/../bin"], files) to be "/bin/tool"
end
test "dot-dot after a symlinked parent uses the resolved directory"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/usr", kind: "directory", mode: "755"}, {path: "/bin", kind: "symlink", target: "/usr/bin"}, {path: "/usr/bin", kind: "directory", mode: "755"}, {path: "/usr/tool", kind: "file", mode: "755"}, {path: "/tool", kind: "file", mode: "644"}, {path: "/decoy", kind: "file", mode: "755"}, {path: "/usr/bin/plain", kind: "file", mode: "755"}]
    expect sys_which.find_in_path("/bin/../tool", [], files) to be "/usr/tool"
    expect sys_which.which("/bin/../tool", {PATH: "/nope"}, files) to be "/usr/tool"
    expect sys_which.is_executable("/bin/../tool", files) to be yes
    expect sys_which.find_in_path("tool", ["/bin/.."], files) to be "/usr/tool"
    expect sys_which.which("tool", {PATH: "/bin/.."}, files) to be "/usr/tool"
    expect sys_which.find_in_path("tool", ["/bin/../..", "/bin/.."], files) to be "/usr/tool"
    expect sys_which.find_in_path("plain", ["/bin"], files) to be "/bin/plain"
    expect sys_which.find_in_path("plain", ["/bin/../bin"], files) to be "/bin/plain"
    expect sys_which.find_in_path("/bin/../decoy", [], files) to be nothing
    expect sys_which.which("/bin/../decoy", {PATH: "/nope"}, files) to be nothing
    expect sys_which.is_executable("/bin/../decoy", files) to be no
    expect sys_which.find_in_path("decoy", ["/bin/.."], files) to be nothing
    expect sys_which.which("decoy", {PATH: "/bin/.."}, files) to be nothing
end
test "is_executable normalizes paths lexically before lookup"
    import sys_which
    set files to [{path: "/bin", kind: "directory", mode: "755"}, {path: "bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}, {path: "bin/relative", kind: "file", mode: "755"}, {path: "/", kind: "directory", mode: "755"}]
    expect sys_which.is_executable("//bin///tool", files) to be yes
    expect sys_which.is_executable("/bin/./tool", files) to be yes
    expect sys_which.is_executable("/bin/../bin/tool", files) to be yes
    expect sys_which.is_executable("./bin/relative", files) to be yes
    expect sys_which.is_executable("bin/../bin/relative", files) to be yes
    expect sys_which.is_executable("/", files) to be no
    expect sys_which.is_executable("///", files) to be no
end
test "find_in_path skips shadows that are not executable"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/usr", kind: "directory", mode: "755"}, {path: "/usr/bin", kind: "directory", mode: "755"}, {path: "/first", kind: "directory", mode: "755"}, {path: "/second", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/first/tool", kind: "file", mode: "644"}, {path: "/second/tool", kind: "file", mode: "755"}, {path: "/usr/bin/tool", kind: "file", mode: "755"}, {path: "/bin/other", kind: "file", mode: "705"}, {path: "/bin/dirname", kind: "directory", mode: "755"}]
    set dirs to ["/first", "/second", "/usr/bin"]
    expect sys_which.find_in_path("tool", dirs, files) to be "/second/tool"
    expect sys_which.find_in_path("tool", ["/usr/bin", "/second"], files) to be "/usr/bin/tool"
    expect sys_which.find_in_path("other", ["/bin"], files) to be "/bin/other"
    expect sys_which.find_in_path("dirname", ["/bin"], files) to be nothing
    expect sys_which.find_in_path("missing", dirs, files) to be nothing
end
test "find_in_path resolves symbolic links but returns the link path"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/real", kind: "directory", mode: "755"}, {path: "/real/bin", kind: "directory", mode: "755"}, {path: "/real/bin/tool", kind: "file", mode: "755"}, {path: "/first", kind: "directory", mode: "755"}, {path: "/first/tool", kind: "symlink", target: "/real/bin/tool"}, {path: "/second", kind: "directory", mode: "755"}, {path: "/second/tool", kind: "file", mode: "755"}]
    expect sys_which.find_in_path("tool", ["/first", "/second"], files) to be "/first/tool"
    expect sys_which.find_in_path("tool", ["/second"], files) to be "/second/tool"
end
test "find_in_path handles direct paths without searching PATH"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "bin", kind: "directory", mode: "755"}, {path: "tools", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}, {path: "bin/tool", kind: "file", mode: "755"}, {path: "/bin/noexec", kind: "file", mode: "644"}, {path: "tools/run", kind: "file", mode: "755"}, {path: "/bin/dir", kind: "directory", mode: "755"}]
    expect sys_which.find_in_path("/bin/tool", [], files) to be "/bin/tool"
    expect sys_which.find_in_path("bin/tool", [], files) to be "bin/tool"
    expect sys_which.find_in_path("./tools/run", [], files) to be "tools/run"
    expect sys_which.find_in_path("tools//run", [], files) to be "tools/run"
    expect sys_which.find_in_path("tools//run/", [], files) to be nothing
    expect sys_which.find_in_path("/bin/tool/", [], files) to be nothing
    expect sys_which.find_in_path("/bin/noexec", [], files) to be nothing
    expect sys_which.find_in_path("/bin/dir", [], files) to be nothing
    expect sys_which.find_in_path("nope/tool", [], files) to be nothing
end
test "find_in_path treats empty PATH entries as the current directory"
    import sys_which
    set files to [{path: "sub", kind: "directory", mode: "755"}, {path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "tool", kind: "file", mode: "755"}, {path: "sub/tool", kind: "file", mode: "755"}, {path: "/bin/other", kind: "file", mode: "755"}]
    expect sys_which.find_in_path("tool", "", files) to be "tool"
    expect sys_which.find_in_path("tool", ":", files) to be "tool"
    expect sys_which.find_in_path("tool", ":/bin", files) to be "tool"
    expect sys_which.find_in_path("tool", ["/nope", ""], files) to be "tool"
    expect sys_which.find_in_path("tool", "/nope", files) to be nothing
    expect sys_which.find_in_path("other", ["", "/bin"], files) to be "/bin/other"
end
test "find_in_path normalizes PATH directories"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/usr", kind: "directory", mode: "755"}, {path: "/usr/bin", kind: "directory", mode: "755"}, {path: "/usr/local", kind: "directory", mode: "755"}, {path: "sub", kind: "directory", mode: "755"}, {path: "/opt", kind: "directory", mode: "755"}, {path: "/opt/tools", kind: "directory", mode: "755"}, {path: "/usr/bin/tool", kind: "file", mode: "755"}, {path: "tool", kind: "file", mode: "755"}, {path: "/opt/tools/tool", kind: "file", mode: "755"}]
    expect sys_which.find_in_path("tool", ["/usr//bin/"], files) to be "/usr/bin/tool"
    expect sys_which.find_in_path("tool", ["/usr/local/../bin"], files) to be "/usr/bin/tool"
    expect sys_which.find_in_path("tool", ["."], files) to be "tool"
    expect sys_which.find_in_path("tool", ["./sub/.."], files) to be "tool"
    expect sys_which.find_in_path("tool", ["/opt/tools/"], files) to be "/opt/tools/tool"
end
test "which reads PATH from text, lists and environment records"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/usr", kind: "directory", mode: "755"}, {path: "/usr/bin", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/custom", kind: "directory", mode: "755"}, {path: "/custom/dir", kind: "directory", mode: "755"}, {path: "/usr/local", kind: "directory", mode: "755"}, {path: "/usr/local/bin", kind: "directory", mode: "755"}, {path: "/usr/bin/env", kind: "file", mode: "755"}, {path: "/bin/sh", kind: "file", mode: "755"}, {path: "/custom/dir/custom", kind: "file", mode: "755"}, {path: "/usr/local/bin/tool", kind: "file", mode: "755"}]
    expect sys_which.which("env", {PATH: "/bin:/usr/bin"}, files) to be "/usr/bin/env"
    expect sys_which.which("sh", {PATH: "/bin:/usr/bin"}, files) to be "/bin/sh"
    expect sys_which.which("custom", {PATH: ["/custom/dir"]}, files) to be "/custom/dir/custom"
    expect sys_which.which("custom", "/custom/dir", files) to be "/custom/dir/custom"
    expect sys_which.which("custom", ["/custom/dir"], files) to be "/custom/dir/custom"
    expect sys_which.which("env", {Path: "/usr/bin"}, files) to be "/usr/bin/env"
    expect sys_which.which("env", {path: "/usr/bin"}, files) to be "/usr/bin/env"
    expect sys_which.which("tool", {PATH: "/usr/local/bin"}, files) to be "/usr/local/bin/tool"
    expect sys_which.which("missing", {PATH: "/bin:/usr/bin"}, files) to be nothing
    expect sys_which.which("env", {PATH: []}, files) to be nothing
end
test "which falls back to the default search path when PATH is absent"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/usr", kind: "directory", mode: "755"}, {path: "/usr/local", kind: "directory", mode: "755"}, {path: "/usr/local/bin", kind: "directory", mode: "755"}, {path: "/usr/bin", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/sbin", kind: "directory", mode: "755"}, {path: "/usr/local/bin/tool", kind: "file", mode: "755"}, {path: "/usr/bin/tool2", kind: "file", mode: "755"}, {path: "/bin/tool3", kind: "file", mode: "755"}, {path: "/sbin/tool4", kind: "file", mode: "755"}]
    expect sys_which.which("tool", {}, files) to be "/usr/local/bin/tool"
    expect sys_which.which("tool", nothing, files) to be "/usr/local/bin/tool"
    expect sys_which.which("tool2", {}, files) to be "/usr/bin/tool2"
    expect sys_which.which("tool3", {}, files) to be "/bin/tool3"
    expect sys_which.which("tool4", {}, files) to be "/sbin/tool4"
end
test "which supports direct paths and ignores the environment"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "bin", kind: "directory", mode: "755"}, {path: "tools", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}, {path: "bin/tool", kind: "file", mode: "755"}, {path: "/bin/noexec", kind: "file", mode: "644"}, {path: "tools/run", kind: "file", mode: "755"}, {path: "/bin/dir", kind: "directory", mode: "755"}]
    expect sys_which.which("/bin/tool", {PATH: "/nope"}, files) to be "/bin/tool"
    expect sys_which.which("bin/tool", {PATH: "/nope"}, files) to be "bin/tool"
    expect sys_which.which("./tools/run", {PATH: "/nope"}, files) to be "tools/run"
    expect sys_which.which("/bin/noexec", {PATH: "/bin"}, files) to be nothing
    expect sys_which.which("/bin/dir", {PATH: "/bin"}, files) to be nothing
    expect sys_which.which("nope/tool", {PATH: "/bin"}, files) to be nothing
end
test "which ignores invalid environments for direct paths"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}]
    expect sys_which.which("/bin/tool", 42, files) to be "/bin/tool"
    expect sys_which.which("/bin/tool", {PATH: 42}, files) to be "/bin/tool"
    expect sys_which.which("/bin/tool/", 42, files) to be nothing
    set rejected to no
    try
        sys_which.which("tool", 42, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.which("tool", {PATH: 42}, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "which distinguishes empty PATH text from empty PATH entries"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "tool", kind: "file", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}]
    expect sys_which.which("tool", {PATH: ""}, files) to be "tool"
    expect sys_which.which("tool", "", files) to be "tool"
    expect sys_which.which("tool", {PATH: ":/bin"}, files) to be "tool"
    expect sys_which.which("tool", [""], files) to be "tool"
    expect sys_which.which("tool", {PATH: [""]}, files) to be "tool"
    expect sys_which.find_in_path("tool", "", files) to be "tool"
end
test "trailing separators on direct paths and link targets are rejected"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}, {path: "/bin/tool-link", kind: "symlink", target: "tool"}, {path: "/bin/slash-link", kind: "symlink", target: "tool/"}, {path: "/bin/abs-slash", kind: "symlink", target: "/bin/tool/"}]
    expect sys_which.find_in_path("/bin/tool/", [], files) to be nothing
    expect sys_which.find_in_path("/bin/tool//", [], files) to be nothing
    expect sys_which.which("/bin/tool/", {PATH: "/nope"}, files) to be nothing
    expect sys_which.is_executable("/bin/tool/", files) to be no
    expect sys_which.is_executable("/bin/tool-link", files) to be yes
    expect sys_which.is_executable("/bin/slash-link", files) to be no
    expect sys_which.is_executable("/bin/abs-slash", files) to be no
end
test "which preserves PATH order and first executable wins"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/a", kind: "directory", mode: "755"}, {path: "/b", kind: "directory", mode: "755"}, {path: "/c", kind: "directory", mode: "755"}, {path: "/a/tool", kind: "file", mode: "755"}, {path: "/b/tool", kind: "file", mode: "755"}, {path: "/c/tool", kind: "file", mode: "644"}]
    expect sys_which.which("tool", {PATH: "/a:/b"}, files) to be "/a/tool"
    expect sys_which.which("tool", {PATH: "/b:/a"}, files) to be "/b/tool"
    expect sys_which.which("tool", {PATH: "/c:/b"}, files) to be "/b/tool"
    expect sys_which.which("tool", {PATH: "/c:/c"}, files) to be nothing
end
test "empty commands return nothing without touching the snapshot"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}]
    expect sys_which.find_in_path("", ["/bin"], files) to be nothing
    expect sys_which.which("", {PATH: "/bin"}, files) to be nothing
    expect sys_which.find_in_path("", [], files) to be nothing
    expect sys_which.which("", [], files) to be nothing
    expect sys_which.which("", 42, files) to be nothing
    expect sys_which.which("", {PATH: 42}, files) to be nothing
    expect sys_which.which("", nothing, files) to be nothing
end
test "text entries fail closed and record map snapshots are accepted"
    import sys_which
    set text_files to ["/bin/a", "b/c"]
    expect sys_which.is_executable("/bin/a", text_files) to be no
    expect sys_which.find_in_path("a", ["/bin"], text_files) to be nothing
    expect sys_which.find_in_path("c", ["b"], text_files) to be nothing
    set text_wrapper to {entries: ["/bin/a", "b/c"]}
    expect sys_which.is_executable("/bin/a", text_wrapper) to be no
    expect sys_which.find_in_path("a", ["/bin"], text_wrapper) to be nothing
    set map to collections.namedtuple(["/", "/bin", "/bin/tool", "/bin/dir", "/bin/noexec"], [{kind: "directory", mode: "755"}, {kind: "directory", mode: "755"}, {kind: "file", mode: "755"}, {kind: "directory", mode: "755"}, {kind: "file", executable: no}])
    expect sys_which.is_executable("/bin/tool", map) to be yes
    expect sys_which.is_executable("/bin/dir", map) to be no
    expect sys_which.is_executable("/bin/noexec", map) to be no
    expect sys_which.which("tool", {PATH: "/bin"}, map) to be "/bin/tool"
    set simple_map to {ls: yes, bin: "directory", cat: 493, sh: 420, gone: no}
    expect sys_which.is_executable("ls", simple_map) to be yes
    expect sys_which.is_executable("bin", simple_map) to be no
    expect sys_which.is_executable("cat", simple_map) to be yes
    expect sys_which.is_executable("sh", simple_map) to be no
    expect sys_which.is_executable("gone", simple_map) to be no
    set octal_map to {tool: "755", other: "0644", prefixed: "0o705"}
    expect sys_which.is_executable("tool", octal_map) to be yes
    expect sys_which.is_executable("other", octal_map) to be no
    expect sys_which.is_executable("prefixed", octal_map) to be yes
end
test "single entry records and entries wrappers are accepted"
    import sys_which
    set single to {entries: [{path: "/", kind: "directory", mode: "755"}, {path: "/opt", kind: "directory", mode: "755"}, {path: "/opt/tool", kind: "file", executable: yes}], path: "/opt/tool", kind: "file", executable: yes}
    expect sys_which.is_executable("/opt/tool", single) to be yes
    expect sys_which.which("tool", {PATH: "/opt"}, single) to be "/opt/tool"
    set wrapper to {entries: [{path: "/", kind: "directory", mode: "755"}, {path: "/a", kind: "directory", mode: "755"}, {path: "/a/b", kind: "file", mode: "755"}]}
    expect sys_which.is_executable("/a/b", wrapper) to be yes
    expect sys_which.which("b", {PATH: "/a"}, wrapper) to be "/a/b"
    set empty_wrapper to {entries: []}
    expect sys_which.which("b", {PATH: "/a"}, empty_wrapper) to be nothing
end
test "boolean metadata accepts Redblue and textual spellings"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/one", kind: "file", executable: "true"}, {path: "/bin/two", kind: "file", executable: "false"}, {path: "/bin/three", kind: "file", executable: 1}, {path: "/bin/four", kind: "file", executable: 0}, {path: "/bin/five", kind: "file", executable: "on"}, {path: "/bin/six", kind: "file", executable: "off"}, {path: "/bin/seven", kind: "file", executable: "YES"}]
    expect sys_which.is_executable("/bin/one", files) to be yes
    expect sys_which.is_executable("/bin/two", files) to be no
    expect sys_which.is_executable("/bin/three", files) to be yes
    expect sys_which.is_executable("/bin/four", files) to be no
    expect sys_which.is_executable("/bin/five", files) to be yes
    expect sys_which.is_executable("/bin/six", files) to be no
    expect sys_which.is_executable("/bin/seven", files) to be yes
    set kind_dir to {entries: [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/dir", kind: "directory", mode: "755"}]}
    expect sys_which.is_executable("/bin/dir", kind_dir) to be no
    set kind_file to {entries: [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/file", kind: "file", directory: no, mode: "755"}]}
    expect sys_which.is_executable("/bin/file", kind_file) to be yes
end
test "public functions reject non-text arguments and NUL characters"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}]
    set rejected to no
    try
        sys_which.find_in_path(1, ["/bin"], files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.find_in_path(nothing, ["/bin"], files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.which(1, {PATH: "/bin"}, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable(1, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable(nothing, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_which.find_in_path("to" + nul + "ol", ["/bin"], files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool" + nul, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.find_in_path("tool", ["/bin" + nul], files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.which("tool", {PATH: "/bin" + nul}, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "public functions reject malformed PATH and filesystem arguments"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}]
    set rejected to no
    try
        sys_which.find_in_path("tool", 42, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.find_in_path("tool", {PATH: "/bin"}, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.find_in_path("tool", ["/bin", 7], files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.which("tool", 42, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.which("tool", {PATH: 42}, files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.find_in_path("tool", ["/bin"], "not a snapshot")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", 42)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.which("tool", {PATH: "/bin"}, nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.which("tool", [], files)
    catch problem
        set rejected to yes
    end
    expect rejected to be no
    expect sys_which.which("tool", [], files) to be nothing
end
test "snapshot metadata errors are reported"
    import sys_which
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "abc"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "8888"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: 4096}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: -1}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: 1.5}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "wormhole"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", executable: "maybe"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", exists: "maybe"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{kind: "file"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "", kind: "file"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "symlink"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "symlink", target: ""}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: 42}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: 42, kind: "file"}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set invalid_missing to [{path: "/bin/tool", exists: no, kind: 42}, {path: "/bin/tool", exists: no, kind: "wormhole"}, {path: "/bin/tool", exists: no, mode: "abc"}, {path: "/bin/tool", exists: no, mode: -1}, {path: "/bin/tool", exists: no, executable: "maybe"}, {path: "/bin/tool", exists: no, kind: "symlink", target: 42}, {path: "/bin/tool", exists: no, kind: "symlink"}]
    for each invalid_entry in invalid_missing
        set rejected to no
        try
            sys_which.is_executable("/bin/tool", [invalid_entry])
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "deep symlink chains terminate and very long loops are rejected"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/link0", kind: "symlink", target: "/link1"}, {path: "/link1", kind: "symlink", target: "/link2"}]
    for each index from 2 to 39
        set files to push(files, {path: "/link" + to_text(index), kind: "symlink", target: "/link" + to_text(index + 1)})
    end
    set files to push(files, {path: "/link40", kind: "file", mode: "755"})
    expect sys_which.is_executable("/link0", files) to be yes
    set too_deep to []
    for each index from 0 to 40
        set too_deep to push(too_deep, {path: "/deep" + to_text(index), kind: "symlink", target: "/deep" + to_text(index + 1)})
    end
    set too_deep to push(too_deep, {path: "/deep41", kind: "file", mode: "755"})
    expect sys_which.is_executable("/deep0", too_deep) to be no
    set loop_files to []
    for each index from 0 to 59
        set loop_files to push(loop_files, {path: "/loop" + to_text(index), kind: "symlink", target: "/loop" + to_text((index + 1) % 60)})
    end
    expect sys_which.is_executable("/loop0", loop_files) to be no
end
test "stress: long PATH lists and large snapshots remain deterministic"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/opt", kind: "directory", mode: "755"}]
    set dirs to []
    for each index from 0 to 199
        set directory to "/opt/d" + to_text(index)
        set dirs to push(dirs, directory)
        set files to push(files, {path: directory, kind: "directory", mode: "755"})
        set files to push(files, {path: directory + "/tool" + to_text(index), kind: "file", mode: "755"})
    end
    expect sys_which.find_in_path("tool199", dirs, files) to be "/opt/d199/tool199"
    expect sys_which.which("tool199", {PATH: dirs}, files) to be "/opt/d199/tool199"
    expect sys_which.which("missing", {PATH: dirs}, files) to be nothing
    set long_name to "tool"
    for each index from 0 to 199
        set long_name to long_name + "x"
    end
    set files to push(files, {path: "/opt/d0/" + long_name, kind: "file", mode: "755"})
    expect sys_which.find_in_path(long_name, ["/opt/d0"], files) to be "/opt/d0/" + long_name
end
test "case and alias metadata remain predictable"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/link", kind: "LINK", target: "target"}, {path: "/bin/target", kind: "REGULAR", mode: "0755"}, {path: "/bin/removed", kind: "file", mode: "755", exists: no}, {path: "/bin/alias", kind: "file", mode: "0O755"}]
    expect sys_which.is_executable("/bin/link", files) to be yes
    expect sys_which.is_executable("/bin/target", files) to be yes
    expect sys_which.is_executable("/bin/removed", files) to be no
    expect sys_which.is_executable("/bin/alias", files) to be yes
    set bad_files to [{path: "/bin/bad", kind: "file", mode: "0b11"}]
    set rejected to no
    try
        sys_which.is_executable("/bin/bad", bad_files)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "documented metadata aliases are honored"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {name: "/bin/named", kind: "file", mode: "755"}, {filename: "/bin/filed", type: "file", permissions: "755"}, {path: "/bin/typed-dir", type: "directory", permissions: "755"}, {path: "/bin/flag-x-no", kind: "file", x: no, mode: "644"}, {path: "/bin/flag-x-yes", kind: "file", x: yes, mode: "745"}, {path: "/bin/flag-exec-no", kind: "file", is_executable: no, mode: "644"}, {path: "/bin/flag-exec-yes", kind: "file", is_executable: yes, mode: "745"}, {path: "/bin/dir-alias", is_directory: yes, mode: "755"}, {path: "/bin/dir-alias-no", dir: no, mode: "755"}, {path: "/bin/dir-alias-yes", dir: yes, mode: "755"}, {path: "/bin/dest-link", kind: "symlink", destination: "named"}, {path: "/bin/points-link", kind: "symlink", points_to: "filed"}]
    expect sys_which.is_executable("/bin/named", files) to be yes
    expect sys_which.is_executable("/bin/filed", files) to be yes
    expect sys_which.is_executable("/bin/typed-dir", files) to be no
    expect sys_which.is_executable("/bin/flag-x-no", files) to be no
    expect sys_which.is_executable("/bin/flag-x-yes", files) to be yes
    expect sys_which.is_executable("/bin/flag-exec-no", files) to be no
    expect sys_which.is_executable("/bin/flag-exec-yes", files) to be yes
    expect sys_which.is_executable("/bin/dir-alias", files) to be no
    expect sys_which.is_executable("/bin/dir-alias-no", files) to be yes
    expect sys_which.is_executable("/bin/dir-alias-yes", files) to be no
    expect sys_which.is_executable("/bin/dest-link", files) to be yes
    expect sys_which.is_executable("/bin/points-link", files) to be yes
    expect sys_which.find_in_path("named", ["/bin"], files) to be "/bin/named"
    expect sys_which.which("filed", {PATH: "/bin"}, files) to be "/bin/filed"
end
test "malformed snapshot paths and map metadata are rejected"
    import sys_which
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", ["/bin/to" + nul + "ol"])
    catch error of Runtime problem
        expect text.contains(problem.message, "sys_which:") to be yes
        expect text.contains(problem.message, "filesystem entry 0 path") to be yes
        expect text.contains(problem.message, "NUL") to be yes
        expect length(problem.message) <= 1024 to be yes
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "symlink", target: "to" + nul + "ol"}])
    catch error of Runtime problem
        expect text.contains(problem.message, "sys_which:") to be yes
        expect text.contains(problem.message, "symlink target") to be yes
        expect text.contains(problem.message, "NUL") to be yes
        expect length(problem.message) <= 1024 to be yes
        set rejected to yes
    end
    expect rejected to be yes
    set nul_key_map to collections.namedtuple(["/bin/to" + nul + "ol"], [{kind: "file", mode: "755"}])
    set rejected to no
    try
        sys_which.is_executable("/bin/tool", nul_key_map)
    catch error of Runtime problem
        expect text.contains(problem.message, "sys_which:") to be yes
        expect text.contains(problem.message, "filesystem entry 0 path") to be yes
        expect text.contains(problem.message, "NUL") to be yes
        expect length(problem.message) <= 1024 to be yes
        set rejected to yes
    end
    expect rejected to be yes
    set invalid_maps to [collections.namedtuple(["/", "/bin", "/bin/tool"], [{kind: "directory", mode: "755"}, {kind: "directory", mode: "755"}, nothing]), collections.namedtuple(["/", "/bin", "/bin/tool"], [{kind: "directory", mode: "755"}, {kind: "directory", mode: "755"}, 1.5]), collections.namedtuple(["/", "/bin", "/bin/tool"], [{kind: "directory", mode: "755"}, {kind: "directory", mode: "755"}, [1, 2]]), collections.namedtuple(["/", "/bin", "/bin/tool"], [{kind: "directory", mode: "755"}, {kind: "directory", mode: "755"}, {kind: "file", mode: "abc"}])]
    set invalid_map_messages to ["metadata must be a record", "mode must be a whole number", "metadata must be a record", "mode may only contain octal digits"]
    for each invalid_index from 0 to length(invalid_maps) - 1
        set invalid_map to invalid_maps[invalid_index]
        set expected_message to invalid_map_messages[invalid_index]
        set rejected to no
        try
            sys_which.is_executable("/bin/tool", invalid_map)
        catch error of Runtime problem
            expect text.contains(problem.message, "sys_which:") to be yes
            expect text.contains(problem.message, "filesystem entry 2") to be yes
            expect text.contains(problem.message, expected_message) to be yes
            expect length(problem.message) <= 1024 to be yes
            set rejected to yes
        end
        expect rejected to be yes
    end
    set bad_entries to [{entries: "not a list"}]
    for each bad_entry in bad_entries
        set rejected to no
        try
            sys_which.is_executable("/bin/tool", bad_entry)
        catch error of Runtime problem
            expect text.contains(problem.message, "sys_which:") to be yes
            expect text.contains(problem.message, "unknown file kind") to be yes
            expect length(problem.message) <= 1024 to be yes
            set rejected to yes
        end
        expect rejected to be yes
    end
    set entries_map to {entries: {kind: "file", mode: "755"}}
    expect sys_which.is_executable("entries", entries_map) to be yes
    expect sys_which.find_in_path("entries", [""], entries_map) to be "entries"
    set entries_dir_map to {entries: {kind: "directory", mode: "755"}}
    expect sys_which.is_executable("entries", entries_dir_map) to be no
    set entries_mode_map to {entries: 493}
    expect sys_which.is_executable("entries", entries_mode_map) to be yes
    set single_gone to {path: "/bin/tool", exists: no}
    expect sys_which.is_executable("/bin/tool", single_gone) to be no
    expect sys_which.find_in_path("tool", ["/bin"], single_gone) to be nothing
end
test "single entry records reject non-text and NUL paths under all public APIs"
    import sys_which
    set nul to bytes.text([0])
    set bad_snapshots to [{path: 42, kind: "file"}, {path: yes}, {name: {kind: "file"}}, {filename: no}, {path: "/bin/to" + nul + "ol", kind: "file", mode: "755"}, {name: "/bin/to" + nul + "ol", kind: "file"}]
    set bad_snapshot_messages to ["path must be text", "path must be text", "path must be text", "path must be text", "NUL", "NUL"]
    for each snapshot_index from 0 to length(bad_snapshots) - 1
        set bad_snapshot to bad_snapshots[snapshot_index]
        set expected_snapshot_message to bad_snapshot_messages[snapshot_index]
        set rejected to no
        try
            sys_which.find_in_path("tool", ["/bin"], bad_snapshot)
        catch error of Runtime problem
            expect text.contains(problem.message, "sys_which:") to be yes
            expect text.contains(problem.message, "filesystem entry") to be yes
            expect text.contains(problem.message, "path") to be yes
            expect text.contains(problem.message, expected_snapshot_message) to be yes
            expect length(problem.message) <= 1024 to be yes
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            sys_which.which("tool", {PATH: "/bin"}, bad_snapshot)
        catch error of Runtime problem
            expect text.contains(problem.message, "sys_which:") to be yes
            expect text.contains(problem.message, "filesystem entry") to be yes
            expect text.contains(problem.message, "path") to be yes
            expect text.contains(problem.message, expected_snapshot_message) to be yes
            expect length(problem.message) <= 1024 to be yes
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            sys_which.is_executable("/bin/tool", bad_snapshot)
        catch error of Runtime problem
            expect text.contains(problem.message, "sys_which:") to be yes
            expect text.contains(problem.message, "filesystem entry") to be yes
            expect text.contains(problem.message, "path") to be yes
            expect text.contains(problem.message, expected_snapshot_message) to be yes
            expect length(problem.message) <= 1024 to be yes
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "directory and final symlink chains share the same hop budget"
    import sys_which
    set prefix_files to [{path: "/", kind: "directory", mode: "755"}]
    for each index from 0 to 19
        set prefix_files to push(prefix_files, {path: "/p" + to_text(index), kind: "symlink", target: "/p" + to_text(index + 1)})
    end
    set prefix_files to push(prefix_files, {path: "/p20", kind: "directory", mode: "755"})
    for each index from 0 to 19
        set prefix_files to push(prefix_files, {path: "/p20/t" + to_text(index), kind: "symlink", target: "t" + to_text(index + 1)})
    end
    set prefix_files to push(prefix_files, {path: "/p20/t20", kind: "file", mode: "755"})
    expect sys_which.is_executable("/p0/t0", prefix_files) to be yes
    expect sys_which.which("t0", {PATH: "/p0"}, prefix_files) to be "/p0/t0"
    set too_many_files to [{path: "/", kind: "directory", mode: "755"}]
    for each index from 0 to 24
        set too_many_files to push(too_many_files, {path: "/q" + to_text(index), kind: "symlink", target: "/q" + to_text(index + 1)})
    end
    set too_many_files to push(too_many_files, {path: "/q25", kind: "directory", mode: "755"})
    for each index from 0 to 24
        set too_many_files to push(too_many_files, {path: "/q25/u" + to_text(index), kind: "symlink", target: "u" + to_text(index + 1)})
    end
    set too_many_files to push(too_many_files, {path: "/q25/u25", kind: "file", mode: "755"})
    expect sys_which.is_executable("/q0/u0", too_many_files) to be no
    set full_prefix_files to [{path: "/", kind: "directory", mode: "755"}]
    for each index from 0 to 39
        set full_prefix_files to push(full_prefix_files, {path: "/r" + to_text(index), kind: "symlink", target: "/r" + to_text(index + 1)})
    end
    set full_prefix_files to push(full_prefix_files, {path: "/r40", kind: "directory", mode: "755"})
    set full_prefix_files to push(full_prefix_files, {path: "/r40/v0", kind: "symlink", target: "v1"})
    set full_prefix_files to push(full_prefix_files, {path: "/r40/v1", kind: "file", mode: "755"})
    expect sys_which.is_executable("/r0/v0", full_prefix_files) to be no
end
test "final dot and dot-dot components are rejected before normalization"
    import sys_which
    set files to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}, {path: "/bin/ok-dot", kind: "symlink", target: "./tool"}, {path: "/bin/ok-parent", kind: "symlink", target: "sub/../tool"}, {path: "/bin/sub", kind: "directory", mode: "755"}, {path: "/bin/link-dot", kind: "symlink", target: "tool/."}, {path: "/bin/link-dotdot", kind: "symlink", target: "tool/.."}, {path: "/bin/link-abs-dot", kind: "symlink", target: "/bin/tool/."}, {path: "/bin/link-dot-slash", kind: "symlink", target: "tool/./"}]
    expect sys_which.find_in_path("/bin/tool/.", [], files) to be nothing
    expect sys_which.find_in_path("/bin/tool/..", [], files) to be nothing
    expect sys_which.find_in_path("/bin/./tool", [], files) to be "/bin/tool"
    expect sys_which.which("/bin/tool/.", {}, files) to be nothing
    expect sys_which.which("/bin/tool/..", {PATH: "/nope"}, files) to be nothing
    expect sys_which.is_executable("/bin/tool/.", files) to be no
    expect sys_which.is_executable("/bin/tool/..", files) to be no
    expect sys_which.is_executable("/bin/./tool", files) to be yes
    expect sys_which.is_executable("/bin/link-dot", files) to be no
    expect sys_which.is_executable("/bin/link-dotdot", files) to be no
    expect sys_which.is_executable("/bin/link-abs-dot", files) to be no
    expect sys_which.is_executable("/bin/link-dot-slash", files) to be no
    expect sys_which.is_executable("/bin/ok-dot", files) to be yes
    expect sys_which.is_executable("/bin/ok-parent", files) to be yes
end

test "missing root metadata fails closed for absolute paths"
    import sys_which
    set no_root to [{path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}]
    expect sys_which.is_executable("/bin/tool", no_root) to be no
    expect sys_which.find_in_path("tool", ["/bin"], no_root) to be nothing
    expect sys_which.which("tool", {PATH: "/bin"}, no_root) to be nothing
    expect sys_which.find_in_path("/bin/tool", [], no_root) to be nothing
    set with_root to [{path: "/", kind: "directory", mode: "755"}, {path: "/bin", kind: "directory", mode: "755"}, {path: "/bin/tool", kind: "file", mode: "755"}]
    expect sys_which.is_executable("/bin/tool", with_root) to be yes
end
