test "semver_parse reads releases and preserves build metadata"
    import data_semver_parse to S
    set release to S.semver_parse("1.2.3")
    expect release.major to be 1
    expect release.minor to be 2
    expect release.patch to be 3
    expect release.prerelease to be []
    expect release.build to be []
    expect release.text to be "1.2.3"
    set preview to S.semver_parse("1.2.3-alpha.1+build.5")
    expect preview.major to be 1
    expect preview.minor to be 2
    expect preview.patch to be 3
    expect preview.prerelease to be ["alpha", "1"]
    expect preview.prerelease_ids to be ["alpha", 1]
    expect preview.prerelease_text to be "alpha.1"
    expect preview.build to be ["build", "5"]
    expect preview.build_text to be "build.5"
    expect preview.text to be "1.2.3-alpha.1+build.5"
    expect S.semver_parse("0.0.0").text to be "0.0.0"
    expect S.semver_parse("1.0.0-x-y-z.--").prerelease to be ["x-y-z", "--"]
end
test "semver_parse accepts whitespace and conventional prefixes"
    import data_semver_parse to S
    expect S.semver_parse(" v1.2.3-beta ").text to be "1.2.3-beta"
    expect S.semver_parse("=1.2.3").text to be "1.2.3"
    expect S.semver_parse("\t2.3.4+build\n").text to be "2.3.4+build"
end
test "semver_parse rejects malformed versions"
    import data_semver_parse to S
    for each bad in ["", "   ", "1", "1.2", "1.2.3.4", "01.2.3", "1.02.3", "1.2.03", "1.2.3-01", "1.2.3-", "1.2.3+", "1.2.3-alpha..1", "1.2.3+build..1", "1.2.3-alpha_beta", "1.2.3+bad_thing", "1.2.3+build+2"]
        set rejected to no
        try
            S.semver_parse(bad)
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
    set rejected to no
    try
        S.semver_parse(123)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_compare orders core components"
    import data_semver_parse to S
    expect S.semver_compare("1.0.0", "2.0.0") to be -1
    expect S.semver_compare("2.0.0", "1.0.0") to be 1
    expect S.semver_compare("1.0.0", "1.1.0") to be -1
    expect S.semver_compare("1.10.0", "1.9.9") to be 1
    expect S.semver_compare("1.2.3", "1.2.3") to be 0
    expect S.semver_compare("v1.2.3", "1.2.3") to be 0
end
test "semver_compare follows prerelease precedence and ignores build metadata"
    import data_semver_parse to S
    expect S.semver_compare("1.0.0-alpha", "1.0.0") to be -1
    expect S.semver_compare("1.0.0", "1.0.0-alpha") to be 1
    expect S.semver_compare("1.0.0-alpha", "1.0.0-alpha.1") to be -1
    expect S.semver_compare("1.0.0-alpha.1", "1.0.0-alpha.beta") to be -1
    expect S.semver_compare("1.0.0-alpha.beta", "1.0.0-beta") to be -1
    expect S.semver_compare("1.0.0-beta", "1.0.0-beta.2") to be -1
    expect S.semver_compare("1.0.0-beta.2", "1.0.0-beta.11") to be -1
    expect S.semver_compare("1.0.0-beta.11", "1.0.0-rc.1") to be -1
    expect S.semver_compare("1.0.0-rc.1", "1.0.0") to be -1
    expect S.semver_compare("1.0.0-2", "1.0.0-10") to be -1
    expect S.semver_compare("1.0.0-1", "1.0.0-alpha") to be -1
    expect S.semver_compare("1.2.3+build.1", "1.2.3+build.2") to be 0
    expect S.semver_compare("1.2.3-alpha.1+build.5", "1.2.3-alpha.1+other.9") to be 0
end
test "semver_compare accepts parsed records"
    import data_semver_parse to S
    set lower to S.semver_parse("1.2.3")
    set higher to S.semver_parse("1.2.4")
    expect S.semver_compare(lower, higher) to be -1
    expect S.semver_compare(higher, lower) to be 1
    expect S.semver_compare(lower, lower) to be 0
    expect S.semver_compare(S.semver_parse("1.2.4-rc.1"), higher) to be -1
