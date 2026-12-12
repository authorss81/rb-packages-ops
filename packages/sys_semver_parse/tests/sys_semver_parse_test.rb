// Tests for the sys_semver_parse package.
test "semver_parse reads plain releases"
    import sys_semver_parse to S
    set release to S.semver_parse("1.2.3")
    expect release.major to be 1
    expect release.minor to be 2
    expect release.patch to be 3
    expect release.prerelease to be []
    expect release.prerelease_ids to be []
    expect release.prerelease_text to be ""
    expect release.build to be []
    expect release.build_text to be ""
    expect release.text to be "1.2.3"
    expect release.version to be "1.2.3"
    expect release.original to be "1.2.3"
    expect S.semver_parse("0.0.0").text to be "0.0.0"
    expect S.semver_parse("10.20.30").text to be "10.20.30"
    expect S.semver_parse("0.0.1").text to be "0.0.1"
end
test "semver_parse reads prerelease and build metadata"
    import sys_semver_parse to S
    set preview to S.semver_parse("1.0.0-alpha.1+build.5")
    expect preview.major to be 1
    expect preview.minor to be 0
    expect preview.patch to be 0
    expect preview.prerelease to be ["alpha", "1"]
    expect preview.prerelease_ids to be ["alpha", 1]
    expect preview.prerelease_text to be "alpha.1"
    expect preview.build to be ["build", "5"]
    expect preview.build_text to be "build.5"
    expect preview.text to be "1.0.0-alpha.1+build.5"
    expect S.semver_parse("2.0.0-rc.1").prerelease to be ["rc", "1"]
    expect S.semver_parse("2.0.0+build.007").build to be ["build", "007"]
    expect S.semver_parse("2.0.0-alpha-1").prerelease to be ["alpha-1"]
    expect S.semver_parse("2.0.0-alpha.0.3.7").prerelease_ids to be ["alpha", 0, 3, 7]
    expect S.semver_parse("1.0.0-0").prerelease_ids to be [0]
    expect S.semver_parse("1.0.0-x-y-z.--").prerelease to be ["x-y-z", "--"]
end
test "semver_parse accepts conventional prefixes and whitespace"
    import sys_semver_parse to S
    expect S.semver_parse("v1.2.3").text to be "1.2.3"
    expect S.semver_parse("V1.2.3").text to be "1.2.3"
    expect S.semver_parse("=1.2.3").text to be "1.2.3"
    expect S.semver_parse("v=1.2.3").text to be "1.2.3"
    expect S.semver_parse("=v1.2.3").text to be "1.2.3"
    expect S.semver_parse("  1.2.3  ").text to be "1.2.3"
    expect S.semver_parse(" v1.2.3-beta ").text to be "1.2.3-beta"
    expect S.semver_parse("\t2.3.4+build\n").text to be "2.3.4+build"
end
test "semver_parse normalizes and validates version records"
    import sys_semver_parse to S
    set source to S.semver_parse("1.2.3-alpha.1+build.5")
    set copy to S.semver_parse(source)
    expect copy.text to be "1.2.3-alpha.1+build.5"
    expect copy.prerelease to be ["alpha", "1"]
    set loose to {major: 1, minor: 2, patch: 3, prerelease: ["beta", 2], build: ["x", "1"]}
    expect S.semver_parse(loose).text to be "1.2.3-beta.2+x.1"
    set text_fields to {major: 2, minor: 0, patch: 0, prerelease_text: "rc.1", build_text: "sha.abc"}
    expect S.semver_parse(text_fields).text to be "2.0.0-rc.1+sha.abc"
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_parse rejects malformed versions"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_parse("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("   ")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3.4")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("01.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.02.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.03")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-01")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-alpha..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+build..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+build+2")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-alpha_beta")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+bad_thing")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse(123)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_compare orders core components"
    import sys_semver_parse to S
    expect S.semver_compare("1.0.0", "2.0.0") to be -1
    expect S.semver_compare("2.0.0", "1.0.0") to be 1
    expect S.semver_compare("1.0.0", "1.1.0") to be -1
    expect S.semver_compare("1.1.0", "1.0.9") to be 1
    expect S.semver_compare("1.0.0", "1.0.1") to be -1
    expect S.semver_compare("1.10.0", "1.9.9") to be 1
    expect S.semver_compare("1.2.3", "1.2.3") to be 0
    expect S.semver_compare("v1.2.3", "1.2.3") to be 0
    expect S.semver_compare("1.2.3+build.1", "1.2.3+build.2") to be 0
