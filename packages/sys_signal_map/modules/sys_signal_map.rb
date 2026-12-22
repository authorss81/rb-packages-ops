module sys_signal_map
    constant SIGNALS to [
        { name: "SIGHUP", number: 1, description: "Hangup", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGINT", number: 2, description: "Interrupt", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGQUIT", number: 3, description: "Quit", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGILL", number: 4, description: "Illegal instruction", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGTRAP", number: 5, description: "Trace/breakpoint trap", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGABRT", number: 6, description: "Aborted", default_action: "terminate", fatal: yes, core_dump: yes, aliases: ["SIGIOT"] },
        { name: "SIGBUS", number: 7, description: "Bus error", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGFPE", number: 8, description: "Floating-point exception", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGKILL", number: 9, description: "Killed", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGUSR1", number: 10, description: "User-defined signal 1", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGSEGV", number: 11, description: "Segmentation fault", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGUSR2", number: 12, description: "User-defined signal 2", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGPIPE", number: 13, description: "Broken pipe", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGALRM", number: 14, description: "Alarm clock", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGTERM", number: 15, description: "Terminated", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGSTKFLT", number: 16, description: "Stack fault", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGCHLD", number: 17, description: "Child status changed", default_action: "ignore", fatal: no, core_dump: no, aliases: ["SIGCLD"] },
        { name: "SIGCONT", number: 18, description: "Continued", default_action: "continue", fatal: no, core_dump: no, aliases: [] },
        { name: "SIGSTOP", number: 19, description: "Stopped (signal)", default_action: "stop", fatal: no, core_dump: no, aliases: [] },
        { name: "SIGTSTP", number: 20, description: "Stopped (terminal)", default_action: "stop", fatal: no, core_dump: no, aliases: [] },
        { name: "SIGTTIN", number: 21, description: "Stopped (background read)", default_action: "stop", fatal: no, core_dump: no, aliases: [] },
        { name: "SIGTTOU", number: 22, description: "Stopped (background write)", default_action: "stop", fatal: no, core_dump: no, aliases: [] },
        { name: "SIGURG", number: 23, description: "Urgent I/O condition", default_action: "ignore", fatal: no, core_dump: no, aliases: [] },
        { name: "SIGXCPU", number: 24, description: "CPU time limit exceeded", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGXFSZ", number: 25, description: "File size limit exceeded", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] },
        { name: "SIGVTALRM", number: 26, description: "Virtual timer expired", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGPROF", number: 27, description: "Profiling timer expired", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGWINCH", number: 28, description: "Window size changed", default_action: "ignore", fatal: no, core_dump: no, aliases: [] },
        { name: "SIGIO", number: 29, description: "I/O now possible", default_action: "ignore", fatal: no, core_dump: no, aliases: ["SIGPOLL"] },
        { name: "SIGPWR", number: 30, description: "Power failure", default_action: "terminate", fatal: yes, core_dump: no, aliases: [] },
        { name: "SIGSYS", number: 31, description: "Bad system call", default_action: "terminate", fatal: yes, core_dump: yes, aliases: [] }
    ]

    constant EXIT_CODES to [
        { code: 0, reason: "success" },
        { code: 1, reason: "general error" },
        { code: 2, reason: "misuse of shell built-in" },
        { code: 64, reason: "command line usage error" },
        { code: 65, reason: "data format error" },
        { code: 66, reason: "cannot open input" },
        { code: 67, reason: "addressee unknown" },
        { code: 68, reason: "host name unknown" },
        { code: 69, reason: "service unavailable" },
        { code: 70, reason: "internal software error" },
        { code: 71, reason: "system error" },
        { code: 72, reason: "critical OS file missing" },
        { code: 73, reason: "cannot create output file" },
        { code: 74, reason: "input/output error" },
        { code: 75, reason: "temporary failure" },
        { code: 76, reason: "remote error in protocol" },
        { code: 77, reason: "permission denied" },
        { code: 78, reason: "configuration error" },
        { code: 126, reason: "command found but not executable" },
        { code: 127, reason: "command not found" },
        { code: 128, reason: "invalid exit status (no signal)" }
    ]

    to all_signals()
        give SIGNALS
    end

    to by_number(number)
        if not is_number(number) then
            give nothing
        end
        for each signal in SIGNALS
            if signal.number is number then
                give signal
            end
        end
        give nothing
    end

    to normalize_name(name)
        if not is_text(name) then
            give ""
        end
        if starts_with(uppercase(trim(name)), "SIG") then
            give text.slice(uppercase(trim(name)), 3, length(uppercase(trim(name))) - 3)
        end
        give uppercase(trim(name))
    end

    to name_matches(signal, key)
        if normalize_name(signal.name) is key then
            give yes
        end
        for each alias in signal.aliases
            if normalize_name(alias) is key then
                give yes
            end
        end
        give no
    end

    to by_name(name)
        if not is_text(name) then
            give nothing
        end
        if normalize_name(name) is "" then
            give nothing
        end
        for each signal in SIGNALS
            if name_matches(signal, normalize_name(name)) then
                give signal
            end
        end
        give nothing
    end

    to named_exit(code)
        for each entry in EXIT_CODES
            if entry.code is code then
                give entry.reason
            end
        end
        give nothing
    end

    to describe_signal(number)
        if by_number(number) is nothing then
            give nothing
        end
        give "terminated by signal " + by_number(number).name + " (" + to_text(by_number(number).number) + "): " + by_number(number).description
    end

    to exit_reason(code)
        if not is_number(code) then
            give "invalid exit status: " + to_text(code)
        end
        if named_exit(code) is not nothing then
            give named_exit(code)
        end
        if code is less than 0 then
            if describe_signal(0 - code) is not nothing then
                give describe_signal(0 - code)
            end
            give "exited with negative status " + to_text(code)
        end
        if code is greater than 128 then
            if code is less than or equal to 192 then
                if describe_signal(code - 128) is not nothing then
                    give describe_signal(code - 128)
                end
                give "terminated by signal " + to_text(code - 128)
            end
        end
        give "exited with status " + to_text(code)
    end

    to is_fatal(value)
        if is_record(value) then
            if contains(keys(value), "fatal") then
                give value.fatal
            end
            give no
        end
        if is_text(value) then
            if by_name(value) is nothing then
                give no
            end
            give by_name(value).fatal
        end
        if is_number(value) then
            if value is greater than 128 then
                if value is less than or equal to 192 then
                    if by_number(value - 128) is nothing then
                        give no
                    end
                    give by_number(value - 128).fatal
                end
            end
            if by_number(value) is nothing then
                give no
            end
            give by_number(value).fatal
        end
        give no
    end

    export all_signals
    export by_number
    export by_name
    export exit_reason
    export is_fatal
end
