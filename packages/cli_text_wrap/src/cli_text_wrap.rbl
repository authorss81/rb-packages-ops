// cli_text_wrap - pure Redblue terminal text wrapping helpers.
//
// The package exposes five small functions:
//
//   version()                    return the package version
//   wrap_text(text, width)       wrap a paragraph, returning text with newlines
//   wrap_words(words, width)     greedily pack words into a list of lines
//   indent_text(text, prefix)    prefix every line with indentation
//   truncate_text(text, width)   shorten text with an ellipsis by display width
//
// Width is measured in terminal display columns, not bytes or code points.
// East Asian wide characters count as two columns, combining marks and emoji
// modifiers count as zero, and ANSI SGR/CSI escape sequences count as zero.
// Wrapping is greedy and never loses, reorders, or expands words. Explicit
// newlines are treated as hard line breaks.
module cli_text_wrap
    constant VERSION to "0.3.0"
    constant DEFAULT_WIDTH to 80
    constant MAX_INDENT to 1048576
    constant ELLIPSIS to "…"
    constant WHITESPACE to " \t\n\r\u000b\u000c"
    constant CTW_ESC to "\u001b"
    constant CTW_BEL to "\u0007"
    constant CTW_C1_CSI to "\u009b"
    constant CTW_C1_ST to "\u009c"
    constant CTW_C1_OSC to "\u009d"
    constant CTW_C1_DCS to "\u0090"
    constant CTW_C1_SOS to "\u0098"
    constant CTW_C1_PM to "\u009e"
    constant CTW_C1_APC to "\u009f"
    constant CTW_INTERMEDIATES to " !\"#$%&'()*+,-./"

    to _ctw_fail(reason)
        assert(no, "cli_text_wrap: " + reason)
        give back nothing
    end

    to _ctw_text(value, label)
        if not is_text(value) then
            _ctw_fail(label + " must be text")
        end
        give back value
    end

    to _ctw_whole(value, label, minimum)
        if not is_number(value) then
            _ctw_fail(label + " must be a whole number")
        end
        if value is not value then
            _ctw_fail(label + " must be a whole number")
        end
        if value - value is not 0 then
            _ctw_fail(label + " must be a whole number")
        end
        if value is not math.floor(value) then
            _ctw_fail(label + " must be a whole number")
        end
        if value < minimum then
            _ctw_fail(label + " must be at least " + to_text(minimum))
        end
        give back value
    end

    to _ctw_width(value, label)
        if is_record(value) then
            if "width" is in keys(value) then
                give back _ctw_width(collections.field(value, "width"), label)
            end
            if "columns" is in keys(value) then
                give back _ctw_width(collections.field(value, "columns"), label)
            end
            _ctw_fail(label + " record must contain a width")
        end
        give back _ctw_whole(value, label, 0)
    end

    to _ctw_wrap_width(value)
        if value is nothing then
            give back DEFAULT_WIDTH
        end
        set ctw_ww_width to _ctw_width(value, "width")
        if ctw_ww_width < 1 then
            _ctw_fail("width must be at least 1")
        end
        give back ctw_ww_width
    end

    to _ctw_option(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end

    to version()
        give back VERSION
    end

    to _ctw_repeat(character, count)
        set ctw_rep_text to ""
        set ctw_rep_chunk to character
        set ctw_rep_remaining to count
        while ctw_rep_remaining > 0
            if ctw_rep_remaining % 2 is 1 then
                set ctw_rep_text to ctw_rep_text + ctw_rep_chunk
            end
            set ctw_rep_remaining to math.floor(ctw_rep_remaining / 2)
            if ctw_rep_remaining > 0 then
                set ctw_rep_chunk to ctw_rep_chunk + ctw_rep_chunk
            end
        end
        give back ctw_rep_text
    end

    to _ctw_is_space(character)
        if character is not "" and text.index_of(WHITESPACE, character) is not nothing then
            give back yes
        end
        give back no
    end

    to _ctw_char_code(character)
        set ctw_cc_bytes to bytes_from_text(character)
        if length(ctw_cc_bytes) is 1 then
            give back ctw_cc_bytes[0]
        end
        if length(ctw_cc_bytes) is 2 then
            give back (ctw_cc_bytes[0] - 192) * 64 + (ctw_cc_bytes[1] - 128)
        end
        if length(ctw_cc_bytes) is 3 then
            give back (ctw_cc_bytes[0] - 224) * 4096 + (ctw_cc_bytes[1] - 128) * 64 + (ctw_cc_bytes[2] - 128)
        end
        if length(ctw_cc_bytes) is 4 then
            give back (ctw_cc_bytes[0] - 240) * 262144 + (ctw_cc_bytes[1] - 128) * 4096 + (ctw_cc_bytes[2] - 128) * 64 + (ctw_cc_bytes[3] - 128)
        end
        give back -1
    end

    to _ctw_unicode_width(code)
        if code < 0 then
            give back 1
        end
        if code < 32 or code >= 127 and code < 160 then
            give back 0
        end
        if code is 173 or code is 847 or code is 6158 then
            give back 0
        end
        if code >= 8203 and code <= 8207 then
            give back 0
        end
        if code >= 8234 and code <= 8238 then
            give back 0
        end
        if code >= 8288 and code <= 8297 then
            give back 0
        end
        if code is 65279 then
            give back 0
        end
        if code is 917505 then
            give back 0
        end
        if code >= 917536 and code <= 917631 then
            give back 0
        end
        if code >= 127995 and code <= 127999 then
            give back 0
        end
        if code >= 768 and code <= 879 then
            give back 0
        end
        if code >= 6832 and code <= 6911 then
            give back 0
        end
        if code >= 7616 and code <= 7679 then
            give back 0
        end
        if code >= 8400 and code <= 8447 then
            give back 0
        end
        if code >= 65024 and code <= 65039 then
            give back 0
        end
        if code >= 65056 and code <= 65071 then
            give back 0
        end
        if code >= 917760 and code <= 917999 then
            give back 0
        end
        if code >= 12330 and code <= 12333 then
            give back 0
        end
        if code >= 12441 and code <= 12442 then
            give back 0
        end
        if code >= 4352 and code <= 4447 then
            give back 2
        end
        if code >= 8986 and code <= 8987 then
            give back 2
        end
        if code >= 9001 and code <= 9002 then
            give back 2
        end
        if code >= 9193 and code <= 9196 then
            give back 2
        end
        if code is 9200 then
            give back 2
        end
        if code is 9203 then
            give back 2
        end
        if code >= 9725 and code <= 9726 then
            give back 2
        end
        if code >= 9748 and code <= 9749 then
            give back 2
        end
        if code >= 9776 and code <= 9783 then
            give back 2
        end
        if code >= 9800 and code <= 9811 then
            give back 2
        end
        if code is 9855 then
            give back 2
        end
        if code >= 9866 and code <= 9871 then
            give back 2
        end
        if code is 9875 then
            give back 2
        end
        if code is 9889 then
            give back 2
        end
        if code >= 9898 and code <= 9899 then
            give back 2
        end
        if code >= 9917 and code <= 9918 then
            give back 2
        end
        if code >= 9924 and code <= 9925 then
            give back 2
        end
        if code is 9934 then
            give back 2
        end
        if code is 9940 then
            give back 2
        end
        if code is 9962 then
            give back 2
        end
        if code >= 9970 and code <= 9971 then
            give back 2
        end
        if code is 9973 then
            give back 2
        end
        if code is 9978 then
            give back 2
        end
        if code is 9981 then
            give back 2
        end
        if code is 9989 then
            give back 2
        end
        if code >= 9994 and code <= 9995 then
            give back 2
        end
        if code is 10024 then
            give back 2
        end
        if code is 10060 then
            give back 2
        end
        if code is 10062 then
            give back 2
        end
        if code >= 10067 and code <= 10069 then
            give back 2
        end
        if code is 10071 then
            give back 2
        end
        if code >= 10133 and code <= 10135 then
            give back 2
        end
        if code is 10160 then
            give back 2
        end
        if code is 10175 then
            give back 2
        end
        if code >= 11035 and code <= 11036 then
            give back 2
        end
        if code is 11088 then
            give back 2
        end
        if code is 11093 then
            give back 2
        end
        if code >= 11904 and code <= 11929 then
            give back 2
        end
        if code >= 11931 and code <= 12019 then
            give back 2
        end
        if code >= 12032 and code <= 12245 then
            give back 2
        end
        if code >= 12272 and code <= 12350 then
            give back 2
        end
        if code >= 12353 and code <= 12438 then
            give back 2
        end
        if code >= 12441 and code <= 12543 then
            give back 2
        end
        if code >= 12549 and code <= 12591 then
            give back 2
        end
        if code >= 12593 and code <= 12686 then
            give back 2
        end
        if code >= 12688 and code <= 12773 then
            give back 2
        end
        if code >= 12783 and code <= 12830 then
            give back 2
        end
        if code >= 12832 and code <= 12871 then
            give back 2
        end
        if code >= 12880 and code <= 42124 then
            give back 2
        end
        if code >= 42128 and code <= 42182 then
            give back 2
        end
        if code >= 43360 and code <= 43388 then
            give back 2
        end
        if code >= 44032 and code <= 55203 then
            give back 2
        end
        if code >= 63744 and code <= 64255 then
            give back 2
        end
        if code >= 65040 and code <= 65049 then
            give back 2
        end
        if code >= 65072 and code <= 65106 then
            give back 2
        end
        if code >= 65108 and code <= 65126 then
            give back 2
        end
        if code >= 65128 and code <= 65131 then
            give back 2
        end
        if code >= 65281 and code <= 65376 then
            give back 2
        end
        if code >= 65504 and code <= 65510 then
            give back 2
        end
        if code >= 94176 and code <= 94180 then
            give back 2
        end
        if code >= 94192 and code <= 94193 then
            give back 2
        end
        if code >= 94208 and code <= 100343 then
            give back 2
        end
        if code >= 100352 and code <= 101589 then
            give back 2
        end
        if code >= 101631 and code <= 101640 then
            give back 2
        end
        if code >= 110576 and code <= 110579 then
            give back 2
        end
        if code >= 110581 and code <= 110587 then
            give back 2
        end
        if code >= 110589 and code <= 110590 then
            give back 2
        end
        if code >= 110592 and code <= 110882 then
            give back 2
        end
        if code is 110898 then
            give back 2
        end
        if code >= 110928 and code <= 110930 then
            give back 2
        end
        if code is 110933 then
            give back 2
        end
        if code >= 110948 and code <= 110951 then
            give back 2
        end
        if code >= 110960 and code <= 111355 then
            give back 2
        end
        if code >= 119552 and code <= 119638 then
            give back 2
        end
        if code >= 119648 and code <= 119670 then
            give back 2
        end
        if code is 126980 then
            give back 2
        end
        if code is 127183 then
            give back 2
        end
        if code is 127374 then
            give back 2
        end
        if code >= 127377 and code <= 127386 then
            give back 2
        end
        if code >= 127488 and code <= 127490 then
            give back 2
        end
        if code >= 127504 and code <= 127547 then
            give back 2
        end
        if code >= 127552 and code <= 127560 then
            give back 2
        end
        if code >= 127568 and code <= 127569 then
            give back 2
        end
        if code >= 127584 and code <= 127589 then
            give back 2
        end
        if code >= 127744 and code <= 127776 then
            give back 2
        end
        if code >= 127789 and code <= 127797 then
            give back 2
        end
        if code >= 127799 and code <= 127868 then
            give back 2
        end
        if code >= 127870 and code <= 127891 then
            give back 2
        end
        if code >= 127904 and code <= 127946 then
            give back 2
        end
        if code >= 127951 and code <= 127955 then
            give back 2
        end
        if code >= 127968 and code <= 127984 then
            give back 2
        end
        if code is 127988 then
            give back 2
        end
        if code >= 127992 and code <= 128062 then
            give back 2
        end
        if code is 128064 then
            give back 2
        end
        if code >= 128066 and code <= 128252 then
            give back 2
        end
        if code >= 128255 and code <= 128317 then
            give back 2
        end
        if code >= 128331 and code <= 128334 then
            give back 2
        end
        if code >= 128336 and code <= 128359 then
            give back 2
        end
        if code is 128378 then
            give back 2
        end
        if code >= 128405 and code <= 128406 then
            give back 2
        end
        if code is 128420 then
            give back 2
        end
        if code >= 128507 and code <= 128591 then
            give back 2
        end
        if code >= 128640 and code <= 128709 then
            give back 2
        end
        if code is 128716 then
            give back 2
        end
        if code >= 128720 and code <= 128722 then
            give back 2
        end
        if code >= 128725 and code <= 128727 then
            give back 2
        end
        if code >= 128732 and code <= 128735 then
            give back 2
        end
        if code >= 128747 and code <= 128748 then
            give back 2
        end
        if code >= 128756 and code <= 128764 then
            give back 2
        end
        if code >= 128992 and code <= 129003 then
            give back 2
        end
        if code is 129008 then
            give back 2
        end
        if code >= 129292 and code <= 129338 then
            give back 2
        end
        if code >= 129340 and code <= 129349 then
            give back 2
        end
        if code >= 129351 and code <= 129535 then
            give back 2
        end
        if code >= 129648 and code <= 129660 then
            give back 2
        end
        if code >= 129664 and code <= 129673 then
            give back 2
        end
        if code >= 129679 and code <= 129734 then
            give back 2
        end
        if code >= 129742 and code <= 129756 then
            give back 2
        end
        if code >= 129759 and code <= 129769 then
            give back 2
        end
        if code >= 129776 and code <= 129784 then
            give back 2
        end
        if code >= 131072 and code <= 196605 then
            give back 2
        end
        if code >= 196608 and code <= 262141 then
            give back 2
        end
        if code >= 127344 and code <= 127359 then
            give back 2
        end
        give back 1
    end

    to _ctw_char_width(code)
        give back _ctw_unicode_width(code)
    end

    to _ctw_is_emoji_base(code)
        if code >= 126976 and code <= 129791 then
            give back yes
        end
        if code >= 9728 and code <= 10175 then
            give back yes
        end
        if code >= 8960 and code <= 9215 then
            give back yes
        end
        if code >= 11008 and code <= 11263 then
            give back yes
        end
        if code is 169 or code is 174 or code is 8252 or code is 8265 or code is 8482 or code is 8505 then
            give back yes
        end
        if code >= 8592 and code <= 8687 then
            give back yes
        end
        if code is 8986 or code is 8987 or code is 9193 or code is 9194 or code is 9195 or code is 9196 then
            give back yes
        end
        if code is 9203 or code is 9208 or code is 9209 or code is 9410 then
            give back yes
        end
        if code is 9642 or code is 9643 or code is 9654 or code is 9664 then
            give back yes
        end
        if code >= 9723 and code <= 9726 then
            give back yes
        end
        if code >= 10548 and code <= 10549 then
            give back yes
        end
        if code is 11013 or code is 11014 or code is 11015 or code is 11035 or code is 11036 or code is 11088 or code is 11093 then
            give back yes
        end
        if code is 12336 or code is 12349 or code is 12951 or code is 12953 then
            give back yes
        end
        give back no
    end

    to _ctw_is_keycap_base(code)
        if code is 35 or code is 42 then
            give back yes
        end
        if code >= 48 and code <= 57 then
            give back yes
        end
        give back no
    end

    to _ctw_ansi_csi_end(value, start)
        set ctw_ac_index to start
        while ctw_ac_index < length(value)
            set ctw_ac_code to _ctw_char_code(text.slice(value, ctw_ac_index, 1))
            if ctw_ac_code < 32 or ctw_ac_code > 126 then
                give back ctw_ac_index
            end
            if ctw_ac_code >= 64 and ctw_ac_code <= 126 then
                give back ctw_ac_index + 1
            end
            set ctw_ac_index to ctw_ac_index + 1
        end
        give back length(value)
    end

    to _ctw_ansi_string_end(value, start, allow_bel)
        set ctw_as_index to start
        while ctw_as_index < length(value)
            set ctw_as_char to text.slice(value, ctw_as_index, 1)
            if ctw_as_char is CTW_C1_ST then
                give back ctw_as_index + 1
            end
            if allow_bel and ctw_as_char is CTW_BEL then
                give back ctw_as_index + 1
            end
            if ctw_as_char is CTW_ESC and ctw_as_index + 1 < length(value) then
                if text.slice(value, ctw_as_index + 1, 1) is "\\" then
                    give back ctw_as_index + 2
                end
            end
            set ctw_as_index to ctw_as_index + 1
        end
        give back length(value)
    end

    to _ctw_ansi_end(value, index)
        set ctw_ae_char to text.slice(value, index, 1)
        if ctw_ae_char is CTW_ESC then
            set ctw_ae_next_index to index + 1
            if ctw_ae_next_index >= length(value) then
                give back length(value)
            end
            set ctw_ae_next to text.slice(value, ctw_ae_next_index, 1)
            if ctw_ae_next is "[" then
                give back _ctw_ansi_csi_end(value, ctw_ae_next_index + 1)
            end
            if ctw_ae_next is "]" then
                give back _ctw_ansi_string_end(value, ctw_ae_next_index + 1, yes)
            end
            if ctw_ae_next is "P" or ctw_ae_next is "X" or ctw_ae_next is "^" or ctw_ae_next is "_" then
                give back _ctw_ansi_string_end(value, ctw_ae_next_index + 1, no)
            end
            set ctw_ae_next_code to _ctw_char_code(ctw_ae_next)
            if ctw_ae_next_code < 32 or ctw_ae_next_code > 126 then
                give back index + 1
            end
            if text.index_of(CTW_INTERMEDIATES, ctw_ae_next) is nothing then
                give back index + 2
            end
            set ctw_ae_index to ctw_ae_next_index
            while ctw_ae_index < length(value)
                set ctw_ae_char to text.slice(value, ctw_ae_index, 1)
                if text.index_of(CTW_INTERMEDIATES, ctw_ae_char) is nothing then
                    set ctw_ae_final to _ctw_char_code(ctw_ae_char)
                    if ctw_ae_final >= 48 and ctw_ae_final <= 126 then
                        give back ctw_ae_index + 1
                    end
                    give back ctw_ae_index
                end
                set ctw_ae_index to ctw_ae_index + 1
            end
            give back length(value)
        end
        if ctw_ae_char is CTW_C1_CSI then
            give back _ctw_ansi_csi_end(value, index + 1)
        end
        if ctw_ae_char is CTW_C1_OSC then
            give back _ctw_ansi_string_end(value, index + 1, yes)
        end
        if ctw_ae_char is CTW_C1_DCS or ctw_ae_char is CTW_C1_SOS or ctw_ae_char is CTW_C1_PM or ctw_ae_char is CTW_C1_APC then
            give back _ctw_ansi_string_end(value, index + 1, no)
        end
        give back index
    end

    to _ctw_split_lines(value)
        set ctw_sl_lines to []
        set ctw_sl_line to ""
        set ctw_sl_index to 0
        while ctw_sl_index < length(value)
            set ctw_sl_end to _ctw_ansi_end(value, ctw_sl_index)
            if ctw_sl_end > ctw_sl_index then
                set ctw_sl_line to ctw_sl_line + text.slice(value, ctw_sl_index, ctw_sl_end - ctw_sl_index)
                set ctw_sl_index to ctw_sl_end
            else
                set ctw_sl_char to text.slice(value, ctw_sl_index, 1)
                if ctw_sl_char is "\r" then
                    if ctw_sl_index + 1 < length(value) then
                        if text.slice(value, ctw_sl_index + 1, 1) is "\n" then
                            set ctw_sl_index to ctw_sl_index + 1
                        end
                    end
                    set ctw_sl_lines to push(ctw_sl_lines, ctw_sl_line)
                    set ctw_sl_line to ""
                else if ctw_sl_char is "\n" then
                    set ctw_sl_lines to push(ctw_sl_lines, ctw_sl_line)
                    set ctw_sl_line to ""
                else
                    set ctw_sl_line to ctw_sl_line + ctw_sl_char
                end
                set ctw_sl_index to ctw_sl_index + 1
            end
        end
        set ctw_sl_lines to push(ctw_sl_lines, ctw_sl_line)
        give back ctw_sl_lines
    end

    to _ctw_normalize_newlines(value)
        give back text.join(_ctw_split_lines(value), "\n")
    end

    to _ctw_cluster_end(value, index)
        set ctw_ce_first to _ctw_char_code(text.slice(value, index, 1))
        set ctw_ce_end to index + 1
        if ctw_ce_first >= 127462 and ctw_ce_first <= 127487 then
            if ctw_ce_end < length(value) then
                set ctw_ce_next to _ctw_char_code(text.slice(value, ctw_ce_end, 1))
                if ctw_ce_next >= 127462 and ctw_ce_next <= 127487 then
                    set ctw_ce_end to ctw_ce_end + 1
                end
            end
            give back ctw_ce_end
        end
        set ctw_ce_base to ctw_ce_first
        set ctw_ce_more to yes
        while ctw_ce_more
            set ctw_ce_more to no
            if ctw_ce_end < length(value) then
                set ctw_ce_code to _ctw_char_code(text.slice(value, ctw_ce_end, 1))
                if ctw_ce_code is 65039 or ctw_ce_code is 8419 or ctw_ce_code >= 127995 and ctw_ce_code <= 127999 then
                    set ctw_ce_end to ctw_ce_end + 1
                    set ctw_ce_more to yes
                else if ctw_ce_code is 8205 then
                    set ctw_ce_end to ctw_ce_end + 1
                    if not _ctw_is_emoji_base(ctw_ce_base) then
                        set ctw_ce_more to no
                    else if ctw_ce_end < length(value) then
                        if _ctw_ansi_end(value, ctw_ce_end) > ctw_ce_end then
                            set ctw_ce_more to no
                        else
                            set ctw_ce_next_code to _ctw_char_code(text.slice(value, ctw_ce_end, 1))
                            if not _ctw_is_emoji_base(ctw_ce_next_code) then
                                set ctw_ce_more to no
                            else if ctw_ce_next_code < 32 or ctw_ce_next_code is 127 or ctw_ce_next_code >= 128 and ctw_ce_next_code <= 159 then
                                set ctw_ce_more to no
                            else
                                set ctw_ce_end to ctw_ce_end + 1
                                set ctw_ce_base to ctw_ce_next_code
                                set ctw_ce_more to yes
                            end
                        end
                    end
                end
            end
        end
        give back ctw_ce_end
    end

    to _ctw_cluster_width(value, start, finish)
        set ctw_cw_total to 0
        set ctw_cw_index to start
        set ctw_cw_prev_width to 0
        set ctw_cw_prev_code to 0
        set ctw_cw_join_next to no
        while ctw_cw_index < finish
            set ctw_cw_code to _ctw_char_code(text.slice(value, ctw_cw_index, 1))
            if ctw_cw_code is 8205 then
                set ctw_cw_join_next to yes
                set ctw_cw_index to ctw_cw_index + 1
            else if ctw_cw_code is 65039 or ctw_cw_code is 8419 or ctw_cw_code >= 127995 and ctw_cw_code <= 127999 then
                if ctw_cw_code is 8419 then
                    if ctw_cw_total > 0 and ctw_cw_prev_width < 2 and _ctw_is_keycap_base(ctw_cw_prev_code) then
                        set ctw_cw_total to ctw_cw_total + (2 - ctw_cw_prev_width)
                        set ctw_cw_prev_width to 2
                    end
                else if _ctw_is_emoji_base(ctw_cw_prev_code) then
                    if ctw_cw_total > 0 and ctw_cw_prev_width < 2 then
                        set ctw_cw_total to ctw_cw_total + (2 - ctw_cw_prev_width)
                        set ctw_cw_prev_width to 2
                    end
                end
                set ctw_cw_join_next to no
                set ctw_cw_index to ctw_cw_index + 1
            else
                set ctw_cw_width to _ctw_char_width(ctw_cw_code)
                if ctw_cw_width is 0 then
                    set ctw_cw_index to ctw_cw_index + 1
                else if ctw_cw_join_next and _ctw_is_emoji_base(ctw_cw_prev_code) and _ctw_is_emoji_base(ctw_cw_code) then
                    if ctw_cw_width > ctw_cw_prev_width then
                        set ctw_cw_total to ctw_cw_total + (ctw_cw_width - ctw_cw_prev_width)
                        set ctw_cw_prev_width to ctw_cw_width
                    end
                    set ctw_cw_prev_code to ctw_cw_code
                    set ctw_cw_join_next to no
                    set ctw_cw_index to ctw_cw_index + 1
                else
                    set ctw_cw_total to ctw_cw_total + ctw_cw_width
                    set ctw_cw_prev_width to ctw_cw_width
                    set ctw_cw_prev_code to ctw_cw_code
                    set ctw_cw_join_next to no
                    set ctw_cw_index to ctw_cw_index + 1
                end
            end
        end
        give back ctw_cw_total
    end

    to _ctw_display_width(value)
        set ctw_dw_total to 0
        set ctw_dw_index to 0
        while ctw_dw_index < length(value)
            set ctw_dw_end to _ctw_ansi_end(value, ctw_dw_index)
            if ctw_dw_end > ctw_dw_index then
                set ctw_dw_index to ctw_dw_end
            else
                set ctw_dw_cluster_end to _ctw_cluster_end(value, ctw_dw_index)
                set ctw_dw_total to ctw_dw_total + _ctw_cluster_width(value, ctw_dw_index, ctw_dw_cluster_end)
                set ctw_dw_index to ctw_dw_cluster_end
            end
        end
        give back ctw_dw_total
    end

    to _ctw_line_words(line)
        set ctw_lw_words to []
        set ctw_lw_current to ""
        set ctw_lw_index to 0
        while ctw_lw_index < length(line)
            set ctw_lw_end to _ctw_ansi_end(line, ctw_lw_index)
            if ctw_lw_end > ctw_lw_index then
                set ctw_lw_current to ctw_lw_current + text.slice(line, ctw_lw_index, ctw_lw_end - ctw_lw_index)
                set ctw_lw_index to ctw_lw_end
            else
                set ctw_lw_char to text.slice(line, ctw_lw_index, 1)
                if _ctw_is_space(ctw_lw_char) then
                    if ctw_lw_current is not "" then
                        set ctw_lw_words to push(ctw_lw_words, ctw_lw_current)
                        set ctw_lw_current to ""
                    end
                else
                    set ctw_lw_current to ctw_lw_current + ctw_lw_char
                end
                set ctw_lw_index to ctw_lw_index + 1
            end
        end
        if ctw_lw_current is not "" then
            set ctw_lw_words to push(ctw_lw_words, ctw_lw_current)
        end
        give back ctw_lw_words
    end

    to _ctw_split_long_word(word, width)
        set ctw_sl_chunks to []
        set ctw_sl_current to ""
        set ctw_sl_used to 0
        set ctw_sl_index to 0
        while ctw_sl_index < length(word)
            set ctw_sl_end to _ctw_ansi_end(word, ctw_sl_index)
            if ctw_sl_end > ctw_sl_index then
                set ctw_sl_current to ctw_sl_current + text.slice(word, ctw_sl_index, ctw_sl_end - ctw_sl_index)
                set ctw_sl_index to ctw_sl_end
            else
                set ctw_sl_cluster_end to _ctw_cluster_end(word, ctw_sl_index)
                set ctw_sl_cluster_width to _ctw_cluster_width(word, ctw_sl_index, ctw_sl_cluster_end)
                if ctw_sl_current is not "" and ctw_sl_cluster_width > 0 and ctw_sl_used + ctw_sl_cluster_width > width then
                    set ctw_sl_chunks to push(ctw_sl_chunks, ctw_sl_current)
                    set ctw_sl_current to ""
                    set ctw_sl_used to 0
                end
                set ctw_sl_current to ctw_sl_current + text.slice(word, ctw_sl_index, ctw_sl_cluster_end - ctw_sl_index)
                set ctw_sl_used to ctw_sl_used + ctw_sl_cluster_width
                set ctw_sl_index to ctw_sl_cluster_end
            end
        end
        if ctw_sl_current is not "" then
            set ctw_sl_chunks to push(ctw_sl_chunks, ctw_sl_current)
        end
        if length(ctw_sl_chunks) is 0 then
            set ctw_sl_chunks to push(ctw_sl_chunks, "")
        end
        give back ctw_sl_chunks
    end

    to _ctw_pack_words(words, width)
        set ctw_pw_lines to []
        set ctw_pw_current to ""
        set ctw_pw_current_width to 0
        for each ctw_pw_word in words
            set ctw_pw_word_width to _ctw_display_width(ctw_pw_word)
            if ctw_pw_word_width > width then
                if ctw_pw_current is not "" then
                    set ctw_pw_lines to push(ctw_pw_lines, ctw_pw_current)
                    set ctw_pw_current to ""
                    set ctw_pw_current_width to 0
                end
                set ctw_pw_chunks to _ctw_split_long_word(ctw_pw_word, width)
                set ctw_pw_chunk_index to 0
                while ctw_pw_chunk_index < length(ctw_pw_chunks)
                    if ctw_pw_chunk_index < length(ctw_pw_chunks) - 1 then
                        set ctw_pw_lines to push(ctw_pw_lines, ctw_pw_chunks[ctw_pw_chunk_index])
                    else
                        set ctw_pw_current to ctw_pw_chunks[ctw_pw_chunk_index]
                        set ctw_pw_current_width to _ctw_display_width(ctw_pw_current)
                    end
                    set ctw_pw_chunk_index to ctw_pw_chunk_index + 1
                end
            else
                if ctw_pw_current is "" then
                    set ctw_pw_current to ctw_pw_word
                    set ctw_pw_current_width to ctw_pw_word_width
                else
                    if ctw_pw_current_width + 1 + ctw_pw_word_width <= width then
                        set ctw_pw_current to ctw_pw_current + " " + ctw_pw_word
                        set ctw_pw_current_width to ctw_pw_current_width + 1 + ctw_pw_word_width
                    else
                        set ctw_pw_lines to push(ctw_pw_lines, ctw_pw_current)
                        set ctw_pw_current to ctw_pw_word
                        set ctw_pw_current_width to ctw_pw_word_width
                    end
                end
            end
        end
        if ctw_pw_current is not "" then
            set ctw_pw_lines to push(ctw_pw_lines, ctw_pw_current)
        end
        give back ctw_pw_lines
    end

    to wrap_text(text, width)
        set ctw_wt_text to _ctw_text(text, "text")
        set ctw_wt_width to _ctw_wrap_width(width)
        set ctw_wt_out to []
        for each ctw_wt_line in _ctw_split_lines(ctw_wt_text)
            set ctw_wt_words to _ctw_line_words(ctw_wt_line)
            if length(ctw_wt_words) is 0 then
                set ctw_wt_out to push(ctw_wt_out, "")
            else
                for each ctw_wt_wrapped in _ctw_pack_words(ctw_wt_words, ctw_wt_width)
                    set ctw_wt_out to push(ctw_wt_out, ctw_wt_wrapped)
                end
            end
        end
        give back text.join(ctw_wt_out, "\n")
    end

    to wrap_words(words, width)
        set ctw_ww_width to _ctw_wrap_width(width)
        set ctw_ww_out to []
        if is_text(words) then
            set ctw_ww_saw_word to no
            for each ctw_ww_line in _ctw_split_lines(words)
                set ctw_ww_line_words to _ctw_line_words(ctw_ww_line)
                if length(ctw_ww_line_words) is 0 then
                    set ctw_ww_out to push(ctw_ww_out, "")
                else
                    set ctw_ww_saw_word to yes
                    for each ctw_ww_wrapped in _ctw_pack_words(ctw_ww_line_words, ctw_ww_width)
                        set ctw_ww_out to push(ctw_ww_out, ctw_ww_wrapped)
                    end
                end
            end
            if not ctw_ww_saw_word then
                give back []
            end
        else if is_list(words) then
            if length(words) is 0 then
                give back []
            end
            set ctw_ww_segments to []
            set ctw_ww_current to []
            set ctw_ww_saw_word to no
            for each ctw_ww_item in words
                set ctw_ww_item_text to _ctw_text(ctw_ww_item, "word")
                set ctw_ww_lines to _ctw_split_lines(ctw_ww_item_text)
                set ctw_ww_line_index to 0
                while ctw_ww_line_index < length(ctw_ww_lines)
                    if ctw_ww_line_index > 0 then
                        set ctw_ww_segments to push(ctw_ww_segments, ctw_ww_current)
                        set ctw_ww_current to []
                    end
                    for each ctw_ww_part in _ctw_line_words(ctw_ww_lines[ctw_ww_line_index])
                        set ctw_ww_current to push(ctw_ww_current, ctw_ww_part)
                        set ctw_ww_saw_word to yes
                    end
                    set ctw_ww_line_index to ctw_ww_line_index + 1
                end
            end
            set ctw_ww_segments to push(ctw_ww_segments, ctw_ww_current)
            if not ctw_ww_saw_word then
                give back []
            end
            for each ctw_ww_segment in ctw_ww_segments
                if length(ctw_ww_segment) is 0 then
                    set ctw_ww_out to push(ctw_ww_out, "")
                else
                    for each ctw_ww_wrapped in _ctw_pack_words(ctw_ww_segment, ctw_ww_width)
                        set ctw_ww_out to push(ctw_ww_out, ctw_ww_wrapped)
                    end
                end
            end
        else
            _ctw_fail("words must be text or a list of text")
        end
        give back ctw_ww_out
    end

    to _ctw_indent_prefix(value)
        if is_number(value) then
            set ctw_ip_count to _ctw_whole(value, "indent", 0)
            if ctw_ip_count > MAX_INDENT then
                _ctw_fail("indent must be at most " + to_text(MAX_INDENT))
            end
            give back _ctw_repeat(" ", ctw_ip_count)
        end
        if is_text(value) then
            give back value
        end
        if is_record(value) then
            if "prefix" is in keys(value) then
                give back _ctw_indent_prefix(collections.field(value, "prefix"))
            end
            if "indent" is in keys(value) then
                give back _ctw_indent_prefix(collections.field(value, "indent"))
            end
            _ctw_fail("indent record must contain a prefix or indent")
        end
        _ctw_fail("prefix must be text, a number of spaces, or a record")
        give back ""
    end

    to indent_text(text, prefix)
        set ctw_it_text to _ctw_text(text, "text")
        set ctw_it_prefix to _ctw_indent_prefix(prefix)
        if ctw_it_text is "" then
            give back ""
        end
        set ctw_it_lines to _ctw_split_lines(ctw_it_text)
        set ctw_it_trailing to no
        if ends_with(ctw_it_text, "\n") or ends_with(ctw_it_text, "\r") then
            set ctw_it_trailing to yes
        end
        set ctw_it_out to []
        set ctw_it_index to 0
        set ctw_it_last to length(ctw_it_lines) - 1
        while ctw_it_index < length(ctw_it_lines)
            if ctw_it_index is ctw_it_last and ctw_it_lines[ctw_it_index] is "" and ctw_it_trailing then
                set ctw_it_out to push(ctw_it_out, "")
            else
                set ctw_it_out to push(ctw_it_out, ctw_it_prefix + ctw_it_lines[ctw_it_index])
            end
            set ctw_it_index to ctw_it_index + 1
        end
        give back text.join(ctw_it_out, "\n")
    end

    to _ctw_ellipsis(value)
        set ctw_el_value to _ctw_option(value, "ellipsis", _ctw_option(value, "suffix", ELLIPSIS))
        give back _ctw_text(ctw_el_value, "ellipsis")
    end

    to _ctw_take_width(value, limit)
        set ctw_tw_out to ""
        set ctw_tw_used to 0
        set ctw_tw_index to 0
        while ctw_tw_index < length(value)
            set ctw_tw_end to _ctw_ansi_end(value, ctw_tw_index)
            if ctw_tw_end > ctw_tw_index then
                set ctw_tw_out to ctw_tw_out + text.slice(value, ctw_tw_index, ctw_tw_end - ctw_tw_index)
                set ctw_tw_index to ctw_tw_end
            else
                set ctw_tw_cluster_end to _ctw_cluster_end(value, ctw_tw_index)
                set ctw_tw_cluster_width to _ctw_cluster_width(value, ctw_tw_index, ctw_tw_cluster_end)
                if ctw_tw_used + ctw_tw_cluster_width > limit then
                    give back ctw_tw_out
                end
                set ctw_tw_out to ctw_tw_out + text.slice(value, ctw_tw_index, ctw_tw_cluster_end - ctw_tw_index)
                set ctw_tw_used to ctw_tw_used + ctw_tw_cluster_width
                set ctw_tw_index to ctw_tw_cluster_end
            end
        end
        give back ctw_tw_out
    end

    to _ctw_sgr_param_value(part)
        if part is "" then
            give back 0
        end
        set ctw_sp_value to 0
        set ctw_sp_index to 0
        while ctw_sp_index < length(part)
            set ctw_sp_code to _ctw_char_code(text.slice(part, ctw_sp_index, 1))
            if ctw_sp_code < 48 or ctw_sp_code > 57 then
                give back nothing
            end
            set ctw_sp_value to ctw_sp_value * 10 + ctw_sp_code - 48
            set ctw_sp_index to ctw_sp_index + 1
        end
        give back ctw_sp_value
    end

    to _ctw_sgr_open(params)
        if params is "" then
            give back no
        end
        set ctw_so_parts to text.split(params, ";")
        set ctw_so_open to no
        set ctw_so_index to 0
        while ctw_so_index < length(ctw_so_parts)
            set ctw_so_part to ctw_so_parts[ctw_so_index]
            set ctw_so_colon to text.index_of(ctw_so_part, ":")
            if ctw_so_colon is nothing then
                set ctw_so_value to _ctw_sgr_param_value(ctw_so_part)
                if ctw_so_value is 38 or ctw_so_value is 48 or ctw_so_value is 58 then
                    set ctw_so_open to yes
                    set ctw_so_index to ctw_so_index + 1
                    if ctw_so_index < length(ctw_so_parts) then
                        set ctw_so_mode to _ctw_sgr_param_value(ctw_so_parts[ctw_so_index])
                        if ctw_so_mode is 5 then
                            set ctw_so_index to ctw_so_index + 2
                        else if ctw_so_mode is 2 then
                            set ctw_so_index to ctw_so_index + 4
                        else
                            set ctw_so_index to ctw_so_index + 1
                        end
                    end
                else if ctw_so_value is 0 then
                    set ctw_so_open to no
                    set ctw_so_index to ctw_so_index + 1
                else
                    set ctw_so_open to yes
                    set ctw_so_index to ctw_so_index + 1
                end
            else
                if ctw_so_colon > 0 then
                    set ctw_so_value to _ctw_sgr_param_value(text.slice(ctw_so_part, 0, ctw_so_colon))
                else
                    set ctw_so_value to 0
                end
                if ctw_so_value is 0 then
                    set ctw_so_open to no
                else
                    set ctw_so_open to yes
                end
                set ctw_so_index to ctw_so_index + 1
            end
        end
        give back ctw_so_open
    end

    to _ctw_osc_link_state(value, start, finish)
        set ctw_ol_end to finish
        if ctw_ol_end > start then
            if text.slice(value, ctw_ol_end - 1, 1) is CTW_BEL then
                set ctw_ol_end to ctw_ol_end - 1
            else if text.slice(value, ctw_ol_end - 1, 1) is CTW_C1_ST then
                set ctw_ol_end to ctw_ol_end - 1
            else if ctw_ol_end - start >= 2 then
                if text.slice(value, ctw_ol_end - 2, 2) is "\u001b\\" then
                    set ctw_ol_end to ctw_ol_end - 2
                end
            end
        end
        if ctw_ol_end - start < 3 then
            give back no
        end
        set ctw_ol_payload to text.slice(value, start, ctw_ol_end - start)
        if not starts_with(ctw_ol_payload, "8;") then
            give back no
        end
        set ctw_ol_rest to text.slice(ctw_ol_payload, 2, length(ctw_ol_payload) - 2)
        set ctw_ol_sep to text.index_of(ctw_ol_rest, ";")
        if ctw_ol_sep is nothing then
            give back no
        end
        set ctw_ol_uri to text.slice(ctw_ol_rest, ctw_ol_sep + 1, length(ctw_ol_rest) - ctw_ol_sep - 1)
        if ctw_ol_uri is "" then
            give back no
        end
        give back yes
    end

    to _ctw_ansi_state(value)
        set ctw_an_sgr to no
        set ctw_an_link to no
        set ctw_an_index to 0
        while ctw_an_index < length(value)
            set ctw_an_char to text.slice(value, ctw_an_index, 1)
            set ctw_an_end to _ctw_ansi_end(value, ctw_an_index)
            if ctw_an_end <= ctw_an_index then
                set ctw_an_index to ctw_an_index + 1
            else
                if ctw_an_char is CTW_ESC and ctw_an_index + 1 < length(value) then
                    set ctw_an_next to text.slice(value, ctw_an_index + 1, 1)
                    if ctw_an_next is "[" then
                        if ctw_an_end > ctw_an_index + 2 then
                            if text.slice(value, ctw_an_end - 1, 1) is "m" then
                                set ctw_an_params to text.slice(value, ctw_an_index + 2, ctw_an_end - ctw_an_index - 3)
                                set ctw_an_sgr to _ctw_sgr_open(ctw_an_params)
                            end
                        end
                    else if ctw_an_next is "]" then
                        set ctw_an_link to _ctw_osc_link_state(value, ctw_an_index + 2, ctw_an_end)
                    end
                else if ctw_an_char is CTW_C1_CSI then
                    if ctw_an_end > ctw_an_index + 1 then
                        if text.slice(value, ctw_an_end - 1, 1) is "m" then
                            set ctw_an_params to text.slice(value, ctw_an_index + 1, ctw_an_end - ctw_an_index - 2)
                            set ctw_an_sgr to _ctw_sgr_open(ctw_an_params)
                        end
                    end
                else if ctw_an_char is CTW_C1_OSC then
                    set ctw_an_link to _ctw_osc_link_state(value, ctw_an_index + 1, ctw_an_end)
                end
                set ctw_an_index to ctw_an_end
            end
        end
        give back [ctw_an_sgr, ctw_an_link]
    end

    to _ctw_close_ansi(value)
        set ctw_ca_state to _ctw_ansi_state(value)
        set ctw_ca_out to value
        if ctw_ca_state[1] then
            set ctw_ca_out to ctw_ca_out + "\u001b]8;;\u001b\\"
        end
        if ctw_ca_state[0] then
            set ctw_ca_out to ctw_ca_out + "\u001b[0m"
        end
        give back ctw_ca_out
    end

    to truncate_text(text, width)
        set ctw_tt_text to _ctw_text(text, "text")
        set ctw_tt_width to _ctw_width(width, "width")
        set ctw_tt_ellipsis to _ctw_ellipsis(width)
        if ctw_tt_width is 0 then
            give back ""
        end
        if _ctw_display_width(ctw_tt_text) <= ctw_tt_width then
            give back ctw_tt_text
        end
        set ctw_tt_ellipsis_width to _ctw_display_width(ctw_tt_ellipsis)
        if ctw_tt_ellipsis_width >= ctw_tt_width then
            give back _ctw_close_ansi(_ctw_take_width(ctw_tt_ellipsis, ctw_tt_width))
        end
        set ctw_tt_prefix to _ctw_take_width(ctw_tt_text, ctw_tt_width - ctw_tt_ellipsis_width)
        give back _ctw_close_ansi(ctw_tt_prefix + ctw_tt_ellipsis)
    end
end