end
test "semver_compare follows prerelease precedence"
    import sys_semver_parse to S
    expect S.semver_compare("1.0.0-alpha", "1.0.0") to be -1
    expect S.semver_compare("1.0.0", "1.0.0-alpha") to be 1
    expect S.semver_compare("1.0.0-alpha", "1.0.0-alpha.1") to be -1
    expect S.semver_compare("1.0.0-alpha.1", "1.0.0-alpha.beta") to be -1
    expect S.semver_compare("1.0.0-alpha.beta", "1.0.0-beta") to be -1
    expect S.semver_compare("1.0.0-beta", "1.0.0-beta.2") to be -1
    expect S.semver_compare("1.0.0-beta.2", "1.0.0-beta.11") to be -1
    expect S.semver_compare("1.0.0-beta.11", "1.0.0-rc.1") to be -1
    expect S.semver_compare("1.0.0-rc.1", "1.0.0") to be -1
    expect S.semver_compare("1.0.0-1", "1.0.0-alpha") to be -1
    expect S.semver_compare("1.0.0-2", "1.0.0-10") to be -1
    expect S.semver_compare("1.0.0-Alpha", "1.0.0-beta") to be -1
    expect S.semver_compare("1.0.0-alpha.2", "1.0.0-alpha.2") to be 0
end
test "semver_compare accepts parsed records"
    import sys_semver_parse to S
    set lower to S.semver_parse("1.2.3")
    set higher to S.semver_parse("1.2.4")
    expect S.semver_compare(lower, higher) to be -1
    expect S.semver_compare(higher, lower) to be 1
    expect S.semver_compare(lower, lower) to be 0
    set preview to S.semver_parse("1.2.4-rc.1")
    expect S.semver_compare(preview, higher) to be -1
end
test "semver_satisfies matches exact versions and comparisons"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "1.2.3") to be yes
    expect S.semver_satisfies("1.2.4", "1.2.3") to be no
    expect S.semver_satisfies("1.2.3", "=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "==1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "=1.2.4") to be no
    expect S.semver_satisfies("1.2.3", ">=1.2.3") to be yes
    expect S.semver_satisfies("1.2.2", ">=1.2.3") to be no
    expect S.semver_satisfies("1.2.3", ">1.2.3") to be no
    expect S.semver_satisfies("1.2.4", ">1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "<=1.2.3") to be yes
    expect S.semver_satisfies("1.2.4", "<=1.2.3") to be no
    expect S.semver_satisfies("1.2.3", "<1.2.4") to be yes
    expect S.semver_satisfies("1.2.4", "<1.2.4") to be no
    expect S.semver_satisfies("1.5.0", ">=1.0.0 <2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", ">=1.0.0 <2.0.0") to be no
    expect S.semver_satisfies("1.5.0", ">= 1.0.0 < 2.0.0") to be yes
end
test "semver_satisfies applies caret ranges"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "^1.2.3") to be yes
    expect S.semver_satisfies("1.9.0", "^1.2.3") to be yes
    expect S.semver_satisfies("1.2.2", "^1.2.3") to be no
    expect S.semver_satisfies("2.0.0", "^1.2.3") to be no
    expect S.semver_satisfies("0.2.9", "^0.2.3") to be yes
    expect S.semver_satisfies("0.3.0", "^0.2.3") to be no
    expect S.semver_satisfies("0.0.3", "^0.0.3") to be yes
    expect S.semver_satisfies("0.0.4", "^0.0.3") to be no
    expect S.semver_satisfies("0.9.9", "^0") to be yes
    expect S.semver_satisfies("1.0.0", "^0") to be no
    expect S.semver_satisfies("0.0.9", "^0.0") to be yes
    expect S.semver_satisfies("0.1.0", "^0.0") to be no
    expect S.semver_satisfies("1.5.0", "^1.2") to be yes
    expect S.semver_satisfies("2.0.0", "^1.2") to be no
end
test "semver_satisfies applies tilde wildcard and partial ranges"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.9", "~1.2.3") to be yes
    expect S.semver_satisfies("1.3.0", "~1.2.3") to be no
    expect S.semver_satisfies("1.2.2", "~1.2.3") to be no
    expect S.semver_satisfies("1.2.9", "~1.2") to be yes
    expect S.semver_satisfies("1.3.0", "~1.2") to be no
    expect S.semver_satisfies("1.9.9", "~1") to be yes
    expect S.semver_satisfies("2.0.0", "~1") to be no
    expect S.semver_satisfies("0.2.9", "~0.2.3") to be yes
    expect S.semver_satisfies("0.3.0", "~0.2.3") to be no
    expect S.semver_satisfies("1.2.9", "~>1.2.3") to be yes
    expect S.semver_satisfies("1.9.9", "1") to be yes
    expect S.semver_satisfies("2.0.0", "1") to be no
    expect S.semver_satisfies("1.2.9", "1.2") to be yes
    expect S.semver_satisfies("1.3.0", "1.2") to be no
    expect S.semver_satisfies("1.9.9", "1.x") to be yes
    expect S.semver_satisfies("2.0.0", "1.x") to be no
    expect S.semver_satisfies("1.2.9", "1.2.x") to be yes
    expect S.semver_satisfies("1.3.0", "1.2.x") to be no
    expect S.semver_satisfies("9.9.9", "*") to be yes
    expect S.semver_satisfies("0.0.1", "x") to be yes
    expect S.semver_satisfies("0.0.1", "X") to be yes
    expect S.semver_satisfies("9.9.9", "") to be yes
