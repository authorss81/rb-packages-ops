test "all_signals returns the ordered POSIX catalog"
    import sys_signal_map
    set signals to sys_signal_map.all_signals()
    expect length(signals) to be 31
    expect signals[0].name to be "SIGHUP"
    expect signals[0].number to be 1
    expect signals[8].name to be "SIGKILL"
    expect signals[8].number to be 9
    expect signals[30].name to be "SIGSYS"
    expect signals[30].number to be 31
end

test "by_number resolves known signals"
    import sys_signal_map
    set term to sys_signal_map.by_number(15)
    expect term.name to be "SIGTERM"
    expect term.number to be 15
    expect term.description to be "Terminated"
    expect term.default_action to be "terminate"
    expect term.fatal to be yes
    expect term.core_dump to be no
    expect sys_signal_map.by_number(15.0).name to be "SIGTERM"
    expect sys_signal_map.by_number(6).aliases[0] to be "SIGIOT"
end

test "by_number rejects unknown and invalid values"
    import sys_signal_map
    expect sys_signal_map.by_number(0) to be nothing
    expect sys_signal_map.by_number(32) to be nothing
    expect sys_signal_map.by_number(-1) to be nothing
    expect sys_signal_map.by_number(15.5) to be nothing
    expect sys_signal_map.by_number("15") to be nothing
    expect sys_signal_map.by_number(nothing) to be nothing
end

test "by_name accepts prefixes, case, whitespace, and aliases"
    import sys_signal_map
    expect sys_signal_map.by_name("SIGTERM").number to be 15
    expect sys_signal_map.by_name("term").number to be 15
    expect sys_signal_map.by_name("  sigint  ").number to be 2
    expect sys_signal_map.by_name("SIGIOT").number to be 6
    expect sys_signal_map.by_name("iot").number to be 6
    expect sys_signal_map.by_name("SIGPOLL").number to be 29
    expect sys_signal_map.by_name("sigcld").number to be 17
end

test "by_name rejects unknown and invalid values"
    import sys_signal_map
    expect sys_signal_map.by_name("") to be nothing
    expect sys_signal_map.by_name("SIG") to be nothing
    expect sys_signal_map.by_name("NOPE") to be nothing
    expect sys_signal_map.by_name("SIGRTMIN") to be nothing
    expect sys_signal_map.by_name(15) to be nothing
    expect sys_signal_map.by_name(nothing) to be nothing
end

test "exit_reason resolves conventional statuses"
    import sys_signal_map
    expect sys_signal_map.exit_reason(0) to be "success"
    expect sys_signal_map.exit_reason(1) to be "general error"
    expect sys_signal_map.exit_reason(2) to be "misuse of shell built-in"
    expect sys_signal_map.exit_reason(64) to be "command line usage error"
    expect sys_signal_map.exit_reason(74) to be "input/output error"
    expect sys_signal_map.exit_reason(126) to be "command found but not executable"
    expect sys_signal_map.exit_reason(127) to be "command not found"
    expect sys_signal_map.exit_reason(128) to be "invalid exit status (no signal)"
end

test "exit_reason resolves signal statuses"
    import sys_signal_map
    expect sys_signal_map.exit_reason(130) to be "terminated by signal SIGINT (2): Interrupt"
    expect sys_signal_map.exit_reason(137) to be "terminated by signal SIGKILL (9): Killed"
    expect sys_signal_map.exit_reason(139) to be "terminated by signal SIGSEGV (11): Segmentation fault"
    expect sys_signal_map.exit_reason(143) to be "terminated by signal SIGTERM (15): Terminated"
    expect sys_signal_map.exit_reason(-9) to be "terminated by signal SIGKILL (9): Killed"
    expect sys_signal_map.exit_reason(192) to be "terminated by signal 64"
end

test "exit_reason handles generic and invalid statuses"
    import sys_signal_map
    expect sys_signal_map.exit_reason(42) to be "exited with status 42"
    expect sys_signal_map.exit_reason(255) to be "exited with status 255"
    expect sys_signal_map.exit_reason(300) to be "exited with status 300"
    expect sys_signal_map.exit_reason(-300) to be "exited with negative status -300"
    expect sys_signal_map.exit_reason("oops") to be "invalid exit status: oops"
    expect sys_signal_map.exit_reason(nothing) to be "invalid exit status: nothing"
end

test "is_fatal classifies signals and signal statuses"
    import sys_signal_map
    expect sys_signal_map.is_fatal("SIGKILL") to be yes
    expect sys_signal_map.is_fatal("sigterm") to be yes
    expect sys_signal_map.is_fatal(9) to be yes
    expect sys_signal_map.is_fatal(6) to be yes
    expect sys_signal_map.is_fatal(sys_signal_map.by_number(6)) to be yes
    expect sys_signal_map.is_fatal(130) to be yes
    expect sys_signal_map.is_fatal(143) to be yes
end

test "is_fatal rejects non-fatal signals and invalid values"
    import sys_signal_map
    expect sys_signal_map.is_fatal("SIGCHLD") to be no
    expect sys_signal_map.is_fatal(17) to be no
    expect sys_signal_map.is_fatal("SIGSTOP") to be no
    expect sys_signal_map.is_fatal("SIGCONT") to be no
    expect sys_signal_map.is_fatal(sys_signal_map.by_number(19)) to be no
    expect sys_signal_map.is_fatal(0) to be no
    expect sys_signal_map.is_fatal(9999) to be no
    expect sys_signal_map.is_fatal("NOPE") to be no
    expect sys_signal_map.is_fatal(nothing) to be no
    expect sys_signal_map.is_fatal({ fatal: yes }) to be yes
    expect sys_signal_map.is_fatal({ fatal: no }) to be no
    expect sys_signal_map.is_fatal({ other: 1 }) to be no
end

test "default actions and core-dump flags are registered"
    import sys_signal_map
    expect sys_signal_map.by_number(3).core_dump to be yes
    expect sys_signal_map.by_number(9).core_dump to be no
    expect sys_signal_map.by_name("SIGSTOP").default_action to be "stop"
    expect sys_signal_map.by_name("SIGTSTP").default_action to be "stop"
    expect sys_signal_map.by_name("SIGCONT").default_action to be "continue"
    expect sys_signal_map.by_name("SIGCHLD").default_action to be "ignore"
    expect sys_signal_map.by_name("SIGTERM").default_action to be "terminate"
end
