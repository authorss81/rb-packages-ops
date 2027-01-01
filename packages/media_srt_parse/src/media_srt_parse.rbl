module media_srt_parse
    constant MSP_BOM to "﻿"
    constant MSP_DIGITS to "0123456789"
    constant MSP_LINE_ENDING to "\n"
    constant MSP_SAFE_MAX to 9007199254740991
    constant MSP_NEL to "\u0085"
    constant MSP_LINE_SEPARATOR to "\u2028"
    constant MSP_PARAGRAPH_SEPARATOR to "\u2029"
    to _msp_fail(reason)
        assert(no, "media_srt_parse: " + reason)
        give back nothing
    end
    to _msp_has_line_break(value)
        if text.index_of(value, "\n") is not nothing then
            give back yes
        end
        if text.index_of(value, "\r") is not nothing then
            give back yes
        end
        if text.index_of(value, "\u000b") is not nothing then
            give back yes
        end
        if text.index_of(value, "\u000c") is not nothing then
            give back yes
        end
        if text.index_of(value, MSP_NEL) is not nothing then
            give back yes
        end
        if text.index_of(value, MSP_LINE_SEPARATOR) is not nothing then
            give back yes
        end
        if text.index_of(value, MSP_PARAGRAPH_SEPARATOR) is not nothing then
            give back yes
        end
        give back no
    end
    to _msp_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        give back yes
    end
    to _msp_check_safe(value, label)
        if not _msp_is_finite(value) then
            _msp_fail(label + " must be a finite number")
        end
        if value > MSP_SAFE_MAX or value < 0 - MSP_SAFE_MAX then
            _msp_fail(label + " exceeds the safe integer range")
        end
        give back value
    end
    to _msp_is_digit(character)
        if character is "" then
            give back no
        end
        give back text.index_of(MSP_DIGITS, character) is not nothing
    end
    to _msp_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set msp_ad_index to 0
        while msp_ad_index < length(value)
            if not _msp_is_digit(text.slice(value, msp_ad_index, 1)) then
                give back no
            end
            set msp_ad_index to msp_ad_index + 1
        end
        give back yes
    end
    to _msp_to_int(value, label)
        if not _msp_all_digits(value) then
            _msp_fail(label + " must contain only digits")
        end
        set msp_ti_number to to_number(value)
        if not is_number(msp_ti_number) then
            _msp_fail(label + " is not a valid number")
        end
        if msp_ti_number > MSP_SAFE_MAX then
            _msp_fail(label + " exceeds the safe integer range")
        end
        give back msp_ti_number
    end
    to _msp_pad_left(value, width, pad)
        set msp_pl_out to value
        while length(msp_pl_out) < width
            set msp_pl_out to pad + msp_pl_out
        end
        give back msp_pl_out
    end
    to _msp_round(value, label)
        if not is_number(value) then
            _msp_fail(label + " must be a number")
        end
        _msp_check_safe(value, label)
        set msp_r_rounded to math.round(value)
        if msp_r_rounded > MSP_SAFE_MAX or msp_r_rounded < 0 - MSP_SAFE_MAX then
            _msp_fail(label + " exceeds the safe integer range")
        end
        give back msp_r_rounded
    end
    to _msp_normalize_newlines(value)
        set msp_nn_out to text.replace(value, "\r\n", "\n")
        set msp_nn_out to text.replace(msp_nn_out, "\r", "\n")
        set msp_nn_out to text.replace(msp_nn_out, "\u000b", "\n")
        set msp_nn_out to text.replace(msp_nn_out, "\u000c", "\n")
        set msp_nn_out to text.replace(msp_nn_out, MSP_NEL, "\n")
        set msp_nn_out to text.replace(msp_nn_out, MSP_LINE_SEPARATOR, "\n")
        set msp_nn_out to text.replace(msp_nn_out, MSP_PARAGRAPH_SEPARATOR, "\n")
        give back msp_nn_out
    end
    to _msp_strip_bom(value)
        if text.starts_with(value, MSP_BOM) then
            give back text.slice(value, 1, length(value) - 1)
        end
        give back value
    end
    to _msp_field(record, key_name, fallback)
        if is_record(record) then
            if key_name is in keys(record) then
                give back collections.field(record, key_name)
            end
        end
        give back fallback
    end
    to _msp_split_text_lines(value)
        set msp_stl_normalized to _msp_normalize_newlines(value)
        if length(msp_stl_normalized) is 0 then
            give back []
        end
        set msp_stl_lines to text.split(msp_stl_normalized, "\n")
        for each msp_stl_line in msp_stl_lines
            if length(text.trim(msp_stl_line)) is 0 then
                _msp_fail("cue text must not contain blank lines")
            end
        end
        give back msp_stl_lines
    end
    to parse_timestamp(value)
        if not is_text(value) then
            _msp_fail("timestamp must be text")
        end
        if _msp_has_line_break(value) then
            _msp_fail("timestamp must not contain line breaks, got " + value)
        end
        set msp_pt_text to text.trim(value)
        if length(msp_pt_text) is 0 then
            _msp_fail("timestamp must not be empty")
        end
        set msp_pt_parts to text.split(msp_pt_text, ":")
        if length(msp_pt_parts) is not 3 then
            _msp_fail("timestamp must use HH:MM:SS,mmm format, got " + value)
        end
        set msp_pt_hours_text to text.trim(msp_pt_parts[0])
        set msp_pt_minutes_text to text.trim(msp_pt_parts[1])
        set msp_pt_seconds_text to text.trim(msp_pt_parts[2])
        if not _msp_all_digits(msp_pt_hours_text) then
            _msp_fail("timestamp hours must be digits, got " + value)
        end
        if not _msp_all_digits(msp_pt_minutes_text) then
            _msp_fail("timestamp minutes must be digits, got " + value)
        end
        if length(msp_pt_minutes_text) > 2 then
            _msp_fail("timestamp minutes must have at most two digits, got " + value)
        end
        set msp_pt_separator to ","
        set msp_pt_has_comma to text.index_of(msp_pt_seconds_text, ",") is not nothing
        set msp_pt_has_dot to text.index_of(msp_pt_seconds_text, ".") is not nothing
        if msp_pt_has_comma and msp_pt_has_dot then
            _msp_fail("timestamp must use either a comma or a dot fraction separator, got " + value)
        end
        if not msp_pt_has_comma then
            set msp_pt_separator to "."
        end
        set msp_pt_second_parts to text.split(msp_pt_seconds_text, msp_pt_separator)
        if length(msp_pt_second_parts) is not 2 then
            _msp_fail("timestamp seconds must include a fractional part, got " + value)
        end
        set msp_pt_whole_seconds_text to text.trim(msp_pt_second_parts[0])
        set msp_pt_fraction_text to text.trim(msp_pt_second_parts[1])
        if not _msp_all_digits(msp_pt_whole_seconds_text) then
            _msp_fail("timestamp seconds must be digits, got " + value)
        end
        if length(msp_pt_whole_seconds_text) > 2 then
            _msp_fail("timestamp seconds must have at most two digits, got " + value)
        end
        if not _msp_all_digits(msp_pt_fraction_text) then
            _msp_fail("timestamp fraction must be digits, got " + value)
        end
        if length(msp_pt_fraction_text) > 3 then
            _msp_fail("timestamp fraction must have at most three digits, got " + value)
        end
        set msp_pt_hours to _msp_to_int(msp_pt_hours_text, "timestamp hours")
        set msp_pt_minutes to _msp_to_int(msp_pt_minutes_text, "timestamp minutes")
        set msp_pt_seconds to _msp_to_int(msp_pt_whole_seconds_text, "timestamp seconds")
        set msp_pt_fraction to _msp_to_int(msp_pt_fraction_text, "timestamp fraction")
        if msp_pt_minutes >= 60 then
            _msp_fail("timestamp minutes must be less than 60, got " + value)
        end
        if msp_pt_seconds >= 60 then
            _msp_fail("timestamp seconds must be less than 60, got " + value)
        end
        if length(msp_pt_fraction_text) is 1 then
            set msp_pt_fraction to msp_pt_fraction * 100
        else if length(msp_pt_fraction_text) is 2 then
            set msp_pt_fraction to msp_pt_fraction * 10
        end
        set msp_pt_total to msp_pt_hours * 3600000 + msp_pt_minutes * 60000 + msp_pt_seconds * 1000 + msp_pt_fraction
        if msp_pt_total > MSP_SAFE_MAX then
            _msp_fail("timestamp exceeds the safe integer range, got " + value)
        end
        give back msp_pt_total
    end
    to format_timestamp(value)
        if not is_number(value) then
            _msp_fail("timestamp value must be a number of milliseconds")
        end
        if not _msp_is_finite(value) then
            _msp_fail("timestamp value must be finite")
        end
        if value < 0 then
            _msp_fail("timestamp value must not be negative")
        end
        if value > MSP_SAFE_MAX then
            _msp_fail("timestamp value exceeds the safe integer range")
        end
        set msp_ft_total to math.round(value)
        if msp_ft_total > MSP_SAFE_MAX then
            _msp_fail("timestamp value exceeds the safe integer range")
        end
        set msp_ft_hours to math.floor(msp_ft_total / 3600000)
        set msp_ft_remainder to msp_ft_total - msp_ft_hours * 3600000
        set msp_ft_minutes to math.floor(msp_ft_remainder / 60000)
        set msp_ft_remainder to msp_ft_remainder - msp_ft_minutes * 60000
        set msp_ft_seconds to math.floor(msp_ft_remainder / 1000)
        set msp_ft_millis to msp_ft_remainder - msp_ft_seconds * 1000
        give back _msp_pad_left(to_text(msp_ft_hours), 2, "0") + ":" + _msp_pad_left(to_text(msp_ft_minutes), 2, "0") + ":" + _msp_pad_left(to_text(msp_ft_seconds), 2, "0") + "," + _msp_pad_left(to_text(msp_ft_millis), 3, "0")
    end
    to _msp_cue_start(cue, label)
        if not is_record(cue) then
            _msp_fail(label + " must be a cue record")
        end
        set msp_cs_value to _msp_field(cue, "start_ms", nothing)
        if msp_cs_value is nothing then
            set msp_cs_value to _msp_field(cue, "start", nothing)
        end
        if msp_cs_value is nothing then
            set msp_cs_value to _msp_field(cue, "start_time", nothing)
        end
        if msp_cs_value is nothing then
            _msp_fail(label + " is missing a start time")
        end
        if is_text(msp_cs_value) then
            give back parse_timestamp(msp_cs_value)
        end
        if is_number(msp_cs_value) and msp_cs_value < 0 then
            _msp_fail(label + " start time must not be negative")
        end
        set msp_cs_number to _msp_round(msp_cs_value, label + " start time")
        if msp_cs_number < 0 then
            _msp_fail(label + " start time must not be negative")
        end
        give back msp_cs_number
    end
    to _msp_cue_end(cue, label)
        if not is_record(cue) then
            _msp_fail(label + " must be a cue record")
        end
        set msp_ce_value to _msp_field(cue, "end_ms", nothing)
        if msp_ce_value is nothing then
            set msp_ce_value to _msp_field(cue, "end", nothing)
        end
        if msp_ce_value is nothing then
            set msp_ce_value to _msp_field(cue, "end_time", nothing)
        end
        if msp_ce_value is nothing then
            _msp_fail(label + " is missing an end time")
        end
        if is_text(msp_ce_value) then
            give back parse_timestamp(msp_ce_value)
        end
        if is_number(msp_ce_value) and msp_ce_value < 0 then
            _msp_fail(label + " end time must not be negative")
        end
        set msp_ce_number to _msp_round(msp_ce_value, label + " end time")
        if msp_ce_number < 0 then
            _msp_fail(label + " end time must not be negative")
        end
        give back msp_ce_number
    end
    to _msp_cue_text(cue, label)
        set msp_ct_value to _msp_field(cue, "text", nothing)
        if msp_ct_value is not nothing then
            if is_text(msp_ct_value) then
                give back msp_ct_value
            end
            if is_list(msp_ct_value) then
                set msp_ct_out to []
                for each msp_ct_line in msp_ct_value
                    if not is_text(msp_ct_line) then
                        _msp_fail(label + " text lines must be text")
                    end
                    append("msp_ct_out", msp_ct_line)
                end
                give back text.join(msp_ct_out, "\n")
            end
            _msp_fail(label + " text must be text or a list of text lines")
        end
        set msp_ct_lines to _msp_field(cue, "lines", nothing)
        if msp_ct_lines is nothing then
            give back ""
        end
        if not is_list(msp_ct_lines) then
            _msp_fail(label + " lines must be a list of text lines")
        end
        set msp_ct_out to []
        for each msp_ct_line in msp_ct_lines
            if not is_text(msp_ct_line) then
                _msp_fail(label + " text lines must be text")
            end
            append("msp_ct_out", msp_ct_line)
        end
        give back text.join(msp_ct_out, "\n")
    end
    to _msp_cue_settings(cue, label)
        set msp_cst_value to _msp_field(cue, "settings", "")
        if msp_cst_value is nothing then
            give back ""
        end
        if not is_text(msp_cst_value) then
            _msp_fail(label + " settings must be text")
        end
        if _msp_has_line_break(msp_cst_value) then
            _msp_fail(label + " settings must not contain line breaks")
        end
        set msp_cst_trimmed to text.trim(msp_cst_value)
        if text.index_of(msp_cst_trimmed, "-->") is not nothing then
            _msp_fail(label + " settings must not contain -->")
        end
        give back msp_cst_trimmed
    end
    to _msp_cue_index(cue, fallback)
        set msp_ci_value to _msp_field(cue, "index", nothing)
        if is_number(msp_ci_value) then
            if _msp_is_finite(msp_ci_value) then
                if msp_ci_value >= 0 and msp_ci_value <= MSP_SAFE_MAX then
                    give back math.round(msp_ci_value)
                end
            end
        end
        give back fallback
    end
    to _msp_make_cue(index, start_ms, end_ms, cue_text, settings)
        set msp_mc_lines to _msp_split_text_lines(cue_text)
        set msp_mc_text to text.join(msp_mc_lines, "\n")
        give back {index: index, start: start_ms, end_ms: end_ms, start_ms: start_ms, start_time: format_timestamp(start_ms), end_time: format_timestamp(end_ms), duration_ms: end_ms - start_ms, text: msp_mc_text, lines: msp_mc_lines, settings: settings}
    end
    to _msp_first_space(value)
        set msp_fsp_space to text.index_of(value, " ")
        set msp_fsp_tab to text.index_of(value, "\t")
        if msp_fsp_space is nothing then
            give back msp_fsp_tab
        end
        if msp_fsp_tab is nothing then
            give back msp_fsp_space
        end
        if msp_fsp_tab < msp_fsp_space then
            give back msp_fsp_tab
        end
        give back msp_fsp_space
    end
    to _msp_split_timing(timing)
        if not is_text(timing) then
            _msp_fail("timing line must be text")
        end
        set msp_st_arrow to text.index_of(timing, "-->")
        if msp_st_arrow is nothing then
            _msp_fail("timing line is missing -->")
        end
        set msp_st_after_arrow to text.slice(timing, msp_st_arrow + 3, length(timing) - msp_st_arrow - 3)
        if text.index_of(msp_st_after_arrow, "-->") is not nothing then
            _msp_fail("timing line must contain exactly one -->")
        end
        set msp_st_left to text.trim(text.slice(timing, 0, msp_st_arrow))
        set msp_st_right to text.trim(msp_st_after_arrow)
        set msp_st_space to _msp_first_space(msp_st_right)
        set msp_st_end to msp_st_right
        set msp_st_settings to ""
        if msp_st_space is not nothing then
            set msp_st_end to text.slice(msp_st_right, 0, msp_st_space)
            set msp_st_settings to text.trim(text.slice(msp_st_right, msp_st_space + 1, length(msp_st_right) - msp_st_space - 1))
        end
        if _msp_has_line_break(msp_st_settings) then
            _msp_fail("cue settings must not contain line breaks")
        end
        give back {start: parse_timestamp(msp_st_left), finish: parse_timestamp(msp_st_end), settings: msp_st_settings}
    end
    to _msp_parse_block(block, ordinal)
        set msp_pb_position to 0
        set msp_pb_index to nothing
        if _msp_all_digits(text.trim(block[0])) then
            set msp_pb_index to _msp_to_int(text.trim(block[0]), "cue index")
            set msp_pb_position to 1
        end
        if msp_pb_position >= length(block) then
            _msp_fail("cue " + to_text(ordinal) + " is missing a timing line")
        end
        set msp_pb_timing to _msp_split_timing(block[msp_pb_position])
        if msp_pb_timing.finish < msp_pb_timing.start then
            _msp_fail("cue " + to_text(ordinal) + " ends before it starts")
        end
        set msp_pb_lines to []
        set msp_pb_line_index to msp_pb_position + 1
        while msp_pb_line_index < length(block)
            append("msp_pb_lines", block[msp_pb_line_index])
            set msp_pb_line_index to msp_pb_line_index + 1
        end
        set msp_pb_text to text.join(msp_pb_lines, "\n")
        set msp_pb_cue_index to ordinal
        if msp_pb_index is not nothing then
            set msp_pb_cue_index to msp_pb_index
        end
        give back _msp_make_cue(msp_pb_cue_index, msp_pb_timing.start, msp_pb_timing.finish, msp_pb_text, msp_pb_timing.settings)
    end
    to _msp_is_timing_line(line)
        if not is_text(line) then
            give back no
        end
        if text.index_of(line, "-->") is nothing then
            give back no
        end
        set msp_itl_ok to no
        try
            set msp_itl_timing to _msp_split_timing(line)
            if msp_itl_timing.finish >= msp_itl_timing.start then
                set msp_itl_ok to yes
            end
        catch problem
            set msp_itl_ok to no
        end
        give back msp_itl_ok
    end
    to _msp_safe_text_lines(value, label)
        set msp_safelines to _msp_split_text_lines(value)
        set msp_safelines_index to 0
        while msp_safelines_index + 1 < length(msp_safelines)
            if _msp_all_digits(text.trim(msp_safelines[msp_safelines_index])) then
                if _msp_is_timing_line(msp_safelines[msp_safelines_index + 1]) then
                    _msp_fail(label + " text must not contain a numeric line followed by a timing line")
                end
            end
            set msp_safelines_index to msp_safelines_index + 1
        end
        give back msp_safelines
    end
    to parse_srt(value)
        if not is_text(value) then
            _msp_fail("subtitle source must be text")
        end
        set msp_ps_source to _msp_strip_bom(value)
        set msp_ps_source to _msp_normalize_newlines(msp_ps_source)
        if length(msp_ps_source) is 0 then
            give back []
        end
        set msp_ps_lines to text.split(msp_ps_source, "\n")
        set msp_ps_blocks to []
        set msp_ps_current to []
        set msp_ps_has_timing to no
        set msp_ps_index to 0
        while msp_ps_index < length(msp_ps_lines)
            set msp_ps_line to msp_ps_lines[msp_ps_index]
            if length(text.trim(msp_ps_line)) is 0 then
                if length(msp_ps_current) > 0 then
                    append("msp_ps_blocks", msp_ps_current)
                    set msp_ps_current to []
                end
                set msp_ps_has_timing to no
            else
                set msp_ps_split to no
                if msp_ps_has_timing then
                    if _msp_all_digits(text.trim(msp_ps_line)) then
                        if msp_ps_index + 1 < length(msp_ps_lines) then
                            if _msp_is_timing_line(msp_ps_lines[msp_ps_index + 1]) then
                                set msp_ps_split to yes
                            end
                        end
                    end
                end
                if msp_ps_split then
                    append("msp_ps_blocks", msp_ps_current)
                    set msp_ps_current to []
                    set msp_ps_has_timing to no
                end
                append("msp_ps_current", msp_ps_line)
                if _msp_is_timing_line(msp_ps_line) then
                    set msp_ps_has_timing to yes
                end
            end
            set msp_ps_index to msp_ps_index + 1
        end
        if length(msp_ps_current) > 0 then
            append("msp_ps_blocks", msp_ps_current)
        end
        set msp_ps_cues to []
        set msp_ps_ordinal to 0
        for each msp_ps_block in msp_ps_blocks
            set msp_ps_ordinal to msp_ps_ordinal + 1
            append("msp_ps_cues", _msp_parse_block(msp_ps_block, msp_ps_ordinal))
        end
        give back msp_ps_cues
    end
    to _msp_option(options, key_name, fallback)
        if is_record(options) then
            if key_name is in keys(options) then
                give back collections.field(options, key_name)
            end
        end
        give back fallback
    end
    to _msp_line_ending(options)
        if options is not nothing and not is_record(options) then
            _msp_fail("options must be a record")
        end
        set msp_le_value to _msp_option(options, "line_ending", MSP_LINE_ENDING)
        if not is_text(msp_le_value) then
            _msp_fail("line_ending must be text")
        end
        if msp_le_value is not "\n" and msp_le_value is not "\r\n" then
            _msp_fail("line_ending must be either \"\\n\" or \"\\r\\n\"")
        end
        give back msp_le_value
    end
    to format_srt(cues, options)
        if not is_list(cues) then
            _msp_fail("cues must be a list")
        end
        set msp_fs_ending to _msp_line_ending(options)
        set msp_fs_blocks to []
        set msp_fs_position to 0
        for each msp_fs_cue in cues
            set msp_fs_position to msp_fs_position + 1
            set msp_fs_label to "cue " + to_text(msp_fs_position)
            set msp_fs_start to _msp_cue_start(msp_fs_cue, msp_fs_label)
            set msp_fs_end to _msp_cue_end(msp_fs_cue, msp_fs_label)
            if msp_fs_end < msp_fs_start then
                _msp_fail(msp_fs_label + " ends before it starts")
            end
            set msp_fs_text to _msp_cue_text(msp_fs_cue, msp_fs_label)
            set msp_fs_text_lines to _msp_safe_text_lines(msp_fs_text, msp_fs_label)
            set msp_fs_settings to _msp_cue_settings(msp_fs_cue, msp_fs_label)
            set msp_fs_timing to format_timestamp(msp_fs_start) + " --> " + format_timestamp(msp_fs_end)
            if msp_fs_settings is not "" then
                set msp_fs_timing to msp_fs_timing + " " + msp_fs_settings
            end
            set msp_fs_lines to [to_text(msp_fs_position), msp_fs_timing]
            for each msp_fs_text_line in msp_fs_text_lines
                append("msp_fs_lines", msp_fs_text_line)
            end
            append("msp_fs_blocks", text.join(msp_fs_lines, msp_fs_ending))
        end
        if length(msp_fs_blocks) is 0 then
            give back ""
        end
        give back text.join(msp_fs_blocks, msp_fs_ending + msp_fs_ending) + msp_fs_ending
    end
    to _msp_offset(value)
        if is_text(value) then
            give back parse_timestamp(value)
        end
        if is_record(value) then
            set msp_of_ms to _msp_field(value, "milliseconds", nothing)
            if msp_of_ms is nothing then
                set msp_of_ms to _msp_field(value, "ms", nothing)
            end
            if msp_of_ms is not nothing then
                give back _msp_round(msp_of_ms, "offset")
            end
            set msp_of_seconds to _msp_field(value, "seconds", nothing)
            if msp_of_seconds is not nothing then
                if not is_number(msp_of_seconds) then
                    _msp_fail("offset seconds must be a number")
                end
                _msp_check_safe(msp_of_seconds, "offset seconds")
                set msp_of_seconds_ms to math.round(msp_of_seconds * 1000)
                _msp_check_safe(msp_of_seconds_ms, "offset seconds")
                give back msp_of_seconds_ms
            end
            _msp_fail("offset record must contain milliseconds, ms, or seconds")
        end
        if not is_number(value) then
            _msp_fail("offset must be a number of milliseconds, a timestamp, or an offset record")
        end
        give back _msp_round(value, "offset")
    end
    to shift_timing(cues, offset)
        if not is_list(cues) then
            _msp_fail("cues must be a list")
        end
        set msp_sh_delta to _msp_offset(offset)
        set msp_sh_out to []
        set msp_sh_position to 0
        for each msp_sh_cue in cues
            set msp_sh_position to msp_sh_position + 1
            set msp_sh_label to "cue " + to_text(msp_sh_position)
            set msp_sh_start to _msp_cue_start(msp_sh_cue, msp_sh_label) + msp_sh_delta
            set msp_sh_end to _msp_cue_end(msp_sh_cue, msp_sh_label) + msp_sh_delta
            if msp_sh_start < 0 then
                set msp_sh_start to 0
            end
            if msp_sh_end < 0 then
                set msp_sh_end to 0
            end
            if msp_sh_end < msp_sh_start then
                set msp_sh_end to msp_sh_start
            end
            set msp_sh_text to _msp_cue_text(msp_sh_cue, msp_sh_label)
            _msp_safe_text_lines(msp_sh_text, msp_sh_label)
            set msp_sh_settings to _msp_cue_settings(msp_sh_cue, msp_sh_label)
            set msp_sh_index to _msp_cue_index(msp_sh_cue, msp_sh_position)
            append("msp_sh_out", _msp_make_cue(msp_sh_index, msp_sh_start, msp_sh_end, msp_sh_text, msp_sh_settings))
        end
        give back msp_sh_out
    end
    to _msp_within_gap(finish, start, threshold)
        if start <= finish then
            give back yes
        end
        give back start - finish <= threshold
    end
    to _msp_merge_gap(value)
        if value is nothing then
            give back 0
        end
        if is_text(value) then
            give back parse_timestamp(value)
        end
        if not is_number(value) then
            _msp_fail("merge gap must be a number of milliseconds or a timestamp")
        end
        if value < 0 then
            _msp_fail("merge gap must not be negative")
        end
        give back _msp_round(value, "merge gap")
    end
    to _msp_flatten_tracks(cues)
        if length(cues) is 0 then
            give back []
        end
        if not is_list(cues[0]) then
            give back cues
        end
        set msp_ft_out to []
        for each msp_ft_track in cues
            if not is_list(msp_ft_track) then
                _msp_fail("nested cue tracks must all be lists")
            end
            for each msp_ft_cue in msp_ft_track
                append("msp_ft_out", msp_ft_cue)
            end
        end
        give back msp_ft_out
    end
    to merge_cues(cues, gap)
        if not is_list(cues) then
            _msp_fail("cues must be a list")
        end
        set msp_mc_threshold to _msp_merge_gap(gap)
        set msp_mc_source to _msp_flatten_tracks(cues)
        if length(msp_mc_source) is 0 then
            give back []
        end
        set msp_mc_normalized to []
        set msp_mc_position to 0
        for each msp_mc_cue in msp_mc_source
            set msp_mc_position to msp_mc_position + 1
            set msp_mc_label to "cue " + to_text(msp_mc_position)
            set msp_mc_start to _msp_cue_start(msp_mc_cue, msp_mc_label)
            set msp_mc_end to _msp_cue_end(msp_mc_cue, msp_mc_label)
            if msp_mc_end < msp_mc_start then
                _msp_fail(msp_mc_label + " ends before it starts")
            end
            set msp_mc_text to _msp_cue_text(msp_mc_cue, msp_mc_label)
            _msp_safe_text_lines(msp_mc_text, msp_mc_label)
            append("msp_mc_normalized", {index: _msp_cue_index(msp_mc_cue, msp_mc_position), start: msp_mc_start, finish: msp_mc_end, text: msp_mc_text, settings: _msp_cue_settings(msp_mc_cue, msp_mc_label)})
        end
        set msp_mc_sorted to sort(msp_mc_normalized, "start")
        set msp_mc_merged to []
        set msp_mc_last to nothing
        set msp_mc_last_parts to []
        set msp_mc_last_text_length to 0
        for each msp_mc_item in msp_mc_sorted
            if msp_mc_last is nothing then
                set msp_mc_last to {index: msp_mc_item.index, start: msp_mc_item.start, finish: msp_mc_item.finish, settings: msp_mc_item.settings}
                set msp_mc_last_parts to []
                set msp_mc_last_text_length to 0
                if msp_mc_item.text is not "" then
                    append("msp_mc_last_parts", msp_mc_item.text)
                    set msp_mc_last_text_length to length(msp_mc_item.text)
                end
            else if _msp_within_gap(msp_mc_last.finish, msp_mc_item.start, msp_mc_threshold) then
                set msp_mc_new_end to msp_mc_last.finish
                if msp_mc_item.finish > msp_mc_new_end then
                    set msp_mc_new_end to msp_mc_item.finish
                end
                set msp_mc_new_settings to msp_mc_last.settings
                if msp_mc_new_settings is "" then
                    set msp_mc_new_settings to msp_mc_item.settings
                end
                if msp_mc_item.text is not "" then
                    set msp_mc_item_text_length to length(msp_mc_item.text)
                    set msp_mc_text_duplicate to no
                    if msp_mc_item_text_length is msp_mc_last_text_length then
                        if text.join(msp_mc_last_parts, "\n") is msp_mc_item.text then
                            set msp_mc_text_duplicate to yes
                        end
                    end
                    if msp_mc_text_duplicate is no then
                        append("msp_mc_last_parts", msp_mc_item.text)
                        if msp_mc_last_text_length is 0 then
                            set msp_mc_last_text_length to msp_mc_item_text_length
                        else
                            set msp_mc_last_text_length to msp_mc_last_text_length + 1 + msp_mc_item_text_length
                        end
                    end
                end
                set msp_mc_last to {index: msp_mc_last.index, start: msp_mc_last.start, finish: msp_mc_new_end, settings: msp_mc_new_settings}
            else
                append("msp_mc_merged", {index: msp_mc_last.index, start: msp_mc_last.start, finish: msp_mc_last.finish, text: text.join(msp_mc_last_parts, "\n"), settings: msp_mc_last.settings})
                set msp_mc_last to {index: msp_mc_item.index, start: msp_mc_item.start, finish: msp_mc_item.finish, settings: msp_mc_item.settings}
                set msp_mc_last_parts to []
                set msp_mc_last_text_length to 0
                if msp_mc_item.text is not "" then
                    append("msp_mc_last_parts", msp_mc_item.text)
                    set msp_mc_last_text_length to length(msp_mc_item.text)
                end
            end
        end
        if msp_mc_last is not nothing then
            append("msp_mc_merged", {index: msp_mc_last.index, start: msp_mc_last.start, finish: msp_mc_last.finish, text: text.join(msp_mc_last_parts, "\n"), settings: msp_mc_last.settings})
        end
        set msp_mc_out to []
        set msp_mc_ordinal to 0
        for each msp_mc_item in msp_mc_merged
            set msp_mc_ordinal to msp_mc_ordinal + 1
            set msp_mc_merged_label to "merged cue " + to_text(msp_mc_ordinal)
            _msp_safe_text_lines(msp_mc_item.text, msp_mc_merged_label)
            append("msp_mc_out", _msp_make_cue(msp_mc_ordinal, msp_mc_item.start, msp_mc_item.finish, msp_mc_item.text, msp_mc_item.settings))
        end
        give back msp_mc_out
    end
    export parse_srt, format_srt, shift_timing, merge_cues, parse_timestamp, format_timestamp
end