end
test "semver_satisfies applies partial comparison bounds"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.3.0", ">1.2") to be yes
    expect S.semver_satisfies("1.2.9", ">1.2") to be no
    expect S.semver_satisfies("2.0.0", ">1") to be yes
    expect S.semver_satisfies("1.9.9", ">1") to be no
    expect S.semver_satisfies("1.2.9", "<=1.2") to be yes
    expect S.semver_satisfies("1.3.0", "<=1.2") to be no
    expect S.semver_satisfies("1.9.9", "<=1") to be yes
    expect S.semver_satisfies("2.0.0", "<=1") to be no
    expect S.semver_satisfies("1.1.9", "<1.2") to be yes
    expect S.semver_satisfies("1.2.0", "<1.2") to be no
    expect S.semver_satisfies("0.9.9", "<1") to be yes
    expect S.semver_satisfies("1.0.0", "<1") to be no
    expect S.semver_satisfies("1.0.0", ">=1") to be yes
    expect S.semver_satisfies("0.9.9", ">=1") to be no
end
test "semver_satisfies applies hyphen and union ranges"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "1.2.3 - 2.3.4") to be yes
    expect S.semver_satisfies("2.3.4", "1.2.3 - 2.3.4") to be yes
    expect S.semver_satisfies("2.3.5", "1.2.3 - 2.3.4") to be no
    expect S.semver_satisfies("1.2.2", "1.2.3 - 2.3.4") to be no
    expect S.semver_satisfies("2.3.9", "1.2 - 2.3") to be yes
    expect S.semver_satisfies("2.4.0", "1.2 - 2.3") to be no
    expect S.semver_satisfies("2.9.9", "1.2.3 - 2") to be yes
    expect S.semver_satisfies("3.0.0", "1.2.3 - 2") to be no
    expect S.semver_satisfies("1.0.0", "1.0.0 || 2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", "1.0.0 || 2.0.0") to be yes
    expect S.semver_satisfies("1.5.0", "1.0.0 || 2.0.0") to be no
    expect S.semver_satisfies("3.1.0", ">=1.0.0 <2.0.0 || >=3.0.0") to be yes
    expect S.semver_satisfies("2.5.0", ">=1.0.0 <2.0.0 || >=3.0.0") to be no
end
test "semver_satisfies enforces prerelease admission rules"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3-alpha", ">=1.2.3-alpha") to be yes
    expect S.semver_satisfies("1.2.3-beta", ">=1.2.3-alpha <2.0.0") to be yes
    expect S.semver_satisfies("1.2.3-alpha", "1.2.3-alpha") to be yes
    expect S.semver_satisfies("1.2.3-beta", "1.2.3-alpha - 2.0.0") to be yes
    expect S.semver_satisfies("1.2.3-alpha", ">=1.0.0") to be no
    expect S.semver_satisfies("1.3.0-alpha", ">=1.2.3-alpha") to be no
    expect S.semver_satisfies("1.2.3-alpha", "*") to be no
    expect S.semver_satisfies("1.2.3-alpha", "") to be no
    expect S.semver_satisfies("1.2.3+build.9", "=1.2.3") to be yes
    set candidate to S.semver_parse("1.2.3-rc.1")
    expect S.semver_satisfies(candidate, "^1.2.3-rc.0") to be yes
end
test "semver_satisfies rejects malformed ranges and versions"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "1.2.3 -")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "1.2.3 - 2 - 3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "1.2.3.4")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "01.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "~1.2.3-alpha..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=1.2.3 garbage")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("bad", "*")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", 5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_bump increments requested components"
    import sys_semver_parse to S
    expect S.semver_bump("1.2.3", "major") to be "2.0.0"
    expect S.semver_bump("1.2.3", "minor") to be "1.3.0"
    expect S.semver_bump("1.2.3", "patch") to be "1.2.4"
    expect S.semver_bump("0.0.0", "patch") to be "0.0.1"
    expect S.semver_bump("0.9.9", "minor") to be "0.10.0"
    expect S.semver_bump("9.9.9", "major") to be "10.0.0"
    expect S.semver_bump("1.2.3", "breaking") to be "2.0.0"
    expect S.semver_bump("1.2.3", "break") to be "2.0.0"
    expect S.semver_bump("1.2.3", "FEATURE") to be "1.3.0"
    expect S.semver_bump("1.2.3", "feat") to be "1.3.0"
    expect S.semver_bump(" 1.2.3 ", " Fix ") to be "1.2.4"
    expect S.semver_bump("1.2.3", "bugfix") to be "1.2.4"
end
test "semver_bump clears prerelease and build metadata"
    import sys_semver_parse to S
    expect S.semver_bump("1.2.3-alpha.1+build.5", "patch") to be "1.2.4"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "minor") to be "1.3.0"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "major") to be "2.0.0"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "release") to be "1.2.3"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "none") to be "1.2.3"
    set parsed to S.semver_parse("2.3.4+meta")
    expect S.semver_bump(parsed, "patch") to be "2.3.5"
    set preview to S.semver_parse("0.0.0-rc.1")
    expect S.semver_bump(preview, "major") to be "1.0.0"
