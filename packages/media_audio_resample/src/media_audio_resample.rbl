module media_audio_resample
    constant MAR_PI to 3.141592653589793
    constant MAR_DEFAULT_ZERO_CROSSINGS to 8
    constant MAR_MIN_RATE to 0.000000001
    constant MAR_MAX_RATE to 10000000
    constant MAR_MAX_CHANNELS to 256
    constant MAR_MAX_KERNEL_RADIUS to 128
    constant MAR_MAX_OUTPUT to 1000000
    constant MAR_MAX_INPUT to 1000000
    constant MAR_MAX_SINC_WORK to 50000000
    constant MAR_SINC_TAP_COST to 2
    constant MAR_MAX_SINC_TRIG_OPS to 100000000
    constant MAR_MAX_SAMPLE_MAGNITUDE to 1e300
    constant MAR_MAX_OUTPUT_MAGNITUDE to 1e306
    constant MAR_MAX_LABEL_LENGTH to 32
    to _mar_fail(reason)
        set mar_f_message to "media_audio_resample: " + to_text(reason)
        assert(no, mar_f_message)
        // SECURITY DEPENDENCY: this helper must never return normally, even
        // when assertions are compiled out or a future build changes numeric
        // error handling. The final statement deliberately performs an
        // out-of-bounds list read, which is an unconditional runtime trap in
        // the Redblue VM: it is not a numeric operation, so no IEEE
        // Infinity/NaN mode can turn it into a normal return and let
        // validation fall through as a no-op. Any replacement fail path must
        // preserve an unconditional non-numeric trap and keep the
        // "_mar_fail always raises" regression test passing.
        set mar_f_empty to []
        give back mar_f_empty[0]
    end
    to _mar_label(label)
        // Only short, plain identifier-style labels matching [A-Za-z0-9_ -]
        // are echoed into error messages. Rejecting every other code point
        // blocks message delimiters, C0/C1 controls, DEL, ANSI escapes, and
        // Unicode bidi/format characters from reaching runtime error text.
        if not is_text(label) then
            give back "value"
        end
        if length(label) is 0 then
            give back "value"
        end
        if length(label) > MAR_MAX_LABEL_LENGTH then
            give back "value"
        end
        if text.contains(label, "media_audio_resample") then
            give back "value"
        end
        if not regex.is_match(label, "\\A[A-Za-z0-9_ -]+\\z") then
            give back "value"
        end
        give back label
    end
    to _mar_layout(value)
        if not is_list(value) then
            give back "invalid"
        end
        if length(value) > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        set mar_ly_has_list to no
        set mar_ly_has_scalar to no
        for each mar_ly_item in value
            if is_list(mar_ly_item) then
                set mar_ly_has_list to yes
            else
                set mar_ly_has_scalar to yes
            end
        end
        if mar_ly_has_list and mar_ly_has_scalar then
            give back "mixed"
        end
        if mar_ly_has_list then
            give back "frames"
        end
        give back "flat"
    end
    to _mar_check_layout(value, label)
        set label to _mar_label(label)
        set mar_cl_layout to _mar_layout(value)
        if mar_cl_layout is "invalid" then
            _mar_fail(label + " must be a list")
        end
        if mar_cl_layout is "mixed" then
            _mar_fail(label + " must not mix frames and flat samples")
        end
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
    to _mar_priv_check_output(values, label)
        set label to _mar_label(label)
        if not is_list(values) then
            _mar_fail(label + " must be a list")
        end
        if length(values) > MAR_MAX_OUTPUT then
            _mar_fail(label + " must contain at most " + to_text(MAR_MAX_OUTPUT) + " samples")
        end
        for each mar_pco_item in values
            if not _mar_is_finite(mar_pco_item) then
                _mar_fail(label + " produced a non-finite sample")
            end
            if math.abs(mar_pco_item) > MAR_MAX_OUTPUT_MAGNITUDE then
                _mar_fail(label + " produced a sample above the output magnitude cap")
            end
        end
        give back nothing
    end
    to _mar_min(first, second)
        if not _mar_is_finite(first) then
            _mar_fail("min arguments must be finite numbers")
        end
        if not _mar_is_finite(second) then
            _mar_fail("min arguments must be finite numbers")
        end
        if first < second then
            give back first
        end
        give back second
    end
    to _mar_rate(value, label)
        set label to _mar_label(label)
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
        set label to _mar_label(label)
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
        set label to _mar_label(label)
        if not _mar_is_finite(value) then
            _mar_fail(label + " must be a positive whole number")
        end
        if not _mar_is_whole(value) then
            _mar_fail(label + " must be a positive whole number")
        end
        if value < 1 then
            _mar_fail(label + " must be a positive whole number")
        end
        set mar_bc_maximum to _mar_count(maximum, "maximum")
        if mar_bc_maximum > MAR_MAX_CHANNELS then
            _mar_fail("maximum must be at most " + to_text(MAR_MAX_CHANNELS))
        end
        if value > mar_bc_maximum then
            _mar_fail(label + " must be at most " + to_text(mar_bc_maximum))
        end
        give back value
    end
    // MAR_MAX_SAMPLE_MAGNITUDE (1e300) is an explicit input cap, not just a
    // finiteness check: it leaves over seven orders of magnitude of headroom
    // below MAR_MAX_OUTPUT_MAGNITUDE (1e306) and the IEEE-754 finite ceiling
    // for weight sums (at most 2*radius+1 taps), linear interpolation, and
    // channel averaging, so valid arithmetic cannot overflow into Inf/NaN.
    to _mar_validate_samples(value, label)
        set label to _mar_label(label)
        if not is_list(value) then
            _mar_fail(label + " must be a list")
        end
        if length(value) > MAR_MAX_INPUT then
            _mar_fail(label + " must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        for each mar_vs_item in value
            if not _mar_is_finite(mar_vs_item) then
                _mar_fail(label + " must contain only numbers")
            end
            if math.abs(mar_vs_item) > MAR_MAX_SAMPLE_MAGNITUDE then
                _mar_fail(label + " must contain samples with magnitude at most " + to_text(MAR_MAX_SAMPLE_MAGNITUDE))
            end
        end
        give back nothing
    end
    to _mar_priv_clone_labeled(value, label)
        set label to _mar_label(label)
        if not is_list(value) then
            _mar_fail(label + " must be a list")
        end
        if length(value) > MAR_MAX_INPUT then
            _mar_fail(label + " must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        set mar_pcl_out to []
        for each mar_pcl_item in value
            if not _mar_is_finite(mar_pcl_item) then
                _mar_fail(label + " must contain only numbers")
            end
            if math.abs(mar_pcl_item) > MAR_MAX_SAMPLE_MAGNITUDE then
                _mar_fail(label + " must contain samples with magnitude at most " + to_text(MAR_MAX_SAMPLE_MAGNITUDE))
            end
            set mar_pcl_out to push(mar_pcl_out, mar_pcl_item)
        end
        give back mar_pcl_out
    end
    to _mar_priv_clone(value)
        give back _mar_priv_clone_labeled(value, "value")
    end
    to _mar_samples(value, label)
        give back _mar_priv_clone_labeled(value, label)
    end
    to _mar_clone_samples(value, validated)
        // The caller-supplied bypass flag is intentionally ignored: every
        // exported helper validates its own inputs.
        give back _mar_samples(value, "samples")
    end
    to _mar_copy(samples)
        give back _mar_samples(samples, "samples")
    end
    to _mar_is_frames(value)
        if not is_list(value) then
            give back no
        end
        if length(value) > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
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
        set label to _mar_label(label)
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
    to _mar_priv_check_frame_columns(frames, width, label)
        set label to _mar_label(label)
        if not is_list(frames) then
            _mar_fail(label + " must be a non-empty list of frames")
        end
        if length(frames) is 0 then
            _mar_fail(label + " must be a non-empty list of frames")
        end
        if length(frames) > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        set mar_pfc_width to _mar_bounded_count(width, "width", MAR_MAX_CHANNELS)
        if length(frames) * mar_pfc_width > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        for each mar_pfc_frame in frames
            if not is_list(mar_pfc_frame) then
                _mar_fail(label + " must be a non-empty list of frames")
            end
            if length(mar_pfc_frame) is not mar_pfc_width then
                _mar_fail(label + " must use frames of equal width")
            end
        end
        for each mar_pfc_frame_checked in frames
            _mar_validate_samples(mar_pfc_frame_checked, label)
        end
        give back mar_pfc_width
    end
    to _mar_check_frame_columns(frames, width, label, validated)
        // Ignore the caller-controlled bypass flag and always validate.
        set label to _mar_label(label)
        if not _mar_is_frames(frames) then
            _mar_fail(label + " must be a non-empty list of frames")
        end
        set mar_cfc_width to _mar_bounded_count(width, "width", MAR_MAX_CHANNELS)
        give back _mar_priv_check_frame_columns(frames, mar_cfc_width, label)
    end
    to _mar_frame_width(frames, label)
        set label to _mar_label(label)
        set mar_fw_width to _mar_frame_width_hint(frames, label)
        give back _mar_priv_check_frame_columns(frames, mar_fw_width, label)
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
        if count > 1e30 then
            _mar_fail("output length must be at most " + to_text(MAR_MAX_OUTPUT) + " samples")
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
    to _mar_check_sinc_trig_ops(work, tap_cost)
        if not _mar_is_finite(work) then
            _mar_fail("sinc work must be a non-negative whole number")
        end
        if not _mar_is_whole(work) then
            _mar_fail("sinc work must be a non-negative whole number")
        end
        if work < 0 then
            _mar_fail("sinc work must be a non-negative whole number")
        end
        set mar_cto_cost to _mar_bounded_count(tap_cost, "tap_cost", MAR_MAX_CHANNELS)
        set mar_cto_trig to work * mar_cto_cost
        if not _mar_is_finite(mar_cto_trig) then
            _mar_fail("sinc kernel work must be at most " + to_text(MAR_MAX_SINC_TRIG_OPS) + " transcendental operations")
        end
        if mar_cto_trig > MAR_MAX_SINC_TRIG_OPS then
            _mar_fail("sinc kernel work must be at most " + to_text(MAR_MAX_SINC_TRIG_OPS) + " transcendental operations")
        end
        give back nothing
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
        if out_count > MAR_MAX_SINC_WORK then
            _mar_fail("sinc kernel work must be at most " + to_text(MAR_MAX_SINC_WORK) + " sample taps")
        end
        set mar_csw_span to mar_csw_width * 2 * mar_csw_radius
        // Exact integer multiply-and-compare instead of floating division so
        // the 50000000 boundary does not depend on division rounding. The
        // upper bound on out_count above keeps the product finite and exact.
        set mar_csw_work to out_count * mar_csw_span
        if mar_csw_work > MAR_MAX_SINC_WORK then
            _mar_fail("sinc kernel work must be at most " + to_text(MAR_MAX_SINC_WORK) + " sample taps")
        end
        // Each tap evaluates one sine and one cosine, so bound the implied
        // transcendental work as well instead of counting only taps.
        _mar_check_sinc_trig_ops(mar_csw_work, MAR_SINC_TAP_COST)
        give back nothing
    end
    to _mar_check_input_samples(count, width)
        if not _mar_is_finite(count) then
            _mar_fail("input sample count must be a non-negative whole number")
        end
        if not _mar_is_whole(count) then
            _mar_fail("input sample count must be a non-negative whole number")
        end
        if count < 0 then
            _mar_fail("input sample count must be a non-negative whole number")
        end
        if count > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        set mar_cis_width to _mar_bounded_count(width, "width", MAR_MAX_CHANNELS)
        set mar_cis_total to count * mar_cis_width
        if mar_cis_total > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        give back nothing
    end
    to _mar_priv_linear_core(input, source_rate, target_rate, output_count)
        set mar_plc_source to _mar_rate(source_rate, "source_rate")
        set mar_plc_target to _mar_rate(target_rate, "target_rate")
        if not is_list(input) then
            _mar_fail("input must be a list")
        end
        if not _mar_is_finite(output_count) then
            _mar_fail("output_count must be a non-negative whole number")
        end
        if not _mar_is_whole(output_count) then
            _mar_fail("output_count must be a non-negative whole number")
        end
        if output_count < 0 then
            _mar_fail("output_count must be a non-negative whole number")
        end
        if output_count > MAR_MAX_OUTPUT then
            _mar_fail("output_count must be at most " + to_text(MAR_MAX_OUTPUT))
        end
        _mar_check_input_samples(length(input), 1)
        if length(input) is 0 then
            if output_count is not 0 then
                _mar_fail("output count must match input length and rates")
            end
            give back []
        end
        set mar_plc_requested to _mar_output_length(length(input), mar_plc_source, mar_plc_target)
        if output_count is not mar_plc_requested then
            _mar_fail("output count must match input length and rates")
        end
        _mar_validate_samples(input, "input")
        if mar_plc_source is mar_plc_target then
            set mar_plc_same to _mar_priv_clone(input)
            _mar_priv_check_output(mar_plc_same, "resample_linear")
            give back mar_plc_same
        end
        set mar_plc_count to length(input)
        set mar_plc_out to []
        set mar_plc_index to 0
        while mar_plc_index < mar_plc_requested
            set mar_plc_position to mar_plc_index * mar_plc_source / mar_plc_target
            set mar_plc_left to math.floor(mar_plc_position)
            if mar_plc_left > mar_plc_count - 1 then
                set mar_plc_left to mar_plc_count - 1
            end
            if mar_plc_left < 0 then
                set mar_plc_left to 0
            end
            set mar_plc_right to mar_plc_left + 1
            if mar_plc_right > mar_plc_count - 1 then
                set mar_plc_right to mar_plc_count - 1
            end
            set mar_plc_fraction to mar_plc_position - mar_plc_left
            if mar_plc_fraction < 0 then
                set mar_plc_fraction to 0
            end
            if mar_plc_fraction > 1 then
                set mar_plc_fraction to 1
            end
            set mar_plc_value to input[mar_plc_left] * (1 - mar_plc_fraction) + input[mar_plc_right] * mar_plc_fraction
            set mar_plc_out to push(mar_plc_out, mar_plc_value)
            set mar_plc_index to mar_plc_index + 1
        end
        _mar_priv_check_output(mar_plc_out, "resample_linear")
        give back mar_plc_out
    end
    to _mar_resample_linear_mono_core(input, source_rate, target_rate, output_count, validated)
        // Ignore any caller-supplied bypass flag: revalidate every argument.
        set mar_rlc_source to _mar_rate(source_rate, "source_rate")
        set mar_rlc_target to _mar_rate(target_rate, "target_rate")
        if not is_list(input) then
            _mar_fail("input must be a list")
        end
        _mar_check_input_samples(length(input), 1)
        set mar_rlc_expected to _mar_output_length(length(input), mar_rlc_source, mar_rlc_target)
        if not _mar_is_whole(output_count) or output_count is not mar_rlc_expected then
            _mar_fail("output count must match input length and rates")
        end
        _mar_validate_samples(input, "input")
        give back _mar_priv_linear_core(input, mar_rlc_source, mar_rlc_target, mar_rlc_expected)
    end
    to _mar_resample_linear_mono_raw(input, source_rate, target_rate)
        set mar_rlr_source to _mar_rate(source_rate, "source_rate")
        set mar_rlr_target to _mar_rate(target_rate, "target_rate")
        if not is_list(input) then
            _mar_fail("input must be a list")
        end
        set mar_rlr_count to length(input)
        if mar_rlr_count is 0 then
            give back []
        end
        set mar_rlr_out_count to _mar_output_length(mar_rlr_count, mar_rlr_source, mar_rlr_target)
        _mar_check_input_samples(mar_rlr_count, 1)
        _mar_check_layout(input, "input")
        _mar_validate_samples(input, "input")
        give back _mar_priv_linear_core(input, mar_rlr_source, mar_rlr_target, mar_rlr_out_count)
    end
    to _mar_resample_linear_mono(input, source_rate, target_rate)
        give back _mar_resample_linear_mono_raw(input, source_rate, target_rate)
    end
    to resample_linear(samples, source_rate, target_rate)
        set mar_rl_source to _mar_rate(source_rate, "source_rate")
        set mar_rl_target to _mar_rate(target_rate, "target_rate")
        if is_list(samples) then
            if length(samples) > MAR_MAX_INPUT then
                // Reject an oversized list before any layout sniff while keeping
                // the established output-length precedence for hostile rates.
                _mar_output_length(length(samples), mar_rl_source, mar_rl_target)
                _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
            end
        end
        if _mar_is_frames(samples) then
            set mar_rl_width to length(samples[0])
            if mar_rl_width < 1 then
                _mar_fail("samples must contain non-empty frames")
            end
            if mar_rl_width > MAR_MAX_CHANNELS then
                _mar_fail("samples must use at most " + to_text(MAR_MAX_CHANNELS) + " channels")
            end
            set mar_rl_total_out to _mar_check_total_output(length(samples), mar_rl_width, mar_rl_source, mar_rl_target)
            _mar_check_input_samples(length(samples), mar_rl_width)
            _mar_priv_check_frame_columns(samples, mar_rl_width, "samples")
            set mar_rl_channel_outputs to []
            set mar_rl_channel to 0
            while mar_rl_channel < mar_rl_width
                set mar_rl_channel_samples to []
                for each mar_rl_source_frame in samples
                    set mar_rl_channel_samples to push(mar_rl_channel_samples, mar_rl_source_frame[mar_rl_channel])
                end
                set mar_rl_channel_outputs to push(mar_rl_channel_outputs, _mar_priv_linear_core(mar_rl_channel_samples, mar_rl_source, mar_rl_target, mar_rl_total_out))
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
        give back _mar_resample_linear_mono_raw(samples, source_rate, target_rate)
    end
    to _mar_priv_sinc_unchecked(value)
        if not _mar_is_finite(value) then
            _mar_fail("sinc argument must be a finite number")
        end
        if math.abs(value) > 5e307 then
            _mar_fail("sinc argument magnitude must be at most 5e307")
        end
        if value is 0 then
            give back 1
        end
        set mar_psu_angle to MAR_PI * value
        give back math.sin(mar_psu_angle) / mar_psu_angle
    end
    to _mar_priv_sinc_window_unchecked(distance, radius)
        if not _mar_is_finite(distance) then
            _mar_fail("sinc distance must be a finite number")
        end
        set mar_psw_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        set mar_psw_ratio to math.abs(distance) / mar_psw_radius
        if mar_psw_ratio >= 1 then
            give back 0
        end
        give back 0.5 + 0.5 * math.cos(MAR_PI * mar_psw_ratio)
    end
    to _mar_sinc(value)
        if not _mar_is_finite(value) then
            _mar_fail("sinc argument must be a finite number")
        end
        if math.abs(value) > 5e307 then
            _mar_fail("sinc argument magnitude must be at most 5e307")
        end
        give back _mar_priv_sinc_unchecked(value)
    end
    to _mar_sinc_window(distance, radius)
        if not _mar_is_finite(distance) then
            _mar_fail("sinc distance must be a finite number")
        end
        set mar_sw_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        give back _mar_priv_sinc_window_unchecked(distance, mar_sw_radius)
    end
    to _mar_priv_sinc_core(input, source_rate, target_rate, radius, output_count)
        set mar_rsc_source to _mar_rate(source_rate, "source_rate")
        set mar_rsc_target to _mar_rate(target_rate, "target_rate")
        set mar_rsc_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        if not is_list(input) then
            _mar_fail("input must be a list")
        end
        if not _mar_is_finite(output_count) then
            _mar_fail("output_count must be a non-negative whole number")
        end
        if not _mar_is_whole(output_count) then
            _mar_fail("output_count must be a non-negative whole number")
        end
        if output_count < 0 then
            _mar_fail("output_count must be a non-negative whole number")
        end
        if output_count > MAR_MAX_OUTPUT then
            _mar_fail("output_count must be at most " + to_text(MAR_MAX_OUTPUT))
        end
        _mar_check_input_samples(length(input), 1)
        if length(input) is 0 then
            if output_count is not 0 then
                _mar_fail("output count must match input length and rates")
            end
            give back []
        end
        set mar_rsc_requested to _mar_output_length(length(input), mar_rsc_source, mar_rsc_target)
        if output_count is not mar_rsc_requested then
            _mar_fail("output count must match input length and rates")
        end
        _mar_validate_samples(input, "input")
        if mar_rsc_source is mar_rsc_target then
            set mar_rsc_same to _mar_priv_clone(input)
            _mar_priv_check_output(mar_rsc_same, "resample_sinc")
            give back mar_rsc_same
        end
        _mar_check_sinc_work(mar_rsc_requested, mar_rsc_radius, 1)
        // Validate the kernel arguments once per core call, then use the
        // self-validating kernel helpers inside the tap loop.
        set mar_rsc_count to length(input)
        set mar_rsc_cutoff to _mar_min(1, mar_rsc_target / mar_rsc_source)
        set mar_rsc_out to []
        set mar_rsc_index to 0
        while mar_rsc_index < mar_rsc_requested
            set mar_rsc_position to mar_rsc_index * mar_rsc_source / mar_rsc_target
            set mar_rsc_center to math.floor(mar_rsc_position)
            set mar_rsc_sum to 0
            set mar_rsc_weights to 0
            set mar_rsc_sum_comp to 0
            set mar_rsc_weights_comp to 0
            set mar_rsc_weight_mag to 0
            set mar_rsc_offset to 0 - mar_rsc_radius + 1
            while mar_rsc_offset <= mar_rsc_radius
                set mar_rsc_source_index to mar_rsc_center + mar_rsc_offset
                if mar_rsc_source_index >= 0 and mar_rsc_source_index < mar_rsc_count then
                    set mar_rsc_distance to mar_rsc_position - mar_rsc_source_index
                    set mar_rsc_window to _mar_priv_sinc_window_unchecked(mar_rsc_distance, mar_rsc_radius)
                    if mar_rsc_window > 0 then
                        set mar_rsc_weight to _mar_priv_sinc_unchecked(mar_rsc_distance * mar_rsc_cutoff) * mar_rsc_window
                        set mar_rsc_weight_mag to mar_rsc_weight_mag + math.abs(mar_rsc_weight)
                        // Compensated (Kahan) summation keeps the weighted
                        // signal sum and normalization denominator accurate
                        // when kernel taps vary widely in scale.
                        set mar_rsc_weight_term to mar_rsc_weight - mar_rsc_weights_comp
                        set mar_rsc_weight_next to mar_rsc_weights + mar_rsc_weight_term
                        set mar_rsc_weights_comp to (mar_rsc_weight_next - mar_rsc_weights) - mar_rsc_weight_term
                        set mar_rsc_weights to mar_rsc_weight_next
                        set mar_rsc_signal_term to input[mar_rsc_source_index] * mar_rsc_weight
                        set mar_rsc_signal_delta to mar_rsc_signal_term - mar_rsc_sum_comp
                        set mar_rsc_signal_next to mar_rsc_sum + mar_rsc_signal_delta
                        set mar_rsc_sum_comp to (mar_rsc_signal_next - mar_rsc_sum) - mar_rsc_signal_delta
                        set mar_rsc_sum to mar_rsc_signal_next
                    end
                end
                set mar_rsc_offset to mar_rsc_offset + 1
            end
            // Decide degeneracy relative to the accumulated absolute weight
            // scale, not an absolute epsilon: tiny but well-conditioned
            // kernels (very small cutoffs) must still normalize normally.
            set mar_rsc_norm_weights to mar_rsc_weights - mar_rsc_weights_comp
            if mar_rsc_weight_mag <= 0 then
                set mar_rsc_fallback to math.round(mar_rsc_position)
                if mar_rsc_fallback < 0 then
                    set mar_rsc_fallback to 0
                end
                if mar_rsc_fallback > mar_rsc_count - 1 then
                    set mar_rsc_fallback to mar_rsc_count - 1
                end
                set mar_rsc_out to push(mar_rsc_out, input[mar_rsc_fallback])
            else if math.abs(mar_rsc_norm_weights) <= mar_rsc_weight_mag * 0.000000000001 then
                set mar_rsc_fallback to math.round(mar_rsc_position)
                if mar_rsc_fallback < 0 then
                    set mar_rsc_fallback to 0
                end
                if mar_rsc_fallback > mar_rsc_count - 1 then
                    set mar_rsc_fallback to mar_rsc_count - 1
                end
                set mar_rsc_out to push(mar_rsc_out, input[mar_rsc_fallback])
            else
                set mar_rsc_norm_sum to mar_rsc_sum - mar_rsc_sum_comp
                set mar_rsc_out to push(mar_rsc_out, mar_rsc_norm_sum / mar_rsc_norm_weights)
            end
            set mar_rsc_index to mar_rsc_index + 1
        end
        _mar_priv_check_output(mar_rsc_out, "resample_sinc")
        give back mar_rsc_out
    end
    to _mar_resample_sinc_mono_core(input, source_rate, target_rate, radius, output_count, validated)
        // Ignore any caller-supplied bypass flag: revalidate every argument.
        set mar_rsc_source to _mar_rate(source_rate, "source_rate")
        set mar_rsc_target to _mar_rate(target_rate, "target_rate")
        set mar_rsc_radius_checked to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        if not is_list(input) then
            _mar_fail("input must be a list")
        end
        _mar_check_input_samples(length(input), 1)
        set mar_rsc_expected to _mar_output_length(length(input), mar_rsc_source, mar_rsc_target)
        if not _mar_is_whole(output_count) or output_count is not mar_rsc_expected then
            _mar_fail("output count must match input length and rates")
        end
        if mar_rsc_source is not mar_rsc_target then
            _mar_check_sinc_work(mar_rsc_expected, mar_rsc_radius_checked, 1)
        end
        _mar_validate_samples(input, "input")
        give back _mar_priv_sinc_core(input, mar_rsc_source, mar_rsc_target, mar_rsc_radius_checked, mar_rsc_expected)
    end
    to _mar_resample_sinc_mono_raw(input, source_rate, target_rate, radius)
        set mar_rsr_source to _mar_rate(source_rate, "source_rate")
        set mar_rsr_target to _mar_rate(target_rate, "target_rate")
        set mar_rsr_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        if not is_list(input) then
            _mar_fail("input must be a list")
        end
        set mar_rsr_count to length(input)
        if mar_rsr_count is 0 then
            give back []
        end
        set mar_rsr_out_count to _mar_output_length(mar_rsr_count, mar_rsr_source, mar_rsr_target)
        _mar_check_input_samples(mar_rsr_count, 1)
        _mar_check_layout(input, "input")
        if mar_rsr_source is not mar_rsr_target then
            _mar_check_sinc_work(mar_rsr_out_count, mar_rsr_radius, 1)
        end
        _mar_validate_samples(input, "input")
        give back _mar_priv_sinc_core(input, mar_rsr_source, mar_rsr_target, mar_rsr_radius, mar_rsr_out_count)
    end
    to _mar_resample_sinc_mono(input, source_rate, target_rate, radius)
        set mar_rsm_radius to MAR_DEFAULT_ZERO_CROSSINGS
        if radius is not nothing then
            set mar_rsm_radius to _mar_bounded_count(radius, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        end
        give back _mar_resample_sinc_mono_raw(input, source_rate, target_rate, mar_rsm_radius)
    end
    to resample_sinc(samples, source_rate, target_rate, zero_crossings)
        set mar_rs_source to _mar_rate(source_rate, "source_rate")
        set mar_rs_target to _mar_rate(target_rate, "target_rate")
        set mar_rs_radius to MAR_DEFAULT_ZERO_CROSSINGS
        if zero_crossings is not nothing then
            set mar_rs_radius to _mar_bounded_count(zero_crossings, "zero_crossings", MAR_MAX_KERNEL_RADIUS)
        end
        if is_list(samples) then
            if length(samples) > MAR_MAX_INPUT then
                _mar_output_length(length(samples), mar_rs_source, mar_rs_target)
                _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
            end
        end
        if _mar_is_frames(samples) then
            set mar_rs_width to length(samples[0])
            if mar_rs_width < 1 then
                _mar_fail("samples must contain non-empty frames")
            end
            if mar_rs_width > MAR_MAX_CHANNELS then
                _mar_fail("samples must use at most " + to_text(MAR_MAX_CHANNELS) + " channels")
            end
            set mar_rs_total_out to _mar_check_total_output(length(samples), mar_rs_width, mar_rs_source, mar_rs_target)
            if mar_rs_source is not mar_rs_target then
                _mar_check_sinc_work(mar_rs_total_out, mar_rs_radius, mar_rs_width)
            end
            _mar_check_input_samples(length(samples), mar_rs_width)
            _mar_priv_check_frame_columns(samples, mar_rs_width, "samples")
            set mar_rs_channel_outputs to []
            set mar_rs_channel to 0
            while mar_rs_channel < mar_rs_width
                set mar_rs_channel_samples to []
                for each mar_rs_source_frame in samples
                    set mar_rs_channel_samples to push(mar_rs_channel_samples, mar_rs_source_frame[mar_rs_channel])
                end
                set mar_rs_channel_outputs to push(mar_rs_channel_outputs, _mar_priv_sinc_core(mar_rs_channel_samples, mar_rs_source, mar_rs_target, mar_rs_radius, mar_rs_total_out))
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
        give back _mar_resample_sinc_mono_raw(samples, source_rate, target_rate, mar_rs_radius)
    end
    to _mar_priv_convert_frame_values(frame, source_channels, target_channels)
        if not is_list(frame) then
            _mar_fail("frame must be a list")
        end
        if length(frame) is 0 then
            _mar_fail("frame must contain at least one sample")
        end
        set source_channels to _mar_bounded_count(source_channels, "source_channels", MAR_MAX_CHANNELS)
        set target_channels to _mar_bounded_count(target_channels, "target_channels", MAR_MAX_CHANNELS)
        if length(frame) is not source_channels then
            _mar_fail("frame width must match source_channels")
        end
        _mar_validate_samples(frame, "frame")
        set mar_cfv_out to []
        if target_channels is source_channels then
            set mar_cfv_out to _mar_priv_clone(frame)
            _mar_priv_check_output(mar_cfv_out, "convert_channels")
            give back mar_cfv_out
        end
        if source_channels is 1 then
            set mar_cfv_index to 0
            while mar_cfv_index < target_channels
                set mar_cfv_out to push(mar_cfv_out, frame[0])
                set mar_cfv_index to mar_cfv_index + 1
            end
            _mar_priv_check_output(mar_cfv_out, "convert_channels")
            give back mar_cfv_out
        end
        if target_channels is 1 then
            set mar_cfv_total to 0
            for each mar_cfv_item in frame
                set mar_cfv_total to mar_cfv_total + mar_cfv_item
            end
            set mar_cfv_out to push(mar_cfv_out, mar_cfv_total / source_channels)
            _mar_priv_check_output(mar_cfv_out, "convert_channels")
            give back mar_cfv_out
        end
        if target_channels > source_channels then
            set mar_cfv_index to 0
            while mar_cfv_index < target_channels
                set mar_cfv_out to push(mar_cfv_out, frame[mar_cfv_index % source_channels])
                set mar_cfv_index to mar_cfv_index + 1
            end
            _mar_priv_check_output(mar_cfv_out, "convert_channels")
            give back mar_cfv_out
        end
        set mar_cfv_index to 0
        while mar_cfv_index < target_channels
            set mar_cfv_start to math.floor(mar_cfv_index * source_channels / target_channels)
            set mar_cfv_end to math.floor((mar_cfv_index + 1) * source_channels / target_channels)
            if mar_cfv_end <= mar_cfv_start then
                set mar_cfv_end to mar_cfv_start + 1
            end
            set mar_cfv_total to 0
            set mar_cfv_position to mar_cfv_start
            while mar_cfv_position < mar_cfv_end
                set mar_cfv_total to mar_cfv_total + frame[mar_cfv_position]
                set mar_cfv_position to mar_cfv_position + 1
            end
            set mar_cfv_out to push(mar_cfv_out, mar_cfv_total / (mar_cfv_end - mar_cfv_start))
            set mar_cfv_index to mar_cfv_index + 1
        end
        _mar_priv_check_output(mar_cfv_out, "convert_channels")
        give back mar_cfv_out
    end
    to _mar_priv_convert_frame(frame, source_channels, target_channels)
        set mar_cfv_checked to _mar_priv_convert_frame_values(frame, source_channels, target_channels)
        _mar_priv_check_output(mar_cfv_checked, "convert_channels")
        give back mar_cfv_checked
    end
    to _mar_convert_frame_validated(frame, source_channels, target_channels, validated)
        // Ignore any caller-supplied bypass flag: revalidate every argument.
        if not is_list(frame) then
            _mar_fail("frame must be a list")
        end
        if length(frame) is 0 then
            _mar_fail("frame must contain at least one sample")
        end
        set mar_cfv_source_checked to _mar_bounded_count(source_channels, "source_channels", MAR_MAX_CHANNELS)
        set mar_cfv_target_checked to _mar_bounded_count(target_channels, "target_channels", MAR_MAX_CHANNELS)
        if length(frame) is not mar_cfv_source_checked then
            _mar_fail("frame width must match source_channels")
        end
        _mar_validate_samples(frame, "frame")
        give back _mar_priv_convert_frame(frame, mar_cfv_source_checked, mar_cfv_target_checked)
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
        _mar_validate_samples(frame, "frame")
        give back _mar_priv_convert_frame(frame, mar_cf_source, mar_cf_target)
    end
    to _mar_convert_frame(frame, target_channels)
        give back _mar_convert_frame_raw(frame, target_channels)
    end
    to convert_channels(samples, from_channels, to_channels)
        if is_list(samples) then
            if length(samples) > MAR_MAX_INPUT then
                _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
            end
        end
        set mar_cc_source to _mar_bounded_count(from_channels, "from_channels", MAR_MAX_CHANNELS)
        set mar_cc_target to _mar_bounded_count(to_channels, "to_channels", MAR_MAX_CHANNELS)
        if _mar_is_frames(samples) then
            // Bound the total input and output sample counts before walking
            // frame widths or validating samples, matching resample_linear.
            _mar_check_input_samples(length(samples), mar_cc_source)
            set mar_cc_scaled to length(samples) * mar_cc_target
            if not _mar_is_finite(mar_cc_scaled) or mar_cc_scaled > MAR_MAX_OUTPUT then
                _mar_fail("output must contain at most " + to_text(MAR_MAX_OUTPUT) + " samples")
            end
            for each mar_cc_frame in samples
                if not is_list(mar_cc_frame) then
                    _mar_fail("samples must be a non-empty list of frames")
                end
                if length(mar_cc_frame) is not mar_cc_source then
                    _mar_fail("each frame must contain from_channels samples")
                end
                _mar_validate_samples(mar_cc_frame, "each frame")
            end
            set mar_cc_out to []
            for each mar_cc_frame_ready in samples
                set mar_cc_out to push(mar_cc_out, _mar_priv_convert_frame(mar_cc_frame_ready, mar_cc_source, mar_cc_target))
            end
            give back mar_cc_out
        end
        if not is_list(samples) then
            _mar_fail("samples must be a list")
        end
        set mar_cc_total to length(samples)
        if mar_cc_total % mar_cc_source is not 0 then
            _mar_fail("samples length must be a multiple of from_channels")
        end
        set mar_cc_frames to mar_cc_total / mar_cc_source
        if mar_cc_frames * mar_cc_target > MAR_MAX_OUTPUT then
            _mar_fail("output must contain at most " + to_text(MAR_MAX_OUTPUT) + " samples")
        end
        _mar_check_input_samples(mar_cc_total, 1)
        _mar_check_layout(samples, "samples")
        _mar_validate_samples(samples, "samples")
        if mar_cc_source is mar_cc_target then
            give back _mar_priv_clone(samples)
        end
        set mar_cc_out to []
        set mar_cc_index to 0
        while mar_cc_index < mar_cc_total
            set mar_cc_frame to []
            set mar_cc_offset to 0
            while mar_cc_offset < mar_cc_source
                set mar_cc_frame to push(mar_cc_frame, samples[mar_cc_index + mar_cc_offset])
                set mar_cc_offset to mar_cc_offset + 1
            end
            set mar_cc_converted to _mar_priv_convert_frame(mar_cc_frame, mar_cc_source, mar_cc_target)
            for each mar_cc_item in mar_cc_converted
                set mar_cc_out to push(mar_cc_out, mar_cc_item)
            end
            set mar_cc_index to mar_cc_index + mar_cc_source
        end
        give back mar_cc_out
    end
    to _mar_frame_count(samples, channels)
        if not is_list(samples) then
            _mar_fail("samples must be a list")
        end
        if length(samples) > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        set mar_fc_channels to _mar_bounded_count(channels, "channels", MAR_MAX_CHANNELS)
        set mar_fc_layout to _mar_layout(samples)
        if mar_fc_layout is "mixed" then
            _mar_fail("samples must not mix frames and flat samples")
        end
        if mar_fc_layout is "frames" then
            _mar_check_input_samples(length(samples), mar_fc_channels)
            for each mar_fc_frame in samples
                if length(mar_fc_frame) is not mar_fc_channels then
                    _mar_fail("each frame must contain channels samples")
                end
                _mar_validate_samples(mar_fc_frame, "each frame")
            end
            give back length(samples)
        end
        _mar_validate_samples(samples, "samples")
        if length(samples) % mar_fc_channels is not 0 then
            _mar_fail("samples length must be a multiple of channels")
        end
        give back length(samples) / mar_fc_channels
    end
    to audio_duration(samples, sample_rate, channels)
        set mar_ad_rate to _mar_rate(sample_rate, "sample_rate")
        if not is_list(samples) then
            _mar_fail("samples must be a list")
        end
        if length(samples) > MAR_MAX_INPUT then
            _mar_fail("input must contain at most " + to_text(MAR_MAX_INPUT) + " samples")
        end
        set mar_ad_channels to 1
        if channels is not nothing then
            set mar_ad_channels to _mar_bounded_count(channels, "channels", MAR_MAX_CHANNELS)
        end
        set mar_ad_layout to _mar_layout(samples)
        if mar_ad_layout is "mixed" then
            _mar_fail("samples must not mix frames and flat samples")
        end
        if mar_ad_layout is "frames" then
            if channels is nothing then
                if length(samples) > 0 then
                    set mar_ad_channels to _mar_bounded_count(length(samples[0]), "channels", MAR_MAX_CHANNELS)
                end
            end
            _mar_check_input_samples(length(samples), mar_ad_channels)
            for each mar_ad_frame in samples
                if length(mar_ad_frame) is not mar_ad_channels then
                    _mar_fail("each frame must contain channels samples")
                end
                _mar_validate_samples(mar_ad_frame, "each frame")
            end
            give back length(samples) / mar_ad_rate
        end
        _mar_validate_samples(samples, "samples")
        if length(samples) % mar_ad_channels is not 0 then
            _mar_fail("samples length must be a multiple of channels")
        end
        give back length(samples) / mar_ad_channels / mar_ad_rate
    end
    // Declared public surface: the four documented entry points plus their
    // documented caps. Redblue's `export all` still makes the `_mar_*` helpers
    // reachable, so every helper validates its own arguments and every
    // resampling/conversion core validates its own output; the declared export
    // list is intentionally limited to the supported API.
    export resample_linear, resample_sinc, convert_channels, audio_duration
    export MAR_PI, MAR_DEFAULT_ZERO_CROSSINGS, MAR_MIN_RATE, MAR_MAX_RATE, MAR_MAX_CHANNELS
    export MAR_MAX_KERNEL_RADIUS, MAR_MAX_OUTPUT, MAR_MAX_INPUT, MAR_MAX_SINC_WORK, MAR_MAX_SAMPLE_MAGNITUDE
    export MAR_SINC_TAP_COST, MAR_MAX_SINC_TRIG_OPS, MAR_MAX_OUTPUT_MAGNITUDE, MAR_MAX_LABEL_LENGTH
end
