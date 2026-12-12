// cli_box_table - pure Redblue Unicode box frames and aligned column tables.
//
// render_box draws a frame around text or a list of lines. render_table lays
// out header and data rows in aligned columns, with padding, per-column
// alignment, optional row separators and selectable border styles. pad_cell,
// align_right and divider expose the primitives used by both renderers.
//
// The implementation is original pure Redblue and uses only the standard text,
// list, record and math modules. No host FFI, native shims or external
// dependencies are used.
module cli_box_table
    constant CBT_SINGLE to {h: "─", v: "│", tl: "┌", tr: "┐", bl: "└", br: "┘", ml: "├", mr: "┤", tm: "┬", bm: "┴", mm: "┼"}
    constant CBT_DOUBLE to {h: "═", v: "║", tl: "╔", tr: "╗", bl: "╚", br: "╝", ml: "╠", mr: "╣", tm: "╦", bm: "╩", mm: "╬"}
    constant CBT_ROUND to {h: "─", v: "│", tl: "╭", tr: "╮", bl: "╰", br: "╯", ml: "├", mr: "┤", tm: "┬", bm: "┴", mm: "┼"}
    constant CBT_HEAVY to {h: "━", v: "┃", tl: "┏", tr: "┓", bl: "┗", br: "┛", ml: "┣", mr: "┫", tm: "┳", bm: "┻", mm: "╋"}
    constant CBT_ASCII to {h: "-", v: "|", tl: "+", tr: "+", bl: "+", br: "+", ml: "+", mr: "+", tm: "+", bm: "+", mm: "+"}
    constant CBT_NONE to {h: " ", v: " ", tl: " ", tr: " ", bl: " ", br: " ", ml: " ", mr: " ", tm: " ", bm: " ", mm: " "}
    constant CBT_ESC to "\u001b"
    constant CBT_BEL to "\u0007"
    constant CBT_C1_CSI to "\u009b"
    constant CBT_C1_ST to "\u009c"
    constant CBT_C1_OSC to "\u009d"
    constant CBT_C1_DCS to "\u0090"
    constant CBT_C1_SOS to "\u0098"
    constant CBT_C1_PM to "\u009e"
    constant CBT_C1_APC to "\u009f"
    constant CBT_CSI_FINAL to "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
    constant CBT_INTERMEDIATES to " !\"#$%&'()*+,-./"
    to _fail(reason)
        assert(no, "cli_box_table: " + reason)
        give back nothing
    end
    to _has(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end
    to _field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end
    to _switch(value, fallback)
        if value is nothing then
            give back fallback
        end
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_text(value) then
            set cbt_sw_word to text.lowercase(text.trim(value))
            if cbt_sw_word is "yes" or cbt_sw_word is "true" or cbt_sw_word is "1" or cbt_sw_word is "on" then
                give back yes
            end
            if cbt_sw_word is "no" or cbt_sw_word is "false" or cbt_sw_word is "0" or cbt_sw_word is "off" then
                give back no
            end
        end
        _fail("expected a yes/no option")
        give back fallback
    end
    to _index(value, label)
        if not is_number(value) then
            _fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            _fail(label + " must be a whole number")
        end
        if value < 0 then
            _fail(label + " must not be negative")
        end
        give back value
    end
    to _cell_text(value, label)
        if is_text(value) then
            give back value
        end
        if value is nothing then
            give back ""
        end
        if value is yes then
            give back "true"
        end
        if value is no then
            give back "false"
        end
        if is_number(value) then
            give back to_text(value)
        end
        _fail(label + " must be text, a number, yes/no, or nothing")
        give back ""
    end
    to _repeat(character, count)
        set cbt_rep_text to ""
        set cbt_rep_piece to character
        set cbt_rep_remaining to count
        while cbt_rep_remaining > 0
            set cbt_rep_half to math.floor(cbt_rep_remaining / 2)
            if cbt_rep_half * 2 < cbt_rep_remaining then
                set cbt_rep_text to cbt_rep_text + cbt_rep_piece
            end
            set cbt_rep_remaining to cbt_rep_half
            if cbt_rep_remaining > 0 then
                set cbt_rep_piece to cbt_rep_piece + cbt_rep_piece
            end
        end
        give back cbt_rep_text
    end
    to _char_code(character)
        set cbt_cc_bytes to bytes_from_text(character)
        if length(cbt_cc_bytes) is 1 then
            give back cbt_cc_bytes[0]
        end
        if length(cbt_cc_bytes) is 2 then
            give back (cbt_cc_bytes[0] - 192) * 64 + (cbt_cc_bytes[1] - 128)
        end
        if length(cbt_cc_bytes) is 3 then
            give back (cbt_cc_bytes[0] - 224) * 4096 + (cbt_cc_bytes[1] - 128) * 64 + (cbt_cc_bytes[2] - 128)
        end
        if length(cbt_cc_bytes) is 4 then
            give back (cbt_cc_bytes[0] - 240) * 262144 + (cbt_cc_bytes[1] - 128) * 4096 + (cbt_cc_bytes[2] - 128) * 64 + (cbt_cc_bytes[3] - 128)
        end
        give back -1
    end
    to _char_width(code)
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
        if code is 1564 then
            give back 0
        end
        if code >= 65529 and code <= 65531 then
            give back 0
        end
        if code >= 113824 and code <= 113827 then
            give back 0
        end
        if code >= 119155 and code <= 119162 then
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
        if code is 94180 then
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
        // Ambiguous-width squared emoji letters render wide in terminals.
        if code >= 127344 and code <= 127359 then
            give back 2
        end
        give back 1
    end
    to _is_emoji_base(code)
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
    to _ansi_skip_csi(value, start)
        set cbt_ac_index to start
        while cbt_ac_index < length(value)
            set cbt_ac_char to text.slice(value, cbt_ac_index, 1)
            if contains(CBT_CSI_FINAL, cbt_ac_char) then
                give back cbt_ac_index + 1
            end
            set cbt_ac_index to cbt_ac_index + 1
        end
        give back length(value)
    end
    to _ansi_skip_string(value, start)
        set cbt_as_index to start
        while cbt_as_index < length(value)
            set cbt_as_char to text.slice(value, cbt_as_index, 1)
            if cbt_as_char is CBT_BEL or cbt_as_char is CBT_C1_ST then
                give back cbt_as_index + 1
            end
            if cbt_as_char is CBT_ESC and cbt_as_index + 1 < length(value) then
                if text.slice(value, cbt_as_index + 1, 1) is "\\" then
                    give back cbt_as_index + 2
                end
            end
            set cbt_as_index to cbt_as_index + 1
        end
        give back length(value)
    end
    to _ansi_skip_escape(value, start)
        set cbt_ae_index to start + 1
        if cbt_ae_index >= length(value) then
            give back length(value)
        end
        set cbt_ae_next to text.slice(value, cbt_ae_index, 1)
        if cbt_ae_next is "[" then
            give back _ansi_skip_csi(value, cbt_ae_index + 1)
        end
        if cbt_ae_next is "]" or cbt_ae_next is "P" or cbt_ae_next is "X" or cbt_ae_next is "^" or cbt_ae_next is "_" then
            give back _ansi_skip_string(value, cbt_ae_index + 1)
        end
        while cbt_ae_index < length(value)
            set cbt_ae_char to text.slice(value, cbt_ae_index, 1)
            if not contains(CBT_INTERMEDIATES, cbt_ae_char) then
                give back cbt_ae_index + 1
            end
            set cbt_ae_index to cbt_ae_index + 1
        end
        give back length(value)
    end
    to _strip_ansi(value)
        set cbt_sa_text to ""
        set cbt_sa_index to 0
        while cbt_sa_index < length(value)
            set cbt_sa_char to text.slice(value, cbt_sa_index, 1)
            if cbt_sa_char is CBT_ESC then
                set cbt_sa_index to _ansi_skip_escape(value, cbt_sa_index)
            else if cbt_sa_char is CBT_C1_CSI then
                set cbt_sa_index to _ansi_skip_csi(value, cbt_sa_index + 1)
            else if cbt_sa_char is CBT_C1_DCS or cbt_sa_char is CBT_C1_SOS or cbt_sa_char is CBT_C1_OSC or cbt_sa_char is CBT_C1_PM or cbt_sa_char is CBT_C1_APC then
                set cbt_sa_index to _ansi_skip_string(value, cbt_sa_index + 1)
            else
                set cbt_sa_text to cbt_sa_text + cbt_sa_char
                set cbt_sa_index to cbt_sa_index + 1
            end
        end
        give back cbt_sa_text
    end
    to _ansi_valid_csi(value, start)
        set cbt_vc_index to start
        while cbt_vc_index < length(value)
            set cbt_vc_char to text.slice(value, cbt_vc_index, 1)
            set cbt_vc_code to _char_code(cbt_vc_char)
            if cbt_vc_code < 32 or cbt_vc_code >= 127 and cbt_vc_code < 160 then
                give back -1
            end
            if cbt_vc_code >= 64 and cbt_vc_code <= 126 then
                if cbt_vc_char is "m" then
                    give back cbt_vc_index + 1
                end
                give back -1
            end
            if cbt_vc_code >= 32 and cbt_vc_code <= 63 then
                set cbt_vc_index to cbt_vc_index + 1
            else
                give back -1
            end
        end
        give back -1
    end
    to _is_bidi_control(code)
        if code >= 8234 and code <= 8238 then
            give back yes
        end
        if code >= 8294 and code <= 8297 then
            give back yes
        end
        give back no
    end
    to _ansi_valid_osc8(value, start)
        if start + 2 > length(value) then
            give back -1
        end
        if text.slice(value, start, 2) is not "8;" then
            give back -1
        end
        set cbt_vo_index to start + 2
        while cbt_vo_index < length(value)
            set cbt_vo_char to text.slice(value, cbt_vo_index, 1)
            if cbt_vo_char is CBT_BEL or cbt_vo_char is CBT_C1_ST then
                give back cbt_vo_index + 1
            end
            if cbt_vo_char is CBT_ESC then
                if cbt_vo_index + 1 < length(value) then
                    if text.slice(value, cbt_vo_index + 1, 1) is "\\" then
                        give back cbt_vo_index + 2
                    end
                end
                give back -1
            end
            set cbt_vo_code to _char_code(cbt_vo_char)
            if cbt_vo_code < 32 or cbt_vo_code >= 127 and cbt_vo_code < 160 or cbt_vo_code is 8232 or cbt_vo_code is 8233 or _is_bidi_control(cbt_vo_code) then
                give back -1
            end
            set cbt_vo_index to cbt_vo_index + 1
        end
        give back -1
    end
    to _ansi_valid_escape(value, start)
        if start + 1 >= length(value) then
            give back -1
        end
        set cbt_ve_next to text.slice(value, start + 1, 1)
        if cbt_ve_next is "[" then
            give back _ansi_valid_csi(value, start + 2)
        end
        if cbt_ve_next is "]" then
            give back _ansi_valid_osc8(value, start + 2)
        end
        give back -1
    end
    to _has_control(value)
        set cbt_hc_index to 0
        while cbt_hc_index < length(value)
            set cbt_hc_char to text.slice(value, cbt_hc_index, 1)
            if cbt_hc_char is CBT_ESC then
                set cbt_hc_end to _ansi_valid_escape(value, cbt_hc_index)
                if cbt_hc_end < 0 then
                    give back yes
                end
                set cbt_hc_index to cbt_hc_end
            else if cbt_hc_char is CBT_C1_CSI then
                set cbt_hc_end to _ansi_valid_csi(value, cbt_hc_index + 1)
                if cbt_hc_end < 0 then
                    give back yes
                end
                set cbt_hc_index to cbt_hc_end
            else if cbt_hc_char is CBT_C1_OSC then
                set cbt_hc_end to _ansi_valid_osc8(value, cbt_hc_index + 1)
                if cbt_hc_end < 0 then
                    give back yes
                end
                set cbt_hc_index to cbt_hc_end
            else
                set cbt_hc_code to _char_code(cbt_hc_char)
                if cbt_hc_code < 32 or cbt_hc_code >= 127 and cbt_hc_code < 160 or cbt_hc_code is 8232 or cbt_hc_code is 8233 or _is_bidi_control(cbt_hc_code) then
                    give back yes
                end
                set cbt_hc_index to cbt_hc_index + 1
            end
        end
        give back no
    end
    to _reject_controls(value, label)
        if _has_control(value) then
            _fail(label + " must not contain line breaks or control characters")
        end
        give back value
    end
    to _display_width(value)
        set cbt_dw_text to _strip_ansi(value)
        set cbt_dw_total to 0
        set cbt_dw_index to 0
        set cbt_dw_prev_width to 0
        set cbt_dw_prev_code to 0
        set cbt_dw_join_next to no
        while cbt_dw_index < length(cbt_dw_text)
            set cbt_dw_char to text.slice(cbt_dw_text, cbt_dw_index, 1)
            set cbt_dw_code to _char_code(cbt_dw_char)
            if cbt_dw_code is 8205 then
                set cbt_dw_join_next to yes
                set cbt_dw_index to cbt_dw_index + 1
            else if cbt_dw_code is 65039 or cbt_dw_code is 8419 or cbt_dw_code >= 127995 and cbt_dw_code <= 127999 then
                if cbt_dw_code is 8419 then
                    if cbt_dw_total > 0 and cbt_dw_prev_width < 2 then
                        set cbt_dw_total to cbt_dw_total + (2 - cbt_dw_prev_width)
                        set cbt_dw_prev_width to 2
                    end
                else if _is_emoji_base(cbt_dw_prev_code) then
                    if cbt_dw_total > 0 and cbt_dw_prev_width < 2 then
                        set cbt_dw_total to cbt_dw_total + (2 - cbt_dw_prev_width)
                        set cbt_dw_prev_width to 2
                    end
                end
                set cbt_dw_join_next to no
                set cbt_dw_index to cbt_dw_index + 1
            else
                set cbt_dw_width to _char_width(cbt_dw_code)
                if cbt_dw_width is 0 then
                    set cbt_dw_index to cbt_dw_index + 1
                else if cbt_dw_join_next and _is_emoji_base(cbt_dw_prev_code) and _is_emoji_base(cbt_dw_code) then
                    if cbt_dw_width > cbt_dw_prev_width then
                        set cbt_dw_total to cbt_dw_total + (cbt_dw_width - cbt_dw_prev_width)
                        set cbt_dw_prev_width to cbt_dw_width
                    end
                    set cbt_dw_prev_code to cbt_dw_code
                    set cbt_dw_join_next to no
                    set cbt_dw_index to cbt_dw_index + 1
                else
                    set cbt_dw_total to cbt_dw_total + cbt_dw_width
                    set cbt_dw_prev_width to cbt_dw_width
                    set cbt_dw_prev_code to cbt_dw_code
                    set cbt_dw_join_next to no
                    set cbt_dw_index to cbt_dw_index + 1
                end
            end
        end
        give back cbt_dw_total
    end
    to _longest(lines)
        set cbt_long_max to 0
        for each cbt_long_line in lines
            set cbt_long_width to _display_width(cbt_long_line)
            if cbt_long_width > cbt_long_max then
                set cbt_long_max to cbt_long_width
            end
        end
        give back cbt_long_max
    end
    to _list_replace(items, index, value)
        set cbt_lr_out to []
        set cbt_lr_pos to 0
        while cbt_lr_pos < length(items)
            if cbt_lr_pos is index then
                set cbt_lr_out to push(cbt_lr_out, value)
            else
                set cbt_lr_out to push(cbt_lr_out, items[cbt_lr_pos])
            end
            set cbt_lr_pos to cbt_lr_pos + 1
        end
        give back cbt_lr_out
    end
    to _options(value)
        if value is nothing then
            give back {}
        end
        if is_text(value) then
            give back {style: value}
        end
        if is_record(value) then
            give back value
        end
        _fail("options must be a record or a style name")
        give back {}
    end
    to _align_name(value)
        if value is nothing then
            give back "left"
        end
        if not is_text(value) then
            _fail("alignment must be text")
        end
        set cbt_align_word to text.lowercase(text.trim(value))
        if cbt_align_word is "left" or cbt_align_word is "start" or cbt_align_word is "l" then
            give back "left"
        end
        if cbt_align_word is "right" or cbt_align_word is "end" or cbt_align_word is "r" then
            give back "right"
        end
        if cbt_align_word is "center" or cbt_align_word is "centre" or cbt_align_word is "middle" or cbt_align_word is "c" then
            give back "center"
        end
        _fail("unknown alignment '" + value + "'")
        give back "left"
    end
    to _fill(value)
        if value is nothing then
            give back " "
        end
        if not is_text(value) then
            _fail("fill must be text")
        end
        _reject_controls(value, "fill")
        if length(value) is not 1 then
            _fail("fill must be exactly one character")
        end
        if _display_width(value) is not 1 then
            _fail("fill must occupy exactly one terminal column")
        end
        give back value
    end
    to _style_char(source, key, fallback)
        set cbt_sc_value to _field(source, key, fallback)
        if not is_text(cbt_sc_value) then
            _fail("style character '" + key + "' must be text")
        end
        _reject_controls(cbt_sc_value, "style character '" + key + "'")
        if length(cbt_sc_value) is not 1 then
            _fail("style character '" + key + "' must be exactly one character")
        end
        if _display_width(cbt_sc_value) is not 1 then
            _fail("style character '" + key + "' must occupy exactly one terminal column")
        end
        give back cbt_sc_value
    end
    to _style(value)
        if value is nothing then
            give back CBT_SINGLE
        end
        if is_record(value) then
            give back {h: _style_char(value, "h", CBT_SINGLE.h), v: _style_char(value, "v", CBT_SINGLE.v), tl: _style_char(value, "tl", CBT_SINGLE.tl), tr: _style_char(value, "tr", CBT_SINGLE.tr), bl: _style_char(value, "bl", CBT_SINGLE.bl), br: _style_char(value, "br", CBT_SINGLE.br), ml: _style_char(value, "ml", CBT_SINGLE.ml), mr: _style_char(value, "mr", CBT_SINGLE.mr), tm: _style_char(value, "tm", CBT_SINGLE.tm), bm: _style_char(value, "bm", CBT_SINGLE.bm), mm: _style_char(value, "mm", CBT_SINGLE.mm)}
        end
        if not is_text(value) then
            _fail("style must be a name or a record")
        end
        set cbt_style_name to text.lowercase(text.trim(value))
        set cbt_style_name to text.replace(cbt_style_name, "-", "_")
        set cbt_style_name to text.replace(cbt_style_name, " ", "_")
        if cbt_style_name is "single" or cbt_style_name is "plain" or cbt_style_name is "normal" or cbt_style_name is "light" or cbt_style_name is "default" then
            give back CBT_SINGLE
        end
        if cbt_style_name is "double" then
            give back CBT_DOUBLE
        end
        if cbt_style_name is "round" or cbt_style_name is "rounded" or cbt_style_name is "soft" then
            give back CBT_ROUND
        end
        if cbt_style_name is "heavy" or cbt_style_name is "bold" or cbt_style_name is "thick" then
            give back CBT_HEAVY
        end
        if cbt_style_name is "ascii" or cbt_style_name is "classic" then
            give back CBT_ASCII
        end
        if cbt_style_name is "none" or cbt_style_name is "blank" or cbt_style_name is "empty" or cbt_style_name is "hidden" then
            give back CBT_NONE
        end
        _fail("unknown style '" + value + "'")
        give back CBT_SINGLE
    end
    to _padding(value)
        give back _padding_with(value, {left: 0, right: 0, top: 0, bottom: 0})
    end
    to _padding_with(value, base)
        if value is nothing then
            give back base
        end
        if is_number(value) then
            set cbt_pad_uniform to _index(value, "padding")
            give back {left: cbt_pad_uniform, right: cbt_pad_uniform, top: cbt_pad_uniform, bottom: cbt_pad_uniform}
        end
        if is_list(value) then
            if length(value) is 0 then
                give back {left: 0, right: 0, top: 0, bottom: 0}
            end
            if length(value) is 1 then
                set cbt_pad_one to _index(value[0], "padding")
                give back {left: cbt_pad_one, right: cbt_pad_one, top: cbt_pad_one, bottom: cbt_pad_one}
            end
            if length(value) is 2 then
                set cbt_pad_vertical to _index(value[0], "vertical padding")
                set cbt_pad_horizontal to _index(value[1], "horizontal padding")
                give back {left: cbt_pad_horizontal, right: cbt_pad_horizontal, top: cbt_pad_vertical, bottom: cbt_pad_vertical}
            end
            if length(value) is 4 then
                give back {top: _index(value[0], "top padding"), right: _index(value[1], "right padding"), bottom: _index(value[2], "bottom padding"), left: _index(value[3], "left padding")}
            end
            _fail("padding list must contain 1, 2, or 4 values")
        end
        if not is_record(value) then
            _fail("padding must be a number, list, or record")
        end
        set cbt_pad_left to base.left
        set cbt_pad_right to base.right
        set cbt_pad_top to base.top
        set cbt_pad_bottom to base.bottom
        if _has(value, "x") then
            set cbt_pad_x to _index(_field(value, "x", base.left), "horizontal padding")
            set cbt_pad_left to cbt_pad_x
            set cbt_pad_right to cbt_pad_x
        end
        if _has(value, "horizontal") then
            set cbt_pad_h to _index(_field(value, "horizontal", base.left), "horizontal padding")
            set cbt_pad_left to cbt_pad_h
            set cbt_pad_right to cbt_pad_h
        end
        if _has(value, "y") then
            set cbt_pad_y to _index(_field(value, "y", base.top), "vertical padding")
            set cbt_pad_top to cbt_pad_y
            set cbt_pad_bottom to cbt_pad_y
        end
        if _has(value, "vertical") then
            set cbt_pad_v to _index(_field(value, "vertical", base.top), "vertical padding")
            set cbt_pad_top to cbt_pad_v
            set cbt_pad_bottom to cbt_pad_v
        end
        if _has(value, "left") then
            set cbt_pad_left to _index(_field(value, "left", cbt_pad_left), "left padding")
        end
        if _has(value, "right") then
            set cbt_pad_right to _index(_field(value, "right", cbt_pad_right), "right padding")
        end
        if _has(value, "top") then
            set cbt_pad_top to _index(_field(value, "top", cbt_pad_top), "top padding")
        end
        if _has(value, "bottom") then
            set cbt_pad_bottom to _index(_field(value, "bottom", cbt_pad_bottom), "bottom padding")
        end
        give back {left: cbt_pad_left, right: cbt_pad_right, top: cbt_pad_top, bottom: cbt_pad_bottom}
    end
    to _pad(value, width, alignment, fill)
        set cbt_pad_len to _display_width(value)
        if cbt_pad_len >= width then
            give back value
        end
        set cbt_pad_total to width - cbt_pad_len
        if alignment is "right" then
            give back _repeat(fill, cbt_pad_total) + value
        end
        if alignment is "center" then
            set cbt_pad_left to math.floor(cbt_pad_total / 2)
            set cbt_pad_right_count to cbt_pad_total - cbt_pad_left
            give back _repeat(fill, cbt_pad_left) + value + _repeat(fill, cbt_pad_right_count)
        end
        give back value + _repeat(fill, cbt_pad_total)
    end
    to _aligns(value, count, fallback)
        set cbt_aligns_out to []
        if value is nothing then
            set cbt_aligns_pos to 0
            while cbt_aligns_pos < count
                set cbt_aligns_out to push(cbt_aligns_out, fallback)
                set cbt_aligns_pos to cbt_aligns_pos + 1
            end
            give back cbt_aligns_out
        end
        if is_text(value) then
            set cbt_aligns_one to _align_name(value)
            set cbt_aligns_pos to 0
            while cbt_aligns_pos < count
                set cbt_aligns_out to push(cbt_aligns_out, cbt_aligns_one)
                set cbt_aligns_pos to cbt_aligns_pos + 1
            end
            give back cbt_aligns_out
        end
        if not is_list(value) then
            _fail("alignment must be text or a list")
        end
        set cbt_aligns_values to []
        set cbt_aligns_pos to 0
        while cbt_aligns_pos < length(value)
            set cbt_aligns_values to push(cbt_aligns_values, _align_name(value[cbt_aligns_pos]))
            set cbt_aligns_pos to cbt_aligns_pos + 1
        end
        set cbt_aligns_pos to 0
        while cbt_aligns_pos < count
            if cbt_aligns_pos < length(cbt_aligns_values) then
                set cbt_aligns_out to push(cbt_aligns_out, cbt_aligns_values[cbt_aligns_pos])
            else
                set cbt_aligns_out to push(cbt_aligns_out, fallback)
            end
            set cbt_aligns_pos to cbt_aligns_pos + 1
        end
        give back cbt_aligns_out
    end
    to _newlines(value)
        set cbt_nl_text to text.replace(value, "\r\n", "\n")
        set cbt_nl_text to text.replace(cbt_nl_text, "\r", "\n")
        set cbt_nl_text to text.replace(cbt_nl_text, "\u2028", "\n")
        set cbt_nl_text to text.replace(cbt_nl_text, "\u2029", "\n")
        give back cbt_nl_text
    end
    to _content_lines(value)
        set cbt_lines_out to []
        if value is nothing then
            give back [""]
        end
        if is_text(value) then
            for each cbt_lines_part in text.split(_newlines(value), "\n")
                set cbt_lines_out to push(cbt_lines_out, _reject_controls(cbt_lines_part, "box line"))
            end
            give back cbt_lines_out
        end
        if is_list(value) then
            for each cbt_lines_item in value
                set cbt_lines_text to _cell_text(cbt_lines_item, "box line")
                for each cbt_lines_part in text.split(_newlines(cbt_lines_text), "\n")
                    set cbt_lines_out to push(cbt_lines_out, _reject_controls(cbt_lines_part, "box line"))
                end
            end
            give back cbt_lines_out
        end
        if is_number(value) or value is yes or value is no then
            set cbt_lines_text to _cell_text(value, "box content")
            for each cbt_lines_part in text.split(_newlines(cbt_lines_text), "\n")
                set cbt_lines_out to push(cbt_lines_out, _reject_controls(cbt_lines_part, "box line"))
            end
            give back cbt_lines_out
        end
        _fail("box content must be text, a number, yes/no, nothing, or a list of lines")
        give back []
    end
    to _rule_position(position)
        if position is nothing then
            give back "middle"
        end
        if not is_text(position) then
            _fail("divider position must be text")
        end
        set cbt_rp_pos to text.lowercase(text.trim(position))
        if cbt_rp_pos is "top" or cbt_rp_pos is "header" or cbt_rp_pos is "head" then
            give back "top"
        end
        if cbt_rp_pos is "bottom" or cbt_rp_pos is "foot" or cbt_rp_pos is "footer" then
            give back "bottom"
        end
        if cbt_rp_pos is "middle" or cbt_rp_pos is "row" or cbt_rp_pos is "inner" then
            give back "middle"
        end
        _fail("unknown divider position '" + position + "'")
        give back "middle"
    end
    to _rule(widths, style, position)
        set cbt_rule_pos to _rule_position(position)
        set cbt_rule_left to style.ml
        set cbt_rule_mid to style.mm
        set cbt_rule_right to style.mr
        if cbt_rule_pos is "top" then
            set cbt_rule_left to style.tl
            set cbt_rule_mid to style.tm
            set cbt_rule_right to style.tr
        else if cbt_rule_pos is "bottom" then
            set cbt_rule_left to style.bl
            set cbt_rule_mid to style.bm
            set cbt_rule_right to style.br
        end
        if length(widths) is 0 then
            give back ""
        end
        set cbt_rule_text to cbt_rule_left
        set cbt_rule_index to 0
        while cbt_rule_index < length(widths)
            if cbt_rule_index > 0 then
                set cbt_rule_text to cbt_rule_text + cbt_rule_mid
            end
            set cbt_rule_text to cbt_rule_text + _repeat(style.h, widths[cbt_rule_index])
            set cbt_rule_index to cbt_rule_index + 1
        end
        give back cbt_rule_text + cbt_rule_right
    end
    to pad_cell(value, width, alignment, fill)
        set cbt_pc_text to _reject_controls(_cell_text(value, "cell"), "cell")
        set cbt_pc_width to _index(width, "width")
        set cbt_pc_align to _align_name(alignment)
        set cbt_pc_fill to _fill(fill)
        give back _pad(cbt_pc_text, cbt_pc_width, cbt_pc_align, cbt_pc_fill)
    end
    to align_right(value, width, fill)
        give back pad_cell(value, width, "right", fill)
    end
    to divider(width, options)
        set cbt_div_options to _options(options)
        set cbt_div_style to _style(_field(cbt_div_options, "style", _field(cbt_div_options, "charset", "single")))
        if is_number(width) then
            set cbt_div_width to _index(width, "divider width")
            set cbt_div_fill_value to _field(cbt_div_options, "fill", cbt_div_style.h)
            if cbt_div_fill_value is nothing then
                set cbt_div_fill_value to cbt_div_style.h
            end
            set cbt_div_fill to _fill(cbt_div_fill_value)
            set cbt_div_position to _field(cbt_div_options, "position", _field(cbt_div_options, "where", "middle"))
            set cbt_div_position to _rule_position(cbt_div_position)
            give back _repeat(cbt_div_fill, cbt_div_width)
        end
        if is_list(width) then
            set cbt_div_widths to []
            for each cbt_div_item in width
                set cbt_div_widths to push(cbt_div_widths, _index(cbt_div_item, "divider column width"))
            end
            if _has(cbt_div_options, "fill") then
                _fill(_field(cbt_div_options, "fill", nothing))
            end
            set cbt_div_position to _field(cbt_div_options, "position", _field(cbt_div_options, "where", "middle"))
            give back _rule(cbt_div_widths, cbt_div_style, cbt_div_position)
        end
        _fail("divider width must be a number or a list of column widths")
        give back ""
    end
    to render_box(content, options)
        set cbt_box_options to _options(options)
        set cbt_box_style to _style(_field(cbt_box_options, "style", _field(cbt_box_options, "charset", "single")))
        set cbt_box_padding to _padding(_field(cbt_box_options, "padding", 0))
        set cbt_box_align to _align_name(_field(cbt_box_options, "align", "left"))
        set cbt_box_fill to _fill(_field(cbt_box_options, "fill", " "))
        set cbt_box_lines to _content_lines(content)
        if length(cbt_box_lines) is 0 then
            set cbt_box_lines to [""]
        end
        set cbt_box_natural to _longest(cbt_box_lines)
        set cbt_box_title to ""
        if _has(cbt_box_options, "title") then
            set cbt_box_title_value to _field(cbt_box_options, "title", nothing)
            if cbt_box_title_value is not nothing then
                set cbt_box_title to _reject_controls(_cell_text(cbt_box_title_value, "title"), "title")
            end
        end
        set cbt_box_inner to cbt_box_natural
        if _has(cbt_box_options, "width") then
            set cbt_box_inner to _index(_field(cbt_box_options, "width", cbt_box_natural), "box width")
            if cbt_box_inner < cbt_box_natural then
                _fail("box width " + to_text(cbt_box_inner) + " is smaller than the content width " + to_text(cbt_box_natural))
            end
        else if cbt_box_natural is 0 and length(cbt_box_title) > 0 then
            set cbt_box_label to " " + cbt_box_title + " "
            set cbt_box_min to _display_width(cbt_box_label) - cbt_box_padding.left - cbt_box_padding.right
            if cbt_box_min < 0 then
                set cbt_box_min to 0
            end
            if cbt_box_inner < cbt_box_min then
                set cbt_box_inner to cbt_box_min
            end
        end
        set cbt_box_total to cbt_box_inner + cbt_box_padding.left + cbt_box_padding.right
        set cbt_box_top to cbt_box_style.tl + _repeat(cbt_box_style.h, cbt_box_total) + cbt_box_style.tr
        set cbt_box_title_align to "left"
        if _has(cbt_box_options, "title_align") then
            set cbt_box_title_align to _align_name(_field(cbt_box_options, "title_align", "left"))
        end
        if length(cbt_box_title) > 0 then
            set cbt_box_label to " " + cbt_box_title + " "
            if _display_width(cbt_box_label) > cbt_box_total then
                _fail("title is wider than the box")
            end
            set cbt_box_top to cbt_box_style.tl + _pad(cbt_box_label, cbt_box_total, cbt_box_title_align, cbt_box_style.h) + cbt_box_style.tr
        end
        set cbt_box_out to []
        set cbt_box_index to 0
        while cbt_box_index < cbt_box_padding.top
            set cbt_box_out to push(cbt_box_out, cbt_box_style.v + _repeat(" ", cbt_box_total) + cbt_box_style.v)
            set cbt_box_index to cbt_box_index + 1
        end
        for each cbt_box_line in cbt_box_lines
            set cbt_box_aligned to _pad(cbt_box_line, cbt_box_inner, cbt_box_align, cbt_box_fill)
            set cbt_box_out to push(cbt_box_out, cbt_box_style.v + _repeat(" ", cbt_box_padding.left) + cbt_box_aligned + _repeat(" ", cbt_box_padding.right) + cbt_box_style.v)
        end
        set cbt_box_index to 0
        while cbt_box_index < cbt_box_padding.bottom
            set cbt_box_out to push(cbt_box_out, cbt_box_style.v + _repeat(" ", cbt_box_total) + cbt_box_style.v)
            set cbt_box_index to cbt_box_index + 1
        end
        set cbt_box_out to push(cbt_box_out, cbt_box_style.bl + _repeat(cbt_box_style.h, cbt_box_total) + cbt_box_style.br)
        set cbt_box_all to []
        set cbt_box_all to push(cbt_box_all, cbt_box_top)
        for each cbt_box_row in cbt_box_out
            set cbt_box_all to push(cbt_box_all, cbt_box_row)
        end
        give back text.join(cbt_box_all, "\n")
    end
    to _table_parts(table, options)
        set cbt_tp_header to nothing
        set cbt_tp_rows to nothing
        if is_record(table) then
            if _has(table, "rows") then
                set cbt_tp_rows to _field(table, "rows", [])
            else if _has(table, "data") then
                set cbt_tp_rows to _field(table, "data", [])
            else
                _fail("table record needs a rows or data field")
            end
            if _has(table, "headers") then
                set cbt_tp_header to _field(table, "headers", nothing)
            else if _has(table, "header") then
                set cbt_tp_header to _field(table, "header", nothing)
            end
        else if is_list(table) then
            set cbt_tp_rows to table
        else
            _fail("table must be a list of rows or a record with rows")
        end
        if not is_list(cbt_tp_rows) then
            _fail("table rows must be a list")
        end
        if _has(options, "headers") then
            set cbt_tp_header to _field(options, "headers", nothing)
        else if _has(options, "header") then
            set cbt_tp_header to _field(options, "header", nothing)
        end
        set cbt_tp_has_header to no
        if is_record(table) then
            set cbt_tp_has_header to _switch(_field(options, "has_header", no), no)
        else
            set cbt_tp_has_header to _switch(_field(options, "has_header", yes), yes)
        end
        set cbt_tp_source to cbt_tp_rows
        if cbt_tp_header is nothing and cbt_tp_has_header then
            if length(cbt_tp_rows) > 0 then
                set cbt_tp_header to cbt_tp_rows[0]
                set cbt_tp_source to []
                set cbt_tp_index to 1
                while cbt_tp_index < length(cbt_tp_rows)
                    set cbt_tp_source to push(cbt_tp_source, cbt_tp_rows[cbt_tp_index])
                    set cbt_tp_index to cbt_tp_index + 1
                end
            end
        end
        set cbt_tp_header_cells to []
        if cbt_tp_header is not nothing then
            if not is_list(cbt_tp_header) then
                _fail("table header must be a list")
            end
            for each cbt_tp_head in cbt_tp_header
                set cbt_tp_header_cells to push(cbt_tp_header_cells, _reject_controls(_cell_text(cbt_tp_head, "header cell"), "header cell"))
            end
        end
        set cbt_tp_rows_cells to []
        for each cbt_tp_row in cbt_tp_source
            if not is_list(cbt_tp_row) then
                _fail("each table row must be a list of cells")
            end
            set cbt_tp_cells to []
            for each cbt_tp_cell in cbt_tp_row
                set cbt_tp_cells to push(cbt_tp_cells, _reject_controls(_cell_text(cbt_tp_cell, "cell"), "cell"))
            end
            set cbt_tp_rows_cells to push(cbt_tp_rows_cells, cbt_tp_cells)
        end
        give back {header: cbt_tp_header_cells, rows: cbt_tp_rows_cells}
    end
    to _blank_row(widths, style)
        set cbt_blank_text to style.v
        set cbt_blank_index to 0
        while cbt_blank_index < length(widths)
            if cbt_blank_index > 0 then
                set cbt_blank_text to cbt_blank_text + style.v
            end
            set cbt_blank_text to cbt_blank_text + _repeat(" ", widths[cbt_blank_index])
            set cbt_blank_index to cbt_blank_index + 1
        end
        give back cbt_blank_text + style.v
    end
    to _render_row(cells, widths, aligns, padding, style)
        set cbt_rr_text to style.v
        set cbt_rr_index to 0
        while cbt_rr_index < length(widths)
            if cbt_rr_index > 0 then
                set cbt_rr_text to cbt_rr_text + style.v
            end
            set cbt_rr_cell to ""
            if cbt_rr_index < length(cells) then
                set cbt_rr_cell to cells[cbt_rr_index]
            end
            set cbt_rr_padded to _pad(cbt_rr_cell, widths[cbt_rr_index], aligns[cbt_rr_index], " ")
            set cbt_rr_text to cbt_rr_text + _repeat(" ", padding.left) + cbt_rr_padded + _repeat(" ", padding.right)
            set cbt_rr_index to cbt_rr_index + 1
        end
        give back cbt_rr_text + style.v
    end
    to render_table(table, options)
        set cbt_tbl_options to _options(options)
        set cbt_tbl_style to _style(_field(cbt_tbl_options, "style", _field(cbt_tbl_options, "charset", "single")))
        set cbt_tbl_padding to _padding_with(_field(cbt_tbl_options, "padding", nothing), {left: 1, right: 1, top: 0, bottom: 0})
        set cbt_tbl_parts to _table_parts(table, cbt_tbl_options)
        set cbt_tbl_header to cbt_tbl_parts.header
        set cbt_tbl_rows to cbt_tbl_parts.rows
        set cbt_tbl_show_header to _switch(_field(cbt_tbl_options, "show_header", _field(cbt_tbl_options, "include_header", yes)), yes)
        set cbt_tbl_strict to _switch(_field(cbt_tbl_options, "strict_width", no), no)
        set cbt_tbl_row_lines to _switch(_field(cbt_tbl_options, "row_separators", _field(cbt_tbl_options, "row_lines", _field(cbt_tbl_options, "separators", no))), no)
        set cbt_tbl_requested to _field(cbt_tbl_options, "column_widths", _field(cbt_tbl_options, "widths", nothing))
        set cbt_tbl_requested_widths to []
        if cbt_tbl_requested is not nothing then
            if not is_list(cbt_tbl_requested) then
                _fail("column widths must be a list")
            end
            for each cbt_tbl_request in cbt_tbl_requested
                set cbt_tbl_requested_widths to push(cbt_tbl_requested_widths, _index(cbt_tbl_request, "column width"))
            end
        end
        set cbt_tbl_header_shown to no
        if cbt_tbl_show_header and length(cbt_tbl_header) > 0 then
            set cbt_tbl_header_shown to yes
        end
        set cbt_tbl_columns to 0
        if cbt_tbl_header_shown then
            set cbt_tbl_columns to length(cbt_tbl_header)
        end
        for each cbt_tbl_scan in cbt_tbl_rows
            if length(cbt_tbl_scan) > cbt_tbl_columns then
                set cbt_tbl_columns to length(cbt_tbl_scan)
            end
        end
        set cbt_tbl_aligns to _aligns(_field(cbt_tbl_options, "aligns", _field(cbt_tbl_options, "align", _field(cbt_tbl_options, "column_aligns", nothing))), cbt_tbl_columns, "left")
        set cbt_tbl_header_aligns to _aligns(_field(cbt_tbl_options, "header_align", nothing), cbt_tbl_columns, "left")
        if cbt_tbl_columns is 0 then
            give back ""
        end
        if cbt_tbl_strict then
            if cbt_tbl_header_shown and length(cbt_tbl_header) > 0 then
                for each cbt_tbl_check in cbt_tbl_rows
                    if length(cbt_tbl_check) is not length(cbt_tbl_header) then
                        _fail("row width " + to_text(length(cbt_tbl_check)) + " does not match header width " + to_text(length(cbt_tbl_header)))
                    end
                end
            else
                for each cbt_tbl_check in cbt_tbl_rows
                    if length(cbt_tbl_check) is not cbt_tbl_columns then
                        _fail("row width " + to_text(length(cbt_tbl_check)) + " does not match table width " + to_text(cbt_tbl_columns))
                    end
                end
            end
        end
        if cbt_tbl_header_shown is no and length(cbt_tbl_rows) is 0 then
            give back ""
        end
        set cbt_tbl_widths to []
        set cbt_tbl_col to 0
        while cbt_tbl_col < cbt_tbl_columns
            set cbt_tbl_natural to 0
            if cbt_tbl_header_shown and cbt_tbl_col < length(cbt_tbl_header) then
                set cbt_tbl_natural to _display_width(cbt_tbl_header[cbt_tbl_col])
            end
            for each cbt_tbl_scan in cbt_tbl_rows
                if cbt_tbl_col < length(cbt_tbl_scan) then
                    if _display_width(cbt_tbl_scan[cbt_tbl_col]) > cbt_tbl_natural then
                        set cbt_tbl_natural to _display_width(cbt_tbl_scan[cbt_tbl_col])
                    end
                end
            end
            set cbt_tbl_widths to push(cbt_tbl_widths, cbt_tbl_natural)
            set cbt_tbl_col to cbt_tbl_col + 1
        end
        set cbt_tbl_col to 0
        while cbt_tbl_col < cbt_tbl_columns
            if cbt_tbl_col < length(cbt_tbl_requested_widths) then
                set cbt_tbl_width to cbt_tbl_requested_widths[cbt_tbl_col]
                if cbt_tbl_width < cbt_tbl_widths[cbt_tbl_col] then
                    _fail("column width " + to_text(cbt_tbl_width) + " is smaller than the content width " + to_text(cbt_tbl_widths[cbt_tbl_col]))
                end
                set cbt_tbl_widths to _list_replace(cbt_tbl_widths, cbt_tbl_col, cbt_tbl_width)
            end
            set cbt_tbl_col to cbt_tbl_col + 1
        end
        set cbt_tbl_inner_widths to []
        set cbt_tbl_col to 0
        while cbt_tbl_col < cbt_tbl_columns
            set cbt_tbl_inner_widths to push(cbt_tbl_inner_widths, cbt_tbl_widths[cbt_tbl_col] + cbt_tbl_padding.left + cbt_tbl_padding.right)
            set cbt_tbl_col to cbt_tbl_col + 1
        end
        set cbt_tbl_out to []
        set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "top"))
        if cbt_tbl_header_shown then
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.top
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            set cbt_tbl_out to push(cbt_tbl_out, _render_row(cbt_tbl_header, cbt_tbl_widths, cbt_tbl_header_aligns, cbt_tbl_padding, cbt_tbl_style))
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.bottom
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            if length(cbt_tbl_rows) > 0 then
                set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "middle"))
            end
        end
        set cbt_tbl_row_index to 0
        for each cbt_tbl_row in cbt_tbl_rows
            if cbt_tbl_row_index > 0 and cbt_tbl_row_lines then
                set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "middle"))
            end
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.top
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            set cbt_tbl_out to push(cbt_tbl_out, _render_row(cbt_tbl_row, cbt_tbl_widths, cbt_tbl_aligns, cbt_tbl_padding, cbt_tbl_style))
            set cbt_tbl_index to 0
            while cbt_tbl_index < cbt_tbl_padding.bottom
                set cbt_tbl_out to push(cbt_tbl_out, _blank_row(cbt_tbl_inner_widths, cbt_tbl_style))
                set cbt_tbl_index to cbt_tbl_index + 1
            end
            set cbt_tbl_row_index to cbt_tbl_row_index + 1
        end
        set cbt_tbl_out to push(cbt_tbl_out, _rule(cbt_tbl_inner_widths, cbt_tbl_style, "bottom"))
        give back text.join(cbt_tbl_out, "\n")
    end
    export render_box, render_table, pad_cell, align_right, divider
end