end
test "semver_bump rejects invalid input"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_bump("1.2.3", "nonsense")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_bump("1.2.3", 4)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_bump("bad", "patch")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_bump({major: 1, minor: 2, patch: -1}, "patch")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse and render round trip across known versions"
    import sys_semver_parse to S
    set versions to ["0.0.0", "1.2.3", "10.20.30", "1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-alpha.beta", "1.0.0-beta.11", "1.0.0-rc.1", "1.0.0+build.5", "1.2.3-alpha.1+build.007", "999999.0.1"]
    for each version in versions
        set parsed to S.semver_parse(version)
        expect parsed.text to be version
        expect S.semver_parse(parsed.text).text to be version
        expect S.semver_compare(version, version) to be 0
    end
end
test "satisfaction agrees with direct precedence checks"
    import sys_semver_parse to S
    set versions to ["0.0.1", "0.1.0", "1.0.0", "1.2.3", "1.9.9", "2.0.0", "2.0.1", "3.0.0"]
    for each version in versions
        expect S.semver_satisfies(version, ">=1.0.0 <3.0.0") to be S.semver_compare(version, "1.0.0") >= 0 and S.semver_compare(version, "3.0.0") < 0
        expect S.semver_satisfies(version, "^1.2.3") to be S.semver_compare(version, "1.2.3") >= 0 and S.semver_compare(version, "2.0.0") < 0
        expect S.semver_satisfies(version, "~1.2.3") to be S.semver_compare(version, "1.2.3") >= 0 and S.semver_compare(version, "1.3.0") < 0
    end
end
test "semver_parse preserves safe integer boundaries and rejects larger values"
    import sys_semver_parse to S
    set max_text to "9007199254740991"
    set max_release to S.semver_parse(max_text + ".2.3")
    expect max_release.text to be max_text + ".2.3"
    expect max_release.major to be 9007199254740991
    expect S.semver_parse("1.2.3-" + max_text).text to be "1.2.3-" + max_text
    expect S.semver_compare(max_text + ".2.3", "9007199254740990.2.3") to be 1
    expect S.semver_compare("1.2.3-" + max_text, "1.2.3-9007199254740990") to be 1
    for each unsafe in ["9007199254740992", "9007199254740993", "99999999999999999999"]
        set rejected to no
        try
            S.semver_parse(unsafe + ".2.3")
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse("1.2.3-" + unsafe)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_compare("1.2.3-" + unsafe, "1.2.3")
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set rejected to no
    try
        S.semver_bump(max_text + ".0.0", "major")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_parse rejects malformed prerelease and build record fields"
    import sys_semver_parse to S
    for each bad_prerelease in [5, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad_prerelease})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build in [5, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver_parse rejects oversized record text metadata"
    import sys_semver_parse to S
    to ssp_t_text_fill(chunk, count)
        set ssp_t_text_parts to []
        set ssp_t_text_index to 0
        while ssp_t_text_index < count
            set ssp_t_text_parts to push(ssp_t_text_parts, chunk)
            set ssp_t_text_index to ssp_t_text_index + 1
        end
        give back text.join(ssp_t_text_parts, "")
    end
    set huge to ssp_t_text_fill("a", 5000)
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease_text: huge})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: huge})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, build_text: huge})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, build: huge})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set many_parts to []
    set index to 0
    while index < 1025
        set many_parts to push(many_parts, "a")
        set index to index + 1
    end
    set too_many to text.join(many_parts, ".")
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease_text: too_many})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, build_text: too_many})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_bump sanitizes and truncates unknown part errors"
    import sys_semver_parse to S
    set escape_byte to bytes.text([27])
    set part to "bad'part\\" + escape_byte + "nope"
    set message to ""
    set rejected to no
    try
        S.semver_bump("1.2.3", part)
    catch error of Runtime failure
        set rejected to yes
        set message to failure.message
    end
    expect rejected to be yes
    expect text.index_of(message, escape_byte) to be nothing
    expect text.index_of(message, "bad'part") to be nothing
    expect text.index_of(message, "bad?part") is not nothing to be yes
    expect length(message) < 200 to be yes
    set long_part to "z"
    set index to 0
    while index < 5000
        set long_part to long_part + "z"
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_bump("1.2.3", long_part)
    catch error of Runtime failure
        set rejected to yes
        set message to failure.message
    end
    expect rejected to be yes
    expect text.index_of(message, "zzzzzzzz") to be nothing
    expect length(message) < 200 to be yes
