// cli_shell_words - pure Redblue shell word parsing.
//
// The package exposes a small, predictable surface:
//
//   split_command(command)  parse a command line into words
//   join_command(words)     render words as a safely quoted command line
//   quote_arg(argument)     quote one argument for a POSIX-style shell
//   unquote_arg(argument)   remove shell quoting from one argument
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
    constant WHITESPACE to " \t\n\r"
    constant SAFE_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-"
    constant MAX_INPUT_BYTES to 1048576
    constant MAX_WORDS to 100000
    constant SCAN_CHUNK_BYTES to 250000
    constant QUOTE_BYTE to 39
    constant DOUBLE_QUOTE_BYTE to 34
    constant BACKSLASH_BYTE to 92
    constant NEWLINE_BYTE to 10
    to _csw_fail(reason)
        assert(no, "cli_shell_words: " + reason)
        give back nothing
    end
    to _csw_require_text(value, label)
        if not is_text(value) then
            _csw_fail(label + " must be text")
        end
        if length(value) > MAX_INPUT_BYTES then
            _csw_fail(label + " must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
        end
        if text.index_of(value, bytes.text([0])) is not nothing then
            _csw_fail(label + " must not contain NUL bytes")
        end
        if length(bytes.from_text(value)) > MAX_INPUT_BYTES then
            _csw_fail(label + " must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
        end
        give back value
    end
    to _csw_require_words(words)
        if not is_list(words) then
            _csw_fail("words must be a list")
        end
        if length(words) > MAX_WORDS then
            _csw_fail("words must contain at most " + to_text(MAX_WORDS) + " entries")
        end
        for each csw_rw_word in words
            _csw_require_text(csw_rw_word, "argument")
        end
        give back words
    end
    to _csw_is_space_byte(byte)
        if byte is 32 or byte is 9 or byte is 10 or byte is 13 then
            give back yes
        end
        give back no
    end
    to _csw_is_safe_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte is 95 or byte is 64 or byte is 37 or byte is 43 then
            give back yes
        end
        if byte is 61 or byte is 58 or byte is 44 or byte is 46 or byte is 47 or byte is 45 then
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
    to _csw_needs_quoting(argument)
        if argument is "" then
            give back yes
        end
        set csw_nq_source to bytes.from_text(argument)
        set csw_nq_total to length(csw_nq_source)
        set csw_nq_index to 0
        while csw_nq_index < csw_nq_total
            set csw_nq_stop to csw_nq_index + SCAN_CHUNK_BYTES
            if csw_nq_stop > csw_nq_total then
                set csw_nq_stop to csw_nq_total
            end
            while csw_nq_index < csw_nq_stop
                if not _csw_is_safe_byte(csw_nq_source[csw_nq_index]) then
                    give back yes
                end
                set csw_nq_index to csw_nq_index + 1
            end
        end
        give back no
    end
    to _csw_count_quote_bytes(source)
        set csw_cq_total to length(source)
        set csw_cq_index to 0
        set csw_cq_count to 0
        while csw_cq_index < csw_cq_total
            set csw_cq_stop to csw_cq_index + SCAN_CHUNK_BYTES
            if csw_cq_stop > csw_cq_total then
                set csw_cq_stop to csw_cq_total
            end
            while csw_cq_index < csw_cq_stop
                if source[csw_cq_index] is QUOTE_BYTE then
                    set csw_cq_count to csw_cq_count + 1
                end
                set csw_cq_index to csw_cq_index + 1
            end
        end
        give back csw_cq_count
    end
    to split_command(command)
        set csw_sc_command to _csw_require_text(command, "command")
        set csw_sc_source to bytes.from_text(csw_sc_command)
        set csw_sc_total to length(csw_sc_source)
        set csw_sc_index to 0
        set csw_sc_words to []
        set csw_sc_bytes to []
        set csw_sc_started to no
        set csw_sc_state to "plain"
        while csw_sc_index < csw_sc_total
            set csw_sc_stop to csw_sc_index + SCAN_CHUNK_BYTES
            if csw_sc_stop > csw_sc_total then
                set csw_sc_stop to csw_sc_total
            end
            while csw_sc_index < csw_sc_stop
                set csw_sc_byte to csw_sc_source[csw_sc_index]
                if csw_sc_state is "single" then
                    if csw_sc_byte is QUOTE_BYTE then
                        set csw_sc_state to "plain"
                        set csw_sc_index to csw_sc_index + 1
                    else
                        append("csw_sc_bytes", csw_sc_byte)
                        set csw_sc_index to csw_sc_index + 1
                    end
                else if csw_sc_state is "double" then
                    if csw_sc_byte is DOUBLE_QUOTE_BYTE then
                        set csw_sc_state to "plain"
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is BACKSLASH_BYTE then
                        if csw_sc_index + 1 >= csw_sc_total then
                            _csw_fail("dangling backslash in double quotes")
                        end
                        set csw_sc_next to csw_sc_source[csw_sc_index + 1]
                        if csw_sc_next is NEWLINE_BYTE then
                            set csw_sc_index to csw_sc_index + 2
                        else if _csw_is_double_escape_byte(csw_sc_next) then
                            append("csw_sc_bytes", csw_sc_next)
                            set csw_sc_index to csw_sc_index + 2
                        else
                            append("csw_sc_bytes", BACKSLASH_BYTE)
                            append("csw_sc_bytes", csw_sc_next)
                            set csw_sc_index to csw_sc_index + 2
                        end
                    else
                        append("csw_sc_bytes", csw_sc_byte)
                        set csw_sc_index to csw_sc_index + 1
                    end
                else
                    if _csw_is_space_byte(csw_sc_byte) then
                        if csw_sc_started then
                            if length(csw_sc_words) >= MAX_WORDS then
                                _csw_fail("command must contain at most " + to_text(MAX_WORDS) + " words")
                            end
                            append("csw_sc_words", bytes.text(csw_sc_bytes))
                            set csw_sc_bytes to []
                            set csw_sc_started to no
                        end
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is QUOTE_BYTE then
                        set csw_sc_state to "single"
                        set csw_sc_started to yes
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is DOUBLE_QUOTE_BYTE then
                        set csw_sc_state to "double"
                        set csw_sc_started to yes
                        set csw_sc_index to csw_sc_index + 1
                    else if csw_sc_byte is BACKSLASH_BYTE then
                        if csw_sc_index + 1 >= csw_sc_total then
                            _csw_fail("dangling backslash at end of command")
                        end
                        set csw_sc_next to csw_sc_source[csw_sc_index + 1]
                        if csw_sc_next is NEWLINE_BYTE then
                            set csw_sc_index to csw_sc_index + 2
                        else
                            append("csw_sc_bytes", csw_sc_next)
                            set csw_sc_started to yes
                            set csw_sc_index to csw_sc_index + 2
                        end
                    else
                        append("csw_sc_bytes", csw_sc_byte)
                        set csw_sc_started to yes
                        set csw_sc_index to csw_sc_index + 1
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
            append("csw_sc_words", bytes.text(csw_sc_bytes))
        end
        give back csw_sc_words
    end
    to quote_arg(argument)
        set csw_qa_argument to _csw_require_text(argument, "argument")
        if not _csw_needs_quoting(csw_qa_argument) then
            give back csw_qa_argument
        end
        set csw_qa_source to bytes.from_text(csw_qa_argument)
        set csw_qa_quotes to _csw_count_quote_bytes(csw_qa_source)
        set csw_qa_output_length to length(csw_qa_source) + 3 * csw_qa_quotes + 2
        if csw_qa_output_length > MAX_INPUT_BYTES then
            _csw_fail("quoted argument must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
        end
        if csw_qa_quotes is 0 then
            give back "'" + csw_qa_argument + "'"
        end
        give back "'" + text.replace(csw_qa_argument, "'", "'\\''") + "'"
    end
    to join_command(words)
        set csw_jc_words to _csw_require_words(words)
        set csw_jc_parts to []
        set csw_jc_total to 0
        for each csw_jc_word in csw_jc_words
            set csw_jc_quoted to quote_arg(csw_jc_word)
            set csw_jc_total to csw_jc_total + length(bytes.from_text(csw_jc_quoted))
            if length(csw_jc_parts) > 0 then
                set csw_jc_total to csw_jc_total + 1
            end
            if csw_jc_total > MAX_INPUT_BYTES then
                _csw_fail("command must be at most " + to_text(MAX_INPUT_BYTES) + " bytes")
            end
            append("csw_jc_parts", csw_jc_quoted)
        end
        give back text.join(csw_jc_parts, " ")
    end
    to unquote_arg(argument)
        set csw_ua_argument to _csw_require_text(argument, "argument")
        set csw_ua_source to bytes.from_text(csw_ua_argument)
        set csw_ua_total to length(csw_ua_source)
        set csw_ua_index to 0
        set csw_ua_bytes to []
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
                        append("csw_ua_bytes", csw_ua_byte)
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
                            append("csw_ua_bytes", csw_ua_next)
                            set csw_ua_index to csw_ua_index + 2
                        else
                            append("csw_ua_bytes", BACKSLASH_BYTE)
                            append("csw_ua_bytes", csw_ua_next)
                            set csw_ua_index to csw_ua_index + 2
                        end
                    else
                        append("csw_ua_bytes", csw_ua_byte)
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
                            append("csw_ua_bytes", csw_ua_next)
                            set csw_ua_index to csw_ua_index + 2
                        end
                    else
                        append("csw_ua_bytes", csw_ua_byte)
                        set csw_ua_index to csw_ua_index + 1
                    end
                end
            end
        end
        if csw_ua_state is not "plain" then
            _csw_fail("unterminated quote in argument")
        end
        give back bytes.text(csw_ua_bytes)
    end
    to version()
        give back VERSION
    end
    to character_sets()
        give back {whitespace: WHITESPACE, safe: SAFE_CHARS}
    end
end