end
test "semver_is_valid reports validity without raising"
    import data_semver_parse to S
    expect S.semver_is_valid("1.2.3") to be yes
    expect S.semver_is_valid("1.2.3-alpha.1+build.5") to be yes
    expect S.semver_is_valid("0.0.0") to be yes
    expect S.semver_is_valid("1.2") to be no
    expect S.semver_is_valid("01.2.3") to be no
    expect S.semver_is_valid("1.2.3-01") to be no
    expect S.semver_is_valid("1.2.3-") to be no
    expect S.semver_is_valid("1.2.3+bad_thing") to be no
    expect S.semver_is_valid("") to be no
    expect S.semver_is_valid(nothing) to be no
end
test "semver_satisfies applies caret ranges"
    import data_semver_parse to S
    expect S.semver_satisfies("1.2.3", "^1.2.3") to be yes
    expect S.semver_satisfies("1.9.0", "^1.2") to be yes
    expect S.semver_satisfies("2.0.0", "^1.2") to be no
    expect S.semver_satisfies("1.2.2", "^1.2.3") to be no
    expect S.semver_satisfies("0.2.9", "^0.2.3") to be yes
    expect S.semver_satisfies("0.3.0", "^0.2.3") to be no
    expect S.semver_satisfies("0.0.3", "^0.0.3") to be yes
    expect S.semver_satisfies("0.0.4", "^0.0.3") to be no
    expect S.semver_satisfies("0.9.9", "^0") to be yes
    expect S.semver_satisfies("1.0.0", "^0") to be no
end
test "semver_satisfies applies tilde ranges"
    import data_semver_parse to S
    expect S.semver_satisfies("1.2.9", "~1.2.3") to be yes
    expect S.semver_satisfies("1.3.0", "~1.2.3") to be no
    expect S.semver_satisfies("1.2.2", "~1.2.3") to be no
    expect S.semver_satisfies("1.2.9", "~1.2") to be yes
    expect S.semver_satisfies("1.3.0", "~1.2") to be no
    expect S.semver_satisfies("1.9.9", "~1") to be yes
    expect S.semver_satisfies("2.0.0", "~1") to be no
    expect S.semver_satisfies("1.2.9", "~>1.2.3") to be yes
