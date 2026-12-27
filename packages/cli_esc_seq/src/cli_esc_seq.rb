// cli_esc_seq - pure Redblue ANSI escape-sequence inspection and splitting.
//
// The module recognises the ECMA-48 escape families used by terminals: CSI
// (SGR colours, cursor movement, erase), OSC (hyperlinks and titles), DCS,
// SOS, PM and APC strings, SS3, character-set designations, two-character
// escapes, and their 8-bit C1 forms. It can strip those sequences, report
// whether any are present, split text into alternating plain-text and escape
// tokens, and measure visible character length. No host FFI, dependencies or
// bytecode shims are used.
module cli_esc_seq
    constant VERSION to "0.2.0"
    constant ESC_BYTE to 27
    constant BEL_BYTE to 7
    constant CAN_BYTE to 24
    constant SUB_BYTE to 26
    constant BACKSLASH_BYTE to 92
    constant C1_LEAD_BYTE to 194
    constant C1_MIN_BYTE to 128
    constant C1_MAX_BYTE to 159
    constant C1_CSI_BYTE to 155
    constant C1_SS3_BYTE to 143
    constant C1_OSC_BYTE to 157
    constant C1_ST_BYTE to 156
    constant C1_DCS_BYTE to 144
    constant C1_SOS_BYTE to 152
    constant C1_PM_BYTE to 158
    constant C1_APC_BYTE to 159
    constant INTERMEDIATE_MIN_BYTE to 32
    constant INTERMEDIATE_MAX_BYTE to 47
    constant FINAL_MIN_BYTE to 48
    constant FINAL_MAX_BYTE to 126
    constant CSI_FINAL_MIN_BYTE to 64
    constant CSI_PARAM_MAX_BYTE to 63
    to _ces_fail(reason)
        assert(no, "cli_esc_seq: " + reason)
        give back nothing
    end
    to _ces_text(value, label)
        if not is_text(value) then
            _ces_fail(label + " must be text")
        end
        give back value
    end
    to _ces_is_escape_at(source, index, count)
        if index < 0 or index >= count then
            give back no
        end
        set ces_ie_byte to source[index]
        if ces_ie_byte is ESC_BYTE then
            give back yes
        end
        if ces_ie_byte is C1_LEAD_BYTE and index + 1 < count then
            set ces_ie_next to source[index + 1]
            if ces_ie_next >= C1_MIN_BYTE and ces_ie_next <= C1_MAX_BYTE then
                give back yes
            end
        end
        give back no
    end
    to _ces_skip_csi(source, start, count)
        set ces_sc_index to start
        if ces_sc_index < 0 then
            set ces_sc_index to 0
        end
        while ces_sc_index < count
            set ces_sc_byte to source[ces_sc_index]
            if ces_sc_byte >= CSI_FINAL_MIN_BYTE and ces_sc_byte <= FINAL_MAX_BYTE then
                give back ces_sc_index + 1
            end
            if ces_sc_byte < INTERMEDIATE_MIN_BYTE or ces_sc_byte > CSI_PARAM_MAX_BYTE then
                give back ces_sc_index
            end
            set ces_sc_index to ces_sc_index + 1
        end
        give back count
    end
    to _ces_skip_string(source, start, count, allow_bel)
        set ces_ss_index to start
        if ces_ss_index < 0 then
            set ces_ss_index to 0
        end
        while ces_ss_index < count
            set ces_ss_byte to source[ces_ss_index]
            if allow_bel and ces_ss_byte is BEL_BYTE then
                give back ces_ss_index + 1
            end
            if ces_ss_byte is CAN_BYTE or ces_ss_byte is SUB_BYTE then
                give back ces_ss_index
            end
            if ces_ss_byte is ESC_BYTE and ces_ss_index + 1 < count then
                if source[ces_ss_index + 1] is BACKSLASH_BYTE then
                    give back ces_ss_index + 2
                end
            end
            if ces_ss_byte is C1_LEAD_BYTE and ces_ss_index + 1 < count then
                if source[ces_ss_index + 1] is C1_ST_BYTE then
                    give back ces_ss_index + 2
                end
            end
            set ces_ss_index to ces_ss_index + 1
        end
        give back count
    end
    to _ces_skip_ss3(source, start, count)
        if start < 0 then
            set start to 0
        end
        if start >= count then
            give back count
        end
        set ces_s3_byte to source[start]
        if ces_s3_byte >= CSI_FINAL_MIN_BYTE and ces_s3_byte <= FINAL_MAX_BYTE then
            give back start + 1
        end
        give back start
    end
    to _ces_skip_escape(source, start, count)
        if start < 0 then
            set start to 0
        end
        set ces_se_index to start + 1
        if ces_se_index >= count then
            give back count
        end
        set ces_se_next to source[ces_se_index]
        if ces_se_next is 91 then
            give back _ces_skip_csi(source, ces_se_index + 1, count)
        end
        if ces_se_next is 93 then
            give back _ces_skip_string(source, ces_se_index + 1, count, yes)
        end
        if ces_se_next is 79 then
            give back _ces_skip_ss3(source, ces_se_index + 1, count)
        end
        if ces_se_next is 80 or ces_se_next is 88 or ces_se_next is 94 or ces_se_next is 95 then
            give back _ces_skip_string(source, ces_se_index + 1, count, no)
        end
        while ces_se_index < count
            set ces_se_byte to source[ces_se_index]
            if ces_se_byte >= INTERMEDIATE_MIN_BYTE and ces_se_byte <= INTERMEDIATE_MAX_BYTE then
                set ces_se_index to ces_se_index + 1
            else if ces_se_byte >= FINAL_MIN_BYTE and ces_se_byte <= FINAL_MAX_BYTE then
                give back ces_se_index + 1
            else
                give back ces_se_index
            end
        end
        give back count
    end
    to _ces_skip_at(source, start, count)
        if start < 0 then
            set start to 0
        end
        if start >= count then
            give back count
        end
        set ces_sa_byte to source[start]
        if ces_sa_byte is ESC_BYTE then
            set ces_sa_end to _ces_skip_escape(source, start, count)
            if ces_sa_end <= start then
                give back start + 1
            end
            give back ces_sa_end
        end
        if ces_sa_byte is not C1_LEAD_BYTE then
            give back start
        end
        if start + 1 >= count then
            give back start + 1
        end
        set ces_sa_next to source[start + 1]
        if ces_sa_next is C1_CSI_BYTE then
            set ces_sa_end to _ces_skip_csi(source, start + 2, count)
            if ces_sa_end <= start then
                give back start + 2
            end
            give back ces_sa_end
        end
        if ces_sa_next is C1_SS3_BYTE then
            set ces_sa_end to _ces_skip_ss3(source, start + 2, count)
            if ces_sa_end <= start then
                give back start + 2
            end
            give back ces_sa_end
        end
        if ces_sa_next is C1_OSC_BYTE then
            set ces_sa_end to _ces_skip_string(source, start + 2, count, yes)
            if ces_sa_end <= start then
                give back start + 2
            end
            give back ces_sa_end
        end
        if ces_sa_next is C1_DCS_BYTE or ces_sa_next is C1_SOS_BYTE or ces_sa_next is C1_PM_BYTE or ces_sa_next is C1_APC_BYTE then
            set ces_sa_end to _ces_skip_string(source, start + 2, count, no)
            if ces_sa_end <= start then
                give back start + 2
            end
            give back ces_sa_end
        end
        give back start + 2
    end
    to strip_ansi(value)
        set ces_s_text to _ces_text(value, "text")
        set ces_s_source to bytes_from_text(ces_s_text)
        set ces_s_count to length(ces_s_source)
        set ces_s_result to []
        set ces_s_index to 0
        while ces_s_index < ces_s_count
            if _ces_is_escape_at(ces_s_source, ces_s_index, ces_s_count) then
                set ces_s_end to _ces_skip_at(ces_s_source, ces_s_index, ces_s_count)
                if ces_s_end <= ces_s_index then
                    set ces_s_end to ces_s_index + 1
                end
                set ces_s_index to ces_s_end
            else
                append("ces_s_result", ces_s_source[ces_s_index])
                set ces_s_index to ces_s_index + 1
            end
        end
        give back bytes_text(ces_s_result)
    end
    to has_ansi(value)
        set ces_h_text to _ces_text(value, "text")
        set ces_h_source to bytes_from_text(ces_h_text)
        set ces_h_count to length(ces_h_source)
        set ces_h_index to 0
        while ces_h_index < ces_h_count
            if _ces_is_escape_at(ces_h_source, ces_h_index, ces_h_count) then
                give back yes
            end
            set ces_h_index to ces_h_index + 1
        end
        give back no
    end
    // split_ansi follows the npm ansi-split convention: the returned list
    // alternates plain text (even indexes) and ANSI escape runs (odd indexes).
    // It always starts and ends with a text token, which may be empty when the
    // input starts or ends with an escape. Consecutive escapes are grouped.
    to split_ansi(value)
        set ces_sp_text to _ces_text(value, "text")
        set ces_sp_source to bytes_from_text(ces_sp_text)
        set ces_sp_count to length(ces_sp_source)
        set ces_sp_out to []
        set ces_sp_text_buf to []
        set ces_sp_ansi_buf to []
        set ces_sp_index to 0
        while ces_sp_index < ces_sp_count
            if _ces_is_escape_at(ces_sp_source, ces_sp_index, ces_sp_count) then
                set ces_sp_end to _ces_skip_at(ces_sp_source, ces_sp_index, ces_sp_count)
                if ces_sp_end <= ces_sp_index then
                    set ces_sp_end to ces_sp_index + 1
                end
                if length(ces_sp_text_buf) > 0 then
                    append("ces_sp_out", bytes_text(ces_sp_text_buf))
                    set ces_sp_text_buf to []
                end
                if length(ces_sp_out) is 0 and length(ces_sp_ansi_buf) is 0 then
                    append("ces_sp_out", "")
                end
                set ces_sp_scan to ces_sp_index
                while ces_sp_scan < ces_sp_end
                    append("ces_sp_ansi_buf", ces_sp_source[ces_sp_scan])
                    set ces_sp_scan to ces_sp_scan + 1
                end
                set ces_sp_index to ces_sp_end
            else
                if length(ces_sp_ansi_buf) > 0 then
                    append("ces_sp_out", bytes_text(ces_sp_ansi_buf))
                    set ces_sp_ansi_buf to []
                end
                append("ces_sp_text_buf", ces_sp_source[ces_sp_index])
                set ces_sp_index to ces_sp_index + 1
            end
        end
        if length(ces_sp_ansi_buf) > 0 then
            append("ces_sp_out", bytes_text(ces_sp_ansi_buf))
            set ces_sp_ansi_buf to []
        end
        append("ces_sp_out", bytes_text(ces_sp_text_buf))
        give back ces_sp_out
    end
    to ansi_length(value)
        give back length(strip_ansi(value))
    end
    to version()
        give back VERSION
    end
    export strip_ansi, has_ansi, split_ansi, ansi_length, version
end