end
test "semver_satisfies sanitizes and truncates comparator tokens in errors"
    import sys_semver_parse to S
    set escape_byte to bytes.text([27])
    set token to "<==" + escape_byte + "[31m"
    set message to ""
    set rejected to no
    try
        S.semver_satisfies("1.2.3", token)
    catch error of Runtime failure
        set rejected to yes
        set message to failure.message
    end
    expect rejected to be yes
    expect text.index_of(message, escape_byte) to be nothing
    expect text.index_of(message, "<==") is not nothing to be yes
    expect text.index_of(message, "?[31m") is not nothing to be yes
    expect length(message) < 200 to be yes
    set long_token to "<==" + "a"
    set index to 0
    while index < 2000
        set long_token to long_token + "a"
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_satisfies("1.2.3", long_token)
    catch error of Runtime failure
        set rejected to yes
        set message to failure.message
    end
    expect rejected to be yes
    expect text.index_of(message, long_token) to be nothing
    expect text.index_of(message, "...") is not nothing to be yes
    expect length(message) < 300 to be yes
end
test "semver_compare rejects malformed versions and records"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_compare("bad", "1.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare("1.2.3", {major: 1, minor: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare({major: 1, minor: 2, patch: 3, prerelease: 5}, "1.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare("1.2.3", {major: 1, minor: 2, patch: 3, build: yes})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare(nothing, "1.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_satisfies normalizes tabs newlines and mixed whitespace"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "1.2.3\t-\t2.3.4") to be yes
    expect S.semver_satisfies("2.3.4", "1.2.3\n-\r\n2.3.4") to be yes
    expect S.semver_satisfies("2.3.5", "1.2.3 \t -\n 2.3.4") to be no
    expect S.semver_satisfies("1.5.0", ">=1.0.0\t<2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", ">=1.0.0\r\n<2.0.0") to be no
    expect S.semver_satisfies("1.5.0", "  >=1.0.0 \r\n\t <2.0.0  ") to be yes
    expect S.semver_satisfies("2.5.0", "~1.2.3\t||\t>=2.0.0") to be yes
    expect S.semver_satisfies("1.2.3", ">\t1.2.2") to be yes
end
test "semver_satisfies rejects non-trailing wildcards"
    import sys_semver_parse to S
    for each wildcard_range in ["x.2.3", "*.2.3", "1.x.3", "1.*.3", "1.X.3", "x.0", "x.x.0", "^1.x.3", "~1.x.3", "1.x.3 - 2.3.4", "1.2.3 - 2.x.3"]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", wildcard_range)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver_satisfies accepts trailing wildcards"
    import sys_semver_parse to S
    for each wildcard_range in ["x", "x.x", "x.x.x", "1", "1.x", "1.x.x", "1.2", "1.2.x"]
        expect S.semver_satisfies("1.2.3", wildcard_range) to be yes
    end
end
test "semver_satisfies rejects bare equality comparators"
    import sys_semver_parse to S
    for each bare_range in ["=", "=="]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", bare_range)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each all_range in ["", "*", "x", "X"]
        expect S.semver_satisfies("9.9.9", all_range) to be yes
    end
end
test "semver_parse rejects empty identifiers in record lists"
    import sys_semver_parse to S
    for each bad_prerelease in [[""], ["alpha", ""], ["", "alpha"]]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad_prerelease})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build in [[""], ["sha", ""], ["", "sha"]]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver_parse falls back to record lists when text fields are empty"
    import sys_semver_parse to S
    set prerelease_fallback to {major: 1, minor: 2, patch: 3, prerelease_text: "", prerelease: ["beta", 2]}
    expect S.semver_parse(prerelease_fallback).text to be "1.2.3-beta.2"
    set build_fallback to {major: 1, minor: 2, patch: 3, build_text: "", build: ["sha", "abc"]}
    expect S.semver_parse(build_fallback).text to be "1.2.3+sha.abc"
    set both_fallback to {major: 1, minor: 2, patch: 3, prerelease_text: "", prerelease: ["rc", 1], build_text: "", build: ["build", 5]}
    expect S.semver_parse(both_fallback).text to be "1.2.3-rc.1+build.5"
    set text_wins to {major: 1, minor: 2, patch: 3, prerelease_text: "alpha", prerelease: ["beta"], build_text: "sha.1", build: ["build.2"]}
    expect S.semver_parse(text_wins).text to be "1.2.3-alpha+sha.1"