end
test "semver_satisfies applies wildcard and comparator forms"
    import data_semver_parse to S
    expect S.semver_satisfies("9.9.9", "*") to be yes
    expect S.semver_satisfies("0.0.1", "x") to be yes
    expect S.semver_satisfies("1.9.9", "1.x") to be yes
    expect S.semver_satisfies("2.0.0", "1.x") to be no
    expect S.semver_satisfies("1.2.9", "1.2.x") to be yes
    expect S.semver_satisfies("1.3.0", "1.2.x") to be no
    expect S.semver_satisfies("1.2.3", "=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "==1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", ">=1.2.3") to be yes
    expect S.semver_satisfies("1.2.2", ">=1.2.3") to be no
    expect S.semver_satisfies("1.2.4", ">1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", ">1.2.3") to be no
    expect S.semver_satisfies("1.2.3", "<=1.2.3") to be yes
    expect S.semver_satisfies("1.2.4", "<=1.2.3") to be no
    expect S.semver_satisfies("1.2.3", "<1.2.4") to be yes
    expect S.semver_satisfies("1.5.0", ">=1.0.0 <2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", ">=1.0.0 <2.0.0") to be no
end
test "semver_satisfies applies hyphen and union ranges"
    import data_semver_parse to S
    expect S.semver_satisfies("1.5.0", "1.2.3 - 1.6.0") to be yes
    expect S.semver_satisfies("1.7.0", "1.2.3 - 1.6.0") to be no
    expect S.semver_satisfies("1.0.0", "1.0.0 || 2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", "1.0.0 || 2.0.0") to be yes
    expect S.semver_satisfies("1.5.0", "1.0.0 || 2.0.0") to be no
end
test "semver_satisfies rejects malformed and contradictory ranges"
    import data_semver_parse to S
    for each bad_range in [">=", "1.2.3 -", "1.2.3 - 2 - 3", "01.2.3", "~1.2.3-alpha..1", ">=1.2.3 garbage", "x.2.3", "1.x.3", "="]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", bad_range)
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each contradictory in [">=2.0.0 <1.0.0", ">1.0.0 <=1.0.0", "=1.0.0 =1.0.1", "=1.0.0 >1.0.0", ">1.0.0 <1.0.0"]
        set rejected to no
        try
            S.semver_satisfies("1.5.0", contradictory)
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
    set rejected to no
    try
        S.semver_satisfies("bad", "*")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_satisfies handles prerelease admission"
    import data_semver_parse to S
    expect S.semver_satisfies("1.2.3-alpha", ">=1.2.3-alpha") to be yes
    expect S.semver_satisfies("1.2.3-beta", ">=1.2.3-alpha <2.0.0") to be yes
    expect S.semver_satisfies("1.2.3-alpha", ">=1.0.0") to be no
    expect S.semver_satisfies("1.3.0-alpha", ">=1.2.3-alpha") to be no
    expect S.semver_satisfies("1.2.3-alpha", "*") to be no
end
test "semver_sort orders versions ascending"
    import data_semver_parse to S
    expect S.semver_sort(["1.10.0", "1.2.3", "1.0.0"]) to be ["1.0.0", "1.2.3", "1.10.0"]
    expect S.semver_sort(["1.0.0", "1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-beta"]) to be ["1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-beta", "1.0.0"]
    expect S.semver_sort([]) to be []
    expect S.semver_sort(["v2.0.0", "1.2.3+build.5", "1.2.3-alpha.1+build.5"]) to be ["1.2.3-alpha.1+build.5", "1.2.3+build.5", "2.0.0"]
end
test "semver_max_satisfying returns the highest matching version"
    import data_semver_parse to S
    expect S.semver_max_satisfying(["1.2.3", "1.9.0", "2.0.0"], "^1.2") to be "1.9.0"
    expect S.semver_max_satisfying(["1.2.3", "1.3.0", "2.0.0"], "~1.2.3") to be "1.2.3"
    expect S.semver_max_satisfying(["0.1.0", "0.2.0", "1.0.0"], "*") to be "1.0.0"
    expect S.semver_max_satisfying(["1.2.3", "2.0.0"], "^9") to be nothing
    expect S.semver_max_satisfying([], "*") to be nothing
end
test "semver_parse and comparison support the u64 ceiling"
    import data_semver_parse to S
    set max_text to "18446744073709551615"
    expect S.semver_parse(max_text + ".0.0").text to be max_text + ".0.0"
    expect S.semver_parse("1.2.3-" + max_text).text to be "1.2.3-" + max_text
    expect S.semver_compare(max_text + ".0.0", "18446744073709551614.0.0") to be 1
    expect S.semver_compare("1.2.3-" + max_text, "1.2.3-18446744073709551614") to be 1
    expect S.semver_is_valid("18446744073709551616.0.0") to be no
    expect S.semver_is_valid("1.2.3-18446744073709551616") to be no
    expect S.semver_is_valid("999999999999999999999.0.0") to be no
end
test "semver_parse normalizes and validates records"
    import data_semver_parse to S
    set source to S.semver_parse("1.2.3-alpha.1+build.5")
    expect S.semver_parse(source).text to be "1.2.3-alpha.1+build.5"
    set loose to {major: 1, minor: 2, patch: 3, prerelease: ["beta", 2], build: ["x", "1"]}
    expect S.semver_parse(loose).text to be "1.2.3-beta.2+x.1"
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    for each bad_prerelease in [5, yes, {label: "bad"}, [""], ["alpha", ""]]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad_prerelease})
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build in [5, yes, {label: "bad"}, [""], ["sha", ""]]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad_build})
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver_parse rejects record metadata separator smuggling"
    import data_semver_parse to S
    for each bad in ["alpha+build", "alpha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad})
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad in ["sha+build", "sha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad})
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "round trips across representative versions"
    import data_semver_parse to S
    set versions to ["0.0.0", "1.2.3", "10.20.30", "1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-alpha.beta", "1.0.0-beta.11", "1.0.0-rc.1", "1.0.0+build.5", "1.2.3-alpha.1+build.007", "999999.0.1"]
    for each version in versions
        set parsed to S.semver_parse(version)
        expect parsed.text to be version
        expect S.semver_parse(parsed.text).text to be version
        expect S.semver_compare(version, version) to be 0
        expect S.semver_is_valid(version) to be yes
    end
end
test "semver_parse keeps numeric fields exact through 2^53-1 only"
    import data_semver_parse to S
    set safe_text to "9007199254740991"
    set unsafe_text to "9007199254740992"
    set max_text to "18446744073709551615"
    set safe to S.semver_parse(safe_text + ".0.0")
    expect safe.major to be 9007199254740991
    expect safe.major_text to be safe_text
    expect S.semver_parse(unsafe_text + ".0.0").major to be nothing
    set maxed to S.semver_parse(max_text + ".0.0")
    expect maxed.major to be nothing
    expect maxed.major_text to be max_text
    expect maxed.text to be max_text + ".0.0"
    set safe_pre to S.semver_parse("1.2.3-" + safe_text)
    expect safe_pre.prerelease_ids to be [9007199254740991]
    set max_pre to S.semver_parse("1.2.3-" + max_text)
    expect max_pre.prerelease to be [max_text]
    expect max_pre.prerelease_ids to be [max_text]
    expect max_pre.prerelease_numeric to be [yes]
end
test "semver_parse rejects lossy numeric records and accepts exact text components"
    import data_semver_parse to S
    set safe_text to "9007199254740991"
    set max_text to "18446744073709551615"
    for each raw in ["9007199254740992", "18446744073709551614", "18446744073709551615", "18446744073709551616"]
        set rejected to no
        try
            S.semver_parse({major: to_number(raw), minor: 0, patch: 0})
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_parse({major: 9007199254740991, minor: 0, patch: 0}).text to be safe_text + ".0.0"
    set big to S.semver_parse({major_text: max_text, minor_text: "0", patch_text: "0"})
    expect big.text to be max_text + ".0.0"
    expect big.major to be nothing
    set rejected to no
    try
        S.semver_parse({major_text: "18446744073709551616", minor_text: "0", patch_text: "0"})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [to_number("9007199254740992")]})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    expect S.semver_compare({major_text: max_text, minor_text: "0", patch_text: "0"}, {major_text: "18446744073709551614", minor_text: "0", patch_text: "0"}) to be 1
    expect S.semver_compare({major_text: "18446744073709551614", minor_text: "0", patch_text: "0"}, {major_text: max_text, minor_text: "0", patch_text: "0"}) to be -1
