// cli_shell_words - pure Redblue shell word parsing.
//
// The package exposes a small, predictable surface:
//
//   split_command(command)  parse a command line into words
//   join_command(words)     render words as a safely quoted command line
//   quote_arg(argument)     quote one argument for a POSIX-style shell
//   unquote_arg(argument)   remove shell quoting from arbitrary text
//   split_command_strict(command)  tokenize after rejecting shell operators/newlines
//   unquote_word(argument)  strictly unquote exactly one shell word
//
// Parsing follows the POSIX shell word rules that matter for command lines:
// whitespace separates words, single quotes preserve everything literally,
// double quotes preserve text while allowing a small set of escapes, and a
// backslash outside quotes escapes the next character. The functions never
// expand variables, globs, or command substitutions; they only tokenize text.
//
// Input is materialised as bytes once per operation and scanned with integer
// offsets, so scanning stays linear even though text.slice is O(n) in this
// runtime (OOS-001). NUL bytes are rejected because a POSIX command string is
// NUL-terminated and quoting cannot make an embedded NUL safe. Carriage return
// is intentionally treated as whitespace here, matching the package's
// documented tokenizer rules rather than bash's literal-CR behaviour.
module cli_shell_words
    constant VERSION to "0.1.0"
    constant WHITESPACE_CHARS to " \t\n\r"
    constant WHITESPACE to WHITESPACE_CHARS
    constant NAME_LETTERS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
    constant NAME_CHARS to NAME_LETTERS + "0123456789_"
    // POSIX shell safe set. '%' is intentionally left unquoted because this
    // package targets POSIX shells, not Windows cmd.exe (where '%' expands).
    constant SAFE_ARGUMENT_CHARS to NAME_CHARS + "@%+=:,./-"
    constant SAFE_CHARS to SAFE_ARGUMENT_CHARS
    constant NAME_START_CLASS to "a-zA-Z_"
    constant NAME_CLASS to NAME_START_CLASS + "0-9"
    constant MAX_INPUT_BYTES to 1048576
    constant MAX_WORDS to 100000
    constant SCAN_CHUNK_BYTES to 250000
    constant FLUSH_CHUNK_BYTES to 8192
    constant PLAIN_CHUNK_CHARS to 65536
    constant SAFE_ARGUMENT_PATTERN to "\\A[" + SAFE_ARGUMENT_CHARS + "]*\\z"
    constant ASSIGNMENT_PATTERN to "\\A[" + NAME_START_CLASS + "][" + NAME_CLASS + "]*\\+?="
    constant QUOTE_BYTE to 39
    constant DOUBLE_QUOTE_BYTE to 34
    constant BACKSLASH_BYTE to 92
    constant NEWLINE_BYTE to 10
    to _csw_fail(reason)
        // assert(no, ...) is the runtime's catchable failure primitive; keep it
        // in a single helper so every public entry point reports the same
        // package-prefixed error instead of leaking runtime text.
        assert(no, "cli_shell_words: " + reason)
        give back nothing
    end
    to _csw_strict_word_violation(argument, unquoted_assignment, unquoted_leading_eq, context)
        if unquoted_leading_eq and length(argument) > 1 then
            give back "unquoted leading '=' word is not allowed in " + context
        end
        if unquoted_assignment then
            give back "unquoted assignment word is not allowed in " + context
        end
        give back nothing
    end
    to _csw_unquoted_assignment(source, start_index, stop_index, argument)
        if not regex.is_match(argument, ASSIGNMENT_PATTERN) then
            give back no
        end
        set csw_uaw_index to start_index
        while csw_uaw_index < stop_index
            set csw_uaw_byte to source[csw_uaw_index]
            if csw_uaw_byte is 61 then
                give back yes
            end
            if csw_uaw_byte is not 43 and not _csw_is_name_byte(csw_uaw_byte) then
                give back no
            end
            set csw_uaw_index to csw_uaw_index + 1
        end
        give back no
    end
    to _csw_require_text(value, label)
        if not is_text(value) then
            _csw_fail(label + " must be text")
        end
        set csw_rt_chars to length(value)
        if csw_rt_chars > MAX_INPUT_BYTES then
            _csw_fail(label + " must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
        end
        if csw_rt_chars > 262144 then
            if length(bytes.from_text(value)) > MAX_INPUT_BYTES then
                _csw_fail(label + " must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
            end
        end
        if text.index_of(value, bytes.text([0])) is not nothing then
            _csw_fail(label + " must not contain NUL bytes")
        end
        give back value
    end
    to _csw_is_space_byte(byte)
        if byte is 32 or byte is 9 or byte is 10 or byte is 13 then
            give back yes
        end
        give back no
    end
    to _csw_is_double_escape_byte(byte)
        if byte is DOUBLE_QUOTE_BYTE or byte is BACKSLASH_BYTE or byte is 36 or byte is 96 then
            give back yes
        end
        give back no
    end
    to _csw_is_name_start_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte is 95 then
            give back yes
        end
        give back no
    end
    to _csw_is_name_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        give back _csw_is_name_start_byte(byte)
    end
    to _csw_is_reserved_word(argument)
        if argument is "if" or argument is "then" or argument is "else" or argument is "elif" then
            give back yes
        end
        if argument is "fi" or argument is "for" or argument is "while" or argument is "until" then
            give back yes
        end
        if argument is "do" or argument is "done" or argument is "case" or argument is "esac" then
            give back yes
        end
        if argument is "in" or argument is "function" or argument is "select" or argument is "time" then
            give back yes
        end
        if argument is "coproc" or argument is "exec" or argument is "command" or argument is "builtin" then
            give back yes
        end
        give back no
    end
    to _csw_is_strict_operator_byte(byte)
        if byte is 59 or byte is 38 or byte is 124 or byte is 60 or byte is 62 then
            give back yes
        end
        if byte is 40 or byte is 41 then
            give back yes
        end
        give back no
    end
    to _csw_is_strict_expansion_byte(byte)
        if byte is 36 or byte is 96 or byte is 33 then
            give back yes
        end
        give back no
    end
    to _csw_is_strict_glob_byte(byte)
        if byte is 42 or byte is 63 or byte is 91 or byte is 93 then
            give back yes
        end
        if byte is 123 or byte is 125 or byte is 126 then
            give back yes
        end
        give back no
    end
    to _csw_is_strict_meta_byte(byte)
        if _csw_is_strict_expansion_byte(byte) then
            give back yes
        end
        if _csw_is_strict_glob_byte(byte) then
            give back yes
        end
        give back no
    end
    to _csw_strict_plain_violation(byte, started)
        if _csw_is_strict_operator_byte(byte) then
            give back "unquoted shell operator is not allowed in "
        end
        if byte is 35 and not started then
            give back "unquoted comment is not allowed in "
        end
        if _csw_is_strict_meta_byte(byte) then
            give back "unquoted shell expansion or glob metacharacter is not allowed in "
        end
        give back nothing
    end
    to _csw_needs_quoting(argument)
        if argument is "" then
            give back yes
        end
        if _csw_is_reserved_word(argument) then
            give back yes
        end
        if not regex.is_match(argument, SAFE_ARGUMENT_PATTERN) then
            give back yes
        end
        if regex.is_match(argument, ASSIGNMENT_PATTERN) then
            give back yes
        end
        if text.starts_with(argument, "=") then
            if length(argument) > 1 then
                give back yes
            end
        end
        give back no
    end
    to _csw_quoted_output_length(argument, needs_quoting)
        if not needs_quoting then
            give back length(argument)
        end
        set csw_ql_source to bytes.from_text(argument)
        set csw_ql_quotes to text.count(argument, "'")
        set csw_ql_length to length(csw_ql_source) + 3 * csw_ql_quotes + 2
        if csw_ql_length > MAX_INPUT_BYTES then
            _csw_fail("quoted argument must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
        end
        give back csw_ql_length
    end
    to _csw_split_plain_whitespace(command, strict)
        if strict then
            set csw_pw_lf_at to text.index_of(command, "\n")
            set csw_pw_cr_at to text.index_of(command, "\r")
            if csw_pw_lf_at is not nothing then
                if csw_pw_cr_at is nothing then
                    _csw_fail("newline is not allowed in strict command line")
                else if csw_pw_lf_at < csw_pw_cr_at then
                    _csw_fail("newline is not allowed in strict command line")
                else
                    _csw_fail("carriage return is not allowed in strict command line")
                end
            end
            if csw_pw_cr_at is not nothing then
                _csw_fail("carriage return is not allowed in strict command line")
            end
        end
        set csw_pw_total to length(command)
        set csw_pw_pos to 0
        set csw_pw_carry to ""
        set csw_pw_words to []
        while csw_pw_pos < csw_pw_total
            set csw_pw_stop to csw_pw_pos + PLAIN_CHUNK_CHARS
            if csw_pw_stop > csw_pw_total then
                set csw_pw_stop to csw_pw_total
            end
            set csw_pw_chunk to text.slice(command, csw_pw_pos, csw_pw_stop - csw_pw_pos)
            set csw_pw_pos to csw_pw_stop
            set csw_pw_at_end to no
            if csw_pw_pos >= csw_pw_total then
                set csw_pw_at_end to yes
            end
            set csw_pw_ends_space to no
            if text.ends_with(csw_pw_chunk, " ") or text.ends_with(csw_pw_chunk, "\t") or text.ends_with(csw_pw_chunk, "\n") or text.ends_with(csw_pw_chunk, "\r") then
                set csw_pw_ends_space to yes
            end
            set csw_pw_raw to regex.split(csw_pw_carry + csw_pw_chunk, "[ \t\n\r]+")
            set csw_pw_carry to ""
            set csw_pw_count to length(csw_pw_raw)
            set csw_pw_index to 0
            while csw_pw_index < csw_pw_count
                set csw_pw_word to csw_pw_raw[csw_pw_index]
                if length(csw_pw_word) > 0 then
                    if not csw_pw_at_end and not csw_pw_ends_space and csw_pw_index is csw_pw_count - 1 then
                        set csw_pw_carry to csw_pw_word
                    else
                        if length(csw_pw_words) >= MAX_WORDS then
                            _csw_fail("command must contain at most " + to_text(MAX_WORDS) + " words")
                        end
                        if strict then
                            set csw_pw_violation to _csw_strict_word_violation(csw_pw_word, regex.is_match(csw_pw_word, ASSIGNMENT_PATTERN), text.starts_with(csw_pw_word, "="), "strict command line")
                            if csw_pw_violation is not nothing then
                                _csw_fail(csw_pw_violation)
                            end
                        end
                        append("csw_pw_words", csw_pw_word)
                    end
                end
                set csw_pw_index to csw_pw_index + 1
            end
        end
        give back csw_pw_words
    end
    to _csw_can_plain_split(command, strict)
        if text.index_of(command, "'") is not nothing then
            give back no
        end
        if text.index_of(command, "\"") is not nothing then
            give back no
        end
        if text.index_of(command, "\\") is not nothing then
            give back no
        end
        if strict then
            set csw_cp_source to bytes.from_text(command)
            set csw_cp_total to length(csw_cp_source)
            set csw_cp_index to 0
            while csw_cp_index < csw_cp_total
                set csw_cp_stop to csw_cp_index + SCAN_CHUNK_BYTES
                if csw_cp_stop > csw_cp_total then
                    set csw_cp_stop to csw_cp_total
                end
                while csw_cp_index < csw_cp_stop
                    set csw_cp_byte to csw_cp_source[csw_cp_index]
                    if csw_cp_byte is 10 or csw_cp_byte is 13 then
                        give back no
                    end
                    if csw_cp_byte is 35 then
                        give back no
                    end
                    if _csw_is_strict_operator_byte(csw_cp_byte) then
                        give back no
                    end
                    if _csw_is_strict_meta_byte(csw_cp_byte) then
                        give back no
                    end
                    set csw_cp_index to csw_cp_index + 1
                end
            end
        end
        give back yes
    end
    to _csw_parts_text(parts)
        if length(parts) is 0 then
            give back ""
        end
        give back text.join(parts, "")
    end
    to _csw_split_command(command, strict)
        set csw_sc_command to _csw_require_text(command, "command")
        set csw_sc_strict to strict
        if _csw_can_plain_split(csw_sc_command, csw_sc_strict) then
            give back _csw_split_plain_whitespace(csw_sc_command, csw_sc_strict)
        end
        set csw_sc_source to bytes.from_text(csw_sc_command)
        set csw_sc_total to length(csw_sc_source)
        set csw_sc_index to 0
        set csw_sc_words to []
        set csw_sc_parts to []
        set csw_sc_buf to []
        set csw_sc_started to no
        set csw_sc_leading_eq to no
        set csw_sc_word_start to 0
        set csw_sc_state to "plain"
        while csw_sc_index < csw_sc_total
            set csw_sc_stop to csw_sc_index + SCAN_CHUNK_BYTES
            if csw_sc_stop > csw_sc_total then
                set csw_sc_stop to csw_sc_total
            end
            while csw_sc_index < csw_sc_stop
                set csw_sc_byte to csw_sc_source[csw_sc_index]
                if csw_sc_state is "single" then
                    if csw_sc_strict and csw_sc_byte is 10 then
                        _csw_fail("newline is not allowed in strict command line")
                    end
                    if csw_sc_strict and csw_sc_byte is 13 then
                        _csw_fail("carriage return is not allowed in strict command line")
                    end
                    if csw_sc_byte is QUOTE_BYTE then
                        set csw_sc_state to "plain"
                        set csw_sc_index to csw_sc_index + 1
                    else
                        append("csw_sc_buf", csw_sc_byte)
                        set csw_sc_index to csw_sc_index + 1
                    end
                else if csw_sc_state is "double" then
                    if csw_sc_strict and csw_sc_byte is 10 then
                        _csw_fail("newline is not allowed in strict command line")
                    end
                    if csw_sc_strict and csw_sc_byte is 13 then
                        _csw_fail("carriage return is not allowed in strict command line")
                    end
                    if csw_sc_byte is DOUBLE_QUOTE_BYTE then
                        set csw_sc_state to "plain"
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is BACKSLASH_BYTE then
                        if csw_sc_index + 1 >= csw_sc_total then
                            _csw_fail("dangling backslash in double quotes")
                        end
                        set csw_sc_next to csw_sc_source[csw_sc_index + 1]
                        if csw_sc_next is NEWLINE_BYTE then
                            if csw_sc_strict then
                                _csw_fail("newline is not allowed in strict command line")
                            end
                            set csw_sc_index to csw_sc_index + 2
                        else if csw_sc_strict and csw_sc_next is 13 then
                            _csw_fail("carriage return is not allowed in strict command line")
                        else if _csw_is_double_escape_byte(csw_sc_next) then
                            append("csw_sc_buf", csw_sc_next)
                            set csw_sc_index to csw_sc_index + 2
                        else
                            append("csw_sc_buf", BACKSLASH_BYTE)
                            append("csw_sc_buf", csw_sc_next)
                            set csw_sc_index to csw_sc_index + 2
                        end
                    else
                        if csw_sc_strict then
                            if _csw_is_strict_expansion_byte(csw_sc_byte) then
                                _csw_fail("shell expansion is not allowed in strict command line")
                            end
                        end
                        append("csw_sc_buf", csw_sc_byte)
                        set csw_sc_index to csw_sc_index + 1
                    end
                else
                    if csw_sc_strict and csw_sc_byte is 10 then
                        _csw_fail("newline is not allowed in strict command line")
                    end
                    if csw_sc_strict and csw_sc_byte is 13 then
                        _csw_fail("carriage return is not allowed in strict command line")
                    end
                    if _csw_is_space_byte(csw_sc_byte) then
                        if csw_sc_started then
                            if length(csw_sc_words) >= MAX_WORDS then
                                _csw_fail("command must contain at most " + to_text(MAX_WORDS) + " words")
                            end
                            if length(csw_sc_buf) > 0 then
                                append("csw_sc_parts", bytes.text(csw_sc_buf))
                            end
                            set csw_sc_word to _csw_parts_text(csw_sc_parts)
                            if csw_sc_strict then
                                set csw_sc_assignment to _csw_unquoted_assignment(csw_sc_source, csw_sc_word_start, csw_sc_index, csw_sc_word)
                                set csw_sc_violation to _csw_strict_word_violation(csw_sc_word, csw_sc_assignment, csw_sc_leading_eq, "strict command line")
                                if csw_sc_violation is not nothing then
                                    _csw_fail(csw_sc_violation)
                                end
                            end
                            append("csw_sc_words", csw_sc_word)
                            set csw_sc_parts to []
                            set csw_sc_buf to []
                            set csw_sc_started to no
                            set csw_sc_leading_eq to no
                        end
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is QUOTE_BYTE then
                        if not csw_sc_started then
                            set csw_sc_word_start to csw_sc_index
                        end
                        set csw_sc_state to "single"
                        set csw_sc_started to yes
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is DOUBLE_QUOTE_BYTE then
                        if not csw_sc_started then
                            set csw_sc_word_start to csw_sc_index
                        end
                        set csw_sc_state to "double"
                        set csw_sc_started to yes
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is BACKSLASH_BYTE then
                        if not csw_sc_started then
                            set csw_sc_word_start to csw_sc_index
                        end
                        if csw_sc_index + 1 >= csw_sc_total then
                            _csw_fail("dangling backslash at end of command")
                        end
                        set csw_sc_next to csw_sc_source[csw_sc_index + 1]
                        if csw_sc_next is NEWLINE_BYTE then
                            if csw_sc_strict then
                                _csw_fail("newline is not allowed in strict command line")
                            end
                            set csw_sc_index to csw_sc_index + 2
                        else if csw_sc_strict and csw_sc_next is 13 then
                            _csw_fail("carriage return is not allowed in strict command line")
                        else
                            append("csw_sc_buf", csw_sc_next)
                            set csw_sc_started to yes
                            set csw_sc_index to csw_sc_index + 2
                        end
                    else
                        if csw_sc_strict then
                            set csw_sc_violation to _csw_strict_plain_violation(csw_sc_byte, csw_sc_started)
                            if csw_sc_violation is not nothing then
                                _csw_fail(csw_sc_violation + "strict command line")
                            end
                        end
                        if csw_sc_byte is 61 and length(csw_sc_buf) is 0 and length(csw_sc_parts) is 0 then
                            set csw_sc_leading_eq to yes
                        end
                        if not csw_sc_started then
                            set csw_sc_word_start to csw_sc_index
                        end
                        append("csw_sc_buf", csw_sc_byte)
                        set csw_sc_started to yes
                        set csw_sc_index to csw_sc_index + 1
                    end
                end
                if length(csw_sc_buf) >= FLUSH_CHUNK_BYTES then
                    set csw_flush_ok to yes
                    if csw_sc_index < csw_sc_total then
                        set csw_flush_next to csw_sc_source[csw_sc_index]
                        if csw_flush_next >= 128 and csw_flush_next <= 191 then
                            set csw_flush_ok to no
                        end
                    end
                    if csw_flush_ok then
                        append("csw_sc_parts", bytes.text(csw_sc_buf))
                        set csw_sc_buf to []
                    end
                end
            end
        end
        if csw_sc_state is not "plain" then
            _csw_fail("unterminated quote in command")
        end
        if csw_sc_started then
            if length(csw_sc_words) >= MAX_WORDS then
                _csw_fail("command must contain at most " + to_text(MAX_WORDS) + " words")
            end
            if length(csw_sc_buf) > 0 then
                append("csw_sc_parts", bytes.text(csw_sc_buf))
            end
            set csw_sc_word to _csw_parts_text(csw_sc_parts)
            if csw_sc_strict then
                set csw_sc_assignment to _csw_unquoted_assignment(csw_sc_source, csw_sc_word_start, csw_sc_index, csw_sc_word)
                set csw_sc_violation to _csw_strict_word_violation(csw_sc_word, csw_sc_assignment, csw_sc_leading_eq, "strict command line")
                if csw_sc_violation is not nothing then
                    _csw_fail(csw_sc_violation)
                end
            end
            append("csw_sc_words", csw_sc_word)
        end
        give back csw_sc_words
    end
    to split_command(command)
        give back _csw_split_command(command, no)
    end
    to split_command_strict(command)
        give back _csw_split_command(command, yes)
    end
    to _csw_render_quoted(argument)
        set csw_rq_quotes to text.count(argument, "'")
        set csw_rq_output_length to length(bytes.from_text(argument)) + 3 * csw_rq_quotes + 2
        if csw_rq_output_length > MAX_INPUT_BYTES then
            _csw_fail("quoted argument must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
        end
        if csw_rq_quotes is 0 then
            give back "'" + argument + "'"
        end
        give back "'" + text.replace(argument, "'", "'\\''") + "'"
    end
    to quote_arg(argument)
        set csw_qa_argument to _csw_require_text(argument, "argument")
        if not _csw_needs_quoting(csw_qa_argument) then
            give back csw_qa_argument
        end
        give back _csw_render_quoted(csw_qa_argument)
    end
    to join_command(words)
        if not is_list(words) then
            _csw_fail("words must be a list")
        end
        if length(words) > MAX_WORDS then
            _csw_fail("words must contain at most " + to_text(MAX_WORDS) + " entries")
        end
        set csw_jc_count to length(words)
        set csw_jc_total to 0
        set csw_jc_flags to []
        set csw_jc_index to 0
        while csw_jc_index < csw_jc_count
            set csw_jc_word to words[csw_jc_index]
            _csw_require_text(csw_jc_word, "argument")
            set csw_jc_quote to _csw_needs_quoting(csw_jc_word)
            append("csw_jc_flags", csw_jc_quote)
            if csw_jc_quote then
                set csw_jc_length to _csw_quoted_output_length(csw_jc_word, csw_jc_quote)
            else
                set csw_jc_length to length(csw_jc_word)
            end
            if csw_jc_index > 0 then
                set csw_jc_total to csw_jc_total + 1
            end
            set csw_jc_total to csw_jc_total + csw_jc_length
            if csw_jc_total > MAX_INPUT_BYTES then
                _csw_fail("command must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
            end
            set csw_jc_index to csw_jc_index + 1
        end
        set csw_jc_parts to []
        set csw_jc_index to 0
        while csw_jc_index < csw_jc_count
            if csw_jc_flags[csw_jc_index] then
                append("csw_jc_parts", _csw_render_quoted(words[csw_jc_index]))
            else
                append("csw_jc_parts", words[csw_jc_index])
            end
            set csw_jc_index to csw_jc_index + 1
        end
        give back text.join(csw_jc_parts, " ")
    end
    to unquote_arg(argument)
        set csw_ua_argument to _csw_require_text(argument, "argument")
        if text.index_of(csw_ua_argument, "'") is nothing then
            if text.index_of(csw_ua_argument, "\"") is nothing then
                if text.index_of(csw_ua_argument, "\\") is nothing then
                    give back csw_ua_argument
                end
            end
        end
        set csw_ua_source to bytes.from_text(csw_ua_argument)
        set csw_ua_total to length(csw_ua_source)
        set csw_ua_index to 0
        set csw_ua_parts to []
        set csw_ua_buf to []
        set csw_ua_state to "plain"
        while csw_ua_index < csw_ua_total
            set csw_ua_stop to csw_ua_index + SCAN_CHUNK_BYTES
            if csw_ua_stop > csw_ua_total then
                set csw_ua_stop to csw_ua_total
            end
            while csw_ua_index < csw_ua_stop
                set csw_ua_byte to csw_ua_source[csw_ua_index]
                if csw_ua_state is "single" then
                    if csw_ua_byte is QUOTE_BYTE then
                        set csw_ua_state to "plain"
                        set csw_ua_index to csw_ua_index + 1
                    else
                        append("csw_ua_buf", csw_ua_byte)
                        set csw_ua_index to csw_ua_index + 1
                    end
                else if csw_ua_state is "double" then
                    if csw_ua_byte is DOUBLE_QUOTE_BYTE then
                        set csw_ua_state to "plain"
                        set csw_ua_index to csw_ua_index + 1
                    else if csw_ua_byte is BACKSLASH_BYTE then
                        if csw_ua_index + 1 >= csw_ua_total then
                            _csw_fail("dangling backslash in double quotes")
                        end
                        set csw_ua_next to csw_ua_source[csw_ua_index + 1]
                        if csw_ua_next is NEWLINE_BYTE then
                            set csw_ua_index to csw_ua_index + 2
                        else if _csw_is_double_escape_byte(csw_ua_next) then
                            append("csw_ua_buf", csw_ua_next)
                            set csw_ua_index to csw_ua_index + 2
                        else
                            append("csw_ua_buf", BACKSLASH_BYTE)
                            append("csw_ua_buf", csw_ua_next)
                            set csw_ua_index to csw_ua_index + 2
                        end
                    else
                        append("csw_ua_buf", csw_ua_byte)
                        set csw_ua_index to csw_ua_index + 1
                    end
                else
                    if csw_ua_byte is QUOTE_BYTE then
                        set csw_ua_state to "single"
                        set csw_ua_index to csw_ua_index + 1
                    else if csw_ua_byte is DOUBLE_QUOTE_BYTE then
                        set csw_ua_state to "double"
                        set csw_ua_index to csw_ua_index + 1
                    else if csw_ua_byte is BACKSLASH_BYTE then
                        if csw_ua_index + 1 >= csw_ua_total then
                            _csw_fail("dangling backslash at end of argument")
                        end
                        set csw_ua_next to csw_ua_source[csw_ua_index + 1]
                        if csw_ua_next is NEWLINE_BYTE then
                            set csw_ua_index to csw_ua_index + 2
                        else
                            append("csw_ua_buf", csw_ua_next)
                            set csw_ua_index to csw_ua_index + 2
                        end
                    else
                        append("csw_ua_buf", csw_ua_byte)
                        set csw_ua_index to csw_ua_index + 1
                    end
                end
                if length(csw_ua_buf) >= FLUSH_CHUNK_BYTES then
                    set csw_flush_ok to yes
                    if csw_ua_index < csw_ua_total then
                        set csw_flush_next to csw_ua_source[csw_ua_index]
                        if csw_flush_next >= 128 and csw_flush_next <= 191 then
                            set csw_flush_ok to no
                        end
                    end
                    if csw_flush_ok then
                        append("csw_ua_parts", bytes.text(csw_ua_buf))
                        set csw_ua_buf to []
                    end
                end
            end
        end
        if csw_ua_state is not "plain" then
            _csw_fail("unterminated quote in argument")
        end
        if length(csw_ua_buf) > 0 then
            append("csw_ua_parts", bytes.text(csw_ua_buf))
        end
        give back _csw_parts_text(csw_ua_parts)
    end
    to unquote_word(argument)
        set csw_uw_argument to _csw_require_text(argument, "argument")
        if csw_uw_argument is "" then
            _csw_fail("expected exactly one shell word")
        end
        set csw_uw_source to bytes.from_text(csw_uw_argument)
        set csw_uw_total to length(csw_uw_source)
        set csw_uw_index to 0
        set csw_uw_parts to []
        set csw_uw_buf to []
        set csw_uw_state to "plain"
        set csw_uw_started to no
        set csw_uw_leading_eq to no
        while csw_uw_index < csw_uw_total
            set csw_uw_stop to csw_uw_index + SCAN_CHUNK_BYTES
            if csw_uw_stop > csw_uw_total then
                set csw_uw_stop to csw_uw_total
            end
            while csw_uw_index < csw_uw_stop
                set csw_uw_byte to csw_uw_source[csw_uw_index]
                if csw_uw_state is "single" then
                    if csw_uw_byte is 10 then
                        _csw_fail("newline is not allowed in a single shell word")
                    end
                    if csw_uw_byte is 13 then
                        _csw_fail("carriage return is not allowed in a single shell word")
                    end
                    if csw_uw_byte is QUOTE_BYTE then
                        set csw_uw_state to "plain"
                        set csw_uw_index to csw_uw_index + 1
                    else
                        append("csw_uw_buf", csw_uw_byte)
                        set csw_uw_index to csw_uw_index + 1
                    end
                else if csw_uw_state is "double" then
                    if csw_uw_byte is 10 then
                        _csw_fail("newline is not allowed in a single shell word")
                    end
                    if csw_uw_byte is 13 then
                        _csw_fail("carriage return is not allowed in a single shell word")
                    end
                    if csw_uw_byte is DOUBLE_QUOTE_BYTE then
                        set csw_uw_state to "plain"
                        set csw_uw_index to csw_uw_index + 1
                    else if csw_uw_byte is BACKSLASH_BYTE then
                        if csw_uw_index + 1 >= csw_uw_total then
                            _csw_fail("dangling backslash in double quotes")
                        end
                        set csw_uw_next to csw_uw_source[csw_uw_index + 1]
                        if csw_uw_next is NEWLINE_BYTE then
                            _csw_fail("newline is not allowed in a single shell word")
                        else if csw_uw_next is 13 then
                            _csw_fail("carriage return is not allowed in a single shell word")
                        else if _csw_is_double_escape_byte(csw_uw_next) then
                            append("csw_uw_buf", csw_uw_next)
                            set csw_uw_index to csw_uw_index + 2
                        else
                            append("csw_uw_buf", BACKSLASH_BYTE)
                            append("csw_uw_buf", csw_uw_next)
                            set csw_uw_index to csw_uw_index + 2
                        end
                    else
                        if _csw_is_strict_expansion_byte(csw_uw_byte) then
                            _csw_fail("shell expansion is not allowed in a single shell word")
                        end
                        append("csw_uw_buf", csw_uw_byte)
                        set csw_uw_index to csw_uw_index + 1
                    end
                else
                    if _csw_is_space_byte(csw_uw_byte) then
                        _csw_fail("unquoted whitespace is not allowed in a single shell word")
                    end
                    set csw_uw_violation to _csw_strict_plain_violation(csw_uw_byte, csw_uw_started)
                    if csw_uw_violation is not nothing then
                        _csw_fail(csw_uw_violation + "a single shell word")
                    end
                    if csw_uw_byte is QUOTE_BYTE then
                        set csw_uw_state to "single"
                        set csw_uw_started to yes
                        set csw_uw_index to csw_uw_index + 1
                    else if csw_uw_byte is DOUBLE_QUOTE_BYTE then
                        set csw_uw_state to "double"
                        set csw_uw_started to yes
                        set csw_uw_index to csw_uw_index + 1
                    else if csw_uw_byte is BACKSLASH_BYTE then
                        if csw_uw_index + 1 >= csw_uw_total then
                            _csw_fail("dangling backslash at end of argument")
                        end
                        set csw_uw_next to csw_uw_source[csw_uw_index + 1]
                        if csw_uw_next is NEWLINE_BYTE then
                            _csw_fail("newline is not allowed in a single shell word")
                        else if csw_uw_next is 13 then
                            _csw_fail("carriage return is not allowed in a single shell word")
                        else
                            append("csw_uw_buf", csw_uw_next)
                            set csw_uw_started to yes
                            set csw_uw_index to csw_uw_index + 2
                        end
                    else
                        if csw_uw_byte is 61 and length(csw_uw_buf) is 0 and length(csw_uw_parts) is 0 then
                            set csw_uw_leading_eq to yes
                        end
                        append("csw_uw_buf", csw_uw_byte)
                        set csw_uw_started to yes
                        set csw_uw_index to csw_uw_index + 1
                    end
                end
                if length(csw_uw_buf) >= FLUSH_CHUNK_BYTES then
                    set csw_flush_ok to yes
                    if csw_uw_index < csw_uw_total then
                        set csw_flush_next to csw_uw_source[csw_uw_index]
                        if csw_flush_next >= 128 and csw_flush_next <= 191 then
                            set csw_flush_ok to no
                        end
                    end
                    if csw_flush_ok then
                        append("csw_uw_parts", bytes.text(csw_uw_buf))
                        set csw_uw_buf to []
                    end
                end
            end
        end
        if csw_uw_state is not "plain" then
            _csw_fail("unterminated quote in argument")
        end
        if not csw_uw_started then
            _csw_fail("expected exactly one shell word")
        end
        if length(csw_uw_buf) > 0 then
            append("csw_uw_parts", bytes.text(csw_uw_buf))
        end
        set csw_uw_result to _csw_parts_text(csw_uw_parts)
        set csw_uw_assignment to _csw_unquoted_assignment(csw_uw_source, 0, csw_uw_total, csw_uw_result)
        set csw_uw_violation to _csw_strict_word_violation(csw_uw_result, csw_uw_assignment, csw_uw_leading_eq, "a single shell word")
        if csw_uw_violation is not nothing then
            _csw_fail(csw_uw_violation)
        end
        give back csw_uw_result
    end
    to version()
        give back VERSION
    end
    to character_sets()
        give back {whitespace: WHITESPACE, safe: SAFE_CHARS}
    end
end
