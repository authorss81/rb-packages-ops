// Tests for the cli_arg_parser package.

test "new_spec records the program, description and empty collections"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool", "Does useful things")
    expect spec.program to be "tool"
    expect spec.name to be "tool"
    expect spec.description to be "Does useful things"
    expect spec.flags to be []
    expect spec.options to be []
    expect spec.commands to be []
    expect spec.positionals to be []

    set record_spec to parser.new_spec({name: "record_tool", description: "From a record"})
    expect record_spec.program to be "record_tool"
    expect record_spec.description to be "From a record"
end

test "add_flag accepts short, long, long-only and record definitions"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose output")
    set spec to parser.add_flag(spec, "--dry-run", "Do not write anything")
    set spec to parser.add_flag(spec, {short: "-q", long: "--quiet", description: "Quiet mode", default: yes})
    expect length(spec.flags) to be 3
    expect spec.flags[0].short to be "-v"
    expect spec.flags[0].long to be "--verbose"
    expect spec.flags[0].dest to be "verbose"
    expect spec.flags[0].description to be "Verbose output"
    expect spec.flags[1].short to be nothing
    expect spec.flags[1].long to be "--dry-run"
    expect spec.flags[1].dest to be "dry_run"
    expect spec.flags[2].default to be yes
end

test "add_option accepts descriptions, defaults, metavars and types"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "-o", "--output", "Output file", {default: "out.txt", metavar: "FILE"})
    set spec to parser.add_option(spec, "--count", "Number of runs", {type: "int", default: 1})
    set spec to parser.add_option(spec, {long: "--mode", description: "Mode", choices: ["fast", "slow"]})
    expect length(spec.options) to be 3
    expect spec.options[0].dest to be "output"
    expect spec.options[0].default to be "out.txt"
    expect spec.options[0].metavar to be "FILE"
    expect spec.options[1].type to be "int"
    expect spec.options[1].default to be 1
    expect spec.options[2].choices to be ["fast", "slow"]
end

test "parse_args reads long and short flags"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose")
    set spec to parser.add_flag(spec, "-q", "--quiet", "Quiet")
    set result to parser.parse_args(spec, ["--verbose", "-q"])
    expect result.flags.verbose to be yes
    expect result.flags.quiet to be yes
    expect result.values.verbose to be yes
    expect result.values.quiet to be yes
end

test "parse_args expands clustered short flags"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose")
    set spec to parser.add_flag(spec, "-q", "--quiet", "Quiet")
    set spec to parser.add_flag(spec, "-f", "--force", "Force")
    set result to parser.parse_args(spec, ["-vqf"])
    expect result.flags.verbose to be yes
    expect result.flags.quiet to be yes
    expect result.flags.force to be yes
end

test "parse_args reads long options in space and equals forms"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "-o", "--output", "Output file")
    set spec to parser.add_option(spec, "-n", "--count", "Count", {type: "int"})
    set result to parser.parse_args(spec, ["--output=file.txt", "--count", "3", "input.txt"])
    expect result.options.output to be "file.txt"
    expect result.options.count to be 3
    expect result.positionals to be ["input.txt"]
end

test "parse_args reads attached and separate short option values"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "-o", "--output", "Output file")
    set spec to parser.add_option(spec, "-n", "--count", "Count", {type: "int"})
    set attached to parser.parse_args(spec, ["-ofile.txt", "-n2"])
    set separate to parser.parse_args(spec, ["-o", "other.txt", "-n", "4"])
    expect attached.options.output to be "file.txt"
    expect attached.options.count to be 2
    expect separate.options.output to be "other.txt"
    expect separate.options.count to be 4
end

test "parse_args fills defaults for absent flags and options"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose")
    set spec to parser.add_option(spec, "-o", "--output", "Output file", {default: "out.txt"})
    set spec to parser.add_option(spec, "-n", "--count", "Count", {type: "int", default: 1})
    set result to parser.parse_args(spec, [])
    expect result.flags.verbose to be no
    expect result.options.output to be "out.txt"
    expect result.options.count to be 1
end

test "parse_args coerces numbers, booleans and choices"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "--count", "Count", {type: "int"})
    set spec to parser.add_option(spec, "--ratio", "Ratio", {type: "number"})
    set spec to parser.add_option(spec, "--debug", "Debug", {type: "bool"})
    set spec to parser.add_option(spec, "--mode", "Mode", {choices: ["fast", "slow"]})
    set result to parser.parse_args(spec, ["--count", "5", "--ratio", "1.5", "--debug", "yes", "--mode", "fast"])
    expect result.options.count to be 5
    expect result.options.ratio to be 1.5
    expect result.options.debug to be yes
    expect result.options.mode to be "fast"
end

test "parse_args collects repeated multiple options"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "--tag", "Tag", {multiple: yes})
    set result to parser.parse_args(spec, ["--tag", "red", "--tag", "blue"])
    set empty to parser.parse_args(spec, [])
    expect result.options.tag to be ["red", "blue"]
    expect empty.options.tag to be []
end

test "parse_args counts repeated count flags"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, {short: "-v", long: "--verbose", action: "count", description: "Verbosity"})
    set result to parser.parse_args(spec, ["-vvv"])
    expect result.flags.verbose to be 3
end

test "parse_args honours the double dash terminator"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose")
    set result to parser.parse_args(spec, ["--", "--verbose", "-5"])
    expect result.flags.verbose to be no
    expect result.positionals to be ["--verbose", "-5"]
end

test "parse_args keeps negative numbers as positional arguments"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set result to parser.parse_args(spec, ["-5", "10"])
    expect result.positionals to be ["-5", "10"]
end