end
test "semver_sort handles large reversed lists and stable equal precedence"
    import data_semver_parse to S
    set values to []
    set index to 0
    while index < 2000
        set values to push(values, to_text(index) + ".0.0")
        set index to index + 1
    end
    set reversed to []
    set index to length(values) - 1
    while index >= 0
        set reversed to push(reversed, values[index])
        set index to index - 1
    end
    set ordered to S.semver_sort(reversed)
    expect length(ordered) to be 2000
    expect ordered[0] to be "0.0.0"
    expect ordered[999] to be "999.0.0"
    expect ordered[1999] to be "1999.0.0"
    expect S.semver_sort(["1.0.0+z", "1.0.0+a", "1.0.0+m"]) to be ["1.0.0+z", "1.0.0+a", "1.0.0+m"]
end
test "semver_satisfies rejects oversized and adversarial ranges"
    import data_semver_parse to S
    set many_tokens to []
    set index to 0
    while index < 2000
        set many_tokens to push(many_tokens, "1")
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_satisfies("1.2.3", text.join(many_tokens, " "))
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set chunks to []
    set index to 0
    while index < 3000
        set chunks to push(chunks, "1.2.3")
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_satisfies("1.2.3", text.join(chunks, " "))
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+" + text.join(chunks, "."))
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set moderate_tokens to []
    set index to 0
    while index < 500
        set moderate_tokens to push(moderate_tokens, ">=1.0.0")
        set index to index + 1
    end
    expect S.semver_satisfies("1.2.3", text.join(moderate_tokens, " ")) to be yes