end
test "semver_parse rejects non-text and non-number record list elements"
    import sys_semver_parse to S
    for each bad_prerelease_item in [nothing, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [bad_prerelease_item]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build_item in [nothing, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: [bad_build_item]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set null_text_fallback to {major: 1, minor: 2, patch: 3, prerelease_text: nothing, prerelease: ["beta"], build_text: nothing, build: ["sha"]}
    expect S.semver_parse(null_text_fallback).text to be "1.2.3-beta+sha"
end
test "semver_satisfies rejects prefix-only range versions"
    import sys_semver_parse to S
    for each prefix_range in ["v", "V", "=v", "v=", "^v", "~v", "~>v", ">=v", ">v", "<v", "<=v", "1.2.3 - v", "v - 2.0.0", "v v"]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", prefix_range)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_parse("v1.2.3").text to be "1.2.3"
    expect S.semver_satisfies("1.2.3", ">=v1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "v1") to be yes
    expect S.semver_satisfies("1.2.3", "v*") to be yes
end
test "semver_parse rejects record metadata separator smuggling"
    import sys_semver_parse to S
    for each bad_prerelease in ["alpha+build", "alpha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad_prerelease})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_prerelease_text in ["alpha+build", "alpha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease_text: bad_prerelease_text})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build in ["sha+build", "sha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build_text: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: "alpha-beta", build: "sha-abc"}).text to be "1.2.3-alpha-beta+sha-abc"
end
test "semver_parse rejects unsafe numeric record list identifiers"
    import sys_semver_parse to S
    for each bad_number in [-1, 1.5, 9007199254740992]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [bad_number]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: [bad_number]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set max_text to "9007199254740991"
    expect S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [1, 0], build: [2, 3]}).text to be "1.2.3-1.0+2.3"
    expect S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [9007199254740991], build: [9007199254740991]}).text to be "1.2.3-" + max_text + "+" + max_text
end
test "semver_satisfies handles safe integer range ceilings"
    import sys_semver_parse to S
    set max_text to "9007199254740991"
    expect S.semver_satisfies(max_text + ".0.0", "^" + max_text + ".0.0") to be yes
    expect S.semver_satisfies(max_text + "." + max_text + ".0", "^" + max_text + ".0.0") to be yes
    expect S.semver_satisfies(max_text + ".5.0", "<=" + max_text) to be yes
    expect S.semver_satisfies(max_text + ".5.0", "~" + max_text) to be yes
    expect S.semver_satisfies("1.0.0", "<=" + max_text) to be yes
    expect S.semver_satisfies(max_text + ".0.0", ">" + max_text) to be no
    expect S.semver_satisfies(max_text + ".0.0", ">" + max_text + "." + max_text) to be no
    expect S.semver_satisfies(max_text + "." + max_text + ".5", "<=" + max_text + "." + max_text) to be yes
    expect S.semver_satisfies("2.0.0", "<=" + max_text + "." + max_text) to be yes
    expect S.semver_satisfies("1." + max_text + ".5", "~1." + max_text) to be yes
    expect S.semver_satisfies("2.0.0", "~1." + max_text) to be no
    expect S.semver_satisfies("1.0.0", "<=1." + max_text) to be yes
    expect S.semver_satisfies("2.0.0", "<=1." + max_text) to be no
    expect S.semver_satisfies("0.0." + max_text, "^0.0." + max_text) to be yes
    expect S.semver_satisfies("0.1.0", "^0.0." + max_text) to be no
    expect S.semver_satisfies("1.0.0", "^0.0." + max_text) to be no
    expect S.semver_satisfies(max_text + "." + max_text + ".0", "1.0.0 - " + max_text) to be yes
    expect S.semver_satisfies("0.9.0", "1.0.0 - " + max_text) to be no
end
test "semver_satisfies rejects doubled and invalid operators"
    import sys_semver_parse to S
    for each bad_range in ["<==1.2.3", ">==1.2.3", "===1.2.3", "<<1.2.3", ">>1.2.3", "<>1.2.3", "<=>1.2.3", "~~1.2.3", "^^1.2.3", "~=1.2.3", "=~1.2.3", "^=1.2.3"]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", bad_range)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_satisfies("1.2.3", "==1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", ">=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "<=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "~>1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "^1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", ">=v1.2.3") to be yes
