module media_audio_resample
    constant MAR_PI to 3.141592653589793
    constant MAR_DEFAULT_ZERO_CROSSINGS to 8
    constant MAR_MIN_RATE to 0.000000001
    constant MAR_MAX_RATE to 10000000
    constant MAR_MAX_CHANNELS to 256
    constant MAR_MAX_KERNEL_RADIUS to 128
    constant MAR_MAX_OUTPUT to 1000000
    constant MAR_MAX_SINC_WORK to 50000000
    constant MAR_MAX_SAMPLE_MAGNITUDE to 1e300
    to _mar_fail(reason)
        assert(no, "media_audio_resample: " + reason)
        give back nothing
    end
    to _mar_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _mar_is_whole(value)
        if not _mar_is_finite(value) then
            give back no
        end
        give back value is math.floor(value)
    end
    to _mar_min(first, second)
        if first < second then
            give back first
        end
        give back second
    end
    to _mar_rate(value, label)
        if not _mar_is_finite(value) then
            _mar_fail(label + " must be a positive number")
        end
        if value <= 0 then
            _mar_fail(label + " must be a positive number")
        end
        if value < MAR_MIN_RATE then
            _mar_fail(label + " must be at least " + to_text(MAR_MIN_RATE))
        end
        if value > MAR_MAX_RATE then
            _mar_fail(label + " must be at most " + to_text(MAR_MAX_RATE))
        end
        give back value
    end
    to _mar_count(value, label)
        if not _mar_is_finite(value) then
            _mar_fail(label + " must be a positive whole number")
        end
        if not _mar_is_whole(value) then
            _mar_fail(label + " must be a positive whole number")
        end
        if value < 1 then
            _mar_fail(label + " must be a positive whole number")
        end
        give back value
    end
    to _mar_bounded_count(value, label, maximum)
        set mar_bc_value to _mar_count(value, label)
        if mar_bc_value > maximum then
            _mar_fail(label + " must be at most " + to_text(maximum))
        end
        give back mar_bc_value
    end
    to _mar_samples(value, label)
        if not is_list(value) then
            _mar_fail(label + " must be a list")
        end
        set mar_s_out to []
        for each mar_s_item in value
            if not _mar_is_finite(mar_s_item) then
                _mar_fail(label + " must contain only numbers")
            end
            if math.abs(mar_s_item) > MAR_MAX_SAMPLE_MAGNITUDE then
                _mar_fail(label + " must contain samples with magnitude at most " + to_text(MAR_MAX_SAMPLE_MAGNITUDE))
            end
            set mar_s_out to push(mar_s_out, mar_s_item)
        end
        give back mar_s_out
    end
    to _mar_copy(samples)
        give back _mar_samples(samples, "samples")
    end
    to _mar_is_frames(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        for each mar_if_item in value
            if not is_list(mar_if_item) then
                give back no
            end
        end
        give back yes
    end
    to _mar_frame_width_hint(frames, label)
        if not _mar_is_frames(frames) then
            _mar_fail(label + " must be a non-empty list of frames")
        end
        set mar_fwh_width to length(frames[0])
        if mar_fwh_width < 1 then
            _mar_fail(label + " must contain non-empty frames")
        end
        if mar_fwh_width > MAR_MAX_CHANNELS then
            _mar_fail(label + " must use at most " + to_text(MAR_MAX_CHANNELS) + " channels")
        end
        give back mar_fwh_width
    end
    to _mar_frame_width(frames, label)
        set mar_fw_width to _mar_frame_width_hint(frames, label)
        for each mar_fw_frame in frames
            if length(mar_fw_frame) is not mar_fw_width then
                _mar_fail(label + " must use frames of equal width")
            end
        end
        for each mar_fw_frame_checked in frames
            _mar_samples(mar_fw_frame_checked, label)
        end
        give back mar_fw_width
    end
    to _mar_output_length(count, source_rate, target_rate)
        if not _mar_is_finite(count) then
            _mar_fail("count must be a non-negative whole number")
        end
        if not _mar_is_whole(count) then
            _mar_fail("count must be a non-negative whole number")
        end
        if count < 0 then
            _mar_fail("count must be a non-negative whole number")
        end
        set mar_ol_source to _mar_rate(source_rate, "source_rate")
        set mar_ol_target to _mar_rate(target_rate, "target_rate")
        if count is 0 then
            give back 0
        end
        if mar_ol_source is mar_ol_target then
            if count > MAR_MAX_OUTPUT then
                _mar_fail("output length must be at most " + to_text(MAR_MAX_OUTPUT) + " samples")
            end
            give back count
        end
        set mar_ol_scaled to count * mar_ol_target / mar_ol_source
        if not _mar_is_finite(mar_ol_scaled) then
            _mar_fail("output length must be at most " + to_text(MAR_MAX_OUTPUT) + " samples")
        end
        set mar_ol_value to math.round(mar_ol_scaled)
        if not _mar_is_finite(mar_ol_value) then
            _mar_fail("output length must be at most " + to_text(MAR_MAX_OUTPUT) + " samples")
        end
        if mar_ol_value > MAR_MAX_OUTPUT then
            _mar_fail("output length must be at most " + to_text(MAR_MAX_OUTPUT) + " samples")
        end
        if mar_ol_value < 1 then
            give back 1
        end
        give back mar_ol_value
    end
    to _mar_check_total_output(count, width, source_rate, target_rate)
        set mar_ct_width to _mar_bounded_count(width, "width", MAR_MAX_CHANNELS)
        set mar_ct_out_count to _mar_output_length(count, source_rate, target_rate)
        if mar_ct_out_count > 0 then
            if mar_ct_width * mar_ct_out_count > MAR_MAX_OUTPUT then
                _mar_fail("output must contain at most " + to_text(MAR_MAX_OUTPUT) + " samples")
            end
        end
        give back mar_ct_out_count
    end
    to _mar_check_sinc_work(out_count, radius, width)
        if not _mar_is_finite(out_count) then
            _mar_fail("sinc work output count must be a non-negative whole number")
        end
        if not _mar_is_whole(out_count) then
            _mar_fail("sinc work output count must be a non-negative whole number")
        end
        if out_count < 0 then
            _mar_fail("sinc work output count must be a non-negative whole number")
        end
        set mar_csw_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        set mar_csw_width to _mar_bounded_count(width, "width", MAR_MAX_CHANNELS)
        if out_count * mar_csw_width * (2 * mar_csw_radius) > MAR_MAX_SINC_WORK then
            _mar_fail("sinc kernel work must be at most " + to_text(MAR_MAX_SINC_WORK) + " sample taps")
        end
        give back nothing
    end
    to _mar_resample_linear_mono_raw(input, source_rate, target_rate)
        _mar_samples(input, "input")
        _mar_rate(source_rate, "source_rate")
        _mar_rate(target_rate, "target_rate")
        set mar_rl_count to length(input)
        if mar_rl_count is 0 then
            give back []
        end
        set mar_rl_out_count to _mar_output_length(mar_rl_count, source_rate, target_rate)
        if source_rate is target_rate then
            give back _mar_copy(input)
        end
        set mar_rl_out to []
        set mar_rl_index to 0
        while mar_rl_index < mar_rl_out_count
            set mar_rl_position to mar_rl_index * source_rate / target_rate
            set mar_rl_left to math.floor(mar_rl_position)
            if mar_rl_left > mar_rl_count - 1 then
                set mar_rl_left to mar_rl_count - 1
            end
            if mar_rl_left < 0 then
                set mar_rl_left to 0
            end
            set mar_rl_right to mar_rl_left + 1
            if mar_rl_right > mar_rl_count - 1 then
                set mar_rl_right to mar_rl_count - 1
            end
            set mar_rl_fraction to mar_rl_position - mar_rl_left
            if mar_rl_fraction < 0 then
                set mar_rl_fraction to 0
            end
            if mar_rl_fraction > 1 then
                set mar_rl_fraction to 1
            end
            set mar_rl_value to input[mar_rl_left] * (1 - mar_rl_fraction) + input[mar_rl_right] * mar_rl_fraction
            set mar_rl_out to push(mar_rl_out, mar_rl_value)
            set mar_rl_index to mar_rl_index + 1
        end
        give back mar_rl_out
    end
    to _mar_resample_linear_mono(input, source_rate, target_rate)
        set mar_rlm_input to _mar_samples(input, "input")
        set mar_rlm_source to _mar_rate(source_rate, "source_rate")
        set mar_rlm_target to _mar_rate(target_rate, "target_rate")
        give back _mar_resample_linear_mono_raw(mar_rlm_input, mar_rlm_source, mar_rlm_target)
    end
    to resample_linear(samples, source_rate, target_rate)
        set mar_rl_source to _mar_rate(source_rate, "source_rate")
        set mar_rl_target to _mar_rate(target_rate, "target_rate")
        if _mar_is_frames(samples) then
            set mar_rl_width to _mar_frame_width_hint(samples, "samples")
            set mar_rl_total_out to _mar_check_total_output(length(samples), mar_rl_width, mar_rl_source, mar_rl_target)
            set mar_rl_width to _mar_frame_width(samples, "samples")
            set mar_rl_channel_outputs to []
            set mar_rl_channel to 0
            while mar_rl_channel < mar_rl_width
                set mar_rl_channel_samples to []
                for each mar_rl_source_frame in samples
                    set mar_rl_channel_samples to push(mar_rl_channel_samples, mar_rl_source_frame[mar_rl_channel])
                end
                set mar_rl_channel_outputs to push(mar_rl_channel_outputs, _mar_resample_linear_mono_raw(mar_rl_channel_samples, mar_rl_source, mar_rl_target))
                set mar_rl_channel to mar_rl_channel + 1
            end
            set mar_rl_frames to []
            set mar_rl_frame_index to 0
            while mar_rl_frame_index < mar_rl_total_out
                set mar_rl_frame to []
                for each mar_rl_channel_output in mar_rl_channel_outputs
                    set mar_rl_frame to push(mar_rl_frame, mar_rl_channel_output[mar_rl_frame_index])
                end
                set mar_rl_frames to push(mar_rl_frames, mar_rl_frame)
                set mar_rl_frame_index to mar_rl_frame_index + 1
            end
            give back mar_rl_frames
        end
        give back _mar_resample_linear_mono_raw(_mar_samples(samples, "samples"), mar_rl_source, mar_rl_target)
    end
    to _mar_sinc(value)
        if not _mar_is_finite(value) then
            _mar_fail("sinc argument must be a finite number")
        end
        if value is 0 then
            give back 1
        end
        set mar_sc_angle to MAR_PI * value
        give back math.sin(mar_sc_angle) / mar_sc_angle
    end
    to _mar_sinc_window(distance, radius)
        if not _mar_is_finite(distance) then
            _mar_fail("sinc distance must be a finite number")
        end
        set mar_sw_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        set mar_sw_ratio to math.abs(distance) / mar_sw_radius
        if mar_sw_ratio >= 1 then
            give back 0
        end
        give back 0.5 + 0.5 * math.cos(MAR_PI * mar_sw_ratio)
    end
    to _mar_resample_sinc_mono_raw(input, source_rate, target_rate, radius)
        _mar_samples(input, "input")
        _mar_rate(source_rate, "source_rate")
        _mar_rate(target_rate, "target_rate")
        set mar_rsr_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        set mar_rs_count to length(input)
        if mar_rs_count is 0 then
            give back []
        end
        set mar_rs_out_count to _mar_output_length(mar_rs_count, source_rate, target_rate)
        if source_rate is target_rate then
            give back _mar_copy(input)
        end
        _mar_check_sinc_work(mar_rs_out_count, mar_rsr_radius, 1)
        set mar_rs_cutoff to _mar_min(1, target_rate / source_rate)
        set mar_rs_out to []
        set mar_rs_index to 0
        while mar_rs_index < mar_rs_out_count
            set mar_rs_position to mar_rs_index * source_rate / target_rate
            set mar_rs_center to math.floor(mar_rs_position)
            set mar_rs_sum to 0
            set mar_rs_weights to 0
            set mar_rs_offset to 0 - mar_rsr_radius + 1
            while mar_rs_offset <= mar_rsr_radius
                set mar_rs_source_index to mar_rs_center + mar_rs_offset
                if mar_rs_source_index >= 0 and mar_rs_source_index < mar_rs_count then
                    set mar_rs_distance to mar_rs_position - mar_rs_source_index
                    set mar_rs_window to _mar_sinc_window(mar_rs_distance, mar_rsr_radius)
                    if mar_rs_window > 0 then
                        set mar_rs_weight to _mar_sinc(mar_rs_distance * mar_rs_cutoff) * mar_rs_window
                        set mar_rs_sum to mar_rs_sum + input[mar_rs_source_index] * mar_rs_weight
                        set mar_rs_weights to mar_rs_weights + mar_rs_weight
                    end
                end
                set mar_rs_offset to mar_rs_offset + 1
            end
            if math.abs(mar_rs_weights) < 0.000000000001 then
                set mar_rs_fallback to math.round(mar_rs_position)
                if mar_rs_fallback < 0 then
                    set mar_rs_fallback to 0
                end
                if mar_rs_fallback > mar_rs_count - 1 then
                    set mar_rs_fallback to mar_rs_count - 1
                end
                set mar_rs_out to push(mar_rs_out, input[mar_rs_fallback])
            else
                set mar_rs_out to push(mar_rs_out, mar_rs_sum / mar_rs_weights)
            end
            set mar_rs_index to mar_rs_index + 1
        end
        give back mar_rs_out
    end
    to _mar_resample_sinc_mono(input, source_rate, target_rate, radius)
        set mar_rsm_input to _mar_samples(input, "input")
        set mar_rsm_source to _mar_rate(source_rate, "source_rate")
        set mar_rsm_target to _mar_rate(target_rate, "target_rate")
        set mar_rsm_radius to MAR_DEFAULT_ZERO_CROSSINGS
        if radius is not nothing then
            set mar_rsm_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        end
        give back _mar_resample_sinc_mono_raw(mar_rsm_input, mar_rsm_source, mar_rsm_target, mar_rsm_radius)
    end
    to resample_sinc(samples, source_rate, target_rate, zero_crossings)
        set mar_rs_source to _mar_rate(source_rate, "source_rate")
        set mar_rs_target to _mar_rate(target_rate, "target_rate")
        set mar_rs_radius to MAR_DEFAULT_ZERO_CROSSINGS
        if zero_crossings is not nothing then
            set mar_rs_radius to _mar_bounded_count(zero_crossings, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        end
        if _mar_is_frames(samples) then
            set mar_rs_width to _mar_frame_width_hint(samples, "samples")
            set mar_rs_total_out to _mar_check_total_output(length(samples), mar_rs_width, mar_rs_source, mar_rs_target)
            if mar_rs_source is not mar_rs_target then
                _mar_check_sinc_work(mar_rs_total_out, mar_rs_radius, mar_rs_width)
            end
            set mar_rs_width to _mar_frame_width(samples, "samples")
            set mar_rs_channel_outputs to []
            set mar_rs_channel to 0
            while mar_rs_channel < mar_rs_width
                set mar_rs_channel_samples to []
                for each mar_rs_source_frame in samples
                    set mar_rs_channel_samples to push(mar_rs_channel_samples, mar_rs_source_frame[mar_rs_channel])
                end
                set mar_rs_channel_outputs to push(mar_rs_channel_outputs, _mar_resample_sinc_mono_raw(mar_rs_channel_samples, mar_rs_source, mar_rs_target, mar_rs_radius))
                set mar_rs_channel to mar_rs_channel + 1
            end
            set mar_rs_frames to []
            set mar_rs_frame_index to 0
            while mar_rs_frame_index < mar_rs_total_out
                set mar_rs_frame to []
                for each mar_rs_channel_output in mar_rs_channel_outputs
                    set mar_rs_frame to push(mar_rs_frame, mar_rs_channel_output[mar_rs_frame_index])
                end
                set mar_rs_frames to push(mar_rs_frames, mar_rs_frame)
                set mar_rs_frame_index to mar_rs_frame_index + 1
            end
            give back mar_rs_frames
        end
        give back _mar_resample_sinc_mono_raw(_mar_samples(samples, "samples"), mar_rs_source, mar_rs_target, mar_rs_radius)
    end
    to _mar_convert_frame_raw(frame, target_channels)
        if not is_list(frame) then
            _mar_fail("frame must be a list")
        end
        set mar_cf_source to length(frame)
        if mar_cf_source is 0 then
            _mar_fail("frame must contain at least one sample")
        end
        set mar_cf_target to _mar_bounded_count(target_channels, "target_channels", MAR_MAX_CHANNELS)
        if mar_cf_source > MAR_MAX_CHANNELS then
            _mar_fail("frame must use at most " + to_text(MAR_MAX_CHANNELS) + " channels")
        end
        set mar_cf_values to _mar_samples(frame, "frame")
        set mar_cf_out to []
        if mar_cf_target is mar_cf_source then
            for each mar_cf_item in mar_cf_values
                set mar_cf_out to push(mar_cf_out, mar_cf_item)
            end
            give back mar_cf_out
        end
        if mar_cf_source is 1 then
            set mar_cf_index to 0
            while mar_cf_index < mar_cf_target
                set mar_cf_out to push(mar_cf_out, mar_cf_values[0])
                set mar_cf_index to mar_cf_index + 1
            end
            give back mar_cf_out
        end
        if mar_cf_target is 1 then
            set mar_cf_total to 0
            for each mar_cf_item in mar_cf_values
                set mar_cf_total to mar_cf_total + mar_cf_item
            end
            give back [mar_cf_total / mar_cf_source]
        end
        if mar_cf_target > mar_cf_source then
            set mar_cf_index to 0
            while mar_cf_index < mar_cf_target
                set mar_cf_out to push(mar_cf_out, mar_cf_values[mar_cf_index % mar_cf_source])
                set mar_cf_index to mar_cf_index + 1
            end
            give back mar_cf_out
        end
        set mar_cf_index to 0
        while mar_cf_index < mar_cf_target
            set mar_cf_start to math.floor(mar_cf_index * mar_cf_source / mar_cf_target)
            set mar_cf_end to math.floor((mar_cf_index + 1) * mar_cf_source / mar_cf_target)
            if mar_cf_end <= mar_cf_start then
                set mar_cf_end to mar_cf_start + 1
            end
            set mar_cf_total to 0
            set mar_cf_position to mar_cf_start
            while mar_cf_position < mar_cf_end
                set mar_cf_total to mar_cf_total + mar_cf_values[mar_cf_position]
                set mar_cf_position to mar_cf_position + 1
            end
            set mar_cf_out to push(mar_cf_out, mar_cf_total / (mar_cf_end - mar_cf_start))
            set mar_cf_index to mar_cf_index + 1
        end
        give back mar_cf_out
    end
    to _mar_convert_frame(frame, target_channels)
        give back _mar_convert_frame_raw(frame, target_channels)
    end
    to convert_channels(samples, from_channels, to_channels)
        set mar_cc_source to _mar_bounded_count(from_channels, "from_channels", MAR_MAX_CHANNELS)
        set mar_cc_target to _mar_bounded_count(to_channels, "to_channels", MAR_MAX_CHANNELS)
        set mar_cc_limit to MAR_MAX_OUTPUT / mar_cc_target
        if _mar_is_frames(samples) then
            if length(samples) > mar_cc_limit then
                _mar_fail("output must contain at most " + to_text(MAR_MAX_OUTPUT) + " samples")
            end
            set mar_cc_out to []
            for each mar_cc_frame in samples
                if length(mar_cc_frame) is not mar_cc_source then
                    _mar_fail("each frame must contain from_channels samples")
                end
                set mar_cc_values to _mar_samples(mar_cc_frame, "each frame")
                set mar_cc_out to push(mar_cc_out, _mar_convert_frame_raw(mar_cc_values, mar_cc_target))
            end
            give back mar_cc_out
        end
        set mar_cc_values to _mar_samples(samples, "samples")
        if length(mar_cc_values) % mar_cc_source is not 0 then
            _mar_fail("samples length must be a multiple of from_channels")
        end
        if length(mar_cc_values) / mar_cc_source > mar_cc_limit then
            _mar_fail("output must contain at most " + to_text(MAR_MAX_OUTPUT) + " samples")
        end
        set mar_cc_out to []
        set mar_cc_index to 0
        while mar_cc_index < length(mar_cc_values)
            set mar_cc_frame to []
            set mar_cc_offset to 0
            while mar_cc_offset < mar_cc_source
                set mar_cc_frame to push(mar_cc_frame, mar_cc_values[mar_cc_index + mar_cc_offset])
                set mar_cc_offset to mar_cc_offset + 1
            end
            set mar_cc_converted to _mar_convert_frame_raw(mar_cc_frame, mar_cc_target)
            for each mar_cc_item in mar_cc_converted
                set mar_cc_out to push(mar_cc_out, mar_cc_item)
            end
            set mar_cc_index to mar_cc_index + mar_cc_source
        end
        give back mar_cc_out
    end
    to _mar_frame_count(samples, channels)
        set mar_fc_channels to _mar_bounded_count(channels, "channels", MAR_MAX_CHANNELS)
        if _mar_is_frames(samples) then
            for each mar_fc_frame in samples
                if length(mar_fc_frame) is not mar_fc_channels then
                    _mar_fail("each frame must contain channels samples")
                end
            end
            for each mar_fc_frame_checked in samples
                _mar_samples(mar_fc_frame_checked, "each frame")
            end
            give back length(samples)
        end
        set mar_fc_values to _mar_samples(samples, "samples")
        if length(mar_fc_values) % mar_fc_channels is not 0 then
            _mar_fail("samples length must be a multiple of channels")
        end
        give back length(mar_fc_values) / mar_fc_channels
    end
    to audio_duration(samples, sample_rate, channels)
        set mar_ad_rate to _mar_rate(sample_rate, "sample_rate")
        set mar_ad_channels to 1
        if channels is not nothing then
            set mar_ad_channels to _mar_bounded_count(channels, "channels", MAR_MAX_CHANNELS)
        else if _mar_is_frames(samples) then
            if length(samples) > 0 then
                set mar_ad_channels to _mar_bounded_count(length(samples[0]), "channels", MAR_MAX_CHANNELS)
            end
        end
        give back _mar_frame_count(samples, mar_ad_channels) / mar_ad_rate
    end
    export all
end