end
test "semver_parse rejects non-ASCII whitespace consistently"
    import data_semver_parse to S
    set nbsp to " "
    expect S.semver_is_valid(nbsp + "1.2.3" + nbsp) to be no
    expect S.semver_is_valid("\t1.2.3\n") to be yes
end
test "semver_satisfies keeps explicit errors for impossible wildcard comparators"
    import data_semver_parse to S
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">*")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    expect S.semver_satisfies("1.2.3", ">18446744073709551615.0.0") to be no
end
test "semver_satisfies handles zero-major caret, partial hyphens, and build metadata"
    import data_semver_parse to S
    expect S.semver_satisfies("0.0.0", "^0.0.0") to be yes
    expect S.semver_satisfies("0.0.1", "^0.0.0") to be no
    expect S.semver_satisfies("0.0.9", "^0.0") to be yes
    expect S.semver_satisfies("0.1.0", "^0.0") to be no
    expect S.semver_satisfies("1.9.9", "1 - 2") to be yes
    expect S.semver_satisfies("2.9.9", "1 - 2") to be yes
    expect S.semver_satisfies("3.0.0", "1 - 2") to be no
    expect S.semver_satisfies("2.0.5", "1.2.3 - 2.0") to be yes
    expect S.semver_satisfies("2.1.0", "1.2.3 - 2.0") to be no
    expect S.semver_satisfies("1.2.3", "=1.2.3+build.5") to be yes
    expect S.semver_satisfies("1.2.3+build.1", "1.2.3+other.9") to be yes
end
test "semver_parse distinguishes numeric and alphanumeric identifiers"
    import data_semver_parse to S
    expect S.semver_is_valid("1.2.3-0") to be yes
    expect S.semver_is_valid("1.2.3-0a") to be yes
    expect S.semver_is_valid("1.2.3-00") to be no
    expect S.semver_is_valid("1.2.3+build.007") to be yes
    expect S.semver_parse("1.2.3+build.007").build to be ["build", "007"]
    expect S.semver_compare("1.2.3-alpha.2", "1.2.3-alpha.10") to be -1
    expect S.semver_compare("1.2.3-Alpha", "1.2.3-alpha") to be -1
end
test "semver_satisfies rejects contradictory caret intersections"
    import data_semver_parse to S
    set rejected to no
    try
        S.semver_satisfies("1.5.0", "^1.0.0 ^2.0.0")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    expect S.semver_satisfies("1.5.0", "^1.0.0 || ^2.0.0") to be yes
    expect S.semver_satisfies("2.5.0", "^1.0.0 || ^2.0.0") to be yes
    expect S.semver_satisfies("3.0.0", "^1.0.0 || ^2.0.0") to be no
end
test "semver_sort and comparison handle long identifiers in linear work"
    import data_semver_parse to S
    to dsp_t_repeat(chunk, count)
        set dsp_t_parts to []
        set dsp_t_index to 0
        while dsp_t_index < count
            set dsp_t_parts to push(dsp_t_parts, chunk)
            set dsp_t_index to dsp_t_index + 1
        end
        give back text.join(dsp_t_parts, "")
    end
    set long_prefix to dsp_t_repeat("a", 1000)
    set lower to "1.0.0-" + long_prefix + "b"
    set higher to "1.0.0-" + long_prefix + "c"
    expect S.semver_sort([higher, lower]) to be [lower, higher]
    expect S.semver_compare(higher, lower) to be 1
    expect S.semver_compare(lower, higher) to be -1
    expect S.semver_max_satisfying([higher, lower], ">=1.0.0-" + long_prefix + "b") to be higher
    expect S.semver_satisfies(higher, ">=1.0.0-" + long_prefix + "b") to be yes