end
test "semver_parse rejects non-ASCII surrounding whitespace"
    import sys_semver_parse to S
    set nbsp to bytes.text([194, 160])
    set vertical_tab to bytes.text([11])
    set form_feed to bytes.text([12])
    for each pad in [nbsp, vertical_tab, form_feed]
        set rejected to no
        try
            S.semver_parse(pad + "1.2.3" + pad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_satisfies("1.2.3", pad + "1.2.3")
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_parse("\t\r\n1.2.3 \t\r\n").text to be "1.2.3"
    expect S.semver_satisfies("1.2.3", "\r\n\t1.2.3\t\r\n") to be yes
end
test "semver_satisfies handles zero-major caret and partial hyphen ranges"
    import sys_semver_parse to S
    expect S.semver_satisfies("0.0.0", "^0.0.0") to be yes
    expect S.semver_satisfies("0.0.1", "^0.0.0") to be no
    expect S.semver_satisfies("0.0.9", "^0.0") to be yes
    expect S.semver_satisfies("0.1.0", "^0.0") to be no
    expect S.semver_satisfies("0.9.9", "^0") to be yes
    expect S.semver_satisfies("1.0.0", "^0") to be no
    expect S.semver_satisfies("1.9.9", "1 - 2") to be yes
    expect S.semver_satisfies("2.9.9", "1 - 2") to be yes
    expect S.semver_satisfies("3.0.0", "1 - 2") to be no
    expect S.semver_satisfies("2.0.5", "1.2.3 - 2.0") to be yes
    expect S.semver_satisfies("2.1.0", "1.2.3 - 2.0") to be no
    expect S.semver_satisfies("1.2.3", "=1.2.3+build.5") to be yes
    expect S.semver_satisfies("1.2.3+build.1", "1.2.3+other.9") to be yes
    expect S.semver_compare("1.2.3+build.1", "1.2.3+build.2") to be 0
    expect S.semver_compare("1.2.3-alpha+build.1", "1.2.3-alpha+build.2") to be 0
end
test "semver_parse and compare handle long valid identifiers"
    import sys_semver_parse to S
    to ssp_t_repeat(chunk, count)
        set ssp_t_parts to []
        set ssp_t_index to 0
        while ssp_t_index < count
            set ssp_t_parts to push(ssp_t_parts, chunk)
            set ssp_t_index to ssp_t_index + 1
        end
        give back text.join(ssp_t_parts, "")
    end
    set long_prefix to ssp_t_repeat("a", 1000)
    set lower to "1.0.0-" + long_prefix + "b"
    set higher to "1.0.0-" + long_prefix + "c"
    expect S.semver_parse(lower).prerelease_text to be long_prefix + "b"
    expect S.semver_compare(lower, higher) to be -1
    expect S.semver_compare(higher, lower) to be 1
    expect S.semver_satisfies(higher, ">=" + lower) to be yes
    set many to []
    set index to 0
    while index < 500
        set many to push(many, "a")
        set index to index + 1
    end
    set parsed to S.semver_parse("1.2.3-" + text.join(many, ".") + "+" + text.join(many, "."))
    expect length(parsed.prerelease) to be 500
    expect length(parsed.build) to be 500
    expect S.semver_parse(parsed.text).text to be parsed.text
end
test "semver_parse rejects oversized versions and record identifier lists"
    import sys_semver_parse to S
    to ssp_t_fill(chunk, count)
        set ssp_t_fill_parts to []
        set ssp_t_fill_index to 0
        while ssp_t_fill_index < count
            set ssp_t_fill_parts to push(ssp_t_fill_parts, chunk)
            set ssp_t_fill_index to ssp_t_fill_index + 1
        end
        give back text.join(ssp_t_fill_parts, "")
    end
    set huge to ssp_t_fill("a", 5000)
    set rejected to no
    try
        S.semver_parse("1.2.3-" + huge)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+" + huge)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set many to []
    set index to 0
    while index < 2000
        set many to push(many, "a")
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: many})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, build: many})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set wide to []
    set index to 0
    while index < 1000
        set wide to push(wide, ssp_t_fill("a", 8))
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: wide})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_satisfies rejects oversized and adversarial ranges"
    import sys_semver_parse to S
    to ssp_t_repeat_ones(count)
        set ssp_t_ones_parts to []
        set ssp_t_ones_index to 0
        while ssp_t_ones_index < count
            set ssp_t_ones_parts to push(ssp_t_ones_parts, "1")
            set ssp_t_ones_index to ssp_t_ones_index + 1
        end
        give back text.join(ssp_t_ones_parts, "")
    end
    set many_tokens to []
    set index to 0
    while index < 2000
        set many_tokens to push(many_tokens, "1")
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_satisfies("1.2.3", text.join(many_tokens, " "))
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set full_tokens to []
    set index to 0
    while index < 3000
        set full_tokens to push(full_tokens, "1.2.3")
        set index to index + 1
    end
    set rejected to no
    try
        S.semver_satisfies("1.2.3", text.join(full_tokens, " "))
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set long_digits to ssp_t_repeat_ones(5000)
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=" + long_digits)
    catch error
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
test "semver_parse rejects invalid record core components"
    import sys_semver_parse to S
    for each bad_core in ["1", yes, no, nothing, [1], {label: "bad"}, 1.5, -1, 9007199254740992]
        set rejected to no
        try
            S.semver_parse({major: bad_core, minor: 2, patch: 3})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse({major: 1, minor: bad_core, patch: 3})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: bad_core})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver operations remain stable across a stress sweep"
    import sys_semver_parse to S
    set index to 0
    set matched to 0
    while index < 300
        set version to "1." + to_text(index % 10) + "." + to_text(index)
        set parsed to S.semver_parse(version)
        expect parsed.text to be version
        expect S.semver_compare(version, version) to be 0
        expect S.semver_parse(parsed.text).text to be version
        expect S.semver_satisfies(version, ">=0.0.0") to be yes
        if S.semver_satisfies(version, ">=1.0.0 <2.0.0") then
            set matched to matched + 1
        end
        set index to index + 1
    end
    expect matched to be 300