test "parse_args accepts unknown tokens when allow_unknown is enabled"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool", "Lenient", {allow_unknown: yes})
    set result to parser.parse_args(spec, ["--mystery", "value"])
    expect result.positionals to be ["--mystery", "value"]
end

test "parse_args supports negated long flags"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-c", "--color", "Color", {default: yes})
    set enabled to parser.parse_args(spec, [])
    set disabled to parser.parse_args(spec, ["--no-color"])
    expect enabled.flags.color to be yes
    expect disabled.flags.color to be no
end

test "parse_args rejects unknown options"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set caught to no
    try
        set result to parser.parse_args(spec, ["--bogus"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        set result to parser.parse_args(spec, ["-z"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "parse_args rejects options without values"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "-o", "--output", "Output file")
    set caught to no
    try
        set result to parser.parse_args(spec, ["--output"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        set result to parser.parse_args(spec, ["-o"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "parse_args rejects values given to flags"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose")
    set caught to no
    try
        set result to parser.parse_args(spec, ["--verbose=yes"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "parse_args rejects invalid typed values and choices"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "--count", "Count", {type: "int"})
    set spec to parser.add_option(spec, "--debug", "Debug", {type: "bool"})
    set spec to parser.add_option(spec, "--mode", "Mode", {choices: ["fast", "slow"]})
    set caught to no
    try
        set result to parser.parse_args(spec, ["--count", "many"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        set result to parser.parse_args(spec, ["--debug", "maybe"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        set result to parser.parse_args(spec, ["--mode", "bogus"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "parse_args enforces required options and flags"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_option(spec, "-o", "--output", "Output file", {required: yes})
    set spec to parser.add_flag(spec, "-f", "--force", "Force", {required: yes})
    set caught to no
    try
        set result to parser.parse_args(spec, [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set result to parser.parse_args(spec, ["--output", "x", "--force"])
    expect result.options.output to be "x"
    expect result.flags.force to be yes
end

test "add_positional assigns named and variadic arguments"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_positional(spec, "input", "Input file")
    set spec to parser.add_positional(spec, {name: "rest", description: "Extra", multiple: yes, required: no})
    set result to parser.parse_args(spec, ["a.txt", "b", "c"])
    expect result.positionals to be ["a.txt", "b", "c"]
    expect result.positional_values.input to be "a.txt"
    expect result.positional_values.rest to be ["b", "c"]
end

test "parse_args selects a command and parses command-specific values"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose")
    set spec to parser.add_command(spec, "build", "Build project", {aliases: ["b"], flags: [{short: "-f", long: "--force", description: "Force"}], options: [{long: "--target", description: "Target", default: "all"}], positionals: [{name: "source", required: no}]})
    set result to parser.parse_args(spec, ["-v", "build", "-f", "--target", "wasm", "src"])
    expect result.command to be "build"
    expect result.subcommand to be "build"
    expect result.command_path to be ["build"]
    expect result.flags.verbose to be yes
    expect result.flags.force to be yes
    expect result.options.target to be "wasm"
    expect result.positionals to be ["src"]
    expect result.positional_values.source to be "src"
end

test "parse_args matches command aliases and nested commands"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool")
    set spec to parser.add_command(spec, "remote", "Manage remotes", {aliases: ["r"], commands: [{name: "add", description: "Add a remote"}]})
    set result to parser.parse_args(spec, ["r", "add", "origin"])
    expect result.command to be "add"
    expect result.command_path to be ["remote", "add"]
    expect result.positionals to be ["origin"]
end

test "new_spec installs commands and positionals from its options record"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool", "Desc", {positionals: [{name: "file", required: no}], commands: [{name: "run", aliases: ["r"], description: "Run it"}]})
    set result to parser.parse_args(spec, ["r", "data.txt"])
    expect length(spec.commands) to be 1
    expect spec.commands[0].aliases to be ["r"]
    expect result.command to be "run"
    expect result.positionals to be ["data.txt"]
    expect result.positional_values.file to be "data.txt"
end

test "format_help renders usage, descriptions, flags, options and commands"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool", "Does useful things", {epilog: "See the manual."})
    set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose output")
    set spec to parser.add_option(spec, "-o", "--output", "Output file", {default: "out.txt", required: yes})
    set spec to parser.add_command(spec, "build", "Build project")
    set help to parser.format_help(spec)
    expect contains(help, "Usage: tool [options] <command>") to be yes
    expect contains(help, "Does useful things") to be yes
    expect contains(help, "Flags:") to be yes
    expect contains(help, "-v, --verbose") to be yes
    expect contains(help, "Options:") to be yes
    expect contains(help, "--output OUTPUT") to be yes
    expect contains(help, "(default: out.txt)") to be yes
    expect contains(help, "(required)") to be yes
    expect contains(help, "Commands:") to be yes
    expect contains(help, "build") to be yes
    expect contains(help, "See the manual.") to be yes
end

test "format_help respects custom usage and hides hidden options"
    import cli_arg_parser as parser
    set spec to parser.new_spec("tool", "Desc", {usage: "tool <file>"})
    set spec to parser.add_option(spec, "--secret", "Hidden", {hidden: yes})
    set help to parser.format_help(spec)
    expect contains(help, "Usage: tool <file>") to be yes
    expect contains(help, "--secret") to be no
end

test "builders and parsers reject malformed input"
    import cli_arg_parser as parser
    set caught to no
    try
        set spec to parser.add_flag(parser.new_spec("tool"), "")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set spec to parser.add_command(parser.new_spec("tool"), "")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to parser.parse_args("not a spec", [])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to parser.parse_args(parser.new_spec("tool"), "not a list")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set help to parser.format_help("not a spec")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
