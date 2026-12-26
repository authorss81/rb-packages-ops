// Discovery regression: .rb test files with test blocks must behave the same
// as canonical .rbl files and exercise the current module implementation.
test "slice5 rb discovery sees every suite and test block"
    import files as F
    to csw5_read_suite(relative_name)
        if F.exists(relative_name) then
            give back F.read(relative_name)
        end
        if F.exists("packages/cli_shell_words/" + relative_name) then
            give back F.read("packages/cli_shell_words/" + relative_name)
        end
        give back ""
    end
    set csw5_rb_suites to ["tests/cli_shell_words_test.rb", "tests/cli_shell_words_hardening_test.rb", "tests/cli_shell_words_stress_test.rb", "tests/cli_shell_words_limits_test.rb", "tests/cli_shell_words_slice5_discovery_test.rb"]
    for each csw5_suite in csw5_rb_suites
        set csw5_source to csw5_read_suite(csw5_suite)
        expect length(csw5_source) > 0 to be yes
        expect contains(csw5_source, "test \"") to be yes
    end
    set csw5_rbl_source to csw5_read_suite("tests/cli_shell_words_slice9_classifier_parity_test.rbl")
    expect length(csw5_rbl_source) > 0 to be yes
    expect contains(csw5_rbl_source, "test \"") to be yes
end

test "slice5 rb test discovery runs current module behavior"
    import cli_shell_words as W
    expect contains(W.version(), "0.1.0") to be yes
    expect W.unquote_word("\\;") to be ";"
    expect W.quote_arg(W.unquote_word("\\;")) to be "';'"
    set many to "x "
    while length(many) < 200000
        set many to many + many
    end
    set too_many to text.slice(many, 0, 200000) + "x"
    set caught to no
    try
        W.split_command(too_many)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