end
test "semver_satisfies handles empty union branches and spaced operators"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "||") to be yes
    expect S.semver_satisfies("1.2.3", "1.2.3 ||") to be yes
    expect S.semver_satisfies("1.2.3", "|| 2.0.0") to be yes
    expect S.semver_satisfies("1.2.3", "1.0.0 || || 2.0.0") to be yes
    expect S.semver_satisfies("1.5.0", ">= 1.0.0 < 2.0.0") to be yes
    expect S.semver_satisfies("1.2.9", "~> 1.2.3") to be yes
    expect S.semver_satisfies("0.2.9", "^ 0.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "= 1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "   \t\r\n  ") to be yes
    expect S.semver_satisfies("1.2.3-alpha", "   \t\r\n  ") to be no
end
test "semver_compare follows the complete specification precedence chain"
    import sys_semver_parse to S
    set chain to ["1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-alpha.beta", "1.0.0-beta", "1.0.0-beta.2", "1.0.0-beta.11", "1.0.0-rc.1", "1.0.0"]
    set index to 0
    while index + 1 < length(chain)
        expect S.semver_compare(chain[index], chain[index + 1]) to be -1
        expect S.semver_compare(chain[index + 1], chain[index]) to be 1
        set index to index + 1
    end
    expect S.semver_compare("1.0.0-1", "1.0.0-alpha") to be -1
    expect S.semver_compare("1.0.0-2", "1.0.0-10") to be -1
    expect S.semver_compare("1.0.0-alpha.2", "1.0.0-alpha.10") to be -1
end
test "semver_parse rejects control characters and non-ASCII identifiers"
    import sys_semver_parse to S
    set nul to bytes.text([0])
    set escape_byte to bytes.text([27])
    set unicode_letter to bytes.text([195, 169])
    for each bad in [nul, escape_byte, unicode_letter]
        set rejected to no
        try
            S.semver_parse("1.2.3-a" + bad + "b")
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse("1.2.3+build" + bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver_satisfies returns no for contradictory comparator sets"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.5.0", ">2.0.0 <1.0.0") to be no
    expect S.semver_satisfies("3.0.0", ">=1.0.0 <2.0.0 >2.5.0") to be no
    expect S.semver_satisfies("1.5.0", "1.2.3 - 2.0.0 || 3.0.0 - 4.0.0") to be yes
end
test "semver_satisfies treats >=0.0.0 as unconstrained inside a set"
    import sys_semver_parse to S
    expect S.semver_satisfies("0.0.0", ">=0.0.0") to be yes
    expect S.semver_satisfies("1.2.3", ">=0.0.0") to be yes
    expect S.semver_satisfies("0.0.0-rc.1", ">=0.0.0") to be no
    expect S.semver_satisfies("0.0.0-rc.1", ">=0") to be no
    expect S.semver_satisfies("0.0.0-rc.1", ">=0.0") to be no
    expect S.semver_satisfies("0.0.0-4.beta.12", "^ 0 >= 0.x <= 0.0.0-x.rc.12") to be yes
    expect S.semver_satisfies("0.0.0-8", "~ 0.0.0-0  0 = *") to be yes
    expect S.semver_satisfies("0.0.0-12", "0.x - 0.0.0-rc.beta.0") to be yes
    expect S.semver_satisfies("0.0.0-4.beta.12", "^ * < 0.0.0-beta.beta.0 = 0.0") to be yes
    expect S.semver_satisfies("0.0.0-8", ">=0.0.0-0 >=0.0") to be yes
    expect S.semver_satisfies("0.0.0-8", ">=0.0.0-0 <1.0.0") to be yes
end
test "semver_satisfies collapses unions containing an any-version branch"
    import sys_semver_parse to S
    expect S.semver_satisfies("0.0.0-beta.0", "~> 0.0 || >= 0.0.0-16.0.8 || >= 0.0.X") to be no
    expect S.semver_satisfies("0.0.2-16.a-b", "<= * || < 0.0.2-beta.24.12 || ~> 0.0.*") to be no
    expect S.semver_satisfies("0.0.4-01a+meta-", "< 0.0.4-0a+sha.abc || >= 0.0.x || <= 0.0.0-8.16.0") to be no
    expect S.semver_satisfies("0.0.2-12.8.alpha", "<= * || 0.0.X || < 0.0.2-alpha.0") to be no
    expect S.semver_satisfies("0.0.2-01a", "^ 0.X || <= 0.0.2-beta.a-b || <= *") to be no
    expect S.semver_satisfies("0.0.0-rc.1", ">=0.0.0 || <2.0.0-alpha") to be no
    expect S.semver_satisfies("1.2.3", "<= * || < 0.0.2-beta.24.12") to be yes
    expect S.semver_satisfies("1.2.3", ">=0.0.0 || >5.0.0") to be yes
end
test "semver_satisfies keeps prerelease admission for non-any union branches"
    import sys_semver_parse to S
    expect S.semver_satisfies("0.0.2-16.a-b", "< 0.0.2-beta.24.12 || ~> 0.0.*") to be yes
    expect S.semver_satisfies("0.0.0-8", "<0.0.0-alpha || >=0.0.0-0") to be yes
    expect S.semver_satisfies("0.0.0-alpha", "<0.0.0-alpha || >=0.0.0") to be no
end