end
test "semver_sort and semver_max_satisfying reject oversized total input"
    import data_semver_parse to S
    to dsp_t_fill(chunk, count)
        set dsp_t_fill_parts to []
        set dsp_t_fill_index to 0
        while dsp_t_fill_index < count
            set dsp_t_fill_parts to push(dsp_t_fill_parts, chunk)
            set dsp_t_fill_index to dsp_t_fill_index + 1
        end
        give back text.join(dsp_t_fill_parts, "")
    end
    set long_suffix to dsp_t_fill("a", 3900)
    set long_versions to []
    set long_index to 0
    while long_index < 100
        set long_versions to push(long_versions, "1.0.0-" + long_suffix + to_text(long_index))
        set long_index to long_index + 1
    end
    set rejected to no
    try
        S.semver_sort(long_versions)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_max_satisfying(long_versions, "*")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_satisfies rejects doubled operators and long single tokens"
    import data_semver_parse to S
    to dsp_t_ones(count)
        set dsp_t_ones_parts to []
        set dsp_t_ones_index to 0
        while dsp_t_ones_index < count
            set dsp_t_ones_parts to push(dsp_t_ones_parts, "1")
            set dsp_t_ones_index to dsp_t_ones_index + 1
        end
        give back text.join(dsp_t_ones_parts, "")
    end
    for each bad_operator in ["<==1.2.3", ">==1.2.3", "===1.2.3", "<===1.2.3", "<==", ">=="]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", bad_operator)
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_satisfies("1.2.3", "==1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", ">=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "<=1.2.3") to be yes
    set long_digits to dsp_t_ones(16000)
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=" + long_digits)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=1.0.0 " + long_digits)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_parse rejects non-text record text fields"
    import data_semver_parse to S
    for each bad_text in [5, yes, no, {label: "bad"}, [1]]
        set rejected to no
        try
            S.semver_parse({text: bad_text, major: 1, minor: 2, patch: 3})
        catch problem
            set rejected to yes
        end
        expect rejected to be yes
        expect S.semver_is_valid({text: bad_text, major: 1, minor: 2, patch: 3}) to be no
    end
    set rejected to no
    try
        S.semver_parse({text: 5})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare({text: 5, major: 1, minor: 2, patch: 3}, "1.2.3")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    expect S.semver_parse({text: "", major: 1, minor: 2, patch: 3}).text to be "1.2.3"
    expect S.semver_parse({text: "1.2.3", major: 9, minor: 9, patch: 9}).text to be "1.2.3"
end
test "semver_satisfies skips contradictory union branches"
    import data_semver_parse to S
    expect S.semver_satisfies("3.0.0", ">=2.0.0 <1.0.0 || 3.0.0") to be yes
    expect S.semver_satisfies("1.2.3", ">* || 1.2.3") to be yes
    expect S.semver_satisfies("0.0.1", ">* || 1.2.3") to be no
    expect S.semver_max_satisfying(["1.2.3", "3.0.0"], ">=2.0.0 <1.0.0 || 3.0.0") to be "3.0.0"
    expect S.semver_max_satisfying(["1.2.3", "3.0.0"], ">* || 1.2.3") to be "1.2.3"
    set rejected to no
    try
        S.semver_satisfies("1.5.0", ">=2.0.0 <1.0.0 || >=4.0.0 <3.0.0")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_parse caps oversized record identifier lists"
    import data_semver_parse to S
    set many_text to []
    set index to 0
    while index < 5000
        append("many_text", "a")
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: many_text})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    expect S.semver_is_valid({major: 1, minor: 2, patch: 3, prerelease: many_text}) to be no
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, build: many_text})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set many_numbers to []
    set index to 0
    while index < 100000
        append("many_numbers", 1)
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: many_numbers})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set budget_numbers to []
    set index to 0
    while index < 66000
        append("budget_numbers", 1)
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_sort([{major: 1, minor: 2, patch: 3, prerelease: budget_numbers}])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_sort handles a maximal in-budget equal list"
    import data_semver_parse to S
    set values to []
    set index to 0
    while index < 26214
        append("values", "0.0.0")
        set index to index + 1
    end
    set ordered to S.semver_sort(values)
    expect length(ordered) to be 26214
    expect ordered[0] to be "0.0.0"
    expect ordered[26213] to be "0.0.0"
end
test "semver_satisfies sanitizes control bytes in range errors"
    import data_semver_parse to S
    set escape_byte to bytes.text([27])
    set message to ""
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "<=" + escape_byte + "[31m")
    catch problem
        set rejected to yes
        set message to problem
    end
    expect rejected to be yes
    expect text.index_of(message, escape_byte) to be nothing
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=" + escape_byte + "[31m=")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
